"""Generate clock self-test vectors from tzdata, and verify them.

Two jobs, one source of truth:

  python clk_vectors.py emit   <rule> <base_minutes> <utc> ...
      print MQL5 rows `{"<utc>", <expected server>}` computed by Python's zoneinfo + the rule model
  python clk_vectors.py verify <ea.mq5|ea.mqh> [...]
      check every hand-written pair in a self-test against tzdata and fail loudly on a mismatch

The rule model mirrors CLK_CORE: a server offset is a base plus a DST increment taken from a named calendar.
The Flash 05:59:59 defect was a hand-written literal that was one hour wrong; a generated value cannot drift
that way, and the verify pass catches any literal that was typed instead.
"""
from __future__ import annotations

import datetime as dt
import re
import sys
from zoneinfo import ZoneInfo

UTC = dt.timezone.utc

# rule id -> (calendar zone or None, transition month pattern)
RULES = {
    0: (None, "fixed"),                       # fixed offset
    1: ("America/New_York", "US"),            # US DST
    2: ("Europe/Berlin", "EU"),               # EU DST
    3: ("Europe/London", "UK"),               # UK DST
}


def parse_utc(text: str) -> dt.datetime:
    t = text.strip().strip('"')
    fmt = "%Y.%m.%d %H:%M:%S" if t.count(":") == 2 else "%Y.%m.%d %H:%M"
    return dt.datetime.strptime(t, fmt).replace(tzinfo=UTC)


def server_offset(rule: int, base_minutes: int, moment: dt.datetime) -> int:
    zone_name, _ = RULES[rule]
    if zone_name is None:
        return base_minutes
    zone = ZoneInfo(zone_name)
    local = moment.astimezone(zone)
    dst_minutes = int(local.dst().total_seconds() // 60) if local.dst() else 0
    return base_minutes + dst_minutes


def server_stamp(rule: int, base_minutes: int, utc_text: str) -> str:
    moment = parse_utc(utc_text)
    return (moment + dt.timedelta(minutes=server_offset(rule, base_minutes, moment))).strftime("%Y.%m.%d %H:%M:%S")


def emit(args) -> int:
    rule, base = int(args[0]), int(args[1])
    for u in args[2:]:
        print(f'{{"{u}", "{server_stamp(rule, base, u)}"}},   // rule={rule} base={base}')
    return 0


# --- verify: pull every {utc, expected} pair out of a self-test body and re-derive it -------------------

RULE_IDS = {"CLK_RULE_NONE": 0, "CLK_RULE_FIXED": 0, "CLK_RULE_US": 1, "CLK_RULE_EU": 2,
            "CLK_RULE_UK": 3, "CLK_RULE_EET": 2}
# ClkUtcToServer(D'utc', CLK_RULE_X, base) == D'expected' - the shape that encodes the server rule, and the
# exact place the hand-typed 05:59:59 error lived.
CONV = re.compile(r"""ClkUtcToServer\s*\(\s*D'([^']+)'\s*,\s*(CLK_RULE_\w+)\s*,\s*(-?\d+)\s*\)\s*==\s*D'([^']+)'""")
CONV_REV = re.compile(r"""ClkServerToUtc\s*\(\s*D'([^']+)'\s*,\s*(CLK_RULE_\w+)\s*,\s*(-?\d+)\s*\)\s*==\s*D'([^']+)'""")

# the shape the seven EAs actually use: the server's offset in whole hours at a given UTC instant
HOURS = re.compile(r"""ClkUtcToServer\s*\(\s*D'([^']+)'\s*,\s*(CLK_RULE_\w+)\s*,\s*(-?\d+)\s*\)\s*-\s*\(long\)\s*D'([^']+)'\s*\)\s*/\s*3600\s*\)\s*==\s*(-?\d+)""")

PAIR = re.compile(r'\{\s*"(\d{4}\.\d{2}\.\d{2} \d{2}:\d{2}(?::\d{2})?)"\s*,\s*"(\d{4}\.\d{2}\.\d{2} \d{2}:\d{2}(?::\d{2})?)"\s*\}')
RULE_HINT = re.compile(r'CLK_RULE_[A-Z]+|CLK_FORCE_RULE\s+(\d+)')
BASE_HINT = re.compile(r'CLK_FORCE_BASE_MINUTES\s+(-?\d+)')


def ea_rule_base(text: str) -> tuple[int, int]:
    """The rule the EA pins, else the US rule with the +120 default that the Index Book uses."""
    rule = 1
    m = re.search(r'CLK_FORCE_RULE\s*=?\s*(\d+)', text) or re.search(r'#define\s+CLK_FORCE_RULE\s+(\d+)', text)
    if m:
        rule = int(m.group(1))
    base = 120
    m = re.search(r'CLK_FORCE_BASE_MINUTES\s*=?\s*(-?\d+)', text) or re.search(
        r'#define\s+CLK_FORCE_BASE_MINUTES\s+(-?\d+)', text)
    if m:
        base = int(m.group(1))
    return rule, base


def verify(paths) -> int:
    bad = total = 0
    for path in paths:
        text = open(path, encoding="utf-8-sig", errors="ignore").read()
        rule, base = ea_rule_base(text)
        for m in HOURS.finditer(text):
            utc_text, rname, base_s, _echo, hours = m.groups()
            total += 1
            want_h = server_offset(RULE_IDS.get(rname, rule), int(base_s), parse_utc(utc_text)) // 60
            if want_h != int(hours):
                bad += 1
                line = text[:m.start()].count(chr(10)) + 1
                print(f"VECTOR MISMATCH {path}:{line} utc={utc_text} written={hours}h tzdata={want_h}h "
                      f"({rname} base={base_s})")
        for m in CONV.finditer(text):
            utc_text, rname, base_s, expect = m.groups()
            total += 1
            rid = RULE_IDS.get(rname, rule)
            want = server_stamp(rid, int(base_s), utc_text)
            if want != expect:
                bad += 1
                line = text[:m.start()].count(chr(10)) + 1
                print(f"VECTOR MISMATCH {path}:{line} utc={utc_text} written={expect} tzdata={want} "
                      f"({rname} base={base_s})")
        for m in CONV_REV.finditer(text):
            srv_text, rname, base_s, expect = m.groups()
            total += 1
            rid = RULE_IDS.get(rname, rule)
            moment = parse_utc(srv_text)
            want = None
            for shift in range(-780, 781, 15):
                cand = moment - dt.timedelta(minutes=shift)
                if server_offset(rid, int(base_s), cand) == shift:
                    want = cand.strftime("%Y.%m.%d %H:%M:%S")
                    break
            if want != expect:
                bad += 1
                line = text[:m.start()].count(chr(10)) + 1
                print(f"VECTOR MISMATCH {path}:{line} server={srv_text} written={expect} tzdata={want} "
                      f"({rname} base={base_s})")
        for m in PAIR.finditer(text):
            utc_text, expect = m.group(1), m.group(2)
            total += 1
            want = server_stamp(rule, base, utc_text)
            if want != expect:
                bad += 1
                line = text[:m.start()].count("\n") + 1
                print(f"VECTOR MISMATCH {path}:{line} utc={utc_text} written={expect} tzdata={want} "
                      f"(rule={rule} base={base})")
    print(f"clock vectors checked={total} bad={bad}")
    return 1 if bad else 0


def main(argv) -> int:
    if len(argv) < 2:
        print(__doc__)
        return 2
    if argv[1] == "emit":
        return emit(argv[2:])
    if argv[1] == "verify":
        return verify(argv[2:])
    print("unknown command", argv[1])
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))

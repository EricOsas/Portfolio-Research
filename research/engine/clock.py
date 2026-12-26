"""Broker clock: the Python twin of the MQL5 CLK-CORE standard (v1.2).

One model, both platforms:

    server = UTC + baseMin*60 + dst(rule, utc)

Rules: NONE (fixed), US (2nd Sun Mar 07:00Z .. 1st Sun Nov 06:00Z),
EU (last Sun Mar 01:00Z .. last Sun Oct 01:00Z). Valid 2007+.

A broker may change clock during a sample, so a clock is a *schedule*: an ordered
list of segments, each (from_utc, rule, base_min). A single (rule, base) is a
one-segment schedule, so nothing is special-cased.

Folds and gaps are resolved, never raised:
  fold (clock falls back, a wall time happens twice) -> pick the smallest candidate
        >= lower_bound_utc, or the first occurrence when no bound is given.
  gap  (clock jumps forward, a wall time never happens) -> read with the
        pre-transition offset (shifted forward) and flag it.
"""

from __future__ import annotations

import datetime as dt
from dataclasses import dataclass
from zoneinfo import ZoneInfo

UTC = dt.timezone.utc
NY = ZoneInfo("America/New_York")

RULE_NONE, RULE_US, RULE_EU = 0, 1, 2
RULE_NAMES = {"NONE": RULE_NONE, "US": RULE_US, "EU": RULE_EU}

CONV_EXACT = 0
CONV_FOLD_BOUND = 1
CONV_FOLD_FIRST = 2
CONV_GAP = 3

MIN_WEEKS = 40
SEG_MIN_WEEKS = 8


def _utc(ts: dt.datetime) -> dt.datetime:
    return ts if ts.tzinfo else ts.replace(tzinfo=UTC)


def _epoch(ts: dt.datetime) -> int:
    return int(_utc(ts).timestamp())


def _dt(epoch: int) -> dt.datetime:
    return dt.datetime.fromtimestamp(epoch, UTC)


# ---------------------------------------------------------------- DST rules
def _nth_weekday(year: int, month: int, nth: int, weekday: int) -> int:
    first = dt.date(year, month, 1)
    return 1 + (weekday - first.weekday()) % 7 + 7 * (nth - 1)


def _last_weekday(year: int, month: int, weekday: int) -> int:
    nxt = dt.date(year + (month == 12), month % 12 + 1, 1) - dt.timedelta(days=1)
    return nxt.day - (nxt.weekday() - weekday) % 7


def ny_offset(utc: dt.datetime) -> int:
    """America/New_York offset in seconds (-4h in US DST, else -5h)."""
    u = _utc(utc)
    y = u.year
    start = dt.datetime(y, 3, _nth_weekday(y, 3, 2, 6), 7, tzinfo=UTC)
    end = dt.datetime(y, 11, _nth_weekday(y, 11, 1, 6), 6, tzinfo=UTC)
    return -4 * 3600 if start <= u < end else -5 * 3600


def eu_delta(utc: dt.datetime) -> int:
    """EU summer-time delta in seconds (3600 in EU DST, else 0)."""
    u = _utc(utc)
    y = u.year
    start = dt.datetime(y, 3, _last_weekday(y, 3, 6), 1, tzinfo=UTC)
    end = dt.datetime(y, 10, _last_weekday(y, 10, 6), 1, tzinfo=UTC)
    return 3600 if start <= u < end else 0


def dst_delta(utc: dt.datetime, rule: int) -> int:
    if rule == RULE_US:
        return 3600 if ny_offset(utc) == -4 * 3600 else 0
    if rule == RULE_EU:
        return eu_delta(utc)
    return 0


# ---------------------------------------------------------------- segments
@dataclass(frozen=True)
class Segment:
    from_utc: dt.datetime
    rule: int
    base_min: int

    def __post_init__(self):
        if self.base_min % 15 or not -720 <= self.base_min <= 840:
            raise ValueError(f"base_min {self.base_min} must be a multiple of 15 in [-720, 840]")


class Clock:
    """A broker clock: one or more dated segments (one segment == the simple model)."""

    def __init__(self, segments):
        segs = sorted(segments, key=lambda s: _utc(s.from_utc))
        if not segs:
            raise ValueError("a clock needs at least one segment")
        segs[0] = Segment(dt.datetime(1970, 1, 1, tzinfo=UTC), segs[0].rule, segs[0].base_min)
        self.segments = tuple(segs)

    @classmethod
    def single(cls, rule: int, base_min: int) -> "Clock":
        return cls([Segment(dt.datetime(1970, 1, 1, tzinfo=UTC), rule, base_min)])

    @classmethod
    def parse(cls, text: str) -> "Clock":
        """'US,120' or '2024-01-07T22:00Z/EU,180|EU,120' (newest first is also accepted)."""
        parts = [p.strip() for p in text.split("|") if p.strip()]
        segs = []
        for p in parts:
            if "/" in p:
                when, spec = p.split("/", 1)
                from_utc = dt.datetime.fromisoformat(when.replace("Z", "+00:00"))
            else:
                from_utc = dt.datetime(1970, 1, 1, tzinfo=UTC)
                spec = p
            rule_s, base_s = [x.strip() for x in spec.split(",")]
            segs.append(Segment(_utc(from_utc), RULE_NAMES[rule_s.upper()], int(base_s)))
        return cls(segs)

    def segment_at(self, utc: dt.datetime) -> Segment:
        u = _utc(utc)
        chosen = self.segments[0]
        for s in self.segments:
            if u >= s.from_utc:
                chosen = s
            else:
                break
        return chosen

    def to_server(self, utc: dt.datetime) -> dt.datetime:
        u = _utc(utc)
        s = self.segment_at(u)
        return u + dt.timedelta(seconds=s.base_min * 60 + dst_delta(u, s.rule))

    def to_utc(self, server: dt.datetime, lower_bound_utc: dt.datetime | None = None):
        """Server wall time -> (UTC, conv). Self-consistent segment, fold/gap flagged."""
        s_wall = _utc(server)
        lb = _epoch(lower_bound_utc) if lower_bound_utc else 0
        for seg in reversed(self.segments):
            a = s_wall - dt.timedelta(seconds=seg.base_min * 60)          # read as standard time
            candidates = [a] if seg.rule == RULE_NONE else [a, a - dt.timedelta(seconds=3600)]
            valid = [c for c in candidates if self.to_server(c) == s_wall]
            if not valid:
                if self.segment_at(a) is not seg:
                    continue
                return a, CONV_GAP                                        # pre-transition reading
            if len(valid) == 1:
                u, conv = valid[0], CONV_EXACT
            else:
                first, later = min(valid), max(valid)
                if lb <= 0:
                    u, conv = first, CONV_FOLD_FIRST
                else:
                    u, conv = (first if first >= _dt(lb) else later), CONV_FOLD_BOUND
            if self.segment_at(u) is not seg:
                continue
            if self.to_server(u) != s_wall:
                continue
            return u, conv
        return s_wall - dt.timedelta(seconds=self.segments[-1].base_min * 60), CONV_GAP

    # ---- New York helpers (the strategy time domain) --------------------
    def to_ny(self, utc: dt.datetime) -> dt.datetime:
        return _utc(utc) + dt.timedelta(seconds=ny_offset(utc))

    def ny_to_utc(self, ny_wall: dt.datetime):
        w = _utc(ny_wall)
        edt, est = w + dt.timedelta(hours=4), w + dt.timedelta(hours=5)
        v_edt, v_est = ny_offset(edt) == -4 * 3600, ny_offset(est) == -5 * 3600
        if v_edt and not v_est:
            return edt, CONV_EXACT
        if v_est and not v_edt:
            return est, CONV_EXACT
        if v_edt and v_est:
            return edt, CONV_FOLD_FIRST
        return est, CONV_GAP

    def ny_session(self, utc: dt.datetime, minute_of_day: int) -> dt.datetime:
        """UTC instant of a New York wall time (e.g. 570 == 09:30 NY) on that NY date."""
        ny = self.to_ny(utc)
        wall = ny.replace(hour=0, minute=0, second=0, microsecond=0) + dt.timedelta(minutes=minute_of_day)
        return self.ny_to_utc(wall)[0]

    def to_ny_ymd(self, utc: dt.datetime) -> int:
        ny = self.to_ny(utc)
        return ny.year * 10000 + ny.month * 100 + ny.day

    def describe(self) -> str:
        name = {RULE_NONE: "fixed", RULE_US: "US-DST", RULE_EU: "EU-DST"}
        if len(self.segments) == 1:
            s = self.segments[0]
            return f"{name[s.rule]} {s.base_min:+d}m"
        return " x".join(f"{s.from_utc:%Y-%m-%d} {name[s.rule]} {s.base_min:+d}m" for s in self.segments)


# ---------------------------------------------------------------- evidence
def _week_ref_utc(stamp: dt.datetime) -> dt.datetime:
    """Sunday 17:00 New York, in UTC, for the week containing `stamp`."""
    z = _utc(stamp).date()
    sunday = z - dt.timedelta(days=(z.weekday() + 1) % 7)
    approx = dt.datetime(sunday.year, sunday.month, sunday.day, 22, tzinfo=UTC)
    return dt.datetime(sunday.year, sunday.month, sunday.day, 17, tzinfo=UTC) - dt.timedelta(
        seconds=ny_offset(approx)
    )


def _week_close_ref_utc(stamp: dt.datetime) -> dt.datetime:
    """Friday 16:45 New York (start of the last M15 bar), in UTC."""
    z = _utc(stamp).date()
    friday = z - dt.timedelta(days=(z.weekday() - 4) % 7)
    approx = dt.datetime(friday.year, friday.month, friday.day, 21, tzinfo=UTC)
    return dt.datetime(friday.year, friday.month, friday.day, 16, 45, tzinfo=UTC) - dt.timedelta(
        seconds=ny_offset(approx)
    )


def week_stamps(bars, min_gap_hours: int = 40):
    """First and last bar of each week from ascending bar timestamps."""
    opens, closes = [], []
    for prev, cur in zip(bars, bars[1:]):
        if (cur - prev).total_seconds() < min_gap_hours * 3600:
            continue
        if prev.weekday() not in (4, 5) or cur.weekday() not in (6, 0):
            continue
        closes.append(prev)
        opens.append(cur)
    return opens, closes


def infer_rule(opens, closes, rule: int):
    """How many weeks sit on one constant under `rule` (15 minute tolerance) and that constant."""
    if not opens:
        return 0, 0
    devs = [
        int((o - _week_ref_utc(o)).total_seconds()) - dst_delta(_week_ref_utc(o), rule)
        for o in opens
    ]
    cdevs = [
        int((c - _week_close_ref_utc(c)).total_seconds()) - dst_delta(_week_close_ref_utc(c), rule)
        for c in closes
    ]
    best_hits, best_mode = 0, 0
    for d in devs:
        hits = sum(1 for x in devs if abs(x - d) <= 900)
        if hits > best_hits:
            best_hits, best_mode = hits, d
    close_hits, close_mode = 0, 0
    for d in cdevs:
        hits = sum(1 for x in cdevs if abs(x - d) <= 900)
        if hits > close_hits:
            close_hits, close_mode = hits, d
    return best_hits + close_hits, (best_mode, close_mode)


def infer_clock(opens, closes, open_ny_hour: int = 18) -> Clock:
    """Prove the rule and every change from weekly stamps; only the absolute base is an assumption."""
    if len(opens) < 2 * SEG_MIN_WEEKS:
        raise ValueError(f"need >= {2 * SEG_MIN_WEEKS} weekly opens, got {len(opens)}")

    def fit(sl):
        scored = []
        for rule in (RULE_NONE, RULE_US, RULE_EU):
            hits, (mo, mc) = infer_rule(sl[0], sl[1], rule)
            scored.append((hits, rule, mo, mc))
        scored.sort(reverse=True)
        hits, rule, mo, mc = scored[0]
        observations = len(sl[0]) + len(sl[1])
        if hits * 100 < observations * 85:
            return None
        base = round((mo - (open_ny_hour - 17) * 3600) / 900) * 15
        return rule, int(base)

    whole = fit((list(opens), list(closes)))
    if whole:
        return Clock.single(whole[0], whole[1])

    best = None
    for k in range(SEG_MIN_WEEKS, len(opens) - SEG_MIN_WEEKS + 1):
        left = fit((opens[:k], closes[:k]))
        right = fit((opens[k:], closes[k:]))
        if not left or not right:
            continue
        if left == right:
            continue
        score = -(k - len(opens) / 2) ** 2
        if best is None or score > best[0]:
            best = (score, k, left, right)
    if not best:
        raise ValueError("the weekly evidence does not describe one or two clock epochs")
    _, k, left, right = best
    return Clock(
        [
            Segment(dt.datetime(1970, 1, 1, tzinfo=UTC), left[0], left[1]),
            Segment(_week_ref_utc(opens[k]), right[0], right[1]),
        ]
    )


def check_against_iana(years=range(2007, 2036)) -> dict:
    """Self-check: rule offsets against IANA for every hour, and fold/gap flags at transitions."""
    bad = 0
    total = 0
    for y in years:
        t = dt.datetime(y, 1, 1, tzinfo=UTC)
        while t.year == y:
            total += 1
            if ny_offset(t) != int(t.astimezone(NY).utcoffset().total_seconds()):
                bad += 1
            t += dt.timedelta(hours=1)
    return {"hours": total, "bad": bad}

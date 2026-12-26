import csv
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent
KIT = ROOT / 'parity-kit'
FIELDS = ['signal_id', 'side', 'entry_utc', 'exit_utc', 'entry_model', 'stop', 'target', 'exit_price', 'exit_reason', 'quantity']


class ParityChecks(unittest.TestCase):
    def run_cli(self, name, *args):
        return subprocess.run([sys.executable, str(KIT / name), *map(str, args)], capture_output=True, text=True)

    def test_python_replay_matches_fixed_expected_ledger(self):
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp) / 'trades.csv'
            result = self.run_cli('replay.py', KIT / 'bars.csv', out)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(out.read_bytes(), (KIT / 'expected.csv').read_bytes())
            manifest = json.loads(out.with_suffix('.manifest.json').read_text())
            self.assertEqual(manifest['bar_count'], 8)
            self.assertEqual(manifest['trade_count'], 6)
            self.assertEqual(len(manifest['data_sha256']), 64)

    def test_diff_rejects_every_changed_field_and_missing_trade(self):
        with (KIT / 'expected.csv').open(newline='') as f:
            rows = list(csv.DictReader(f))
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp) / 'changed.csv'
            for field in FIELDS:
                changed = [dict(row) for row in rows]
                changed[0][field] = '999' if field in ['signal_id', 'entry_model', 'stop', 'target', 'exit_price', 'quantity'] else 'CHANGED'
                with out.open('w', newline='') as f:
                    writer = csv.DictWriter(f, fieldnames=FIELDS, lineterminator='\n')
                    writer.writeheader()
                    writer.writerows(changed)
                self.assertEqual(self.run_cli('compare.py', KIT / 'expected.csv', out).returncode, 1, field)
            out.write_text((KIT / 'expected.csv').read_text().rsplit('\n', 2)[0] + '\n')
            self.assertEqual(self.run_cli('compare.py', KIT / 'expected.csv', out).returncode, 1)
            self.assertEqual(self.run_cli('compare.py', KIT / 'expected.csv', KIT / 'expected.csv').returncode, 0)

    def test_replay_rejects_bad_data_without_replacing_output(self):
        with tempfile.TemporaryDirectory() as tmp:
            source = Path(tmp) / 'bad.csv'
            out = Path(tmp) / 'trades.csv'
            out.write_text('preserve')
            good = (KIT / 'bars.csv').read_text()
            for bad in [good.replace('102,105,99,104', '102,100,99,104'), good.replace('2023-03-10T14:31:00Z', '2023-03-10T14:30:00Z'), good.replace(',104,12,', ',104,-12,')]:
                self.assertNotEqual(bad, good)
                source.write_text(bad)
                result = self.run_cli('replay.py', source, out)
                self.assertNotEqual(result.returncode, 0)
                self.assertEqual(out.read_text(), 'preserve')

    def test_standards_do_not_promote_known_unsafe_shortcuts(self):
        text = '\n'.join(p.read_text(encoding='utf-8') for p in ROOT.glob('*Standard.md'))
        for shortcut in ['DetectStampOffset()', 'Math.Max(1, FixedContracts)', 'TimeTradeServer() - TimeGMT()', '**< 5 seconds**', '100% deterministic', 'one bar early']:
            self.assertNotIn(shortcut, text)
        readme = (ROOT / 'README.md').read_text(encoding='utf-8')
        self.assertNotIn('guaranteed trade-for-trade parity', readme)


if __name__ == '__main__':
    unittest.main()

import sys
import unittest
from datetime import datetime, timedelta, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))
try:
    from dashboard_client import indoor_reading
except ModuleNotFoundError as error:
    if error.name != "PyQt5":
        raise
    indoor_reading = None


@unittest.skipIf(indoor_reading is None, "Dashboard requires PyQt5")
class IndoorHeaderTests(unittest.TestCase):
    def setUp(self):
        self.now = datetime(2027, 1, 1, 3, 34, tzinfo=timezone(timedelta(hours=1)))
        self.data = dict(timestamp=self.now.isoformat(), status="ok", pending=[],
                         temperature_c=19.94, humidity_percent=56.46)

    def test_only_live_values_reach_header(self):
        self.assertEqual(indoor_reading(self.data, self.now + timedelta(seconds=120)),
                         {"temperature_c": 19.94, "humidity_percent": 56.46})

    def test_invalid_or_failed_reading(self):
        self.assertEqual(indoor_reading({}, self.now), {})
        for change in (dict(status="error"), dict(timestamp="bad"), dict(temperature_c=None),
                       dict(humidity_percent=101), dict(temperature_c=float("nan"))):
            with self.subTest(change=change):
                self.assertEqual(indoor_reading({**self.data, **change}, self.now), {})

    def test_age_across_clock_change(self):
        self.data["timestamp"] = "2027-10-31T02:59:00+02:00"
        now = datetime.fromisoformat("2027-10-31T02:00:00+01:00")
        self.assertTrue(indoor_reading(self.data, now))
        self.assertEqual(indoor_reading(self.data, now + timedelta(seconds=61)), {})
        self.assertEqual(indoor_reading(self.data, now - timedelta(seconds=61)), {})

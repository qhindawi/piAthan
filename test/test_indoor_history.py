import json
import sys
import tempfile
import unittest
from datetime import datetime
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))
from indoor_history import history, MONTHS, TIMEZONE


class HistoryTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.folder = Path(directory.name)
        self.now = datetime(2028, 3, 1, 10, 4, tzinfo=TIMEZONE)

    def add(self, date, rows, sunrise="07:00", sunset="18:00"):
        year, month, day = map(int, date.split("-"))
        path = self.folder / f"{MONTHS[month-1]}.{year}.json"
        data = (json.loads(path.read_text()) if path.exists()
                else dict(year=year, month=month, days={}))
        readings = [dict(time=t, temperature_c=c, humidity_percent=h) for t, c, h in rows]
        data["days"][f"{day:02d}"] = dict(sunrise=sunrise, sunset=sunset, readings=readings)
        path.write_text(json.dumps(data))

    def view(self, mode, page=0, selected=""):
        return history(self.folder, mode, page, selected, self.now)

    def test_six_periods_with_no_files(self):
        for mode, count in enumerate([12, 24, 28, 30, 31, 12]):
            report = self.view(mode)
            self.assertEqual(len(report["points"]), count)
            self.assertFalse(report["stats"])
            self.assertFalse(report["previous"])

    def test_hourly_summary_and_holes(self):
        self.add("2028-03-01", [("09:00", 18, 60), ("09:10", 22, 50)])
        hour = self.view(0)
        self.assertEqual(hour["points"][0]["values"], [18, 60])
        self.assertEqual(hour["points"][1]["values"], [])
        self.assertEqual(self.view(1)["points"][-2]["values"], [20, 55])
        self.assertEqual(self.view(1)["stats"], [[18, 20, 22], [50, 55, 60]])

    def test_calendar_navigation(self):
        self.add("2028-02-29", [("18:00", 18, 51)])
        self.add("2028-03-01", [("03:00", 21, 60)])
        report = self.view(4, selected="2028-02")
        self.assertEqual(len(report["points"]), 29)
        self.assertTrue(report["following"])
        self.assertEqual(report["months"], ["2028-03", "2028-02"])
        self.assertEqual(self.view(4, 1)["points"], report["points"])
        self.assertEqual(self.view(3)["points"][-2]["values"], [18, 51])
        self.assertEqual(self.view(5)["points"][2]["values"], [21, 60])

    def test_solar_periods_cross_month_and_preserve_peak_humidity(self):
        self.add("2028-02-29", [("06:30", 18, 50), ("07:30", 20, 52),
                                ("12:00", 24, 40), ("18:10", 22, 55), ("23:00", 20, 60)])
        self.add("2028-03-01", [("04:00", 18, 50), ("06:30", 17, 52)])
        rows = self.view(2)["points"][-8:-4]
        self.assertEqual([r["values"] for r in rows], [[19, 51], [24, 40], [22, 55], [19, 55]])

    def test_dst_repeated_hour(self):
        self.now = datetime(2027, 10, 31, 3, 10, tzinfo=TIMEZONE)
        self.add("2027-10-31", [("02:05:00+02:00", 18, 50), ("02:05:00+01:00", 19, 51)])
        a, b = self.view(1)["points"][-3:-1]
        self.assertNotEqual(a["detail"], b["detail"])
        self.assertEqual([a["values"], b["values"]], [[18, 50], [19, 51]])

    def test_damaged_rows_and_missing_solar_times(self):
        self.add("2028-03-01", [("bad", 10, 40), ("08:00", 22, 51)], None, None)
        self.assertTrue(self.view(1)["warning"])
        self.assertEqual(self.view(1)["points"][-3]["values"], [22, 51])
        self.assertFalse(any(p["values"] for p in self.view(2)["points"]))

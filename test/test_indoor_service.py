import json
import runpy
import shutil
import sys
import tempfile
import unittest
from datetime import datetime
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))
from indoor_service import IndoorService, TZ, save


class IndoorTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        self.service = IndoorService(self.root)

    def poll(self, stamp, temp=20, rh=50):
        def read():
            if temp is None:
                raise ValueError("CRC error")
            return temp, rh
        self.service.poll(datetime.fromisoformat(stamp), read)

    def data(self, name="current"):
        return json.loads((self.root / "weather" / (name + ".json")).read_text())

    def test_service_entry_point(self):
        source = Path(__file__).resolve().parents[1] / "src/indoor_service.py"
        script = self.root / "src/indoor_service.py"
        script.parent.mkdir()
        shutil.copyfile(source, script)
        times = [datetime(2027, 1, 1, 12, i // 2, 30 * (i % 2), tzinfo=TZ)
                 for i in range(11)]
        samples = [(20 + i / 10, 55) for i in range(11)]
        with patch("datetime.datetime", wraps=datetime) as clock, \
                patch("sht31.read_sensor", side_effect=samples), \
                patch("time.sleep", side_effect=[None] * 10 + [KeyboardInterrupt]):
            clock.now.side_effect = times
            with self.assertRaises(KeyboardInterrupt):
                runpy.run_path(str(script), run_name="__main__")
        rows = self.data("history/Jan.2027")["days"]["01"]["readings"]
        self.assertEqual(len(rows), 1)
        self.assertEqual(rows[0]["samples"], 10)
        self.assertAlmostEqual(rows[0]["temperature_c"], 20.45)
        self.assertEqual(self.data()["temperature_c"], 21)

    def test_restart_and_solar_snapshot(self):
        save(self.root / "cache/today_prayer_times.json",
             {"date": "2026-12-31", "times": {"sunrise": "08:36", "Maghrib": "16:37"}})
        self.poll("2026-12-31T23:56:00+01:00", 18, 60)
        self.service = IndoorService(self.root)
        self.poll("2026-12-31T23:59:30+01:00", 22, 50)
        previous = self.data()
        self.poll("2027-01-01T00:00:00+01:00")
        # Replay a crash between the monthly write and current file replacement.
        save(self.service.path, previous)
        self.service = IndoorService(self.root)
        self.poll("2027-01-01T00:00:30+01:00")
        day = self.data("history/Dec.2026")["days"]["31"]
        self.assertEqual((day["sunrise"], day["sunset"]), ("08:36", "16:37"))
        self.assertEqual(day["readings"], [{"time": "23:55:00+01:00", "samples": 2,
                                           "temperature_c": 20, "humidity_percent": 55}])
        self.poll("2027-01-01T00:05:00+01:00")
        self.assertIsNone(self.data("history/Jan.2027")["days"]["01"]["sunrise"])

    def test_month_lengths(self):
        for date, following, file in [
            ("2027-02-28", "2027-03-01", "Feb.2027"),
            ("2028-02-29", "2028-03-01", "Feb.2028"),
            ("2028-04-30", "2028-05-01", "Apr.2028"),
            ("2028-05-31", "2028-06-01", "May.2028"),
        ]:
            for local in (date + "T23:59:30", following + "T00:00:00"):
                self.poll(datetime.fromisoformat(local).replace(tzinfo=TZ).isoformat())
            self.assertIn(date[-2:], self.data("history/" + file)["days"])

    def test_dst(self):
        self.poll("2027-03-28T01:55:00+01:00")
        self.poll("2027-03-28T03:00:00+02:00")
        self.poll("2027-03-28T03:05:00+02:00")
        self.assertEqual(len(self.data("history/Mar.2027")["days"]["28"]["readings"]), 2)
        self.poll("2027-10-31T02:00:00+02:00")
        self.poll("2027-10-31T02:00:00+01:00")
        self.poll("2027-10-31T03:00:00+01:00")
        rows = self.data("history/Oct.2027")["days"]["31"]["readings"]
        self.assertEqual([r["time"] for r in rows], ["02:00:00+02:00", "02:00:00+01:00"])

    def test_sensor_outage(self):
        self.poll("2027-01-01T09:00:00+01:00")
        with self.assertLogs(level="WARNING"):
            self.poll("2027-01-01T09:05:00+01:00", None)
        self.assertEqual(self.data()["status"], "error")
        self.assertEqual(self.data()["timestamp"], "2027-01-01T09:00:00+01:00")
        self.poll("2027-01-01T09:10:00+01:00")
        self.assertEqual(self.data()["status"], "ok")
        self.assertEqual(len(self.data("history/Jan.2027")["days"]["01"]["readings"]), 1)

    def test_corrupt_archive_preserved_and_retried(self):
        self.poll("2027-01-01T09:00:00+01:00")
        path = self.root / "weather/history/Jan.2027.json"
        path.parent.mkdir()
        path.write_text("{")
        with self.assertLogs(level="ERROR"):
            self.poll("2027-01-01T09:05:00+01:00", 22)
        self.assertEqual(path.read_text(), "{")
        self.assertEqual(self.data()["temperature_c"], 22)
        self.assertTrue(self.data()["archive_error"])
        path.rename(path.with_suffix(".bad"))
        self.poll("2027-01-01T09:10:00+01:00")
        self.assertEqual(len(self.data("history/Jan.2027")["days"]["01"]["readings"]), 2)

import json
import io
import sys
import tempfile
import unittest
from unittest.mock import patch
from datetime import datetime, timedelta, timezone
from pathlib import Path
from zoneinfo import ZoneInfo

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))
from weather_service import atomic_write, fetch_weather, location_from_config, parse_open_meteo, wait_for_refresh


class WeatherTests(unittest.TestCase):
    def test_normalizes_and_filters_forecast(self):
        payload = {"current": {"time": "2026-11-16T10:00", "temperature_2m": 9, "weather_code": 3},
                   "hourly": {"time": ["2026-11-16T10:00", "2026-11-17T00:00"],
                              "temperature_2m": [9, 7], "weather_code": [3, 61]}}
        now = datetime(2026, 11, 16, 10, tzinfo=ZoneInfo("Europe/Berlin"))
        data = parse_open_meteo(payload, {"name": "test", "latitude": 1, "longitude": 2}, now)
        self.assertEqual(len(data["hourly"]), 2)
        self.assertEqual(data["hourly"][1]["time"][:16], "2026-11-17T00:00")
        self.assertEqual(data["current"]["temperature_c"], 9)

    def test_forecast_crosses_midnight_and_preserves_dst_transition(self):
        start = datetime(2026, 10, 24, 21, tzinfo=timezone.utc)
        timestamps = [int((start + timedelta(hours=i)).timestamp()) for i in range(48)]
        payload = {"current": {"time": timestamps[0], "temperature_2m": 9, "weather_code": 3},
                   "hourly": {"time": timestamps, "temperature_2m": [9] * 48, "weather_code": [3] * 48}}
        data = parse_open_meteo(payload, {}, start)
        self.assertEqual(len(data["hourly"]), 48)
        local_times = [item["time"] for item in data["hourly"]]
        self.assertIn("2026-10-25T02:00+02:00", local_times)
        self.assertIn("2026-10-25T02:00+01:00", local_times)
        self.assertEqual(data["hourly"][1]["timestamp"] - data["hourly"][0]["timestamp"], 3600)

    def test_manual_refresh_wakes_and_consumes_request(self):
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / "refresh.request"
            path.touch()
            self.assertTrue(wait_for_refresh(5, path))
            self.assertFalse(path.exists())
            self.assertFalse(wait_for_refresh(0, path))

    def test_fetch_requests_rolling_forecast_in_unix_time(self):
        now = datetime(2026, 11, 16, 10, tzinfo=ZoneInfo("Europe/Berlin"))
        stamp = int(now.timestamp())
        payload = {"current": {"time": stamp, "temperature_2m": 9, "weather_code": 3},
                   "hourly": {"time": [stamp], "temperature_2m": [9], "weather_code": [3]}}
        with patch("weather_service.urlopen", return_value=io.BytesIO(json.dumps(payload).encode())) as opened:
            data = fetch_weather({"name": "test", "latitude": 1, "longitude": 2}, now)
        self.assertIn("forecast_hours=48", opened.call_args.args[0].full_url)
        self.assertIn("timeformat=unixtime", opened.call_args.args[0].full_url)
        self.assertEqual(data["hourly"][0]["timestamp"], stamp)

    def test_bad_forecast_rejected_before_cache_replace(self):
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / "weather.json"
            atomic_write(path, {"old": True})
            with self.assertRaises((KeyError, ValueError)):
                parse_open_meteo({}, {}, datetime.now(ZoneInfo("Europe/Berlin")))
            self.assertEqual(json.loads(path.read_text()), {"old": True})

    def test_nonfinite_location_rejected(self):
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / "config.json"
            path.write_text('{"latitude":"nan", "longitude":0}')
            with self.assertRaises(ValueError):
                location_from_config(path)

    def test_mosque_location_is_only_used_for_the_selected_mosque(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            mosque = root / "mosque.json"
            mosque.write_text(json.dumps({"latitude": 51.25, "longitude": 7.14,
                                          "name": "Wuppertal", "source_url": "mosque-a"}))
            with patch("weather_service.get_mosque_url", return_value="mosque-a"):
                self.assertEqual(location_from_config(root / "missing", mosque)["name"], "Wuppertal")
            with patch("weather_service.get_mosque_url", return_value="mosque-b"):
                with self.assertRaises(ValueError):
                    location_from_config(root / "missing", mosque)


if __name__ == "__main__":
    unittest.main()

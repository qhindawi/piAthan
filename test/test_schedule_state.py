import tempfile
import sys
import unittest
from datetime import date, datetime, timedelta
from pathlib import Path
from unittest.mock import Mock, patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))
from athan import ScheduleFetcher, ScheduleState, TIMEZONE
from calendar_manager import retry


class ScheduleStateTests(unittest.TestCase):
    def test_background_update_does_not_install_a_stale_date(self):
        day = datetime.now(TIMEZONE).date() - timedelta(days=1)
        with tempfile.TemporaryDirectory() as directory:
            manager = Mock(cache_dir=Path(directory))
            state = ScheduleState()
            worker = ScheduleFetcher(manager, state)
            worker.cycle(day, lambda: {"Fajr": "06:00"}, "test")
            self.assertIsNone(state.get(day))
            manager.schedule_status.assert_not_called()

    def test_manual_requests_use_remaining_attempts_and_keep_cache(self):
        day = datetime.now(TIMEZONE).date()
        state = ScheduleState({"Fajr": "06:00"})
        with tempfile.TemporaryDirectory() as directory:
            manager = Mock(cache_dir=Path(directory))
            worker = ScheduleFetcher(manager, state)
            def request_next(status, **details):
                if status == "retrying":
                    worker.request_path.write_text(details["request_token"], encoding="ascii")
            manager.schedule_status.side_effect = request_next
            operation = Mock(side_effect=ConnectionError("offline"))
            with patch("athan.time.sleep", side_effect=AssertionError("unexpected wait")):
                self.assertFalse(worker.cycle(day, operation, "test"))
            self.assertEqual(operation.call_count, 5)
            failures = [call.kwargs for call in manager.schedule_status.call_args_list
                        if call.args == ("retrying",)]
            self.assertEqual([item["attempt"] for item in failures], [1, 2, 3, 4])
            final = manager.schedule_status.call_args
            self.assertEqual(final.args, ("failed",))
            self.assertTrue(final.kwargs["using_cache"])
            self.assertIsNone(final.kwargs["next_retry"])
            self.assertEqual(state.get(day), {"Fajr": "06:00"})
            worker.request_path.write_text(failures[-1]["request_token"], encoding="ascii")
            self.assertFalse(worker.take_request())
            worker.request_path.write_text(final.kwargs["request_token"], encoding="ascii")
            self.assertTrue(worker.take_request())
            self.assertFalse(worker.take_request())

    def test_manual_attempt_recovers_before_next_deadline(self):
        day = datetime.now(TIMEZONE).date()
        with tempfile.TemporaryDirectory() as directory:
            manager = Mock(cache_dir=Path(directory))
            worker = ScheduleFetcher(manager, ScheduleState())
            def send_request(status, **details):
                if status == "retrying":
                    worker.request_path.write_text(details["request_token"], encoding="ascii")
            manager.schedule_status.side_effect = send_request
            updated = {"Fajr": "06:10"}
            operation = Mock(side_effect=[ConnectionError("offline"), updated])
            self.assertTrue(worker.cycle(day, operation, "test"))
            self.assertEqual(manager.schedule_status.call_args.kwargs["attempt"], 2)
            self.assertEqual(manager.schedule_status.call_args.args, ("ready",))
            self.assertEqual(worker.state.get(day), updated)

    def test_yesterday_schedule_cannot_be_read_for_today(self):
        state = ScheduleState()
        today = date(2026, 11, 16)
        state.set({"Fajr": "06:00"}, today - timedelta(days=1))
        self.assertIsNone(state.get(today))
        state.set({"Fajr": "06:01"}, today)
        self.assertEqual(state.get(today)["Fajr"], "06:01")

    def test_retry_publishes_recovery_and_attempt_count(self):
        attempts = []
        statuses = []
        def operation():
            attempts.append(1)
            if len(attempts) < 3:
                raise ConnectionError("offline")
            return {"Fajr": "06:00"}
        result = retry(operation, "test", attempts=5, interval=0,
                       on_status=lambda state, **data: statuses.append((state, data)))
        self.assertEqual(result["Fajr"], "06:00")
        self.assertEqual(statuses[-1][0], "ready")
        self.assertEqual(statuses[-1][1]["attempt"], 3)
        self.assertEqual(sum(state == "retrying" for state, _ in statuses), 2)


if __name__ == "__main__":
    unittest.main()

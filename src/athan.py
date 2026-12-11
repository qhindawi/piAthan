#!/usr/bin/env python3
"""Fetch, schedule, and command Athan playback on a Raspberry Pi."""

from __future__ import annotations

import json
import logging
import socket
import threading
import time
import uuid
from dataclasses import dataclass
from datetime import datetime, time as clock_time, timedelta
from pathlib import Path
from zoneinfo import ZoneInfo

from calendar_manager import (
    PRAYERS,
    TIMEZONE,
    YearCalendarManager,
    retry,
)


BASE_DIR = Path(__file__).resolve().parent.parent
LOG_DIR = BASE_DIR / "logs"
CACHE_DIR = BASE_DIR / "cache"
AUDIO_DIR = BASE_DIR / "audio"
CONFIG_DIR = BASE_DIR / "config"
FAJR_FIRST_ATHAN_CONFIG = CONFIG_DIR / "Fajr_first_athan.json"
CONTROL_SOCKET = CACHE_DIR / "athan-audio.sock"
FAJR_TRACK = AUDIO_DIR / "Adhan Alfajr.mp3"
OTHER_TRACK = AUDIO_DIR / "Adhan.mp3"
REFRESH_TIME = clock_time(0, 0)
VERIFY_TIME = clock_time(0, 1)
FAJR_FIRST_ATHAN_EVENT = "Fajr first Athan"


@dataclass(frozen=True)
class FajrFirstAthanSettings:
    enabled: bool = False
    minutes_before_fajr: int = 0


def load_fajr_first_athan_settings(
    path: Path = FAJR_FIRST_ATHAN_CONFIG,
) -> FajrFirstAthanSettings:
    """Load the optional reminder setting; an absent/invalid setting is disabled."""
    try:
        payload = json.loads(path.read_text(encoding="utf-8"))
        enabled = payload["enabled"]
        minutes = payload["minutes_before_fajr"]
        if not isinstance(enabled, bool):
            raise ValueError("enabled must be true or false")
        if isinstance(minutes, bool) or not isinstance(minutes, int) or minutes < 0:
            raise ValueError("minutes_before_fajr must be a non-negative integer")
        if enabled and minutes == 0:
            raise ValueError("an enabled reminder must have a positive minute offset")
        return FajrFirstAthanSettings(enabled, minutes)
    except FileNotFoundError:
        return FajrFirstAthanSettings()
    except (OSError, KeyError, TypeError, ValueError, json.JSONDecodeError) as exc:
        logging.error("Invalid %s; Fajr first Athan reminder disabled: %s", path, exc)
        return FajrFirstAthanSettings()


def config_signature(path: Path = FAJR_FIRST_ATHAN_CONFIG):
    try:
        stat = path.stat()
        return stat.st_mtime_ns, stat.st_size
    except FileNotFoundError:
        return None


def fajr_first_athan_datetime(
    schedule: dict[str, str],
    date_value,
    settings: FajrFirstAthanSettings,
) -> datetime | None:
    if not settings.enabled:
        return None
    hour, minute = map(int, schedule["Fajr"].split(":"))
    fajr_at = datetime.combine(
        date_value, clock_time(hour, minute), tzinfo=TIMEZONE
    )
    return fajr_at - timedelta(minutes=settings.minutes_before_fajr)


def configure_logging() -> None:
    LOG_DIR.mkdir(parents=True, exist_ok=True)
    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s %(levelname)s %(message)s",
        handlers=[
            logging.StreamHandler(),
            logging.FileHandler(LOG_DIR / "athan.log"),
        ],
    )


class AudioController:
    """Send commands to the separate continuous PCM audio service."""

    def wait_until_ready(self, timeout: float = 60) -> bool:
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            if CONTROL_SOCKET.exists():
                try:
                    self._send({"action": "status"})
                    return True
                except (OSError, RuntimeError):
                    pass
            time.sleep(1)
        return False

    def _send(self, request: dict) -> dict:
        message = (json.dumps(request) + "\n").encode()
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as connection:
            connection.settimeout(10)
            connection.connect(str(CONTROL_SOCKET))
            connection.sendall(message)
            response = connection.makefile(encoding="utf-8").readline()
        if not response:
            raise RuntimeError("Athan audio service returned no response")
        result = json.loads(response)
        if result.get("ok") is not True:
            raise RuntimeError(result.get("error", "Audio service rejected request"))
        return result

    def play(self, track: Path) -> None:
        self._send({"action": "play", "track": str(track)})

    def stop(self) -> None:
        self._send({"action": "stop"})

    def volume_status(self) -> dict:
        return self._send({"action": "volume_status"})["audio_output"]

    def set_volume(self, percent: float) -> dict:
        if not 0 <= percent <= 100:
            raise ValueError("volume percentage must be between 0 and 100")
        return self._send(
            {"action": "volume_set", "value": percent / 100}
        )["audio_output"]

    def step_volume(self, delta_percent: float) -> dict:
        return self._send(
            {"action": "volume_step", "delta": delta_percent / 100}
        )["audio_output"]

    def set_mute(self, muted: bool | None = None) -> dict:
        request = {"action": "volume_mute"}
        if muted is not None:
            request["muted"] = muted
        return self._send(request)["audio_output"]


class ScheduleState:
    def __init__(self, schedule: dict[str, str] | None = None):
        self.lock = threading.Lock()
        self.schedule = schedule
        self.schedule_date = datetime.now(TIMEZONE).date() if schedule else None

    def get(self, date_value=None) -> dict[str, str] | None:
        with self.lock:
            if date_value is not None and self.schedule_date != date_value:
                return None
            return dict(self.schedule) if self.schedule else None

    def set(self, schedule: dict[str, str], date_value=None) -> None:
        with self.lock:
            self.schedule = dict(schedule)
            self.schedule_date = date_value or datetime.now(TIMEZONE).date()


def prayer_datetimes(schedule: dict[str, str], date_value) -> list[tuple[str, datetime]]:
    result = []
    for prayer in PRAYERS:
        hour, minute = map(int, schedule[prayer].split(":"))
        result.append(
            (
                prayer,
                datetime.combine(
                    date_value, clock_time(hour, minute), tzinfo=TIMEZONE
                ),
            )
        )
    return result


def scheduled_events(
    schedule: dict[str, str],
    date_value,
    fajr_settings: FajrFirstAthanSettings,
) -> list[tuple[str, datetime]]:
    events = prayer_datetimes(schedule, date_value)
    reminder_at = fajr_first_athan_datetime(schedule, date_value, fajr_settings)
    if reminder_at is not None:
        events.insert(0, (FAJR_FIRST_ATHAN_EVENT, reminder_at))
    return events


def play_athan(audio: AudioController, event_name: str, track: Path | None = None) -> None:
    if track is None:
        track = FAJR_TRACK if event_name == "Fajr" else OTHER_TRACK
    if not track.is_file():
        logging.error("Audio file does not exist: %s", track)
        return
    logging.info("Playing %s: %s", event_name, track)
    try:
        audio.play(track)
        logging.info("%s command sent to continuous audio service", event_name)
    except (OSError, RuntimeError):
        logging.exception("Could not play %s", event_name)


class ScheduleFetcher:
    """One worker owns calendar I/O and the shared automatic/manual attempt budget."""

    def __init__(self, manager, state):
        self.manager = manager
        self.state = state
        self.request_path = manager.cache_dir / "schedule-refresh.request"
        self.token = None

    def take_request(self):
        claimed = self.request_path.with_suffix(".processing")
        try:
            self.request_path.replace(claimed)
            token = claimed.read_text(encoding="ascii")
            claimed.unlink()
        except FileNotFoundError:
            return False
        except (OSError, UnicodeError) as exc:
            logging.warning("Could not read schedule refresh request: %s", exc)
            return False
        return bool(self.token and token == self.token)

    def cycle(self, day, operation, label):
        # Mark each real web attempt so the dashboard can also see fast attempts
        # that start and finish between two status polls.
        if operation == self.manager.rollover_at_midnight and not self.manager.year_path(day.year).is_file():
            operation = self.manager.refresh_from_web
        fetch_started_ms = None

        def publish(status, **details):
            nonlocal fetch_started_ms
            if status == "fetching":
                fetch_started_ms = (time.time_ns() // 1_000_000
                                    if operation != self.manager.rollover_at_midnight else None)
            self.token = uuid.uuid4().hex if status != "fetching" else None
            if datetime.now(TIMEZONE).date() == day:
                cached = status != "ready" and bool(self.state.get(day))
                if status == "ready" and fetch_started_ms is not None:
                    details["last_success"] = datetime.now(TIMEZONE).isoformat()
                self.manager.schedule_status(status, using_cache=cached,
                                             request_token=self.token, fetch_started_ms=fetch_started_ms,
                                             fetch_finished_ms=(time.time_ns() // 1_000_000
                                                                if fetch_started_ms and status != "fetching" else None),
                                             **details)

        def wait_for_retry(seconds):
            deadline = time.monotonic() + seconds
            while datetime.now(TIMEZONE).date() == day:
                if self.take_request() or time.monotonic() >= deadline:
                    return True
                time.sleep(min(1, max(0, deadline - time.monotonic())))
            return False

        def fetch():
            nonlocal operation
            current = operation
            # A failed local rollover needs a fresh calendar on the next attempt.
            if current == self.manager.rollover_at_midnight:
                try:
                    return current()
                except Exception:
                    operation = self.manager.refresh_from_web
                    raise
            return current()

        result = retry(fetch, label, on_status=publish, wait_for_retry=wait_for_retry)
        if result and datetime.now(TIMEZONE).date() == day:
            self.state.set(result, day)
        return bool(result)

    def run(self):
        now = datetime.now(TIMEZONE)
        day = now.date()
        verify_due = now.time() < VERIFY_TIME
        operation = self.manager.refresh_from_web
        label = "startup year-calendar fetch"
        recovery_at = None
        while True:
            if operation is not None:
                ok = self.cycle(day, operation, label)
                # A web cycle spanning 00:01 already covers daily verification.
                if operation != self.manager.rollover_at_midnight or not ok:
                    verify_due = datetime.now(TIMEZONE).time() < VERIFY_TIME
                recovery_at = time.monotonic() + 600 if not ok and not self.state.get(day) else None
                operation = None
            now = datetime.now(TIMEZONE)
            if day != now.date():
                day = now.date()
                verify_due = True
                operation = self.manager.rollover_at_midnight
                label = "midnight calendar rollover"
            elif verify_due and now.time() >= VERIFY_TIME:
                verify_due = False
                operation = self.manager.verify_today_and_repair
                label = "daily calendar verification"
            elif self.take_request() or (recovery_at is not None and time.monotonic() >= recovery_at):
                operation = self.manager.refresh_from_web
                label = "calendar refresh"
            else:
                time.sleep(1)


def main() -> None:
    configure_logging()
    logging.info("Athan scheduler started")
    manager = YearCalendarManager(CACHE_DIR)
    state = ScheduleState(manager.load_today())
    fetcher = ScheduleFetcher(manager, state)
    threading.Thread(target=fetcher.run, daemon=True).start()

    audio = AudioController()
    if not audio.wait_until_ready():
        logging.warning("Athan audio service is not ready; playback will be retried at prayer time")

    scheduled_date = datetime.now(TIMEZONE).date()
    now = datetime.now(TIMEZONE)
    fajr_settings = load_fajr_first_athan_settings()
    fajr_config_signature = config_signature()
    if fajr_settings.enabled:
        logging.info(
            "Fajr first Athan reminder enabled: %d minutes before Fajr",
            fajr_settings.minutes_before_fajr,
        )
    else:
        logging.info("Fajr first Athan reminder disabled")
    schedule = state.get(scheduled_date)
    fired = {
        event_name
        for event_name, event_at in scheduled_events(
            schedule, scheduled_date, fajr_settings
        )
        if event_at <= now
    } if schedule else set()
    if fired:
        logging.info("Skipping already-passed prayers after startup: %s", sorted(fired))


    while True:
        now = datetime.now(TIMEZONE)

        if now.date() != scheduled_date:
            scheduled_date = now.date()
            schedule = None
            fired.clear()
            fajr_settings = load_fajr_first_athan_settings()
            fajr_config_signature = config_signature()
            logging.info("Midnight rollover started for %s", scheduled_date)

        updated_schedule = state.get(scheduled_date)
        if updated_schedule:
            if schedule is None:
                fired.update(
                    event_name for event_name, event_at in scheduled_events(
                        updated_schedule, scheduled_date, fajr_settings
                    ) if event_at <= now
                )
            schedule = updated_schedule

        current_config_signature = config_signature()
        if current_config_signature != fajr_config_signature:
            fajr_settings = load_fajr_first_athan_settings()
            fajr_config_signature = current_config_signature
            reminder_at = (fajr_first_athan_datetime(schedule, scheduled_date, fajr_settings)
                           if schedule else None)
            if reminder_at is None or reminder_at <= now:
                fired.add(FAJR_FIRST_ATHAN_EVENT)
            else:
                fired.discard(FAJR_FIRST_ATHAN_EVENT)
            logging.info(
                "Reloaded Fajr first Athan reminder: enabled=%s minutes_before_fajr=%d",
                fajr_settings.enabled,
                fajr_settings.minutes_before_fajr,
            )

        if schedule is None:
            # Never schedule yesterday's times against the new date.
            time.sleep(1)
            continue

        for event_name, event_at in scheduled_events(
            schedule, scheduled_date, fajr_settings
        ):
            if event_name not in fired and now >= event_at:
                track = OTHER_TRACK if event_name == FAJR_FIRST_ATHAN_EVENT else None
                play_athan(audio, event_name, track)
                fired.add(event_name)

        next_midnight = datetime.combine(
            scheduled_date + timedelta(days=1), REFRESH_TIME, tzinfo=TIMEZONE
        )
        next_verify = datetime.combine(scheduled_date, VERIFY_TIME, tzinfo=TIMEZONE)
        if next_verify <= now:
            next_verify = next_midnight + timedelta(minutes=1)
        future_prayers = [
            event_at
            for event_name, event_at in scheduled_events(
                schedule, scheduled_date, fajr_settings
            )
            if event_name not in fired and event_at > now
        ]
        wake_at = min([next_midnight, next_verify, *future_prayers])
        time.sleep(max(1, min(30, (wake_at - now).total_seconds())))


if __name__ == "__main__":
    main()

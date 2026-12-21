#!/usr/bin/env python3
"""Shared dashboard state and controls for the piAthan display."""

from __future__ import annotations

import json
from math import ceil
import subprocess
import sys
import threading
from tempfile import NamedTemporaryFile
from datetime import datetime
from pathlib import Path

from PyQt5.QtCore import QObject, QTimer, pyqtProperty, pyqtSignal, pyqtSlot

from dashboard_schedule import TIMEZONE, duha_target, prayer_rows
from dashboard_transport import audio_request
from quran_artwork import extract_artwork

ROOT = Path(__file__).resolve().parent.parent
SOCKET = ROOT / "cache" / "athan-audio.sock"


def read_json(path: Path) -> dict:
    try:
        value = json.loads(path.read_text(encoding="utf-8"))
        return value if isinstance(value, dict) else {}
    except (OSError, UnicodeError, ValueError):
        return {}


def weather_label(code):
    if code == 0:
        return "Clear"
    if code == 1:
        return "Mainly clear"
    if code == 2:
        return "Partly cloudy"
    if code == 3:
        return "Cloudy"
    if code in (45, 48):
        return "Fog"
    if code in (51, 53, 55, 56, 57):
        return "Drizzle"
    if code in (61, 63, 65, 66, 67, 80, 81, 82):
        return "Rain"
    if code in (71, 73, 75, 77, 85, 86):
        return "Snow"
    if code in (95, 96, 97, 99):
        return "Thunderstorm"
    return "Unknown conditions"


class DashboardBridge(QObject):
    changed = pyqtSignal()
    result = pyqtSignal(str, str)

    def __init__(self):
        super().__init__()
        self._data = {}
        self._volume_busy = False
        self._queued_volumes = {}
        self._confirmed_volumes = {}
        self._album_preview_generation = 0
        self._restart_track = None
        self._back_timer = QTimer(self)
        self._back_timer.setSingleShot(True)
        self._back_timer.setInterval(600)
        self._back_timer.timeout.connect(self._restart_if_current)
        self.result.connect(self._on_result)
        self.timer = QTimer(self)
        self.timer.timeout.connect(self.refresh)
        self.timer.start(1000)
        self.refresh()

    @pyqtProperty("QVariantMap", notify=changed)
    def data(self):
        return self._data

    @pyqtSlot()
    def refresh(self):
        now = datetime.now(TIMEZONE)
        weather = read_json(ROOT / "cache" / "weather.json")
        weather["refresh_status"] = read_json(ROOT / "cache" / "weather-refresh-status.json")
        if weather.get("fetched_at"):
            try:
                fetched = datetime.fromisoformat(weather["fetched_at"])
                if fetched.tzinfo is not None:
                    weather["age_minutes"] = max(0, int((now - fetched).total_seconds() // 60))
            except (TypeError, ValueError):
                pass
        if isinstance(weather.get("current"), dict):
            weather["current"]["condition"] = weather_label(weather["current"].get("weather_code"))
        rows = prayer_rows(ROOT / "cache", ROOT / "config" / "Fajr_first_athan.json", now)
        display_settings = read_json(ROOT / "config" / "dashboard.json")
        if display_settings.get("show_first_fajr") is False:
            for row in rows:
                row["first_athan"] = None
        next_events = []
        for row in rows:
            if row["date"] and row["time"]:
                try:
                    at = datetime.fromisoformat(row["date"] + "T" + row["time"]).replace(tzinfo=TIMEZONE)
                    next_events.append((at.timestamp(), row))
                except ValueError:
                    pass
        next_time, next_row = min(next_events, default=(None, None), key=lambda event: event[0])
        schedule = read_json(ROOT / "cache" / "today_prayer_times.json")
        duha = duha_target(schedule, read_json(ROOT / "config" / "duha_time.json"), now)
        if duha is not None:
            remaining = ceil((duha - now).total_seconds())
        else:
            remaining = max(0, int(next_time - now.timestamp())) if next_time is not None else None
        countdown = (f"{remaining // 3600:02}:{remaining // 60 % 60:02}:{remaining % 60:02}"
                     if remaining is not None else "--:--:--")
        times = schedule.get("times")
        sunrise = None
        if schedule.get("date") == now.date().isoformat() and isinstance(times, dict):
            sunrise = times.get("sunrise") or times.get("Shuruq")
        self._data = {
            **self._data,
            "clock": now.strftime("%H:%M"),
            "date": now.strftime("%d %B %Y"),
            "rows": rows,
            "nextPrayer": f"{next_row['name']}  {next_row['time']}" if next_row else "Schedule unavailable",
            "nextName": next_row["name"] if next_row else None,
            "showDuha": duha is not None,
            "countdown": countdown,
            "weather": weather,
            "schedule": schedule,
            "sunrise": sunrise,
            "status": read_json(ROOT / "cache" / "status.json"),
        }
        self.changed.emit()

    @pyqtSlot(str, str)
    def _on_result(self, key, encoded):
        result = json.loads(encoded)
        if key == "volume":
            self._volume_busy = False
            if result.get("ok"):
                self._confirmed_volumes = result["profiles"]
            result["profiles"] = {**self._confirmed_volumes, **self._queued_volumes}
            key = "audio"
            if self._queued_volumes:
                self._send_next_volume()
        if key == "audio":
            # Keep the last known player state visible during transient errors.
            result = {**self._data.get("audio", {}), **result}
        self._data = {**self._data, key: result}
        self.changed.emit()

    def _player_state(self):
        return self._data.get("audio", {}).get("quran", {})

    def _track_identity(self):
        player = self._player_state()
        return player.get("album"), player.get("track")

    def _restart_if_current(self):
        if self._restart_track == self._track_identity() and all(self._restart_track):
            self.command("quran_restart_track", {})
        self._restart_track = None

    @pyqtSlot()
    def backTapped(self):
        if self._back_timer.isActive():
            self._back_timer.stop()
            if self._restart_track == self._track_identity():
                self.command("quran_previous_track", {})
            self._restart_track = None
        else:
            self._restart_track = self._track_identity()
            self._back_timer.start()

    @pyqtSlot()
    def togglePlayback(self):
        self._back_timer.stop()
        self.command("quran_pause" if self._player_state().get("playing") else "quran_play", {})

    @pyqtSlot()
    def nextTrack(self):
        self._back_timer.stop()
        self.command("quran_next", {})

    @pyqtSlot()
    def cycleRepeat(self):
        self.command("quran_cycle_repeat_mode", {})

    @pyqtSlot()
    def toggleSleepTimer(self):
        action = "quran_timer_cancel" if self._player_state().get("timer_active") else "quran_timer_start"
        self.command(action, {})

    @pyqtSlot(str, "QVariantMap")
    def command(self, action, arguments):
        if action == "volume_profile_set":
            profile = arguments["profile"]
            self._queued_volumes[profile] = arguments["value"]
            audio = self._data.get("audio", {})
            profiles = {**audio.get("profiles", {}), profile: arguments["value"]}
            self._data = {**self._data, "audio": {**audio, "profiles": profiles}}
            self.changed.emit()
            if not self._volume_busy:
                self._send_next_volume()
        elif action == "volume_profiles_status":
            if not self._volume_busy:
                self._send_next_volume()
        else:
            self._send_audio(action, arguments, "audio")

    def _send_next_volume(self):
        # Serialize writes and keep only the latest drag position per profile.
        self._volume_busy = True
        if self._queued_volumes:
            profile = next(iter(self._queued_volumes))
            self._send_audio("volume_profile_set",
                             {"profile": profile, "value": self._queued_volumes.pop(profile)}, "volume")
        else:
            self._send_audio("volume_profiles_status", {}, "volume")

    def _send_audio(self, action, arguments, result_key):
        def worker():
            try:
                result = audio_request(SOCKET, {"action": action, **dict(arguments)})
            except (OSError, RuntimeError, ValueError) as exc:
                result = {"ok": False, "error": str(exc)}
            self.result.emit(result_key, json.dumps(result))
        threading.Thread(target=worker, daemon=True).start()

    @pyqtSlot(str, result=bool)
    def requestScheduleRefresh(self, token):
        if not token:
            return False
        cache = ROOT / "cache"
        temp = None
        try:
            with NamedTemporaryFile("w", dir=cache, encoding="ascii", delete=False) as out:
                temp = Path(out.name)
                out.write(token)
            temp.replace(cache / "schedule-refresh.request")
            return True
        except OSError as exc:
            print(f"Could not request schedule refresh: {exc}", file=sys.stderr, flush=True)
            return False
        finally:
            if temp is not None:
                temp.unlink(missing_ok=True)

    @pyqtSlot(result=bool)
    def requestWeatherRefresh(self):
        try:
            path = ROOT / "cache" / "weather-refresh.request"
            path.parent.mkdir(parents=True, exist_ok=True)
            path.touch()
            return True
        except OSError as exc:
            print(f"Could not request weather refresh: {exc}", file=sys.stderr, flush=True)
            return False

    @pyqtSlot(str)
    def previewAlbumArtwork(self, album):
        self._album_preview_generation += 1
        generation = self._album_preview_generation
        library = self._data.get("audio", {}).get("library", {})
        groups = library.get("albums", []) if isinstance(library, dict) else []
        group = next((item for item in groups if item.get("folder") == album), None)
        root = library.get("root") if isinstance(library, dict) else None
        if not group or not isinstance(root, str):
            self.result.emit("album_preview", json.dumps({"album": album, "artwork": None}))
            return
        tracks = [item.get("path") for item in group.get("tracks", [])]
        def worker():
            artwork = None
            try:
                root_path = Path(root).resolve()
                album_path = (root_path / album).resolve()
                if album_path.parent != root_path:
                    raise ValueError("Album folder is outside the Qur'an root")
                for track in tracks:
                    if generation != self._album_preview_generation:
                        return
                    if not isinstance(track, str):
                        continue
                    path = Path(track).resolve()
                    if path.parent != album_path or not path.is_file():
                        continue
                    result = extract_artwork(path, ROOT / "cache" / "artwork")
                    if result:
                        artwork = str(result)
                        break
            except (OSError, ValueError, RuntimeError, subprocess.TimeoutExpired) as exc:
                print(f"Could not preview album artwork: {exc}", file=sys.stderr, flush=True)
            if generation == self._album_preview_generation:
                self.result.emit("album_preview", json.dumps({"album": album, "artwork": artwork}))
        threading.Thread(target=worker, daemon=True).start()

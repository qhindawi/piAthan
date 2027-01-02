"""Poll the indoor SHT31 and retain completed five-minute averages by local month."""

import json
import logging
import os
import tempfile
import time
from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo

from sht31 import read_sensor


ROOT = Path(__file__).resolve().parents[1]
TZ = ZoneInfo("Europe/Berlin")
MONTHS = "Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec".split()
POLL_SECONDS = 30
INTERVAL = 300


def save(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    stream = tempfile.NamedTemporaryFile("w", dir=path.parent, encoding="utf-8", delete=False)
    temp = Path(stream.name)
    try:
        with stream:
            json.dump(data, stream, allow_nan=False, separators=(",", ":"))
        os.replace(temp, path)
    finally:
        temp.unlink(missing_ok=True)


def load(path, default):
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except FileNotFoundError:
        return default


def solar_times(root, day):
    try:
        calendar = load(root / "cache/today_prayer_times.json", {})
        if calendar.get("date") == day:
            times = calendar["times"]
            return {"sunrise": times.get("sunrise"), "sunset": times.get("Maghrib")}
    except (OSError, ValueError, KeyError, AttributeError):
        logging.warning("Could not read the prayer calendar")
    return {"sunrise": None, "sunset": None}


def archive(root, bucket):
    start = datetime.fromtimestamp(bucket["start"], TZ)
    path = root / "weather/history" / f"{MONTHS[start.month - 1]}.{start.year}.json"
    month = load(path, {"year": start.year, "month": start.month, "timezone": TZ.key,
                        "sensor": "SHT31-D", "interval_minutes": 5, "days": {}})
    if (month["year"], month["month"]) != (start.year, start.month):
        raise ValueError(f"Unexpected month in {path}")
    day = month["days"].setdefault(start.strftime("%d"), {"readings": []})
    for key in ("sunrise", "sunset"):
        if not day.get(key):
            day[key] = bucket.get(key)
    # Include the UTC offset to distinguish the two 02:00 hours in autumn.
    clock = start.isoformat().split("T")[1]
    rows = day["readings"]
    if any(row["time"] == clock for row in rows):
        return  # A restart after the archive write can replay the last bucket.
    count = bucket["count"]
    rows.append({"time": clock, "samples": count,
                 "temperature_c": round(bucket["temp_sum"] / count, 2),
                 "humidity_percent": round(bucket["rh_sum"] / count, 2)})
    save(path, month)


class IndoorService:
    def __init__(self, root=ROOT):
        self.root = root
        self.path = root / "weather/current.json"
        try:
            self.state = load(self.path, {})
            if not isinstance(self.state, dict) or not isinstance(self.state.get("pending", []), list):
                raise ValueError("Invalid indoor state")
        except ValueError:
            logging.exception("Invalid current file, resuming with new measurements")
            self.state = {}
        self.state.update(sensor="SHT31-D", address="0x44")
        self.pending = self.state.setdefault("pending", [])

    def poll(self, now, reader=read_sensor):
        now = now.astimezone(TZ)
        stamp = now.isoformat(timespec="seconds")
        start = int(now.timestamp()) // INTERVAL * INTERVAL
        self.state["last_attempt"] = stamp
        try:
            temp, rh = reader()
        except (OSError, ValueError) as error:
            self.state.update(status="error", last_error=str(error))
            logging.warning("Indoor sensor: %s", error)
        else:
            self.state.update(status="ok", last_error=None, timestamp=stamp,
                              temperature_c=round(temp, 2), humidity_percent=round(rh, 2))
            if not self.pending or self.pending[-1]["start"] != start:
                self.pending.append({"start": start, "count": 0, "temp_sum": 0, "rh_sum": 0,
                                     **solar_times(self.root, now.date().isoformat())})
            bucket = self.pending[-1]
            bucket["count"] += 1
            bucket["temp_sum"] += temp
            bucket["rh_sum"] += rh

        # Keep unfinished sums across restarts. A failed archive must never
        # replace a damaged month with an empty file or stop live measurements.
        self.state["archive_error"] = None
        while self.pending and self.pending[0]["start"] < start:
            try:
                archive(self.root, self.pending[0])
            except (OSError, ValueError, KeyError, TypeError, AttributeError) as error:
                self.state["archive_error"] = str(error)
                logging.error("Indoor archive: %s", error)
                break
            self.pending.pop(0)
        save(self.path, self.state)


def main():
    service = IndoorService()
    while True:
        try:
            service.poll(datetime.now(TZ))
        except OSError:
            logging.exception("Could not publish indoor measurements")
        time.sleep(POLL_SECONDS - time.time() % POLL_SECONDS)


if __name__ == "__main__":
    main()

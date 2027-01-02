"""Read the indoor recorder's monthly archives for the Classic dashboard."""
from bisect import bisect_left
from datetime import date, datetime, timedelta
import json
from statistics import mean

from dashboard_schedule import TIMEZONE

MONTHS = "Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec".split()
DAY = timedelta(days=1)


def month_start(day, step=0):
    year, month = divmod(day.year * 12 + day.month - 1 + step, 12)
    return date(year, month + 1, 1)


def epoch(day, clock="00:00"):
    value = datetime.fromisoformat(f"{day}T{clock}")
    if value.tzinfo is None:
        value = value.replace(tzinfo=TIMEZONE)
    return int(value.timestamp())


def windows(mode, page, now, selected):
    """Produce half-open time ranges. Use elapsed hours but local calendar days."""
    today = now.date()
    if mode in (0, 1):
        step, count = (300, 12) if mode == 0 else (3600, 24)
        end = (int(now.timestamp()) // step + mode - page * count) * step
        start = end - count * step
        first = datetime.fromtimestamp(start, TIMEZONE)
        last = datetime.fromtimestamp(end - 1, TIMEZONE)
        if mode == 1 and page == 0:
            last = now
        title = first.strftime("%d %b %H:%M") + " – " + last.strftime("%d %b %H:%M")
        bins = []
        for tick in range(start, end, step):
            local = datetime.fromtimestamp(tick, TIMEZONE)
            bins.append((tick, tick + step, local.strftime("%H:%M"), local.strftime("%d %b %H:%M %Z")))
        return title, bins
    if mode in (2, 3):
        length = 7 if mode == 2 else 30
        first = today - DAY * (length * (page + 1) - 1)
        dates = [first + DAY * i for i in range(length + 1)]
        title = first.strftime("%d %b %Y") + " – " + (dates[-1] - DAY).strftime("%d %b %Y")
    else:
        base = date.fromisoformat(selected + "-01") if selected else today
        if mode == 4:
            first = month_start(base, -page)
            dates = [first + DAY * i for i in range((month_start(first, 1) - first).days + 1)]
            title = first.strftime("%B %Y")
        else:
            first = date(base.year - page, 1, 1)
            dates = [month_start(first, i) for i in range(13)]
            title = str(first.year)
    fmt = "%b" if mode == 5 else "%d"
    return title, [(epoch(a), epoch(b), a.strftime(fmt), a.strftime("%b %Y" if mode == 5 else "%d %b"))
                   for a, b in zip(dates, dates[1:])]


def read_month(path, day, values, solar):
    data = json.loads(path.read_text(encoding="utf-8"))
    if (data["year"], data["month"]) != (day.year, day.month):
        raise ValueError("Wrong archive date")
    damaged = False
    for key, block in data["days"].items():
        try:
            local = day.replace(day=int(key))
        except ValueError:
            damaged = True
            continue
        if not isinstance(block, dict) or not isinstance(block.get("readings"), list):
            damaged = True
            continue
        for name in ("sunrise", "sunset"):
            if block.get(name):
                try:
                    solar[local, name] = epoch(local, block[name])
                except ValueError:
                    damaged = True
        for row in block["readings"]:
            try:
                stamp = epoch(local, row["time"])
                temp, rh = float(row["temperature_c"]), float(row["humidity_percent"])
            except (TypeError, KeyError, ValueError, OverflowError):
                damaged = True
                continue
            if -40 <= temp <= 125 and 0 <= rh <= 100:
                values[stamp] = (temp, rh)
            else:
                damaged = True
    return damaged


def history(folder, mode, page, selected, now):
    files = {}
    for path in folder.glob("*.json"):
        try:
            name, year = path.stem.split(".")
            key = date(int(year), MONTHS.index(name) + 1, 1)
        except ValueError:
            continue
        if key <= now.date():
            files[key] = path
    title, bins = windows(mode, page, now, selected)
    start, end = bins[0][0], bins[-1][1]
    values, solar = {}, {}
    warning = ""
    for month, path in files.items():
        margin = 86400 if mode == 2 else 0
        if epoch(month) >= end + margin or epoch(month_start(month, 1)) <= start - margin:
            continue
        try:
            if read_month(path, month, values, solar):
                warning = "Some archive data unavailable"
        except (OSError, ValueError, TypeError, AttributeError, KeyError, OverflowError):
            warning = "Some archive data unavailable"
    stamps = sorted(t for t in values if t <= now.timestamp())

    def between(a, b):
        return [values[t] for t in stamps[bisect_left(stamps, a):bisect_left(stamps, b)]]

    points = []
    def add(label, detail, a, b, peak=False):
        rows = between(a, b) if a is not None and b is not None else []
        if rows and a < now.timestamp() < b:
            detail += " · partial"
        pair = None
        if rows:
            pair = max(rows, key=lambda x: x[0]) if peak else list(map(mean, zip(*rows)))
        points.append({"label": label, "detail": detail, "values": list(pair) if pair else []})

    for a, b, label, detail in bins:
        if mode != 2:
            add(label, detail, a, b)
            continue
        day = datetime.fromtimestamp(a, TIMEZONE).date()
        rise, sunset = solar.get((day, "sunrise")), solar.get((day, "sunset"))
        tomorrow = solar.get((day + DAY, "sunrise"))
        add(day.strftime("%a"), detail + " · Sunrise", rise and rise - 3600, rise and rise + 3600)
        add("", detail + " · Day peak", rise, sunset, True)
        add("", detail + " · Sunset", sunset and sunset - 3600, sunset and sunset + 3600)
        if sunset and tomorrow and tomorrow > sunset:
            margin = min(3600, (tomorrow - sunset) // 3)
            add("", detail + " · Night", sunset + margin, tomorrow - margin)
        elif sunset and day == now.date() and now.timestamp() > sunset + 3600:
            # Tomorrow's archive does not exist until after midnight.
            add("", detail + " · Night", sunset + 3600, b)
        else:
            add("", detail + " · Night", None, None)
    # Summaries describe the underlying five-minute averages, even in year view.
    stats = [[min(col), mean(col), max(col)] for col in zip(*between(start, end))]
    return dict(title=title, points=points, stats=stats, warning=warning,
                months=[m.strftime("%Y-%m") for m in sorted(files, reverse=True)],
                previous=bool(files and start > epoch(min(files))),
                following=page > 0 or (mode >= 4 and end <= now.timestamp()))

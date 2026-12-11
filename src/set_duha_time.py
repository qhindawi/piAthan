#!/usr/bin/env python3
"""Configure the dashboard countdown to sunrise plus a waiting period."""

import argparse
import json
from pathlib import Path
from tempfile import NamedTemporaryFile

from set_Fajr_first_athan import parse_enabled, parse_minutes


CONFIG_PATH = Path(__file__).resolve().parents[1] / "config" / "duha_time.json"


def save_settings(enabled, minutes, path=CONFIG_PATH):
    path.parent.mkdir(parents=True, exist_ok=True)
    with NamedTemporaryFile("w", dir=path.parent, encoding="utf-8", delete=False) as out:
        temp = Path(out.name)
    try:
        temp.write_text(json.dumps({"enabled": enabled, "minutes_after_sunrise": minutes},
                                   indent=2) + "\n", encoding="utf-8")
        temp.replace(path)
    finally:
        temp.unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("state", nargs="?", help="on or off")
    parser.add_argument("minutes", nargs="?", help="whole minutes after sunrise")
    args = parser.parse_args()
    try:
        enabled = parse_enabled(args.state or input("Duha countdown (on/off): "))
        minutes = 0
        if enabled:
            minutes = parse_minutes(args.minutes or input("Minutes after sunrise: "), enabled)
        save_settings(enabled, minutes)
    except (ValueError, OSError) as exc:
        parser.exit(2, f"{exc}\n")
    status = f"enabled, {minutes} minutes after sunrise" if enabled else "disabled"
    print(f"Duha countdown {status}. Saved to {CONFIG_PATH}.")


if __name__ == "__main__":
    main()

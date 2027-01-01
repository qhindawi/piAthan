import sys
import unittest
from datetime import date, timedelta
from io import BytesIO
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))
import calendar_manager as calendar


def annual_text(year):
    day = date(year, 1, 1)
    rows = ["Fajr Shur\u00fbq Dhuhr Asr Maghrib Isha"]
    while day.year == year:
        note = "Friday / Salat al-jumua 13:30" if day.weekday() == 4 else ""
        rows.append(f"{day} {note} 06:59 08:25 12:30 14:08 16:27 17:57")
        day += timedelta(days=1)
    return "\n".join(rows)


class PublishedCalendarTests(unittest.TestCase):
    def test_current_page_without_inline_calendar_uses_matched_pdf(self):
        year = calendar.datetime.now(calendar.TIMEZONE).year
        with patch.object(calendar, "urlopen", return_value=BytesIO(b"let latitude = 51.252; let longitude = 7.137;")), \
             patch.object(calendar, "get_mosque_url", return_value=calendar.DEFAULT_MAWAQIT_URL), \
             patch.object(calendar.MawaqitPdfHijriProvider, "from_config") as provider:
            provider.return_value.fetch_text.return_value = annual_text(year)
            days = calendar.fetch_year_calendar()
            provider.return_value.fetch_text.assert_called_once_with(year)
        self.assertEqual(len(days), (date(year + 1, 1, 1) - date(year, 1, 1)).days)
        self.assertEqual(days.location["latitude"], 51.252)
        self.assertEqual(days[f"{year}-01-01"]["sunrise"], "08:25")

    def test_friday_and_repeated_month_boundary(self):
        duplicate = "2026-03-01 Sunday 06:59 08:25 12:30 14:08 16:27 17:57"
        text = annual_text(2026) + "\n" + duplicate
        days = calendar.parse_pdf_calendar(text, 2026)
        self.assertEqual(days["2026-12-11"]["Dhuhr"], "12:30")
        with self.assertRaisesRegex(ValueError, "Conflicting"):
            calendar.parse_pdf_calendar(text.replace(duplicate, duplicate.replace("14:08", "14:09")), 2026)

    def test_incomplete_or_wrong_year_rejected(self):
        text = annual_text(2028)
        self.assertEqual(len(calendar.parse_pdf_calendar(text, 2028)), 366)
        for incomplete, year in [(text.rsplit("\n", 1)[0], 2028), (text, 2027)]:
            with self.assertRaisesRegex(ValueError, "Incomplete"):
                calendar.parse_pdf_calendar(incomplete, year)

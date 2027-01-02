# piAthan project history and conversation instructions

This file records the project decisions and implementation history that future
contributors and coding assistants should read before changing the project.

## Project purpose

piAthan runs a prayer-time scheduler and audio service on a Raspberry Pi. It
fetches prayer schedules from the configured Mawaqit mosque page, stores local
calendar and status data, plays Athan audio through a persistent PipeWire
stream, and provides a touchscreen dashboard on the physical HDMI display.

The dashboard also provides Qur'an playback, album and track selection, volume
controls, a playback timer, weather information, sunrise information, Hijri
date information, fetch status, retry feedback and touch-friendly popups.

## Architecture history

### Prayer schedule and calendar

- Prayer times were moved into a yearly calendar workflow with local JSON
  storage.
- The scheduler updates today's prayer file from the rolling annual calendar.
- Sunrise and Hijri values are stored with the schedule when the provider makes
  them available.
- The scheduler retries failed fetches five times at ten-minute intervals.
- Cached times remain available while fetching is unavailable.
- Fetch state, retry information, errors and cached-data state are published in
  `cache/status.json`.
- A manual retry control was added to the dashboard. It is visible when a fetch
  needs attention.
- At the 2027 rollover, Mawaqit's PDF URL without a year returned a 2026
  calendar. The provider now requests the target year explicitly for both
  prayer times and Hijri dates, and removes any month filter.

### Audio

- Athan playback was separated into `athan-audio.service` so a continuous
  PipeWire PCM stream can remain available between prayers.
- Bluetooth sink changes and HDMI sink routing were handled through the audio
  device configuration and stream routing code.
- Qur'an playback uses the same audio service rather than starting a separate
  player from the dashboard.
- Qur'an controls support play, pause, restart, previous, next, seeking, repeat
  current track, repeat album and stop at the final track.
- The dashboard uses separate Athan and Qur'an volume profiles.
- Seek behavior was changed to keep the slider stable while dragging and send
  one seek request when the user releases it.

### First Fajr Athan and Duha

- The optional first Fajr Athan is configured through
  `config/Fajr_first_athan.json` and can be enabled with a minutes-before-Fajr
  value.
- Duha is configured separately and is shown after Fajr until the configured
  Duha time. The countdown then follows the regular prayer schedule.

### Dashboard history

- The original touchscreen dashboard was built with Qt Quick and QML.
- The dashboard gained weather, Qur'an, timer and volume popups while retaining
  the existing service and socket contracts.
- The dashboard was made independent of an open terminal through a user
  systemd service.
- Physical HDMI output and virtual VNC output were configured separately.
- An HTML Classic renderer and layout/theme picker were trialed. The HTML
  rebuild changed the player appearance and replaced the QML timer wheels and
  library dropdowns. Its repeated popup rebuilding could interrupt selection.
- The pre-rebuild QML dashboard was restored at the user's request. The HTML
  renderer and both pickers were removed. The dashboard client again owns the
  state and command bridge. The year-boundary calendar fix was retained.
- The indoor service uses `src/sht31.py` independently of the outdoor weather
  service. See the 2027-01-01 indoor climate monitoring entry below.

## Current source of truth

The main runtime files are:

- `src/athan.py` for scheduling and prayer playback requests
- `src/calendar_manager.py` for Mawaqit fetching and calendar persistence
- `src/athan_audio.py` for the persistent audio service and Qur'an playback
- `src/audio_device.py` for sink and volume handling
- `src/dashboard_client.py` for dashboard state and command forwarding
- `src/dashboard.qml` for the Qt dashboard shell and popup loading
- `src/HomeScreen.qml` for the QML Classic home screen
- `src/DateIcon.qml`, `src/PrayerIcon.qml`, and `src/WeatherIcon.qml` for icons
- `user-services/piathan-dashboard.service` for the graphical dashboard
- `athan.services/athan.service` and `athan.services/athan-audio.service` for
  the scheduler and audio services

The scheduler and audio service remain the source of truth for scheduling and
playback. Dashboard code must not duplicate prayer scheduling or create a
second audio process.

## Current testing state

After restoring QML Classic, the local Python suite ran 66 tests with one
skipped. On the Pi, the restored dashboard and Athan scheduler and audio
services were active. A physical-display screenshot showed the classic layout,
gold playback bar and centered controls. Touch interactions, popup closing,
timer wheels and album selection still need hands-on verification.

For the year-boundary fix, the calendar and Hijri provider tests passed locally.
The published 2027 PDF parsed as 365 prayer dates and 365 Hijri dates. Deployment
and operation on the Pi were not verified in this conversation.

## Open work

- Verify the uncommitted QML dashboard changes locally and on the Pi, including
  popups, touch input, physical display, VNC, cached data and audio controls.
- Confirm the year-boundary fix is deployed and fetching on the Pi.
- Implement the later modern dashboard designs after Classic is stable.
- Keep installation and deployment scripts aligned with the dashboard.

## Rules for future changes

- Read this file, `README.md`, `dashboard.md` and the relevant source files
  before changing the dashboard or service architecture.
- Treat the latest user-approved behavior as authoritative. Preserve existing
  behavior unless the current request changes it.
- Keep scheduling in the scheduler, playback in `athan-audio.service`, and UI
  state and commands in the dashboard bridge.
- Prefer small, reversible changes. Do not delete fallback files until the
  replacement has been tested through the normal entry point.
- Test the affected Python modules and load the dashboard after QML or HTML
  changes.
- Record meaningful approved changes in this file after the work is completed.

## Suggested instructions for a new coding conversation

Use the following block at the start of a new project conversation.

```text
Work in the piAthan project. Read PROJECT_HISTORY.md, README.md and dashboard.md
before making changes. Use the current source tree as the source of truth and
preserve existing scheduler, audio-service and dashboard behavior unless I
explicitly request a behavior change.

This conversation covers one topic only: <topic>. Do not start unrelated UI,
audio, deployment or calendar work unless I ask for it. If the topic depends on
another unfinished change, identify that dependency before editing files.

First inspect the relevant files and report the affected entry points. Then
make the smallest complete implementation, test it through its normal entry
point, and report changed files, tests, and anything that still needs Pi
verification.

Before updating PROJECT_HISTORY.md, show me the proposed history entry. Update
the file only after I approve that entry. Keep the entry short and include the
date, approved behavior, changed files, tests, and remaining Pi verification.
```

## Suggested instructions for the project owner

At the end of a conversation, ask for a history update with a concrete entry.
The assistant should display the proposed text first. After approval, it may
append the entry under the relevant section and update the current testing or
open-work sections when necessary.

For a new topic, start a new conversation and use the topic-specific instruction
block above. Include the relevant file paths and the desired acceptance test.
This keeps unrelated UI experiments, audio fixes and deployment work from being
mixed into one change.

## Approved history updates

- 2027-01-01: Fixed calendar fetching across the year boundary by explicitly
  selecting the target year in the public Mawaqit PDF for prayer and Hijri
  dates. Changed `src/calendar_manager.py`, `src/hijri_provider.py` and their
  tests. Local provider and calendar tests passed; the actual 2027 PDF parsed
  with 365 dates for each. Pi deployment and service verification remain open.

- 2027-01-01 (Pi local date): Restored the pre-rebuild QML Classic dashboard
  and removed the HTML renderer, layout picker and theme picker. Restored
  `src/dashboard_client.py`, `src/dashboard.qml`, `src/HomeScreen.qml`,
  `src/WeatherPopup.qml` and the DateIcon, PrayerIcon and WeatherIcon QML
  components. Removed ClassicWeb, DashboardIcon, dashboard_bridge and
  classic_web files. Deployed the restored files to the Pi, removed the
  renderer setting and restarted the dashboard. The dashboard and Athan
  services were active, and a screenshot confirmed the restored layout.
  Local suite: 66 tests, one skipped. Touch and popup behavior remain to be
  checked on the screen. The calendar year-boundary fix was preserved.

### 2027-01-01 — Indoor climate monitoring

Installed and verified the SHT31-D temperature and humidity sensor on Raspberry
Pi I²C bus 1 at address 0x44.

Implemented and deployed `athan-indoor.service` as an independent systemd
service with automatic startup and failure recovery.

- Measurements every 30 seconds in `weather/current.json`.
- Permanent five-minute averages in `weather/history/Mon.YYYY.json`.
- Daily sunrise and sunset captured from the existing MAWAQIT calendar.
- Europe/Berlin timezone, leap years, month boundaries and daylight-saving
  transitions supported.
- Runtime weather measurements excluded from Git.

Added `src/sht31.py`, `src/indoor_service.py`, `athan.services/athan-indoor.service`,
`test/test_sht31.py` and `test/test_indoor_service.py`. Updated `.gitignore`.

All 10 targeted local tests passed. Live Pi measurements, service operation and
monthly archive creation were verified. Startup after an actual reboot remains
unverified.

**Next work** includes implementing the indoor climate dashboard header and
historical graph popup using the approved Classic design, with synchronized
temperature and humidity graphs, minimum/average/maximum statistics, selectable
historical periods and permanent monthly archive access.

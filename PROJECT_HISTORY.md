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
- The project began moving to a shared dashboard structure. `DashboardBridge`
  owns the dashboard snapshot and forwards commands to the existing services.
- `ClassicWeb.qml` and `src/classic_web/` now provide an optional local HTML
  Classic renderer through Qt WebChannel.
- The HTML renderer includes the Classic home screen, weather popup, Qur'an
  selection popup, timer popup and volume popup.
- Date, prayer and weather drawing functions are shared in
  `src/classic_web/icons.js`. QML uses `src/DashboardIcon.qml` as its adapter.
- The obsolete `DateIcon.qml`, `PrayerIcon.qml` and `WeatherIcon.qml` wrappers
  were removed.
- The HTML renderer is selected with `classic_renderer: "html"` in the local
  `config/dashboard.json`. The QML renderer remains available as a fallback
  while the Pi trial is in progress.

## Current source of truth

The main runtime files are:

- `src/athan.py` for scheduling and prayer playback requests
- `src/calendar_manager.py` for Mawaqit fetching and calendar persistence
- `src/athan_audio.py` for the persistent audio service and Qur'an playback
- `src/audio_device.py` for sink and volume handling
- `src/dashboard_bridge.py` for dashboard state and command forwarding
- `src/dashboard.qml` for the Qt dashboard shell and fallback popup loading
- `src/HomeScreen.qml` for the QML Classic home screen
- `src/ClassicWeb.qml` and `src/classic_web/` for the optional HTML Classic
  renderer
- `src/DashboardIcon.qml` and `src/classic_web/icons.js` for shared icons
- `user-services/piathan-dashboard.service` for the graphical dashboard
- `athan.services/athan.service` and `athan.services/athan-audio.service` for
  the scheduler and audio services

The scheduler and audio service remain the source of truth for scheduling and
playback. Dashboard code must not duplicate prayer scheduling or create a
second audio process.

## Current testing state

The local Python suite has 60 tests with one skipped test. The QML dashboard
loads in an offscreen Qt test. The HTML Classic renderer was smoke-tested with
simulated playback commands including play, next, seek, repeat and timer start.

The HTML renderer still needs testing on the Raspberry Pi with the actual Qt
WebEngine packages, physical HDMI display, touch input, VNC session, audio
service and cached project data.

## Open work

- Complete the Pi trial beside the old installation and verify rollback.
- Confirm Qt WebEngine and QtWebChannel availability on the Pi.
- Test every HTML popup with real cached weather, Qur'an library and timer data.
- Compare the HTML Classic home with the current QML Classic layout on the
  physical display.
- Remove the QML popup fallback only after the HTML renderer has passed the Pi
  trial and the fallback is no longer required.
- Implement the later modern dashboard designs after Classic is stable.
- Keep installation and deployment scripts aligned with the selected renderer.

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

No post-creation entries have been approved yet. The sections above describe
the project state that existed when this file was created.

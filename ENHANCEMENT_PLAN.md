# Enhancement plan and work history

The implementation lives in `src/`, systemd units live in `athan.services/`,
and the project is installed as one folder in the Pi user's home directory.

## Work history

1. The Mawaqit page was inspected and the embedded `confData` JSON was selected as the data source. It contains the daily times and the yearly calendar.
2. The original daily cache was found to be vulnerable to stale values. The implementation was changed to parse the yearly calendar and derive the current day from it.
3. Scheduler and audio responsibilities were separated into `src/athan.py` and `src/athan_audio.py`.
4. MPV-based playback was replaced by one persistent PipeWire playback stream. FFmpeg decodes each MP3 to PCM, while `pw-cat` remains alive and receives silence between announcements.
5. The test program was changed to use the real audio-service socket rather than creating a second playback process.
6. Option 2 was selected: the yearly cache is a rolling remainder of the current calendar. At midnight, yesterday and earlier entries are deleted.
7. The current implementation now refreshes on service startup, rolls the cache at midnight, verifies the current day at 00:01, and retries network operations five times at ten-minute intervals.
8. A non-leap-year compatibility issue was found: Mawaqit includes a February 29 template entry in 2026. The parser now skips only that invalid optional date during non-leap years.
9. An optional first-Fajr reminder was added. Its independent setting is stored in `config/Fajr_first_athan.json`, and it uses the existing continuous audio path with `Adhan.mp3`.
10. PipeWire sink monitoring was added after a failure showed that the persistent stream remained routed to built-in headphones when the Echo was unavailable at service startup. The service now moves the same stream to the configured Echo sink when it appears.
11. Audio-output selection was added through `src/setting_audio_device.py`. The selected device and playback profile are saved in `config/audio_output.json`; the continuous audio service reloads this file without a service restart.
12. Automatic Bluetooth playback-profile activation was enabled as requested. When the selected device exists without a playback sink during an Athan request, `athan_audio.py` uses `wpctl set-profile`, waits for the sink, and moves the existing continuous stream. The Bluetooth stack may announce the connection during this operation; activation is not attempted during ordinary service startup.
13. `deploy_project.py` now bounds systemd commands to 15 seconds per attempt, retries them up to five times, and stops immediately after a failed daemon reload, enable, or restart.
14. The public Mawaqit PDF fallback now requests the target year explicitly for prayer and Hijri data. A yearless URL had returned 2026 at the start of 2027; the 2027 PDF was locally verified to contain a complete year.

## Next enhancement: screen/status integration

When a screen is added, implement a status publisher without coupling the screen to the scheduler internals.

### Required work

1. Add a small status JSON file, for example `cache/status.json`, updated after every fetch attempt.
2. Include `state`, `last_success`, `last_error`, `attempt`, `max_attempts`, `next_retry`, and `using_cache`.
3. Publish states such as `starting`, `fetching`, `ready`, `retrying`, `using_cached_times`, and `failed`.
4. Display a clear message when the first fetch fails, including the next retry time.
5. After the fifth failure, display that the fetch failed completely and that the system will continue using valid cached times when available.
6. Clear the error state after the next successful fetch.
7. Add a screen test that simulates each state without requiring internet access.
8. Add a dashboard setting to show or hide the first-Fajr reminder time. The dashboard should read the reminder configuration and calculated time, but this display preference must not alter whether the reminder is enabled.

## Other planned improvements

- Add a service health check that confirms the Unix socket is responsive and the `pw-cat` process is alive.
- Add atomic JSON writes (`temporary file` then `replace`) so a power loss cannot leave a partially written cache.
- Add a small command-line status tool for the current schedule, last fetch, retry state, and audio state.
- Add optional alert logging when no valid cached schedule exists.
- Add tests for December 31 to January 1 rollover and daylight-saving-time transitions.
- Consider a configurable location/timezone instead of project constants.
- Add an installation/update script once the Pi deployment layout is stable.
- Make automatic Bluetooth playback-profile activation an explicit user opt-in setting. The current implementation enables it by default in `audio_output.json` because the user requested automatic activation for this phase.

## Known limitations

- The exact Bluetooth announcement behavior is controlled by the Bluetooth/audio stack. The continuous stream prevents the application from creating a new playback stream for every Athan, but a genuine boot or Bluetooth reconnect may still produce one speaker announcement.
- Option 2 intentionally removes past dates. The yearly JSON is not an archival calendar.
- The retry simulation in `test/test_athan.py` is deterministic and does not disable the Pi’s network interface; it exercises the same retry count and success/failure paths without risking the Pi’s connectivity.

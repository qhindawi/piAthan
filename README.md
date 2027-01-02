# Athan on Raspberry Pi

## Purpose and how the project works

This project turns a Raspberry Pi into an automatic prayer-time announcer. It downloads the yearly prayer calendar from a Mawaqit mosque page, stores a local rolling cache, and plays the appropriate Athan at Fajr, Dhuhr, Asr, Maghrib, and Isha.

There are two long-running services:

1. `athan.service` runs `src/athan.py`. It fetches and validates the calendar, keeps the cache current, handles midnight rollover and the 00:01 verification, and tells the audio service when a prayer is due.
2. `athan-audio.service` runs `src/athan_audio.py`. It opens one continuous PipeWire PCM output stream, feeds it silence when idle, and inserts decoded MP3 audio when commanded. This persistent sound tunnel avoids opening a new audio stream for every prayer.

The services communicate through `cache/athan-audio.sock`. Fajr uses `audio/Adhan Alfajr.mp3`; the other prayers use `audio/Adhan.mp3`. The default output can be a Bluetooth, USB, wired, or other PipeWire-managed sound device.

An optional first-Fajr reminder is configured independently in `config/Fajr_first_athan.json`. When enabled, `athan.service` plays `audio/Adhan.mp3` the configured number of minutes before the official Fajr Athan. The setting is reloaded automatically when the file changes.

## Project layout

```text
piAthan/
├── README.md
├── dashboard.md
├── ENHANCEMENT_PLAN.md
├── deploy_project.py         # compile/install/restart/report utility
├── audio/
│   ├── Adhan Alfajr.mp3
│   └── Adhan.mp3
├── config/
│   ├── mosque_url.txt          # optional; created by set_mosque_url.py
│   ├── Fajr_first_athan.json   # optional; created by set_Fajr_first_athan.py
│   └── audio_output.json       # optional; created by setting_audio_device.py
├── src/
│   ├── athan.py                # scheduler and prayer triggers
│   ├── athan_audio.py          # continuous PCM audio service
│   ├── calendar_manager.py     # Mawaqit parser and cache management
│   ├── audio_device.py         # PipeWire device/profile discovery helpers
│   ├── setting_audio_device.py  # interactive audio-output selector
│   ├── set_volume.py            # HDMI output volume and mute control
│   ├── set_mosque_url.py       # command-line mosque URL editor
│   └── set_Fajr_first_athan.py # first-Fajr reminder configuration
├── athan.services/
│   ├── athan.service
│   └── athan-audio.service
└── test/
    └── test_athan.py
```

Runtime-created `cache/`, `logs/`, and test report files are intentionally not required in the downloaded project. The programs create their directories when needed.

## Requirements

On Raspberry Pi OS or another Debian-based Pi system, install Python, FFmpeg, PipeWire, and the PipeWire command-line tools:

```bash
sudo apt update
sudo apt install -y python3 ffmpeg pipewire pipewire-pulse wireplumber pipewire-bin libspa-0.2-bluetooth pulseaudio-utils
```

The Pi must have internet access, a working PipeWire session for the service user, the two MP3 files in `audio/`, and a configured default PipeWire output device. The dashboard also requires PyQt5 Qt Quick, its QML modules, and `python3-pypdf` for the Mawaqit Hijri calendar PDF.

## Touchscreen and remote desktop

The verified graphical session uses labwc on Wayland. The physical touchscreen is `HDMI-A-1` (1024×600) and the dashboard setting `config/dashboard.json` must specify `"physical_output": "HDMI-A-1"`. The dashboard refuses to open if the configured screen is unavailable. Preserve the existing labwc touchscreen mapping (`yldzkj USB2IIC_CTP_CONTROL` to `HDMI-A-1`).

The virtual output `NOOP-remote` was created using the Super+V binding prepared by `src/prepare_virtual_output.py`; the physical output remained at (0,0) and the virtual output appeared at (1024,0). The preparation script previews changes by default; `--apply` writes a backup and updates the existing labwc config. Run `labwc --reconfigure`, then press Super+V once. Check `wlr-randr` before continuing; repeated key presses can create extra outputs.

The Pi has two separate WayVNC servers. VNC Viewer connects to the system server at `/tmp/wayvnc/wayvncctl.sock`, whereas Raspberry Pi Connect uses `/run/user/1000/rpi-connect-wayvnc-ctl.sock`. To inspect and switch the VNC Viewer server:

```bash
sudo wayvncctl --socket=/tmp/wayvnc/wayvncctl.sock output-list
sudo wayvncctl --socket=/tmp/wayvnc/wayvncctl.sock output-set NOOP-remote
```

In Desktop Preferences, select `NOOP-remote` as the taskbar display. To restore the VNC view to the physical screen from SSH or the touchscreen, use `sudo wayvncctl --socket=/tmp/wayvnc/wayvncctl.sock output-set HDMI-A-1`. Reboot persistence of the virtual display and output selection has not yet been verified or automated; check it after reboot. Do not change VNC authentication or touchscreen mapping. Both outputs share a desktop session and input focus.

The dashboard user service is separate from the scheduler and continuous audio service. The Qur'an folder and physical output are configured with `config/quran_settings.json` and `config/dashboard.json`. For this Pi, create these files with the following content if they do not already exist:

`config/dashboard.json`:

```json
{"physical_output": "HDMI-A-1", "show_first_fajr": true}
```

`config/quran_settings.json`:

```json
{"root": "/home/qais/Music/Qur'an", "selected_album": null, "selected_track": null, "position_seconds": 0}
```

The Qur'an settings file also stores playback state; preserve it on existing installations. Weather uses a separate service and cached data. The mosque's published PDF provides Hijri dates, merged into the prayer calendar by date; future dates may be adjusted by the source.

The user service `user-services/piathan-dashboard.service` uses the observed `wayland-0` socket and starts the dashboard independently of a terminal. It retries when the graphical session is not ready. Enable desktop autologin for qais so the graphical session starts after reboot; user lingering alone does not start a desktop. Install the unit under `~/.config/systemd/user/`, run `systemctl --user daemon-reload` and `systemctl --user enable --now piathan-dashboard.service`. The configured `HDMI-A-1` screen is selected and the client opens fullscreen. Inspect it with `systemctl --user status piathan-dashboard.service` and `journalctl --user -u piathan-dashboard.service -b --no-pager`. The `wayland-0` socket was observed on this Pi; adjust the unit if the compositor uses a different socket. Verify startup after an actual reboot.

## Install on the Pi

The project is designed to be copied as one folder into the target user’s home directory. These service files use `/home/qais/piAthan`; replace `qais` and the folder name in both service files if your deployment differs.

From Windows PowerShell, copy the complete project folder to the Pi. Replace `PI_IP` with the Pi’s hostname or IP address:

```powershell
scp -r "C:\Users\qais_\Documents\GitHub\piAthan" qais@PI_IP:/home/qais/
```

Then connect to the Pi and enter the copied project:

```bash
cd /home/qais/piAthan
chmod +x src/*.py
ls -l audio/Adhan.mp3 "audio/Adhan Alfajr.mp3"
```

Enable the `qais` user session to remain available for the system services:

```bash
id -u qais
sudo loginctl enable-linger qais
```

The service files currently use `/run/user/1000`. If `id -u qais` prints a value other than `1000`, replace `1000` with that value in both files before installing them.

### Select the mosque URL

The default URL is for the project’s original mosque. To use another Mawaqit page, pass the full page URL to the helper script:

```bash
python3 src/set_mosque_url.py \
  https://mawaqit.net/en/mosque-name-city-country
```

A valid URL looks like:

```text
https://mawaqit.net/en/haus-des-friedens-dr-lslm-wuppertal-42103-germany
```

It must use `https://mawaqit.net/en/` followed by the mosque’s page slug. The command saves the URL in `config/mosque_url.txt`; restart `athan.service` after changing it. The scheduler reads this file at fetch time, so no Python source edit is needed.

### Configure the optional first-Fajr reminder

Run the helper without arguments to answer both prompts:

```bash
python3 src/set_Fajr_first_athan.py
```

Or pass the two values directly:

```bash
python3 src/set_Fajr_first_athan.py on 30
python3 src/set_Fajr_first_athan.py off 0
```

The first value enables or disables the reminder. The second value is the number of minutes before official Fajr. The helper writes `config/Fajr_first_athan.json`; `athan.py` notices the change automatically, so a service restart is not required.

### Configure the Duha countdown

On the Pi, run the helper to turn the countdown on or off. Choosing `on` prompts for a positive whole number of minutes after sunrise.

```bash
cd /home/qais/piAthan
python3 src/set_duha_time.py
```

For example, `python3 src/set_duha_time.py on 20` sets a 20-minute wait. To disable the countdown, run `python3 src/set_duha_time.py off`. The helper saves `enabled` and `minutes_after_sunrise` in `config/duha_time.json`. The running dashboard picks up changes on its next refresh.

At Fajr the dashboard shows **Duha** on the first line and **time in** on the second. It counts down to today's MAWAQIT sunrise from `cache/today_prayer_times.json` plus the configured wait. For example, with sunrise at `08:18` and a 20-minute wait, the countdown shows `00:20:00` at sunrise and switches to Dhuhr at `08:38`. Duha is a display-only event.

The dashboard uses the regular prayer countdown when Duha is disabled, today's required times are missing, or the chosen Duha time falls at or after Dhuhr.

### Configure the output and permanent sound tunnel

Log in as `qais` locally or through a session that starts PipeWire, then inspect available outputs:

```bash
export XDG_RUNTIME_DIR=/run/user/$(id -u)
wpctl status
```

Select and save the output interactively:

```bash
python3 src/setting_audio_device.py
```

The selector lists current sinks and playback-capable profiles. On older `wpctl` versions that do not provide `get-profile`, it uses `pactl` to inspect PipeWire-Pulse card profiles. It saves the selected device and profile in `config/audio_output.json`. The audio service reloads this file while running, so changing the JSON does not require restarting either Athan service.

If necessary, select the desired output by its numeric ID for other PipeWire applications:

```bash
wpctl set-default OUTPUT_ID
```

The `athan-audio.service` unit starts `pw-cat` once and keeps it alive. It continuously sends silence and therefore provides the permanent sound tunnel. At prayer time, `athan.py` sends the MP3 path over the local Unix socket; `athan_audio.py` decodes it with FFmpeg and writes PCM into the already-open stream. If the stream exits, systemd restarts the service.

The audio service monitors PipeWire every two seconds. It prefers the sink selected in `config/audio_output.json` and moves the existing `pw-cat` stream to that sink when it appears or changes. If the selected Bluetooth device exists but has no playback sink when an Athan is requested, the service activates the saved playback profile with `wpctl set-profile`, then waits for the sink and moves the same continuous stream to it. This can cause the Bluetooth speaker's connection announcement; that behavior is intentionally enabled for now. A new stream is not created for each prayer, and profile activation is not attempted during ordinary service startup.

For a Bluetooth output, pair and connect it using the normal PipeWire/Bluetooth tools before enabling the services. For a wired or USB output, make it the default PipeWire sink. The application uses whichever output PipeWire reports as the default.

For a future wired speaker, run `python3 src/setting_audio_device.py` and choose the wired sink. The old `ATHAN_AUDIO_SINK_NAME` environment setting remains only as a compatibility fallback when `config/audio_output.json` does not exist.

### Control the HDMI output volume

The volume helper communicates with the existing `athan-audio.service`; it does not start another audio process or reconnect Bluetooth. The configured output should be the screen's HDMI sink selected with `setting_audio_device.py`.

```bash
python3 src/set_volume.py status
python3 src/set_volume.py set 50
python3 src/set_volume.py up 5
python3 src/set_volume.py down 5
python3 src/set_volume.py mute
python3 src/set_volume.py unmute
python3 src/set_volume.py toggle
```

The command prints the current sink, volume percentage, and mute state after each successful operation. For dashboard integration, request machine-readable output with:

```bash
python3 src/set_volume.py status --json
```

The same operations are available through the existing `cache/athan-audio.sock` protocol as `volume_status`, `volume_set`, `volume_step`, and `volume_mute`.

### Install and enable the systemd services

The service files contain the deployment path and service user. If the project is not `/home/qais/piAthan`, edit these values in both files before installing:

```text
User=qais
WorkingDirectory=/home/qais/piAthan
Environment=HOME=/home/qais
ExecStart=/usr/bin/python3 /home/qais/piAthan/src/...
```

Install and enable both services:

```bash
sudo install -m 644 athan.services/athan-audio.service /etc/systemd/system/athan-audio.service
sudo install -m 644 athan.services/athan.service /etc/systemd/system/athan.service
sudo systemctl daemon-reload
sudo systemctl enable --now athan-audio.service
sudo systemctl enable --now athan.service
```

Verify startup:

```bash
systemctl is-active athan-audio.service athan.service
sudo journalctl -u athan-audio.service -n 30 --no-pager
sudo journalctl -u athan.service -n 30 --no-pager
```

The scheduler creates `cache/` and `logs/` automatically. It first attempts a fresh yearly fetch. If the network is temporarily unavailable, it uses a valid current-day cache when one exists and retries in the background. At midnight it removes past dates from the rolling calendar; at 00:01 it checks today’s times again.

When the mosque page has no inline calendar, the scheduler reads its public annual PDF. The PDF request explicitly selects the current year and all months; Hijri refreshes select the same target year independently. The prayer parser requires a complete year. If the selected PDF is stale or incomplete, inspect `cache/status.json` and `sudo journalctl -u athan.service -n 50 --no-pager`.

For the year-boundary fix alone, copy `src/calendar_manager.py` and `src/hijri_provider.py` to `/home/qais/piAthan/src/` on the Pi, then run `sudo systemctl restart athan.service`. Check the journal and today's cache after restarting. Avoid replacing the Pi's existing configuration, audio or cache files during a targeted update.

## Testing

### Deploy and diagnose the complete project

Run this on the Pi from the project directory:

```bash
cd /home/qais/piAthan
python3 deploy_project.py
```

The utility asks whether the audio output should be changed and, if selected, runs `setting_audio_device.py`. It then asks whether to recompile, install, and restart the services. Choosing no leaves running services untouched; the audio service hot-reloads the saved output JSON. Choosing yes compiles every Python file, installs every unit in `athan.services/`, reloads systemd, restarts the services with the audio service first, checks service activity, prints the last 40 audio-service journal lines, and prints `wpctl status`. Systemd commands have a 15-second timeout and up to five attempts; deployment stops immediately if daemon reload, enable, or restart fails. The complete result is also saved under `logs/deploy_report_*.log`.

To compile without changing services:

```bash
python3 deploy_project.py --compile-only
```

The test performs a real Mawaqit fetch, exercises cache rollover and verification, tests deterministic retry success and failure paths, and then sends a real playback command to `athan-audio.service`:

```bash
cd /home/qais/piAthan
python3 test/test_athan.py Fajr
```

Choose `Dhuhr`, `Asr`, `Maghrib`, or `Isha` to test the other audio file. The test asks whether the Athan was heard and writes a timestamped report under `test/Logs/`.

Use `first-fajr` to test the reminder audio path, which intentionally uses the regular `Adhan.mp3` track:

```bash
python3 test/test_athan.py first-fajr
```

Useful checks:

```bash
cat cache/today_prayer_times.json
wpctl status
systemctl status athan-audio.service athan.service
```

## Cache and logs

The scheduler writes a rolling `cache/<year>_prayer_times.json` containing today and future dates, plus `cache/today_prayer_times.json` for the active schedule. It also writes `logs/athan.log` and `logs/athan-audio.log`. These are runtime data and should normally remain out of version control.

## Project history and future work

See [ENHANCEMENT_PLAN.md](ENHANCEMENT_PLAN.md) for the work history, design decisions, known limitations, and proposed screen/status enhancements.

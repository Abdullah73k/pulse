# Pulse CLI, Control Socket & MCP Reference

Pulse ships as a single native macOS binary (`Pulse.app/Contents/MacOS/Pulse`, symlinked to `~/.local/bin/pulse`). CLI subcommands and `pulse mcp` dispatch immediately **before** AppKit, Metal, or CoreAudio initialization, so read-only and client commands never steal focus or launch a GUI window.

## Exit Codes

| Code | Meaning |
|---|---|
| `0` | Success (`pulse qa` passed Silent Critic; command succeeded) |
| `1` | Runtime error, control socket unreachable/failed, or `pulse qa` failed Silent Critic |
| `2` | Invalid CLI syntax, out-of-range flag value, or unknown preset/subcommand |

---

## 1. GUI & Headless Launch Flags

```sh
pulse [--demo] [--no-onboarding] [--theme dark|light] [--socket <path>]
pulse --demo --headless-render <out.png> [--no-onboarding] [--theme dark|light] [--frames N]
pulse --demo --headless-daemon [--no-onboarding] [--theme dark|light] [--socket <path>]
pulse --demo --motion-trace
pulse --version | -V
pulse --help | -h
```

- `--demo`: Runs with silent audio and vibrant deterministic harmonic telemetry (`--demo` is safe for CI and screenshots).
- `--no-onboarding`: Skips the first-launch frosted Liquid Glass welcome sheet.
- `--theme dark|light`: Launches in Dark Obsidian Glass (default) or Light Frosted Glass.
- `--headless-render <out.png>`: Opens an offscreen Retina 2x Metal surface, renders `--frames` (`1..600`, default `3`), writes a Display-P3 PNG, and exits `0`.
- `--headless-daemon`: Runs offscreen with no window, binds the control socket, prints one JSON readiness line to stdout (`{"ready":true,"socket":"...","demo":true,"headless":true}`), and serves `pulse ctl` / `pulse mcp` until `quit`.
- `--motion-trace`: Runs a deterministic 12-frame spring & AI-halo motion audit and prints JSON frames to stdout.

---

## 2. Offline CLI Subcommands (No GUI Required)

### `pulse render`

Render a deterministic mastered 48 kHz stereo WAV (`-14.0 LUFS`, `-1.0 dBTP` ceiling):

```sh
pulse render <out.wav> [--preset <name>] [--bars 1..8] [--format pcm16|pcm24|f32] [--bpm 60..200]
```

### `pulse qa`

Run the Silent Critic audio QA battery (exits `0` on pass, `1` on fail):

```sh
pulse qa [--preset <name>] [--bars 1..8] [--json]
```

### `pulse export-blood`

Print self-contained Blood `pkg/audio` code (`namespace pulse_export`) matching the preset and groove pattern:

```sh
pulse export-blood [--preset <name>]
```

### `pulse update-check`

Evaluate version status via Pulse's pure-Blood SemVer 2.0.0 release protocol (`src/updater/release_protocol.blood`):

```sh
pulse update-check [--json] [--allow-prerelease] [--release-json <json>]
```

---

## 3. Live Control CLI (`pulse ctl`)

Talks to a running desktop `Pulse.app` or `--headless-daemon` over its Unix-domain control socket:

```sh
pulse ctl [--socket <path>] [--timeout-ms <ms>] <subcommand> [args...]
```

| Subcommand | Arguments | Effect |
|---|---|---|
| `status` | — | Return version, preset, engine, transport, BPM, swing, theme, sample rate, underruns |
| `inspect` | — | Return live UI state, window bounds, active bank, chord, note masks, meters, 6 stems, and 32-band FFT `spectrum` |
| `screenshot` | `<path.png>` | Capture offscreen Metal PNG of the live studio without focus theft |
| `params` | — | List all 24 synth parameters with values, ranges, units, and formatted readouts |
| `get` | `<name>` | Read one parameter by key or alias (e.g. `cutoff_hz`, `reverb`) |
| `set` | `<name> <value>` | Set parameter live (animates knob + triggers violet AI halo on screen) |
| `presets` | — | List all 10 curated presets |
| `preset` | `<name>` | Load curated preset by name |
| `note-on` | `<0..127> [0.0..1.0]` | Trigger MIDI note live (lights violet AI key glow) |
| `note-off` | `<0..127>` | Release MIDI note |
| `panic` | — | Silence all sounding notes (`AllNotesOff`) |
| `step` | `<lane> <0..15> <on\|off> [midi] [vel]` | Program 5x16 groovebox step (`kick`, `rim`/`snare`, `clap`, `hat`, `synth`) |
| `transport` | `[--play\|--stop] [--bpm 60..200] [--swing 50..72]` | Control playback, tempo, and Akai MPC swing |
| `qa` | `[--bars 1..8]` | Run Silent Critic audio QA on the live patch & sequence |
| `render` | `<out.wav> [--bars 1..8]` | Render mastered 24-bit WAV of the live patch & sequence |
| `export-blood` | — | Export `namespace pulse_export` Blood code for the live patch & sequence |
| `logs` | `[--limit 1..1000]` | Tail in-memory runtime & control-plane log ring |
| `quit` | — | Gracefully shut down the running Pulse instance |

---

## 4. Unix-Domain Socket Security & Zero-Polling IPC

- **Socket path resolution:** `--socket <path>` > `$PULSE_SOCKET` > `$PULSE_CONTROL_SOCK` > `~/.pulse/control.sock` (`~/.pulse/control-dev.sock` for dev).
- **Filesystem hardening:** Parent directory created `0o700`; socket bound atomically with `std.sys.Unix.listen_with_mode(..., 0o600)`.
- **Peer authorization:** Every accepted client connection checks `std.sys.Unix.peer(cfd)?.uid == std.os.current_euid()` (`getpeereid`); non-matching UIDs are immediately rejected.
- **No live-instance hijacking:** Before binding, Pulse probes any existing socket path with `connect()`. Live sockets are never unlinked; only confirmed stale sockets are cleaned up, and non-socket files are never overwritten.
- **Bounded framing:** Newline-delimited JSON capped at `1 MiB` request / `4 MiB` response (`CONTROL_PROTOCOL_VERSION = 1`).
- **Zero-polling UI wake:** The listener and non-blocking wakeup socketpair register directly on `ui.app.Shell.fd`, waking the Metal render loop immediately on incoming CLI/MCP commands with zero idle CPU burn.

---

## 5. Stdio MCP Server (`pulse mcp`)

Built on Anomaly's official pure-Blood `pkg/mcp` + `pkg/mcp.stdio` packages, supporting both handshake-era (`2025-06-18`, `2025-11-25`) and stateless modern-era (`2026-07-28`) Model Context Protocol clients:

```sh
pulse mcp [--socket <path>]
```

### All 17 MCP Tools

| Tool Name | Arguments | Mode |
|---|---|---|
| `pulse_status` | `{}` | Live GUI or offline fallback |
| `pulse_inspect` | `{}` | Live / headless GUI (UI state + 32-band FFT) |
| `pulse_screenshot` | `{"path": "..."}` | Live / headless GUI (offscreen Metal PNG) |
| `pulse_list_params` | `{}` | Live GUI or offline fallback |
| `pulse_get_param` | `{"name": "cutoff_hz"}` | Live GUI or offline fallback |
| `pulse_set_param` | `{"name": "cutoff_hz", "value": 4200}` | Live GUI (violet knob halo) or offline |
| `pulse_list_presets` | `{}` | Live GUI or offline fallback |
| `pulse_load_preset` | `{"name": "Crimson Moon"}` | Live GUI or offline fallback |
| `pulse_note_on` | `{"midi": 60, "velocity": 0.85}` | Live GUI (violet key glow) or offline |
| `pulse_note_off` | `{"midi": 60}` | Live GUI or offline fallback |
| `pulse_set_step` | `{"lane": "kick", "step": 0, "active": true, "note": 60, "velocity": 0.9}` | Live GUI or offline fallback |
| `pulse_set_transport` | `{"playing": true, "bpm": 124, "swing": 56}` | Live GUI or offline fallback |
| `pulse_qa` | `{"bars": 2}` | Live GUI or offline fallback |
| `pulse_render_wav` | `{"path": "/tmp/loop.wav", "bars": 2, "format": "pcm24"}` | Live GUI or offline fallback |
| `pulse_export_blood` | `{}` | Live GUI or offline fallback |
| `pulse_logs` | `{"limit": 50}` | Live GUI or offline fallback |
| `pulse_quit` | `{}` | Live / headless GUI |

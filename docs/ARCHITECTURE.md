# Pulse Architecture

Pulse is a native macOS Apple Liquid Glass desktop synthesizer written in **Blood** (`v0.0.28`), combining a tactile Metal-rendered instrument UI, real-time CoreAudio polyphonic synthesis, deterministic audio QA, a local Unix-domain control plane, CLI commands, and a stdio MCP server in a single binary.

## Workspace layout

```text
pulse/
├── workspace.blood          # Pins Blood 0.0.28 and enumerates members ("libs/*", "src")
├── package.lock             # BLAKE3-pinned first-party anomalyco/blood packages
├── blood-lint.json          # Compiler lint config (lexicon: true, zero warnings)
├── VERSION                  # Single source of truth for semver (0.1.0)
├── src/                     # Primary `pulse` package (single namespace `pulse`)
│   ├── package.blood        # Manifest, capabilities, deps, explicit `.Leaf` test batch
│   ├── main.blood           # Single-binary dispatcher + root `AppLive`/`AppDemo` wiring
│   ├── synth/               # Pure-Blood DSP synth engine, presets, 16-step sequencer, codegen
│   ├── qa/                  # Offline WAV rendering, pkg/audio silent-critic QA, scope/meters
│   ├── ui/                  # Apple Liquid Glass design tokens, glass optics, rotary knobs, pads, scope
│   ├── app/                 # Retained state store, actions, window shell, motion trace
│   ├── host/                # Effect-layer traits & AppServices (`AppLive`, `AppDemo`, `AppTest`)
│   ├── control/             # Versioned JSON control protocol, live dispatch, semantic snapshots
│   ├── cli/                 # CLI argument parser and `ctl` / `render` / `qa` subcommands
│   ├── mcp/                 # Official `pkg/mcp` + `pkg/mcp/stdio` server over shared control schema
│   └── updater/             # Pure-Blood release version check protocol
├── libs/                    # Thin native macOS FFI host packages (C23 / Obj-C ARC)
│   ├── pulse_audio/         # Lock-free real-time CoreAudio AudioUnit ring-buffer bridge
│   └── pulse_ctl/           # Hardened Unix-domain socket server/client + main-loop wakeup
├── tools/                   # Pure-Blood repository tooling (`style_lint.blood`, `qa_smoke.blood`)
├── scripts/                 # Thin POSIX/bash wrappers for toolchain, store, test, lint, bundling
├── skills/pulse/            # Agent skill (`SKILL.md`) for driving Pulse live via CLI & MCP
└── docs/                    # Architecture and CLI/MCP reference docs
```

## Core architectural invariants

### 1. Single-binary fast-path dispatch
One `Pulse` binary serves the GUI app (`Pulse.app/Contents/MacOS/Pulse`) and CLI/MCP subcommands (`pulse ctl`, `pulse mcp`, `pulse render`, `pulse qa`, `pulse --version`). Subcommands dispatch in `src/main.blood` **before** initializing Metal, CoreAudio, or GUI window locks so CLI and agent calls never steal focus or spawn stray windows.

### 2. Effect-layer boundary (`AppServices`)
All platform side effects (real-time audio output, control socket I/O, desktop windowing, clock, filesystem) are abstracted behind services composed in `pub layer AppServices`:
- `AppLive`: real CoreAudio + Metal window + live Unix socket (`~/.local/share/pulse/control.sock`).
- `AppDemo`: isolated socket (`/tmp/pulse-{demo,headless}-<pid>.sock`), deterministic demo patch/sequence, offscreen Metal or windowed preview.
- `AppTest`: pure in-memory fakes (`ui.FakeShell`, silent audio buffer, fake clock) with zero hardware dependencies.

Only `src/main.blood` may provide `AppLive` or `AppDemo`; tests provide `AppTest`. Inline `.Live` providers inside `src/` are rejected by `tools/style_lint.blood`.

### 3. Real-time audio isolation
`src/synth/` is 100% pure Blood over `pkg/audio` with zero audio-thread heap allocations. `libs/pulse_audio/` runs a small C23 CoreAudio `AudioUnit` render callback reading lock-free parameter/note commands and writing stereo 48 kHz audio + lock-free scope/meter telemetry back to the UI thread.

### 4. Zero-polling live IPC + shared CLI/MCP schema
Agents connect via `pulse mcp` (official `pkg/mcp` + `pkg/mcp/stdio`) or `pulse ctl`. Both talk over a single versioned JSON schema (`src/control/`) to the running app's hardened `0600` Unix socket (`getpeereid` same-UID check, bounded framing). Incoming requests wake the `ui.app.Runner` event loop directly via file-descriptor dispatch (`Shell.fd`), updating synth state and `ui.motion` springs so knobs, pads, and scope animate smoothly at 120 Hz while the user watches.

### 5. Offscreen visual & audio verification
Every UI change is verified offscreen via `ui.FakeShell` + `ui.Tape` unit tests and headless Metal `SurfaceMode.Headless` PNG screenshots (`win.screenshot(...)`). Every audio change is verified via `pkg/audio` silent-critic metrics (LUFS, true peak, spectral balance, clipping) in `src/qa/`.

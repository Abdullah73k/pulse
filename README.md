<p align="center">
  <img src="docs/img/app-icon.png" width="112" height="112" alt="Pulse App Icon" />
</p>

<h1 align="center">Pulse</h1>

<p align="center">
  <strong>A native macOS Apple Liquid Glass desktop synthesizer written in <a href="https://blood-lang.org">Blood</a>.</strong><br/>
  Play visually with knobs, pads, and keys — or let AI agents co-pilot the live studio via CLI and MCP.
</p>

<p align="center">
  <img src="docs/img/pulse-dark.png" alt="Pulse Dark Liquid Glass Studio" width="100%" />
</p>

<details>
<summary>Light Frosted Liquid Glass Theme</summary>
<p align="center">
  <img src="docs/img/pulse-light.png" alt="Pulse Light Liquid Glass Studio" width="100%" />
</p>
</details>

---

## Highlights

- **Pure-Blood Metal + CoreAudio Studio (`3.2 MB` single binary):** 60–120 Hz Apple Liquid Glass UI (`pkg/ui`) paired with a lock-free 48 kHz CoreAudio `AudioUnit` render bridge (`zero` heap allocations on the audio and paint hot paths).
- **6 Synthesis Engines & 10 Curated Presets:** Analog Poly (4-pole ZDF ladder + 8x unison), 4-Op FM, Reese Bass, Karplus-Strong Pluck, 8-Bit Chiptune, and 5-Formant SATB Choir — routed through Solina chorus, stereo ping-pong delay, Householder FDN reverb, and 2x oversampled tape warmth.
- **Live AI Co-Pilot via CLI & 17-Tool MCP Server:** Connect OpenCode, Claude Code, Codex, or Antigravity via `pulse mcp`. Every parameter change or note triggered by an agent animates on screen in real time with a **violet Liquid Glass AI halo** while you remain in full visual control.
- **Silent Critic Audio QA & Live Blood Score Export:** Built-in BS.1770-4 loudness, true-peak (`dBTP`), spectral balance, stereo correlation, sub stability, and groove correlation checks — plus deterministic 16/24/32-bit WAV export and copy-pasteable `pkg/audio` Blood code in the collapsible code drawer.

---

## Install (macOS Apple Silicon)

```sh
curl -fsSL https://raw.githubusercontent.com/Abdullah73k/pulse/main/scripts/install.sh | sh
```

Preview the exact download URLs, checksum verification, and install paths without touching your system:

```sh
curl -fsSL https://raw.githubusercontent.com/Abdullah73k/pulse/main/scripts/install.sh | sh -s -- --dry-run
```

Uninstall cleanly:

```sh
curl -fsSL https://raw.githubusercontent.com/Abdullah73k/pulse/main/scripts/install.sh | sh -s -- --uninstall
```

---

## Playing the Studio

Launch `Pulse.app` from `/Applications` (or run `pulse` from your terminal):

- **Rotary Knobs (3 Banks x 8 = 24 Parameters):** Switch between **Tone & Filter**, **Amp & Env**, and **FX & Master**. Drag vertically to turn smoothly; double-click any knob to reset to its preset default.
- **5x16 Groovebox Sequencer:** Click pads across `KICK`, `RIM`, `CLAP`, `HAT`, and `SYNTH`, adjust BPM (`60–200`) and Akai MPC swing (`50%–72%`), and press `Space` to play or stop.
- **2-Octave Playable Keyboard:** Click keys directly or play from your Mac keyboard (`Z` `X` `C` `V` `B` `N` `M` for C–B), shift octaves with `Oct -` / `Oct +`.
- **Shortcuts:** `Space` play/stop · `⌘T` Dark/Light Liquid Glass · `⌘Q` quit.
- **Live Blood Score Drawer:** Expand the bottom drawer to copy or export the active patch and 16-step groove as runnable Blood `pkg/audio` code.

---

## Live AI Agent Co-Pilot (MCP)

Add `pulse mcp` to your AI coding client, open **Pulse.app**, and ask your agent to sculpt a bassline, program a beat, run Silent Critic QA, or render a mastered WAV while you watch the studio respond live.

**Claude Code / Antigravity (`mcpServers`):**

```json
{
  "mcpServers": {
    "pulse": {
      "command": "pulse",
      "args": ["mcp"]
    }
  }
}
```

**OpenCode (`~/.config/opencode/opencode.json`):**

```json
{
  "mcp": {
    "pulse": {
      "type": "local",
      "command": ["pulse", "mcp"],
      "enabled": true
    }
  }
}
```

**Codex (`~/.codex/config.toml`):**

```toml
[mcp_servers.pulse]
command = "pulse"
args = ["mcp"]
```

An agent skill with full parameter tables, QA gates, and workflow rules lives in [skills/pulse/SKILL.md](skills/pulse/SKILL.md). See [docs/CLI-MCP.md](docs/CLI-MCP.md) for all 17 MCP tools and CLI flags.

---

## 6 Engines & 10 Curated Presets

| Preset | Engine | Category |
|---|---|---|
| **Crimson Moon** | Analog Poly | Dark dual-oscillator unison pad with Solina chorus & cavern reverb |
| **Midnight Glass** | 4-Op FM | Crystalline glassy arpeggio pluck with ping-pong tape echo |
| **Juno Velvet** | Analog Poly | Silky PWM pulse + saw strings in 3-phase ensemble chorus |
| **Moog Sub Pulse** | Analog Poly | Punchy dual-saw + sub through driven 4-pole ZDF ladder |
| **CS-80 Horizon** | Analog Poly | Wide 4-voice unison vintage cinema brass with tape drift |
| **FM Crystal Bell** | 4-Op FM | Inharmonic Three-to-One metallic bell chime with cathedral tail |
| **Cathedral Choir** | SATB Choir | 5-formant vocal choir with singer vibrato and deep FDN space |
| **Hyper Chiptune** | 8-Bit Chip | Biting 25% NES 2A03 pulse wave with arcade envelope |
| **Tectonic Reese** | Reese Bass | Phase-locked mono sine sub under stereo-beating saws |
| **Nylon Harpsichord** | Karplus Pluck | Physical plucked string with bright bridge comb articulation |

---

## CLI & Silent-Critic Audio QA

```sh
# Offline mastered WAV render & Silent Critic QA (no GUI needed)
pulse qa --preset "Crimson Moon" --bars 2
pulse render /tmp/crimson.wav --preset "Crimson Moon" --bars 4 --format pcm24
pulse export-blood --preset "FM Crystal Bell"

# Drive a live Pulse.app (or headless daemon) over ~/.pulse/control.sock
pulse ctl status
pulse ctl set cutoff_hz 4200
pulse ctl preset "Tectonic Reese"
pulse ctl step kick 0 on
pulse ctl transport --play --bpm 126 --swing 56
pulse ctl inspect
pulse ctl screenshot /tmp/pulse-studio.png
pulse ctl qa --bars 2
```

---

## Building & Verifying from Source

Requires Apple Silicon macOS 15+ and Xcode Command Line Tools (`clang` + Metal toolchain). Pulse pins Blood `0.0.28` with SHA-256 verification and uses zero Python or Perl anywhere in the repository.

```sh
./scripts/install-toolchain.sh   # installs SHA-256 pinned Blood 0.0.28 into .toolchain/
./scripts/store.sh check         # typecheck & ownership check
./scripts/store.sh lint          # strict blood lint (allow: [], 0 findings)
./scripts/store.sh dead          # dead-code check rooted at pulse.main
./scripts/style-lint.sh          # pure-Blood house style & zero-Python/Perl linter
./scripts/test.sh                # full Blood test suite
./scripts/build.sh --unsigned    # builds, signs (ad-hoc), and verifies .build/Pulse.app
blood run tools/qa_smoke.blood   # pure-Blood live headless daemon + ctl + PNG + QA + WAV + MCP E2E
```

## Architecture & Contributing

- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) — package layout, effect layers (`AppServices`), and hot-path contracts
- [docs/CLI-MCP.md](docs/CLI-MCP.md) — complete CLI, Unix control socket security, and 17-tool MCP reference
- [AGENTS.md](AGENTS.md) — engineering invariants, offscreen UI rules, and Blood `0.0.28` style guide
- [CONTRIBUTING.md](CONTRIBUTING.md) — issue reporting and PR checklist

## License

MIT — see [LICENSE](LICENSE).

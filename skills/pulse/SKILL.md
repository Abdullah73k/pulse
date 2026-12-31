---
name: pulse
description: Design synthesizer patches, program 16-step groovebox beats, audition live audio, verify studio mixes with Silent Critic QA, capture offscreen screenshots, and export WAV or Blood audio code in Pulse via its CLI and 17-tool MCP server. Use whenever steering a live Pulse desktop window, creating sounds, inspecting mix telemetry, or debugging Pulse UI/DSP.
---

# Driving Pulse (Live Desktop & Headless Studio)

Pulse is a native macOS Apple Liquid Glass synthesizer written in Blood. One binary (`pulse`) runs the live Metal + CoreAudio desktop studio, the `pulse ctl` CLI, offline `render` / `qa` / `export-blood` tools, and the official stdio MCP server (`pulse mcp`, 17 tools).

When Pulse's desktop window is open, `pulse mcp` connects automatically over `~/.pulse/control.sock` (`0600`, same-UID `getpeereid` verified). Every parameter change or note you trigger moves the user's on-screen rotary knobs smoothly at 120 Hz and illuminates them with a **violet Liquid Glass AI halo** while the user stays free to twist any knob or play the piano live. When no window is running, `pulse mcp` transparently falls back to an in-process offline session for synthesis, QA, WAV export, and Blood code generation.

## Connecting via MCP

### OpenCode (`~/.config/opencode/opencode.json`)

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

### Claude Code (`~/.claude.json` or `.mcp.json`)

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

### Codex (`~/.codex/config.toml`)

```toml
[mcp_servers.pulse]
command = "pulse"
args = ["mcp"]
```

### Antigravity (`mcp_config.json`)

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

To target a specific isolated socket (for example a headless verification daemon), pass `"args": ["mcp", "--socket", "/tmp/pulse-session.sock"]` or export `PULSE_SOCKET`.

## Hard Guardrails

1. **Never use macOS screen automation or capture.** Do not run `screencapture`, `cliclick`, or `osascript` keystrokes to check or drive Pulse. Always use `pulse_inspect` and `pulse_screenshot` (offscreen Retina Metal PNG with zero focus theft).
2. **Always listen with the Silent Critic before calling a patch done.** Run `pulse_qa` (`bars: 2` or `4`) after sound design or sequencer edits and confirm `"passed": true` (`-14.0 +/- 1.5 LUFS`, `<= -0.8 dBTP`, `0` clips, `0` clicks, `stereo_correlation >= 0.15`, `seam_ok: true`).
3. **Always inspect visual output after UI or presentation edits.** Call `pulse_screenshot` and visually inspect the rendered PNG before reporting done.
4. **Isolate automated tests from the user's live studio.** Never mutate a user's running Pulse session during automated checks; start `pulse --demo --no-onboarding --headless-daemon --socket /tmp/pulse-$$.sock` instead and clean it up with `pulse_quit` / `pulse ctl quit`.

## Live Co-Pilot Workflow

1. **Check live state first:** call `pulse_status` (and `pulse_list_presets` / `pulse_list_params` if you need exact starting values).
2. **Establish the foundation:** call `pulse_load_preset` with one of the 10 curated voices (`Crimson Moon`, `Midnight Glass`, `Juno Velvet`, `Moog Sub Pulse`, `CS-80 Horizon`, `FM Crystal Bell`, `Cathedral Choir`, `Hyper Chiptune`, `Tectonic Reese`, `Nylon Harpsichord`) so the engine and FX bus start musical.
3. **Sculpt live while the user watches:** call `pulse_set_param` (`cutoff_hz`, `resonance`, `drive`, `reverb_mix`, `chorus_mix`, etc.) — each touched knob lights up violet on screen in real time. Audition notes with `pulse_note_on` / `pulse_note_off`, or start the groovebox with `pulse_set_transport` (`playing: true`, `bpm`, `swing`) and program hits with `pulse_set_step`.
4. **Verify audio + visuals:** run `pulse_qa` to inspect LUFS, true peak, spectral balance, stereo correlation, sub stability, and groove lock; call `pulse_inspect` for live 32-band FFT & meter telemetry, or `pulse_screenshot` to view the studio.
5. **Export deliverables:** render mastered 48 kHz audio with `pulse_render_wav` (`pcm16`, `pcm24`, or `f32`) or generate reproducible Blood `pkg/audio` source with `pulse_export_blood`.

## MCP Tool Surface (17 Tools)

| Category | Tools |
|---|---|
| Status & Visual QA | `pulse_status`, `pulse_inspect`, `pulse_screenshot`, `pulse_logs` |
| Sound Design | `pulse_list_params`, `pulse_get_param`, `pulse_set_param`, `pulse_list_presets`, `pulse_load_preset` |
| Performance & Sequencer | `pulse_note_on`, `pulse_note_off`, `pulse_set_step`, `pulse_set_transport` |
| Audio QA & Export | `pulse_qa`, `pulse_render_wav`, `pulse_export_blood` |
| Lifecycle | `pulse_quit` |

## Detailed References

- **Engines, Presets, 24 Parameters & 5x16 Groovebox:** [references/synthesis.md](references/synthesis.md)
- **Silent Critic Thresholds, WAV Mastering & Blood Score Export:** [references/qa.md](references/qa.md)

# Pulse Synthesis, Preset, Parameter & Groovebox Reference

All names, ranges, defaults, and lanes below match `src/synth/{params,presets,sequencer}.blood` verbatim.

## 1. Six Synthesis Engines

| Canonical Key | UI Label | Aliases | Character |
|---|---|---|---|
| `analog` | `Analog Poly` | `va`, `poly` | Dual PolyBLEP oscillators + sub + 1–8x unison + 4-pole nonlinear ZDF ladder filter + drift |
| `fm` | `4-Op FM` | `operator` | 4-operator FM synthesis (`TwoTwo`, `ThreeToOne`, `Stack4`, `Additive4` mapped from `osc_shape`) |
| `reese` | `Reese Bass` | `bass` | Phase-locked mono sine sub under stereo-beating PolyBLEP saws and driven ladder |
| `pluck` | `Karplus Pluck` | `string`, `karplus` | Sub-cent Karplus-Strong physical plucked string with bridge comb notch |
| `chiptune` | `8-Bit Chip` | `chip`, `nes` | NES 2A03 pulse, triangle, metallic noise, and white noise (`osc_shape` `0..3`) |
| `choir` | `SATB Choir` | `vocal`, `formant` | 5-formant vocal choir with vowel morphing and singer vibrato |

## 2. Ten Curated Presets

Preset lookup is case- and separator-insensitive (`"crimson moon"`, `"crimson-moon"`, `"Crimson Moon"`).

| # | Preset Name | Engine | Category | Character |
|---|---|---|---|---|
| 0 | `Crimson Moon` | `Analog Poly` | Analog Pad | Dark dual-oscillator brass pad, 4-voice unison, Solina chorus, deep cavern reverb |
| 1 | `Midnight Glass` | `4-Op FM` | FM Pluck | Crystalline glassy arpeggio pluck with ping-pong tape echo and airy tail |
| 2 | `Juno Velvet` | `Analog Poly` | Analog Strings | Silky PWM pulse + saw strings bathed in 3-phase ensemble chorus |
| 3 | `Moog Sub Pulse` | `Analog Poly` | Analog Bass | Punchy dual-saw + `-1` oct square sub through driven 4-pole ZDF ladder |
| 4 | `CS-80 Horizon` | `Analog Poly` | Cinema Brass | Wide 4-voice unison cinema brass with slow bloom and warm tape drift |
| 5 | `FM Crystal Bell` | `4-Op FM` | FM Bell | Inharmonic Three-to-One metallic bell chime with cathedral reverb tail |
| 6 | `Cathedral Choir` | `SATB Choir` | Vocal Choir | 5-formant SATB choir morphing A to O with vibrato and huge FDN space |
| 7 | `Hyper Chiptune` | `8-Bit Chip` | 8-Bit Lead | Biting 25% NES pulse wave with snappy arcade envelope and tape punch |
| 8 | `Tectonic Reese` | `Reese Bass` | Reese Bass | Phase-locked mono sub under detuned saws with heavy warmth and glide |
| 9 | `Nylon Harpsichord` | `Karplus Pluck` | Physical Pluck | Physical plucked string with bright bridge comb articulation |

## 3. All 24 Continuous Parameters (`ParamId`)

Every parameter is clamped to `[min, max]`, rejects non-finite values, and accepts canonical keys or common aliases (case/hyphen/space insensitive).

### Bank 1 — Tone & Filter (`OSCILLATOR` / `FILTER`)

| Key | Aliases | Label | Range | Default | Curve | Notes |
|---|---|---|---|---|---|---|
| `cutoff_hz` | `cutoff`, `filter_cutoff` | `CUTOFF` | `40..16000` Hz | `1400.0` | Log | Low-pass base cutoff |
| `resonance` | `res`, `reso` | `RESO` | `0.0..0.95` | `0.28` | Linear | Filter resonance |
| `drive` | `filter_drive` | `DRIVE` | `0.5..4.0` x | `1.45` | Linear | Pre-filter nonlinear drive |
| `filter_env` | `env_amt` | `ENV AMT` | `-4.0..6.0` oct | `2.2` | Linear | Bipolar filter envelope depth |
| `osc_shape` | `shape`, `wave` | `SHAPE` | `0..3` (int) | `0.0` | Linear | `0=SAW`, `1=PULSE`, `2=TRI`, `3=SINE` (or FM algo / ChipWave) |
| `detune` | `osc_detune` | `DETUNE` | `0.0..50.0` ct | `8.0` | Linear | Oscillator / unison detune spread |
| `sub_level` | `sub` | `SUB` | `0.0..1.0` | `0.38` | Linear | `-1` oct sub-oscillator blend |
| `unison` | `voices` | `UNISON` | `1..8` (int) | `2.0` | Linear | Unison voice stack count |

### Bank 2 — Amp & Env (`ENVELOPE` / `MODULATION` / `OSCILLATOR`)

| Key | Aliases | Label | Range | Default | Curve | Notes |
|---|---|---|---|---|---|---|
| `attack_ms` | `attack` | `ATTACK` | `1..2000` ms | `12.0` | Log | Amplitude / filter attack |
| `decay_ms` | `decay` | `DECAY` | `10..4000` ms | `280.0` | Log | Amplitude / filter decay |
| `sustain` | — | `SUSTAIN` | `0.0..1.0` | `0.72` | Linear | Sustain level |
| `release_ms` | `release` | `RELEASE` | `10..4000` ms | `320.0` | Log | Release tail |
| `lfo_rate_hz` | `lfo_rate`, `lfo_hz` | `LFO HZ` | `0.05..20.0` Hz | `2.4` | Log | Primary LFO rate |
| `lfo_depth` | `lfo_amt`, `lfo` | `LFO AMT` | `0.0..1.0` | `0.22` | Linear | LFO pitch/PWM/cutoff depth |
| `drift` | `analog_drift` | `DRIFT` | `0.0..1.0` | `0.32` | Linear | Analog pitch/cutoff drift |
| `glide_ms` | `glide`, `portamento` | `GLIDE` | `0..500` ms | `12.0` | Linear | Portamento glide time |

### Bank 3 — FX & Master (`SPACE & FX` / `MASTER` / `OSCILLATOR`)

| Key | Aliases | Label | Range | Default | Curve | Notes |
|---|---|---|---|---|---|---|
| `chorus_mix` | `chorus` | `CHORUS` | `0.0..1.0` | `0.32` | Linear | 3-phase ensemble chorus mix |
| `delay_mix` | `delay` | `DELAY` | `0.0..0.85` | `0.22` | Linear | Stereo ping-pong delay send |
| `delay_feedback` | `feedback` | `FEEDBACK` | `0.0..0.80` | `0.34` | Linear | Delay feedback |
| `reverb_mix` | `reverb`, `space` | `REVERB` | `0.0..0.90` | `0.30` | Linear | 8-line Householder FDN reverb send |
| `reverb_decay` | `reverb_t60`, `t60` | `DECAY S` | `0.3..10.0` s | `2.2` | Log | Reverb T60 decay time |
| `warmth` | `warm`, `tape` | `WARMTH` | `0.0..1.0` | `0.35` | Linear | 2x oversampled tape saturation |
| `noise` | `noise_level` | `NOISE` | `0.0..0.5` | `0.02` | Linear | Pink/white noise blend |
| `master_gain` | `master`, `volume`, `gain` | `MASTER` | `0.0..1.2` | `0.82` | Linear | Master output level |

## 4. 5x16 Groovebox Sequencer & Scales

- **Steps:** 16 steps (`0..15`), sample-accurate at `48 kHz` with zero tempo drift across swung even/odd 16th pairs.
- **Tempo & Swing:** BPM `60.0..200.0`; Akai MPC swing `50.0%..72.0%`.
- **Lanes:**
  - `kick` (aliases: `bd`) — synthesized punchy kick drum
  - `rim` (aliases: `snare`, `sd`) — acoustic/electronic rim & snare hit
  - `clap` (aliases: `cp`) — layered stereo clap
  - `hat` (aliases: `hihat`, `hh`) — closed hat (normal) / open hat (accent)
  - `synth` (aliases: `melody`, `lead`) — quantized melodic line (`degree 1..15`, `octave 1..6`, `gate_steps 1..4`, or explicit MIDI `note 0..127` via CLI/MCP)
- **Built-in Patterns:**
  - `Midnight Pulse` — `122 BPM`, `54%` swing, `D minor`
  - `Crimson Arpeggio` — `114 BPM`, `56%` swing, `D phrygian`
  - `Velvet Garage` — `128 BPM`, `61%` swing, `F minor`
  - `Arcade Rush` — `142 BPM`, `50%` swing, `A minor`
- **Supported Scales (`ScaleChoice`):** `minor`, `major`, `dorian`, `pentatonic`, `phrygian`, `locrian`, `harmonic_minor`, `diminished`.

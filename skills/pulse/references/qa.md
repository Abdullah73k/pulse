# Pulse Silent Critic Audio QA & Export Reference

All thresholds and mastering parameters match `src/qa/{critic,render}.blood` verbatim.

## 1. Silent Critic Pass/Fail Gates

`pulse qa`, `pulse ctl qa`, and `pulse_qa` render a deterministic stereo 48 kHz mastered loop (default `2` bars, configurable `1..8`, with a 1-bar FX preroll and 128-frame cyclic loop tail crossfade) and evaluate it with Blood `pkg/audio`'s ITU-R BS.1770-4 `analyze_qa_loop`, `analyze_critic`, and `attack_contrast_db`.

| Metric (`AudioQaReport` field) | Pass Target / Gate | Meaning |
|---|---|---|
| `integrated_lufs` | `-14.0 +/- 1.5 LUFS` | BS.1770-4 integrated loudness (`QA_DEFAULT_TARGET_LUFS = -14.0`, `QA_DEFAULT_LUFS_TOL = 1.5`) |
| `true_peak_dbtp` | `<= -0.8 dBTP` | 4x oversampled true peak ceiling (mastered at `-1.0 dBTP` ceiling) |
| `clipped_samples` | `0` | Hard full-scale sample clips (`>= 1.0`) |
| `click_count` | `0` | Digital sample-step discontinuities |
| `seam_delta` / `seam_ok` | `<= 0.08` (`seam_ok == true`) | Loop wrap boundary continuity (`QA_DEFAULT_MAX_SEAM = 0.08`) |
| `stereo_correlation` | `>= 0.15` | Mono-compatibility floor (`-1` out-of-phase, `+1` mono) |
| `dc_offset` | `< 0.005` | Mean DC bias |

If any gate fails, `passed` is `false`, `notes` lists each exact failure reason, and `pulse qa` exits with code `1`.

## 2. Diagnostic Critic & Spectral Telemetry

Beyond pass/fail gates, `AudioQaReport` gives agents objective "ears" for sculpting mixes:

- **Dynamics:** `max_momentary_lufs`, `lra_lu` (Loudness Range), `rms_dbfs`, `peak_dbfs`, `crest_factor_db`.
- **4-Band Spectral Balance:** `sub_db` (sub-bass), `low_db`, `mid_db`, `high_db`, and `sub_side_db` (stereo side energy below `120 Hz` — keep low for tight mono-compatible sub bass).
- **Groove & Transient Critic:**
  - `sub_spread_db`: bar-to-bar sub energy consistency (lower dB = steadier low-end foundation).
  - `bar_env_corr`: bar-lag envelope autocorrelation (`0..1`; high values indicate tight rhythmic repetition across bars).
  - `sharp_transients` & `attack_contrast_db`: percussive snap and transient punch above body energy.

## 3. Troubleshooting Common QA Failures

- **Low `stereo_correlation` (< 0.15) or high `sub_side_db`:** reduce `chorus_mix`, `detune`, or `unison` on bass patches; prefer `Reese Bass` or `Moog Sub Pulse` for phase-locked sub energy.
- **High `seam_delta`:** reduce extreme `reverb_decay` (`> 6s`) or `delay_feedback` (`> 0.70`), or render `4` bars so slow modulation cycles settle evenly.
- **Dull or harsh balance:** inspect `sub_db` / `low_db` / `mid_db` / `high_db` and adjust `cutoff_hz`, `resonance`, `drive`, and `warmth`.

## 4. Offline WAV Export & Live Blood Score Codegen

- **Mastered WAV export (`pulse render`, `pulse ctl render`, `pulse_render_wav`):**
  - Sample rate: `48,000 Hz` stereo, mastered to `-14.0 LUFS` / `-1.0 dBTP` true-peak ceiling.
  - Formats: `pcm16` (16-bit integer), `pcm24` (24-bit integer, default), `f32` (`float32` IEEE float).
  - Deterministic seed (`0x5075_6C73`) guarantees identical audio across repeated renders.
- **Live Blood code export (`pulse export-blood`, `pulse ctl export-blood`, `pulse_export_blood`, or UI Code Drawer):**
  - Emits self-contained Blood code under `namespace pulse_export` (`pub fn render_loop() -> audio.Buffer`) reproducing the active engine, knob parameters, groove swing, musical key, and 5x16 step lanes directly on `anomalyco/blood`'s `pkg/audio`.

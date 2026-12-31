# Pulse

A native macOS Apple Liquid Glass desktop synthesizer written in **Blood** — play visually with knobs or let AI agents drive it live via CLI and MCP. `scripts/toolchain.sh` pins the compiler (`0.0.28`). Read [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) before moving code between packages.

## Commands

```sh
./scripts/install-toolchain.sh     # install SHA-256 pinned Blood 0.0.28 into .toolchain/ (or reuse ~/.blood)
./scripts/test.sh [file]           # run Blood unit tests across src/ and libs/
./scripts/store.sh lint            # run blood lint (lexicon + soundness, zero warnings)
./scripts/store.sh dead            # dead-code check rooted at pulse.main
./scripts/store.sh callers <sym>   # query callers via the shared .blood/store
./scripts/style-lint.sh            # run tools/style_lint.blood (house rules + zero Python/Perl)
blood check                        # fast typecheck & ownership check
blood test                         # run all workspace tests
blood lint                         # run compiler linter with blood-lint.json
```

- Prefer `./scripts/store.sh callers`, `show`, and `tests` over `grep`.
- The compiler and its sealed `std-store` ship together; never place an untracked `std/` folder at the repo root.
- Keep `package.lock` committed and updated via `blood pkg add` / `blood pkg lock` (official `anomalyco/blood` packages use `source: .Blood`, never vendored copies).

## Inspect the UI offscreen

**Never** use screen capture or GUI automation (`screencapture`, `cliclick`, `osascript` keystrokes, or summoning a real window) to verify the UI. Always run offscreen via headless Metal / `FakeShell`:

```sh
SOCK="/tmp/pulse-$$.sock"
./.build/pulse --demo --headless-daemon --socket "$SOCK" &
./.build/pulse ctl --socket "$SOCK" inspect                 # UI tree, knob rects, layout audit warnings
./.build/pulse ctl --socket "$SOCK" screenshot /tmp/p.png   # full-window offscreen Metal PNG
./.build/pulse ctl --socket "$SOCK" qa                      # audio silent-critic LUFS/peak/spectrum metrics
./.build/pulse ctl --socket "$SOCK" quit
```

One-shot visual and motion checks:

```sh
./.build/pulse --demo --headless-render /tmp/pulse.png --frames 3
./.build/pulse --demo --motion-trace
```

Use `--demo` for all screenshots, traces, and proofs. Never commit personal paths, private state, or local logs.

## Writing Blood

Follow Blood `0.0.28` idioms (`blood guide style`, `blood guide naming`) and enforce zero warnings under `blood-lint.json` (`{"lexicon": true, "allow": []}`):

- **Locals and ownership:** write `let` (never removed `let mut`). Parameters borrow by default; pass ownership explicitly with `move`. Derive `@derive(Copy)` for small scalar/value structs (`<= 64` bytes). Prefer `Option<T>` over sentinel values and `let x = opt ?? return .None`.
- **Syntax and naming:** no trailing semicolons `;`. Never declare a custom enum variant named `None` (reserve `.None` for `Option`). Avoid banned suffixes (`*Opts`, `*Cfg`, `*Err`, `*Info`, `*Ctx`, `*Ctrl`). Mark every item `pub` or `priv` explicitly.
- **File organization:** keep `src/` organized by domain (max depth 3, no `util/`, `helpers/`, or `common/`, no `foo/foo.blood`). Keep non-test `.blood` files `<= 750` lines and all `.blood` files `<= 800` lines. Name test files `*_tests.blood` with **zero `pub` declarations**.
- **Effect-layer boundary:** compose runtime services via `pub layer AppServices = { ... }`. Declare narrow `needs { ... }` on leaf functions and `needs { AppServices }` on orchestrators. Provide `AppLive` and `AppDemo` **only** at the root in `src/main.blood`, and `AppTest` in `*_tests.blood`. Never `provide` a `.Live` service inline inside `src/`.
- **Platform FFI isolation:** confine `extern service` and `ui.WindowHost` / CoreAudio / control-socket host calls to `libs/pulse_*`, `src/host/*`, and the `src/main.blood` root. C and Objective-C host files must compile cleanly with `-std=c23 -Wall -Wextra -Werror`.
- **UI and hot paths:** never cache `ui.StyleId` across frames; hoist `v.style(...)` outside loops. Avoid `v.width()`/`v.height()` (use `v.vp()`). Put `@budget(max_heap_allocs: 0)` on private per-frame DSP, layout, and paint helpers (keep `@budget` off `pub fn`). Stay within `pkg/ui` canvas budgets (`<= 256` strokes, `<= 128` tris per canvas).
- **Zero Python/Perl tooling:** write repository tools in Blood under `tools/*.blood` (run with `blood run tools/<name>.blood`) and keep `scripts/*.sh` as thin POSIX/bash wrappers. Never add `.py` or `.pl` files or invoke `python`/`python3`/`perl`.

## Before opening a PR

1. Keep PRs focused, bite-sized, and within their planned file ownership.
2. Run all local gates and paste their exact output in the PR verification section:
   - `blood check`
   - `blood lint`
   - `./scripts/style-lint.sh`
   - `./scripts/test.sh`
   - Any touched C/Obj-C host tests (`-std=c23 -Wall -Wextra -Werror`) and headless visual/audio QA checks.
3. Ensure zero warnings, zero skipped regressions, and a clean `git status` (no `.blood/`, `.build/`, or temp files).

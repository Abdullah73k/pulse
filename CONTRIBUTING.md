# Contributing to Pulse

Thank you for contributing to Pulse. Pulse is built in [Blood](https://blood-lang.org) for macOS Apple Silicon and follows strict engineering, testing, and visual/audio QA gates.

## Prerequisites

- macOS on Apple Silicon (`arm64`) with Xcode Command Line Tools (`clang` supporting `-std=c23`, Metal and AudioToolbox frameworks)
- Pinned Blood toolchain (`0.0.28`, listed in `workspace.blood` and `scripts/toolchain.sh`)

Install or verify the pinned toolchain:

```sh
./scripts/install-toolchain.sh
```

If you already installed Blood `0.0.28` via `blood-lang.org/install.sh`, `scripts/toolchain.sh` automatically verifies its SHA-256 and reuses `~/.blood/toolchains/v0.0.28`.

## Local verification gates

Every pull request must pass all checks with zero warnings:

```sh
blood check
blood lint
./scripts/style-lint.sh
./scripts/test.sh
```

## Pull request guidelines

- **Keep PRs bite-sized:** one cohesive concern per PR with clear, disjoint file ownership.
- **Read `AGENTS.md` and `docs/ARCHITECTURE.md`:** follow Pulse's Blood style rules, effect-layer boundaries (`AppServices`), and offscreen UI inspection policy.
- **Write tests beside code:** place unit tests in sibling `*_tests.blood` files with zero `pub` declarations so test edits stay in the `.Leaf` batch.
- **No Python or Perl tooling:** author repo scripts in Blood under `tools/*.blood`, wrapped by thin shell scripts under `scripts/` when needed.
- **Visual and audio changes:** include headless Metal PNG verification and audio critic metrics when changing UI widgets or DSP behavior.
- **Release notes:** user-facing changes for a release belong in `changelog/<version>.md`.

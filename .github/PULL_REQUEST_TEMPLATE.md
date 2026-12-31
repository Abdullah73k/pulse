## What and why

<!-- Summarize what changed and the problem or PR milestone it addresses. -->

## Verification

<!-- Exact commands run and their observed results. -->

```sh
blood check
blood lint
./scripts/style-lint.sh
./scripts/test.sh
```

## Checklist

- [ ] Focused unit tests added in `*_tests.blood` (zero `pub` exports).
- [ ] `blood check`, `blood lint`, `./scripts/style-lint.sh`, and `./scripts/test.sh` pass with zero warnings.
- [ ] UI or audio changes include offscreen headless verification (no `screencapture`/`cliclick`/`osascript`).
- [ ] No local paths, secrets, `.blood/`, `.build/`, or generated artifacts in the diff.

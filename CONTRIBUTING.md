# Contributing

Thanks for helping improve `setup-blood`. This is a community project by Akash Priyadarshi and is not affiliated with Anomaly.

## Local checks

Before opening a pull request, run all local gates:

```sh
bash -n scripts/resolve-release.sh scripts/install-blood.sh tests/smoke.sh
bash tests/smoke.sh
actionlint .github/workflows/ci.yml
```

## Rules

- Keep scripts pure `bash` with zero npm or Python runtime dependencies (fallback tools such as `jq`/`python3`/`7z`/`pwsh` are used only when available on the runner).
- Keep every GitHub Action in `action.yml` and `.github/workflows/` pinned to a full 40-hex commit SHA with an exact version comment.
- Cache only the downloaded release archive — never the extracted toolchain or `SHA256SUMS.txt`.
- Pass untrusted inputs and `github.action_path` through `env:`, never interpolated directly into shell command strings.
- Keep `EOL` as `LF` (`.gitattributes` enforces this for `.sh` and `.yml` files).
- One logical change per PR. Do not add secrets, tokens, or personal machine paths.

## Adding tests

Add offline regression tests in [`tests/smoke.sh`](tests/smoke.sh) for any bug fix or new input handling path. Real runner verification runs automatically across `ubuntu-latest`, `ubuntu-24.04-arm`, `macos-latest`, and `windows-latest` in [`.github/workflows/ci.yml`](.github/workflows/ci.yml).

# setup-blood

Composite GitHub Action to install the official [Blood programming language](https://github.com/anomalyco/blood) toolchain with fresh **SHA-256 verification** and optional release-archive caching.

Community project by [Akash Priyadarshi](https://akashpriyadarshi.is-a.dev) — not affiliated with Anomaly. Built to answer community CI-matrix conventions ([`anomalyco/blood#4790`](https://github.com/anomalyco/blood/issues/4790)) and pair with [Awesome Blood · Verified](https://awesome-blood.pages.dev/).

## Quick Start

```yaml
steps:
  - uses: actions/checkout@v7
  - uses: AkashPriyadarshii/setup-blood@v0.1.0
    with:
      version: '0.0.26' # or 'latest'
      check: 'true'     # optional: runs `blood check`
```

## Matrix Recipe (Answers `#4790`)

Test a Blood package across the previous and latest releases without failing fast:

```yaml
jobs:
  check:
    runs-on: ${{ matrix.os }}
    timeout-minutes: 10
    permissions:
      contents: read
    strategy:
      fail-fast: false
      matrix:
        os: [ubuntu-latest, macos-latest]
        blood: ['0.0.25', '0.0.26']
    steps:
      - uses: actions/checkout@v7
        with:
          persist-credentials: false
      - uses: AkashPriyadarshii/setup-blood@v0.1.0
        with:
          version: ${{ matrix.blood }}
      - run: blood check
```

## Inputs

| Input | Default | Description |
|---|---|---|
| `version` | `'latest'` | Blood release version (`0.0.26`, `v0.0.26`, or `latest`). |
| `cache` | `'true'` | Cache the downloaded release archive (checksums are still fetched fresh every run). |
| `github-token` | `''` | Optional token used only when resolving `latest` against GitHub API rate limits. |
| `add-to-path` | `'true'` | Append the extracted binary directory to `GITHUB_PATH`. |
| `check` | `'false'` | Run `blood check` after installation. |
| `working-directory` | `'.'` | Directory used when `check: 'true'`. |

## Outputs

| Output | Description |
|---|---|
| `version` | Resolved semantic version (e.g. `0.0.26`). |
| `tag` | Resolved release tag (e.g. `v0.0.26`). |
| `bin-path` | Full path to the extracted `blood` binary. |
| `cache-hit` | Whether the release archive hit the cache (`'true'` or `'false'`). |

Also exports `BLOOD_TOOLCHAIN`, `BLOOD_BIN`, and `BLOOD_STD_STORE` (when present) to `GITHUB_ENV`.

## Supported Platforms

| Runner | Official Target |
|---|---|
| `ubuntu-latest` (`x86_64`) | `linux-x86_64` (`.tar.gz`) |
| `ubuntu-24.04-arm` (`arm64`) | `linux-arm64` (`.tar.gz`) |
| `macos-latest` (`arm64`) | `macos-arm64` (`.tar.gz`) |
| `windows-latest` (`x86_64`) | `windows-x86_64` (`.zip`, experimental upstream) |

## Security Model

- Only the downloaded release **archive** is cached (`~/.cache/blood-ci/downloads/<tag>`), never the extracted toolchain or `SHA256SUMS.txt`.
- `SHA256SUMS.txt` is **always fetched fresh** into a temporary directory outside the cache and matched literally (CRLF-safe) via `awk` + `sha256sum`/`shasum -a 256`. A checksum mismatch discards the cached archive and re-downloads once; a missing entry or second mismatch fails fast.
- Workflow env overrides (`BLOOD_BASE_URL`, `BLOOD_ARCHIVE_CACHE`, `BLOOD_TOOLCHAIN_DIR`, `BLOOD_OVERRIDE_OS`, `BLOOD_OVERRIDE_ARCH`) are explicitly blanked inside `action.yml`.
- `actions/cache` is pinned to a full 40-hex commit SHA (`v6.1.0`, Node 24-native).
- Extracts into `$RUNNER_TEMP/blood-toolchain/<version>` so your repository checkout stays clean.

## Local Checks

```sh
bash -n scripts/resolve-release.sh scripts/install-blood.sh tests/smoke.sh
bash tests/smoke.sh
actionlint .github/workflows/ci.yml
```

## Related

- [Awesome Blood · Verified](https://awesome-blood.pages.dev/) — live `blood check` CI compatibility matrix & badges
- [`anomalyco/blood`](https://github.com/anomalyco/blood) — Blood programming language

## License

[MIT](LICENSE)

<div align="center">

# setup-blood

Composite GitHub Action to install the official [Blood programming language](https://github.com/anomalyco/blood) toolchain with fresh **SHA-256 verification** and optional archive caching.

[![CI](https://github.com/AkashPriyadarshii/setup-blood/actions/workflows/ci.yml/badge.svg)](https://github.com/AkashPriyadarshii/setup-blood/actions/workflows/ci.yml) [![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE) [![Platforms](https://img.shields.io/badge/platforms-linux--x64%20%7C%20linux--arm64%20%7C%20macos--arm64%20%7C%20win--x64-informational.svg)](#supported-platforms)

[Quick Start](#quick-start) · [Matrix Recipe](#matrix-recipe-answers-4790) · [Security Model](#security-model) · [Awesome Blood · Verified](https://awesome-blood.pages.dev/)

</div>

> [!NOTE]
> A community project by [Akash Priyadarshi](https://akashpriyadarshi.is-a.dev), not affiliated with or endorsed by [Anomaly](https://anoma.ly).

> [!WARNING]
> Blood is early pre-alpha software with frequent breaking releases and unaudited crypto/TLS. Official `windows-x86_64` archives are marked experimental upstream.

**Who this is for:** Blood package maintainers and tool authors who want reproducible, SHA-256-verified GitHub Actions CI across releases ([`anomalyco/blood#4790`](https://github.com/anomalyco/blood/issues/4790)).

## Quick Start

Pin to the full commit SHA of `main` until `v0.1.0` is tagged after the 4-OS CI matrix is green:

```yaml
steps:
  - uses: actions/checkout@v7
  - uses: AkashPriyadarshii/setup-blood@main # replace with release SHA or tag once tagged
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
        os: [ubuntu-latest, ubuntu-24.04-arm, macos-latest, windows-latest]
        blood: ['0.0.25', '0.0.26']
    steps:
      - uses: actions/checkout@v7
        with:
          persist-credentials: false
      - uses: AkashPriyadarshii/setup-blood@main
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
| `bin-path` | Full path to the extracted `blood` binary (`cygpath -w` normalized on Windows). |
| `cache-hit` | Whether the release archive hit the cache (`'true'` or `'false'`). |

Also exports `BLOOD_TOOLCHAIN`, `BLOOD_BIN`, and `BLOOD_STD_STORE` (when present) to `GITHUB_ENV`.

## Supported Platforms

| Runner | Official Target | Extractor |
|---|---|---|
| `ubuntu-latest` (`x86_64`) | `linux-x86_64` (`.tar.gz`) | `tar` |
| `ubuntu-24.04-arm` (`arm64`) | `linux-arm64` (`.tar.gz`) | `tar` |
| `macos-latest` (`arm64`) | `macos-arm64` (`.tar.gz`) | `tar` |
| `windows-latest` (`x86_64`) | `windows-x86_64` (`.zip`, experimental upstream) | `unzip` → `7z` → PowerShell `Expand-Archive` → `python3 -m zipfile` |

## Security Model

- Only the downloaded release **archive** is cached (`~/.cache/blood-ci/downloads/<tag>`), never the extracted toolchain or `SHA256SUMS.txt`.
- `SHA256SUMS.txt` is **always fetched fresh** into a `mktemp -d` directory outside the cache and matched literally (CRLF-safe) via `awk` + `sha256sum`/`shasum -a 256`. A checksum mismatch discards the cached archive and re-downloads once; a missing entry or second mismatch fails fast.
- Internal test-override env vars (`BLOOD_BASE_URL`, `BLOOD_ARCHIVE_CACHE`, `BLOOD_TOOLCHAIN_DIR`, `BLOOD_OVERRIDE_OS`, `BLOOD_OVERRIDE_ARCH`) are explicitly blanked inside `action.yml`.
- Optional `github-token` is passed to `curl` via stdin (`--config -`), never on argv.
- `actions/cache` is pinned to a full 40-hex commit SHA (`v6.1.0`, Node 24-native).
- Extracts into `$RUNNER_TEMP/blood-toolchain/<version>` so your repository checkout stays clean.

See [`SECURITY.md`](SECURITY.md) for full scope and private vulnerability reporting.

## FAQ

**Does `setup-blood` cache the extracted compiler?**
No. Only the release archive is cached; the compiler is extracted fresh into `$RUNNER_TEMP` after verifying the checksum against a freshly fetched `SHA256SUMS.txt`.

**When do I need `github-token`?**
Only when `version: 'latest'` hits unauthenticated GitHub REST API rate limits. Pinned versions (like `'0.0.26'`) do not call the GitHub API at all.

**Why does it use `bash` with zero npm dependencies?**
Fewer supply-chain dependencies, instant startup with no Node install step, and parity across Linux, macOS, and Windows Git Bash runners.

## Local Checks

```sh
bash -n scripts/resolve-release.sh scripts/install-blood.sh tests/smoke.sh
bash tests/smoke.sh
actionlint .github/workflows/ci.yml
```

## Contributing & Governance

- [CONTRIBUTING.md](CONTRIBUTING.md) — local gates, rules, and test expectations
- [SECURITY.md](SECURITY.md) — supply-chain invariants and private GHSA reporting
- [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md) — community norms
- [NOTICE.md](NOTICE.md) — non-affiliation and attribution
- [CHANGELOG.md](CHANGELOG.md) — release history

## Related

- [Awesome Blood · Verified](https://awesome-blood.pages.dev/) — live `blood check` CI compatibility matrix & SVG badges
- [`AkashPriyadarshii/awesome-blood`](https://github.com/AkashPriyadarshii/awesome-blood) — community compatibility matrix repo
- [`anomalyco/blood`](https://github.com/anomalyco/blood) — Blood programming language

## Maintainer & Support

Maintained by [Akash Priyadarshi](https://akashpriyadarshi.is-a.dev) · [GitHub](https://github.com/AkashPriyadarshii) · [LinkedIn](https://linkedin.com/in/akashpriyadarshii) · [X](https://x.com/AkashPdarshii)

Support: [GitHub Sponsors](https://github.com/sponsors/AkashPriyadarshii) · [Buy Me a Coffee](https://buymeacoffee.com/AkashPriyadarshi)

## License

[MIT](LICENSE)

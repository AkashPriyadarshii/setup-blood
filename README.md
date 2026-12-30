<div align="center">

# setup-blood (`Setup Blood Verified`)

Composite GitHub Action to install the official [Blood programming language](https://github.com/anomalyco/blood) toolchain with fresh **SHA-256 verification** and optional archive caching.

[![CI](https://github.com/AkashPriyadarshii/setup-blood/actions/workflows/ci.yml/badge.svg)](https://github.com/AkashPriyadarshii/setup-blood/actions/workflows/ci.yml) [![Release](https://img.shields.io/github/v/release/AkashPriyadarshii/setup-blood?include_prereleases&style=flat-square)](https://github.com/AkashPriyadarshii/setup-blood/releases) [![Stars](https://img.shields.io/github/stars/AkashPriyadarshii/setup-blood?style=flat-square&label=stars)](https://github.com/AkashPriyadarshii/setup-blood/stargazers) [![Blood tested 0.0.26](https://img.shields.io/badge/blood%20tested-0.0.28-brightgreen.svg)](TESTED_BLOOD_VERSION) [![Awesome Blood Verified](https://awesome-blood.pages.dev/badges/AkashPriyadarshii/setup-blood.svg)](https://awesome-blood.pages.dev/projects/AkashPriyadarshii/setup-blood) [![Marketplace](https://img.shields.io/badge/marketplace-Setup%20Blood%20Verified-blue.svg)](https://github.com/marketplace/actions/setup-blood-verified) [![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

[Quick Start](#quick-start) · [Matrix Recipe](#matrix-recipe-answers-4790) · [Security Model](#security-model) · [Automation](#automation) · [Limits](#limits-and-non-goals) · [Ecosystem](#ecosystem) · [Awesome Blood · Verified](https://awesome-blood.pages.dev/)

</div>

> [!NOTE]
> A community project by [Akash Priyadarshi](https://akashpriyadarshi.is-a.dev), not affiliated with or endorsed by [Anomaly](https://anoma.ly).

> [!WARNING]
> Blood is early pre-alpha software with frequent breaking releases and unaudited crypto/TLS. Official `windows-x86_64` archives are marked experimental upstream.

**Who this is for:** Blood package maintainers and tool authors who want reproducible, SHA-256-verified GitHub Actions CI across releases ([`anomalyco/blood#4790`](https://github.com/anomalyco/blood/issues/4790)).

> **Note on the Awesome Blood badge:** `setup-blood` is a Bash/YAML GitHub Action with no `package.blood` manifest, so the `awesome-blood` matrix honestly stamps it `skip` (just like `blood-flake`). Its real 4-OS install status is tracked by the **CI** badge above and [`TESTED_BLOOD_VERSION`](TESTED_BLOOD_VERSION) (currently Blood **`0.0.26`**: note Blood is `0.0.x`, not `0.26`).

## Quick Start

Pin to `v0.1.1` (or the full commit SHA of `v0.1.1` for strict immutability):

```yaml
steps:
  - uses: actions/checkout@v7
  - uses: AkashPriyadarshii/setup-blood@v0.1.1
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
      - uses: AkashPriyadarshii/setup-blood@v0.1.1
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

## Automation

- **Auto-track new Blood releases ([`watch-blood.yml`](.github/workflows/watch-blood.yml)):** Runs every 6 hours (`workflow_dispatch` supported). When `anomalyco/blood` publishes a release newer than [`TESTED_BLOOD_VERSION`](TESTED_BLOOD_VERSION), it tests the action across all 4 OS runners (`ubuntu-latest`, `ubuntu-24.04-arm`, `macos-latest`, `windows-latest`), promotes `TESTED_BLOOD_VERSION` + the badge on 4/4 pass, or opens/updates one deduped failure issue on any failure.
- **Auto-release on tag ([`release.yml`](.github/workflows/release.yml)):** Pushing a `v*.*.*` tag runs offline smoke tests and creates the GitHub Release automatically (`--prerelease` for `v0.*.*`).
- **Auto-bump pinned actions ([`dependabot.yml`](.github/dependabot.yml)):** Weekly PRs updating SHA-pinned GitHub Actions.
- **Users get new Blood releases automatically** because `version` defaults to `'latest'`.

## Local Checks

```sh
bash -n scripts/resolve-release.sh scripts/install-blood.sh tests/smoke.sh
bash tests/smoke.sh
actionlint .github/workflows/ci.yml
```

## Contributing & Governance

- [CONTRIBUTING.md](CONTRIBUTING.md): local gates, rules, and test expectations
- [SECURITY.md](SECURITY.md): supply-chain invariants and private GHSA reporting
- [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md): community norms
- [NOTICE.md](NOTICE.md): non-affiliation and attribution
- [CHANGELOG.md](CHANGELOG.md): release history

## Limits and Non-Goals

- **No compiler caching:** only the signed/checksummed release archive is cached, never extracted binaries.
- **No `windows-x86_64` stability guarantee:** upstream Blood marks Windows archives experimental.
- **No automatic dependency fetching:** use `blood pkg fetch` in a subsequent step if your repo has `package.lock`.

## Ecosystem

- [Awesome Blood · Verified](https://awesome-blood.pages.dev/): live `blood check` CI compatibility matrix & SVG badges ([repo](https://github.com/AkashPriyadarshii/awesome-blood))
- [`blood-croniter`](https://github.com/AkashPriyadarshii/blood-croniter): cron expression engine in Blood (`9.4 KB` WASM, `17.07x` faster than Python `croniter`)
- [`blood-rrule`](https://github.com/AkashPriyadarshii/blood-rrule): zero-dependency RFC 5545 `RRULE` engine in Blood (`23 KB` WASM)
- [`blood-jni-android`](https://github.com/AkashPriyadarshii/blood-jni-android): Kotlin/Android JNI bridge (`arm64-v8a`, 16 KB ELF aligned)
- [`anomalyco/blood`](https://github.com/anomalyco/blood): Blood programming language

## Star History

<a href="https://star-history.com/#AkashPriyadarshii/setup-blood&Date">
  <img src="https://api.star-history.com/svg?repos=AkashPriyadarshii/setup-blood&type=Date" alt="Star History Chart" width="100%" />
</a>

## Maintainer & Support

**Akash Priyadarshi**, Patna, Bihar, India · [Portfolio](https://akashpriyadarshi.is-a.dev) · [GitHub](https://github.com/AkashPriyadarshii) · [LinkedIn](https://linkedin.com/in/akashpriyadarshii) · [X](https://x.com/AkashPdarshii)

<p>
  <a href="https://github.com/sponsors/AkashPriyadarshii"><img alt="GitHub Sponsors" src="https://img.shields.io/badge/GitHub%20Sponsors-ea4aaa?style=flat-square&logo=githubsponsors&logoColor=white" /></a>
  <a href="https://buymeacoffee.com/AkashPriyadarshi"><img alt="Buy Me a Coffee" src="https://img.shields.io/badge/Buy%20Me%20a%20Coffee-ffdd00?style=flat-square&logo=buy-me-a-coffee&logoColor=black" /></a>
</p>

## License

[MIT](LICENSE)

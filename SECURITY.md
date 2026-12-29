# Security Policy

## Scope

`setup-blood` downloads official [`anomalyco/blood`](https://github.com/anomalyco/blood) release archives onto GitHub Actions runners. Its supply-chain and isolation invariants are:

- **Archive-only caching:** Only the downloaded release archive is stored in `~/.cache/blood-ci/downloads/<tag>`. Neither the extracted toolchain nor `SHA256SUMS.txt` is cached.
- **Fresh checksum verification:** `SHA256SUMS.txt` is fetched fresh on every run into a `mktemp -d` directory outside the cache and matched literally (CRLF-safe) via `awk` + `sha256sum`/`shasum -a 256`. A checksum mismatch discards the cached archive and re-downloads once; a missing entry or second mismatch fails the job.
- **No env-override hijacking:** `action.yml` explicitly blanks internal test hooks (`BLOOD_BASE_URL`, `BLOOD_ARCHIVE_CACHE`, `BLOOD_TOOLCHAIN_DIR`, `BLOOD_OVERRIDE_OS`, `BLOOD_OVERRIDE_ARCH`).
- **Token hygiene:** When `github-token` is provided to resolve `latest`, the Authorization header is piped via `curl --config -` so it does not appear in process argv.
- **Input validation & path safety:** Semver, tag/version parity, target tuple, and archive extension are re-validated before any `rm -rf` or extraction. `actions/cache` is pinned to a full 40-hex commit SHA.
- **No compiler redistribution:** The action fetches binaries directly from `anomalyco/blood` GitHub Releases.

For untrusted PR/third-party check jobs, warm the archive cache in a trusted upstream job and use read-only restore instead of saving caches from untrusted code.

## Reporting a Vulnerability

Please report vulnerabilities (checksum bypass, workflow/command injection, token exposure, cache poisoning, or path traversal) privately via **GitHub Security Advisories**:

https://github.com/AkashPriyadarshii/setup-blood/security/advisories/new

Do not open a public issue with exploit details. Include the affected file/line, reproduction steps, and expected impact.

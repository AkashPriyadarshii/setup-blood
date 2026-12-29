# Changelog

## 0.1.1 (2026-12-29)

- Renamed Marketplace action title in `action.yml` from `Setup Blood` to `Setup Blood Verified` to avoid collision with existing Marketplace actions (`Setup Blood`, `Setup Blood Toolchain`).

## 0.1.0 (2026-12-29)

- Initial composite GitHub Action for installing official `anomalyco/blood` releases.
- Supports `linux-x86_64`, `linux-arm64`, `macos-arm64`, and `windows-x86_64`.
- Resolves `latest` or pinned semver tags, caches release archives with SHA-pinned `actions/cache@v6.1.0`, and verifies `SHA256SUMS.txt` fresh every run.
- Exports `BLOOD_TOOLCHAIN`, `BLOOD_BIN`, `BLOOD_STD_STORE`, and optional `check: 'true'` step.

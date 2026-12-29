# setup-blood Repo Rules

Composite GitHub Action installing official `anomalyco/blood` releases with fresh SHA-256 verification and archive caching.

## Facts

- Zero npm/Python dependencies; pure POSIX-friendly `bash` + SHA-pinned `actions/cache@v6.1.0`.
- Commands: `bash -n scripts/*.sh tests/*.sh`, `bash tests/smoke.sh`, `actionlint .github/workflows/ci.yml`.
- Cache invariant: cache ONLY the downloaded archive, NEVER the extracted toolchain; always fetch `SHA256SUMS.txt` fresh.
- Targets: `linux-x86_64`, `linux-arm64`, `macos-arm64`, `windows-x86_64`.

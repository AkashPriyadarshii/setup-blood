## Summary

- What changed and why:
- Affected platforms (`linux-x86_64` / `linux-arm64` / `macos-arm64` / `windows-x86_64`):

## Checklist

- [ ] Passed `bash -n scripts/resolve-release.sh scripts/install-blood.sh tests/smoke.sh`
- [ ] Passed `bash tests/smoke.sh`
- [ ] Passed `actionlint .github/workflows/ci.yml`
- [ ] Every `uses:` action is pinned to a full 40-hex commit SHA with a version comment
- [ ] `SHA256SUMS.txt` and extracted toolchain remain outside the cache directory
- [ ] No secrets, tokens, or personal machine paths committed

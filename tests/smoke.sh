#!/usr/bin/env bash
# Offline smoke tests for resolve-release.sh and install-blood.sh.
# Exercises target detection, version parsing, SHA-256 verification, and tamper rejection.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "${TMP}"' EXIT

assert_contains() {
  local haystack="$1" needle="$2" label="$3"
  if ! printf '%s' "${haystack}" | grep -qF "${needle}"; then
    echo "FAIL [${label}]: expected output to contain '${needle}', got: ${haystack}" >&2
    exit 1
  fi
  echo "PASS [${label}]"
}

# 1. Target detection + pinned version normalization
out_file="${TMP}/out-linux"
INPUT_VERSION="0.0.26" BLOOD_OVERRIDE_OS="Linux" BLOOD_OVERRIDE_ARCH="x86_64" GITHUB_OUTPUT="${out_file}" \
  bash "${ROOT}/scripts/resolve-release.sh" >/dev/null
assert_contains "$(cat "${out_file}")" "target=linux-x86_64" "linux x86_64 target"
assert_contains "$(cat "${out_file}")" "tag=v0.0.26" "tag prefix normalized"
assert_contains "$(cat "${out_file}")" "version=0.0.26" "version stripped"

out_mac="${TMP}/out-mac"
INPUT_VERSION="v0.0.26" BLOOD_OVERRIDE_OS="Darwin" BLOOD_OVERRIDE_ARCH="arm64" GITHUB_OUTPUT="${out_mac}" \
  bash "${ROOT}/scripts/resolve-release.sh" >/dev/null
assert_contains "$(cat "${out_mac}")" "target=macos-arm64" "macos arm64 target"
assert_contains "$(cat "${out_mac}")" "ext=tar.gz" "macos tar.gz ext"

out_win="${TMP}/out-win"
INPUT_VERSION="v0.0.26" BLOOD_OVERRIDE_OS="MINGW64_NT-10.0" BLOOD_OVERRIDE_ARCH="x86_64" GITHUB_OUTPUT="${out_win}" \
  bash "${ROOT}/scripts/resolve-release.sh" >/dev/null
assert_contains "$(cat "${out_win}")" "target=windows-x86_64" "windows x86_64 target"
assert_contains "$(cat "${out_win}")" "ext=zip" "windows zip ext"

# 2. Invalid version rejected
if INPUT_VERSION="not-a-version" BLOOD_OVERRIDE_OS="Linux" BLOOD_OVERRIDE_ARCH="x86_64" \
  bash "${ROOT}/scripts/resolve-release.sh" >/dev/null 2>&1; then
  echo "FAIL [invalid version]: expected non-zero exit" >&2
  exit 1
fi
echo "PASS [invalid version rejected]"

# 3. install-blood.sh verifies SHA-256 against a local file:// fixture release
fixture="${TMP}/release"
pkg_src="${TMP}/pkg-src"
cache="${TMP}/cache"
dest="${TMP}/toolchain"
mkdir -p "${fixture}" "${pkg_src}/std-store" "${cache}"
cat > "${pkg_src}/blood" <<'EOF'
#!/usr/bin/env bash
echo "blood 0.0.26 (fixture)"
EOF
chmod +x "${pkg_src}/blood"
archive="blood-0.0.26-linux-x86_64.tar.gz"
tar -czf "${fixture}/${archive}" -C "${pkg_src}" blood std-store
sum="$(sha256sum "${fixture}/${archive}" | awk '{print $1}')"
printf '%s  %s\n' "${sum}" "${archive}" > "${fixture}/SHA256SUMS.txt"

gh_out="${TMP}/install-out"
gh_env="${TMP}/install-env"
gh_path="${TMP}/install-path"
BLOOD_VERSION="0.0.26" BLOOD_TAG="v0.0.26" BLOOD_TARGET="linux-x86_64" BLOOD_ARCHIVE_EXT="tar.gz" \
  BLOOD_BASE_URL="file://${fixture}" BLOOD_ARCHIVE_CACHE="${cache}" BLOOD_TOOLCHAIN_DIR="${dest}" \
  GITHUB_OUTPUT="${gh_out}" GITHUB_ENV="${gh_env}" GITHUB_PATH="${gh_path}" \
  bash "${ROOT}/scripts/install-blood.sh" >/dev/null

assert_contains "$(cat "${gh_out}")" "bin-path=${dest}/blood" "install output bin-path"
assert_contains "$(cat "${gh_env}")" "BLOOD_TOOLCHAIN=0.0.26" "install env BLOOD_TOOLCHAIN"
assert_contains "$(cat "${gh_path}")" "${dest}" "install GITHUB_PATH"

# 4. Tampered archive with matching poisoned fixture fails cleanly
echo "tampered" > "${cache}/${archive}"
printf '%s  %s\n' "0000000000000000000000000000000000000000000000000000000000000000" "${archive}" > "${fixture}/SHA256SUMS.txt"
if BLOOD_VERSION="0.0.26" BLOOD_TAG="v0.0.26" BLOOD_TARGET="linux-x86_64" BLOOD_ARCHIVE_EXT="tar.gz" \
  BLOOD_BASE_URL="file://${fixture}" BLOOD_ARCHIVE_CACHE="${cache}" BLOOD_TOOLCHAIN_DIR="${dest}" \
  bash "${ROOT}/scripts/install-blood.sh" >/dev/null 2>&1; then
  echo "FAIL [tamper rejection]: expected non-zero exit on bad SHA-256" >&2
  exit 1
fi
echo "PASS [bad SHA-256 rejected]"

echo "ALL TESTS PASSED"

#!/usr/bin/env bash
# Offline smoke & regression tests for resolve-release.sh and install-blood.sh.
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

assert_fails() {
  local label="$1"
  shift
  if "$@" >/dev/null 2>&1; then
    echo "FAIL [${label}]: expected non-zero exit" >&2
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

# 2. Invalid / injected versions rejected
assert_fails "invalid version" env INPUT_VERSION="not-a-version" BLOOD_OVERRIDE_OS="Linux" BLOOD_OVERRIDE_ARCH="x86_64" bash "${ROOT}/scripts/resolve-release.sh"
assert_fails "dotdot prerelease" env INPUT_VERSION="0.0.26-.." BLOOD_OVERRIDE_OS="Linux" BLOOD_OVERRIDE_ARCH="x86_64" bash "${ROOT}/scripts/resolve-release.sh"
assert_fails "standalone install invalid version" env BLOOD_VERSION=".." BLOOD_TAG="v.." BLOOD_TARGET="linux-x86_64" bash "${ROOT}/scripts/install-blood.sh"

# 3. Single-line JSON duplicate tag_name parses top-level field (regression for greedy sed bug)
if command -v jq >/dev/null 2>&1 || command -v python3 >/dev/null 2>&1; then
  # Extract and run parse_tag_name directly from resolve-release.sh
  parsed="$(bash -c "source <(sed -n '/^parse_tag_name()/,/^}/p' '${ROOT}/scripts/resolve-release.sh'); parse_tag_name '{\"tag_name\":\"v0.0.26\",\"nested\":{\"tag_name\":\"v9.9.9\"}}'")"
  if [ "${parsed}" != "v0.0.26" ]; then
    echo "FAIL [json parse_tag_name]: expected v0.0.26, got ${parsed}" >&2
    exit 1
  fi
  echo "PASS [json parse_tag_name top-level]"
fi

# 4. Build valid fixture archive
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

# 5. Literal filename matching + CRLF + decoy wildcard line (regressions for PROBE 1 & 2)
printf 'deadbeef  blood-0X0Y26-linux-x86_64ZtarWgz\r\n%s  %s\r\n' "${sum}" "${archive}" > "${fixture}/SHA256SUMS.txt"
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

# 6. SHA256SUMS.txt must NOT be stored inside cache dir
if [ -e "${cache}/SHA256SUMS.txt" ]; then
  echo "FAIL [cache isolation]: SHA256SUMS.txt leaked into cache dir" >&2
  exit 1
fi
echo "PASS [SHA256SUMS.txt excluded from cache dir]"

# 7. Missing entry in SHA256SUMS.txt fails fast without deleting cached archive
printf '%s  other-file.tar.gz\n' "${sum}" > "${fixture}/SHA256SUMS.txt"
assert_fails "missing checksum entry fails" env BLOOD_VERSION="0.0.26" BLOOD_TAG="v0.0.26" BLOOD_TARGET="linux-x86_64" BLOOD_ARCHIVE_EXT="tar.gz" \
  BLOOD_BASE_URL="file://${fixture}" BLOOD_ARCHIVE_CACHE="${cache}" BLOOD_TOOLCHAIN_DIR="${dest}" \
  bash "${ROOT}/scripts/install-blood.sh"
if [ ! -f "${cache}/${archive}" ]; then
  echo "FAIL [fail-fast preserves cache]: cached archive was deleted on missing entry" >&2
  exit 1
fi
echo "PASS [fail-fast preserves cache on missing entry]"

# 8. Bad SHA-256 rejected
echo "tampered" > "${cache}/${archive}"
printf '%s  %s\n' "0000000000000000000000000000000000000000000000000000000000000000" "${archive}" > "${fixture}/SHA256SUMS.txt"
assert_fails "bad SHA-256 rejected" env BLOOD_VERSION="0.0.26" BLOOD_TAG="v0.0.26" BLOOD_TARGET="linux-x86_64" BLOOD_ARCHIVE_EXT="tar.gz" \
  BLOOD_BASE_URL="file://${fixture}" BLOOD_ARCHIVE_CACHE="${cache}" BLOOD_TOOLCHAIN_DIR="${dest}" \
  bash "${ROOT}/scripts/install-blood.sh"

# 9. Nested bin/ layout (matches Windows release archive layout)
win_src="${TMP}/win-src"
win_dest="${TMP}/win-toolchain"
mkdir -p "${win_src}/bin" "${win_src}/share/std-store"
cat > "${win_src}/bin/blood" <<'EOF'
#!/usr/bin/env bash
echo "blood 0.0.26 (nested bin fixture)"
EOF
chmod +x "${win_src}/bin/blood"
win_archive="blood-0.0.26-linux-x86_64.tar.gz"
tar -czf "${fixture}/${win_archive}" -C "${win_src}" bin share
win_sum="$(sha256sum "${fixture}/${win_archive}" | awk '{print $1}')"
printf '%s  %s\n' "${win_sum}" "${win_archive}" > "${fixture}/SHA256SUMS.txt"
rm -f "${cache}/${win_archive}"
win_out="${TMP}/win-out"
win_env="${TMP}/win-env"
win_path="${TMP}/win-path"
BLOOD_VERSION="0.0.26" BLOOD_TAG="v0.0.26" BLOOD_TARGET="linux-x86_64" BLOOD_ARCHIVE_EXT="tar.gz" \
  BLOOD_BASE_URL="file://${fixture}" BLOOD_ARCHIVE_CACHE="${cache}" BLOOD_TOOLCHAIN_DIR="${win_dest}" \
  GITHUB_OUTPUT="${win_out}" GITHUB_ENV="${win_env}" GITHUB_PATH="${win_path}" \
  bash "${ROOT}/scripts/install-blood.sh" >/dev/null
assert_contains "$(cat "${win_out}")" "bin-path=${win_dest}/bin/blood" "nested bin/ output bin-path"
assert_contains "$(cat "${win_path}")" "${win_dest}/bin" "nested bin/ GITHUB_PATH"
assert_contains "$(cat "${win_env}")" "BLOOD_STD_STORE=${win_dest}/share/std-store" "nested share/std-store env"

echo "ALL TESTS PASSED"

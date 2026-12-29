#!/usr/bin/env bash
# Download (or reuse cached) official Blood release archive, verify it against a freshly
# fetched SHA256SUMS.txt (stored outside the cache dir), and extract a clean toolchain into RUNNER_TEMP.
# The extracted toolchain and checksum file are never cached.
set -euo pipefail

: "${BLOOD_VERSION:?BLOOD_VERSION is required}"
: "${BLOOD_TAG:?BLOOD_TAG is required}"
: "${BLOOD_TARGET:?BLOOD_TARGET is required}"
ext="${BLOOD_ARCHIVE_EXT:-tar.gz}"
add_to_path="${BLOOD_ADD_TO_PATH:-true}"
use_cache="${BLOOD_USE_CACHE:-true}"

# Re-validate inputs before constructing paths or running rm -rf (safe for standalone calls).
if ! printf '%s' "${BLOOD_VERSION}" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z-]+(\.[0-9A-Za-z-]+)*)?$'; then
  echo "error: invalid BLOOD_VERSION '${BLOOD_VERSION}'" >&2
  exit 1
fi
if [ "${BLOOD_TAG}" != "v${BLOOD_VERSION}" ]; then
  echo "error: BLOOD_TAG '${BLOOD_TAG}' does not match BLOOD_VERSION '${BLOOD_VERSION}'" >&2
  exit 1
fi
case "${BLOOD_TARGET}" in
  linux-x86_64|linux-arm64|macos-arm64|windows-x86_64) ;;
  *) echo "error: unsupported BLOOD_TARGET '${BLOOD_TARGET}'" >&2; exit 1 ;;
esac
case "${ext}" in
  tar.gz|zip) ;;
  *) echo "error: unsupported BLOOD_ARCHIVE_EXT '${ext}'" >&2; exit 1 ;;
esac

archive="blood-${BLOOD_VERSION}-${BLOOD_TARGET}.${ext}"
base="${BLOOD_BASE_URL:-https://github.com/anomalyco/blood/releases/download/${BLOOD_TAG}}"
tmp_work="$(mktemp -d "${RUNNER_TEMP:-/tmp}/blood-dl-XXXXXX")"
trap 'rm -rf "${tmp_work}"' EXIT

if [ "${use_cache}" = "true" ]; then
  cache="${BLOOD_ARCHIVE_CACHE:-${HOME}/.cache/blood-ci/downloads/${BLOOD_TAG}}"
  mkdir -p "${cache}"
else
  cache="${tmp_work}"
fi

checksum_file="${tmp_work}/SHA256SUMS.txt"
dir="${BLOOD_TOOLCHAIN_DIR:-${RUNNER_TEMP:-/tmp}/blood-toolchain/${BLOOD_VERSION}}"

download_archive() {
  local part
  part="$(mktemp "${cache}/.blood-part-XXXXXX")"
  echo "downloading ${archive}"
  if ! curl -fsSL --connect-timeout 15 --max-time 300 --retry 3 --retry-delay 2 -o "${part}" "${base}/${archive}"; then
    rm -f "${part}"
    return 1
  fi
  mv "${part}" "${cache}/${archive}"
}

sha256_file() {
  local file="$1"
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "${file}" | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "${file}" | awk '{print $1}'
  else
    echo "error: neither sha256sum nor shasum is available" >&2
    return 1
  fi
}

if [ ! -f "${cache}/${archive}" ]; then
  download_archive
fi

# Always fetch SHA256SUMS.txt fresh into tmp_work (outside cache dir so actions/cache never stores it).
curl -fsSL --connect-timeout 15 --max-time 60 --retry 3 --retry-delay 2 -o "${checksum_file}" "${base}/SHA256SUMS.txt"

# Return codes: 0 = verified, 1 = missing entry/tool (fail fast), 2 = checksum mismatch (retry once).
verify() {
  local expected actual
  expected="$(awk -v f="${archive}" '{ sub(/\r$/, ""); if ($2 == f || $2 == "*" f) { print $1; exit } }' "${checksum_file}")"
  if [ -z "${expected}" ]; then
    echo "error: ${archive} not found in SHA256SUMS.txt" >&2
    return 1
  fi
  actual="$(sha256_file "${cache}/${archive}")" || return 1
  if [ "${actual}" != "${expected}" ]; then
    echo "checksum mismatch for ${archive}: expected ${expected}, got ${actual}" >&2
    return 2
  fi
  echo "checksum verified: ${actual}"
}

verify_rc=0
verify || verify_rc=$?
if [ "${verify_rc}" -eq 2 ]; then
  echo "discarding cached archive and re-downloading once"
  rm -f "${cache}/${archive}"
  download_archive
  verify
elif [ "${verify_rc}" -ne 0 ]; then
  exit "${verify_rc}"
fi

rm -rf "${dir}"
mkdir -p "${dir}"

case "${ext}" in
  tar.gz)
    tar -xzf "${cache}/${archive}" -C "${dir}"
    ;;
  zip)
    if command -v unzip >/dev/null 2>&1; then
      unzip -q "${cache}/${archive}" -d "${dir}"
    elif command -v 7z >/dev/null 2>&1; then
      7z x -y "-o${dir}" "${cache}/${archive}" >/dev/null
    elif command -v pwsh >/dev/null 2>&1 || command -v powershell >/dev/null 2>&1; then
      ps_bin="$(command -v pwsh || command -v powershell)"
      win_zip="${cache}/${archive}"
      win_dir="${dir}"
      if command -v cygpath >/dev/null 2>&1; then
        win_zip="$(cygpath -w "${win_zip}")"
        win_dir="$(cygpath -w "${win_dir}")"
      fi
      BLOOD_ZIP="${win_zip}" BLOOD_DIR="${win_dir}" \
        "${ps_bin}" -NoProfile -NonInteractive -Command 'Expand-Archive -LiteralPath $env:BLOOD_ZIP -DestinationPath $env:BLOOD_DIR -Force'
    elif command -v python3 >/dev/null 2>&1; then
      python3 -m zipfile -e "${cache}/${archive}" "${dir}"
    else
      echo "error: unzip, 7z, PowerShell, or python3 is required to extract ${archive}" >&2
      exit 1
    fi
    ;;
esac

if [ -x "${dir}/blood" ]; then
  bin_dir="${dir}"
  bin_path="${dir}/blood"
elif [ -x "${dir}/bin/blood" ]; then
  bin_dir="${dir}/bin"
  bin_path="${dir}/bin/blood"
elif [ -f "${dir}/blood.exe" ]; then
  bin_dir="${dir}"
  bin_path="${dir}/blood.exe"
elif [ -f "${dir}/bin/blood.exe" ]; then
  bin_dir="${dir}/bin"
  bin_path="${dir}/bin/blood.exe"
else
  echo "error: blood binary not found in ${dir} or ${dir}/bin:" >&2
  ls -la "${dir}" >&2
  exit 1
fi

std_dir=""
if [ -d "${dir}/std-store" ]; then
  std_dir="${dir}/std-store"
elif [ -d "${dir}/share/std-store" ]; then
  std_dir="${dir}/share/std-store"
else
  echo "warning: std-store directory not found under ${dir}" >&2
fi

"${bin_path}" --version
echo "toolchain ready at ${bin_dir}"

# Normalize Windows MSYS paths to native Windows paths when writing GITHUB_PATH/GITHUB_ENV/GITHUB_OUTPUT.
out_dir="${bin_dir}"
out_bin="${bin_path}"
out_std="${std_dir}"
if command -v cygpath >/dev/null 2>&1; then
  out_dir="$(cygpath -w "${bin_dir}")"
  out_bin="$(cygpath -w "${bin_path}")"
  if [ -n "${std_dir}" ]; then
    out_std="$(cygpath -w "${std_dir}")"
  fi
fi

if [ "${add_to_path}" = "true" ] && [ -n "${GITHUB_PATH:-}" ]; then
  echo "${out_dir}" >> "${GITHUB_PATH}"
fi
if [ -n "${GITHUB_ENV:-}" ]; then
  {
    echo "BLOOD_TOOLCHAIN=${BLOOD_VERSION}"
    echo "BLOOD_BIN=${out_bin}"
    if [ -n "${out_std}" ]; then
      echo "BLOOD_STD_STORE=${out_std}"
    fi
  } >> "${GITHUB_ENV}"
fi
if [ -n "${GITHUB_OUTPUT:-}" ]; then
  echo "bin-path=${out_bin}" >> "${GITHUB_OUTPUT}"
fi

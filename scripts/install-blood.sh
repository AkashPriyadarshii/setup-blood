#!/usr/bin/env bash
# Download (or reuse cached) official Blood release archive, verify it against a freshly
# fetched SHA256SUMS.txt, and extract a clean toolchain into RUNNER_TEMP.
# The extracted toolchain is never cached so untrusted code cannot poison future runs.
set -euo pipefail

: "${BLOOD_VERSION:?BLOOD_VERSION is required}"
: "${BLOOD_TAG:?BLOOD_TAG is required}"
: "${BLOOD_TARGET:?BLOOD_TARGET is required}"
ext="${BLOOD_ARCHIVE_EXT:-tar.gz}"
add_to_path="${BLOOD_ADD_TO_PATH:-true}"

archive="blood-${BLOOD_VERSION}-${BLOOD_TARGET}.${ext}"
base="${BLOOD_BASE_URL:-https://github.com/anomalyco/blood/releases/download/${BLOOD_TAG}}"
cache="${BLOOD_ARCHIVE_CACHE:-${HOME}/.cache/blood-ci/downloads/${BLOOD_TAG}}"
dir="${BLOOD_TOOLCHAIN_DIR:-${RUNNER_TEMP:-/tmp}/blood-toolchain/${BLOOD_VERSION}}"

mkdir -p "${cache}"

download_archive() {
  echo "downloading ${archive}"
  curl -fsSL --retry 3 --retry-delay 2 -o "${cache}/${archive}.part" "${base}/${archive}"
  mv "${cache}/${archive}.part" "${cache}/${archive}"
}

sha256_file() {
  local file="$1"
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "${file}" | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "${file}" | awk '{print $1}'
  else
    echo "neither sha256sum nor shasum is available" >&2
    return 1
  fi
}

if [ ! -f "${cache}/${archive}" ]; then
  download_archive
fi

# Always fetch SHA256SUMS.txt fresh so a cached archive cannot pair with a stale/poisoned checksum.
curl -fsSL --retry 3 --retry-delay 2 -o "${cache}/SHA256SUMS.txt" "${base}/SHA256SUMS.txt"

verify() {
  local expected actual
  expected="$(grep -E "[[:space:]]+\*?${archive}\$" "${cache}/SHA256SUMS.txt" | awk '{print $1}' | head -n 1 || true)"
  if [ -z "${expected}" ]; then
    echo "error: ${archive} not found in SHA256SUMS.txt" >&2
    return 1
  fi
  actual="$(sha256_file "${cache}/${archive}")"
  if [ "${actual}" != "${expected}" ]; then
    echo "checksum mismatch for ${archive}: expected ${expected}, got ${actual}" >&2
    return 1
  fi
  echo "checksum verified: ${actual}"
}

if ! verify; then
  echo "discarding cached archive and re-downloading once"
  rm -f "${cache}/${archive}"
  download_archive
  verify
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
    else
      echo "unzip is required to extract ${archive}" >&2
      exit 1
    fi
    ;;
  *)
    echo "unsupported archive extension: ${ext}" >&2
    exit 1
    ;;
esac

if [ -x "${dir}/blood" ]; then
  bin_path="${dir}/blood"
elif [ -f "${dir}/blood.exe" ]; then
  bin_path="${dir}/blood.exe"
else
  echo "error: blood binary not found at archive root (${dir}):" >&2
  ls -la "${dir}" >&2
  exit 1
fi

if [ ! -d "${dir}/std-store" ]; then
  echo "warning: std-store directory not found at archive root (${dir})" >&2
fi

"${bin_path}" --version
echo "toolchain ready at ${dir}"

if [ "${add_to_path}" = "true" ] && [ -n "${GITHUB_PATH:-}" ]; then
  echo "${dir}" >> "${GITHUB_PATH}"
fi
if [ -n "${GITHUB_ENV:-}" ]; then
  {
    echo "BLOOD_TOOLCHAIN=${BLOOD_VERSION}"
    echo "BLOOD_BIN=${bin_path}"
    if [ -d "${dir}/std-store" ]; then
      echo "BLOOD_STD_STORE=${dir}/std-store"
    fi
  } >> "${GITHUB_ENV}"
fi
if [ -n "${GITHUB_OUTPUT:-}" ]; then
  echo "bin-path=${bin_path}" >> "${GITHUB_OUTPUT}"
fi

#!/usr/bin/env bash
# Resolve Blood release tag/version and detect runner target tuple.
# Outputs (when GITHUB_OUTPUT is set): version, tag, target, ext
set -euo pipefail

raw_version="${INPUT_VERSION:-latest}"
raw_version="$(printf '%s' "${raw_version}" | tr -d '[:space:]')"

detect_target() {
  local os_name arch_name
  os_name="${BLOOD_OVERRIDE_OS:-$(uname -s)}"
  arch_name="${BLOOD_OVERRIDE_ARCH:-$(uname -m)}"

  case "${os_name}" in
    Linux*)
      case "${arch_name}" in
        x86_64|amd64) echo "linux-x86_64 tar.gz" ;;
        aarch64|arm64) echo "linux-arm64 tar.gz" ;;
        *) echo "unsupported Linux architecture: ${arch_name}" >&2; return 1 ;;
      esac
      ;;
    Darwin*)
      case "${arch_name}" in
        arm64|aarch64) echo "macos-arm64 tar.gz" ;;
        *) echo "unsupported macOS architecture: ${arch_name} (official releases publish macos-arm64)" >&2; return 1 ;;
      esac
      ;;
    MINGW*|MSYS*|CYGWIN*|Windows_NT*)
      case "${arch_name}" in
        x86_64|amd64|AMD64) echo "windows-x86_64 zip" ;;
        *) echo "unsupported Windows architecture: ${arch_name}" >&2; return 1 ;;
      esac
      ;;
    *)
      echo "unsupported OS: ${os_name}" >&2
      return 1
      ;;
  esac
}

parse_tag_name() {
  local json="$1"
  if command -v jq >/dev/null 2>&1; then
    printf '%s' "${json}" | jq -r '.tag_name // empty'
  elif command -v python3 >/dev/null 2>&1; then
    printf '%s' "${json}" | python3 -c 'import json, sys; d = json.load(sys.stdin); print(d.get("tag_name") or "")'
  else
    echo "jq or python3 is required to parse GitHub release JSON" >&2
    return 1
  fi
}

resolve_version() {
  local input="$1"
  if [ "${input}" = "latest" ] || [ -z "${input}" ]; then
    local api_url="https://api.github.com/repos/anomalyco/blood/releases/latest"
    local response tag
    # Pass Authorization header via stdin (--config -) so GH_TOKEN never appears in argv / /proc/cmdline.
    if [ -n "${GH_TOKEN:-}" ]; then
      response="$(printf 'header = "Authorization: Bearer %s"\n' "${GH_TOKEN}" | \
        curl -fsSL --connect-timeout 15 --max-time 60 --retry 3 --retry-delay 2 \
          --config - \
          -H "Accept: application/vnd.github+json" \
          -H "User-Agent: setup-blood-action" \
          "${api_url}")"
    else
      response="$(curl -fsSL --connect-timeout 15 --max-time 60 --retry 3 --retry-delay 2 \
        -H "Accept: application/vnd.github+json" \
        -H "User-Agent: setup-blood-action" \
        "${api_url}")"
    fi
    tag="$(parse_tag_name "${response}")"
    if [ -z "${tag}" ]; then
      echo "failed to resolve latest Blood release tag from GitHub API" >&2
      return 1
    fi
    printf '%s\n' "${tag}"
    return 0
  fi

  case "${input}" in
    v*) printf '%s\n' "${input}" ;;
    *) printf 'v%s\n' "${input}" ;;
  esac
}

read -r target ext <<<"$(detect_target)"
tag="$(resolve_version "${raw_version}")"
version="${tag#v}"

if ! printf '%s' "${version}" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z-]+(\.[0-9A-Za-z-]+)*)?$'; then
  echo "invalid Blood version: '${version}' (expected semver like 0.0.26 or latest)" >&2
  exit 1
fi

echo "resolved Blood ${version} (${tag}) for ${target} (.${ext})"

if [ -n "${GITHUB_OUTPUT:-}" ]; then
  {
    echo "version=${version}"
    echo "tag=${tag}"
    echo "target=${target}"
    echo "ext=${ext}"
  } >> "${GITHUB_OUTPUT}"
fi

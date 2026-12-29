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

resolve_version() {
  local input="$1"
  if [ "${input}" = "latest" ] || [ -z "${input}" ]; then
    local api_url="https://api.github.com/repos/anomalyco/blood/releases/latest"
    local auth_args=()
    if [ -n "${GH_TOKEN:-}" ]; then
      auth_args=(-H "Authorization: Bearer ${GH_TOKEN}")
    fi
    local response tag
    response="$(curl -fsSL --retry 3 --retry-delay 2 \
      -H "Accept: application/vnd.github+json" \
      -H "User-Agent: setup-blood-action" \
      "${auth_args[@]}" \
      "${api_url}")"
    tag="$(printf '%s' "${response}" | sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)"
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

if ! printf '%s' "${version}" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$'; then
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

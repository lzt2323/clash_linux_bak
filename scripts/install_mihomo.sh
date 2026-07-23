#!/usr/bin/env bash
set -euo pipefail

readonly SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
readonly PROJECT_DIR="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
readonly INSTALL_DIR="${PROJECT_DIR}/bin"
readonly INSTALL_PATH="${INSTALL_DIR}/mihomo"
TEMP_DIR=""

VERSION="${MIHOMO_VERSION:-v1.19.29}"
VERSION="v${VERSION#v}"

die() {
    printf 'ERROR: %s\n' "$*" >&2
    exit 1
}

cleanup() {
    if [[ -n "$TEMP_DIR" && -d "$TEMP_DIR" ]]; then
        rm -rf -- "$TEMP_DIR"
    fi
}

need_command() {
    command -v "$1" >/dev/null 2>&1 || die "required command not found: $1"
}

release_arch() {
    case "${MIHOMO_ARCH:-$(uname -m)}" in
        x86_64|amd64)
            printf '%s\n' "amd64"
            ;;
        aarch64|arm64)
            printf '%s\n' "arm64"
            ;;
        armv7l|armv7|arm32v7)
            printf '%s\n' "armv7"
            ;;
        *)
            die "unsupported Linux architecture: ${MIHOMO_ARCH:-$(uname -m)}"
            ;;
    esac
}

sha256_file() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | awk '{print $1}'
    elif command -v shasum >/dev/null 2>&1; then
        shasum -a 256 "$1" | awk '{print $1}'
    else
        die "sha256sum or shasum is required to verify the download"
    fi
}

official_digest() {
    local api_url="$1"
    local asset_name="$2"
    local release_json="$3"

    if ! curl --fail --silent --show-error --location \
        --connect-timeout 10 --max-time 30 \
        -H "Accept: application/vnd.github+json" \
        -H "X-GitHub-Api-Version: 2022-11-28" \
        "$api_url" -o "$release_json"; then
        return 1
    fi

    awk -v asset_name="$asset_name" '
        index($0, "\"name\": \"" asset_name "\"") {
            found = 1
            next
        }
        found && match($0, /"digest": "sha256:[[:xdigit:]]+"/) {
                digest = substr($0, RSTART, RLENGTH)
                sub(/^"digest": "sha256:/, "", digest)
                sub(/"$/, "", digest)
                print tolower(digest)
                exit
        }
    ' "$release_json"
}

install_mihomo() {
    local arch asset_name base_url api_url temp_dir archive candidate
    local expected_sha actual_sha

    need_command curl
    need_command gzip
    need_command install
    [[ "$(uname -s)" == "Linux" ]] || die "Mihomo installer supports Linux only"

    arch="$(release_arch)"
    asset_name="mihomo-linux-${arch}-${VERSION}.gz"
    base_url="${MIHOMO_RELEASE_BASE_URL:-https://github.com/MetaCubeX/mihomo/releases/download}"
    api_url="${MIHOMO_RELEASE_API_URL:-https://api.github.com/repos/MetaCubeX/mihomo/releases/tags/${VERSION}}"

    if [[ "${1:-}" == "--print-url" ]]; then
        printf '%s/%s/%s\n' "${base_url%/}" "$VERSION" "$asset_name"
        return
    fi
    [[ $# -eq 0 ]] || die "usage: $0 [--print-url]"

    temp_dir="$(mktemp -d "${TMPDIR:-/tmp}/mihomo-install.XXXXXXXX")"
    TEMP_DIR="$temp_dir"
    trap cleanup EXIT
    archive="${temp_dir}/${asset_name}"
    candidate="${temp_dir}/mihomo"

    printf 'Downloading Mihomo %s for linux/%s...\n' "$VERSION" "$arch"
    curl --fail --silent --show-error --location \
        --retry 3 --retry-delay 2 --connect-timeout 15 --max-time 300 \
        "${base_url%/}/${VERSION}/${asset_name}" -o "$archive"

    expected_sha="${MIHOMO_SHA256:-}"
    if [[ -z "$expected_sha" ]]; then
        expected_sha="$(official_digest "$api_url" "$asset_name" "${temp_dir}/release.json" || true)"
    fi

    if [[ -n "$expected_sha" ]]; then
        expected_sha="${expected_sha#sha256:}"
        [[ "$expected_sha" =~ ^[[:xdigit:]]{64}$ ]] ||
            die "MIHOMO_SHA256 or official digest is not a valid SHA-256 value"
        actual_sha="$(sha256_file "$archive")"
        [[ "${actual_sha,,}" == "${expected_sha,,}" ]] ||
            die "SHA-256 mismatch for ${asset_name}"
        printf 'Verified SHA-256: %s\n' "${actual_sha,,}"
    else
        printf '%s\n' \
            "WARNING: GitHub did not publish or return an asset digest." \
            "Set MIHOMO_SHA256 to require checksum verification." >&2
    fi

    gzip -dc -- "$archive" >"$candidate"
    chmod 0755 "$candidate"
    "$candidate" -v >/dev/null

    mkdir -p -- "$INSTALL_DIR"
    install -m 0755 "$candidate" "${INSTALL_PATH}.new"
    mv -f -- "${INSTALL_PATH}.new" "$INSTALL_PATH"
    printf 'Installed %s\n' "$INSTALL_PATH"
}

install_mihomo "$@"

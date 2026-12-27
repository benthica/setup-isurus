#!/usr/bin/env bash
# Isurus one-command installer for Linux (x86_64/aarch64) and macOS (x86_64/arm64).
# Repository: https://github.com/benthica/isurus

set -eu

REPO="benthica/isurus"
DEFAULT_VERSION="latest"
DEFAULT_PREFIX="${HOME:-/usr/local}/.local"

VERSION="${ISURUS_VERSION:-$DEFAULT_VERSION}"
PREFIX="${ISURUS_PREFIX:-$DEFAULT_PREFIX}"
FROM_SOURCE=0
DRY_RUN=0

usage() {
    cat <<'EOF'
Usage: install.sh [OPTIONS]

Install the Isurus compiler binary from GitHub Releases or build from source.

Options:
  --version <ver>   Release version to install (e.g. 3.5.0, v3.5.0, or latest)
                    [default: latest; env: ISURUS_VERSION]
  --prefix <dir>    Installation prefix; binary installs to <dir>/bin/isurus
                    [default: $HOME/.local; env: ISURUS_PREFIX]
  --from-source     Build and install from source using cargo
  --dry-run         Print detected OS/arch, URLs, and install plan without
                    downloading or modifying any files
  -h, --help        Show this help message and exit

Examples:
  curl -fsSL https://github.com/benthica/isurus/releases/latest/download/install.sh | bash
  bash scripts/install.sh --version v3.5.0 --prefix /usr/local
  bash scripts/install.sh --from-source --prefix "$HOME/.local"
  bash scripts/install.sh --dry-run
EOF
}

is_rich_term() {
    case "${ISURUS_DISPLAY:-}" in
        rich) return 0 ;;
        plain) return 1 ;;
    esac
    [ -t 1 ] && [ "${TERM:-}" != "dumb" ]
}

use_color() {
    is_rich_term || return 1
    [ -z "${NO_COLOR:-}" ] || return 1
    return 0
}

theme_colors() {
    local theme
    theme="$(printf '%s' "${ISURUS_THEME:-ocean}" | tr '[:upper:]' '[:lower:]')"
    case "$theme" in
        black-ocean|blackocean|abyss|dark)
            C_BRAND='\033[1;38;2;103;232;249m'
            C_DEEP='\033[1;38;2;2;132;199m'
            C_OK='\033[1;38;2;16;185;129m'
            C_ERR='\033[1;38;2;239;68;68m'
            C_MUTED='\033[38;2;100;116;139m'
            ;;
        mono|monochrome)
            C_BRAND='\033[1m'
            C_DEEP='\033[1m'
            C_OK='\033[1m'
            C_ERR='\033[1m'
            C_MUTED='\033[2m'
            ;;
        *)
            C_BRAND='\033[1;36m'
            C_DEEP='\033[1;34m'
            C_OK='\033[1;32m'
            C_ERR='\033[1;31m'
            C_MUTED='\033[2m'
            ;;
    esac
    C_RST='\033[0m'
}

print_banner() {
    is_rich_term || return 0
    if use_color; then
        theme_colors
    else
        C_BRAND=''; C_DEEP=''; C_OK=''; C_ERR=''; C_MUTED=''; C_RST=''
    fi
    if [ -n "${ISURUS_ASCII:-}" ]; then
        printf '%b[ISURUS]%b %binstaller%b\n' "$C_BRAND" "$C_RST" "$C_MUTED" "$C_RST"
    else
        printf '%b ╦ ╔═╗ ╦ ╦ ╦═╗ ╦ ╦ ╔═╗%b\n' "$C_BRAND" "$C_RST"
        printf '%b ║ ╚═╗ ║ ║ ╠╦╝ ║ ║ ╚═╗%b\n' "$C_DEEP" "$C_RST"
        printf '%b ╩ ╚═╝ ╚═╝ ╩╚═ ╚═╝ ╚═╝%b  %binstaller%b\n' "$C_DEEP" "$C_RST" "$C_MUTED" "$C_RST"
        printf '%b ───────────────────────────%b\n' "$C_MUTED" "$C_RST"
    fi
}

log() {
    if is_rich_term; then
        if use_color; then
            theme_colors
            printf '  %b%9s%b %s\n' "$C_BRAND" "isurus" "$C_RST" "$*"
        else
            printf '  %9s %s\n' "isurus" "$*"
        fi
    else
        printf 'isurus-install: %s\n' "$*"
    fi
}

log_ok() {
    if is_rich_term; then
        if use_color; then
            theme_colors
            printf '  %b%9s%b %s\n' "$C_OK" "done" "$C_RST" "$*"
        else
            printf '  %9s %s\n' "done" "$*"
        fi
    else
        printf 'isurus-install: %s\n' "$*"
    fi
}

err() {
    if is_rich_term && use_color; then
        theme_colors
        printf '  %b%9s%b %s\n' "$C_ERR" "error" "$C_RST" "$*" >&2
    else
        printf 'isurus-install: error: %s\n' "$*" >&2
    fi
    exit 1
}

normalize_version() {
    local raw="$1"
    if [ -z "$raw" ]; then
        err "--version requires a non-empty value"
    fi
    case "$raw" in
        latest) printf 'latest' ;;
        v*) printf '%s' "$raw" ;;
        *) printf 'v%s' "$raw" ;;
    esac
}

detect_platform() {
    local raw_os raw_arch
    raw_os="$(uname -s 2>/dev/null || printf 'unknown')"
    raw_arch="$(uname -m 2>/dev/null || printf 'unknown')"

    case "$raw_os" in
        Linux) OS_NAME="linux" ;;
        Darwin) OS_NAME="macos" ;;
        *) err "unsupported operating system: $raw_os (use scripts/install.ps1 on Windows)" ;;
    esac

    case "$raw_arch" in
        x86_64|amd64) ARCH_NAME="x86_64" ;;
        arm64|aarch64) ARCH_NAME="arm64" ;;
        *) err "unsupported CPU architecture: $raw_arch" ;;
    esac

    ASSET="isurus-${OS_NAME}-${ARCH_NAME}.tar.gz"
}

check_downloader() {
    if command -v curl >/dev/null 2>&1; then
        DOWNLOADER="curl"
    elif command -v wget >/dev/null 2>&1; then
        DOWNLOADER="wget"
    else
        err "neither curl nor wget is installed"
    fi
}

download_file() {
    local url="$1"
    local dest="$2"
    if [ "$DOWNLOADER" = "curl" ]; then
        curl -fsSL "$url" -o "$dest"
    else
        wget -qO "$dest" "$url"
    fi
}

compute_sha256() {
    local file="$1"
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$file" | awk '{print $1}'
    elif command -v shasum >/dev/null 2>&1; then
        shasum -a 256 "$file" | awk '{print $1}'
    else
        err "neither sha256sum nor shasum is available to verify SHA-256 checksums"
    fi
}

verify_checksum() {
    local archive_path="$1"
    local asset_name="$2"
    local sums_path="$3"
    local expected actual

    expected="$(awk -v target="$asset_name" '
        {
            file = $2
            sub(/^\*/, "", file)
            if (file == target) { print $1; exit }
        }
    ' "$sums_path")"

    if [ -z "$expected" ]; then
        err "no SHA-256 entry found for ${asset_name} in SHA256SUMS"
    fi

    actual="$(compute_sha256 "$archive_path")"
    if [ "$actual" != "$expected" ]; then
        err "SHA-256 mismatch for ${asset_name}: expected ${expected}, got ${actual}"
    fi
    log "SHA-256 verified for ${asset_name}"
}

check_c_compiler() {
    if command -v cc >/dev/null 2>&1; then
        log "C compiler detected: $(command -v cc)"
    elif command -v gcc >/dev/null 2>&1; then
        log "C compiler detected: $(command -v gcc) (note: install a 'cc' symlink if needed)"
    elif command -v clang >/dev/null 2>&1; then
        log "C compiler detected: $(command -v clang) (note: install a 'cc' symlink if needed)"
    else
        log "warning: no C compiler ('cc') found on PATH. Isurus emits ISO C99 and requires cc/gcc/clang to build native binaries."
    fi
}

print_path_hint() {
    local bin_dir="$1"
    case ":${PATH:-}:" in
        *":${bin_dir}:"*)
            log "${bin_dir} is already on PATH."
            ;;
        *)
            log "add ${bin_dir} to your PATH:"
            log "  export PATH=\"${bin_dir}:\$PATH\""
            ;;
    esac
}

# Parse CLI flags
while [ "$#" -gt 0 ]; do
    case "$1" in
        --version)
            [ "$#" -ge 2 ] || err "--version requires an argument"
            VERSION="$2"
            shift 2
            ;;
        --version=*)
            VERSION="${1#*=}"
            shift
            ;;
        --prefix)
            [ "$#" -ge 2 ] || err "--prefix requires an argument"
            PREFIX="$2"
            shift 2
            ;;
        --prefix=*)
            PREFIX="${1#*=}"
            shift
            ;;
        --from-source)
            FROM_SOURCE=1
            shift
            ;;
        --dry-run)
            DRY_RUN=1
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            err "unknown option: $1 (run with --help for usage)"
            ;;
    esac
done

print_banner
detect_platform
VERSION="$(normalize_version "$VERSION")"
BIN_DIR="${PREFIX%/}/bin"
DEST_BIN="${BIN_DIR}/isurus"

if [ "$VERSION" = "latest" ]; then
    BASE_URL="https://github.com/${REPO}/releases/latest/download"
else
    BASE_URL="https://github.com/${REPO}/releases/download/${VERSION}"
fi
ASSET_URL="${BASE_URL}/${ASSET}"
SUMS_URL="${BASE_URL}/SHA256SUMS"

if [ "$DRY_RUN" -eq 1 ]; then
    log "mode: $([ "$FROM_SOURCE" -eq 1 ] && printf 'from-source' || printf 'binary-release')"
    log "detected os: ${OS_NAME}"
    log "detected arch: ${ARCH_NAME}"
    log "version: ${VERSION}"
    log "prefix: ${PREFIX}"
    log "destination: ${DEST_BIN}"
    if [ "$FROM_SOURCE" -eq 1 ]; then
        log "command: cargo build --release && install -m 0755 target/release/isurus ${DEST_BIN}"
    else
        log "asset: ${ASSET}"
        log "asset url: ${ASSET_URL}"
        log "checksum url: ${SUMS_URL}"
    fi
    check_c_compiler
    print_path_hint "$BIN_DIR"
    exit 0
fi

if [ "$FROM_SOURCE" -eq 1 ]; then
    command -v cargo >/dev/null 2>&1 || err "cargo is required for --from-source installation"
    log "building Isurus from source with cargo build --release..."
    cargo build --release
    mkdir -p "$BIN_DIR"
    install -m 0755 "target/release/isurus" "$DEST_BIN"
    log_ok "installed ${DEST_BIN}"
    check_c_compiler
    print_path_hint "$BIN_DIR"
    exit 0
fi

check_downloader
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/isurus-install.XXXXXX")"
trap 'rm -rf "$TMP_DIR"' EXIT INT TERM

ARCHIVE_PATH="${TMP_DIR}/${ASSET}"
SUMS_PATH="${TMP_DIR}/SHA256SUMS"

log "downloading ${ASSET_URL}"
download_file "$ASSET_URL" "$ARCHIVE_PATH"

log "downloading ${SUMS_URL}"
download_file "$SUMS_URL" "$SUMS_PATH"

verify_checksum "$ARCHIVE_PATH" "$ASSET" "$SUMS_PATH"

log "extracting ${ASSET}"
tar -xzf "$ARCHIVE_PATH" -C "$TMP_DIR"

SRC_BIN="$(find "$TMP_DIR" -maxdepth 3 -type f -name "isurus" | head -n 1 || true)"
if [ -z "$SRC_BIN" ]; then
    err "extracted archive did not contain an 'isurus' binary"
fi

mkdir -p "$BIN_DIR"
install -m 0755 "$SRC_BIN" "$DEST_BIN"
log_ok "installed ${DEST_BIN}"

check_c_compiler
print_path_hint "$BIN_DIR"

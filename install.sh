#!/bin/sh
set -eu

ISURUS_VERSION="${ISURUS_VERSION:-latest}"
ISURUS_INSTALL_DIR="${ISURUS_INSTALL_DIR:-${HOME}/.local/bin}"
ISURUS_NO_VERIFY="${ISURUS_NO_VERIFY:-0}"

fetch() {
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL "$1" -o "$2"
  elif command -v wget >/dev/null 2>&1; then
    wget -qO "$2" "$1"
  else
    echo "Error: curl or wget is required." >&2
    exit 1
  fi
}

if [ "${ISURUS_VERSION}" = "latest" ]; then
  TMP_API="$(mktemp)"
  fetch "https://api.github.com/repos/__ORG_ISURUSNA__/isurus/releases/latest" "${TMP_API}"
  TAG="$(grep -m1 '"tag_name"' "${TMP_API}" | sed -E 's/.*"tag_name": *"([^"]+)".*/\1/')"
  rm -f "${TMP_API}"
else
  case "${ISURUS_VERSION}" in
    v*) TAG="${ISURUS_VERSION}" ;;
    *)  TAG="v${ISURUS_VERSION}" ;;
  esac
fi

OS="$(uname -s)"
ARCH="$(uname -m)"
case "${OS}-${ARCH}" in
  Linux-x86_64|Linux-amd64)    ASSET="isurus-linux-x86_64.tar.gz" ;;
  Linux-aarch64|Linux-arm64)   ASSET="isurus-linux-arm64.tar.gz" ;;
  Darwin-arm64|Darwin-aarch64) ASSET="isurus-macos-arm64.tar.gz" ;;
  Darwin-x86_64|Darwin-amd64)  ASSET="isurus-macos-x86_64.tar.gz" ;;
  *) echo "Unsupported platform: ${OS}-${ARCH}" >&2; exit 1 ;;
esac

BASE_URL="https://github.com/__ORG_ISURUSNA__/isurus/releases/download/${TAG}"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

echo "Downloading ${ASSET} (${TAG})..."
fetch "${BASE_URL}/${ASSET}" "${TMP_DIR}/${ASSET}"

if [ "${ISURUS_NO_VERIFY}" != "1" ]; then
  fetch "${BASE_URL}/SHA256SUMS" "${TMP_DIR}/SHA256SUMS"
  (
    cd "${TMP_DIR}"
    if command -v sha256sum >/dev/null 2>&1; then
      grep -F "  ${ASSET}" SHA256SUMS | tr -d '\r' | sha256sum -c -
    else
      grep -F "  ${ASSET}" SHA256SUMS | tr -d '\r' | shasum -a 256 -c -
    fi
  )
fi

mkdir -p "${ISURUS_INSTALL_DIR}"
tar -xzf "${TMP_DIR}/${ASSET}" -C "${TMP_DIR}"
mv "${TMP_DIR}/isurus" "${ISURUS_INSTALL_DIR}/isurus"
chmod +x "${ISURUS_INSTALL_DIR}/isurus"

echo "Installed Isurus to ${ISURUS_INSTALL_DIR}/isurus"
"${ISURUS_INSTALL_DIR}/isurus" --version

case ":${PATH}:" in
  *":${ISURUS_INSTALL_DIR}:"*) ;;
  *) echo "Add ${ISURUS_INSTALL_DIR} to your PATH to run 'isurus' anywhere." ;;
esac

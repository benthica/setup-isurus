#!/bin/sh
set -eu

YANT_VERSION="${YANT_VERSION:-latest}"
YANT_INSTALL_DIR="${YANT_INSTALL_DIR:-${HOME}/.local/bin}"
YANT_NO_VERIFY="${YANT_NO_VERIFY:-0}"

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

if [ "${YANT_VERSION}" = "latest" ]; then
  TMP_API="$(mktemp)"
  fetch "https://api.github.com/repos/yantna/yant/releases/latest" "${TMP_API}"
  TAG="$(grep -m1 '"tag_name"' "${TMP_API}" | sed -E 's/.*"tag_name": *"([^"]+)".*/\1/')"
  rm -f "${TMP_API}"
else
  case "${YANT_VERSION}" in
    v*) TAG="${YANT_VERSION}" ;;
    *)  TAG="v${YANT_VERSION}" ;;
  esac
fi

OS="$(uname -s)"
ARCH="$(uname -m)"
case "${OS}-${ARCH}" in
  Linux-x86_64|Linux-amd64)    ASSET="yant-linux-x86_64.tar.gz" ;;
  Linux-aarch64|Linux-arm64)   ASSET="yant-linux-arm64.tar.gz" ;;
  Darwin-arm64|Darwin-aarch64) ASSET="yant-macos-arm64.tar.gz" ;;
  Darwin-x86_64|Darwin-amd64)  ASSET="yant-macos-x86_64.tar.gz" ;;
  *) echo "Unsupported platform: ${OS}-${ARCH}" >&2; exit 1 ;;
esac

BASE_URL="https://github.com/yantna/yant/releases/download/${TAG}"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

echo "Downloading ${ASSET} (${TAG})..."
fetch "${BASE_URL}/${ASSET}" "${TMP_DIR}/${ASSET}"

if [ "${YANT_NO_VERIFY}" != "1" ]; then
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

mkdir -p "${YANT_INSTALL_DIR}"
tar -xzf "${TMP_DIR}/${ASSET}" -C "${TMP_DIR}"
mv "${TMP_DIR}/yant" "${YANT_INSTALL_DIR}/yant"
chmod +x "${YANT_INSTALL_DIR}/yant"

echo "Installed Yant to ${YANT_INSTALL_DIR}/yant"
"${YANT_INSTALL_DIR}/yant" --version

case ":${PATH}:" in
  *":${YANT_INSTALL_DIR}:"*) ;;
  *) echo "Add ${YANT_INSTALL_DIR} to your PATH to run 'yant' anywhere." ;;
esac

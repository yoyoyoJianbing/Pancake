#!/usr/bin/env bash
set -euo pipefail

REPO="yoyoyoJianbing/Pancake"
APP_NAME="Pancake.app"
INSTALL_DIR="/Applications"
TARGET_APP="${INSTALL_DIR}/${APP_NAME}"

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "Error: Pancake only supports macOS." >&2
  exit 1
fi

if [[ "$(uname -m)" != "arm64" ]]; then
  echo "Error: Pancake requires Apple Silicon (arm64)." >&2
  exit 1
fi

echo "==> Fetching latest Pancake release from GitHub..."
RELEASE_JSON="$(curl -fsSL -H "Accept: application/vnd.github+json" "https://api.github.com/repos/${REPO}/releases/latest")"

ZIP_URL="$(python3 -c '
import json, sys
data = json.load(sys.stdin)
for asset in data.get("assets", []):
    if asset.get("name", "").lower().endswith(".zip"):
        print(asset.get("browser_download_url", ""))
        break
' <<< "${RELEASE_JSON}")"

TAG_NAME="$(python3 -c '
import json, sys
print(json.load(sys.stdin).get("tag_name", "latest"))
' <<< "${RELEASE_JSON}")"

if [[ -z "${ZIP_URL}" ]]; then
  echo "Error: Could not find a .zip release asset for ${REPO}." >&2
  exit 1
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

ZIP_FILE="${TMP_DIR}/Pancake.zip"
echo "==> Downloading Pancake ${TAG_NAME}..."
curl -fL --progress-bar "${ZIP_URL}" -o "${ZIP_FILE}"

echo "==> Unpacking ${APP_NAME}..."
/usr/bin/ditto -xk "${ZIP_FILE}" "${TMP_DIR}/extracted"

SOURCE_APP="$(find "${TMP_DIR}/extracted" -maxdepth 2 -name "${APP_NAME}" -type d | head -n 1)"
if [[ -z "${SOURCE_APP}" ]]; then
  echo "Error: ${APP_NAME} not found inside downloaded archive." >&2
  exit 1
fi

echo "==> Installing to ${TARGET_APP}..."
pkill -f "Pancake.app/Contents/MacOS/Pancake" >/dev/null 2>&1 || true
sleep 0.4
rm -rf "${TARGET_APP}"
/usr/bin/ditto "${SOURCE_APP}" "${TARGET_APP}"
/usr/bin/xattr -cr "${TARGET_APP}" 2>/dev/null || true

echo "==> Launching Pancake..."
open "${TARGET_APP}"
echo "Done! Pancake ${TAG_NAME} is installed in ${TARGET_APP} and running in your menu bar."

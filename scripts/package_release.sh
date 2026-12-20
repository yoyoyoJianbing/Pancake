#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${1:-1.0.0}"
DIST_DIR="${ROOT_DIR}/dist"
DERIVED_DATA="${ROOT_DIR}/.build/DerivedData"
APP_PATH="${DERIVED_DATA}/Build/Products/Release/Pancake.app"
ZIP_NAME="Pancake-v${VERSION}-arm64.zip"
DMG_NAME="Pancake-v${VERSION}-arm64.dmg"

cd "${ROOT_DIR}"

echo "==> Building Pancake (Release, arm64)..."
xcodebuild \
  -project Pancake.xcodeproj \
  -scheme Pancake \
  -configuration Release \
  -destination "platform=macOS,arch=arm64" \
  -derivedDataPath "${DERIVED_DATA}" \
  -skipMacroValidation \
  ARCHS=arm64 \
  ONLY_ACTIVE_ARCH=YES \
  MARKETING_VERSION="${VERSION}" \
  build

if [[ ! -d "${APP_PATH}" ]]; then
  echo "Error: Release app not found at ${APP_PATH}" >&2
  exit 1
fi

mkdir -p "${DIST_DIR}"
rm -f "${DIST_DIR}/${ZIP_NAME}" "${DIST_DIR}/${DMG_NAME}"

echo "==> Creating ${ZIP_NAME}..."
/usr/bin/ditto -c -k --sequesterRsrc --keepParent "${APP_PATH}" "${DIST_DIR}/${ZIP_NAME}"

echo "==> Creating ${DMG_NAME}..."
DMG_STAGING="$(mktemp -d)"
trap 'rm -rf "${DMG_STAGING}"' EXIT
/usr/bin/ditto "${APP_PATH}" "${DMG_STAGING}/Pancake.app"
ln -s /Applications "${DMG_STAGING}/Applications"

/usr/bin/hdiutil create \
  -volname "Pancake ${VERSION}" \
  -srcfolder "${DMG_STAGING}" \
  -ov \
  -format UDZO \
  "${DIST_DIR}/${DMG_NAME}"

echo "==> Release artifacts ready:"
ls -lh "${DIST_DIR}/${ZIP_NAME}" "${DIST_DIR}/${DMG_NAME}"

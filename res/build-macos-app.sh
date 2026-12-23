#!/bin/bash
# Build an Apple silicon Synergy.app with the Synergy 3 style GUI and the core tools.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ARCH="${SYNERGY_MAC_ARCH:-arm64}"
DEPLOY="${SYNERGY_MAC_DEPLOY:-14.0}"
APP="${ROOT}/dist/Synergy.app"
CORE_DIR="${ROOT}/dist/macos-${ARCH}"

if [[ "$(uname -s)" != "Darwin" ]]; then
	echo "This script builds a macOS app and must run on macOS." >&2
	exit 1
fi

if [[ "$(uname -m)" != "arm64" && "${ARCH}" == "arm64" ]]; then
	echo "Apple silicon build requested, but this Mac is $(uname -m)." >&2
	exit 1
fi

if [[ ! -x "${CORE_DIR}/synergys" ]]; then
	"${ROOT}/res/build-macos.sh"
fi

rm -rf "${APP}"
mkdir -p "${APP}/Contents/MacOS" "${APP}/Contents/Resources"

SDK="$(xcrun --sdk macosx --show-sdk-path)"
swiftc -parse-as-library -O \
	-target "${ARCH}-apple-macos${DEPLOY}" \
	-sdk "${SDK}" \
	-framework SwiftUI \
	-framework AppKit \
	-framework ApplicationServices \
	-framework CoreGraphics \
	-o "${APP}/Contents/MacOS/Synergy" \
	"${ROOT}/macos/Synergy/Sources/"*.swift

cp "${ROOT}/macos/Synergy/Info.plist" "${APP}/Contents/Info.plist"
for bin in synergyc synergys synergyd syntool; do
	cp "${CORE_DIR}/${bin}" "${APP}/Contents/MacOS/${bin}"
done

codesign --force --sign - --entitlements "${ROOT}/macos/Synergy/Synergy.entitlements" \
	"${APP}/Contents/MacOS/synergyc" \
	"${APP}/Contents/MacOS/synergys" \
	"${APP}/Contents/MacOS/syntool"
codesign --force --deep --sign - --entitlements "${ROOT}/macos/Synergy/Synergy.entitlements" "${APP}"

ZIP="${ROOT}/dist/Synergy-macos-arm64.zip"
rm -f "${ZIP}"
ditto -c -k --keepParent "${APP}" "${ZIP}"

echo "Built ${APP}"
echo "Package ${ZIP}"
file "${APP}/Contents/MacOS/Synergy"
lipo -info "${APP}/Contents/MacOS/Synergy"
codesign -dv "${APP}" 2>&1 | sed -n '1,12p'
ls -l "${ZIP}"

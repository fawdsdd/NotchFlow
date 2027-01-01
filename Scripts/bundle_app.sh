#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="NotchFlow"
BUILD_DIR="${ROOT_DIR}/dist"
APP_BUNDLE="${BUILD_DIR}/${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"

echo "==> Building ${APP_NAME} (release)..."
cd "${ROOT_DIR}"

if [[ "${UNIVERSAL:-0}" == "1" ]]; then
    echo "==> Building Universal binary (arm64 + x86_64)..."
    swift build -c release --arch arm64 --arch x86_64
    BIN_PATH="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/${APP_NAME}"
else
    swift build -c release
    BIN_PATH="$(swift build -c release --show-bin-path)/${APP_NAME}"
fi

if [[ ! -f "${BIN_PATH}" ]]; then
    echo "Error: Built binary not found at ${BIN_PATH}"
    exit 1
fi
file "${BIN_PATH}"

echo "==> Assembling ${APP_BUNDLE}..."
rm -rf "${BUILD_DIR}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"

cp "${BIN_PATH}" "${MACOS_DIR}/${APP_NAME}"
chmod +x "${MACOS_DIR}/${APP_NAME}"
cp "${ROOT_DIR}/Resources/Info.plist" "${CONTENTS_DIR}/Info.plist"

# Compile Metal shaders into Contents/Resources/default.metallib for SwiftUI GPU Distortion Waves
if command -v xcrun >/dev/null 2>&1 && [[ -f "${ROOT_DIR}/Resources/Shaders/DistortionWave.metal" ]]; then
    echo "==> Compiling Metal shaders into default.metallib..."
    xcrun -sdk macosx metal -c "${ROOT_DIR}/Resources/Shaders/DistortionWave.metal" -o "${BUILD_DIR}/DistortionWave.air"
    xcrun -sdk macosx metallib "${BUILD_DIR}/DistortionWave.air" -o "${RESOURCES_DIR}/default.metallib"
    rm -f "${BUILD_DIR}/DistortionWave.air"
fi

# Generate a clean native macOS squircle AppIcon.icns on macOS using swift + iconutil
if command -v iconutil >/dev/null 2>&1; then
    echo "==> Generating AppIcon.icns..."
    ICONSET_DIR="${BUILD_DIR}/AppIcon.iconset"
    mkdir -p "${ICONSET_DIR}"
    swift - <<'SWIFT' "${ICONSET_DIR}"
import AppKit
import Foundation

let outDir = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let specs: [(String, CGFloat)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (name, size) in specs {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(size),
        pixelsHigh: Int(size),
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    let rect = NSRect(x: 0, y: 0, width: size, height: size)
    let inset = size * 0.08
    let bgRect = rect.insetBy(dx: inset, dy: inset)
    let corner = size * 0.22

    // Dark gradient squircle
    let bgPath = NSBezierPath(roundedRect: bgRect, xRadius: corner, yRadius: corner)
    let gradient = NSGradient(
        starting: NSColor(calibratedRed: 0.09, green: 0.09, blue: 0.13, alpha: 1.0),
        ending: NSColor(calibratedRed: 0.02, green: 0.02, blue: 0.03, alpha: 1.0)
    )!
    gradient.draw(in: bgPath, angle: -90)

    // Subtle rim border
    NSColor.white.withAlphaComponent(0.14).setStroke()
    bgPath.lineWidth = max(1, size * 0.015)
    bgPath.stroke()

    // Dynamic Island pill at top
    let pillW = size * 0.56
    let pillH = size * 0.18
    let pillRect = NSRect(
        x: (size - pillW) / 2,
        y: size * 0.62,
        width: pillW,
        height: pillH
    )
    let pillPath = NSBezierPath(roundedRect: pillRect, xRadius: pillH / 2, yRadius: pillH / 2)
    NSColor.black.setFill()
    pillPath.fill()
    NSColor(calibratedRed: 0.98, green: 0.26, blue: 0.52, alpha: 0.9).setStroke()
    pillPath.lineWidth = max(1, size * 0.018)
    pillPath.stroke()

    // Glowing sound wave bars below the island
    let barColors: [NSColor] = [
        NSColor(calibratedRed: 0.98, green: 0.26, blue: 0.52, alpha: 1.0),
        NSColor(calibratedRed: 0.68, green: 0.36, blue: 0.98, alpha: 1.0),
        NSColor(calibratedRed: 0.24, green: 0.78, blue: 0.98, alpha: 1.0),
        NSColor(calibratedRed: 0.68, green: 0.36, blue: 0.98, alpha: 1.0),
        NSColor(calibratedRed: 0.98, green: 0.26, blue: 0.52, alpha: 1.0)
    ]
    let barHeights: [CGFloat] = [0.14, 0.24, 0.30, 0.20, 0.12]
    let barW = size * 0.055
    let spacing = size * 0.038
    let totalW = CGFloat(barHeights.count) * barW + CGFloat(barHeights.count - 1) * spacing
    let startX = (size - totalW) / 2
    let centerY = size * 0.36

    for (i, hRatio) in barHeights.enumerated() {
        let h = size * hRatio
        let barRect = NSRect(
            x: startX + CGFloat(i) * (barW + spacing),
            y: centerY - h / 2,
            width: barW,
            height: h
        )
        let barPath = NSBezierPath(roundedRect: barRect, xRadius: barW / 2, yRadius: barW / 2)
        barColors[i].setFill()
        barPath.fill()
    }

    NSGraphicsContext.restoreGraphicsState()
    if let png = rep.representation(using: .png, properties: [:]) {
        try? png.write(to: outDir.appendingPathComponent(name))
    }
}
SWIFT
    iconutil -c icns "${ICONSET_DIR}" -o "${RESOURCES_DIR}/AppIcon.icns"
    rm -rf "${ICONSET_DIR}"
    /usr/libexec/PlistBuddy -c "Add :CFBundleIconFile string AppIcon" "${CONTENTS_DIR}/Info.plist" 2>/dev/null || true
fi

# Ad-hoc sign so macOS lets the user run it cleanly after approving in System Settings
echo "==> Ad-hoc code signing ${APP_BUNDLE}..."
codesign --force --deep --sign - "${APP_BUNDLE}"

echo "==> Packaging ${BUILD_DIR}/${APP_NAME}.zip..."
cd "${BUILD_DIR}"
ditto -c -k --sequesterRsrc --keepParent "${APP_NAME}.app" "${APP_NAME}.zip"

echo "==> Creating ${BUILD_DIR}/${APP_NAME}.dmg..."
DMG_STAGING="${BUILD_DIR}/dmg_staging"
rm -rf "${DMG_STAGING}" "${BUILD_DIR}/${APP_NAME}.dmg"
mkdir -p "${DMG_STAGING}"
cp -R "${APP_BUNDLE}" "${DMG_STAGING}/"
ln -s /Applications "${DMG_STAGING}/Applications"

hdiutil create \
    -volname "${APP_NAME}" \
    -srcfolder "${DMG_STAGING}" \
    -ov \
    -format UDZO \
    "${BUILD_DIR}/${APP_NAME}.dmg"

rm -rf "${DMG_STAGING}"

echo "==> Done!"
echo "App bundle:  ${APP_BUNDLE}"
echo "DMG image:   ${BUILD_DIR}/${APP_NAME}.dmg"
echo "Zip archive: ${BUILD_DIR}/${APP_NAME}.zip"

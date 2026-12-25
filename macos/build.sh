#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
app="$work/Handpan.app"
res="$app/Contents/Resources"
mkdir -p "$res" "$app/Contents/MacOS" build
cp index.html studio.js songs.js logo.png LICENSE "$res/"
sips -s format icns logo.png --out "$res/Handpan.icns" >/dev/null
for arch in arm64 x86_64; do
  swiftc -target "$arch-apple-macosx13.0" -module-cache-path "$work/modules" -O macos/main.swift -o "$work/$arch"
done
lipo -create "$work/arm64" "$work/x86_64" -output "$app/Contents/MacOS/Handpan"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Handpan</string>
<key>CFBundleIdentifier</key><string>io.github.rpg86x.Handpan</string>
<key>CFBundleName</key><string>Handpan</string>
<key>CFBundleIconFile</key><string>Handpan</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>2.7</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$app"
ditto "$app" "build/Handpan.app"
codesign --verify "build/Handpan.app"

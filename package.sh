#!/bin/zsh
set -eu
cd "${0:A:h}"
mkdir -p dist
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
app="$tmp/CloudPaw.app"
mkdir -p "$app/Contents/MacOS"
mkdir -p "$app/Contents/Resources/Album"
cp Album/index.html Album/catalog.json Album/*.png "$app/Contents/Resources/Album/"
mkdir -p "$app/Contents/Resources/Album/Weekly"
cp Album/Weekly/*.jpg "$app/Contents/Resources/Album/Weekly/"
mkdir -p "$app/Contents/Resources/Home"
cp Home/house.js "$app/Contents/Resources/Home/"
for cpu in arm64 x86_64; do
  swiftc -module-cache-path "$TMPDIR/CloudPawModules" -target "$cpu-apple-macos13.0" -module-name CloudPaw -O main.swift -o "$tmp/$cpu"
done
lipo -create "$tmp/arm64" "$tmp/x86_64" -output "$app/Contents/MacOS/CloudPaw"
version=$(awk '/^let releaseVersion = / {gsub(/"/,"",$4);print $4}' main.swift)
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 1
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>CloudPaw</string>
<key>CFBundleIdentifier</key><string>local.cloudpaw.pet</string>
<key>CFBundleName</key><string>CloudPaw</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>CFBundleVersion</key><string>$version</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$app"
codesign --verify --strict "$app"
lipo -archs "$app/Contents/MacOS/CloudPaw"
ditto -c -k --keepParent "$app" dist/CloudPaw-macOS.zip

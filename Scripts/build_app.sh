#!/bin/bash
# 构建 MPlanBar.app（Apple Silicon）
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="release"
ARCH="$(uname -m)"

echo "==> swift build -c $CONFIG"
swift build -c "$CONFIG" --arch "$ARCH" --disable-sandbox

APP="dist/MPlanBar.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

echo "==> 组装 $APP"
cp ".build/$CONFIG/MPlanBar" "$APP/Contents/MacOS/MPlanBar"
cp "Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>MPlanBar</string>
    <key>CFBundleDisplayName</key>
    <string>MPlanBar</string>
    <key>CFBundleIdentifier</key>
    <string>com.mplanbar.app</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleExecutable</key>
    <string>MPlanBar</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.7-test.5</string>
    <key>CFBundleVersion</key>
    <string>10</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>Copyright © 2026 MPlanBar contributors. All rights reserved.</string>
</dict>
</plist>
EOF

cat > "$APP/Contents/PkgInfo" <<'EOF'
APPL????
EOF

echo "==> 临时签名（ad-hoc）"
codesign --force --deep -s - "$APP"

echo "==> 打包 dist/MPlanBar-1.0.7-test.5.zip"
cd dist
rm -f MPlanBar-1.0.7-test.5.zip
zip -qry MPlanBar-1.0.7-test.5.zip MPlanBar.app
cd ..

echo "完成：dist/MPlanBar.app"

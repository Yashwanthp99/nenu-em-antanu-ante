#!/bin/bash
# Builds, signs and installs "nenu em antanu ante.." into /Applications.
set -euo pipefail
cd "$(dirname "$0")"
ID="LocalFlow Local Signing"
NAME="nenu em antanu ante.."
if ! security find-certificate -c "$ID" >/dev/null 2>&1; then
  # A stable self-signed identity lets macOS keep the app's permissions across rebuilds.
  T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; PW=$(/usr/bin/openssl rand -hex 16)
  printf '[req]\ndistinguished_name=dn\nx509_extensions=ext\nprompt=no\n[dn]\nCN=%s\n[ext]\nbasicConstraints=critical,CA:false\nkeyUsage=critical,digitalSignature\nextendedKeyUsage=critical,codeSigning\n' "$ID" > "$T/c.cnf"
  /usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -config "$T/c.cnf" -keyout "$T/k.pem" -out "$T/c.pem" 2>/dev/null
  /usr/bin/openssl pkcs12 -export -inkey "$T/k.pem" -in "$T/c.pem" -out "$T/c.p12" -passout "pass:$PW"
  security import "$T/c.p12" -P "$PW" -T /usr/bin/codesign
fi
swift build -c release
APP=".build/$NAME.app"
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
rm -rf .build/icons; .build/release/SelfTest --icons .build/icons
iconutil -c icns .build/icons/AppIcon.iconset -o "$APP/Contents/Resources/AppIcon.icns"
cp .build/release/LocalFlow "$APP/Contents/MacOS/"
cat > "$APP/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<!-- Keep this identifier: macOS ties the permissions to it. -->
<key>CFBundleIdentifier</key><string>local.localflow.app</string>
<key>CFBundleName</key><string>nenu em antanu ante..</string>
<key>CFBundleDisplayName</key><string>nenu em antanu ante..</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundleExecutable</key><string>LocalFlow</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>26.0</string>
<key>LSUIElement</key><true/>
<key>NSMicrophoneUsageDescription</key><string>nenu em antanu ante.. turns your speech into text on this Mac. Audio is never saved or sent anywhere.</string>
</dict></plist>
P
codesign --force --sign "$ID" "$APP"
rm -rf "/Applications/$NAME.app"; cp -R "$APP" /Applications/
echo "Installed /Applications/$NAME.app. Quit and reopen it if it was running."

#!/bin/sh
# Install pet-tool-proxy as a plugin for MiniCPM Desk Pet:
#   1. build the screen reader, 2. create config.json from the example if missing,
#   3. point the pet at bin/llama-server now and at every login (LaunchAgent).
# Then quit and reopen MiniCPM Desk Pet.
set -e
DIR="$(cd "$(dirname "$0")" && pwd)"
LABEL="local.pet-tool-proxy"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"

swiftc -O "$DIR/src/screen-ocr.swift" -o "$DIR/bin/screen-ocr"
[ -f "$DIR/config.json" ] || cp "$DIR/config.example.json" "$DIR/config.json"

launchctl setenv MINICPM_LLAMA_SERVER "$DIR/bin/llama-server"

mkdir -p "$HOME/Library/LaunchAgents"
cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key>
  <array>
    <string>/bin/launchctl</string><string>setenv</string>
    <string>MINICPM_LLAMA_SERVER</string><string>$DIR/bin/llama-server</string>
  </array>
  <key>RunAtLoad</key><true/>
</dict>
</plist>
EOF

echo "Installed. Edit $DIR/config.json to enable recall / ask_big_brain,"
echo "then quit and reopen MiniCPM Desk Pet."

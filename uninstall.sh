#!/bin/sh
# Remove pet-tool-proxy from MiniCPM Desk Pet. config.json and the logs are kept.
LABEL="local.pet-tool-proxy"
launchctl unsetenv MINICPM_LLAMA_SERVER
rm -f "$HOME/Library/LaunchAgents/$LABEL.plist"
echo "Uninstalled. Quit and reopen MiniCPM Desk Pet to go back to its own llama-server."

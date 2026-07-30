#!/usr/bin/env bash
# Installs the status line into ~/.claude and wires it into settings.json.
# Override the target with CLAUDE_DIR=/some/dir ./install.sh
set -euo pipefail

if ! command -v jq >/dev/null 2>&1; then
  echo "error: jq is required (it parses settings.json and the status line payload)" >&2
  echo "  macOS: brew install jq | debian: apt install jq | windows: winget install jqlang.jq" >&2
  exit 1
fi

src_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
claude_dir="${CLAUDE_DIR:-$HOME/.claude}"
settings="$claude_dir/settings.json"

mkdir -p "$claude_dir"
cp "$src_dir/statusline-command.sh" "$claude_dir/statusline-command.sh"
chmod +x "$claude_dir/statusline-command.sh"
echo "✓ copied statusline-command.sh -> $claude_dir/"

if [ -f "$settings" ]; then
  cp "$settings" "$settings.bak"
  echo "✓ backed up settings.json -> settings.json.bak"
else
  echo '{}' > "$settings"
  echo "✓ created settings.json"
fi

# Write via a temp file: never redirect into the file jq is reading, and leave
# the original untouched if it turns out not to be valid JSON.
tmp="$(mktemp)"
jq '.statusLine = {type: "command", command: "bash ~/.claude/statusline-command.sh"}' \
  "$settings" > "$tmp"
mv "$tmp" "$settings"
echo "✓ added statusLine block"

echo
echo "restart claude code to see it"

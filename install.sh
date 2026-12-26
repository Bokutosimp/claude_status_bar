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

mkdir -p "$claude_dir"
claude_dir="$(cd "$claude_dir" && pwd)" # absolute: the command runs from any directory
settings="$claude_dir/settings.json"

# Keep the portable ~ form for the default location; quote anything else for the shell.
if [ "$claude_dir" = "$HOME/.claude" ]; then
  script_ref='~/.claude/statusline-command.sh'
else
  script_ref="$(printf '%q' "$claude_dir/statusline-command.sh")"
fi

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
# refreshInterval (seconds) keeps the reset countdown moving while the session is idle.
jq --arg cmd "bash $script_ref" \
  '.statusLine = {type: "command", command: $cmd, refreshInterval: 30}' \
  "$settings" > "$tmp"
mv "$tmp" "$settings"
echo "✓ added statusLine block"

echo
echo "restart claude code to see it"

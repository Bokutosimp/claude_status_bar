#!/bin/bash
# Claude Code status line:
#   model | effort | ⏳ 5h used% · reset | 📅 7d used% · reset | 🧠 ctx used% | $cost | branch

input=$(cat)

# --- Palette: 24-bit pastel, one hue per segment ---
# Warm tones are reserved for the usage alerts, so anything warm on the line means "look".
C_MODEL='\033[38;2;137;220;235m'   # pastel cyan
C_EFFORT='\033[38;2;198;175;245m'  # pastel lavender
C_5H='\033[38;2;163;228;178m'      # pastel mint
C_7D='\033[38;2;160;190;245m'      # pastel periwinkle
C_CTX='\033[38;2;224;169;224m'     # pastel orchid
C_COST='\033[38;2;238;232;213m'    # pastel cream
C_BRANCH='\033[38;2;178;200;214m'  # pastel steel
C_WARN='\033[38;2;247;214;140m'    # pastel amber
C_CRIT='\033[38;2;255;150;158m'    # pastel rose
C_SEP='\033[38;2;98;102;111m'      # slate grey
RESET='\033[0m'

segments=()
add_seg() { [ -n "$1" ] && segments+=("$1"); }

# Round a percent and clamp to 0-100. Echoes nothing on empty/bad input.
clamp_pct() {
  [ -n "$1" ] || return 0
  local p
  p=$(printf '%.0f' "$1" 2>/dev/null) || return 0
  [ "$p" -lt 0 ] && p=0
  [ "$p" -gt 100 ] && p=100
  echo "$p"
}

# pct_color <base_color> <pct> -- the segment's own hue until usage gets interesting.
pct_color() {
  if [ "$2" -gt 90 ]; then
    echo "$C_CRIT"
  elif [ "$2" -ge 70 ]; then
    echo "$C_WARN"
  else
    echo "$1"
  fi
}

# Seconds -> "3d 4h" / "2:13" / "39m". Empty when the deadline already passed.
fmt_countdown() {
  local left=$1
  [ "$left" -le 0 ] && return 0
  if [ "$left" -ge 86400 ]; then
    echo "$((left / 86400))d $(((left % 86400) / 3600))h"
  elif [ "$left" -ge 3600 ]; then
    printf '%d:%02d\n' "$((left / 3600))" "$(((left % 3600) / 60))"
  else
    echo "$((left / 60))m"
  fi
}

# with_reset <text> <resets_at> -- appends " · countdown" when the reset is still ahead.
# resets_at is Unix epoch seconds (from the anthropic-ratelimit-unified-*-reset headers)
with_reset() {
  local text=$1 countdown=""
  if [ -n "$2" ] && [ "$2" -eq "$2" ] 2>/dev/null; then
    countdown=$(fmt_countdown $(($2 - $(date +%s))))
  fi
  echo "${text}${countdown:+ · $countdown}"
}

# --- Model ---
model=$(echo "$input" | jq -r '.model.display_name // "unknown"')
add_seg "${C_MODEL}${model}${RESET}"

# --- Effort level (absent on models without effort control) ---
effort=$(echo "$input" | jq -r '.effort.level // empty')
[ -n "$effort" ] && add_seg "${C_EFFORT}${effort}${RESET}"

# --- 5-hour window: used % and time until it resets ---
pct_5h=$(clamp_pct "$(echo "$input" | jq -r '.rate_limits.five_hour.used_percentage // empty')")
if [ -n "$pct_5h" ]; then
  reset_5h=$(echo "$input" | jq -r '.rate_limits.five_hour.resets_at // empty')
  text=$(with_reset "⏳ ${pct_5h}%" "$reset_5h")
  add_seg "$(pct_color "$C_5H" "$pct_5h")${text}${RESET}"
fi

# --- 7-day window: the bucket that actually runs out ---
pct_7d=$(clamp_pct "$(echo "$input" | jq -r '.rate_limits.seven_day.used_percentage // empty')")
if [ -n "$pct_7d" ]; then
  reset_7d=$(echo "$input" | jq -r '.rate_limits.seven_day.resets_at // empty')
  text=$(with_reset "📅 ${pct_7d}%" "$reset_7d")
  add_seg "$(pct_color "$C_7D" "$pct_7d")${text}${RESET}"
fi

# --- Context window used ---
pct_ctx=$(clamp_pct "$(echo "$input" | jq -r '.context_window.used_percentage // empty')")
[ -n "$pct_ctx" ] && add_seg "$(pct_color "$C_CTX" "$pct_ctx")🧠 ${pct_ctx}%${RESET}"

# --- Session cost (hidden until it rounds to something) ---
cost=$(echo "$input" | jq -r '.cost.total_cost_usd // empty')
if [ -n "$cost" ]; then
  cost_str=$(printf '%.2f' "$cost" 2>/dev/null)
  [ -n "$cost_str" ] && [ "$cost_str" != "0.00" ] && add_seg "${C_COST}\$${cost_str}${RESET}"
fi

# --- Git branch (skip optional locks so this never blocks other git ops) ---
dir=$(echo "$input" | jq -r '.workspace.current_dir // empty')
if [ -n "$dir" ]; then
  branch=$(git --no-optional-locks -C "$dir" rev-parse --abbrev-ref HEAD 2>/dev/null)
  [ "$branch" = "HEAD" ] && branch=$(git --no-optional-locks -C "$dir" rev-parse --short HEAD 2>/dev/null)
  [ -n "$branch" ] && add_seg "${C_BRANCH}${branch}${RESET}"
fi

# --- Join with pipes ---
out=""
for seg in "${segments[@]}"; do
  if [ -z "$out" ]; then
    out="$seg"
  else
    out="${out}${C_SEP} | ${RESET}${seg}"
  fi
done

printf "%b\n" "$out"

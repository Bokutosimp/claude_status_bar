# claude_status_bar

A status line for [Claude Code](https://claude.com/claude-code) that shows what you actually run out of: quota, time, and context.

```
Opus 5 | high | ⏳ 27% · 2:13 | 📅 61% · 3d 4h | 🧠 32% | $1.84 | main
```

Pastel 24-bit colors, one hue per segment. Warm colors are reserved for alerts, so anything amber or rose on the line means "look at me".

## Segments

| Segment | Shows | Source |
|---|---|---|
| `Opus 5` | Model | `.model.display_name` |
| `high` | Effort level | `.effort.level` |
| `⏳ 27% · 2:13` | 5-hour window used, and time until it resets | `.rate_limits.five_hour` |
| `📅 61% · 3d 4h` | 7-day window used, and time until it resets | `.rate_limits.seven_day` |
| `🧠 32%` | Context window used | `.context_window.used_percentage` |
| `$1.84` | Session cost | `.cost.total_cost_usd` |
| `main` | Git branch | `git rev-parse` in the current dir |

The countdowns read `3d 4h` at a day or more, `2:13` at an hour or more, `39m` below that, and disappear once the window has reset.

Why both windows: the 5-hour bucket refills on its own, so a high ⏳ is temporary. 📅 is the one that actually runs out.

Every segment disappears when its data isn't there, so a missing key never breaks the line.

## Colors

Each usage segment keeps its own hue while things are fine, then escalates:

| Used | Color |
|---|---|
| under 70% | the segment's own hue |
| 70–90% | pastel amber `#F7D68C` |
| over 90% | pastel rose `#FF969E` |

Base palette:

| Segment | Hex |
|---|---|
| model | `#89DCEB` pastel cyan |
| effort | `#C6AFF5` pastel lavender |
| ⏳ 5h | `#A3E4B2` pastel mint |
| 📅 7d | `#A0BEF5` pastel periwinkle |
| 🧠 ctx | `#E0A9E0` pastel orchid |
| cost | `#EEE8D5` pastel cream |
| branch | `#B2C8D6` pastel steel |
| separator | `#62666F` slate grey |

## Requirements

- `bash`
- `jq`
- a terminal with 24-bit color — check with `echo $COLORTERM` (want `truecolor`) or:
  ```bash
  printf '\033[38;2;255;150;158mif this is pink you are fine\033[0m\n'
  ```
- a font with emoji, for the ⏳ 📅 🧠 labels

On Windows, Claude Code runs the status line through Git Bash, so this works as-is — no WSL needed.

## Install

```bash
git clone https://github.com/Bokutosimp/claude_status_bar.git
cd claude_status_bar
./install.sh
```

It copies the script into `~/.claude/`, backs up `settings.json` to `settings.json.bak`, and adds the `statusLine` block. Restart Claude Code.

To install somewhere other than `~/.claude`, set `CLAUDE_DIR`:

```bash
CLAUDE_DIR=/some/dir ./install.sh
```

### Manual

Copy `statusline-command.sh` to `~/.claude/`, then add this to `~/.claude/settings.json`:

```json
{
  "statusLine": {
    "type": "command",
    "command": "bash ~/.claude/statusline-command.sh",
    "refreshInterval": 30
  }
}
```

## Customize

Everything is at the top of the script or in one small function.

**Colors** — the `C_*` constants near the top. Format is `\033[38;2;R;G;Bm`.

**Thresholds** — `pct_color()`. Change `90` and `70` to taste:

```bash
pct_color() {
  if [ "$2" -gt 90 ]; then echo "$C_CRIT"
  elif [ "$2" -ge 70 ]; then echo "$C_WARN"
  else echo "$1"; fi
}
```

**Labels** — the emoji live in the `add_seg` lines. Swap `⏳` / `📅` / `🧠` for text (`5h`, `7d`, `ctx`) or Nerd Font glyphs.

**Drop a segment** — delete its block. Each one is self-contained and appends through `add_seg`.

**Separator** — the join loop at the bottom, currently `" | "`.

## How it works

Claude Code pipes a JSON blob to the status line command on stdin every time it redraws, and every 30 seconds (`refreshInterval`) so the countdown keeps moving while you're idle. The script reads it with `jq` and prints one line. No API calls, no state, nothing cached.

Want to see the payload for yourself:

```bash
echo '{"model":{"display_name":"Opus 5"},"effort":{"level":"high"},
"rate_limits":{"five_hour":{"used_percentage":27,"resets_at":9999999999}},
"context_window":{"used_percentage":32},"cost":{"total_cost_usd":1.84}}' \
  | bash statusline-command.sh
```

`resets_at` is a Unix timestamp in seconds, straight from the `anthropic-ratelimit-unified-5h-reset` response header.

## Caveats

- **⏳ and 📅 may be missing on the first turn.** `rate_limits` only appears once the session has seen a rate-limit response header. It fills in after the first message.
- **No `effort` segment on some models.** The key only exists on models with effort control.
- **Cost hides below `$0.01`**, so a fresh session shows no `$` segment.
- Verified against Claude Code `2.1.220`. The status line payload is stable, but field names are the vendor's, not mine.

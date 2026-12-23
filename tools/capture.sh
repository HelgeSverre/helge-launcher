#!/bin/sh
# Capture the launcher's views as PNG files for the README.
#
#   tools/capture.sh [destination]
#
# `just screenshots` calls this script. Each view is drawn offscreen with `--render`, using a
# throwaway config and made-up history, clipboard and storage sizes instead of your own.
# Processes shows the apps running on this Mac: look at processes.png before committing it.
# Needs ImageMagick (rounds the corners).
set -eu
cd "$(dirname "$0")/.."
dest=${1:-docs/screenshots}
mkdir -p "$dest"
swift build
hl=.build/debug/HelgeLauncher

demo=$(mktemp -d)
trap 'rm -rf "$demo"' EXIT
export HL_CONFIG_DIR="$demo/config" HL_DATA_DIR="$demo/data"
mkdir -p "$HL_CONFIG_DIR" "$HL_DATA_DIR"

cat > "$HL_CONFIG_DIR/config.toml" <<'TOML'
[[command]]
name = "Downloads"
open = "~/Downloads"

[[command]]
name = "GitHub Notifications"
open = "https://github.com/notifications"

[[snippet]]
name = "email"
text = "you@example.com"

[[snippet]]
name = "today"
text = "{date:yyyy-MM-dd}"

[[snippet]]
name = "timestamp"
text = "{date:yyyyMMdd-HHmmss}"

[[snippet]]
name = "markdown link"
text = "[title]({clipboard})"

[[snippet]]
name = "mit license"
text = "MIT License, Copyright (c) {date:yyyy} Your Name"

[[snippet]]
name = "standup"
text = """
Yesterday: {clipboard}
Today:
Blockers: none
"""

[[snippet]]
name = "staging password"
text = "op://Work/Staging/password"
TOML

now=$(date +%s)

# Newest first: kind|minutes ago|pinned|app|text
{
  echo '['
  while IFS='|' read -r kind ago pinned app text; do
    printf '%s{"id":"%s","kind":"%s","text":"%s","app":"%s","date":%s,"pinned":%s}\n' \
      "${sep:-}" "$ago" "$kind" "$text" "$app" "$((now - ago * 60))" "$pinned"
    sep=,
  done <<'ROWS'
link|1|false|com.apple.Safari|https://github.com/HelgeSverre/helge-launcher
color|4|false|com.apple.Safari|#facc15
text|9|true|com.apple.Terminal|brew install --cask helgesverre/tap/helge-launcher
text|16|false|com.apple.Notes|Ship the release notes before lunch
file|38|false|com.apple.finder|/Applications/Safari.app
text|52|false|com.apple.Terminal|git log --oneline --since=yesterday
link|75|false|com.apple.Safari|https://opencode.ai/docs
color|130|false|com.apple.Safari|#111113
text|190|false|com.apple.mail|Thursday at 14:00 works for me
ROWS
  echo ']'
} > "$HL_DATA_DIR/clipboard.json"

# Uses spread over the last 30 days: total|key
days=$(i=0; while [ $i -lt 30 ]; do date -v-${i}d +%F; i=$((i + 1)); done | tr '\n' ' ')
awk -F'|' -v now="$now" -v days="$days" '
  BEGIN { n = split(days, d, " "); print "{" }
  {
    split("", per)
    for (i = 0; i < $1; i++) per[(i * i * 7 + i * 3 + NR * 5) % n + 1]++
    list = ""
    for (j = 1; j <= n; j++) if (per[j]) list = list (list ? "," : "") "\"" d[j] "\":" per[j]
    printf "%s\"%s\":{\"count\":%d,\"last\":%d,\"days\":{%s}}\n", (NR > 1 ? "," : ""), $2, $1, now - NR * 600, list
  }
  END { print "}" }
' > "$HL_DATA_DIR/history.json" <<'ROWS'
96|app:/Applications/Safari.app
81|app:/System/Applications/Utilities/Terminal.app
64|mode.clipboard
52|cleanshot.capture-area
41|app:/System/Applications/Notes.app
33|app:/System/Applications/Calendar.app
27|cmd:Downloads
22|snippet:today
17|emoji:👍
14|app:/System/Applications/System Settings.app
11|cmd:GitHub Notifications
8|snippet:email
ROWS

# Bytes per folder; only the folders that exist on this Mac are listed.
at=$((now - 978307200)) # JSONEncoder counts dates from 2001
awk -v at="$at" 'BEGIN { print "{" }
  { printf "%s\"%s\":{\"bytes\":%d,\"at\":%d}\n", (NR > 1 ? "," : ""), $1, $2 * 1e9, at }
  END { print "}" }' > "$HL_DATA_DIR/storage.json" <<EOS
$(sed -n 's/^ *\(\.init(\)\{0,1\}id: "\([a-z]*\)".*/\2/p' Sources/HelgeLauncher/Storage.swift |
  awk '{ printf "%s %.1f\n", $1, 24 / (1 + NR * 0.45) }')
EOS

shot() {
  name=$1
  shift
  "$hl" --render "$demo/$name.png" "$@"
  # The panel's corners: 12 pt at 2×.
  magick "$demo/$name.png" \( +clone -alpha extract -fill black -colorize 100 \
    -fill white -draw 'roundrectangle 0,0 %[fx:w-1],%[fx:h-1] 24,24' \) \
    -alpha off -compose CopyOpacity -composite -strip "$dest/$name.png"
}

shot processes --mode processes # alone, so the other captures aren't in the list
pids=
shot launcher & pids="$pids $!"
shot calculator --search '1.5 l per day for a year at 2 kr/ml in usd' --steps & pids="$pids $!"
shot clipboard --mode clipboard & pids="$pids $!"
shot ai --mode ai & pids="$pids $!"
shot emoji --mode emoji --search heart & pids="$pids $!"
shot snippets --mode snippets & pids="$pids $!"
shot cleanshot --search capture & pids="$pids $!"
shot storage --mode storage & pids="$pids $!"
shot stats --mode stats & pids="$pids $!"
for p in $pids; do wait "$p"; done

#!/bin/zsh
# Opens a built Cargora.app with scratch data of its own, and checks that one window appears.
#   scripts/launch_check.sh path/to/Cargora.app
# It then opens a made-up parcel with the app, the way Finder would, and checks that the app read it.
# Only the Cargora process this script starts is quit.
set -uo pipefail
app="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
work="$(mktemp -d "/tmp/cargora-launch.XXXXXX")"
trap 'rm -rf "$work"' EXIT
cat > "$work/list.swift" <<'EOF'
import CoreGraphics
let pid = Int(CommandLine.arguments[1])!
for w in CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] ?? [] where (w[kCGWindowOwnerPID as String] as? Int) == pid && (w[kCGWindowLayer as String] as? Int) == 0 {
    let b = w[kCGWindowBounds as String] as? [String: Any] ?? [:]
    print((w[kCGWindowIsOnscreen as String] as? Bool) ?? false ? "onscreen" : "hidden", Int(b["Width"] as? Double ?? 0), Int(b["Height"] as? Double ?? 0))
}
EOF
swiftc -O "$work/list.swift" -o "$work/list" || exit 2
mkdir -p "$work/store"
before="$(pgrep -x Cargora | sort)"
open -n --env "CARGORA_STORE=$work/store" "$app" || exit 1
sleep 6
pid="$(comm -13 <(print -r -- "$before") <(pgrep -x Cargora | sort) | grep . | head -1)"
[[ -n "$pid" ]] || { echo "FAIL  the app is not running"; exit 1; }
seen="$("$work/list" "$pid" | awk '$1 == "onscreen" && $2 >= 1200 && $3 >= 700')"
net="$(lsof -a -nP -i -p "$pid" 2>/dev/null | tail -n +2 | wc -l | tr -d ' ')"
kids="$(pgrep -P "$pid" | wc -l | tr -d ' ')"
echo "window: ${seen:-none} · network connections: $net · other programs started: $kids · memory: $(ps -o rss= -p "$pid" | awk '{printf "%.0f MB", $1/1024}')"
p="$work/Made up.cargora"; mkdir -p "$p/Files"; print -n hello > "$p/Files/hello.txt"
print -r -- '{"format":"cargora.parcel","version":1,"id":"00000000-0000-4000-8000-000000000001","name":"Made up","note":"","from":"","to":"","created":"2026-01-01T00:00:00Z","files":[{"path":"hello.txt","size":5,"sha256":"2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824","executable":false,"modified":"2026-01-01T00:00:00Z"}]}' > "$p/manifest.json"
open -a "$app" "$p"; sleep 3
opened="$(plutil -extract entries.0.passed raw "$work/store/history.json" 2>/dev/null || echo none)"; same="$(pgrep -x Cargora | grep -c "^$pid$")"
echo "parcel opened from outside: passed=$opened · still the same app: $same"
osascript -e 'quit app id "app.cargora.Cargora"' 2>/dev/null; sleep 2
kill -0 "$pid" 2>/dev/null && { kill "$pid"; echo "closed with kill"; }
[[ "$(echo "$seen" | grep -c onscreen)" == 1 && "$net" == 0 && "$kids" == 0 && "$opened" == true && "$same" == 1 ]] && echo "PASS  launch check" || { echo "FAIL  launch check"; exit 1; }

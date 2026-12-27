#!/bin/zsh
# Install first. Only retire the verified IdeaShelf 1.x app and marketplace.
set -eu
umask 077
cd "${0:A:h}"
cx="/Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex"
app="$HOME/Applications/IdeaShelf.app"
base="$HOME/Library/Application Support/IdeaShelf"
old="$base/Marketplace"
[[ -d "$app" && ! -L "$app" && -d "$old" && ! -L "$old" ]]
[[ "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" == local.ideashelf.capture ]]
version="$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")"
[[ "$version" == 1.1.0 || "$version" == 1.0.0 ]]
/usr/bin/python3 -I - "$old/.agents/plugins/marketplace.json" <<'PY'
import json,sys
with open(sys.argv[1]) as f:
    m=json.load(f)
if m["name"]!="idea-shelf-local" or [p["name"] for p in m["plugins"]]!=["idea-shelf"]:
    sys.exit("Unexpected legacy marketplace contents")
PY
/bin/zsh ./Install.command
"$cx" plugin list --marketplace ideashelf-panels --json | /usr/bin/python3 -I -c '
import json,sys
if not any(p["pluginId"]=="ideashelf-panel@ideashelf-panels" and p["enabled"] and p["version"]=="2.0.0" for p in json.load(sys.stdin)["installed"]):
    sys.exit("Panel unavailable. Legacy app kept.")'
backup="$base/Backups/$(date +%Y%m%d-%H%M%S)-panel"
mkdir -p "$base/Backups"
mkdir "$backup"
ditto -c -k --keepParent "$app" "$backup/IdeaShelf-$version.zip"
unzip -tq "$backup/IdeaShelf-$version.zip"
if [[ "${1:-}" != --test ]]; then
  swift ./Retire.swift "$app" close
fi
"$cx" plugin remove idea-shelf@idea-shelf-local
"$cx" plugin marketplace remove idea-shelf-local
mv "$old" "$backup/Marketplace"
if [[ "${1:-}" == --test ]]; then
  mv "$app" "$backup/TestApp"
else
  swift ./Retire.swift "$app" trash
fi
echo "Previous version archived · 旧版已备份 $backup"

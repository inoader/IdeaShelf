#!/bin/zsh
set -eu
cd "${0:A:h}/../.."
tmp="$(mktemp -d "$TMPDIR/IdeaUpdate.XXXXXXXX")"
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/Test Home" CODEX_HOME="$tmp/Test Home/.codex"
mkdir -p "$CODEX_HOME"
git archive v2.0.0 -- panel | tar -xf - -C "$tmp"
"$tmp/panel/Install.command" >/dev/null
base="$HOME/Library/Application Support/IdeaShelf"
mkdir -p "$base/Panel"
echo retained > "$base/Panel/test.txt"
./panel/Install.command
./panel/Install.command
[[ "$(cat "$base/Panel/test.txt")" == retained ]]
test "$(find "$base/Backups" -name server.py |wc -l)" -eq 1
diff -qr panel/plugins "$base/PanelMarketplace/plugins"
diff -qr panel/plugins/ideashelf-panel "$CODEX_HOME/plugins/cache/ideashelf-panels/ideashelf-panel/2.0.1"
echo 'PASS 2.0.0 backup, panel-only upgrade and idempotent reinstall'

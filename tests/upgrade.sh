#!/bin/zsh
set -eu
cd "${0:A:h}/.."
tmp="$(mktemp -d "$TMPDIR/IdeaTest.XXXXXXXX")"
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/Mock Home" CODEX_HOME="$tmp/Mock Home/.codex"
mkdir -p "$CODEX_HOME"
./Install-Mac.command --no-open > /dev/null
dir="$HOME/Library/Application Support/IdeaShelf"
echo 'test' > "$dir/Threads/retained.txt"
./panel/Replace-Mac.command --test > /dev/null
[[ ! -e "$HOME/Applications/IdeaShelf.app" && -e "$dir/PanelMarketplace" && ! -e "$dir/Marketplace" ]]
[[ "$(cat "$dir/Threads/retained.txt")" == test ]]
[[ -f "$CODEX_HOME/plugins/cache/ideashelf-panels/ideashelf-panel/2.0.1/server.py" ]]
echo 'PASS  Legacy removal, backup, record retention, panel registration'

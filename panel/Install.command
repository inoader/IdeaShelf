#!/bin/zsh
set -eu
umask 077
cd "${0:A:h}"
cx="/Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex"
if [[ ! -x "$cx" ]]; then cx="$(command -v codex || true)"; fi
[[ -x "$cx" ]] || { echo 'Codex not found. 找不到 Codex 桌面版或 CLI。'; exit 1; }
/usr/bin/python3 -I -c 'import sqlite3,sys; assert sys.version_info >= (3,9)'
base="$HOME/Library/Application Support/IdeaShelf"
target="$base/PanelMarketplace"
mkdir -p "$base"
plugin=ideashelf-panel@ideashelf-panels
backup=""
if [[ -e "$target" || -L "$target" ]]; then
    [[ -d "$target" && ! -L "$target" ]] || exit 1
    if ! (diff -qr .agents "$target/.agents" && diff -qr plugins "$target/plugins") >/dev/null; then
        # Upgrade only a known, unmodified installation. Preserve the original.
        (cd "$target" && shasum -a 256 -c - >/dev/null <<'HASHES'
c324773550f9d016e53c0ff7f7372e7fad8aa46179634563e150db22c0cffa58  .agents/plugins/marketplace.json
c9c3c5561ad09c4cf05fb084551d14e39eb00bf3654da71c6543d685c6465207  plugins/ideashelf-panel/.codex-plugin/plugin.json
5ab498bce91494b29afdc048b1118a28737cd4cfe40a59d302e3742eb104d871  plugins/ideashelf-panel/.mcp.json
3533cfce2d5156d587a9ccdb4c78088e31078cb59622ef83de05385c1b085eba  plugins/ideashelf-panel/hooks/hooks.json
1dd92c088d058d59fe3c9d10298ae7d128bed6f7ca870e64f86794c2acb10a67  plugins/ideashelf-panel/panel.html
be30546e602d1aa5b50bdbdfc822d365d5422fd197f0982d34ef5a724dfa2586  plugins/ideashelf-panel/server.py
HASHES
        ) || { echo 'Unknown panel version. 未覆盖本地改动。'; exit 1; }
        mkdir -p "$base/Backups"
        backup="$(mktemp -d "$base/Backups/panel-2.0.0.XXXXXXXX")"
        mv "$target" "$backup/PanelMarketplace"
    fi
fi
rollback() {
    if [[ -n "$backup" && -d "$backup/PanelMarketplace" ]]; then
        if [[ -d "$target" ]]; then mv "$target" "$backup/failed"; fi
        mv "$backup/PanelMarketplace" "$target"
        "$cx" plugin add "$plugin" || true
        echo 'Restored previous source. 已还原原插件源。'
    fi
}
trap 'rollback' EXIT
if [[ ! -d "$target" ]]; then
    pending="$(mktemp -d "$base/.panel.XXXXXXXX")"
    cp -R .agents plugins "$pending/"
    mv "$pending" "$target"
fi
"$cx" plugin marketplace add "$target"
"$cx" plugin add "$plugin"
"$cx" plugin list --marketplace ideashelf-panels --json | /usr/bin/python3 -I -c '
import json,sys
if not any(p["pluginId"]=="ideashelf-panel@ideashelf-panels" and p["enabled"] and p["version"]=="2.0.1"
           for p in json.load(sys.stdin)["installed"]):
    sys.exit("Plugin registration could not be confirmed.")'
trap - EXIT
echo '已注册灵感架 2.0.1。面板需客户端支持本地 MCP Apps。'
echo 'IdeaShelf 2.0.1 registered. Panel visibility depends on local MCP Apps support.'

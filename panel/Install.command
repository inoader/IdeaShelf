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
if [[ -e "$target" || -L "$target" ]]; then
    [[ ! -L "$target" ]] && diff -qr .agents "$target/.agents" && diff -qr plugins "$target/plugins" || {
        echo 'Existing panel left in place. 发现其他版本，未覆盖。'; exit 1
    }
else
    pending="$(mktemp -d "$base/.panel.XXXXXXXX")"
    cp -R .agents plugins "$pending/"
    mv "$pending" "$target"
fi
"$cx" plugin marketplace add "$target"
"$cx" plugin add ideashelf-panel@ideashelf-panels
"$cx" plugin list --marketplace ideashelf-panels --json
echo '面板安装完成。在本地 Codex 对话的侧面板中查找「灵感架」。可选提醒需在 Hooks 中核对并信任。'
echo 'Open IdeaShelf in the conversation side panel. Review the optional Stop hook in Codex settings.'

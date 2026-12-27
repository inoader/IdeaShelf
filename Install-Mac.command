#!/bin/zsh
set -eu
umask 077
cd "${0:A:h}"
cx="/Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex"
if [[ ! -x "$cx" ]]; then cx="$(command -v codex || true)"; fi
if [[ -z "$cx" || ! -x "$cx" ]]; then echo '找不到本机 Codex。请先安装 ChatGPT 桌面版。'; exit 1; fi
base="$HOME/Library/Application Support/IdeaShelf"
app="$HOME/Applications/IdeaShelf.app"
market="$base/Marketplace"
if [[ -e "$app" || -e "$market" ]]; then
    echo "已有安装文件。请先查看 README.md 的恢复或卸载步骤，不会覆盖现有文件。"
    exit 1
fi
echo '编译灵感架菜单栏程序…'
stage="$(mktemp -d "$TMPDIR/IdeaShelf.XXXXXXXX")"
trap 'rm -rf "$stage"' EXIT
bundle="$stage/IdeaShelf.app/Contents"
mkdir -p "$bundle/MacOS"
swiftc -module-cache-path "$stage/modules" -target "$(uname -m)-apple-macosx13.0" src/Store.swift src/Conversations.swift src/Shelf.swift src/main.swift -o "$bundle/MacOS/IdeaShelf"
cp src/Info.plist "$bundle/Info.plist"
/usr/bin/codesign --force --sign - "$stage/IdeaShelf.app"
mkdir -p "$base/Threads" "$HOME/Applications" "$market"
cp -R .agents plugins "$market/"
mv "$stage/IdeaShelf.app" "$app"
echo '注册本地插件…'
"$cx" plugin marketplace add "$market"
"$cx" plugin add idea-shelf@idea-shelf-local
echo '已安装。请在 ChatGPT 的 Settings → Hooks 核对并信任灵感架的 Stop 脚本。'
echo '点击 Dock 中的灵感架或按 ⌃⌥L 开始记录。'
if [[ "${1:-}" != "--no-open" ]]; then open "$app"; fi

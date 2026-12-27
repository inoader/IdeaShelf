#!/bin/zsh
set -eu
umask 077
cd "${0:A:h}"
app="$HOME/Applications/IdeaShelf.app"
base="$HOME/Library/Application Support/IdeaShelf"
[[ -d "$app" && ! -L "$app" ]] || { echo '找不到旧版，请使用 Install.command'; exit 1; }
[[ "$(/usr/bin/plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" == local.ideashelf.capture ]]
[[ "$(/usr/bin/plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")" == 1.0.0 ]] || { echo '此升级程序仅适用于 1.0.0。'; exit 1; }
stage="$(mktemp -d "$TMPDIR/IdeaUpgrade.XXXXXXXX")"
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage/IdeaShelf.app/Contents/MacOS"
swiftc -module-cache-path "$stage/modules" -target "$(uname -m)-apple-macosx13.0" src/Store.swift src/Conversations.swift src/Shelf.swift src/main.swift -o "$stage/IdeaShelf.app/Contents/MacOS/IdeaShelf"
cp src/Info.plist "$stage/IdeaShelf.app/Contents/"
codesign --force --sign - "$stage/IdeaShelf.app"
codesign --verify --strict "$stage/IdeaShelf.app"
backup="$base/Backups/$(date +%Y%m%d-%H%M%S)"
mkdir -p "$base/Backups"
mkdir "$backup"
ditto -c -k --keepParent "$app" "$backup/IdeaShelf-1.0.0.zip"
unzip -tq "$backup/IdeaShelf-1.0.0.zip"
if [[ "${1:-}" != --test ]]; then
    swift -module-cache-path "$stage/modules" src/ClosePrevious.swift "$app"
fi
mv "$app" "$stage/previous.app"
if ! mv "$stage/IdeaShelf.app" "$app"; then
    mv "$stage/previous.app" "$app"
    exit 1
fi
if [[ -f LocalBookmark.json && ! -e "$base/Bookmark.json" ]]; then
    cp -n LocalBookmark.json "$base/Bookmark.json"
fi
echo "已保留旧版备份 $backup"
if [[ "${1:-}" != --test ]]; then open "$app"; fi

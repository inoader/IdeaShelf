#!/bin/zsh
set -eu
cd "${0:A:h}/.."
tmp="$(mktemp -d "$TMPDIR/IdeaTests.XXXXXXXX")"
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/Test Home"
export CODEX_HOME="$HOME/.codex"
mkdir -p "$CODEX_HOME"
./Install-Mac.command --no-open
codesign --verify --strict "$HOME/Applications/IdeaShelf.app"
swiftc -module-cache-path "$tmp/modules" src/Store.swift src/Conversations.swift src/Shelf.swift tests/main.swift -o "$tmp/check"
"$tmp/check" "$HOME/Library/Application Support/IdeaShelf/Threads"
/usr/bin/python3 -I tests/test.py "$CODEX_HOME/plugins/cache/idea-shelf-local/idea-shelf/1.0.0"

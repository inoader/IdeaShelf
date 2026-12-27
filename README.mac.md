# IdeaShelf

English · [简体中文](README.mac.zh-CN.md)

Save follow-up ideas for a specific Codex conversation without sending them or taking up the next turn.

Suppose Codex is running a benchmark. You want to compare mobile latency once the results come in, but you may need a few more turns to investigate an outlier first. Put the question in IdeaShelf. It stays attached to this conversation until you decide to use it.

IdeaShelf pairs a macOS app with a Dock icon and menu bar shortcut with an optional Codex end-of-turn reminder. The app works locally and currently has a Simplified Chinese interface.

## Try it

1. Click IdeaShelf in the Dock, use the menu bar lightbulb, or press **⌃⌥L**. Start writing in **收件箱** (Inbox). Press **⌘↩** to save. Return inserts a line break.
2. Use **选择会话** (Choose chat) to search local conversations by title. To move a saved idea out of the inbox, click **关联会话** (Link chat). Drafts stay with their original lists. The app does not guess which chat has focus.
3. For a missing local chat, copy its deep link in Codex with **⌘⌥L**, then use **… → 从剪贴板读取会话链接**. The global shortcut only opens the window.
4. Only linked chats can receive end-of-turn reminders. Use **复制** (Copy) to copy a note. Sending it is always manual.

## Upgrade from 1.0.0

Run `/bin/zsh ./Upgrade.command` in the source directory. It compiles the new app, backs up the old app in `~/Library/Application Support/IdeaShelf/Backups`, asks the old version to quit, and replaces the app. The existing hook and notes stay in place.

## Install on macOS

Requires macOS 13+, recent Xcode Command Line Tools with Swift and Python 3, and a desktop Codex client with local plugin and hook support. The app uses local thread deep links. Web chats, remote hosts, and cloud-only sessions are outside the tested scope.

Clone this repository or unzip the complete source archive. Keep the hidden directories. Review [the installer](Install-Mac.command) and [the hook](plugins/idea-shelf/hooks/remind.py), then run this in the project directory.

```sh
/bin/zsh ./Install-Mac.command
```

The installer compiles and ad hoc signs the menu bar app locally, installs it in `~/Applications`, registers a local plugin marketplace, and installs the plugin. It does not configure a login item. After reboot, open `~/Applications/IdeaShelf.app`.

For reminders, review and trust the IdeaShelf Stop hook in **Settings → Hooks**. Reopen the chat if needed. The panel works without hook approval. A Stop event marks a turn boundary and may occur before a longer goal finishes. How the reminder appears depends on the client.

## Privacy

- Notes, labels, and drafts are plain-text JSON files under `~/Library/Application Support/IdeaShelf/Threads/`. The app and hook make no network requests.
- The conversation picker reads IDs, titles and timestamps from the local Codex thread index. These internal formats may change. The panel reads the clipboard only when you request link import. Check the thread before saving if your clipboard still contains an older link. Copying a note replaces your clipboard contents.
- Codex provides a Stop event that can contain its last response. The hook ignores response text and never opens the transcript. It reads the matching local notes file and returns a count as a UI message. It does not submit prompts or ask Codex to continue.

## Tests and limitations

Run `/bin/zsh tests/run.sh` to compile and install in a temporary home, verify the app signature, and check thread isolation, drafts, muting, and hook output. This does not send a prompt or open the panel. Tested on Apple silicon with Swift 6.3.1 and bundled Codex CLI 0.180.0-alpha.5.1. Desktop interaction and live reminder rendering still need manual verification.

## Uninstall

Quit the menu bar app. Remove the plugin and marketplace using the desktop UI or these commands.

```sh
/Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex plugin remove idea-shelf@idea-shelf-local
/Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex plugin marketplace remove idea-shelf-local
```

Move `~/Applications/IdeaShelf.app` and `~/Library/Application Support/IdeaShelf/Marketplace` to Trash. Keep the sibling `Threads` directory to preserve notes. The installer refuses to overwrite an existing installation, so remove any partial installation before retrying.

[Desktop commands](https://learn.chatgpt.com/docs/app/commands) · [Hooks](https://learn.chatgpt.com/docs/hooks) · [Plugin packaging](https://developers.openai.com/plugins/build/plugins)

## License

[MIT](LICENSE)

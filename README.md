# IdeaShelf

English · [简体中文](README.zh-CN.md)

Save follow-up ideas for a specific Codex conversation without sending them or taking up the next turn.

Suppose Codex is running a benchmark. You want to compare mobile latency once the results come in, but you may need a few more turns to investigate an outlier first. Put the question in IdeaShelf. It stays attached to this conversation until you decide to use it.

IdeaShelf pairs a macOS menu bar app with an optional Codex end-of-turn reminder. The app works locally and currently has a Simplified Chinese interface.

## Try it

1. In a local Codex conversation, press **⌘⌥L** to copy its deep link.
2. Press **⌃⌥L** to open IdeaShelf. Check the thread ID suffix, type your idea, and press **⌘↩** to save. Return inserts a line break. Esc hides the panel.
3. Keep working in Codex. The Stop hook can show the number of pending ideas at the end of a turn. Toggle reminders for each conversation separately.
4. Click the menu bar lightbulb to revisit a saved conversation. Click **复制** (Copy) and **回到原会话** (Go to chat), then paste and send when ready. Mark items complete, restore them, or delete them.

The lightbulb count includes muted chats. Drafts are saved locally and excluded from the count. If the global shortcut is taken, click the lightbulb and choose **读取已复制的会话链接** (Read copied chat link).

## Install on macOS

Requires macOS 13+, recent Xcode Command Line Tools with Swift and Python 3, and a desktop Codex client with local plugin and hook support. The app uses local thread deep links. Web chats, remote hosts, and cloud-only sessions are outside the tested scope.

Clone this repository or unzip the complete source archive. Keep the hidden directories. Review [the installer](Install.command) and [the hook](plugins/idea-shelf/hooks/remind.py), then run this in the project directory.

```sh
/bin/zsh ./Install.command
```

The installer compiles and ad hoc signs the menu bar app locally, installs it in `~/Applications`, registers a local plugin marketplace, and installs the plugin. It does not configure a login item. After reboot, open `~/Applications/IdeaShelf.app`.

For reminders, review and trust the IdeaShelf Stop hook in **Settings → Hooks**. Reopen the chat if needed. The panel works without hook approval. A Stop event marks a turn boundary and may occur before a longer goal finishes. How the reminder appears depends on the client.

## Privacy

- Notes, labels, and drafts are plain-text JSON files under `~/Library/Application Support/IdeaShelf/Threads/`. The app and hook make no network requests.
- The panel reads the clipboard only on the capture shortcut or an explicit click. Check the thread before saving if your clipboard still contains an older link. Copying a note replaces your clipboard contents.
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

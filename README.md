# IdeaShelf for Codex

English · [简体中文](README.zh-CN.md)

Save an idea in the chat where you will need it. Your current task keeps running and your next prompt stays free.

Suppose Codex is running benchmarks. You want to compare mobile latency later, once you have investigated an outlier. Open **灵感架 · IdeaShelf** in that chat’s side panel, type your question, and click **Save** or press **⌘ Return**. Come back after as many turns as you need. Saving never sends a message or queues a turn.

## Remote MCP for Codex and Work

**Work desktop limitation (3.1.0)** — In our test the plugin linked the current conversation, but IdeaShelf was missing from the side panel’s **Open → Customize** list. Ask “Open IdeaShelf” before starting a long task and keep the returned private link open in a tab. Opening through chat uses a turn. Saving in the editor sends no prompt.

The [remote edition](remote/README.md) runs in your own private ChatGPT Site. Use its generated plugin to open IdeaShelf. The same account can reopen a saved shelf by its private link even if two hosts use different chat identifiers. Cloud storage is separate from the local edition below.

## Install on Mac

Use a local Codex desktop client that supports [MCP Apps thread entrypoints](https://developers.openai.com/plugins/build/extensions), local plugins, and Python 3.9+ at `/usr/bin/python3`. The CLI can register the plugin, but the panel needs a compatible graphical client. Web and cloud sessions may lack this entrypoint.

1. Extract the entire folder including hidden files, review the installer and run `Install.command` from the root. This installs only a local Codex plugin. An unmodified 2.0.0 installation is backed up on upgrade. Existing notes stay in place.
2. In a compatible local chat, open **灵感架 · IdeaShelf** from the conversation tools and leave its lightbulb tab open. If needed, ask Codex to “Open IdeaShelf” during an idle turn. This requests the `show_ideashelf` tool and uses one turn. Subsequent saves use no turns. The host controls tab placement and pinning. Neither entry is guaranteed in chats that cannot load local plugins.
3. For an optional count after each turn, review the `ideashelf-panel` **Stop** command and its Python script in **Settings → Hooks** before trusting it. You can mute reminders per chat. The panel works without hook trust.

## Use the panel

- Look for **This chat · Saved locally**. Codex supplies the chat ID. No copying or typing IDs. The draft saves as you type. Wait for **Saved locally** before closing.
- Switch with **EN / 中文**. Each chat remembers your preference. The text of your ideas stays as written.
- Edit, complete, restore or delete ideas. Use **Copy** when ready. **Add to draft** appears only when the host advertises support for inserting unsent text. You decide when to send.
- If another window saved a change, copy unsaved text before reloading. A stale window cannot overwrite a newer revision.

## Storage and privacy

The local plugin stores plain text in SQLite under `~/Library/Application Support/IdeaShelf/Panel/notes.sqlite3`. It uses host metadata to identify a chat and does not read chat history or call an external service. The model can request the empty editor shell. Only the panel can invoke the tools for reading and saving notes. Browser fallback notes are separate. The optional reminder shows the pending count without note text.

When a matching chat first opens, the panel copies valid 1.x notes and its draft from `Threads/`. It preserves the originals and leaves unassigned inbox notes alone. Plugin source backups live under `Backups/` in the same IdeaShelf directory.

**Anonymous session** uses a host session key that may change. It cannot match legacy records or trigger reminders. **Temporary notes** means the host supplied no usable identifier. Copy the text before closing.

## Remove or test

Run `codex plugin remove ideashelf-panel@ideashelf-panels` then `codex plugin marketplace remove ideashelf-panels` using the same Codex CLI. This leaves your data in place.

Run `/usr/bin/python3 panel/tests/storage.py` and `/usr/bin/python3 panel/tests/codex.py` for isolated storage and desktop app-server tests. The UI test uses Node and jsdom 26. Run `node panel/tests/ui.cjs` with jsdom available.

[MIT license](LICENSE)

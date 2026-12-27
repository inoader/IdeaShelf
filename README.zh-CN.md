# 灵感架 · IdeaShelf

[English](README.md) · 简体中文

Codex 跑任务时，把稍后再聊的问题记在当前会话。主线继续跑，下一轮照常追问。暂存不会发消息，也不会加入任务队列。

比如 Codex 正在跑回测，你想到「去掉表现最好的一年再测一次」，但想先查清某笔交易的异常。打开当前会话侧边面板里的 **灵感架 · IdeaShelf**，写下想法，点 **暂存** 或按 **⌘ 回车**。等主线聊完再回来，隔几轮都可以。

## 在 Mac 上安装

需要支持[会话面板扩展](https://developers.openai.com/plugins/build/extensions)和本地插件的 Codex 桌面客户端，以及 3.9 或更新版本的 `/usr/bin/python3`。命令行能注册插件，打开面板还需要兼容的图形客户端。网页和云端会话可能没有这个入口。

1. 完整解压并保留隐藏文件。检查脚本后，在项目根目录选一种方式安装。
   - 全新安装或保留 1.x 共存，运行 `/bin/zsh ./Install.command`。
   - 替换 1.0.0 或 1.1.0 独立应用，运行 `/bin/zsh ./panel/Replace-Mac.command`。需要 Swift 和「应用程序」中的 ChatGPT。脚本核对新版注册状态，备份旧应用和插件源，移除旧插件并将旧应用移到废纸篓。原记录保留。
2. 打开本地 Codex 会话，在右侧面板新建标签页，选择 **灵感架 · IdeaShelf**。装好后如果没看到入口，重新打开会话或重启桌面客户端。新版没有独立的 Dock 图标。
3. 如需在每轮结束时看到待讨论条数，在 **设置 → Hooks** 中核对 `ideashelf-panel` 的 **Stop** 命令和 Python 脚本后选择信任。之后可以按会话关闭提醒。暂存功能无需信任提醒脚本。

## 使用

- 看到 **当前会话 · 本机保存** 时，面板已自动关联会话，无需输入 ID。草稿随输入保存，关闭前等到显示 **已保存到本机**。
- 点 **EN / 中文** 切换语言。每个会话单独记住语言偏好，灵感原文保持不变。
- 可以编辑、标记完成、恢复或删除灵感。想讨论时点 **复制**。客户端明确支持只写草稿时，面板也会显示 **放入输入框**。何时发送由你决定。
- 如果另一个窗口先保存了修改，请先复制当前未保存的内容，再重新载入。旧窗口无法覆盖较新的版本。

## 数据和隐私

插件用 SQLite 在本机明文保存数据，路径为 `~/Library/Application Support/IdeaShelf/Panel/notes.sqlite3`。会话标识来自客户端。插件不读取聊天正文，不请求外部服务。工具仅供面板调用，回合提醒只显示待讨论条数。

首次打开对应会话时，面板从同一灵感架目录下的 `Threads/` 复制有效的 1.x 记录和草稿。原文件保留，收件箱中未关联的灵感不会自动分配。替换前的备份位于 `Backups/`。

**当前会话 · 匿名标识** 表示客户端只提供了可能变化的会话标识，无法匹配旧记录或触发提醒。**当前面板 · 临时记录** 表示没有可用标识，关闭前请先复制内容。

## 卸载与测试

用安装时的 Codex 命令行依次运行 `codex plugin remove ideashelf-panel@ideashelf-panels` 和 `codex plugin marketplace remove ideashelf-panels`。本地记录会保留。

运行 `/usr/bin/python3 panel/tests/storage.py` 和 `/usr/bin/python3 panel/tests/codex.py`，可在临时目录中测试存储和桌面端服务。界面测试需要 Node 和 jsdom 26，运行 `node panel/tests/ui.cjs`。

[MIT 许可证](LICENSE)

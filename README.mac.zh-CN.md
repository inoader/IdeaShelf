# 灵感架 · IdeaShelf

[English](README.mac.md) · 简体中文

给 Mac 上的本地 Codex 会话暂存想法。主任务运行时记一笔，等看过结果、追问完主线后再决定何时讨论。保存不会发消息，也不会占据下一轮。

## 安装

需要 macOS 13 或更新版本、较新的 Xcode 命令行工具（Swift、系统 Python 3）和支持本地插件及 Hooks 的 ChatGPT 桌面版 Codex。已用 macOS arm64、Swift 6.3.1 和桌面版内置 Codex CLI 0.180.0-alpha.5.1 测试编译和隔离安装。网页聊天、云端 Work 任务、远程机器及不能复制本地会话链接的界面不在支持范围内。

1. 克隆仓库或下载并解压完整源代码，保留隐藏目录。打开 Install-Mac.command。若希望先检查脚本，可在终端进入解压后的 IdeaShelf 目录，阅读后运行 `/bin/zsh ./Install-Mac.command`。脚本在本机编译菜单栏程序、注册一个本地插件源、安装插件并打开程序。无需管理员权限，不自动设为登录项。
2. 进入 ChatGPT 桌面版的 Settings → Hooks，检查 idea-shelf 的 Stop 命令及脚本后选择信任。已有会话可能需要重新打开才能加载插件。没有信任时仍可使用小窗，回合提醒不会生效。
3. 启动后窗口和 Dock 图标会出现，菜单栏另有灯泡入口。重启电脑后可从 `~/Applications/IdeaShelf.app` 重新打开。

## 从 1.0.0 升级

在项目目录运行 `/bin/zsh ./Upgrade.command`。旧程序会备份至 `~/Library/Application Support/IdeaShelf/Backups`，然后退出并替换。插件、信任设置和灵感文件保持原样。

## 使用

- 点击 Dock 里的 IdeaShelf、菜单栏灯泡，或按 **⌃⌥L** 打开窗口。首次启动直接在「收件箱」写。按 **⌘↩** 暂存，普通回车换行。
- 先写后关联时，点已保存条目上的「关联会话」，按标题选择。也可先点「选择会话」再写。每个列表有独立的草稿。窗口不会猜测当前前台对话。
- 找不到会话时可以继续用收件箱。支持本地链接的对话还可按 **⌘⌥L** 复制链接，再通过「… → 从剪贴板读取会话链接」导入。
- 只有已关联且支持本地 Stop 钩子的对话才能在结束时提醒。不会自动发送任何消息。

## 数据与权限

记录按会话 ID 分文件保存在 `~/Library/Application Support/IdeaShelf/Threads/`，为明文 JSON。会话选择器只从本地 Codex 索引取标题、时间和 ID，内部索引格式可能变化。仅在点读取按钮时访问剪贴板，不持续监控，不需要辅助功能或录屏权限。仅支持本地 threads 链接，回到原会话时仅使用经过校验的 ID。复制会替换原剪贴板内容。

本地 Codex 会把包含最后一条回答的 Stop 事件传给脚本。脚本只使用事件类型、会话 ID 和子任务标识，不保存回答，不打开会话记录，不向模型添加上下文。程序与钩子均不发起网络请求。复制的文字可能进入系统通用剪贴板或第三方剪贴板历史。不会自动合并不同设备、分支或账号里的记录。

## 检查、恢复和卸载

- 运行 `/bin/zsh tests/run.sh` 可在临时 HOME 与 CODEX_HOME 中编译、安装、验证签名、测试会话隔离和 Stop 输出，不会打开小窗或提交模型请求。实际快捷键、深层链接跳转和提醒显示需在桌面版验证。
- 若菜单栏无灯泡，先启动 `~/Applications/IdeaShelf.app`。若只缺提醒，检查插件是否已启用、Hooks 是否已信任、会话是否已静音，以及任务是否为本地 Codex。已有安装文件时安装器拒绝覆盖。部分安装可先按下方步骤清理安装组件，再重新运行安装器。
- 退出灵感架。使用桌面版插件管理卸载 idea-shelf，或在终端运行以下两行（若命令行路径不同，使用支持 plugin 的 codex 替代）。未安装成功的组件可跳过。

```sh
/Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex plugin remove idea-shelf@idea-shelf-local
/Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex plugin marketplace remove idea-shelf-local
```

将 `~/Applications/IdeaShelf.app` 和 `~/Library/Application Support/IdeaShelf/Marketplace` 移到废纸篓。Threads 目录保留全部灵感，确认不再需要后才删除。

[Codex 快捷键与深层链接](https://learn.chatgpt.com/docs/app/commands) · [Hooks](https://learn.chatgpt.com/docs/hooks) · [本地插件打包](https://developers.openai.com/plugins/build/plugins)

## 许可证

[MIT](LICENSE)

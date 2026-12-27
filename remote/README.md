# IdeaShelf · 远程 MCP

在 ChatGPT Sites 新建私有项目，启用 MCP 和 D1（绑定名 DB）。将本目录的 worker、db、drizzle 文件放入新的 Vinext 站点工程，并在 worker/shelf.ts 中把示例域名换成自己的站点 HTTPS 地址，末尾不加斜杠。保留项目自己的 project_id。完整部署前确认迁移 SQL 已纳入构建，并将访问权限设为仅自己。

发布后在「插件 → 个人 → 由你创建」中找到生成的插件。在新对话中说「打开灵感架」。客户端提供会话标识时自动关联，否则保留工具返回的私有链接。主页的收件箱与会话分开。远程版没有本机 Stop 提醒，不上传旧笔记。

## Host requirements

Create a fresh private ChatGPT Sites Vinext project with a D1 binding named DB and the mcp capability. Copy the worker, db and drizzle trees into that project and replace the sample HTTPS origin in worker/shelf.ts with the assigned site origin. Preserve the new project's hosting manifest ID. Include the SQL migration in the build. Deploy privately and open the generated plugin in a fresh chat. On clients without a panel use the private link from the open tool. Local notes and local reminders stay separate.

**Trust boundary**. The managed gateway must authenticate every caller and set the site-scoped identity header itself. Never expose this worker directly on a public endpoint accepting arbitrary identity headers. Drafts and ideas are stored as text in the site's database. Hosts control panel placement and may prompt for write approval.

## Tests

Run `node tests/remote.mjs` from this directory with Node 24+. For integration tests, start the migrated local worker at 127.0.0.1 on port 47645. Run `node tests/remote.mjs --wrangler`, `python3 tests/codex.py` (Codex app-server required) and `node tests/ui.cjs` (jsdom 26 required). These use synthetic local accounts.

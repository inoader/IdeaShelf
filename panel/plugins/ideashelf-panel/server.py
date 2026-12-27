"""IdeaShelf: local stdio MCP App. Only host metadata determines the conversation."""
import hashlib
import json
import os
from pathlib import Path
import re
import sqlite3
import sys
import uuid
from contextlib import closing

BASE = Path.home() / "Library/Application Support/IdeaShelf"
DB = BASE / "Panel" / "notes.sqlite3"
RESOURCE = "ui://ideashelf/panel-v2-0-1.html"
MIME = "text/html;profile=mcp-app"
TITLE = "灵感架 · IdeaShelf"
STATE = {"draft": "", "items": [], "muted": False}
ENTRY = [{"type": "thread"}]
ICON = {"src": "data:image/svg+xml;base64,PHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAzMiAzMiI+PGNpcmNsZSBjeD0iMTYiIGN5PSIxNiIgcj0iMTUiIGZpbGw9IiNmZmNkNDYiLz48cGF0aCBmaWxsPSIjMzAyMzEyIiBkPSJNMTIgMjFjMC00LTQtNC00LTEwYTggOCAwIDEgMSAxNiAwYzAgNi00IDYtNCAxMHpNMTIgMjNoOHYyaC04em0yIDRoNHYxaC00eiIvPjxwYXRoIHN0cm9rZT0iI2ZmY2Q0NiIgc3Ryb2tlLXdpZHRoPSIyIiBmaWxsPSJub25lIiBkPSJtMTIgMTEgNCA0IDQtNG0tNCA0djYiLz48L3N2Zz4=", "mimeType": "image/svg+xml"}
VERSION = "2.0.1"
META = "ideashelf/panel"


def scope(meta):
    tid = meta.get("threadId") or meta.get("thread_id")
    if meta.get("thread_id") and tid != meta["thread_id"]:
        return None
    if isinstance(tid, str) and re.fullmatch("[0-9a-zA-Z_-]{6,128}", tid):
        return "thread:" + tid
    session = meta.get("openai/session")
    if isinstance(session, str) and 0 < len(session) < 512:
        return "session:" + hashlib.sha256(session.encode()).hexdigest()
    return None


def digest(key):
    return hashlib.sha256(key.encode()).hexdigest()


def valid_text(text):
    return isinstance(text, str) and len(text) <= 12000


def check(state):
    if not isinstance(state, dict) or set(state) - {"language"} != set(STATE) or state.get("language","zh") not in ("en","zh"):
        raise ValueError
    if type(state["muted"]) is not bool or not valid_text(state["draft"]):
        raise ValueError
    if not isinstance(state["items"], list) or len(state["items"]) > 500:
        raise ValueError
    ids = set()
    for item in state["items"]:
        if not isinstance(item, dict) or set(item) != {"id", "text", "done", "time"}:
            raise ValueError
        if (not isinstance(item["id"], str) or not re.fullmatch("[a-zA-Z0-9_-]{6,80}", item["id"])
                or item["id"] in ids or type(item["done"]) is not bool
                or type(item["time"]) is not int or not 0 <= item["time"] < 10**14
                or not valid_text(item["text"]) or not item["text"].strip()):
            raise ValueError
        ids.add(item["id"])
    if len(json.dumps(state, ensure_ascii=False).encode()) > 700000:
        raise ValueError


def legacy(key):
    """Copy valid v1 notes only on first open of the corresponding local thread."""
    if not key.startswith("thread:"):
        return STATE, False
    tid = key.split(":", 1)[1]
    if tid != tid.lower():
        return STATE, False
    path = BASE / "Threads" / (tid + ".json")
    try:
        if path.is_symlink() or not path.is_file() or path.stat().st_size > 800000:
            return STATE, False
        old = json.loads(path.read_text(encoding="utf-8"))
        if old["id"] != tid:
            return STATE, False
        state = {"draft": old["draft"], "muted": old["muted"], "items": [
            {"id": str(uuid.UUID(n["id"])), "text": n["text"], "done": n["done"],
             "time": round((n["date"] + 978307200) * 1000)} for n in old["items"]]}
        check(state)
        return state, bool(state["items"] or state["draft"])
    except (OSError, KeyError, TypeError, ValueError, OverflowError, AttributeError):
        return STATE, False


def result(payload):
    return {"content": [], "_meta": {META: payload}}


def access(key, change=None):
    if not key:
        return result({"mode": "temporary", "state": STATE})
    sid = digest(key)
    if change is not None:
        if change.get("scope") != sid:
            return result({"error": "scope"})
        check(change["state"])
        if type(change["revision"]) is not int:
            raise ValueError
    DB.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    with closing(sqlite3.connect(DB, timeout=2)) as conn, conn:
        conn.execute("BEGIN IMMEDIATE")
        conn.execute("CREATE TABLE IF NOT EXISTS notes (scope TEXT PRIMARY KEY, revision INTEGER,"
                     "data TEXT, pending INTEGER, muted INTEGER)")
        row = conn.execute("SELECT revision,data FROM notes WHERE scope=?", (sid,)).fetchone()
        imported = False
        if row:
            revision, serialized = row
            state = json.loads(serialized)
            check(state)
        else:
            state, imported = legacy(key)
            revision = 0
        if change is not None:
            if revision != change["revision"]:
                return result({"error": "conflict"})
            state = change["state"]
            revision += 1
        if not row or change is not None:
            count = sum(not n["done"] for n in state["items"])
            conn.execute("INSERT OR REPLACE INTO notes VALUES (?,?,?,?,?)",
                         (sid, revision, json.dumps(state, ensure_ascii=False), count, state["muted"]))
        return result({"mode": key.split(":")[0], "scope": sid, "revision": revision,
                       "state": state, "imported": imported})


def remind(event):
    if event.get("hook_event_name") != "Stop" or event.get("agent_id") or not DB.is_file():
        return {}
    key = scope({"threadId": event.get("session_id")})
    if key:
        with closing(sqlite3.connect(DB.as_uri() + "?mode=ro", uri=True, timeout=0.3)) as conn:
            row = conn.execute("SELECT pending,json_extract(data,'$.language') FROM notes WHERE scope=? AND muted=0", (digest(key),)).fetchone()
        if row and row[0]:
            if row[1] == "en":
                count = row[0]
                return {"systemMessage": f"IdeaShelf · {count} pending {'idea' if count == 1 else 'ideas'} in this chat."}
            return {"systemMessage": f"灵感架 · 本会话有 {row[0]} 条待讨论，打开会话侧边面板查看。"}
    return {}


def tool(name, title, props, launch=False):
    shell = name == "show_ideashelf"
    ui = {"visibility": ["model"] if shell else ["app"]}
    meta = {"ui": ui}
    if launch:
        ui.update(resourceUri=RESOURCE, entrypoints=ENTRY)
        meta["openai/ui"] = {"entrypoints": ENTRY}
        meta["openai/outputTemplate"] = RESOURCE
    if shell:
        ui["resourceUri"] = RESOURCE
        meta["openai/outputTemplate"] = RESOURCE
    description = ("Open the IdeaShelf panel when the user explicitly asks to open IdeaShelf or 灵感架. "
                   "This only opens the editor. It cannot read, save, or send ideas." if shell else title)
    return {"name": name, "title": title, "description": description,
            **({"icons": [ICON]} if shell or launch else {}),
            "inputSchema": {"type": "object", "properties": props,
                            "additionalProperties": False, "required": list(props)},
            "annotations": {"readOnlyHint": name != "save_ideas", "openWorldHint": False,
                            "destructiveHint": False}, "_meta": meta}


TOOLS = [tool("open_ideas", TITLE, {}, True),
         tool("show_ideashelf", "打开灵感架 · Open IdeaShelf", {}),
         tool("load_ideas", "Refresh ideas · 刷新当前会话的灵感", {}),
         tool("save_ideas", "Save ideas locally · 保存本机当前会话的灵感",
              {"scope": {"type": "string"}, "revision": {"type": "integer"}, "state": {"type": "object"}})]


def handle(method, params):
    if method == "initialize":
        version = params.get("protocolVersion")
        return {"protocolVersion": version if version in ("2025-11-25","2025-06-18","2025-03-26","2024-11-05") else "2025-11-25",
                "capabilities": {"tools": {}, "resources": {}},
                "serverInfo": {"name": "ideashelf", "version": VERSION, "title": TITLE}}
    if method == "ping":
        return {}
    if method == "tools/list":
        return {"tools": TOOLS}
    if method == "resources/templates/list":
        return {"resourceTemplates": []}
    resource = {"uri": RESOURCE, "mimeType": MIME}
    if method == "resources/list":
        return {"resources": [{**resource,"name": TITLE}]}
    if method == "resources/read" and params.get("uri") == RESOURCE:
        text = Path(__file__).with_name("panel.html").read_text(encoding="utf-8")
        return {"contents": [{**resource,"text": text, "_meta": {
            "ui": {"prefersBorder": False, "permissions": {"clipboardWrite": {}},
                   "csp": {"connectDomains": [], "resourceDomains": []}},
            "openai/ui": {"preferredDisplayMode": "fullscreen","availableDisplayModes": ["fullscreen"]}}}]}
    if method == "tools/call":
        name, args = params["name"], params.get("arguments", {})
        if name == "show_ideashelf" and args == {}:
            # The model only invokes an empty shell. Once mounted, the UI
            # requests its own data through the app-only load_ideas tool.
            return {"content": [], "structuredContent": {"panel": "IdeaShelf"}}
        key = scope(params.get("_meta") or {})
        if name in ("open_ideas","load_ideas") and not args:
            return access(key)
        if name == "save_ideas" and set(args) == {"state","revision","scope"}:
            return access(key, args) if key else result({"error":"scope"})
        raise ValueError
    raise NotImplementedError


def serve():
    for line in sys.stdin:
        q = {}
        try:
            q = json.loads(line)
            if "id" not in q:
                continue
            response = {"result": handle(q["method"], q.get("params") or {})}
        except NotImplementedError:
            response = {"error":{"code":-32601,"message":"Unsupported method"}}
        except (KeyError, ValueError, TypeError, AttributeError):
            response = {"error":{"code":-32602,"message":"Invalid request or data limit reached"}}
        except Exception:
            response = {"error":{"code":-32603,"message":"Local storage unavailable"}}
        print(json.dumps({"jsonrpc":"2.0","id":q.get("id") if isinstance(q,dict) else None,**response},
                         ensure_ascii=False),flush=True)


if __name__ == "__main__":
    os.umask(0o077)
    if sys.argv[1:] == ["--stop"]:
        try:
            print(json.dumps(remind(json.load(sys.stdin)),ensure_ascii=False))
        except Exception:
            print("{}")
    else:
        serve()

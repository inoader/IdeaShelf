"""Local Codex Stop hook. Ignore transcript and model output. Fail open."""
import json
from pathlib import Path
import re
import sys

def reminder(event, folder):
    if not isinstance(event, dict) or event.get("hook_event_name") != "Stop":
        return {}
    key = event.get("session_id")
    if (event.get("agent_id") or not isinstance(key, str)
            or not re.fullmatch(r"[a-zA-Z0-9_-]{6,128}", key)):
        return {}
    try:
        path = folder / (key.lower() + ".json")
        if path.is_symlink() or not path.is_file():
            return {}
        book = json.loads(path.read_text(encoding="utf-8"))
        if book.get("muted") or book["id"] != key.lower():
            return {}
        count = sum(1 for note in book["items"] if note["done"] is False)
        if count:
            return {"systemMessage": f"灵感架 · 本会话有 {count} 条灵感待讨论。按 ⌘⌥L 复制会话链接，再按 ⌃⌥L 查看。"}
    except (OSError, ValueError, KeyError, TypeError, AttributeError):
        pass
    return {}

if __name__ == "__main__":
    try:
        result = reminder(json.load(sys.stdin), Path.home() / "Library/Application Support/IdeaShelf/Threads")
    except Exception:
        result = {}
    print(json.dumps(result, ensure_ascii=False))

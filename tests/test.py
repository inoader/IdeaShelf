import sys, subprocess, json, os
from pathlib import Path
root = Path(sys.argv[1])
home = Path(os.environ["HOME"])
hook = json.loads((root / 'hooks/hooks.json').read_text())["hooks"]["Stop"][0]["hooks"][0]["command"]
folder = home / "Library/Application Support/IdeaShelf/Threads"
def run(key="abcd1234-abc", **kw):
    inp = dict(session_id=key,hook_event_name="Stop",last_assistant_message="不应被记录",**kw)
    output = subprocess.run(["/bin/sh","-c",hook], input=json.dumps(inp),text=True,check=True,
                            capture_output=True,env=dict(os.environ,PLUGIN_ROOT=str(root))).stdout
    return json.loads(output)
r=run()
assert set(r) == {"systemMessage"} and "2 条" in r["systemMessage"] and "保密" not in str(r)
assert not run("efgh1234-abc") and not run("nonexistent") and not run("../abcd1234-abc")
assert not run(agent_id="sub")
f = folder/"abcd1234-abc.json"
book = json.loads(f.read_text())
for line in book["items"]: line["done"]=True
f.write_text(json.dumps(book))
assert not run()
f.write_text("{")
assert not run()
print("PASS · 已安装插件的 Stop 命令，静音、跨会话、子任务、全部完成、损坏文件均无提醒，输出仅有 systemMessage")

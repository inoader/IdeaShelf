"""Smoke test with the desktop client's Codex app-server. No user prompts."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

CX = '/Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex'
if not Path(CX).is_file():
    CX = shutil.which('codex')
ROOT = Path(__file__).resolve().parents[1]


def exercise(home):
    env = dict(os.environ, HOME=home, CODEX_HOME=home)
    for field in ('CODEX_THREAD_ID', 'CODEX_SESSION_ID', 'OPENAI_API_KEY', 'CODEX_API_KEY'):
        env.pop(field, None)
    Path(home,"config.toml").write_text('[mcp_servers.ideashelf]\nurl="http://127.0.0.1:47645/mcp"\nhttp_headers={"oai-authenticated-user-id"="fixture-codex"}\n')
    proc = subprocess.Popen([CX, 'app-server'], env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                            stderr=subprocess.DEVNULL, text=True)
    seq = 0

    def rpc(method, params=None, notify=False):
        nonlocal seq
        seq += 1
        q = {'method':method, 'params':params or {}}
        if not notify:
            q['id'] = seq
        proc.stdin.write(json.dumps(q)+'\n')
        proc.stdin.flush()
        if notify:
            return
        for line in proc.stdout:
            r = json.loads(line)
            if r.get('id') == seq and 'method' not in r:
                assert 'error' not in r, r.get('error')
                return r['result']
        raise RuntimeError('Server stopped')

    def call(tid, tool='open_ideashelf', args=None):
        reply = rpc('mcpServer/tool/call', {'threadId':tid, 'server':'ideashelf',
                                            'tool':tool, 'arguments':args or {}})
        assert not reply.get('isError'),str(reply)[:180]
        return reply['_meta']['ideashelf/panel']

    try:
        rpc('initialize', {'clientInfo':{'name':'ideashelf_test','version':'2.0.1'},
                           'capabilities':{'experimentalApi':True}})
        rpc('initialized', notify=True)
        a, b = [rpc('thread/start', {'ephemeral':True,'cwd':home})['thread']['id'] for _ in range(2)]
        status = rpc('mcpServerStatus/list',{'threadId':a})['data']
        server = next(s for s in status if s['name']=='ideashelf')
        tool = server['tools']['ideashelf_panel']
        ui=tool['_meta']['ui']
        assert tool['_meta']['openai/ui']['entrypoints']==[{'type':'thread'}]
        assert tool['icons'][0]['src'].startswith('data:image/svg+xml;base64,')
        contents = rpc('mcpServer/resource/read',{'threadId':a,'server':'ideashelf','uri':ui['resourceUri']})['contents']
        assert 'ui/initialize' in contents[0]['text']
        print('PASS remote discovery + native MCP resource')
        first,other=call(a),call(b)
        assert call(a,'ideashelf_panel')==first
        assert ui['visibility']==['app']
        assert server['tools']['open_ideashelf']['_meta']['ui']=={'visibility':['model'],'resourceUri':ui['resourceUri']}
        assert contents[0]['_meta']['openai/ui']['availableDisplayModes']==['fullscreen']
        print('Codex automatic linking:', first['linked'],other['linked'])
        assert first['linked'] and first==call(a) and first['scope']!=other['scope']
        base={'scope':first['scope']}
        start=call(a,'load_ideashelf',base)
        args=dict(base,revision=start['revision'],state={'draft':'remote test','items':[],'language':'zh'})
        assert call(a,'save_ideashelf',args)['revision']==start['revision']+1
        assert call(a,'load_ideashelf',base)['state']==args['state']
        assert call(a,'save_ideashelf',args)['error']=='conflict'
        assert call(b,'save_ideashelf',args)['error']=='scope'
        print('PASS reopen, conflict, isolation of two ephemeral threads')
    finally:
        proc.terminate()
        proc.wait(timeout=10)

if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as tmp:
        exercise(tmp)

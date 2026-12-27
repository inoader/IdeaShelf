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
    subprocess.run(['/bin/zsh', str(ROOT/'Install.command')], env=env, check=True, stdout=subprocess.DEVNULL)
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

    def call(tid, tool='open_ideas', args=None):
        reply = rpc('mcpServer/tool/call', {'threadId':tid, 'server':'ideashelf',
                                            'tool':tool, 'arguments':args or {}})
        assert reply.get('content') == [] and 'structuredContent' not in reply
        return reply['_meta']['ideashelf/panel']

    def reminder(tid):
        path = Path(home)/'plugins/cache/ideashelf-panels/ideashelf-panel/2.0.1/server.py'
        return json.loads(subprocess.check_output(['/usr/bin/python3','-I',str(path),'--stop'],
            input=json.dumps({'hook_event_name':'Stop','session_id':tid}),env=env,text=True))

    try:
        rpc('initialize', {'clientInfo':{'name':'ideashelf_test','version':'2.0.1'},
                           'capabilities':{'experimentalApi':True}})
        rpc('initialized', notify=True)
        a, b = [rpc('thread/start', {'ephemeral':True,'cwd':home})['thread']['id'] for _ in range(2)]
        status = rpc('mcpServerStatus/list',{'threadId':a})['data']
        server = next(s for s in status if s['name']=='ideashelf')
        tool = server['tools']['open_ideas']
        ui = tool['_meta']['ui']
        assert ui['visibility']==['app'] and tool['_meta']['openai/ui']['entrypoints']==[{'type':'thread'}]
        assert tool['icons'][0]['src'].startswith('data:image/svg+xml;base64,')
        shell = server['tools']['show_ideashelf']
        assert shell['_meta']['ui']=={'visibility':['model'], 'resourceUri':ui['resourceUri']}
        assert all(server['tools'][name]['_meta']['ui']['visibility']==['app'] for name in ('open_ideas','load_ideas','save_ideas'))
        contents = rpc('mcpServer/resource/read',{'threadId':a,'server':'ideashelf','uri':ui['resourceUri']})['contents']
        assert 'ui/initialize' in contents[0]['text'] and contents[0]['mimeType']=='text/html;profile=mcp-app'
        print('PASS  Codex discovered local panel, app-only tools and HTML resource')
        first, other = call(a),call(b)
        assert first['scope']!=other['scope'] and first['mode']==other['mode']=='thread'
        args={'revision':first['revision'],'scope':first['scope'],
              'state':{'draft':'my draft','items':[{'id':'note123','text':'灵感 🌿','done':False,'time':1000}],'muted':False}}
        saved=call(a,'save_ideas',args)
        opened=rpc('mcpServer/tool/call',{'threadId':a,'server':'ideashelf','tool':'show_ideashelf','arguments':{}})
        assert opened['structuredContent']=={'panel':'IdeaShelf'} and not opened.get('_meta') and not opened['content']
        assert 'rel="icon"' in contents[0]['text']
        print('PASS  Native lightbulb and model launcher, no notes in the launch result')
        assert saved['state']==args['state']
        assert call(a,'save_ideas',args)['error']=='conflict'
        assert call(b,'save_ideas',args)['error']=='scope'
        assert call(a)==saved and call(b,'load_ideas')==other
        print('PASS  Two real Codex threads, reopen, isolation and stale revision')
        assert 'systemMessage' in reminder(a) and reminder(b)=={}
        args['revision']=saved['revision']
        args['state']['muted']=True
        call(a,'save_ideas',args)
        assert reminder(a)=={}
        print('PASS  Installed Stop command for matching, unrelated and muted chats')
    finally:
        proc.terminate()
        proc.wait(timeout=10)

if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as tmp:
        exercise(tmp)

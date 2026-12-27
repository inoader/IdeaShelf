"""Exercise the source or installed server in a disposable home."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import uuid


def check(home, server):
    def request(payload, *options):
        return json.loads(subprocess.check_output(
            ['/usr/bin/python3', '-I', str(server), *options],
            env=dict(os.environ, HOME=home), input=json.dumps(payload)+'\n', text=True))

    def call(meta, save=None):
        params = {'name': 'open_ideas' if save is None else 'save_ideas',
                  'arguments': save or {}, '_meta': meta}
        reply = request({'jsonrpc': '2.0', 'method': 'tools/call', 'id': 1, 'params': params})
        return reply['result']['_meta']['ideashelf/panel']

    base = Path(home)/'Library/Application Support/IdeaShelf'
    tid = str(uuid.uuid4())
    thread = {'threadId': tid}
    event = {'hook_event_name': 'Stop', 'session_id': tid}
    assert call({})['mode'] == 'temporary' and not base.exists()
    assert request(event, '--stop') == {}
    path = base/'Threads'/(tid+'.json')
    path.parent.mkdir(parents=True)
    old = dict(id=tid, draft='旧草稿', muted=False, items=[
        dict(id=str(uuid.uuid4()), text='sensitive note', done=False, date=1)])
    path.write_text(json.dumps(old))
    first = call(thread)
    assert first['imported'] and first['state']['draft'] == old['draft']
    assert first['state']['items'][0]['time'] == 978307201000
    assert call({'thread_id':tid})['state']==first['state']
    assert call({'thread_id':tid,'threadId':str(uuid.uuid4())})['mode']=='temporary'
    assert not call(thread)['imported']
    assert '1 条待讨论' in request(event, '--stop')['systemMessage']
    change = {key: first[key] for key in ('state', 'scope', 'revision')}
    change['state'].update(language='en', draft='new draft')
    saved = call(thread, change)
    assert call(thread) == saved and json.loads(path.read_text()) == old
    assert request(event, '--stop') == {'systemMessage': 'IdeaShelf · 1 pending idea in this chat.'}
    assert request(dict(event, agent_id='agent'), '--stop') == {}
    session = {'openai/session': tid}
    assert call(session)['state']['items'] == [] and call(session, change)['error'] == 'scope'
    assert call(dict(thread, **session)) == saved
    print('PASS  Legacy import, draft persistence, bilingual reminders and session isolation')


if __name__ == '__main__':
    source = Path(__file__).resolve().parents[1]/'plugins/ideashelf-panel/server.py'
    with tempfile.TemporaryDirectory() as home:
        check(home, sys.argv[1] if len(sys.argv) > 1 else source)

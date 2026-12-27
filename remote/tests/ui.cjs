// jsdom 26 and a local worker with a migrated local DB are required.
const {JSDOM}=require('jsdom');
const assert=require('node:assert/strict');
const base='http://127.0.0.1:47645';
const user='fixture-ui-'+crypto.randomUUID();
const tick=()=>new Promise(r=>setTimeout(r,40));
async function local(path,init={}) {
  const r=await fetch(base+path,{...init,headers:{...init.headers,'oai-authenticated-user-id':user}});
  assert.equal(r.status,200);return r
}
async function invoke(method,params){
  const r=await local('/mcp',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({jsonrpc:'2.0',id:1,method,params})});
  return (await r.json()).result
}
async function open(session,site=false){
  const receive=p=>invoke('tools/call',{...p,_meta:{'openai/session':session}});
  const url=new URL((await receive({name:'open_ideashelf'})).structuredContent.url);
  const html=site?await (await local(url.pathname)).text():(await invoke('resources/read',{uri:(await invoke('resources/list',{})).resources[0].uri})).contents[0].text;
  const sent=[],errors=[];
  const dom=new JSDOM(html,{runScripts:'dangerously',url:base+url.pathname,beforeParse(w){
    w.fetch=local;w.matchMedia=()=>({matches:false,addEventListener(){}});
    const fire=m=>w.dispatchEvent(new w.MessageEvent('message',{data:{jsonrpc:'2.0',...m},source:w,origin:'https://host.invalid'}));
    w.addEventListener('error',e=>errors.push(e.message));
    w.postMessage=raw=>{
      const m=structuredClone(raw);sent.push(m);
      queueMicrotask(async()=>{
        if(m.method==='ui/initialize')fire({id:m.id,result:{hostContext:{locale:'zh-CN',theme:'dark',displayMode:'inline'},hostCapabilities:{experimental:{'openai/message':{}},message:{text:{}}}}});
        if(m.method==='ui/notifications/initialized')fire({method:'ui/notifications/tool-result',params:await receive({name:'open_ideashelf',arguments:{}})});
        if(m.method==='tools/call')fire({id:m.id,result:await receive(m.params)});
        if(m.method==='ui/request-display-mode')fire({id:m.id,result:{mode:m.params.mode}});
        if(m.method==='ui/message')fire({id:m.id,result:{}});
      })
    };
  }});
  const w=dom.window, $=id=>w.document.getElementById(id);
  function input(text){$('draft').value=text;$('draft').dispatchEvent(new w.Event('input'))}
  for(let i=0;i<50&&$('draft').disabled;i++)await tick();
  assert.deepEqual(errors,[]);assert(!$('draft').disabled,$('status').textContent);
  return {$,input,sent,doc:w.document,close(){w.close();assert.deepEqual(errors,[])}}
}
(async()=>{
 const a=await open('a');
 assert.equal(a.$('title').textContent,'灵感架');
 assert(!a.$('expand').hidden);a.$('expand').click();await tick();
 assert(a.$('expand').hidden);
 assert.equal(a.sent.find(m=>m.method==='ui/request-display-mode').params.mode,'fullscreen');
 a.input('中文想法 <b>literal</b>');a.$('add').click();await tick();
 assert.equal(a.doc.querySelectorAll('article b').length,0);
 a.input('pending draft');a.$('lang').click();await tick();
 assert.equal(a.$('title').textContent,'IdeaShelf');
 assert(!a.sent.some(m=>m.method==='ui/message'||m.method==='ui/update-model-context'));
 const add=[...a.doc.querySelectorAll('button')].find(b=>b.textContent==='Add to draft');
 add.click();await tick();
 assert.equal(a.sent.find(m=>m.method==='ui/message').params._meta['openai/message'].send,false);
 a.close();
 const a2=await open('a',true), b=await open('b');
 assert.equal(a2.$('draft').value,'pending draft');assert.equal(b.$('draft').value,'');
 assert(a2.$('list').textContent.includes('中文想法'));assert(!b.$('list').textContent.includes('中文想法'));
 a2.close();b.close();
 console.log('PASS panel + web editor, EN/ZH, sync, no auto-send')
})().catch(e=>{console.error(e);process.exit(1)});

// Run with jsdom 26 installed for tests only. Uses the real local stdio server.
const {JSDOM}=require('jsdom');
const assert=require('node:assert/strict');
const path=require('node:path'), fs=require('node:fs'), os=require('node:os');
const {spawnSync}=require('node:child_process');
const root=path.join(__dirname,'../plugins/ideashelf-panel');
const home=fs.mkdtempSync(path.join(os.tmpdir(),'IdeaShelfTest-'));
const tick=()=>new Promise(r=>setTimeout(r,20));
function invoke(method,parameters) {
  const child=spawnSync('/usr/bin/python3',['-I',path.join(root,'server.py')], {
    env:{HOME:home,PATH:'/usr/bin:/bin',LANG:'en_US.UTF-8'},encoding:'utf8',
    input:JSON.stringify({id:1,jsonrpc:'2.0',method,params:parameters})+'\n'});
  if(child.status!==0)throw Error(child.stderr);
  const out=JSON.parse(child.stdout);
  if(out.error)throw Error(out.error.message);
  return out.result
}
function open(threadId,locale,support=true,viaModel=false) {
  const sent=[],errors=[];
  const receive=p=>invoke('tools/call',{...p,_meta:{threadId}});
  const html=invoke('resources/read',{uri:invoke('resources/list',{}).resources[0].uri}).contents[0].text;
  const dom=new JSDOM(html,{runScripts:'dangerously',url:'https://ui.invalid/',beforeParse(w){
    const fire=m=>w.dispatchEvent(new w.MessageEvent('message',{data:{jsonrpc:'2.0',...m},source:w,origin:'https://host.invalid'}));
    const answer=(m,result)=>fire({id:m.id,result});
    w.addEventListener('error',e=>errors.push(e.message));
    w.postMessage=raw=>{
      const m=structuredClone(raw);sent.push(m);
      queueMicrotask(()=>{
        if(m.method==='ui/initialize')answer(m,{hostContext:{locale,theme:'dark'},hostCapabilities:support?{experimental:{'openai/message':{}},message:{text:{}}}:{}});
        if(m.method==='ui/notifications/initialized')fire({method:'ui/notifications/tool-result',params:receive({name:viaModel?'show_ideashelf':'open_ideas',arguments:{}})});
        if(m.method==='tools/call')answer(m,receive(m.params));
        if(m.method==='ui/message')answer(m,{});
      })
    };
  }});
  const w=dom.window, $=id=>w.document.getElementById(id);
  function input(text,target=$('draft')){target.value=text;target.dispatchEvent(new w.Event('input'))}
  function click(label){
    const b=[...w.document.querySelectorAll('button')].find(b=>b.textContent===label&&!b.hidden);
    assert(b,'Missing: '+label);b.click()
  }
  return {$,input,click,sent,doc:w.document,close(){w.close();assert.deepEqual(errors,[])}}
}
(async()=>{
 const a=open('thread-alpha','zh-CN');
 await tick();assert.equal(a.$('title').textContent,'灵感架');
 a.input('中文想法 <b>literal</b>');a.click('暂存');await tick();
 assert.equal(a.doc.querySelectorAll('article b').length,0);
 a.input('pending draft');a.click('EN');await tick();
 assert.equal(a.$('draft').value,'pending draft');assert.equal(a.$('title').textContent,'IdeaShelf');
 assert(!a.sent.some(m=>m.method==='ui/message'||m.method==='ui/update-model-context'));
 a.click('Add to draft');await tick();
 const msg=a.sent.filter(m=>m.method==='ui/message');
 assert.equal(msg.length,1);
 assert.deepEqual(msg[0].params._meta['openai/message'],{target:'active',send:false});
 assert.equal(msg[0].params.content[0].text,'中文想法 <b>literal</b>');
 a.close();
 const a2=open('thread-alpha','zh-CN',true,true),b=open('thread-beta','en-US',false);
 await tick();assert.equal(a2.doc.title,'💡 IdeaShelf · 1');assert.equal(a2.$('draft').value,'pending draft');assert.equal(a2.$('pending').textContent,'Pending 1');
 assert.equal(b.$('draft').value,'');assert.equal(b.$('pending').textContent,'Pending 0');
 b.input('Second');b.click('Save');await tick();assert(!b.$('list').textContent.includes('Add to draft'));
 a2.click('Edit');a2.input('edited',a2.doc.querySelector('.edit textarea'));a2.click('中文');
 a2.click('保存修改');await tick();assert.equal(a2.doc.querySelector('.note').textContent,'edited');
 a2.click('完成');await tick();a2.$('done').click();a2.click('恢复');await tick();
 a2.$('pending').click();a2.click('删除');a2.click('确认删除');await tick();assert.equal(a2.$('pending').textContent,'待讨论 0');
 const stale=open('thread-beta','en-US');await tick();
 b.input('Latest');b.click('Save');await tick();
 stale.input('no overwrite');stale.click('Save');await tick();
 assert(!stale.$('recovery').hidden && stale.$('status').textContent.includes('Another window'));
 const none=open(undefined,'en');await tick();assert(!none.$('notice').hidden);
 none.input('volatile');none.click('Save');await tick();
 assert(!none.sent.some(m=>m.method==='tools/call'));
 for(const session of [a2,b,none,stale])session.close();
 console.log('PASS  UI + fresh Python process per call, EN/中文, draft restore, edit, toggle, delete, isolated state, conflict recovery, no auto-send')
})().catch(e=>{console.error(e);process.exitCode=1}).finally(()=>fs.rmSync(home,{recursive:true,force:true}));

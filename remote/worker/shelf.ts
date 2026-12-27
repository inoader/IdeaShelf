// The Sites gateway authenticates the caller. Session metadata only selects a
// notebook within that authenticated account. Do not expose D1 to other origins.
const versions = ["2026-07-28","2025-11-25","2025-06-18","2025-03-26","2024-11-05"];
const info = {name:"ideashelf-remote",version:"3.1.0",title:"灵感架 · IdeaShelf"};
const uri = "ui://ideashelf/remote-3-1.html";
const resource = {uri, name:info.title, mimeType:"text/html;profile=mcp-app"};
const entrypoints = [{type:"thread"}];
const display = {preferredDisplayMode:"fullscreen",availableDisplayModes:["fullscreen"]};
const launchMeta = {"openai/outputTemplate":uri,"openai/widgetAccessible":true};
const capabilities = {tools:{}, resources:{}};
const hints = {ttlMs:60000,cacheScope:"private"};
const headers = {"cache-control":"no-store","x-content-type-options":"nosniff","referrer-policy":"no-referrer"};
const safe = (message:unknown, status=200) => Response.json(message,{status,headers});
const failure=(message:string)=>({isError:true,content:[{type:"text",text:message}]});
const meta=(data:unknown)=>({content:[],_meta:{"ideashelf/panel":data}});
const object=(x:unknown):x is Record<string,any>=>x!==null && typeof x==="object" && !Array.isArray(x);
const keys=(o:Record<string,any>,allowed:string[])=>Object.keys(o).every(k=>allowed.includes(k));
const validId=(v:unknown):v is string=>typeof v==="string" && /^[a-f0-9]{64}$/.test(v);
const revision={type:"integer",minimum:0};
const token={type:"string",pattern:"^[a-f0-9]{64}$"};
const noteText={type:"string",maxLength:12000};
const idea={type:"object",additionalProperties:false,required:["id","text","done","time"],properties:{
  id:{type:"string",pattern:"^[a-zA-Z0-9_-]{6,80}$"},text:noteText,done:{type:"boolean"},time:{type:"integer",minimum:0,maximum:99999999999999}
}};
const stateSchema={type:"object",additionalProperties:false,required:["draft","items","language"],properties:{
  draft:noteText,items:{type:"array",maxItems:500,items:idea},language:{type:"string",enum:["zh","en"]}
}};
const shape=(properties:object,required:string[]=[])=>({type:"object",properties,required,additionalProperties:false});
const annotations={readOnlyHint:true,openWorldHint:false,destructiveHint:false,idempotentHint:true};
const tools=(icon:string)=>[
  {name:"ideashelf_panel",title:info.title,icons:[{src:icon,mimeType:"image/svg+xml"}],
   description:"Open the private IdeaShelf panel beside this conversation.",
   inputSchema:shape({}),annotations,
   _meta:{...launchMeta,ui:{visibility:["app"],resourceUri:uri},"openai/ui":{entrypoints}}},
  {name:"open_ideashelf",title:"打开灵感架 · Open IdeaShelf",icons:[{src:icon,mimeType:"image/svg+xml"}],
   description:"Open the private IdeaShelf (灵感架) for this conversation on request. No ideas or drafts are returned to the model. If the panel does not render, offer the returned private editor link. Never use this to send a prompt.",
   inputSchema:shape({}),annotations,
   _meta:{...launchMeta,ui:{visibility:["model"],resourceUri:uri}}},
  {name:"load_ideashelf",title:"Reload IdeaShelf · 刷新灵感",
   description:"Panel only. Load the current account's scoped draft and ideas into the editor.",
   inputSchema:shape({scope:token}),annotations,_meta:{ui:{visibility:["app"]}}},
  {name:"save_ideashelf",title:"Save IdeaShelf · 保存灵感",
   description:"Panel only. Save edits, including item removals, if the current revision still matches.",
   inputSchema:shape({scope:token,revision,state:stateSchema},["scope","revision","state"]),
   annotations:{...annotations,readOnlyHint:false,destructiveHint:true,idempotentHint:false},_meta:{ui:{visibility:["app"]}}}
];
const encode = new TextEncoder();
async function hash(values:string[]) {
  const result=await crypto.subtle.digest("SHA-256",encode.encode(JSON.stringify(values)));
  return Array.from(new Uint8Array(result),n=>n.toString(16).padStart(2,"0")).join("");
}

export async function conversation(m:Record<string,unknown>) {
  const a=m.threadId,b=m.thread_id,session=m["openai/session"];
  const usable=(x:unknown):x is string=>typeof x==="string" && x.length<=512 && x.trim().length>0;
  if(a!=null && b!=null && a!==b)throw Error("scope");
  if(usable(session))return hash(["session",session]);
  const tid=a??b;
  if(usable(tid))return hash(["thread",tid]);
  return null;
}

function validate(x:unknown) {
  if(!object(x)||!keys(x,["draft","language","items"])||!["zh","en"].includes(x.language)
    ||typeof x.draft!=="string"||x.draft.length>12000||!Array.isArray(x.items)||x.items.length>500)return false;
  const seen=new Set();
  for(const n of x.items) {
    if(!object(n)||!keys(n,["id","text","done","time"])||typeof n.id!=="string"||!/^[a-zA-Z0-9_-]{6,80}$/.test(n.id)
      ||seen.has(n.id)||typeof n.text!=="string"||n.text.length>12000||!n.text.trim()
      ||typeof n.done!=="boolean"||!Number.isSafeInteger(n.time)||n.time<0||n.time>=1e14)return false;
    seen.add(n.id);
  }
  return encode.encode(JSON.stringify(x)).length<=300000;
}

export async function access(db:D1Database,owner:string,scope:string,change?:Record<string,any>) {
  if(!owner||!validId(scope))throw Error("scope");
  if(!change) {
    const row=await db.prepare("SELECT payload,revision FROM shelves WHERE owner=? AND shelf=?")
      .bind(owner,scope).first<{payload:string,revision:number}>();
    return {scope,mode:"remote",revision:row?.revision??0,
      state:row?JSON.parse(row.payload):{draft:"",items:[]}};
  }
  if(!keys(change,["scope","revision","state"]) || change.scope!==scope ||
     !Number.isSafeInteger(change.revision) || change.revision<0 || !validate(change.state))throw Error("input");
  const args=[JSON.stringify(change.state),Date.now(),owner,scope];
  // A single compare-and-swap statement for each mutation, including first edits.
  const query=change.revision===0?
    db.prepare("INSERT INTO shelves(payload,updated,owner,shelf,revision) VALUES(?,?,?,?,1) ON CONFLICT(owner,shelf) DO NOTHING").bind(...args):
    db.prepare("UPDATE shelves SET payload=?,updated=?,revision=revision+1 WHERE owner=? AND shelf=? AND revision=?").bind(...args,change.revision);
  const res=await query.run();
  return res.meta.changes===1?{scope,revision:change.revision+1}:{error:"conflict"};
}

async function readJSON(request:Request){
  if(!request.body)throw Error("input");
  const reader=request.body.getReader(), decoder=new TextDecoder("utf-8",{fatal:true});
  let length=0, data="";
  for(;;){
    const {value,done}=await reader.read();
    if(done)break;
    length+=value.byteLength;
    if(length>1500000){await reader.cancel();throw Error("size")}
    data+=decoder.decode(value,{stream:true});
  }
  return JSON.parse(data+decoder.decode());
}

const privateBase="https://replace-with-your-site.invalid";
async function mcp(request:Request,db:D1Database,owner:string,html:string,icon:string){
  if(request.method!=="POST")return new Response(null,{status:405,headers:{allow:"POST"}});
  let msg;
  try {msg=await readJSON(request)} catch {return safe({jsonrpc:"2.0",id:null,error:{code:-32700,message:"Invalid JSON"}},400)}
  if(!object(msg)||msg.jsonrpc!=="2.0"||typeof msg.method!=="string"||
     (msg.id!==undefined&&typeof msg.id!=="string"&&!Number.isSafeInteger(msg.id)))
    return safe({jsonrpc:"2.0",id:null,error:{code:-32600,message:"Invalid Request"}},400);
  if(msg.id===undefined)return new Response(null,{status:202});
  const {method,id,params:p={}}=msg;
  const ok=(result:unknown)=>safe({jsonrpc:"2.0",id,result});
  const err=(code:number,message:string)=>safe({jsonrpc:"2.0",id,error:{code,message}});
  if(!object(p))return err(-32602,"Invalid params");
  switch(method){
    case "server/discover":return ok({supportedVersions:versions,capabilities,...hints,_meta:{"io.modelcontextprotocol/serverInfo":info}});
    case "initialize":return ok({protocolVersion:versions.includes(p.protocolVersion)?p.protocolVersion:"2025-11-25",capabilities,serverInfo:info});
    case "ping":return ok({});
    case "tools/list":return ok({tools:tools(icon),...hints});
    case "resources/list":return ok({resources:[resource],...hints});
    case "resources/templates/list":return ok({resourceTemplates:[],...hints});
    case "resources/read":{
      if(p.uri!==uri)return err(-32002,"Resource not found");
      return ok({contents:[{...resource,text:html,_meta:{
        ui:{prefersBorder:false,permissions:{clipboardWrite:{}},csp:{connectDomains:[],resourceDomains:[]}},
        "openai/ui":display
      }}]});
    }
    case "tools/call":{
      if(!owner)return ok(failure("Sign in to open your private IdeaShelf."));
      const args=p.arguments??{};
      if(!object(args))return err(-32602,"Invalid arguments");
      try {
        const inferred=await conversation(p._meta??{});
        if((p.name==="open_ideashelf"||p.name==="ideashelf_panel")&&keys(args,[])){
          const scope=inferred??await hash(["manual",crypto.randomUUID()]);
          const url=privateBase+"/s/"+scope;
          const notice=inferred?"Open this chat’s private IdeaShelf":"No chat identifier. Keep this private link to reopen these notes";
          return ok({content:p.name==="ideashelf_panel"?[]:[{type:"text",text:notice+" · "+url}],
            structuredContent:{url,linked:!!inferred},
            _meta:{"ideashelf/panel":{scope,linked:!!inferred}}});
        }
        const scope=inferred??args.scope;
        if(!validId(scope)||(args.scope!==undefined&&scope!==args.scope))return ok(meta({error:"scope"}));
        if(p.name==="load_ideashelf"&&keys(args,["scope"]))return ok(meta(await access(db,owner,scope)));
        if(p.name==="save_ideashelf")return ok(meta(await access(db,owner,scope,args)));
        return err(-32602,"Invalid tool or arguments");
      } catch {return ok(failure("Could not access this shelf. Check your chat, note size or connection."))}
    }
    default:return err(-32601,"Method not found");
  }
}

export async function route(req:Request,db:D1Database,template:string){
  const url=new URL(req.url), path=url.pathname;
  const owner=req.headers.get("oai-authenticated-user-id")||"";
  if(req.method==="POST"){
    const origin=req.headers.get("origin");
    if(origin && origin!==url.origin && origin!==privateBase && !(path==="/mcp"&&origin==="https://chatgpt.com"))return safe({error:"origin"},403);
    if(req.headers.get("content-type")?.split(";")[0].trim()!=="application/json")return safe({error:"format"},415);
  }
  const icon=template.match(/href="(data:image\/svg\+xml;base64,[^"]+)"/)?.[1]??"";
  if(path==="/mcp")return mcp(req,db,owner,template,icon);
  if(!owner)return safe({error:"Sign in to ChatGPT"},401);
  if(path==="/api/recent" && req.method==="GET"){
    const rows=await db.prepare(`SELECT shelf,updated,
      substr(coalesce(json_extract(payload,'$.items[0].text'),json_extract(payload,'$.draft')),1,52) AS label
      FROM shelves WHERE owner=? AND (json_array_length(payload,'$.items')>0 OR length(json_extract(payload,'$.draft'))>0)
      ORDER BY updated DESC LIMIT 100`).bind(owner).all();
    return safe(rows.results);
  }
  if(path==="/api/shelf" && req.method==="POST"){
    if(req.headers.get("x-ideashelf")!=="1")return safe({error:"origin"},403);
    try {
      const args=await readJSON(req);
      if(!object(args)||!validId(args.scope))throw Error("input");
      if(keys(args,["scope"]))return safe(await access(db,owner,args.scope));
      return safe(await access(db,owner,args.scope,args));
    } catch{return safe({error:"write"},400)}
  }
  if(req.method==="GET"&&(path==="/"||/^\/s\/[0-9a-f]{64}$/.test(path))){
    return new Response(template.replace('data-transport="mcp"','data-transport="site"'),{headers:{...headers,
      "content-type":"text/html; charset=utf-8","content-security-policy":"default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; img-src data:; connect-src 'self'; base-uri 'none'; form-action 'none'"}});
  }
  return safe({error:"Not found"},404);
}

// What running the game needs (docs/SERVICE_PROFILE.md): anonymous play
// events, error reports, letters to the developer, and one small document the
// apps read for notices, maintenance and a few numbers. No account, no
// advertising id: `install` is a random id the app made for itself.
// Keep equivalent to migrations/0004_ops.sql (schema parity is tested).
export const opsStatements=[
 `CREATE TABLE IF NOT EXISTS ops_events (
 at INTEGER NOT NULL, day TEXT NOT NULL, install TEXT NOT NULL,
 name TEXT NOT NULL, value INTEGER NOT NULL, label TEXT NOT NULL,
 version TEXT NOT NULL, platform TEXT NOT NULL, lang TEXT NOT NULL)`,
 'CREATE INDEX IF NOT EXISTS ops_events_day ON ops_events(day,name)',
 `CREATE TABLE IF NOT EXISTS ops_errors (
 id TEXT NOT NULL, version TEXT NOT NULL, platform TEXT NOT NULL,
 message TEXT NOT NULL, stack TEXT NOT NULL, hits INTEGER NOT NULL,
 first INTEGER NOT NULL, last INTEGER NOT NULL,
 PRIMARY KEY(id,version,platform))`,
 `CREATE TABLE IF NOT EXISTS ops_feedback (
 id TEXT PRIMARY KEY, at INTEGER NOT NULL, message TEXT NOT NULL,
 screen TEXT NOT NULL, version TEXT NOT NULL, platform TEXT NOT NULL,
 lang TEXT NOT NULL)`,
 `CREATE TABLE IF NOT EXISTS ops_live (
 id INTEGER PRIMARY KEY CHECK(id=1), body TEXT NOT NULL, at INTEGER NOT NULL)`,
];
export const opsEvents=new Set(['open','story_done','flight_start','flight_end','ad_offer','ad_result','shop_open','buy_try','buy_result','update_seen','update_go','recovered']);
export const DAY=86400,KEEP={events:180*DAY,errors:90*DAY,feedback:365*DAY};
const ready=new WeakMap();
export function ensureOpsSchema(db){
 let result=ready.get(db);
 if(!result){
  result=(async()=>{
   const row=await db.prepare("SELECT COUNT(*) AS n FROM sqlite_master WHERE name IN ('ops_events','ops_events_day','ops_errors','ops_feedback','ops_live')").bind().first();
   if(row.n!==5)await db.batch(opsStatements.map(sql=>db.prepare(sql).bind()));
  })();
  ready.set(db,result);result.catch(()=>ready.delete(db));
 }
 return result;
}
const tag=(v,max)=>String(v??'').replace(/[\r\n`@*_~|<>]/g,' ').trim().slice(0,max);
const about=d=>[tag(d.version,20)||'?',['android','ios','web'].includes(d.platform)?d.platform:'other',d.lang==='ko'?'ko':'en'];
const kst=at=>new Date((at+9*3600)*1000).toISOString().slice(0,10);
const hash=async v=>Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(v))).slice(0,8),x=>x.toString(16).padStart(2,'0')).join('');

/// Only what the app understands, so that a slip of the hand in the live
/// document can never lock players out or hand out riches.
export function cleanLive(raw,at){
 const out={minBuild:0,notice:null,maintenance:null,ads:{}};
 if(!raw||typeof raw!=='object')return out;
 const text=v=>v&&typeof v.ko==='string'&&typeof v.en==='string'&&v.ko.trim()&&v.en.trim()?{ko:v.ko.slice(0,300),en:v.en.slice(0,300)}:null;
 if(Number.isSafeInteger(raw.minBuild)&&raw.minBuild>=0)out.minBuild=raw.minBuild;
 const n=raw.notice,words=n&&text(n);
 if(words&&typeof n.id==='string'&&/^[\w-]{1,40}$/.test(n.id)&&(!n.until||Date.parse(n.until)/1000>at))out.notice={id:n.id,...words};
 const m=raw.maintenance,from=Date.parse(m?.from)/1000,to=Date.parse(m?.to)/1000,why=m&&text(m);
 // both ends with a time zone, and never longer than a day
 if(why&&/(Z|[+-]\d\d:\d\d)$/.test(m.from)&&/(Z|[+-]\d\d:\d\d)$/.test(m.to)&&to>from&&to-from<=DAY&&at>=from&&at<to)out.maintenance={...why,to:Math.floor(to)};
 for(const key of ['runBonus','supplyBox','life']){const v=raw.ads?.[key];if(Number.isSafeInteger(v)&&v>=0&&v<=10)out.ads[key]=v;}
 return out;
}

export async function ops(action,data,db,env,at,fail,rate,post=fetch){
 await ensureOpsSchema(db);
 const q=(sql,...args)=>db.prepare(sql).bind(...args);
 if(action==='live'){
  const row=await q('SELECT body FROM ops_live WHERE id=1').first();let raw=null;
  try{raw=row&&JSON.parse(row.body);}catch{}
  return cleanLive(raw,at);
 }
 const [version,platform,lang]=about(data);
 if(action==='events'){
  await rate('events',30,60);
  if(typeof data.install!=='string'||!/^[a-f0-9]{32}$/.test(data.install)||!Array.isArray(data.events))fail(400,'잘못된 요청입니다.');
  const list=data.events.slice(0,50).filter(e=>e&&opsEvents.has(e.name)).map(e=>{
   // a phone's clock is only trusted within the last week
   const when=Number.isSafeInteger(e.at)&&e.at<=at+300&&e.at>at-7*DAY?e.at:at;
   const value=Number.isSafeInteger(e.value)?Math.max(-1,Math.min(e.value,1e9)):0;
   return q('INSERT INTO ops_events VALUES(?,?,?,?,?,?,?,?,?)',when,kst(when),data.install,e.name,value,tag(e.label,40),version,platform,lang);
  });
  if(list.length)await db.batch(list);
  return {ok:true,kept:list.length};
 }
 if(action==='error'){
  await rate('error',20,60);
  const message=String(data.message??'').slice(0,500),stack=String(data.stack??'').slice(0,4000);
  if(!message)fail(400,'잘못된 요청입니다.');
  const id=await hash(message.replace(/\d+/g,'#')+'\n'+stack.split('\n').slice(0,3).join('\n'));
  await q('INSERT INTO ops_errors VALUES(?,?,?,?,?,1,?,?) ON CONFLICT(id,version,platform) DO UPDATE SET hits=hits+1,last=excluded.last',id,version,platform,message,stack,at,at).run();
  return {ok:true};
 }
 if(action==='feedback'){
  const message=String(data.message??'').trim(),length=[...message].length;
  if(length<3||length>1000)fail(400,'3자에서 1,000자까지 쓸 수 있습니다.');
  await rate('feedback',5,600);
  const id=crypto.randomUUID().replace(/-/g,'').slice(0,8),screen=tag(data.screen,40);
  await q('INSERT INTO ops_feedback VALUES(?,?,?,?,?,?,?)',id,at,message,screen,version,platform,lang).run();
  // The letter is kept already; the Discord copy is a convenience.
  if(env.FEEDBACK_WEBHOOK)await post(env.FEEDBACK_WEBHOOK,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({username:'RAVIOK 접수함',content:`📨 **purrtectors** 의견 · ${platform} · ${version}${screen?` · ${screen}`:''}\n${message}\n\`${id}\``,allowed_mentions:{parse:[]}})}).catch(()=>null);
  return {ok:true,id};
 }
 fail(404,'지원하지 않는 요청입니다.');
}
export async function sweepOps(db,at){
 await ensureOpsSchema(db);
 await db.batch([db.prepare('DELETE FROM ops_events WHERE at<?').bind(at-KEEP.events),db.prepare('DELETE FROM ops_errors WHERE last<?').bind(at-KEEP.errors),db.prepare('DELETE FROM ops_feedback WHERE at<?').bind(at-KEEP.feedback)]);
}

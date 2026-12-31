// Isolated in-memory SQLite; no production database is used.
import {test} from 'node:test';
import assert from 'node:assert/strict';
import {DatabaseSync} from 'node:sqlite';
import {readFileSync} from 'node:fs';
import {ops,ensureOpsSchema,sweepOps,cleanLive,DAY} from '../src/ops.mjs';
import worker from '../src/worker.mjs';

const read=file=>readFileSync(new URL('../migrations/'+file,import.meta.url),'utf8');
function database(){
 const sql=new DatabaseSync(':memory:');
 sql.exec(read('0001_online.sql'));
 return {sql,prepare(source){return {bind(...args){return {
  async first(){return sql.prepare(source).get(...args)??null;},
  async all(){return {results:sql.prepare(source).all(...args)};},
  async run(){const r=sql.prepare(source).run(...args);return {meta:{changes:Number(r.changes)}};},
 };}};},async batch(list){const out=[];for(const s of list)out.push(await s.run());return out;}};
}
const fail=(status,message)=>{throw Object.assign(new Error(message),{status})};
const at=1_800_000_000,free=async()=>{};
const send=(db,action,data,env={},post)=>ops(action,data,db,env,at,fail,free,post);
const who={install:'a'.repeat(32),version:'15.18.0',platform:'android',lang:'en'};

test('runtime schema matches the migration',async()=>{
 const a=database(),b=database();await ensureOpsSchema(a);b.sql.exec(read('0004_ops.sql'));
 const shape=db=>db.sql.prepare("SELECT name,replace(replace(replace(sql,char(10),''),char(13),''),' ','') AS d FROM sqlite_master WHERE name LIKE 'ops_%' ORDER BY name").all();
 assert.equal(shape(a).length,5);assert.deepEqual(shape(a),shape(b));
});
test('only known events are kept, and a wild clock is not believed',async()=>{
 const db=database();
 const r=await send(db,'events',{...who,events:[{name:'open',at:at-60},{name:'flight_end',value:7,label:'win',at:at-60*DAY},{name:'password',label:'x'},null]});
 assert.equal(r.kept,2);
 const rows=db.sql.prepare('SELECT name,at,value,label FROM ops_events ORDER BY name').all().map(x=>({...x}));
 assert.deepEqual(rows,[{name:'flight_end',at,value:7,label:'win'},{name:'open',at:at-60,value:0,label:''}]);
 await assert.rejects(send(db,'events',{...who,install:'someone',events:[]}),{status:400});
});
test('the same error is one line that counts',async()=>{
 const db=database();
 for(const n of [1,2,3])await send(db,'error',{...who,message:`RangeError ${n}`,stack:'#0 a\n#1 b'});
 const rows=db.sql.prepare('SELECT hits FROM ops_errors').all();
 assert.equal(rows.length,1);assert.equal(rows[0].hits,3);
});
test('a letter is kept even when the copy cannot be sent',async()=>{
 const db=database();let posted=null;
 await assert.rejects(send(db,'feedback',{...who,message:'  a '}),{status:400});
 await send(db,'feedback',{...who,message:'love the cats @everyone',screen:'settings'},{FEEDBACK_WEBHOOK:'https://hook.test'},async(_,o)=>{posted=JSON.parse(o.body);throw new Error('down');});
 assert.equal(db.sql.prepare('SELECT message FROM ops_feedback').get().message,'love the cats @everyone');
 assert.deepEqual(posted.allowed_mentions,{parse:[]});
});
test('a slip in the live document cannot lock anyone out',async()=>{
 const word={ko:'점검',en:'Repairs'},iso=s=>new Date(s*1000).toISOString();
 const closed=(from,to)=>cleanLive({maintenance:{...word,from,to}},at).maintenance;
 assert.ok(closed(iso(at-60),iso(at+3600)));
 assert.equal(closed(iso(at-60),iso(at+2*DAY)),null);
 assert.equal(closed(iso(at-60).slice(0,-1),iso(at+60)),null);
 assert.equal(closed(iso(at-120),iso(at-60)),null);
 assert.equal(cleanLive({notice:{id:'a',ko:'안녕'}},at).notice,null);
 assert.deepEqual(cleanLive({ads:{life:99,runBonus:2,gold:5}},at).ads,{runBonus:2});
 const db=database();assert.equal((await send(db,'live',{})).minBuild,0);
 db.sql.prepare('INSERT INTO ops_live VALUES(1,?,1)').run('{broken');
 assert.equal((await send(db,'live',{})).notice,null);
});
test('old rows are swept',async()=>{
 const db=database();await send(db,'events',{...who,events:[{name:'open'}]});
 await sweepOps(db,at+179*DAY);assert.equal(db.sql.prepare('SELECT COUNT(*) AS n FROM ops_events').get().n,1);
 await sweepOps(db,at+181*DAY);assert.equal(db.sql.prepare('SELECT COUNT(*) AS n FROM ops_events').get().n,0);
});
test('a guest may read the table but not write to it',async()=>{
 const DB=database();
 const call=(path,data)=>worker.fetch(new Request('https://x.test/api/'+path,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(data)}),{DB});
 const board=await call('contest/board',{kind:'hours'});
 assert.equal(board.status,200);assert.equal((await board.json()).place,0);
 assert.equal((await call('contest/submit',{kind:'hours'})).status,401);
 assert.equal((await call('ops/live',{})).status,200);
});

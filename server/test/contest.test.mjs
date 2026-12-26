// Isolated in-memory SQLite; no production database is used.
import {test} from 'node:test';
import assert from 'node:assert/strict';
import {DatabaseSync} from 'node:sqlite';
import {readFileSync} from 'node:fs';
import {contest,ensureContestSchema,sweepContests} from '../src/contest.mjs';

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
const week='2026-12-21';
function player(db,id,disabled=0){
 db.sql.prepare('INSERT INTO accounts(id,username,nickname,salt,verifier,recovery,created,updated,disabled) VALUES(?,?,?,?,?,?,1,1,?)').run(id,id,`cat ${id}`,'s','v','r',disabled);
 let at=100;
 return {id,
  send:(score,seconds=600,more={})=>contest('submit',{kind:'hours',round:week,score,seconds,hull:1,...more},{id},db,week,more.at??at++,fail),
  board:(kind='hours',round=week)=>contest('board',{kind},{id},db,round,at,fail)};
}
test('runtime schema matches the migration and survives it',async()=>{
 const a=database(),b=database();
 await Promise.all([ensureContestSchema(a),ensureContestSchema(a)]);
 b.sql.exec(read('0003_contest.sql'));a.sql.exec(read('0003_contest.sql'));
 const shape=db=>db.sql.prepare("SELECT name,replace(replace(replace(sql,char(10),''),char(13),''),' ','') AS d FROM sqlite_master WHERE name LIKE 'contest_%' ORDER BY name").all();
 assert.equal(shape(a).length,2);assert.deepEqual(shape(a),shape(b));
});
test('only the best flight of the week counts, first come first placed',async()=>{
 const db=database(),a=player(db,'a'),b=player(db,'b'),c=player(db,'c');
 assert.deepEqual(await a.board(),{round:week,top:[],count:0,place:0,score:0});
 await a.send(12,600,{at:1});await b.send(12,600,{at:2});
 let r=await c.send(30,600,{at:3});
 assert.deepEqual(r.top.map(x=>[x.name,x.score,x.me]),[['cat c',30,true],['cat a',12,false],['cat b',12,false]]);
 assert.equal(r.place,1);assert.equal(r.count,3);
 assert.equal((await b.board()).place,3);
 r=await a.send(5);assert.equal(r.score,12);assert.equal(r.place,2);
 // the other table and the next week start empty
 assert.equal((await a.board('giant')).count,0);
 assert.equal((await a.board('hours','2026-12-28')).count,0);
 // a deleted account leaves the table
 db.sql.exec("DELETE FROM accounts WHERE id='c'");
 assert.equal((await a.board()).place,1);
});
test('the table shows ten, a closed account never',async()=>{
 const db=database(),all=[];
 for(let i=0;i<13;i++){all.push(player(db,`p${i}`));await all[i].send(20+i);}
 const r=await all[0].board();
 assert.equal(r.top.length,10);assert.equal(r.place,13);assert.equal(r.count,13);
 db.sql.exec("UPDATE accounts SET disabled=1 WHERE id='p12'");
 assert.equal((await all[0].board()).top[0].name,'cat p11');
});
test('nonsense and last week are refused',async()=>{
 const db=database(),a=player(db,'a');
 for(const [score,seconds,more] of [[0],[-1],[1.5],['9'],[400,60],[10,99999],[10,600,{hull:-1}],[10,600,{hull:'x'}]])
  await assert.rejects(a.send(score,seconds,more),e=>e.status===400);
 await assert.rejects(a.send(10,600,{round:'2026-12-14'}),e=>e.status===409);
 await assert.rejects(a.send(10,600,{kind:'toString'}),e=>e.status===400);
 await assert.rejects(contest('drop',{kind:'hours'},{id:'a'},db,week,1,fail),e=>e.status===404);
 assert.equal((await a.board()).count,0);
 await a.send(1_000_000,120,{kind:'giant'});
 assert.equal((await a.board('giant')).score,1_000_000);
});
test('old rounds are swept',async()=>{
 const db=database(),a=player(db,'a');
 await a.send(10,600,{at:100});await sweepContests(db,100+29*86400);
 assert.equal((await a.board()).count,0);
});

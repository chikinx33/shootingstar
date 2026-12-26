// Rankings of 새벽 세 시 ('hours', one a week) and 거대 보스 소동 ('giant',
// one a weekend). The flights are simulated on the device: the bounds below
// keep nonsense out, they do not prove a score. That is why a place in the
// table never pays anything.
// Keep equivalent to migrations/0003_contest.sql (schema parity is tested).
export const contestStatements = [
 `CREATE TABLE IF NOT EXISTS contest_scores (
 kind TEXT NOT NULL, round TEXT NOT NULL,
 account TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
 score INTEGER NOT NULL, seconds INTEGER NOT NULL, hull INTEGER NOT NULL,
 at INTEGER NOT NULL, PRIMARY KEY(kind,round,account))`,
 'CREATE INDEX IF NOT EXISTS contest_order ON contest_scores(kind,round,score DESC,at)',
];
const KEPT=28*86400;
export const contestKinds={
 // score: the wave that was reached; two waves are never closer than 1.5 s
 hours:{max:9999,seconds:4*3600,fits:(score,seconds)=>score<=2+seconds/1.5},
 // score: damage dealt within the time the giant stays
 giant:{max:2_000_000_000,seconds:600,fits:(_score,seconds)=>seconds>=1},
};
const pending=new WeakMap();
export function ensureContestSchema(db){
 let result=pending.get(db);
 if(!result){
  result=(async()=>{
   const row=await db.prepare("SELECT COUNT(*) AS n FROM sqlite_master WHERE name IN ('contest_scores','contest_order')").bind().first();
   if(row.n!==2)await db.batch(contestStatements.map(sql=>db.prepare(sql).bind()));
  })();
  pending.set(db,result);
  result.catch(()=>pending.delete(db));
 }
 return result;
}
const whole=(v,max)=>Number.isSafeInteger(v)&&v>=0&&v<=max;
const ahead='(score>? OR (score=? AND (at<? OR (at=? AND account<?))))';

/// `week` is the Monday (Korean time) both sides name a round by.
export async function contest(action,data,account,db,week,at,fail){
 const rule=Object.hasOwn(contestKinds,data.kind)?contestKinds[data.kind]:fail(400,'지원하지 않는 순위표입니다.');
 await ensureContestSchema(db);
 const q=(sql,...args)=>db.prepare(sql).bind(...args);
 if(action==='submit'){
  if(data.round!==week)fail(409,'지난 순위표입니다.');
  if(!whole(data.score,rule.max)||data.score<1||!whole(data.seconds,rule.seconds)||!whole(data.hull,9)||!rule.fits(data.score,data.seconds))fail(400,'기록이 올바르지 않습니다.');
  await q('INSERT INTO contest_scores VALUES(?,?,?,?,?,?,?) ON CONFLICT(kind,round,account) DO UPDATE SET score=excluded.score,seconds=excluded.seconds,hull=excluded.hull,at=excluded.at WHERE excluded.score>contest_scores.score',data.kind,week,account.id,data.score,data.seconds,data.hull,at).run();
 }else if(action!=='board')fail(404,'지원하지 않는 요청입니다.');
 const top=(await q('SELECT a.nickname AS name,c.score,c.hull,c.account=? AS me FROM contest_scores c JOIN accounts a ON a.id=c.account WHERE kind=? AND round=? AND a.disabled=0 ORDER BY score DESC,at,account LIMIT 10',account.id,data.kind,week).all()).results;
 const mine=await q('SELECT score,at FROM contest_scores WHERE kind=? AND round=? AND account=?',data.kind,week,account.id).first();
 const count=(await q('SELECT COUNT(*) AS n FROM contest_scores WHERE kind=? AND round=?',data.kind,week).first()).n;
 const place=mine?1+(await q(`SELECT COUNT(*) AS n FROM contest_scores WHERE kind=? AND round=? AND ${ahead}`,data.kind,week,mine.score,mine.score,mine.at,mine.at,account.id).first()).n:0;
 return {round:week,top:top.map(r=>({...r,me:!!r.me})),count,place,score:mine?.score??0};
}
export async function sweepContests(db,at){
 await ensureContestSchema(db);
 await db.prepare('DELETE FROM contest_scores WHERE at<?').bind(at-KEPT).run();
}

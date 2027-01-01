import test from 'node:test';
import assert from 'node:assert/strict';
import {X509Certificate,createHash,sign} from 'node:crypto';
import {execFileSync} from 'node:child_process';
import {mkdtempSync,writeFileSync,readFileSync,rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {readAppleTransaction,verifyShopPurchase,shopState,shopOpenFor,SHOP_BUILD,APPLE_ROOT} from '../src/shop.mjs';

// A chain shaped like Apple's (same marker extensions), made fresh every run.
const dir=mkdtempSync(join(tmpdir(),'purr-apple-'));
const ssl=(...args)=>execFileSync('openssl',args,{cwd:dir,stdio:['ignore','pipe','pipe']});
const chain=(name,{leafOid='1.2.840.113635.100.6.11.1'}={})=>{
 const key=n=>ssl('ecparam','-name','prime256v1','-genkey','-noout','-out',`${name}-${n}.key`);
 ['root','mid','leaf'].forEach(key);
 ssl('req','-x509','-new','-key',`${name}-root.key`,'-subj','/CN=Test Root','-days','30','-out',`${name}-root.pem`);
 const issue=(n,by,ext)=>{
  writeFileSync(join(dir,`${name}-${n}.ext`),ext);
  ssl('req','-new','-key',`${name}-${n}.key`,'-subj',`/CN=Test ${n}`,'-out',`${name}-${n}.csr`);
  ssl('x509','-req','-in',`${name}-${n}.csr`,'-CA',`${name}-${by}.pem`,'-CAkey',`${name}-${by}.key`,'-set_serial','7','-days','30','-extfile',`${name}-${n}.ext`,'-out',`${name}-${n}.pem`);
 };
 issue('mid','root','basicConstraints=critical,CA:TRUE\n1.2.840.113635.100.6.2.1=DER:0500\n');
 issue('leaf','mid',`basicConstraints=CA:FALSE\n${leafOid}=DER:0500\n`);
 const certs=['leaf','mid','root'].map(n=>new X509Certificate(readFileSync(join(dir,`${name}-${n}.pem`))));
 return {x5c:certs.map(c=>c.raw.toString('base64')),key:readFileSync(join(dir,`${name}-leaf.key`)),root:createHash('sha256').update(certs[2].raw).digest('hex')};
};
const good=chain('good'),other=chain('other'),plain=chain('plain',{leafOid:'1.2.3.4'});
rmSync(dir,{recursive:true,force:true});
const enc=v=>Buffer.from(JSON.stringify(v)).toString('base64url');
const jws=(payload,{x5c=good.x5c,key=good.key,alg='ES256'}={})=>{
 const body=enc({alg,x5c})+'.'+enc({bundleId:'com.raviok.purrtectors',productId:'purr_growth_fund',environment:'Production',quantity:1,transactionId:'2',originalTransactionId:'1',signedDate:Date.now(),...payload});
 return body+'.'+sign('sha256',Buffer.from(body),{key,dsaEncoding:'ieee-p1363'}).toString('base64url');
};
const env={APPLE_SHOP_ENABLED:'true'};
const ask=(token,productId='purr_growth_fund',root=good.root)=>verifyShopPurchase(env,{store:'apple',productId,token},{apple:{root}});

test('a purchase signed under the pinned root is accepted',async()=>{
 assert.deepEqual(await ask(jws()),{state:'purchased'});
 assert.deepEqual(await ask(jws({environment:'Sandbox'})),{state:'purchased'});
 assert.deepEqual(await ask(jws({revocationDate:Date.now()})),{state:'revoked'});
});

test('anything else about the purchase is refused',async()=>{
 for(const wrong of [{bundleId:'com.other.app'},{productId:'purr_starter_pack'},{environment:'Xcode'},{quantity:5},{signedDate:Date.now()+3600000},{signedDate:Date.now()-90*86400000},{signedDate:null}])assert.deepEqual(await ask(jws(wrong)),{state:'invalid'},JSON.stringify(wrong));
});

test('a forged chain or signature is refused',async()=>{
 assert.equal(readAppleTransaction(jws()),null,'our test root is not Apple');
 assert.match(APPLE_ROOT,/^[0-9a-f]{64}$/);
 const bad=[
  jws({},other),jws({},{key:other.key}),jws({},{x5c:[...other.x5c.slice(0,1),...good.x5c.slice(1)],key:other.key}),
  jws({},{x5c:[other.x5c[0],other.x5c[1],good.x5c[2]],key:other.key}),jws({},{alg:'none'}),jws({},{x5c:good.x5c.slice(0,2)}),jws()+'.x','a.b.c'+'x'.repeat(200)];
 for(const token of bad)assert.deepEqual(await ask(token),{state:'invalid'});
 const [h,,s]=jws().split('.');
 assert.deepEqual(await ask([h,enc({bundleId:'com.raviok.purrtectors',productId:'purr_growth_fund',environment:'Production',signedDate:Date.now()}),s].join('.')),{state:'invalid'},'changed after signing');
 assert.deepEqual(await ask(jws({},plain),undefined,plain.root),{state:'invalid'},'a certificate not meant for receipts');
});

test('both stores stay shut until switched on',async()=>{
 assert.deepEqual(shopState({}),{google:false,apple:false});
 assert.deepEqual(shopState(env),{google:false,apple:true});
 // apps that still gave random boxes for money say no build, or an older one
 for(const build of [undefined,null,'x',SHOP_BUILD-1])assert.deepEqual(shopOpenFor(env,build),{google:false,apple:false});
 assert.deepEqual(shopOpenFor(env,SHOP_BUILD),{google:false,apple:true});
 await assert.rejects(verifyShopPurchase({},{store:'apple',productId:'purr_growth_fund',token:jws()}),e=>e.status===503);
 await assert.rejects(verifyShopPurchase(env,{store:'apple',productId:'gems',token:jws()}),e=>e.status===400);
});

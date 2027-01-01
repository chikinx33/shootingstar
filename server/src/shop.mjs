// Account-free receipt check (v12.13.0, App Store since v15.19.0). The app keeps
// the ledger in its save and asks only "is this receipt real?"; nothing is stored.
import {X509Certificate,createHash,verify} from 'node:crypto';
import {playAccessToken,CommerceError} from './commerce.mjs';

export const SHOP_PACKAGE='com.raviok.purrtectors';
export const SHOP_PRODUCTS=new Set(['purr_starter_pack','purr_growth_fund','purr_monthly_snacks','purr_ad_pass_30d','purr_supporter_frame']);
const fail=(status,message)=>{throw new CommerceError(status,message);};

// The store switches: a shop that is off here is not laid out in the app.
export const appleShopEnabled=env=>env.APPLE_SHOP_ENABLED==='true';
// Apps before this build gave random boxes for money: the shop stays shut in them.
export const SHOP_BUILD=178;
export const shopOpenFor=(env,build)=>Number(build)>=SHOP_BUILD?shopState(env):{google:false,apple:false};
export const shopState=env=>({google:shopEnabled(env),apple:appleShopEnabled(env)});
export const shopEnabled=env=>env.SHOP_ENABLED==='true'&&env.PLAY_PACKAGE===SHOP_PACKAGE&&!!env.PLAY_SERVICE_ACCOUNT;

// Apple Root CA - G3 (https://www.apple.com/certificateauthority/), SHA-256.
export const APPLE_ROOT='63343abfb89a6a03ebb57e9b3f5fa7be7c4f5c756f3017b3a8c488c3653e9179';
// Marker extensions: 1.2.840.113635.100.6.11.1 (receipt signing leaf) and
// 1.2.840.113635.100.6.2.1 (Apple WWDR intermediate), DER encoded.
const LEAF_OID=Buffer.from('060a2a864886f76364060b01','hex'),WWDR_OID=Buffer.from('060a2a864886f76364060201','hex');
const part=value=>JSON.parse(Buffer.from(value,'base64url').toString('utf8'));

// StoreKit 2 hands the app a JWS signed by Apple, so no key of ours is needed:
// the certificate chain must end at Apple's root and the leaf must have signed it.
export function readAppleTransaction(jws,{root=APPLE_ROOT,now=Date.now()}={}){
 try{
  const [head,body,signature,extra]=jws.split('.');
  const header=part(head);
  if(extra!==undefined||header.alg!=='ES256'||!Array.isArray(header.x5c)||header.x5c.length!==3)return null;
  const [leaf,middle,top]=header.x5c.map(c=>new X509Certificate(Buffer.from(c,'base64')));
  if(createHash('sha256').update(top.raw).digest('hex')!==root)return null;
  if(!leaf.raw.includes(LEAF_OID)||!middle.raw.includes(WWDR_OID)||!middle.ca)return null;
  if(!middle.verify(top.publicKey)||!leaf.verify(middle.publicKey))return null;
  const payload=part(body),at=Number(payload.signedDate);
  // Judged at the signing time, which can not be later than now.
  if(!Number.isFinite(at)||at>now+300000)return null;
  for(const c of [leaf,middle,top])if(at<Date.parse(c.validFrom)||at>Date.parse(c.validTo))return null;
  // As PEM: the Workers runtime takes no KeyObject inside these options.
  if(!verify('sha256',Buffer.from(head+'.'+body),{key:leaf.publicKey.export({type:'spki',format:'pem'}),dsaEncoding:'ieee-p1363'},Buffer.from(signature,'base64url')))return null;
  return payload;
 }catch{return null;}
}

function verifyApplePurchase(env,productId,token,options){
 if(!appleShopEnabled(env))fail(503,'구매 확인을 준비하고 있습니다. 결제되었다면 나중에 자동으로 지급됩니다.');
 const t=readAppleTransaction(token,options);
 // Sandbox is what TestFlight and App Review buy with.
 if(!t||t.bundleId!==SHOP_PACKAGE||t.productId!==productId||!['Production','Sandbox'].includes(t.environment)||(t.quantity??1)!==1)return {state:'invalid'};
 return {state:t.revocationDate?'revoked':'purchased'};
}

export async function verifyShopPurchase(env,data,{fetcher=fetch,clock,apple}={}){
 if(data?.store==='apple'){
  const {productId,token}=data;
  if(!SHOP_PRODUCTS.has(productId)||typeof token!=='string'||token.length<100||token.length>20000)fail(400,'구매 정보를 다시 확인하세요.');
  return verifyApplePurchase(env,productId,token,apple);
 }
 if(!shopEnabled(env))fail(503,'구매 확인을 준비하고 있습니다. 결제되었다면 나중에 자동으로 지급됩니다.');
 const {productId,token}=data||{};
 if(!SHOP_PRODUCTS.has(productId)||typeof token!=='string'||token.length<10||token.length>4096)fail(400,'구매 정보를 다시 확인하세요.');
 const url=`https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${SHOP_PACKAGE}/purchases/products/${encodeURIComponent(productId)}/tokens/${encodeURIComponent(token)}`;
 const response=await fetcher(url,{headers:{Authorization:`Bearer ${await playAccessToken(env,fetcher,clock)}`},signal:AbortSignal.timeout(8000)});
 if(response.status===404||response.status===410||response.status===400)return {state:'invalid'};
 if(!response.ok)fail(502,'구매 확인에 실패했습니다. 다음 실행 때 다시 확인합니다.');
 const purchase=await response.json();
 if(purchase.productId&&purchase.productId!==productId)return {state:'invalid'};
 const state=['purchased','revoked','pending'][purchase.purchaseState]??'invalid';
 return {state,consumed:purchase.consumptionState===1,acknowledged:purchase.acknowledgementState===1};
}

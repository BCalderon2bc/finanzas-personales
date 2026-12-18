import {test} from 'node:test';
import assert from 'node:assert/strict';
import {createHandler,allowedEndpoint,payloadFor,upwardMoney} from '../supabase/functions/web-push-dispatch/core.mjs';
const owner='11111111-1111-4111-8111-111111111111';
const config={origin:'https://mi-billete.pages.dev',publicKey:'public',privateKey:'private',subject:'mailto:test@example.com',cronSecret:'s'.repeat(43)};
const job={user_id:owner,kind:'digest',hide_amounts:true,tag:'digest:2026-12-17',subscription:{endpoint:'https://fcm.googleapis.com/fcm/send/test'},reminders:[{title:'Private debt',amount:5.123456,currency:'USD'}]};
const req=(body={},headers={})=>new Request('https://example.com/dispatch',{method:'POST',headers:{'content-type':'application/json',...headers},body:JSON.stringify(body)});
function fixture({sendError,customJob=job}={}){
 const calls=[],sent=[];
 const rpc=async(name,args)=>{calls.push({name,args});if(name.includes('claim'))return[{id:'job',lease:'lease'}];if(name.includes('validate'))return customJob;};
 return{calls,sent,handler:createHandler({config,rpc,identify:async token=>token==='Bearer valid'?owner:null,send:async(...args)=>{sent.push(args);if(sendError)throw sendError;}})};
}
test('Only configured origin and authorized cron/user can dispatch',async()=>{
 const f=fixture();
 assert.equal((await f.handler(req())).status,401);
 assert.equal((await f.handler(req({test:true},{Authorization:'Bearer bad'}))).status,401);
 assert.equal((await f.handler(req({}, {origin:'https://evil.example','x-web-push-secret':config.cronSecret}))).status,403);
 assert.equal(f.calls.length,0);
 const r=await f.handler(new Request('https://example.com',{method:'OPTIONS',headers:{origin:config.origin}}));
 assert.equal(r.status,204);assert.equal(r.headers.get('Access-Control-Allow-Origin'),config.origin);
});
test('User test validates JWT and scopes claim to that user',async()=>{
 const f=fixture();const r=await f.handler(req({test:true},{Authorization:'Bearer valid',Origin:config.origin}));
 assert.equal(r.status,200);assert.equal(f.calls[0].args.p_test_user,owner);
 assert.equal(f.sent.length,1);assert.equal(f.sent[0][2].TTL,3600);
});
test('Privacy default contains neither titles nor amounts',()=>{
 const p=payloadFor(job);assert.ok(!p.body.includes('Private'));assert.ok(!p.body.includes('5.'));
 assert.equal(p.owner_id,owner);assert.equal(payloadFor({...job,hide_amounts:false}).body,'Private debt · $5.13');
});
test('Money always rounds magnitude up to two decimals',()=>{
 assert.equal(upwardMoney('106.501','NIO'),'C$106.51');
 assert.equal(upwardMoney('5.120000','USD'),'$5.12');
 assert.equal(upwardMoney('-0.000001','USD'),'-$0.01');
 assert.equal(upwardMoney('999999999.999999','USD'),'$1000000000.00');
});
test('Paid/cancelled reminders are not sent',async()=>{
 const f=fixture({customJob:null});await f.handler(req({}, {'x-web-push-secret':config.cronSecret}));assert.equal(f.sent.length,0);
});
test('Endpoint restrictions prevent arbitrary outbound destinations',async()=>{
 for(const url of ['http://fcm.googleapis.com/x','https://fcm.googleapis.com.evil.com/x','https://localhost/x','https://user@fcm.googleapis.com/x','https://push.apple.com:8443/x'])assert.equal(allowedEndpoint(url),false);
 for(const url of ['https://fcm.googleapis.com/x','https://updates.push.services.mozilla.com/x','https://web.push.apple.com/x','https://wns2.notify.windows.com/x'])assert.equal(allowedEndpoint(url),true);
 const f=fixture({customJob:{...job,subscription:{endpoint:'https://localhost/private'}}});await f.handler(req({}, {'x-web-push-secret':config.cronSecret}));assert.equal(f.sent.length,0);assert.equal(f.calls.at(-1).args.p_result,'invalid_token');
});
test('Provider errors distinguish expired subscriptions, retries and configuration failures',async()=>{
 for(const [code,result]of [[410,'invalid_token'],[404,'invalid_token'],[429,'retry'],[503,'retry'],[403,'failed'],[0,'retry']]){
 const f=fixture({sendError:{statusCode:code}});await f.handler(req({}, {'x-web-push-secret':config.cronSecret}));assert.equal(f.calls.at(-1).args.p_result,result);
 }
});

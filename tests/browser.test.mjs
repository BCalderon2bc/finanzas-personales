import {test} from 'node:test';
import assert from 'node:assert/strict';
import vm from 'node:vm';
import fs from 'node:fs';
const source=fs.readFileSync(new URL('../web/push-client.js',import.meta.url),'utf8');
const owner='11111111-1111-4111-8111-111111111111';
function browser({cold=false,rootWorker=false}={}) {
 const stored=new Map();let permissionRequests=0,unsubscribed=0,binding;
 const subscription={toJSON:()=>({endpoint:'https://fcm.googleapis.com/test',keys:{p256dh:'key',auth:'auth'}}),unsubscribe:async()=>{unsubscribed++;return true;}};
 const registration={scope:rootWorker?'https://mi-billete.pages.dev/':'https://mi-billete.pages.dev/push-scope/',active:{postMessage:(message,ports)=>{binding=message;ports[0].reply();}},pushManager:{getSubscription:async()=>subscription},getNotifications:async()=>[]};
 class Channel{constructor(){const port1={};this.port1=port1;this.port2={reply:()=>port1.onmessage?.()};}}
 const window={PushManager:{},Notification:{},MI_BILLETE_VAPID_PUBLIC_KEY:'B'.repeat(87)};
 const context={window,isSecureContext:true,navigator:{serviceWorker:{addEventListener:()=>{},getRegistration:async()=>registration,register:async()=>registration}},
 document:{baseURI:'https://mi-billete.pages.dev/'},URL,Uint8Array,atob,crypto:{randomUUID:()=>owner},MessageChannel:Channel,setTimeout,clearTimeout,
 localStorage:{getItem:key=>stored.get(key),setItem:(key,value)=>stored.set(key,value)},
 Notification:{permission:'default',requestPermission:async()=>{permissionRequests++;return 'granted';}},
 location:{href:`https://mi-billete.pages.dev/${cold?'?push_kind=digest&push_owner='+owner:''}`},history:{state:null,replaceState:()=>{}}};
 vm.runInNewContext(source,context);
 return{api:window.miBilletePush,call:async(method,args={})=>JSON.parse(await window.miBilletePush.call(method,JSON.stringify(args))),
 counts:()=>({permissionRequests,unsubscribed,binding})};
}
test('No permission prompt on loading; cold notification tap remains pending until listener attaches',async()=>{
 const b=browser({cold:true});assert.equal(b.counts().permissionRequests,0);
 let received;b.api.setTapCallback(text=>received=JSON.parse(text));assert.equal(received.owner_id,owner);assert.equal(received.kind,'digest');
});
test('Permission only requested on activation; ownership binds after server registration; detach clears owner',async()=>{
 const b=browser();await b.call('status');assert.equal(b.counts().permissionRequests,0);
 const activation=await b.call('enable');assert.equal(activation.id,owner);
 assert.equal(b.counts().binding.enabled,false);await b.call('bind',{owner});
 assert.equal((await b.call('status')).owner,owner);assert.equal(b.counts().binding.enabled,true);
 await b.call('detach');assert.equal((await b.call('status')).owner,null);assert.equal(b.counts().unsubscribed,1);assert.equal(b.counts().binding.enabled,false);
});
test('An existing Flutter root worker is not mistaken for the isolated push worker',async()=>{
 const b=browser({rootWorker:true});const status=await b.call('status');assert.equal(status.enabled,false);
 await b.call('detach');assert.equal(b.counts().unsubscribed,0);
});

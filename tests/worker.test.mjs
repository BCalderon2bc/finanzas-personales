import {test} from 'node:test';
import assert from 'node:assert/strict';
import vm from 'node:vm';
import fs from 'node:fs';
const source=fs.readFileSync(new URL('../web/push-service-worker.js',import.meta.url),'utf8');
const owner='11111111-1111-4111-8111-111111111111';
function worker(binding) {
 const listeners={},shown=[],opened=[],posted=[];
 const self={location:{href:'https://mi-billete.pages.dev/push-service-worker.js'},addEventListener:(name,fn)=>listeners[name]=fn,
 registration:{showNotification:async(title,options)=>shown.push({title,...options})},clients:{matchAll:async()=>[],openWindow:async url=>opened.push(url)}};
 const context=vm.createContext({self,URL,binding});
 vm.runInContext(source,context);
 vm.runInContext('ownerSession = async (value) => { if (value !== undefined) binding = value; return binding; };',context);
 const dispatch=async(name,event)=>{let result;listeners[name]({...event,waitUntil:promise=>result=promise});await result;};
 return{dispatch,shown,opened,posted};
}
test('Matching browser session receives content and routes only to own app',async()=>{
 const w=worker({owner,enabled:true});
 await w.dispatch('push',{data:{json:()=>({owner_id:owner,kind:'digest',body:'2 pendientes',tag:'daily'})}});
 assert.equal(w.shown[0].body,'2 pendientes');
 await w.dispatch('notificationclick',{notification:{data:w.shown[0].data,close(){}}});
 const url=new URL(w.opened[0]);assert.equal(url.origin,'https://mi-billete.pages.dev');assert.equal(url.searchParams.get('push_owner'),owner);
});
test('Old-account delivery hides private content and cannot navigate into it',async()=>{
 const w=worker({owner:'22222222-2222-4222-8222-222222222222',enabled:true});
 await w.dispatch('push',{data:{json:()=>({owner_id:owner,kind:'digest',body:'Private borrower $500'})}});
 assert.ok(!w.shown[0].body.includes('Private'));assert.equal(w.shown[0].data,null);
 await w.dispatch('notificationclick',{notification:{data:{owner_id:owner,kind:'digest'},close(){}}});assert.equal(w.opened.length,0);
});

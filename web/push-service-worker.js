const base = new URL('./', self.location.href);
const database = () => new Promise((resolve,reject) => {
  const request=indexedDB.open('mi-billete-push-binding',1);
  request.onupgradeneeded=()=>request.result.createObjectStore('session');
  request.onsuccess=()=>resolve(request.result);request.onerror=()=>reject(request.error);
});
async function ownerSession(value) {
  const db=await database();
  try {return await new Promise((resolve,reject)=>{
    const transaction=db.transaction('session',value===undefined?'readonly':'readwrite');
    const store=transaction.objectStore('session');
    const request=value===undefined?store.get('current'):store.put(value,'current');
    let result;request.onsuccess=()=>{result=request.result;};
    transaction.oncomplete=()=>resolve(result);transaction.onerror=()=>reject(transaction.error);
  });}finally{db.close();}
}
self.addEventListener('install',event=>event.waitUntil(self.skipWaiting()));
self.addEventListener('message',event=>{
  if(event.data?.type!=='mi-billete-push-owner')return;
  const url=event.source?.url;
  if(!url || new URL(url).origin!==base.origin || !url.startsWith(base.href))return;
  event.waitUntil(ownerSession({owner:event.data.owner,enabled:event.data.enabled===true}).then(()=>event.ports[0]?.postMessage({ok:true})));
});
self.addEventListener('push',event=>event.waitUntil((async()=>{
  let payload;try{payload=event.data?.json();}catch{return;}
  const binding=await ownerSession();
  const allowed=binding?.enabled && binding.owner===payload?.owner_id;
  // Un aviso de otra sesión nunca expone nombres, saldos ni rutas privadas.
  await self.registration.showNotification(allowed?String(payload.title||'Mi Billete').slice(0,100):'Mi Billete',{
    body:allowed?String(payload.body||'Tienes recordatorios pendientes.'):'Hay un aviso de una sesión anterior.',
    tag:allowed?String(payload.tag||'reminders'):'session-changed',
    icon:new URL('icons/Icon-192.png',base).href,
    data:allowed?{owner_id:payload.owner_id,kind:payload.kind==='test'?'test':'digest'}:null,
  });
})()));
self.addEventListener('notificationclick',event=>{
 event.notification.close();
 event.waitUntil((async()=>{
  const payload=event.notification.data;
  if(!payload)return;
  const binding=await ownerSession();if(!binding?.enabled||binding.owner!==payload.owner_id)return;
  const windows=await self.clients.matchAll({type:'window',includeUncontrolled:true});
  const window=windows.find(w=>w.url.startsWith(base.href));
  if(window){window.postMessage({type:'mi-billete-push-open',payload});await window.focus();}
  else {const url=new URL(base);url.searchParams.set('push_kind',payload.kind);url.searchParams.set('push_owner',payload.owner_id);await self.clients.openWindow(url.href);}
 })());
});

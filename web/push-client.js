/* Web Push aislado del service worker de Flutter. Sin datos financieros en localStorage. */
(() => {
  let callback = null;
  let pending = null;
  let workerUpdated = false;
  const key = 'mi-billete-web-push-v1';
  const base = new URL('.', document.baseURI);
  const scope = new URL('push-scope/', base).href;
  const supported = () => isSecureContext && 'serviceWorker' in navigator && 'PushManager' in window && 'Notification' in window;
  const read = () => { try { return JSON.parse(localStorage.getItem(key) || '{}'); } catch { return {}; } };
  const write = (v) => localStorage.setItem(key, JSON.stringify(v));
  const reg = async () => { const r = await navigator.serviceWorker.getRegistration(scope); return r?.scope === scope ? r : null; };
  const sendOwner = async (registration, owner, enabled) => {
    if (!registration) return;
    const worker = registration.active || registration.waiting || registration.installing;
    if (!worker) throw new Error('El receptor de notificaciones todavía no está activo. Reintenta.');
    await new Promise((resolve, reject) => {
      const channel = new MessageChannel();
      const timer = setTimeout(() => reject(new Error('No se pudo actualizar la sesión de notificaciones.')), 8000);
      channel.port1.onmessage = () => { clearTimeout(timer); resolve(); };
      worker.postMessage({ type:'mi-billete-push-owner', owner, enabled }, [channel.port2]);
    });
  };
  const deliver = (payload) => {
    if (!payload || !['digest','test'].includes(payload.kind) || !/^[a-f0-9-]{36}$/.test(payload.owner_id || '')) return;
    pending = payload;
    if (callback) { callback(JSON.stringify(pending)); pending = null; }
  };
  navigator.serviceWorker?.addEventListener('message', (event) => {
    if (event.data?.type === 'mi-billete-push-open') deliver(event.data.payload);
  });
  const params = new URL(location.href).searchParams;
  if (params.has('push_kind')) {
    deliver({ kind:params.get('push_kind'), owner_id:params.get('push_owner') });
    const clean = new URL(location.href);
    clean.searchParams.delete('push_kind'); clean.searchParams.delete('push_owner');
    history.replaceState(history.state, '', clean);
  }
  window.miBilletePush = {
    setTapCallback(fn) { callback = fn; if (pending) { callback(JSON.stringify(pending)); pending = null; } },
    async call(method, text) {
      const args = JSON.parse(text || '{}');
      const state = read();
      try {
        if (method === 'status') {
          const registration = supported() ? await reg() : null;
          const subscription = registration ? await registration.pushManager.getSubscription() : null;
          return JSON.stringify({ supported:supported(), configured:!!window.MI_BILLETE_VAPID_PUBLIC_KEY,
            permission:supported()?Notification.permission:'unsupported', enabled:!!state.enabled && !!subscription,
            owner:state.owner || null, id:state.id || null });
        }
        if (!supported()) throw new Error('Este navegador no admite Web Push. Usa HTTPS y un navegador compatible.');
        if (method === 'refresh_worker') {
          if (!workerUpdated) { workerUpdated = true; const registration = await reg(); if (registration) await registration.update(); }
          return '{}';
        }
        if (method === 'enable') {
          const publicKey = window.MI_BILLETE_VAPID_PUBLIC_KEY;
          if (!publicKey) throw new Error('Falta configurar la clave pública Web Push en el sitio.');
          // Se pide permiso inmediatamente desde la acción del usuario, antes de cualquier consulta.
          const permission = await Notification.requestPermission();
          if (permission !== 'granted') throw new Error('Las notificaciones no están permitidas. Puedes habilitarlas en los permisos del sitio.');
          const registration = await navigator.serviceWorker.register(new URL('push-service-worker.js', base), { scope });
          if (!registration.active) await new Promise((resolve,reject) => {
            const w = registration.installing || registration.waiting;
            if (!w) { reject(new Error('Receptor no disponible.')); return; }
            const timer = setTimeout(() => reject(new Error('La instalación tardó demasiado. Reintenta.')),10000);
            const check = () => { if (w.state === 'activated') { clearTimeout(timer);resolve(); } };
            w.addEventListener('statechange', check); check();
          });
          let subscription = await registration.pushManager.getSubscription();
          if (!subscription) {
            const padded = publicKey.replace(/-/g,'+').replace(/_/g,'/').padEnd(Math.ceil(publicKey.length/4)*4,'=');
            const bytes = Uint8Array.from(atob(padded), c => c.charCodeAt(0));
            subscription = await registration.pushManager.subscribe({userVisibleOnly:true,applicationServerKey:bytes});
          }
          const id = state.id || crypto.randomUUID();
          // La sesión solo se activa al confirmarse el registro en Supabase.
          await sendOwner(registration, null, false);
          write({ id, owner:null, enabled:false });
          return JSON.stringify({ id, subscription:subscription.toJSON() });
        }
        if (method === 'bind') {
          if (!/^[a-f0-9-]{36}$/.test(args.owner || '')) throw new Error('Sesión inválida.');
          await sendOwner(await reg(), args.owner, true);
          write({id:state.id,owner:args.owner,enabled:true});
          return '{}';
        }
        if (method === 'detach') {
          write({id:state.id,owner:null,enabled:false});
          const registration = await reg();
          if (registration) {
            await sendOwner(registration, null, false);
            for (const n of await registration.getNotifications()) n.close();
            const subscription = await registration.pushManager.getSubscription();
            if (subscription) await subscription.unsubscribe();
          }
          return '{}';
        }
        if (method === 'subscription') {
          const registration = await reg();
          const subscription = registration ? await registration.pushManager.getSubscription() : null;
          return JSON.stringify({id:state.id,owner:state.owner,enabled:state.enabled,subscription:subscription?.toJSON() || null});
        }
        throw new Error('Acción no disponible.');
      } catch (e) { return JSON.stringify({error:e.message || 'No se pudieron configurar las notificaciones.'}); }
    }
  };
})();

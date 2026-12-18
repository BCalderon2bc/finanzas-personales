// Dependencias inyectadas: permite probar autorización y colas sin enviar avisos reales.
export function allowedEndpoint(value) {
  try {
    const u = new URL(value);
    return u.protocol === 'https:' && !u.username && !u.password && !u.port &&
      /^(fcm\.googleapis\.com|([a-z0-9-]+\.)*push\.services\.mozilla\.com|([a-z0-9-]+\.)*push\.apple\.com|([a-z0-9-]+\.)*notify\.windows\.com)$/.test(u.hostname);
  } catch { return false; }
}
export function sameSecret(a, b) {
  if (typeof a !== 'string' || typeof b !== 'string' || a.length !== b.length) return false;
  let result = 0; for (let i=0;i<a.length;i++) result |= a.charCodeAt(i)^b.charCodeAt(i);
  return result === 0;
}
export function upwardMoney(value, currency) {
  // Redondeo decimal por magnitud, sin alterar el importe contable original.
  const match = String(value).match(/^(-?)(\d+)(?:\.(\d+))?$/);
  if (!match) return '';
  const fraction = match[3] || '';
  let cents = BigInt(match[2])*100n + BigInt(fraction.padEnd(2,'0').slice(0,2));
  if (/[1-9]/.test(fraction.slice(2))) cents++;
  return `${match[1]}${currency==='USD'?'$':'C$'}${cents/100n}.${String(cents%100n).padStart(2,'0')}`;
}
export function payloadFor(job) {
  let body = 'Las notificaciones web están activas.';
  if (job.kind !== 'test') {
    const reminders = job.reminders || [];
    body = `${reminders.length} recordatorio${reminders.length===1?'':'s'} pendiente${reminders.length===1?'':'s'}. Abre Mi Billete para revisarlos.`;
    if (job.hide_amounts === false && reminders.length) {
      const first = reminders[0];
      body = String(first.title || 'Vencimiento').slice(0,100);
      if (first.amount != null) body += ` · ${upwardMoney(first.amount,first.currency)}`;
      if (reminders.length>1) body += ` · ${reminders.length-1} más`;
    }
  }
  return {owner_id:job.user_id,kind:job.kind==='test'?'test':'digest',tag:job.tag,body};
}
export function createHandler({config,rpc,identify,send}) {
  return async (request) => {
    const origin=request.headers.get('origin');
    const cors={'Vary':'Origin','Content-Type':'application/json'};
    if (origin===config.origin) {
      cors['Access-Control-Allow-Origin']=origin;
      cors['Access-Control-Allow-Headers']='authorization, apikey, content-type, x-client-info';
      cors['Access-Control-Allow-Methods']='POST, OPTIONS';
    }
    const response=(status,body)=>new Response(JSON.stringify(body),{status,headers:cors});
    if (origin && origin!==config.origin) return response(403,{error:'Origen no permitido.'});
    if (request.method==='OPTIONS') return new Response(null,{status:204,headers:cors});
    if (request.method!=='POST') return response(405,{error:'Usa POST.'});
    if (!config.origin || !config.publicKey || !config.privateKey || !config.subject || (config.cronSecret||'').length<32)
      return response(503,{error:'Falta configurar el envío web.'});
    const cron=sameSecret(request.headers.get('x-web-push-secret'),config.cronSecret);
    let user=null;
    if (!cron) {
      if (Number(request.headers.get('content-length')||0)>1024) return response(413,{error:'Solicitud demasiado grande.'});
      let body; try { const text=await request.text(); if(text.length>1024) return response(413,{error:'Solicitud demasiado grande.'}); body=JSON.parse(text); } catch { return response(400,{error:'Solicitud inválida.'}); }
      if (body?.test!==true) return response(401,{error:'No autorizado.'});
      const authorization=request.headers.get('authorization')||'';
      if (!/^Bearer \S+$/i.test(authorization)) return response(401,{error:'Inicia sesión.'});
      try { user=await identify(authorization); } catch { return response(401,{error:'Sesión no válida.'}); }
      if (!/^[a-f0-9-]{36}$/i.test(user||'')) return response(401,{error:'Sesión no válida.'});
    }
    try {
      const jobs=await rpc('app_push_claim_v1',{p_limit:30,p_test_user:user});
      const counts={sent:0,retry:0,failed:0,cancelled:0};
      let index=0;
      async function worker() {
        while(index<jobs.length) {
          const claim=jobs[index++];
          let job;
          try { job=await rpc('app_push_validate_v1',{p_id:claim.id,p_lease:claim.lease}); }
          catch { counts.retry++; continue; } // El lease expira y se recupera en otro ciclo.
          if(!job){counts.cancelled++;continue;}
          let result='sent';
          if (!allowedEndpoint(job.subscription?.endpoint)) result='invalid_token';
          else {
            try { await send(job.subscription,JSON.stringify(payloadFor(job)),{
              TTL:3600,urgency:'normal',timeout:8000,
              vapidDetails:{subject:config.subject,publicKey:config.publicKey,privateKey:config.privateKey},
            }); }
            catch(error) {
              const status=Number(error?.statusCode||0);
              result=status===404||status===410?'invalid_token':!status||status===429||status>=500?'retry':'failed';
            }
          }
          try { await rpc('app_push_finish_v1',{p_id:claim.id,p_lease:claim.lease,p_result:result}); }
          catch { counts.retry++;continue; }
          counts[result==='invalid_token'?'failed':result]++;
        }
      }
      await Promise.all(Array.from({length:Math.min(4,jobs.length)},worker));
      return response(200,counts);
    } catch { return response(503,{error:'No se pudo procesar el envío. Reintenta más tarde.'}); }
  };
}

const invalid = 'Usuario o contraseña incorrectos, o acceso por usuario desactivado.';
async function smallJson(request) {
 const reader=request.body?.getReader(); if(!reader)return null;
 const chunks=[];let length=0;
 try {for(;;){const {done,value}=await reader.read();if(done)break;length+=value.byteLength;if(length>4096){await reader.cancel();return null;}chunks.push(value);}
 const bytes=new Uint8Array(length);let offset=0;for(const c of chunks){bytes.set(c,offset);offset+=c.length;}return JSON.parse(new TextDecoder().decode(bytes));
 }catch{return null;}
}
export function createUsernameHandler({origin,resolve,lookup,authenticate,clientHash}) {
 return async request=>{
  const requestOrigin=request.headers.get('origin');
  const allowed=!requestOrigin || requestOrigin===origin || /^http:\/\/localhost(?::\d+)?$/.test(requestOrigin);
  const headers={'Content-Type':'application/json','Cache-Control':'no-store','Vary':'Origin',...(allowed&&requestOrigin?{'Access-Control-Allow-Origin':requestOrigin}:{})};
  const reply=(status,body)=>new Response(JSON.stringify(body),{status,headers});
  if(!allowed)return reply(403,{message:'Origen no permitido.'});
  if(request.method==='OPTIONS')return new Response(null,{status:204,headers:{...headers,'Access-Control-Allow-Methods':'POST, OPTIONS','Access-Control-Allow-Headers':'authorization, apikey, content-type, x-client-info'}});
  if(request.method!=='POST')return reply(405,{message:'Método no permitido.'});
  const data=await smallJson(request);
  if(!data || typeof data.username!=='string' || typeof data.password!=='string' || !data.password || data.password.length>1024)return reply(400,{message:invalid});
  const username=data.username.trim().toLowerCase();
  if(!/^[a-z][a-z0-9_]{2,29}$/.test(username))return reply(400,{message:invalid});
  try {
   const resolved=await resolve(username,await clientHash(request));
   if(resolved.blocked)return reply(429,{message:'Demasiados intentos. Espera 15 minutos o entra con tu correo.'});
   // Mismo recorrido para un identificador desconocido; nunca devolver su correo.
   const id=resolved.user_id||'00000000-0000-0000-0000-000000000000';
   const user=await lookup(id);
   const response=await authenticate(user?.email||'unavailable@username-login.invalid',data.password);
   if(!resolved.user_id || !user || user.id!==resolved.user_id || !response || response.user?.id!==resolved.user_id || typeof response.refresh_token!=='string')return reply(401,{message:invalid});
   return reply(200,{refresh_token:response.refresh_token});
  }catch{return reply(503,{message:'No se pudo iniciar sesión por usuario. Intenta de nuevo o entra con tu correo.'});}
 };
}

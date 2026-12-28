import {createUsernameHandler} from './core.mjs';
const url=Deno.env.get('SUPABASE_URL')||'';
const key=Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')||'';
const anon=Deno.env.get('SUPABASE_ANON_KEY')||'';
const serviceHeaders={apikey:key,Authorization:`Bearer ${key}`};
async function jsonFetch(path:string,init:RequestInit) {
 const response=await fetch(`${url}${path}`,{...init,signal:AbortSignal.timeout(10000)});
 if(!response.ok)throw new Error('Request unavailable');
 return await response.json();
}
Deno.serve(createUsernameHandler({
 origin:(Deno.env.get('APP_ORIGIN')||'https://mi-billete.pages.dev').trim().replace(/\/+$/,''),
 resolve:(username:string,hash:string)=>jsonFetch('/rest/v1/rpc/app_username_resolve_v1',{method:'POST',headers:{...serviceHeaders,'Content-Type':'application/json'},body:JSON.stringify({p_username:username,p_client_hash:hash})}),
 lookup:async(id:string)=>{
  const response=await fetch(`${url}/auth/v1/admin/users/${encodeURIComponent(id)}`,{headers:serviceHeaders,signal:AbortSignal.timeout(10000)});
  if([400,404,422].includes(response.status))return null;
  if(!response.ok)throw new Error('Request unavailable');
  const data=await response.json();return data.user||data;
 },
 authenticate:async(email:string,password:string)=>{
  const response=await fetch(`${url}/auth/v1/token?grant_type=password`,{method:'POST',headers:{apikey:anon,'Content-Type':'application/json'},body:JSON.stringify({email,password}),signal:AbortSignal.timeout(10000)});
  if(response.status===400||response.status===401||response.status===422)return null;
  if(!response.ok)throw new Error('Request unavailable');
  return await response.json();
 },
 clientHash:async(request:Request)=>{
  const address=(request.headers.get('x-forwarded-for')||request.headers.get('cf-connecting-ip')||'unknown').split(',')[0].trim().slice(0,128);
  const bytes=new Uint8Array(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(address)));
  return [...bytes].map(x=>x.toString(16).padStart(2,'0')).join('');
 },
}));

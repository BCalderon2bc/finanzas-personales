import webpush from 'npm:web-push@3.6.7';
import { createHandler } from './core.mjs';
const env=(name:string)=>Deno.env.get(name)||'';
const url=env('SUPABASE_URL');
const serviceKey=env('SUPABASE_SERVICE_ROLE_KEY');
const config={origin:env('APP_ORIGIN'),publicKey:env('VAPID_PUBLIC_KEY'),
 privateKey:env('VAPID_PRIVATE_KEY'),subject:env('VAPID_SUBJECT'),cronSecret:env('WEB_PUSH_CRON_SECRET')};
async function rpc(name:string,args:Record<string,unknown>) {
 const result=await fetch(`${url}/rest/v1/rpc/${name}`,{method:'POST',
  headers:{apikey:serviceKey,Authorization:`Bearer ${serviceKey}`,'Content-Type':'application/json'},
  body:JSON.stringify(args),signal:AbortSignal.timeout(10000)});
 if(!result.ok)throw new Error('Database operation failed');
 const text=await result.text();return text?JSON.parse(text):null;
}
async function identify(authorization:string) {
 const result=await fetch(`${url}/auth/v1/user`,{headers:{apikey:serviceKey,Authorization:authorization},signal:AbortSignal.timeout(8000)});
 if(!result.ok)throw new Error('Invalid session');
 return (await result.json()).id;
}
Deno.serve(createHandler({config,rpc,identify,
 send:(subscription:Parameters<typeof webpush.sendNotification>[0],payload:string,options:Parameters<typeof webpush.sendNotification>[2])=>webpush.sendNotification(subscription,payload,options)}));

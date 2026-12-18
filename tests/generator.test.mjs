import {test} from 'node:test';
import assert from 'node:assert/strict';
import {mkdtempSync,readFileSync,statSync,rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join,resolve} from 'node:path';
import {spawnSync} from 'node:child_process';
import webpush from 'web-push';
test('Key generator keeps private material out of public JS and refuses accidental rotation',()=>{
 const folder=mkdtempSync(join(tmpdir(),'mi-billete-push-test-'));
 try{
  const script=new URL('../tools/configurar_web_push.mjs',import.meta.url).pathname;
  const args=[script,'--subject=mailto:test@example.com'];
  const result=spawnSync(process.execPath,args,{cwd:folder,encoding:'utf8'});
  assert.equal(result.status,0,result.stderr);
  const env=Object.fromEntries(readFileSync(join(folder,'.push-secrets.env'),'utf8').trim().split('\n').map(x=>{const i=x.indexOf('=');return[x.slice(0,i),x.slice(i+1)];}));
  const publicJS=readFileSync(join(folder,'web/push-config.js'),'utf8');
  assert.equal(env.APP_ORIGIN,'https://mi-billete.pages.dev');
  assert.ok(publicJS.includes(env.VAPID_PUBLIC_KEY));assert.ok(!publicJS.includes(env.VAPID_PRIVATE_KEY));
  assert.ok(!result.stdout.includes(env.VAPID_PRIVATE_KEY));
  assert.equal(statSync(join(folder,'.push-secrets.env')).mode&0o777,0o600);
  assert.ok(readFileSync(join(folder,'.gitignore'),'utf8').includes('.push-secrets.env'));
  const details=webpush.generateRequestDetails({endpoint:'https://fcm.googleapis.com/fcm/send/offline-test'},undefined,{vapidDetails:{subject:env.VAPID_SUBJECT,publicKey:env.VAPID_PUBLIC_KEY,privateKey:env.VAPID_PRIVATE_KEY}});
  assert.ok(details.headers.Authorization.startsWith('vapid '));
  assert.notEqual(spawnSync(process.execPath,args,{cwd:folder,encoding:'utf8'}).status,0);
 }finally{rmSync(folder,{recursive:true,force:true});}
});

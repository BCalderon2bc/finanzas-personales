import {test} from 'node:test';
import assert from 'node:assert/strict';
import webpush from 'web-push';
import {generateKeyPairSync,randomBytes} from 'node:crypto';
test('Pinned sender encrypts and signs a Web Push payload offline',()=>{
 const vapid=webpush.generateVAPIDKeys();
 const {publicKey}=generateKeyPairSync('ec',{namedCurve:'prime256v1'});
 const jwk=publicKey.export({format:'jwk'});
 const p256dh=Buffer.concat([Buffer.from([4]),Buffer.from(jwk.x,'base64url'),Buffer.from(jwk.y,'base64url')]).toString('base64url');
 const request=webpush.generateRequestDetails({endpoint:'https://fcm.googleapis.com/fcm/send/offline-test',keys:{p256dh,auth:randomBytes(16).toString('base64url')}},'test',{
 TTL:3600,vapidDetails:{subject:'mailto:test@example.com',publicKey:vapid.publicKey,privateKey:vapid.privateKey},
 });
 assert.equal(request.headers['Content-Encoding'],'aes128gcm');
 assert.ok(request.headers.Authorization.startsWith('vapid '));assert.ok(request.body.length>4);
 assert.equal(request.headers.TTL,3600);
});

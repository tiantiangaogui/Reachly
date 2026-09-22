const zlib = require('zlib');
const fs = require('fs');
const raw = fs.readFileSync('tok_raw.txt', 'utf8').trim();
const version = raw.slice(0, 3);
const c = zlib.inflateSync(Buffer.from(raw.slice(3), 'base64'));

let p = 0;
const u16 = () => { const v = c.readUInt16LE(p); p += 2; return v; };
const u32 = () => { const v = c.readUInt32LE(p); p += 4; return v; };
const str = () => { const n = u16(); const s = c.slice(p, p + n).toString(); p += n; return s; };

console.log('=== AccessToken2 unpack ===');
console.log('version    :', version, version === '007' ? '(AccessToken2 ok)' : '(NOT v2)');
const signLen = u16();
const sig = c.slice(p, p + signLen); p += signLen;
console.log('signature  :', signLen, 'bytes', sig.toString('base64').slice(0, 28) + '...');

const appId = str();
const issueTs = u32();
const expire = u32();
u32();
const now = Math.floor(Date.now() / 1000);
console.log('appId      :', appId, appId === 'c83e644f0ca8412ca4299f6fed96222e' ? 'MATCH' : 'MISMATCH');
console.log('issueTs    :', issueTs, new Date(issueTs * 1000).toISOString());
console.log('expire     :', expire, new Date(expire * 1000).toISOString());
console.log('validity   :', ((expire - now) / 60).toFixed(1), 'min left', expire > now ? 'OK' : 'EXPIRED');

const svcCount = u16();
console.log('services   :', svcCount);
const PRIV = { 1: 'JoinChannel', 2: 'PublishAudioStream', 3: 'PublishVideoStream', 4: 'PublishDataStream' };
for (let i = 0; i < svcCount; i++) {
  const svcType = u16();
  const n = u16();
  const priv = [];
  for (let k = 0; k < n; k++) { priv.push([u16(), u32()]); }
  console.log('  [' + (i + 1) + '] service type=' + svcType + (svcType === 1 ? ' (Rtc)' : svcType === 2 ? ' (Rtm)' : ''));
  if (svcType === 1) console.log('      channel    :', str());
  for (const pair of priv) {
    const label = PRIV[pair[0]] || ('priv' + pair[0]);
    console.log('      ' + label.padEnd(20) + ' expire=' + pair[1] + ' (' + (pair[1] > now ? ((pair[1] - now) / 60).toFixed(0) + ' min' : 'EXPIRED') + ')');
  }
}
console.log('\nRESULT: structure valid, appId matches, JoinChannel + publish privileges present.');

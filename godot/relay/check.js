import {local} from "./local.js";
import assert from "node:assert/strict";
import {randomBytes} from "node:crypto";
import {WebSocket} from "ws";
import {once} from "node:events";
import {setTimeout as sleep} from "node:timers/promises";

const live = process.argv[2];
if (live && !/^(wss:\/\/[a-z0-9.-]+(:[0-9]+)?|ws:\/\/127\.0\.0\.1:84[01][0-9])(\/relay)?\/?$/.test(live)) throw Error("Use WSS or a loopback test endpoint.");
const url = live || "ws://127.0.0.1:8408/";
const sockets = [];
const resetSecret = randomBytes(32).toString("hex");
const device = () => randomBytes(16).toString("hex");
const timeout = live ? 12000 : 5000;
async function wait(until, label) {
  const deadline = Date.now() + timeout;
  while (!until()) {
    if (Date.now() > deadline) throw Error("Timed out: " + label);
    await sleep(10);
  }
}
function send(s, m) { s.send(JSON.stringify(m)); }
async function connect(m, reject) {
  const s = new WebSocket(url, {handshakeTimeout:timeout});
  sockets.push(s);
  s.data = [];
  s.on("close", (n, reason) => {s.reason = reason.toString();});
  s.on("message", (b, bin) => {
    if (bin) s.data.push(b);
    else {
      const msg = JSON.parse(b);
      s[msg.op] = msg;
    }
  });
  await once(s, "open");
  send(s,{v:6,...m});
  await wait(() => s.members || s.reason !== undefined,"handshake");
  if (reject) assert.equal(s.reason, reject);
  else assert.ok(s.ready, "admission failed: " + s.reason);
  return s;
}
function packet(id, text) {
  const body = Buffer.from(text), b = Buffer.alloc(9 + body.length);
  b[0] = 1;
  b.writeUInt32LE(id, 1);
  b.writeUInt32LE(body.length, 5);
  body.copy(b, 9);
  return b;
}
async function test() {
  let h = await connect({op:"create"});
  const code = h.members.code;
  assert.match(code,/^[A-HJKMNP-Z2-9]{8}$/);
  const join = {op:"join",code,device:device()};
  await connect({...join,code:"INVALID!"},"code");
  await connect({...join,v:5},"version");
  await connect({...join,v:7},"version");
  let g = await connect(join);
  send(h,{op:"lock",on:true});
  await wait(()=>h.members.locked,"lock");
  await connect({...join,device:device()},"locked");
  const resume = s=>({...s.ready, op:"resume"});
  const old = resume(g);
  g.terminate();
  await connect({...old,token:"wrong"},"lost");
  g = await connect(old);
  assert.equal(g.ready.id, old.id);
  const host = resume(h);
  h.terminate();
  await wait(()=>g.members.waiting,"host loss");
  h = await connect(host);
  await wait(()=>!g.members.waiting,"host return");
  send(h,{op:"lock",on:false});
  await wait(()=>!h.members.locked,"unlock");
  console.log("PASS create, join, invalid code, protocol, lock and both resumes");
  const peers = [];
  for (let i=0;i<6;i++) peers.push(await connect({...join,device:device()}));
  await connect({...join,device:device()},"full");
  send(h,{op:"drop",id:g.ready.id,why:"kicked"});
  await wait(()=>g.reason === "kicked" && h.members.code !== code,"kick and rotate");
  await connect(old,"lost");
  await connect(join,"code");
  await connect({...join,code:h.members.code},"kicked");
  const next = await connect({op:"join",code:h.members.code,device:device()});
  assert.notEqual(next.ready.id,old.id);
  h.send(packet(old.id,"stale"));
  h.send(packet(next.ready.id,"fresh"));
  await wait(()=>next.data.length,"forwarding");
  assert.deepEqual(next.data.map(b=>b.subarray(4).toString()),["fresh"]);
  send(next,{op:"lock",on:true});
  await wait(()=>next.reason === "invalid","reject guest control");
  assert.equal(h.members.locked,false);
  send(h,{op:"leave"});
  await wait(()=>peers.every(p=>p.reason === "host_left"),"host leaves");
  console.log("PASS full, kick, revoked resume, code rotation, isolated seats, controls, departure");
}
let mf;
try {
  if (!live) mf = await local({EMPTY_MS:"1200",RESET_TOKEN:resetSecret},8408);
  await test();
  if (!live) {
    const h = await connect({op:"create"});
    const g = await connect({op:"join",code:h.members.code,device:device()});
    g.send(Buffer.alloc(32769));
    await wait(()=>g.reason === "invalid","frame cap");
    await wait(()=>h.reason === "expired","empty room expiry");
    const reset = key=>fetch("http://127.0.0.1:8408/reset",{method:"POST",headers:{Authorization:"Bearer "+key}});
    const spare = await connect({op:"create"});
    await connect({op:"create"},"occupied");
    assert.equal((await reset("wrong")).status,403);
    assert.equal((await reset(resetSecret)).status,200);
    await wait(()=>spare.reason === "host_left","reset");
    console.log("PASS room cap, authenticated reset");
    await mf.dispose();
    mf = await local({HOST_GRACE_MS:"200",GUEST_GRACE_MS:"200"},8408);
    const leader = await connect({op:"create"});
    const join = {op:"join", code:leader.members.code, device:device()};
    const departed = await connect(join);
    departed.terminate();
    await wait(()=>leader.members.ids.length === 1,"guest grace ends");
    await connect({...departed.ready,op:"resume"},"lost");
    const rapid = await connect(join);
    for (let i=0; i<25; i++) send(rapid,{op:"ping"});
    await wait(()=>rapid.reason === "rate","frame rate");
    const left = await connect(join);
    leader.terminate();
    await wait(()=>left.reason === "host_left","host grace ends");
    for (let i=0; i<5; i++) await connect(join,"code");
    await connect(join,"busy");
    console.log("PASS guest and host grace expiry, rate and failed-code caps");
    await mf.dispose();
    mf = await local({DAILY_LIMIT:"1"},8408);
    await connect({op:"create"},"quota");
    console.log("PASS frame budget, expiry, daily stop");
  }
} finally {
  for (const s of sockets) if (s.readyState === 1) send(s,{op:"leave"});
  await sleep(100);
  for (const s of sockets) s.terminate();
  await mf?.dispose();
}

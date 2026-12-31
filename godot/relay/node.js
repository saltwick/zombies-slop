// Plain Node adapter. The protocol, room limits, timers and fan-out live in worker.js.
// The supervisor supplies one bound listener and a private pipe to the note broker.
import http from "node:http";
import {isIP} from "node:net";
import {WebSocketServer} from "ws";
import {Rooms} from "./worker.js";

const [fd, trust] = process.argv.slice(2);
if (!["none", "tailscale", "cloudflare"].includes(trust)) throw Error("Invalid proxy mode");
const rooms = new Rooms({
  blockConcurrencyWhile(fn) {fn();},
  storage:{get:async()=>null}
}, {SELF_HOSTED:true});
const wss = new WebSocketServer({noServer:true, maxPayload:524288, perMessageDeflate:false,
  maxFragments:256, maxBufferedChunks:256, closeTimeout:3000});
const server = http.createServer({maxHeaderSize:8192, headersTimeout:5000, requestTimeout:12000,
  connectionsCheckingInterval:1000, keepAliveTimeout:1000});
server.maxConnections = 48;
server.maxRequestsPerSocket = 1;
server.setTimeout(12000, s=>s.destroy());
server.on("clientError", (_,s)=>s.destroy());
function address(req) {
  if (req.socket.remoteAddress !== "127.0.0.1" || req.headers.origin !== undefined ||
      req.headers["sec-fetch-site"] !== undefined) return null;
  if (trust === "none") return "local";
  const key = trust === "tailscale" ? "x-forwarded-for" : "cf-connecting-ip";
  const values = req.headersDistinct[key] || [];
  if (values.length !== 1 || !isIP(values[0]) || values[0].includes("%")) return null;
  // Canonicalize IPv6, including IPv4-mapped addresses. Share a budget per /64.
  if (isIP(values[0]) === 4) return values[0];
  const ip = new URL("http://["+values[0]+"]").hostname.slice(1,-1);
  if (ip.startsWith("::ffff:")) {
    const [a,b] = ip.slice(7).split(":").map(x=>parseInt(x,16));
    return [a>>8,a&255,b>>8,b&255].join(".");
  }
  const [left,right] = ip.split("::");
  const a = left ? left.split(":") : [], b = right ? right.split(":") : [];
  return [...a,...Array(8-a.length-b.length).fill("0"),...b].slice(0,4).join(":");
}
server.on("upgrade",(req,s,head)=>{
  const ip = address(req);
  if (!ip || req.method !== "GET" || !["/", "/relay", "/relay/"].includes(req.url) ||
      req.headers["sec-websocket-protocol"] || req.headers["content-length"] || req.headers["transfer-encoding"]) {
    s.destroy();
    return;
  }
  wss.handleUpgrade(req,s,head,ws=>{
    ws.binaryType = "arraybuffer";
    const send = ws.send.bind(ws);
    ws.send = data=>{
      if (ws.bufferedAmount > 1024*1024) return ws.terminate();
      send(data);
    };
    rooms.accept(ws,ip);
  });
});

// Never accept a destination, filesystem path or headers for the private HTTP request.
function reply(res, status) {
  res.writeHead(status, {"Content-Length":0, "Cache-Control":"no-store", Connection:"close"});
  res.end();
}
const replies = [];
process.stdin.on("data", bytes=>{
  for (const b of bytes) {
    const res = replies.shift();
    if (!res) process.exit(1);
    reply(res, b===1 ? 204 : b===2 ? 400 : b===3 ? 429 : 503);
  }
});
process.stdin.on("end",()=>process.exit(1));
const budgets = new Map();
let inflight = 0;
function permit(key,limit) {
  const now = Date.now();
  if (budgets.size >= 1024) {
    for (const [k,b] of budgets) if (b.until <= now) budgets.delete(k);
    if (!budgets.has(key) && budgets.size >= 1024) return false;
  }
  let bucket = budgets.get(key);
  if (!bucket || bucket.until <= now) {
    bucket = {until:now+60000, count:0};
    budgets.set(key,bucket);
  }
  return ++bucket.count <= limit;
}
server.on("checkContinue",(_,res)=>reply(res,417));
server.on("request",(req,res)=>{
  const ip = address(req);
  if (!ip || req.method !== "POST" || !["/note","/relay/note"].includes(req.url)) return reply(res,404);
  if (req.headers["content-type"] !== "application/json" || req.headers["x-dead-silly"] !== "feedback" ||
      req.headers["transfer-encoding"] || req.headers["content-encoding"]) return reply(res,415);
  const n = Number(req.headers["content-length"]);
  if (!Number.isInteger(n) || n < 1 || n > 550000) return reply(res,413);
  const sig = req.headers["x-dead-silly-proof"] || "";
  if (!/^(?:[a-f0-9]{512,1024})?$/.test(sig)) return reply(res,400);
  if (inflight >= 4 || !permit(ip,8) || !permit("all",32)) return reply(res,429);
  inflight++;
  res.once("close",()=>inflight--);
  const body = Buffer.alloc(n);
  let pos = 0;
  req.on("data",b=>{pos += b.copy(body,pos);});
  req.on("error",()=>res.destroy());
  req.on("end",()=>{
    if (!req.complete || pos !== n || replies.length >= 4) return reply(res,503);
    const frame = Buffer.alloc(6);
    frame.writeUInt32BE(n,0);
    frame.writeUInt16BE(sig.length,4);
    replies.push(res);
    process.stdout.write(Buffer.concat([frame, Buffer.from(sig), body]));
  });
});
server.listen({fd:Number(fd)},()=>console.error("Relay ready on loopback"));

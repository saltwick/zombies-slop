// One coordinator for the whole playtest. Never use caller-supplied object names.
const ROOM_LIMIT = 1;
export default {
  async fetch(req, env) {
    const path = new URL(req.url).pathname;
    if (path === "/reset" && req.method === "POST") {
      if (!env.RESET_TOKEN || req.headers.get("Authorization") !== "Bearer " + env.RESET_TOKEN)
        return new Response(null, {status: 403});
    } else if (path !== "/" || req.method !== "GET" || req.headers.has("Origin") ||
               req.headers.get("Upgrade")?.toLowerCase() !== "websocket") {
      return new Response(null, {status: 404});
    }
    return env.ROOMS.get(env.ROOMS.idFromName("playtest"), {locationHint: "enam"}).fetch(req);
  }
};

const ABC = "ABCDEFGHJKMNPQRSTUVWXYZ23456789";
const SECOND = 1000, MINUTE = 60000, DAY = 86400000;
function code() {
  let s = "";
  while (s.length < 8) {
    for (const b of crypto.getRandomValues(new Uint8Array(8))) {
      if (b < 256 - 256 % ABC.length) s += ABC[b % ABC.length];
      if (s.length === 8) break;
    }
  }
  return s;
}
function tell(c, m) {
  if (c?.ws?.readyState === 1) c.ws.send(JSON.stringify(m));
}
function end(c, why) {
  const ws = c.ws;
  c.ws = null;
  if (ws?.readyState === 1) ws.close(4000, why);
}
function join(parts, length) {
  const buf = new Uint8Array(length);
  let i = 0;
  for (const bytes of parts) {buf.set(bytes, i); i += bytes.length;}
  return buf.buffer;
}

// Guest frames: [size:u32LE, payload]*. Host frames prefix each record with
// a count and a list of u32LE addresses. No seat ID is reused in a room.
function forward(c, buf) {
  const r = c.room, data = new DataView(buf), n = buf.byteLength;
  const outgoing = new Map();
  let p = 0, count = 0;
  if (!n || n > (c.id ? 32768 : 524288)) return false;
  while (p < n) {
    if (++count > (c.id ? 16 : 128)) return false;
    const targets = new Set();
    if (!c.id) {
      const size = data.getUint8(p++);
      if (!size || size > 7 || p + 4 * size > n) return false;
      for (let i = 0; i < size; i++, p += 4) {
        const id = data.getUint32(p, true);
        if (!id) return false;
        const target = r.seats.get(id);
        if (target?.ws?.readyState === 1) targets.add(target);
      }
    }
    if (p + 4 > n) return false;
    const len = data.getUint32(p, true);
    if (!len || (c.id && (len < 9 || len > 16389)) || p + 4 + len > n) return false;
    for (const dst of targets) {
      if (!outgoing.has(dst)) outgoing.set(dst, {parts: [], length: 0});
      const o = outgoing.get(dst);
      o.parts.push(new Uint8Array(buf, p, 4 + len));
      o.length += 4 + len;
    }
    p += 4 + len;
  }
  if (c.id) {
    const host = r.seats.get(0);
    if (host?.ws?.readyState === 1) {
      const b = new Uint8Array(4 + n);
      new DataView(b.buffer).setUint32(0, c.id, true);
      b.set(new Uint8Array(buf), 4);
      host.ws.send(b.buffer);
    }
  }
  for (const [dst, o] of outgoing) dst.ws.send(join(o.parts, o.length));
  return true;
}

export class Rooms {
  constructor(state, env) {
    this.state = state;
    this.env = env;
    this.rooms = new Map();
    this.pending = new Set();
    this.ips = new Map();
    this.creators = new Map();
    this.timer = null;
    this.limit = Number(env.DAILY_LIMIT || 95000) * 20;
    this.hostGrace = Number(env.HOST_GRACE_MS || 20000);
    this.guestGrace = Number(env.GUEST_GRACE_MS || 60000);
    this.lastWrite = 0;
    state.blockConcurrencyWhile(async () => {
      this.meter = await state.storage.get("meter") || {day: -1, units: 0};
    });
  }

  charge(units) {
    if (this.env.SELF_HOSTED) return true;
    const now = Date.now(), day = Math.floor(now / DAY);
    if (this.meter.day !== day) this.meter = {day, units: 0};
    this.meter.units += units; // twentieths of a DO request
    if (now - this.lastWrite >= MINUTE) {
      this.lastWrite = now;
      this.state.waitUntil(this.state.storage.put("meter", this.meter));
    }
    return this.meter.units <= this.limit;
  }

  fetch(req) {
    if (new URL(req.url).pathname === "/reset") {
      for (const room of this.rooms.values()) this.finish(room, "host_left");
      for (const c of this.pending) end(c, "busy");
      this.pending.clear();
      return new Response("Rooms closed. Daily use preserved.");
    }
    const [client, ws] = Object.values(new WebSocketPair());
    ws.binaryType = "arraybuffer";
    ws.accept();
    this.accept(ws, req.headers.get("CF-Connecting-IP") || "local");
    return new Response(null, {status:101, webSocket:client});
  }

  accept(ws, ip) {
    const now = Date.now();
    let bucket = this.ips.get(ip);
    if (!bucket || bucket.until <= now) {
      if (this.ips.size >= 4096 && !bucket) {ws.close(4000, "busy"); return;}
      bucket = {until: now + MINUTE, links:0, ip, misses:0};
      this.ips.set(ip, bucket);
    }
    const allowed = this.charge(20);
    if (!allowed || ++bucket.links > 32 || this.pending.size >= 24) {
      ws.close(4000, allowed ? "busy" : "quota");
      return;
    }
    let c = {ws, last:now};
    this.pending.add(c);
    this.timer ??= setInterval(() => this.sweep(), SECOND);
    ws.addEventListener("message", ({data}) => {
      if (c.ws !== ws) return;
      if (!this.charge(1)) {
        for (const r of this.rooms.values()) this.finish(r, "quota");
        end(c, "quota");
        return;
      }
      const text = typeof data === "string";
      let m;
      if (text && data.length <= 512) {
        try {m = JSON.parse(data);} catch {}
      }
      if (!c.room) {
        this.pending.delete(c);
        c = this.admit(c, bucket, m);
        return;
      }
      const t = Date.now(), delta = (t - c.last) / 1000;
      c.last = t;
      const speed = c.id ? 32768 : 196608;
      const seats = c.room.seats.size;
      const fps = seats <= 4 ? 30 : c.id ? 105 / (seats - 1) : 20;
      c.frames = Math.min(16, c.frames + (fps + 1) * delta) - 1;
      c.bytes = Math.min(speed * 3, c.bytes + speed * delta) - (text ? data.length : data.byteLength);
      if (c.frames < -1 || c.bytes < 0) return this.remove(c, "rate");
      if (text ? !this.control(c, m) : !forward(c, data)) this.remove(c, "invalid");
    });
    const drop = () => {
      if (c.ws !== ws) return;
      this.pending.delete(c);
      c.ws = null;
      try {ws.close(1000);} catch {}
      if (!c.room) return;
      c.until = Date.now() + (c.id ? this.guestGrace : this.hostGrace);
      this.roster(c.room);
    };
    ws.addEventListener("close", drop);
    ws.addEventListener("error", drop);
    return;
  }

  freshCode() {
    let s;
    do {s = code();} while ([...this.rooms.values()].some(r => r.code === s));
    return s;
  }

  admit(c, bucket, m) {
    const refuse = why => {end(c, why); return c;};
    if (!m || !Number.isSafeInteger(m.v) || m.v < 6) return refuse("version"); // the first one that knew this relay
    const now = Date.now();
    let r;
    if (m.op === "create") {
      if (this.rooms.size >= ROOM_LIMIT) return refuse("occupied");
      let made = this.creators.get(bucket.ip);
      if (!made || made.until <= now) {
        if (!made && this.creators.size >= 4096) return refuse("busy");
        made = {until: now + 10 * MINUTE, count:0};
        this.creators.set(bucket.ip, made);
      }
      if (++made.count > 3) return refuse("busy");
      r = {v:m.v, id:crypto.randomUUID(), code:this.freshCode(), seats:new Map(), next:0, locked:false,
           expires:now + 6 * 3600000, empty:now, banned:new Set()};
      this.rooms.set(r.id, r);
    } else if (m.op === "join") {
      if (bucket.misses >= 5) return refuse("busy");
      r = [...this.rooms.values()].find(r => r.code === m.code);
      if (!r) {bucket.misses++; return refuse("code");}
      if (r.v !== m.v) return refuse("version"); // guests and host need the same game
      if (typeof m.device !== "string" || !/^[a-f0-9]{32}$/.test(m.device)) return refuse("invalid");
      if (r.banned.has(m.device)) return refuse("kicked");
      if (!r.seats.get(0).ws || r.locked) return refuse("locked");
      if (r.seats.size >= 8) return refuse("full");
      r.empty = null;
    } else if (m.op === "resume") {
      r = this.rooms.get(m.room);
      const old = r?.seats.get(m.id);
      if (!old || old.token !== m.token || (old.until && old.until <= now)) return refuse("lost");
      end(old, "replaced");
      old.ws = c.ws;
      c = old;
    } else return refuse("invalid");
    if (!c.room) {
      c.room = r;
      c.id = r.next++;
      c.device = m.device;
      c.token = crypto.randomUUID();
      r.seats.set(c.id, c);
    }
    Object.assign(c, {until:0, last:now, frames:16, bytes:c.id ? 98304 : 589824});
    tell(c, {op:"ready", room:r.id, id:c.id, token:c.token});
    this.roster(r);
    return c;
  }

  roster(r) {
    const ids = [...r.seats.keys()];
    for (const c of r.seats.values()) {
      tell(c, {op:"members", ids, waiting:!r.seats.get(0).ws, locked:r.locked, code:c.id ? "" : r.code});
    }
  }

  control(c, m) {
    if (m?.op === "ping") {tell(c, {op:"pong"}); return true;}
    if (m?.op === "leave") {this.remove(c, "quit"); return true;}
    if (c.id) return false;
    const r = c.room;
    if (m?.op === "lock" && typeof m.on === "boolean") {
      r.locked = m.on;
      this.roster(r);
      return true;
    }
    if (m?.op === "drop" && Number.isSafeInteger(m.id) && m.id > 0) {
      const target = r.seats.get(m.id);
      if (target) {
        if (m.why === "kicked") {
          r.banned.add(target.device);
          r.code = this.freshCode();
        }
        this.remove(target, ["full","version","kicked","quit","rate"].includes(m.why) ? m.why : "invalid");
      }
      return true;
    }
    return false;
  }

  remove(c, why) {
    if (!c.id) return this.finish(c.room, why === "quit" ? "host_left" : why);
    const r = c.room;
    end(c, why);
    r.seats.delete(c.id);
    if (r.seats.size === 1) r.empty = Date.now();
    this.roster(r);
  }

  finish(r, why) {
    this.rooms.delete(r.id);
    for (const c of r.seats.values()) end(c, why);
    r.seats.clear();
  }

  sweep() {
    const now = Date.now();
    for (const [ip,b] of this.creators) if (now >= b.until) this.creators.delete(ip);
    for (const [ip,b] of this.ips) if (now >= b.until) this.ips.delete(ip);
    for (const c of this.pending) if (now - c.last > 5000) {
      this.pending.delete(c);
      end(c, "unreachable");
    }
    for (const r of this.rooms.values()) {
      if (now >= r.expires || (r.empty && now - r.empty >= Number(this.env.EMPTY_MS || 120000))) {
        this.finish(r, "expired");
        continue;
      }
      for (const c of r.seats.values()) {
        if (c.until && now >= c.until) this.remove(c, c.id ? "lost" : "host_left");
        else if (c.ws && now - c.last > 12000) {
          const ws = c.ws;
          c.ws = null;
          ws.close(1001, "idle");
          c.until = now + (c.id ? this.guestGrace : this.hostGrace);
          this.roster(r);
        }
      }
    }
    if (!this.rooms.size && !this.pending.size && !this.ips.size && !this.creators.size) {
      clearInterval(this.timer);
      this.timer = null;
    }
  }
}

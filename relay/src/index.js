// Prostředník pro Cloudflare. Mluví stejným jazykem jako relay-render/server.js,
// kde jsou popsané zprávy. Každý zápas má vlastní objekt, pojmenovaný kódem zápasu.
import { DurableObject } from 'cloudflare:workers';

const LETTERS = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
const MAX_GUESTS = 9;
const MAX_MESSAGE = 256 * 1024;
const SILENCE = 30000; // kdo se tak dlouho neozve, je pryč

export default {
  async fetch(req, env) {
    const url = new URL(req.url);
    if (url.pathname === '/zkouska') return Response.json(await selfTest(env));
    if (req.headers.get('Upgrade') !== 'websocket') return Response.json({ ok: true });
    if (url.pathname === '/zalozit') {
      for (let i = 0; i < 5; i++) {
        const res = await enter(env, newCode(), req);
        if (res.status === 101) return res;
      }
      return refusal('plno');
    }
    const code = (url.searchParams.get('kod') || '').toUpperCase();
    if (url.pathname !== '/pripojit' || !/^[A-Z0-9]{5}$/.test(code)) return refusal('kod');
    return enter(env, code, req);
  },
};

function newCode() {
  const r = crypto.getRandomValues(new Uint8Array(5));
  return [...r].map((n) => LETTERS[n % LETTERS.length]).join('');
}

function enter(env, code, req) {
  const url = new URL(req.url);
  url.searchParams.set('kod', code);
  return env.ZAPAS.get(env.ZAPAS.idFromName(code)).fetch(new Request(url, req));
}

function packet(data) {
  const text = new TextEncoder().encode(JSON.stringify(data));
  const out = new Uint8Array(text.length + 1);
  out.set(text, 1);
  return out;
}

function open() {
  const pair = new WebSocketPair();
  pair[1].accept();
  pair[1].binaryType = 'arraybuffer';
  return [pair[1], new Response(null, { status: 101, webSocket: pair[0] })];
}

function refusal(why) {
  const [ws, res] = open();
  ws.send(packet({ chyba: why }));
  ws.close(4000, 'odmitnuto');
  return res;
}

export class Zapas extends DurableObject {
  host = null;
  version = '';
  guests = new Map();
  heard = new Map();
  watch = null;

  fetch(req) {
    const url = new URL(req.url);
    const version = (url.searchParams.get('v') || '').slice(0, 20);
    if (url.pathname === '/zalozit') {
      if (this.host) return new Response(null, { status: 409 });
      return this.addHost(url.searchParams.get('kod'), version);
    }
    if (!this.host) return refusal('kod');
    if (this.version !== version) return refusal('verze');
    if (this.guests.size >= MAX_GUESTS) return refusal('obsazeno');
    return this.addGuest();
  }

  // Naslouchání jednomu spojení: když se zavře nebo ztichne, zavolá se leave jen jednou.
  listen(ws, onData, onLeave) {
    let gone = false;
    const leave = () => {
      if (gone) return;
      gone = true;
      this.heard.delete(ws);
      try { ws.close(1000); } catch {}
      onLeave();
      if (!this.heard.size) {
        clearInterval(this.watch);
        this.watch = null;
      }
    };
    this.heard.set(ws, { at: Date.now(), leave });
    ws.addEventListener('message', (e) => {
      const seen = this.heard.get(ws);
      if (seen) seen.at = Date.now();
      if (typeof e.data === 'string' || !e.data.byteLength || e.data.byteLength > MAX_MESSAGE) return;
      onData(new Uint8Array(e.data));
    });
    ws.addEventListener('close', leave);
    ws.addEventListener('error', leave);
    this.watch ??= setInterval(() => {
      for (const seen of [...this.heard.values()]) if (Date.now() - seen.at > SILENCE) seen.leave();
    }, 5000);
  }

  push(ws, data) {
    try { ws?.send(data); } catch { this.heard.get(ws)?.leave(); }
  }

  addHost(code, version) {
    const [ws, res] = open();
    this.host = ws;
    this.version = version;
    this.push(ws, packet({ kod: code }));
    this.listen(ws, (data) => {
      if (data[0] !== 254) return this.deliver(data[0], data.subarray(1));
      const view = new DataView(data.buffer, data.byteOffset, data.byteLength);
      for (let at = 1; at + 5 <= data.length;) {
        const end = at + 5 + view.getUint32(at + 1, true);
        if (end > data.length) break;
        this.deliver(data[at], data.subarray(at + 5, end));
        at = end;
      }
    }, () => {
      this.host = null;
      for (const g of [...this.guests.values()]) {
        this.push(g, packet({ konec: true }));
        this.heard.get(g)?.leave();
      }
    });
    return res;
  }

  deliver(to, data) {
    const out = new Uint8Array(data.length + 1);
    out[0] = 1;
    out.set(data, 1);
    if (to === 255) for (const g of [...this.guests.values()]) this.push(g, out);
    else if (this.guests.has(to)) this.push(this.guests.get(to), out);
  }

  addGuest() {
    const [ws, res] = open();
    let id = 1;
    while (this.guests.has(id)) id++;
    this.guests.set(id, ws);
    this.push(ws, packet({ vitej: id }));
    this.push(this.host, packet({ prisel: id }));
    this.listen(ws, (data) => {
      const out = new Uint8Array(data.length + 2);
      out[0] = 1;
      out[1] = id;
      out.set(data, 2);
      this.push(this.host, out);
    }, () => {
      this.guests.delete(id);
      this.push(this.host, packet({ odesel: id }));
    });
    return res;
  }
}

// Založí zkušební zápas, připojí hráče a změří cestu zprávy tam a zpět uvnitř Cloudflare.
async function selfTest(env) {
  const dial = async (path, code) => {
    const res = await enter(env, code, new Request('https://x' + path, { headers: { Upgrade: 'websocket' } }));
    const ws = res.webSocket;
    const queue = [];
    let wake = null;
    ws.binaryType = 'arraybuffer';
    ws.addEventListener('message', (e) => { queue.push(new Uint8Array(e.data)); wake?.(); });
    ws.accept();
    ws.next = async () => {
      if (!queue.length) await Promise.race([new Promise((ok) => { wake = ok; }), new Promise((_, bad) => setTimeout(() => bad(new Error('ticho')), 5000))]);
      return queue.shift();
    };
    return ws;
  };
  let a;
  let b;
  try {
    const code = newCode();
    a = await dial('/zalozit?v=zkouska', code);
    await a.next();
    b = await dial('/pripojit?v=zkouska', code);
    await b.next();
    await a.next();
    const from = Date.now();
    for (let i = 0; i < 20; i++) {
      a.send(new Uint8Array([255, i]));
      if ((await b.next())[1] !== i) throw new Error('jiná zpráva');
      b.send(new Uint8Array([i]));
      if ((await a.next())[2] !== i) throw new Error('jiná odpověď');
    }
    return { ok: true, tamAZpetMs: (Date.now() - from) / 20 };
  } catch (e) {
    return { ok: false, chyba: String(e.message) };
  } finally {
    a?.close();
    b?.close();
  }
}

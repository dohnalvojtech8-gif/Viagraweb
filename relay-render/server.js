// Prostředník: zápas běží na počítači zakladatele, server jen přeposílá zprávy
// mezi ním a ostatními hráči. O hře nic neví a nic neukládá.
//
// Adresy:  /zalozit?v=VERZE          zakladatel dostane kód zápasu
//          /pripojit?kod=KÓD&v=VERZE hráč se připojí k zápasu
//
// Zprávy od serveru začínají jedním bajtem:
//   0 + JSON         řízení: {kod}, {chyba}, {konec}, {prisel: číslo}, {odesel: číslo}
//   1 + číslo + data zakladateli od hráče s daným číslem
//   1 + data         hráči od zakladatele
// Zakladatel posílá: číslo hráče (255 = všem) + data, nebo balík
//   254 + opakovaně (číslo + délka uint32 LE + data). Hráč posílá rovnou data.
import http from 'node:http';
import { randomInt } from 'node:crypto';
import { WebSocketServer, WebSocket } from 'ws';

const PORT = Number(process.env.PORT || 10000);
const LETTERS = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
const MAX_ROOMS = 40;
const MAX_GUESTS = 9;
const MAX_MESSAGE = 256 * 1024;
const MAX_WAITING = 2 * 1024 * 1024; // kdo nestíhá přijímat, toho odpojíme
const rooms = new Map();
let sent = 0;

const server = http.createServer((req, res) => {
  res.setHeader('Content-Type', 'application/json; charset=utf-8');
  if (req.url === '/zkouska') {
    selfTest(req.headers.host).then((r) => res.end(JSON.stringify(r)));
    return;
  }
  const players = [...rooms.values()].reduce((n, r) => n + 1 + r.guests.size, 0);
  res.end(JSON.stringify({ ok: true, zapasu: rooms.size, hracu: players, odeslanoMB: Math.round(sent / 1e5) / 10 }));
});

const wss = new WebSocketServer({ server, maxPayload: MAX_MESSAGE, perMessageDeflate: false });

function control(ws, data) {
  push(ws, Buffer.concat([Buffer.from([0]), Buffer.from(JSON.stringify(data))]));
}

function push(ws, data) {
  if (ws.readyState !== WebSocket.OPEN) return;
  if (ws.bufferedAmount > MAX_WAITING) {
    ws.terminate();
    return;
  }
  sent += data.length;
  ws.send(data);
}

function refuse(ws, why) {
  control(ws, { chyba: why });
  ws.close(4000, 'odmitnuto');
}

function newCode() {
  for (;;) {
    let code = '';
    for (let i = 0; i < 5; i++) code += LETTERS[randomInt(LETTERS.length)];
    if (!rooms.has(code)) return code;
  }
}

wss.on('connection', (ws, req) => {
  ws.alive = true;
  ws.on('pong', () => { ws.alive = true; });
  ws.on('error', () => ws.terminate());
  const url = new URL(req.url, 'http://x');
  const version = (url.searchParams.get('v') || '').slice(0, 20);
  if (url.pathname === '/zalozit') host(ws, version);
  else if (url.pathname === '/pripojit') guest(ws, version, (url.searchParams.get('kod') || '').toUpperCase());
  else refuse(ws, 'adresa');
});

function host(ws, version) {
  if (rooms.size >= MAX_ROOMS) return refuse(ws, 'plno');
  const code = newCode();
  const room = { host: ws, guests: new Map(), version };
  rooms.set(code, room);
  control(ws, { kod: code });
  ws.on('message', (data) => {
    ws.alive = true;
    if (data.length < 1) return;
    if (data[0] !== 254) return deliver(room, data[0], data.subarray(1));
    for (let at = 1; at + 5 <= data.length;) {
      const end = at + 5 + data.readUInt32LE(at + 1);
      if (end > data.length) break;
      deliver(room, data[at], data.subarray(at + 5, end));
      at = end;
    }
  });
  ws.on('close', () => {
    rooms.delete(code);
    for (const g of room.guests.values()) {
      control(g, { konec: true });
      g.close(1000);
    }
  });
}

function deliver(room, to, data) {
  const out = Buffer.concat([Buffer.from([1]), data]);
  if (to === 255) for (const g of room.guests.values()) push(g, out);
  else if (room.guests.has(to)) push(room.guests.get(to), out);
}

function guest(ws, version, code) {
  const room = rooms.get(code);
  if (!room) return refuse(ws, 'kod');
  if (room.version !== version) return refuse(ws, 'verze');
  if (room.guests.size >= MAX_GUESTS) return refuse(ws, 'obsazeno');
  let id = 1;
  while (room.guests.has(id)) id++;
  room.guests.set(id, ws);
  control(ws, { vitej: id });
  control(room.host, { prisel: id });
  ws.on('message', (data) => {
    ws.alive = true;
    push(room.host, Buffer.concat([Buffer.from([1, id]), data]));
  });
  ws.on('close', () => {
    if (room.guests.get(id) === ws) room.guests.delete(id);
    control(room.host, { odesel: id });
  });
}

// Mrtvá spojení se poznají podle neodpovězeného pingu.
setInterval(() => {
  for (const ws of wss.clients) {
    if (!ws.alive) {
      ws.terminate();
      continue;
    }
    ws.alive = false;
    ws.ping();
  }
}, 15000).unref();

// Zkouška celé cesty přes veřejnou adresu: založí zápas, připojí hráče a změří odezvu.
async function selfTest(hostName) {
  const base = (/^(localhost|127\.)/.test(hostName) ? 'ws://' : 'wss://') + hostName;
  const open = [];
  const connect = (path) => {
    const ws = new WebSocket(base + path);
    open.push(ws);
    ws.queue = [];
    ws.on('message', (d) => (ws.wait ? ws.wait(d) : ws.queue.push(d)));
    ws.on('error', () => {});
    ws.next = () => new Promise((ok, bad) => {
      const t = setTimeout(() => bad(new Error('ticho')), 8000);
      ws.wait = (d) => { clearTimeout(t); ws.wait = null; ok(d); };
      if (ws.queue.length) ws.wait(ws.queue.shift());
    });
    return ws;
  };
  try {
    const a = connect('/zalozit?v=zkouska');
    const code = JSON.parse((await a.next()).subarray(1)).kod;
    const b = connect(`/pripojit?v=zkouska&kod=${code}`);
    await b.next();
    await a.next();
    const times = [];
    for (let i = 0; i < 20; i++) {
      const t = performance.now();
      a.send(Buffer.from([255, i, 7]));
      const got = await b.next();
      if (got[1] !== i) throw new Error('jiná zpráva');
      b.send(Buffer.from([i]));
      const back = await a.next();
      if (back[2] !== i) throw new Error('jiná odpověď');
      times.push(performance.now() - t);
    }
    times.sort((x, y) => x - y);
    return { ok: true, tamAZpetMs: Math.round(times[10]), nejhorsiMs: Math.round(times[19]) };
  } catch (e) {
    return { ok: false, chyba: String(e.message) };
  } finally {
    for (const ws of open) ws.close();
  }
}

server.listen(PORT, () => console.log(`Prostředník běží na portu ${PORT}`));

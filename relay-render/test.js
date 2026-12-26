// Zkouška prostředníka: npm test
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { WebSocket } from 'ws';

// Bez adresy zkouší místní server, s adresou (npm test -- 127.0.0.1:8787) cokoli jiného.
const PORT = 18080;
const where = process.argv[2] || `127.0.0.1:${PORT}`;
const child = process.argv[2] ? null : spawn(process.execPath, ['server.js'], { env: { ...process.env, PORT }, stdio: ['ignore', 'pipe', 'inherit'] });
if (child) await once(child.stdout, 'data');
let failed = 0;
const expect = (name, ok) => { console.log((ok ? 'OK    ' : 'CHYBA ') + name); if (!ok) failed++; };
const join = async (path) => {
  const ws = new WebSocket(`ws://${where}${path}`);
  ws.all = [];
  ws.on('message', (d) => ws.all.push(d));
  await once(ws, 'open');
  await new Promise((r) => setTimeout(r, 80));
  return ws;
};
const wait = () => new Promise((r) => setTimeout(r, 100));
const json = (d) => JSON.parse(d.subarray(1));

const host = await join('/zalozit?v=1');
const code = json(host.all[0]).kod;
expect('Zakladatel dostane kód', /^[A-Z0-9]{5}$/.test(code));
const wrong = await join('/pripojit?v=1&kod=XXXXX');
expect('Špatný kód se odmítne', json(wrong.all[0]).chyba === 'kod');
const old = await join(`/pripojit?v=0&kod=${code}`);
expect('Jiná verze hry se odmítne', json(old.all[0]).chyba === 'verze');
const guests = [];
for (let i = 0; i < 9; i++) guests.push(await join(`/pripojit?v=1&kod=${code.toLowerCase()}`));
expect('Připojí se devět hráčů', json(guests[8].all[0]).vitej === 9);
const full = await join(`/pripojit?v=1&kod=${code}`);
expect('Jedenáctý hráč už ne', json(full.all[0]).chyba === 'obsazeno');
host.send(Buffer.from([255, 42]));
host.send(Buffer.from([3, 43]));
guests[4].send(Buffer.from([44]));
await wait();
expect('Zpráva všem', guests.every((g) => g.all[1][0] === 1 && g.all[1][1] === 42));
expect('Zpráva jednomu', guests[2].all[2][1] === 43 && guests[3].all.length === 2);
expect('Zpráva zakladateli s číslem hráče', host.all.at(-1).equals(Buffer.from([1, 5, 44])));
const pack = (to, ...d) => { const b = Buffer.alloc(5 + d.length); b[0] = to; b.writeUInt32LE(d.length, 1); b.set(d, 5); return b; };
host.send(Buffer.concat([Buffer.from([254]), pack(1, 50, 51), pack(2, 52), pack(255, 53)]));
await wait();
expect('Balík se rozdělí', guests[0].all.at(-2).equals(Buffer.from([1, 50, 51])) && guests[1].all.at(-2)[1] === 52 && guests[8].all.at(-1)[1] === 53);
guests[4].close();
await wait();
expect('Zakladatel ví, kdo odešel', json(host.all.at(-1)).odesel === 5);
const again = await join(`/pripojit?v=1&kod=${code}`);
expect('Místo se uvolní', json(again.all[0]).vitej === 5);
host.close();
await wait();
expect('Konec zakladatele ukončí ostatní', json(guests[0].all.at(-1)).konec === true);
const self = await (await fetch(`http://${where}/zkouska`)).json();
expect('Zkouška celé cesty', self.ok);
child?.kill();
console.log(`Hotovo, chyb: ${failed}`);
process.exit(failed ? 1 : 0);

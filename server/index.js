// Volt Derby server: serves the game and runs every online match (server-authoritative, 60 ticks a second).
import http from 'node:http';
import { readFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { WebSocketServer } from 'ws';
import { GameRoom } from '../public/shared/gameroom.js';

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', 'public');
const TYPES = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.css': 'text/css; charset=utf-8', '.png': 'image/png', '.svg': 'image/svg+xml' };
const MAX_ROOMS = 200, CODE = 'abcdefghjkmnpqrstuvwxyz23456789';

export function startServer(port = Number(process.env.PORT) || 3000) {
  const server = http.createServer(async (q, r) => {
    try {
      const p = path.normalize(decodeURIComponent(new URL(q.url, 'http://x').pathname));
      const f = path.join(ROOT, p.endsWith('/') ? p + 'index.html' : p);
      if (!f.startsWith(ROOT + path.sep)) throw new Error('outside root');
      const body = await readFile(f);
      r.writeHead(200, { 'content-type': TYPES[path.extname(f)] || 'application/octet-stream', 'cache-control': 'no-cache', 'x-content-type-options': 'nosniff' }); r.end(body);
    } catch { r.writeHead(404, { 'content-type': 'text/plain' }); r.end('Not found'); }
  });
  const wss = new WebSocketServer({ server, path: '/play', maxPayload: 4096 });
  const rooms = new Map(), clients = new Map(); let ids = 0;
  const send = (c, o) => { if (c.ws.readyState === 1 && c.ws.bufferedAmount < 65536) c.ws.send(JSON.stringify(o)); };
  const quit = (c) => { const r = c.room; if (!r) return; r.leave(c.id); c.room = null; if (!r.members.size) rooms.delete(r.code); };
  const open = (mode, kind) => { if (rooms.size >= MAX_ROOMS) return null; let code; do code = Array.from({ length: 4 }, () => CODE[Math.floor(Math.random() * CODE.length)]).join(''); while (rooms.has(code)); const r = new GameRoom({ code, mode, kind }); rooms.set(code, r); return r; };
  const enter = (c, r, hello) => { quit(c); if (!r.join(c.id, hello && typeof hello === 'object' ? hello : {})) return send(c, { error: `Room ${r.code.toUpperCase()} is full.` }); c.room = r; c.rev = 0; };

  wss.on('connection', (ws) => {
    const c = { ws, id: 'p' + (++ids), room: null, rev: 0, budget: 240 }; clients.set(c.id, c); send(c, { id: c.id });
    ws.on('error', () => {});
    ws.on('close', () => { quit(c); clients.delete(c.id); });
    ws.on('message', (raw) => {
      if (--c.budget < 0) { if (c.budget < -600) ws.terminate(); return; }
      let d; try { d = JSON.parse(raw); } catch { return; }
      if (!d || typeof d !== 'object') return;
      const mode = (m) => (m === '1v1' ? '1v1' : '2v2');
      if (d.i) c.room?.input(c.id, d.i);
      else if (d.act) c.room?.act(c.id, d.act, d.v);
      else if (d.quick || d.create) {
        const r = (d.quick && [...rooms.values()].find((q) => q.kind === 'quick' && q.mode === mode(d.quick) && !q.full && q !== c.room)) || open(mode(d.quick || d.create), d.quick ? 'quick' : 'private');
        if (r) enter(c, r, d.hello); else send(c, { error: 'The server is full right now. Try again soon.' });
      } else if (d.join) { const r = rooms.get(String(d.join).toLowerCase()); if (r) enter(c, r, d.hello); else send(c, { error: `No room with the code ${String(d.join).slice(0, 4).toUpperCase()}. Check it with the host.` }); }
    });
  });

  let last = performance.now(), acc = 0, n = 0;
  const loop = setInterval(() => {
    const now = performance.now(); acc = Math.min(acc + now - last, 250); last = now;
    let sent = false;
    while (acc >= 1000 / 60) { acc -= 1000 / 60; n++; for (const r of rooms.values()) { r.tick(); if (r.sim) r.sim.ev.length = 0; } if (n % 2 === 0) sent = true; if (n % 60 === 0) for (const c of clients.values()) c.budget = Math.min(240, c.budget + 120); }
    if (!sent) return;
    const cache = new Map();
    for (const c of clients.values()) {
      const r = c.room; if (!r) continue;
      if (c.rev !== r.rev) { c.rev = r.rev; send(c, { meta: r.meta() }); }
      if (!cache.has(r)) cache.set(r, JSON.stringify({ snap: r.snap() }));
      if (c.ws.readyState === 1 && c.ws.bufferedAmount < 65536) c.ws.send(cache.get(r));
    }
  }, 8);
  return new Promise((ok) => server.listen(port, () => ok({ port: server.address().port, rooms, close: () => { clearInterval(loop); for (const c of clients.values()) c.ws.terminate(); wss.close(); server.close(); } })));
}
if (process.argv[1] === fileURLToPath(import.meta.url)) startServer().then((s) => console.log(`Volt Derby is running: http://localhost:${s.port}`));

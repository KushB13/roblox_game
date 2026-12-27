import test from 'node:test';
import assert from 'node:assert/strict';
import WebSocket from 'ws';
import { startServer } from '../server/index.js';

const client = (port) => new Promise((ok) => { const w = new WebSocket(`ws://localhost:${port}/play`), c = { w, snaps: 0, send: (o) => w.send(JSON.stringify(o)) }; w.on('message', (m) => { const d = JSON.parse(m); if (d.id) { c.id = d.id; ok(c); } if (d.meta) c.meta = d.meta; if (d.snap) { c.snap = d.snap; c.snaps++; } if (d.error) c.error = d.error; }); });
const until = async (f) => { for (let i = 0; i < 400; i++) { if (f()) return; await new Promise((r) => setTimeout(r, 20)); } assert.fail('timed out: ' + f); };

test('two players share a private room and drive in the same match', async () => {
  const s = await startServer(0), a = await client(s.port), b = await client(s.port);
  try {
    a.send({ create: '2v2', hello: { name: 'Ana' } }); await until(() => a.meta);
    b.send({ join: 'zzzz', hello: {} }); await until(() => b.error);
    b.send({ join: a.meta.code.toUpperCase(), hello: { name: 'Bo' } }); await until(() => a.meta.mem.length === 2);
    b.send({ act: 'start' }); await new Promise((r) => setTimeout(r, 100)); assert.equal(a.snap.st, 'lobby', 'only the host starts');
    a.send({ act: 'start' }); await until(() => a.snap.p === 'play' && b.snap.p === 'play');
    const seat = b.meta.seats.findIndex((q) => q.id === b.id), x = b.snap.d.c[seat][0];
    for (let n = 1; n < 50; n++) { b.send({ i: [[n, -1, 0, 0]] }); await new Promise((r) => setTimeout(r, 16)); }
    assert.ok(b.snap.a[b.id] > 20); assert.ok(a.snap.d.c[seat][0] < x - 10, 'the other player sees the car move');
    b.w.close(); await until(() => a.meta.mem.length === 1); assert.ok(a.meta.seats[seat].bot);
  } finally { s.close(); }
});
test('quick match pairs players and the server only serves public files', async () => {
  const s = await startServer(0), a = await client(s.port), b = await client(s.port);
  try {
    a.send({ quick: '1v1', hello: {} }); await until(() => a.meta); b.send({ quick: '1v1', hello: {} }); await until(() => a.snap?.st === 'match' && b.snap?.st === 'match');
    assert.equal(a.meta.code, b.meta.code);
    assert.equal((await fetch(`http://localhost:${s.port}/`)).status, 200); assert.equal((await fetch(`http://localhost:${s.port}/..%2fpackage.json`)).status, 404);
  } finally { s.close(); }
});

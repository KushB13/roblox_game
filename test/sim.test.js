import test from 'node:test';
import assert from 'node:assert/strict';
import { A, T, makeSim, step, encode, decode } from '../public/shared/sim.js';
import { GameRoom } from '../public/shared/gameroom.js';

const lone = () => { const s = makeSim(1); s.ball.out = 1; return s; };
const run = (s, n, i) => { for (let k = 0; k < n; k++) { Object.assign(s.cars[0].in, { x: 0, y: 0, j: 0, b: 0, r: 0 }, i); step(s); } return s.cars[0]; };
const peak = (s, n, i) => { let m = 0; for (let k = 0; k < n; k++) m = Math.max(m, run(s, 1, i).y); return m; };

test('double jump goes higher than a single jump and works once', () => {
  const a = lone(); run(a, 12, { j: 1 }); const one = peak(a, 60, {});
  const b = lone(); run(b, 12, { j: 1 }); run(b, 3, {}); run(b, 1, { j: 1 }); assert.ok(b.ev.some((e) => e.t === 'double')); const two = peak(b, 60, {});
  assert.ok(two > one + 5, `${one} then ${two}`);
  const c = lone(); run(c, 5, { j: 1 }); run(c, 2, {}); run(c, 1, { j: 1 }); run(c, 2, {}); run(c, 1, { j: 1 }); assert.equal(c.ev.filter((e) => e.t === 'double').length, 1);
});
test('jump with a direction flips, and landing restores it', () => {
  const s = lone(); run(s, 5, { j: 1 }); run(s, 2, {}); const v = s.cars[0].vx; const c = run(s, 1, { j: 1, x: 1 });
  assert.ok(c.vx - v > 25); assert.equal(c.dj, 0); run(s, 200, {}); assert.equal(c.g, 1); assert.equal(c.dj, 1);
});
test('boost drains in the air and refills on the ground without pickups', () => {
  const s = lone(); run(s, 8, { j: 1 }); const c = run(s, 50, { b: 1, y: 1 }); assert.ok(c.b < 80 && !c.g); const low = c.b; run(s, 10, {}); assert.ok(c.b <= low);
  run(s, 400, {}); assert.equal(c.g, 1); assert.equal(c.b, 100);
});
test('a car can fly to the roof area and stays inside the arena', () => {
  const s = lone(); run(s, 12, { j: 1 }); assert.ok(peak(s, 120, { b: 1, y: 1 }) > 40);
  for (let k = 0; k < 4000; k++) { const c = run(s, 1, { x: Math.sin(k / 40), y: Math.cos(k / 27), j: k % 31 < 4 ? 1 : 0, b: k % 90 < 50 ? 1 : 0 }); assert.ok(Math.abs(c.x) < A.W + A.POCKET + 1 && c.y > 0 && c.y < A.H, `${c.x},${c.y}`); }
});
test('wheels on the ball give the flip back', () => {
  const s = makeSim(1), c = s.cars[0]; Object.assign(s.ball, { x: 0, y: 30, vx: 0, vy: 0 }); Object.assign(c, { x: 0, y: 37, g: 0, dj: 0, jd: 1, at: 1, vy: -10 }); run(s, 12, {}); assert.ok(s.ev.some((e) => e.t === 'reset'));
});
test('a flip hits the ball harder than driving into it', () => {
  const go = (flip) => { const s = makeSim(1), c = s.cars[0]; Object.assign(s.ball, { x: 0, y: 5 }); Object.assign(c, { x: -13, vx: 50 }); if (flip) Object.assign(c, { x: -9, y: 4, g: 0, jd: 1, at: .1, jt: 9 }); let m = 0; for (let k = 0; k < 20; k++) { run(s, 1, { x: 1, j: flip ? 1 : 0 }); m = Math.max(m, s.ball.vx); } return m; };
  assert.ok(go(1) > go(0) + 15);
});
test('snapshots round-trip and prediction matches the authority', () => {
  const g = new GameRoom({}); g.join('a', {}); g.start(); let n = 0; const r = makeSim(4);
  while (g.phase !== 'play') g.tick();
  for (let k = 0; k < 90; k++) { g.input('a', [[++n, 1, 0, k % 20 < 5 ? 1 : 0]]); g.tick(); }
  decode(r, JSON.parse(JSON.stringify(encode(g.sim)))); for (let k = 0; k < 6; k++) { step(r); step(g.sim); }
  g.sim.cars.forEach((c, i) => assert.ok(Math.hypot(c.x - r.cars[i].x, c.y - r.cars[i].y) < 0.1));
});
test('2v2 seats one bot with the player and two against, plays to an end', () => {
  const g = new GameRoom({ mode: '2v2' }); g.join('a', {}); g.start();
  assert.deepEqual(g.seats.map((s) => [s.team, !!s.bot]), [[0, false], [0, true], [1, true], [1, true]]);
  let k = 0; while (g.phase !== 'over' && k++ < 60 * 900) { g.tick(); g.sim.ev.length = 0; } assert.equal(g.phase, 'over'); assert.notEqual(g.score[0], g.score[1]);
});
test('bad input is rejected and leavers are replaced by bots', () => {
  const g = new GameRoom({}); g.join('a', { name: '<b>x</b>', load: { body: 'nope' } }); g.join('b', {}); g.start();
  assert.ok(!/[<>]/.test(g.members.get('a').name));
  g.input('a', [[1, NaN, 1e9, 99], 'x', null, [1.5, 0, 0, 0]]); g.input('a', 'junk'); for (let i = 0; i < 300; i++) g.tick();
  assert.ok(Number.isFinite(g.sim.cars[0].x)); g.leave('b'); assert.equal(g.seats.filter((s) => s.id).length, 1); assert.ok(g.join('c', {})); assert.equal(g.seats.filter((s) => s.id).length, 2);
});
test('constants keep a clean goal mouth', () => assert.ok(A.TOP - A.LIP > 16 && T.boostMax > T.drive));

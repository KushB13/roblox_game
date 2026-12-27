// Bot driver: reads the sim, returns the same input a player would send.
import { A, T, wrap, forecast, step, goalOf } from './sim.js';

export const SKILL = {
  rookie: { every: 9, err: 5, reach: 13, boost: 0.35, flip: 0.35, speed: 0.72, look: 0, name: 'Rookie' },
  pro: { every: 5, err: 2.4, reach: 30, boost: 0.75, flip: 0.75, speed: 0.95, look: 36, plan: 16, fuzz: 50, focus: 0.25, name: 'Pro' },
  ace: { every: 2, err: 0.8, reach: 50, boost: 1, flip: 1, speed: 1, look: 48, plan: 10, fuzz: 18, focus: 0.6, name: 'Ace' },
};
const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);

function path(s) {
  if (!s._fc || s.tick - s._fcT >= 4 || s.tick < s._fcT) { s._fc = forecast(s.ball, 150, 3); s._fcT = s.tick; }
  return s._fc;
}
const eta = (c, b, d) => (c.dead > 0 ? 9 : 0) + Math.hypot(b.x - c.x, (b.y - c.y) * 0.6) / 60 + ((c.x - b.x) * d > 0 ? 0.9 : 0) + (c.g ? 0 : 0.15);

/** Rookie follows simple rules. Pro and Ace also simulate a set of moves and take the best one. */
export function think(s, i, m, skillName, rnd = Math.random) {
  const k = SKILL[skillName] || SKILL.pro, c = s.cars[i], b = s.ball;
  if (!k.look || c.dead > 0 || b.out) return rules(s, i, m, skillName, rnd);
  const d = c.team ? -1 : 1, e = eta(c, b, d), mate = s.cars.find((o) => o.team === c.team && o !== c);
  const busy = c.g && mate && eta(mate, b, d) + 0.05 < e && Math.hypot(b.x - c.x, b.y - c.y) > 16 && b.x * d > -40;
  // Focus is how often a bot plays at its best, re-rolled about once a second
  if (!(s.tick < m.ft && s.tick >= m.ft - 70)) { m.ft = s.tick + 70; m.on = rnd() < k.focus; }
  if (busy || !m.on) { m.plan = null; return rules(s, i, m, skillName, rnd); }
  if (!m.plan || s.tick >= m.pt || s.tick < m.p0) {
    const old = m.plan && { p: m.plan, at: s.tick - m.p0 };
    let best = -1e9, pick = null;
    const list = PLANS.map((p) => ({ p, at: 0 })); if (old) list.push(old);
    for (const q of list) {
      const v = rollout(s, i, q, k.look, d) + (rnd() - 0.5) * k.fuzz + (q === old ? 4 : 0);
      if (v > best) { best = v; pick = q; }
    }
    m.plan = pick.p; m.p0 = s.tick - pick.at; m.pt = s.tick + k.plan;
  }
  return act(m.plan, s.tick - m.p0, c, b, d);
}

// A plan: drive direction (or 'ball'), boost, take-off tick, flip tick, and how far behind the ball to aim
const PLANS = [];
for (const go of ['ball', 'back']) for (const b of [0, 1]) PLANS.push({ go, b, up: -1, flip: -1 });
for (const up of [0, 8, 18]) for (const flip of [-1, 9, 17, 28]) PLANS.push({ go: 'ball', b: 1, up, flip, off: 3.5 });
for (const flip of [9, 17]) PLANS.push({ go: 'ball', b: 0, up: 0, flip, off: 1 });
PLANS.push({ go: 'back', b: 1, up: 0, flip: -1 }, { go: 'back', b: 0, up: 0, flip: 14 }, { go: 'ball', b: 1, up: 0, flip: -1, off: 0, hold: 3 });
const io = { x: 0, y: 0, j: 0, b: 0, r: 0 };

function act(p, t, c, b, d) {
  const o = { ...io };
  const tx = p.go === 'back' ? Math.max(-A.W + 8, Math.min(A.W - 8, b.x - d * 24)) : b.x + b.vx * 0.12 - d * (p.off ?? 3), dx = tx - c.x;
  if (c.g) {
    if (c.ny < 0.6 && c.ny > -0.3 && p.go === 'back') o.y = -1; else if (Math.abs(dx) > 2) o.x = Math.sign(dx);
    o.b = p.b && Math.sign(dx) === c.f && Math.abs(dx) > 6 && c.b > 3 ? 1 : 0;
  } else {
    const ty = b.y + b.vy * 0.12 - 1.5, vx = dx - c.vx * 0.16, vy = ty - c.y - c.vy * 0.16 + 7, h = Math.hypot(vx, vy) || 1;
    if (p.go === 'back' || (b.y < 9 && c.y < 11 && p.up < 0)) { o.x = c.f; o.y = 0.1; }
    else { o.x = vx / h; o.y = vy / h; o.b = p.b && c.b > 2 && Math.abs(wrap(Math.atan2(vy, vx) - c.a)) < 0.7 ? 1 : 0; }
  }
  if (p.up >= 0 && t >= p.up) {
    const q = t - p.up;
    if (q < (p.hold || (p.flip > 0 ? Math.min(12, p.flip - 3) : 12))) o.j = 1;
    if (p.flip > 0 && q >= p.flip && q < p.flip + 3) { const x = p.go === 'back' ? tx - c.x : b.x - c.x, y = p.go === 'back' ? 0 : b.y - c.y, h = Math.hypot(x, y) || 1; o.x = x / h; o.y = y / h; o.j = 1; o.b = 0; }
  }
  return o;
}
const W = { tick: 0, cars: [], ball: {}, ev: [], quiet: true };
function rollout(s, i, q, look, d) {
  W.cars = s.cars.map((c) => ({ ...c, in: c.in })); W.ball = { ...s.ball }; W.tick = 0;
  const me = W.cars[i], b = W.ball; let near = 99;
  for (let t = 0; t < look; t++) {
    me.in = act(q.p, q.at + t, me, b, d); step(W);
    const g = goalOf(b); if (g) return (g === me.team + 1 ? 1 : -1) * (1000 - t * 4);
    near = Math.min(near, Math.hypot(b.x - me.x, b.y - me.y));
  }
  const f = forecast(b, 80, 200);
  let v = (b.x + b.vx * 0.55) * d - near * 1.5 - Math.hypot(b.x - me.x, b.y - me.y) * 0.25 + me.b * 0.06;
  if (f.goal) v += (f.goal === me.team + 1 ? 1 : -1) * (330 - f.goalT * 60);
  if ((me.x - b.x) * d > 0) v -= 26;                          // stay between the ball and our own goal
  if (!me.g) v -= 5;
  return v;
}

function rules(s, i, m, skillName, rnd) {
  const k = SKILL[skillName] || SKILL.pro, c = s.cars[i], b = s.ball;
  if (m.seq) return runSeq(c, b, m);
  if (m.last && s.tick - m.t < k.every && s.tick >= m.t) return m.last;
  m.t = s.tick;
  const out = { x: 0, y: 0, j: 0, b: 0, r: 0 };
  m.last = out;
  if (c.dead > 0) return out;
  const d = c.team ? -1 : 1, home = -d * A.W;
  if (!m.errT || s.tick > m.errT) { m.errT = s.tick + 40; m.ex = (rnd() * 2 - 1) * k.err; m.ey = (rnd() * 2 - 1) * k.err; m.lazy = rnd() > k.boost; m.flip = rnd() < k.flip; }

  if (b.out) return face(c, out);
  const fc = path(s);
  const mates = s.cars.filter((o) => o.team === c.team);
  const mine = eta(c, b, d) - (m.lead ? 0.15 : 0);
  const lead = mates.every((o) => o === c || mine < eta(o, b, d) || (mine === eta(o, b, d) && c.i < o.i));
  m.lead = lead;
  const danger = fc.goal && fc.goal !== c.team + 1;

  // Pick the earliest point of the forecast this car can reach
  let p = null;
  for (const q of fc) {
    if (q.y > k.reach + 4 || Math.abs(q.x) > A.W + 2) continue;
    const need = Math.abs(q.x - d * 4 - c.x) / (62 * k.speed) + Math.max(0, q.y - 8) / 34 + (c.f * (q.x - c.x) < 0 && c.g ? 0.25 : 0);
    if (need <= q.t) { p = q; break; }
  }
  if (!p) p = fc[fc.length - 1] || { x: b.x, y: b.y, t: 0.5 };

  if (!lead && !danger) {
    // Rotate behind the play and keep the goal covered
    const tx = clamp(b.x - d * 38, -A.W + 14, A.W - 14);
    const hx = d * (b.x) < -20 ? home + d * 13 : tx;
    return drive(c, out, hx, Math.abs(hx - c.x) > 45 && !m.lazy, k);
  }

  const dx = p.x - c.x, wrong = (c.x - p.x) * d > -1.5;
  if (!c.g) return aerial(c, b, p, d, out, m, k);

  if (wrong && !(danger && Math.abs(dx) < 12)) {
    // Ball is behind us: get goal-side first, hopping over it when it is low
    return drive(c, out, p.x - d * 16, !m.lazy && Math.abs(dx) > 10, k);
  }
  const close = Math.hypot(b.x - c.x, b.y - c.y), vy = b.vy, rise = b.y - c.y;
  const closing = (c.vx - b.vx) * Math.sign(b.x - c.x);
  const lined = Math.sign(b.x - c.x) === c.f;
  if (rise > 6 && p.y > 8.5 && p.y < k.reach) {
    // Take off for a jump shot or an aerial
    const tUp = Math.max(0.12, (p.y - 6) / 36), ready = p.t <= tUp + 0.35 && Math.abs(dx) < 10 + p.t * 62;
    if (ready && c.b > (p.y > 20 ? 35 : 0)) { m.seq = 'up'; m.st = 0; m.hold = clamp((p.y - 6) / 60, 0.05, 0.2); return runSeq(c, b, m); }
  } else if (lined && close < 13 && close > 7 && closing > 8 && b.y < 9 && m.flip && Math.abs(vy) < 25) {
    m.seq = 'flip'; m.st = 0; m.fy = 0.45; return runSeq(c, b, m);
  }
  const lead2 = p.x - d * (b.y > 8 ? 5 : 3) + m.ex * 0.4;
  return drive(c, out, lead2, !m.lazy && (Math.abs(dx) > 14 || danger) && lined, k);
}

function runSeq(c, b, m) {
  const o = { x: c.f, y: 0, j: 0, b: 0, r: 0 };
  m.st++;
  const h = Math.hypot(b.x - c.x, b.y - c.y) || 1, tx = (b.x - c.x) / h, ty = (b.y - c.y) / h;
  if (m.seq === 'up') {
    o.x = tx; o.y = ty; o.j = 1;
    if (m.st > m.hold * 60 + 2) { m.seq = null; m.last = null; o.j = 0; }
  } else {
    if (m.st <= 3) { o.j = 1; o.x = tx; }
    else if (m.st <= 5) o.x = tx;
    else { o.j = 1; o.x = tx; o.y = Math.max(ty, m.fy * 0.6); if (m.st > 7) { m.seq = null; m.last = null; } }
  }
  return o;
}
function face(c, o) { if (!c.g) { o.x = c.f; o.y = c.vy < -5 ? 0.05 : 0.15; } return o; }

function drive(c, o, tx, boost, k) {
  const dx = tx - c.x;
  if (!c.g) return face(c, o);
  if (c.ny < 0.6) { o.y = c.ny < -0.3 ? 0 : -1; if (c.ny < -0.3 && Math.abs(dx) > 8) o.x = Math.sign(dx); return o; }
  if (Math.abs(dx) > 4) o.x = Math.sign(dx) * (Math.abs(dx) < 10 && Math.abs(c.vx) > 25 && c.vx * dx > 0 ? 0.3 : k.speed);
  if (Math.abs(dx) < 14 && c.vx * dx > 0 && Math.abs(c.vx) > Math.abs(dx) * 3.2) o.x = -Math.sign(dx);
  if (boost && c.f === Math.sign(dx) && Math.abs(c.vx) < T.boostMax - 3 && c.b > 8) o.b = 1;
  return o;
}

function aerial(c, b, p, d, o, m, k) {
  const h = Math.hypot(b.x - c.x, b.y - c.y) || 1;
  if (b.y < 8 && c.y < 12) return face(c, o);
  if (h < 8.6 && c.dj && (!c.jd || c.at < T.dodgeWindow) && m.flip && (b.x - c.x) * d > -2) {
    if (c.pj) { o.x = (b.x - c.x) / h; o.y = (b.y - c.y) / h; return o; }
    o.x = (b.x - c.x) / h; o.y = (b.y - c.y) / h; o.j = 1; m.last = null;
    return o;
  }
  // Steer the velocity, not the position, and allow for gravity
  const t = clamp(p.t, 0.18, 1.4), ax = (p.x - d * 3 + m.ex * 0.5 - c.x - c.vx * t) * 2 / (t * t), ay = (p.y - 1.5 + m.ey * 0.4 - c.y - c.vy * t) * 2 / (t * t) + T.gravity;
  const q = Math.hypot(ax, ay) || 1;
  if (c.b < 4 || p.y > k.reach + 6 || (c.vy < -12 && c.y < 10)) return face(c, o);
  o.x = ax / q; o.y = ay / q;
  if (q > 24 && Math.abs(wrap(Math.atan2(ay, ax) - c.a)) < 0.6 && k.reach > 14) o.b = 1;
  return o;
}

// Deterministic 2D physics. Runs unchanged in the browser, in a hosting page and on the Node server.
// Units: 1 unit is roughly 0.5 m. x grows to the right, y grows up, the floor is y = 0.
export const DT = 1 / 60;
export const A = { W: 75, H: 56, RAMP: 17.07, RAMPX: 75 - 12.07, LIP: 5, TOP: 23, POCKET: 13, RT: 12 };
export const BALL_R = 4;
export const CAR = { hl: 3.7, lo: -1.55, hi: 1.35, ride: 1.6 };
export const T = {
  gravity: 42, ballGravity: 36, drive: 52, boostMax: 84, flipMax: 94, over: 76,
  accel: 80, brake: 150, coast: 28, boostAcc: 64, jump: 20, hold: 95, holdT: 0.2,
  dodge: 32, dodgeT: 0.56, dodgeWindow: 1.5, use: 34, refill: 85, ballMax: 128, bounce: 0.64,
};
// Numeric per-car state, in wire order.
export const CF = ['x', 'y', 'vx', 'vy', 'a', 'w', 'b', 'f', 'g', 'nx', 'ny', 'dj', 'jd', 'at', 'jt', 'fl', 'fs', 'dead', 'hc', 'pj', 'pr', 'cd', 'bo', 'rf'];
export const BF = ['x', 'y', 'vx', 'vy', 'a', 'w', 'out', 'safe'];
export const NOIN = Object.freeze({ x: 0, y: 0, j: 0, b: 0, r: 0 });

const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);
export const wrap = (a) => { a = (a + Math.PI) % (2 * Math.PI); return a < 0 ? a + Math.PI : a - Math.PI; };

const SPAWN = { 2: [[-44, 1], [44, -1]], 4: [[-40, 1], [-58, 1], [40, -1], [58, -1]] };

export function makeSim(n) {
  const s = { tick: 0, cars: [], ball: {}, ev: [], quiet: false };
  for (let i = 0; i < n; i++) s.cars.push({ i, team: i < n / 2 ? 0 : 1, in: { ...NOIN } });
  if (n === 1) s.cars[0].team = 0;
  kickoff(s);
  return s;
}
export function placeCar(c, x, f) {
  Object.assign(c, { x, y: CAR.ride, vx: 0, vy: 0, a: f > 0 ? 0 : Math.PI, w: 0, b: 100, f, g: 1, nx: 0, ny: 1, dj: 1, jd: 0, at: 0, jt: 9, fl: 0, fs: 0, dead: 0, hc: 0, pj: 0, pr: 0, cd: 0, bo: 0, rf: 0 });
}
export function kickoff(s) {
  const sp = SPAWN[s.cars.length] || [[-30, 1]];
  s.cars.forEach((c, i) => placeCar(c, sp[i][0], sp[i][1]));
  s.ball = { x: 0, y: 16, vx: 0, vy: 0, a: 0, w: 0, out: 0, safe: 2.5 };   // no wrecks for 2.5 s after a kickoff
}

// Every boundary near (x, y): calls cb(distance, nx, ny, isPoint).
export function surfaces(x, y, cb) {
  const s = x < 0 ? -1 : 1, ax = x * s;
  if (ax > A.W) {
    cb(y - A.LIP, 0, 1, 0); cb(A.TOP - y, 0, -1, 0); cb(A.W + A.POCKET - ax, -s, 0, 0);
    return;
  }
  if (ax <= A.RAMPX) cb(y, 0, 1, 0);
  else {
    const dx = ax - A.RAMPX, dy = A.RAMP - y;
    if (dy > 0 && dx <= dy) { const h = Math.hypot(dx, dy) || 1; cb(A.RAMP - h, -dx / h * s, dy / h, 0); }
    else { const px = ax - A.W, py = y - A.LIP, h = Math.hypot(px, py) || 1; cb(h, px / h * s, py / h, 1); }
  }
  const cx = A.W - A.RT, cy = A.H - A.RT;
  if (ax > cx && y > cy) { const dx = ax - cx, dy = y - cy, h = Math.hypot(dx, dy) || 1; cb(A.RT - h, -dx / h * s, -dy / h, 0); }
  else {
    if (y >= A.TOP) cb(A.W - ax, -s, 0, 0);
    else { const px = ax - A.W, py = y - A.TOP, h = Math.hypot(px, py) || 1; cb(h, px / h * s, py / h, 1); }
    cb(A.H - y, 0, -1, 0);
  }
}
const near = { d: 0, nx: 0, ny: 0, p: 0 };
function nearest(x, y) {
  near.d = 1e9;
  surfaces(x, y, (d, nx, ny, p) => { if (d < near.d) { near.d = d; near.nx = nx; near.ny = ny; near.p = p; } });
  return near;
}
const emit = (s, t, o) => { if (!s.quiet) s.ev.push({ t, ...o }); };

function ground(c, nx, ny) {
  c.g = 1; c.nx = nx; c.ny = ny; c.dj = 1; c.jd = 0; c.at = 0; c.fl = 0; c.w = 0; c.rf = 0;
  c.a = Math.atan2(-nx * c.f, ny * c.f);
}
function leave(c) { c.g = 0; c.at = 0; }

function stepCar(s, c, dt) {
  const i = c.in;
  if (c.dead > 0) {
    c.dead -= dt;
    if (c.dead <= 0) { placeCar(c, c.team ? 62 : -62, c.team ? -1 : 1); emit(s, 'spawn', { c: c.i, x: c.x, y: c.y }); }
    return;
  }
  const jump = i.j && !c.pj, roll = i.r && !c.pr;
  c.pj = i.j ? 1 : 0; c.pr = i.r ? 1 : 0;
  c.hc = Math.max(0, c.hc - dt); c.cd = Math.max(0, c.cd - dt);
  const mag = Math.min(1, Math.hypot(i.x, i.y));
  c.bo = i.b && c.b > 0 ? 1 : 0;
  if (c.bo) c.b = Math.max(0, c.b - T.use * dt);

  if (c.g) {
    if (!c.bo) c.b = Math.min(100, c.b + T.refill * dt);     // boost recharges on any surface
    let tx = c.ny, ty = -c.nx, v = c.vx * tx + c.vy * ty;
    let th = i.x * tx + i.y * ty;
    if (Math.abs(th) < 0.35) th = mag > 0.4 && i.x * c.nx + i.y * c.ny < -0.5 && c.ny < 0.95 ? (Math.abs(v) > 2 ? Math.sign(v) : c.f) : 0;
    if (th) {
      const d = Math.sign(th);
      if (d !== c.f && v * d > -14) { c.f = d; emit(s, 'turn', { c: c.i }); }
      if (v * d < 0) v += d * T.brake * dt;
      else if (Math.abs(v) < T.drive) v = d * Math.min(T.drive, Math.abs(v) + T.accel * (1.15 - Math.abs(v) / T.drive) * dt * Math.abs(th) + 2 * dt);
    } else if (!c.bo) v -= Math.sign(v) * Math.min(Math.abs(v), T.coast * dt);
    if (c.bo) v += c.f * T.boostAcc * dt;
    if (Math.abs(v) > T.drive && !c.bo) v -= Math.sign(v) * 12 * dt;
    v = clamp(v - T.gravity * ty * dt * 0.7, -T.boostMax, T.boostMax);
    if (jump) {
      c.vx = tx * v + c.nx * T.jump; c.vy = ty * v + c.ny * T.jump;
      leave(c); c.jd = 1; c.jt = 0; c.cd = 0.1;
      emit(s, 'jump', { c: c.i, x: c.x, y: c.y });
      c.x += c.vx * dt; c.y += c.vy * dt;
      return;
    }
    c.x += tx * v * dt; c.y += ty * v * dt;
    const n = nearest(c.x, c.y);
    const slow = Math.abs(v) < 12 && c.ny < 0.35 && !th;
    const drop = c.ny < -0.5 && Math.abs(v) < 22;
    if (n.d > CAR.ride + 0.7 || (n.p && Math.abs(v) > 14) || slow || drop) {
      c.vx = tx * v + (slow || drop ? c.nx * 6 : 0); c.vy = ty * v + (slow || drop ? c.ny * 6 : 0);
      leave(c); c.cd = 0.12;
      return;
    }
    const k = CAR.ride - n.d;
    c.x += n.nx * k; c.y += n.ny * k;
    c.nx = n.nx; c.ny = n.ny;
    c.vx = c.ny * v; c.vy = -c.nx * v;
    c.a = Math.atan2(-c.nx * c.f, c.ny * c.f);
    return;
  }

  // Airborne
  c.at += dt;
  let g = T.gravity;
  if (c.jd && c.jt < T.holdT) {
    if (i.j) { c.vx += c.nx * T.hold * dt; c.vy += c.ny * T.hold * dt; c.jt += dt; } else c.jt = 9;
  }
  if (jump && c.dj && (!c.jd || c.at < T.dodgeWindow)) {
    c.dj = 0; c.jt = 9;
    if (mag > 0.4) {
      const dx = i.x / mag, dy = i.y / mag;
      if (c.vy < 0 && dy > -0.3) c.vy *= 0.25;
      c.vx += dx * T.dodge; c.vy += dy * T.dodge * 0.8;
      c.fl = T.dodgeT; c.fs = Math.abs(dx) > 0.25 ? -Math.sign(dx) : c.f;
      emit(s, 'flip', { c: c.i, x: c.x, y: c.y });
    } else {
      const ux = -Math.sin(c.a) * c.f, uy = Math.cos(c.a) * c.f;
      if (c.vy < 0 && uy > 0.3) c.vy *= 0.3;
      c.vx += ux * T.jump * 1.15; c.vy += uy * T.jump * 1.15;
      emit(s, 'double', { c: c.i, x: c.x, y: c.y });
    }
  }
  if (roll) { c.f = -c.f; emit(s, 'roll', { c: c.i }); }
  if (c.fl > 0) {
    if (c.fl > T.dodgeT - 0.3) g *= 0.35;
    c.fl -= dt; c.w = c.fs * 2 * Math.PI / T.dodgeT;
    if (c.fl <= 0) { c.fl = 0; c.w *= 0.2; }
  } else if (mag > 0.25) {
    const e = wrap(Math.atan2(i.y, i.x) - c.a);
    c.w = clamp(c.w + clamp(e * 170 - c.w * 22, -110, 110) * dt, -10, 10);
    c.vx += i.x * 9 * dt;
  } else c.w *= Math.exp(-6 * dt);
  c.a = wrap(c.a + c.w * dt);
  const cs = Math.cos(c.a), sn = Math.sin(c.a);
  if (c.bo) { c.vx += cs * T.boostAcc * dt; c.vy += sn * T.boostAcc * dt; }
  c.vy -= g * dt;
  const sp = Math.hypot(c.vx, c.vy), mx = c.fl > 0 ? T.flipMax : T.boostMax;
  if (sp > mx) { const k = Math.max(mx, sp - 90 * dt) / sp; c.vx *= k; c.vy *= k; }
  c.x += c.vx * dt; c.y += c.vy * dt;

  // Hull corners against the arena
  let hit = 0, hx = 0, hy = 0;
  for (let q = 0; q < 4; q++) {
    const lx = q & 1 ? CAR.hl : -CAR.hl, ly = (q & 2 ? CAR.hi : CAR.lo) * c.f;
    const rx = cs * lx - sn * ly, ry = sn * lx + cs * ly;
    surfaces(c.x + rx, c.y + ry, (d, nx, ny, p) => {
      if (p ? d > 0.35 : d > 0) return;
      const pen = p ? 0.35 - d : Math.min(-d, 3);
      c.x += nx * pen; c.y += ny * pen;
      const vn = c.vx * nx + c.vy * ny;
      if (vn < 0) { c.vx -= nx * vn * 1.12; c.vy -= ny * vn * 1.12; if (vn < -25) emit(s, 'scrape', { c: c.i, x: c.x + rx, y: c.y + ry, p: -vn }); }
      if (!p) { hit = 1; hx = nx; hy = ny; }
    });
  }
  // Guard against a centre that slipped past a surface
  surfaces(c.x, c.y, (d, nx, ny, p) => { if (!p && d < 1) { c.x += nx * (1 - d); c.y += ny * (1 - d); } });
  if (hit && c.cd <= 0) {
    const ux = -sn * c.f, uy = cs * c.f, up = ux * hx + uy * hy;
    if (up > 0.6) {
      const v = c.vx * hy - c.vy * hx;
      ground(c, hx, hy);
      const n = nearest(c.x, c.y), k = CAR.ride - n.d;
      if (Math.abs(k) < 3) { c.x += n.nx * k; c.y += n.ny * k; }
      c.vx = hy * v; c.vy = -hx * v;
      emit(s, 'land', { c: c.i, x: c.x, y: c.y });
    } else {
      c.fl = 0; c.rf += dt;
      const e = wrap(Math.atan2(-hx * c.f, hy * c.f) - c.a);
      if (up < -0.7 && c.rf > 0.18) { c.f = -c.f; c.rf = 0; emit(s, 'roll', { c: c.i }); }   // landed on the roof: roll back over
      else c.w = clamp(c.w + clamp(e, -1, 1) * 90 * dt, -7, 7);
      const f = Math.exp(-2.5 * dt); c.vx *= f;
    }
  }
}

function stepBall(s, dt) {
  const b = s.ball;
  if (b.out) return;
  b.vy -= T.ballGravity * dt;
  const k = Math.exp(-0.05 * dt); b.vx *= k; b.vy *= k;
  const sp = Math.hypot(b.vx, b.vy);
  if (sp > T.ballMax) { b.vx *= T.ballMax / sp; b.vy *= T.ballMax / sp; }
  b.x += b.vx * dt; b.y += b.vy * dt; b.a = wrap(b.a + b.w * dt);
  s.floor = 0;
  surfaces(b.x, b.y, (d, nx, ny) => {
    if (d >= BALL_R) return;
    b.x += nx * (BALL_R - d); b.y += ny * (BALL_R - d);
    const vn = b.vx * nx + b.vy * ny;
    if (ny > 0.7) s.floor = 1;
    if (vn < 0) {
      const e = vn < -4 ? T.bounce : 0;
      b.vx -= (1 + e) * vn * nx; b.vy -= (1 + e) * vn * ny;
      const tx = ny, ty = -nx, vt = b.vx * tx + b.vy * ty, slip = vt + b.w * BALL_R;
      const j = clamp(-slip * 0.28, -0.35 * -vn, 0.35 * -vn);
      b.vx += tx * j; b.vy += ty * j; b.w += j * 2 / BALL_R;
      if (vn < -12) emit(s, 'bounce', { x: b.x - nx * BALL_R, y: b.y - ny * BALL_R, p: -vn });
    }
  });
}

function carBall(s, c) {
  const b = s.ball;
  if (b.out || c.dead > 0) return;
  const dx = b.x - c.x, dy = b.y - c.y;
  if (dx * dx + dy * dy > 81) return;
  const cs = Math.cos(c.a), sn = Math.sin(c.a), ux = -sn * c.f, uy = cs * c.f;
  const lx = dx * cs + dy * sn, ly = dx * ux + dy * uy;
  const qx = clamp(lx, -CAR.hl, CAR.hl), qy = clamp(ly, CAR.lo, CAR.hi);
  let ox = lx - qx, oy = ly - qy, d = Math.hypot(ox, oy);
  if (d >= BALL_R) return;
  if (d < 1e-4) { ox = lx || 0.01; oy = ly || 0.01; d = 0; const h = Math.hypot(ox, oy); ox /= h; oy /= h; } else { ox /= d; oy /= d; }
  const nx = ox * cs + oy * ux, ny = ox * sn + oy * uy, pen = BALL_R - d;
  b.x += nx * pen * 0.85; b.y += ny * pen * 0.85;
  if (!c.g) { c.x -= nx * pen * 0.15; c.y -= ny * pen * 0.15; }
  const px = qx * cs + qy * ux, py = qx * sn + qy * uy;
  const rvx = b.vx - (c.vx - c.w * py), rvy = b.vy - (c.vy + c.w * px), vn = rvx * nx + rvy * ny;
  const rel = Math.hypot(b.vx - c.vx, b.vy - c.vy);
  if (vn < 0) {
    const j = -1.3 * vn / (1 + 1 / 5);
    b.vx += nx * j; b.vy += ny * j;
    if (!c.g) { c.vx -= nx * j / 5; c.vy -= ny * j / 5; }
    b.w += clamp((rvx * ny - rvy * nx) * -0.08, -6, 6);
  }
  if (c.hc <= 0 && vn < -3) {
    // Arcade kick: along car-centre to ball, stronger with speed, stronger still off a fresh flip
    let kx = dx * cs + dy * sn, ky = (dx * ux + dy * uy) * 0.7;
    const h = Math.hypot(kx, ky) || 1; kx /= h; ky /= h;
    const sweet = c.fl > T.dodgeT - 0.32 && c.fl > 0;
    const p = Math.min(rel, 110) * (sweet ? 0.55 : 0.32);
    b.vx += (kx * cs + ky * ux) * p; b.vy += (kx * sn + ky * uy) * p + p * 0.12;
    c.hc = 0.14;
    emit(s, 'hit', { c: c.i, x: b.x - nx * BALL_R, y: b.y - ny * BALL_R, p: rel, sweet: sweet ? 1 : 0 });
  }
  if (!c.g && !c.dj && oy < -0.85) { c.dj = 1; c.jd = 0; c.at = 0; c.fl = 0; emit(s, 'reset', { c: c.i, x: c.x, y: c.y }); }
}

function carCar(s, p, q) {
  if (p.dead > 0 || q.dead > 0 || Math.abs(p.x - q.x) > 9 || Math.abs(p.y - q.y) > 9) return;
  for (let a = -1; a <= 1; a += 2) for (let b = -1; b <= 1; b += 2) {
    const ax = p.x + Math.cos(p.a) * 1.95 * a, ay = p.y + Math.sin(p.a) * 1.95 * a;
    const bx = q.x + Math.cos(q.a) * 1.95 * b, by = q.y + Math.sin(q.a) * 1.95 * b;
    let nx = bx - ax, ny = by - ay; const d = Math.hypot(nx, ny);
    if (d >= 3.1 || d < 1e-4) continue;
    nx /= d; ny /= d;
    const vn = (q.vx - p.vx) * nx + (q.vy - p.vy) * ny;
    for (const [k, v, m] of [[p, q, 1], [q, p, -1]]) {
      if (!s.ball.safe && k.team !== v.team && Math.hypot(k.vx, k.vy) > T.over && vn < -42 && (Math.cos(k.a) * nx + Math.sin(k.a) * ny) * m > 0.6 && Math.hypot(v.vx, v.vy) < 60) {
        v.dead = 2.5; emit(s, 'wreck', { c: v.i, by: k.i, x: v.x, y: v.y });
        return;
      }
    }
    const pen = (3.1 - d) / 2;
    for (const [k, m] of [[p, -1], [q, 1]]) {
      k.x += nx * pen * m; if (!k.g) k.y += ny * pen * m;
      if (vn < 0) { k.vx -= nx * vn * 0.75 * m; if (!k.g) k.vy -= ny * vn * 0.75 * m; }
    }
    if (vn < -14) emit(s, 'bump', { c: p.i, by: q.i, x: (ax + bx) / 2, y: (ay + by) / 2, p: -vn });
  }
}

/** Advance one tick. Each car reads its own `in`. */
export function step(s) {
  s.tick++;
  s.ball.safe = Math.max(0, (s.ball.safe || 0) - DT);
  for (const c of s.cars) stepCar(s, c, DT);
  stepBall(s, DT);
  for (const c of s.cars) carBall(s, c);
  for (let i = 0; i < s.cars.length; i++) for (let j = i + 1; j < s.cars.length; j++) carCar(s, s.cars[i], s.cars[j]);
  // Second pass keeps a pinched ball inside the arena
  const b = s.ball;
  if (!b.out) surfaces(b.x, b.y, (d, nx, ny) => { if (d < BALL_R) { b.x += nx * (BALL_R - d); b.y += ny * (BALL_R - d); } });
}
/** 0 = no goal, 1 = blue scored (right goal), 2 = orange scored. */
export function goalOf(b) { return b.out ? 0 : b.x > A.W + BALL_R ? 1 : b.x < -A.W - BALL_R ? 2 : 0; }

/** Ball-only forecast: a point every `every` ticks. Stops at a goal. */
export function forecast(ball, ticks, every = 3) {
  const s = { ball: { ...ball }, quiet: true, ev: [] }, out = [];
  for (let i = 1; i <= ticks; i++) {
    stepBall(s, DT);
    if (i % every === 0) out.push({ t: i * DT, x: s.ball.x, y: s.ball.y, vx: s.ball.vx, vy: s.ball.vy });
    if (goalOf(s.ball)) { out.goal = goalOf(s.ball); out.goalT = i * DT; break; }
  }
  return out;
}

const r3 = (v) => Math.round(v * 1000) / 1000;
export function encode(s) {
  return { b: BF.map((k) => r3(s.ball[k])), c: s.cars.map((c) => CF.map((k) => r3(c[k])).concat([r3(c.in.x), r3(c.in.y), (c.in.j ? 1 : 0) | (c.in.b ? 2 : 0) | (c.in.r ? 4 : 0)])) };
}
export function decode(s, d) {
  BF.forEach((k, i) => { s.ball[k] = d.b[i]; });
  d.c.forEach((v, n) => {
    const c = s.cars[n]; if (!c) return;
    CF.forEach((k, i) => { c[k] = v[i]; });
    const o = CF.length, m = v[o + 2];
    c.in = { x: v[o], y: v[o + 1], j: m & 1, b: m >> 1 & 1, r: m >> 2 & 1 };
  });
}

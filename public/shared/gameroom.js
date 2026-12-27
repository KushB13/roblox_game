// One room: members, seats, bots, clock and score. The authority for a match wherever it runs:
// in the page (solo), in the hosting player's page, or on the Node server.
import { DT, NOIN, makeSim, step, kickoff, goalOf, forecast, encode } from './sim.js';
import { think } from './bot.js';
import { cleanLoadout, cleanName, randomLoadout, BOT_NAMES, CHATS } from './catalog.js';

const num = (v) => (Number.isFinite(v) ? Math.max(-1, Math.min(1, v)) : 0);
export const LEN = { count: 3.4, goal: 2.1, replay: 5.2, over: 9 };

export class GameRoom {
  constructor({ code = 'SOLO', mode = '2v2', kind = 'solo', skill = 'pro', minutes = 2, rnd = Math.random } = {}) {
    Object.assign(this, { code, mode, kind, skill, minutes, rnd });
    this.size = kind === 'free' ? 1 : mode === '1v1' ? 2 : 4;
    this.members = new Map(); this.host = null; this.state = 'lobby'; this.wait = 0;
    this.rev = 1; this.evId = 0; this.events = []; this.matchId = 0; this.seats = []; this.sim = null;
  }
  push(t, o) { this.events.push({ id: ++this.evId, t, ...o }); if (this.events.length > 6) this.events.shift(); }
  teamCount(t) { let n = 0; for (const m of this.members.values()) if (m.team === t) n++; return n; }
  get full() { return this.members.size >= this.size; }

  join(id, hello = {}) {
    if (this.members.has(id) || this.full) return this.members.has(id);
    const m = { id, name: cleanName(hello.name), load: cleanLoadout(hello.load), team: this.teamCount(0) <= this.teamCount(1) ? 0 : 1, q: [], ack: 0, last: { ...NOIN }, skip: false };
    this.members.set(id, m);
    this.host ??= id;
    if (this.state === 'match') this.seat(m);
    this.rev++;
    return true;
  }
  leave(id) {
    if (!this.members.delete(id)) return;
    if (this.host === id) this.host = this.members.keys().next().value ?? null;
    for (const s of this.seats) if (s.id === id) { s.id = null; s.bot = this.botName(); s.mem = {}; }
    this.rev++;
  }
  botName() { const used = this.seats.map((s) => s.bot); const f = BOT_NAMES.filter((n) => !used.includes(n)); return f[Math.floor(this.rnd() * f.length)]; }
  seat(m) {                                              // hand a bot's car to a late joiner
    const s = this.seats.find((q) => !q.id && q.team === m.team) || this.seats.find((q) => !q.id);
    if (s) { s.id = m.id; s.bot = null; s.name = m.name; s.load = m.load; m.team = s.team; m.q = []; }
  }
  input(id, list) {
    const m = this.members.get(id);
    if (!m || !Array.isArray(list)) return;
    for (const i of list.slice(-16)) {
      if (!Array.isArray(i) || !Number.isInteger(i[0]) || i[0] <= (m.q.length ? m.q[m.q.length - 1].n : m.ack)) continue;
      const b = i[3] | 0;
      m.q.push({ n: i[0], x: num(i[1]), y: num(i[2]), j: b & 1, b: b >> 1 & 1, r: b >> 2 & 1 });
    }
    while (m.q.length > 14) m.q.shift();
  }
  act(id, a, v) {
    const m = this.members.get(id);
    if (!m) return;
    if (a === 'chat' && CHATS[v] && (m.chatT || 0) <= this.clockAll()) { m.chatT = this.clockAll() + 1; this.push('chat', { n: m.name, k: m.team, c: v }); }
    else if (a === 'skip') m.skip = true;
    else if (a === 'reset' && this.kind === 'free' && this.sim) { const c = this.sim.cars[0]; this.sim.ball = { x: Math.max(-60, Math.min(60, c.x + c.f * 14)), y: 16, vx: 0, vy: 0, a: 0, w: 0, out: 0, safe: 0 }; }
    else if (this.state === 'lobby') {
      if (a === 'team' && this.kind === 'private' && this.teamCount(1 - m.team) < this.size / 2) { m.team = 1 - m.team; this.rev++; }
      if (a === 'start' && id === this.host && this.kind !== 'quick') this.start();
      if (a === 'skill' && id === this.host && ['rookie', 'pro', 'ace'].includes(v)) { this.skill = v; this.rev++; }
    } else if (a === 'rematch' && this.kind === 'solo' && this.phase === 'over') this.start();
  }
  clockAll() { return this.time || 0; }

  start() {
    this.state = 'match'; this.matchId++;
    this.sim = makeSim(this.size);
    this.seats = this.sim.cars.map((c) => ({ id: null, bot: null, team: c.team, name: '', load: null, mem: {}, st: { p: 0, g: 0, a: 0, v: 0, s: 0 } }));
    for (const m of this.members.values()) { m.skip = false; m.q = []; this.seat(m); }
    for (const s of this.seats) if (!s.id) { s.bot = this.botName(); s.name = s.bot; s.load = randomLoadout(this.rnd); }
    this.score = [0, 0]; this.clock = this.minutes * 60; this.ot = 0; this.touch = [];
    this.go(this.kind === 'free' ? 'play' : 'count');
    this.rev++;
  }
  go(p) {
    this.phase = p; this.timer = LEN[p] || 0;
    if (p === 'count') { kickoff(this.sim); this.touch = []; }
    for (const m of this.members.values()) m.skip = false;
  }

  tick() {
    this.time = (this.time || 0) + DT;
    if (this.state === 'lobby') {
      if (this.kind === 'quick' && this.members.size) {
        this.wait += DT;
        if (this.full || this.wait > 15) { this.wait = 0; this.start(); }
      }
      return;
    }
    const s = this.sim;
    for (const m of this.members.values()) {               // one queued input per tick keeps both ends in step
      if (m.q.length > 6) m.q.shift();
      const i = m.q.shift();
      if (i) { m.last = i; m.ack = i.n; }
    }
    s.cars.forEach((c, n) => {
      const q = this.seats[n], m = q.id && this.members.get(q.id);
      c.in = m ? { x: m.last.x, y: m.last.y, j: m.last.j, b: m.last.b, r: m.last.r }
        : this.phase === 'play' || this.phase === 'goal' ? { ...think(s, n, q.mem, this.skill, this.rnd) } : { ...NOIN };
    });
    this.timer -= DT;
    if (this.phase === 'count') { if (this.timer <= 0) this.go('play'); return; }
    if (this.phase === 'replay') {
      const all = [...this.members.values()];
      if (this.timer <= 0 || (all.length && all.every((m) => m.skip))) this.finishOrKick();
      return;
    }
    if (this.phase === 'over') {
      if (this.timer <= 0 && this.kind !== 'solo') { this.state = 'lobby'; this.wait = 0; this.rev++; }
      return;
    }
    const before = { ...s.ball }, seen = s.ev.length;       // only this tick's events count
    step(s);
    if (this.phase === 'goal') { if (this.timer <= 0) this.kind === 'free' ? (kickoff(s), this.go('play')) : this.go('replay'); return; }
    for (const e of s.ev.slice(seen)) if (e.t === 'hit') this.onHit(e, before); else if (e.t === 'wreck') this.push('wreck', { a: this.seats[e.by].name, b: this.seats[e.c].name, k: this.seats[e.by].team });
    const g = goalOf(s.ball);
    if (g) return this.onGoal(g - 1);
    if (this.kind === 'free') return;
    if (this.ot) this.clock += DT;
    else {
      this.clock = Math.max(0, this.clock - DT);
      if (this.clock === 0 && s.floor) {                    // play runs on until the ball lands
        if (this.score[0] === this.score[1]) { this.ot = 1; this.push('ot', {}); this.go('count'); } else this.end();
      }
    }
  }
  give(n, k, p) { const st = this.seats[n].st; st[k]++; st.p += p; this.rev++; }
  onHit(e, before) {
    const t = this.seats[e.c].team, now = this.time;
    const was = forecast(before, 110, 200).goal, is = forecast(this.sim.ball, 130, 200).goal;
    if (was === 2 - t && is !== was) { this.give(e.c, 'v', 50); this.push('save', { n: this.seats[e.c].name, k: t }); }
    else if (is === t + 1 && was !== is && now - (this.seats[e.c].shotT || -9) > 1.5) { this.seats[e.c].shotT = now; this.give(e.c, 's', 20); }
    if (this.touch[0]?.c !== e.c) this.touch.unshift({ c: e.c, team: t, at: now }); else this.touch[0].at = now;
    this.touch.length = Math.min(this.touch.length, 4);
  }
  onGoal(team) {
    const s = this.sim, last = this.touch.find((q) => q.team === team), own = !last || (this.touch[0].team !== team && this.time - last.at > 4);
    this.score[team]++;
    let who = null, asst = null, seat = -1;
    if (!own) {
      seat = last.c; who = this.seats[seat].name; this.give(seat, 'g', 100);
      const a = this.touch.find((q) => q.team === team && q.c !== seat && this.time - q.at < 5);
      if (a) { asst = this.seats[a.c].name; this.give(a.c, 'a', 50); }
    }
    this.rev++;
    this.push('goal', { k: team, n: who, a: asst, c: seat, x: Math.round(s.ball.x), y: Math.round(s.ball.y), v: Math.round(Math.hypot(s.ball.vx, s.ball.vy) * 1.8) });
    for (const c of s.cars) {                               // the burst throws nearby cars
      const dx = c.x - s.ball.x, dy = c.y + 3 - s.ball.y, h = Math.hypot(dx, dy) || 1;
      if (h < 45 && c.dead <= 0) { const p = 70 * (1 - h / 50); c.g = 0; c.cd = 0.15; c.vx += dx / h * p; c.vy += Math.abs(dy / h) * p * 0.6 + p * 0.4; c.w += (this.rnd() - 0.5) * 8; }
    }
    s.ball.out = 1;
    this.go('goal');
  }
  finishOrKick() {
    if (this.ot || (this.clock <= 0 && this.score[0] !== this.score[1])) return this.end();
    if (this.clock <= 0) { this.ot = 1; this.push('ot', {}); }
    this.go('count');
  }
  end() { this.go('over'); this.rev++; this.push('end', { k: this.score[0] > this.score[1] ? 0 : 1 }); }

  meta() {
    return {
      r: this.rev, code: this.code, mode: this.mode, kind: this.kind, skill: this.skill, state: this.state, host: this.host, size: this.size, match: this.matchId,
      mem: [...this.members.values()].map((m) => ({ id: m.id, name: m.name, team: m.team })),
      seats: this.seats.map((s) => ({ id: s.id, bot: !!s.bot, name: s.id ? s.name : s.bot, team: s.team, load: s.load, st: s.st })),
    };
  }
  snap() {
    const a = {}; for (const m of this.members.values()) a[m.id] = m.ack;
    const h = { m: this.matchId, st: this.state, w: Math.ceil(15 - this.wait), a, e: this.events };
    if (this.state === 'match') Object.assign(h, { k: this.sim.tick, p: this.phase, t: Math.round(this.timer * 100) / 100, c: Math.round(this.clock * 100) / 100, s: this.score, o: this.ot, d: encode(this.sim) });
    return h;
  }
}

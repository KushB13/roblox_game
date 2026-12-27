// Play sessions and the two online transports. A session exposes `sim`, `view`, `me`, tick(input) and drain().
import { GameRoom } from '../shared/gameroom.js';
import { makeSim, step, decode, NOIN } from '../shared/sim.js';

const pack = (n, i) => [n, Math.round(i.x * 100) / 100, Math.round(i.y * 100) / 100, (i.j ? 1 : 0) | (i.b ? 2 : 0) | (i.r ? 4 : 0)];

/** The match runs here: solo play, or the hosting player's page. */
export class LocalSession {
  constructor(room, id) { this.room = room; this.id = id; this.n = 0; this.lastEv = room.evId; this.err = null; }
  get sim() { return this.room.sim; }
  get meta() { return this.room.meta(); }
  get me() { return this.room.seats.findIndex((s) => s.id === this.id); }
  get view() { const r = this.room; return { state: r.state, phase: r.phase, timer: r.timer, clock: r.clock, score: r.score, ot: r.ot, match: r.matchId, wait: Math.ceil(15 - r.wait) }; }
  tick(inp) { this.room.input(this.id, [pack(++this.n, inp)]); this.room.tick(); }
  act(a, v) { this.room.act(this.id, a, v); }
  drain() {
    const ev = this.room.events.filter((e) => e.id > this.lastEv); this.lastEv = this.room.evId;
    const fx = this.sim ? this.sim.ev.splice(0) : [];
    return { ev, fx };
  }
}

/** The match runs elsewhere: predict every car locally, then rewind and replay when a snapshot lands. */
export class RemoteSession {
  constructor(net) {
    this.net = net; this.id = net.id; this.n = 0; this.pend = []; this.sim = null; this.meta = net.meta; this.view = { state: 'lobby', wait: 15 };
    this.lastEv = -1; this.ev = []; this.k = -1; this.err = null; this.rtt = 0; this.sent = new Map();
  }
  get me() { return this.meta?.seats.findIndex((s) => s.id === this.id) ?? -1; }
  get live() { return this.view.state === 'match' && (this.view.phase === 'play' || this.view.phase === 'goal'); }
  onMeta(m) { this.meta = m; }
  onSnap(s) {
    if (s.m < (this.view.match ?? 0)) return;
    if (s.st === 'match' && s.m === this.view.match && this.view.state === 'match' && s.k < this.k) return;
    const fresh = s.m !== this.view.match || !this.sim;
    if (this.lastEv < 0) this.lastEv = s.e.reduce((a, e) => Math.max(a, e.id), 0);
    for (const e of s.e) if (e.id > this.lastEv) { this.ev.push(e); this.lastEv = e.id; }
    this.view = { state: s.st, phase: s.p, timer: s.t, clock: s.c, score: s.s, ot: s.o, match: s.m, wait: s.w };
    if (s.st !== 'match') { this.k = -1; return; }
    if (fresh) this.sim = makeSim(s.d.c.length);
    const sim = this.sim, old = fresh ? null : [...sim.cars, sim.ball].map((o) => [o.x, o.y]);
    const ack = s.a[this.id] ?? 0;
    if (this.sent.has(ack)) { const r = performance.now() - this.sent.get(ack); this.rtt = this.rtt ? this.rtt * .9 + r * .1 : r; for (const k of this.sent.keys()) if (k <= ack) this.sent.delete(k); }
    this.pend = this.pend.filter((p) => p.n > ack).slice(-45);
    decode(sim, s.d); this.k = s.k; sim.tick = s.k;
    if (this.live) {
      sim.quiet = true;
      for (const p of this.pend) { if (sim.cars[this.me]) sim.cars[this.me].in = p.i; step(sim); }
      sim.quiet = false;
    }
    if (old) {
      this.err ??= old.map(() => [0, 0]);
      [...sim.cars, sim.ball].forEach((o, i) => { const e = this.err[i]; e[0] += old[i][0] - o.x; e[1] += old[i][1] - o.y; if (Math.hypot(e[0], e[1]) > 14) e[0] = e[1] = 0; });
    } else this.err = null;
  }
  tick(inp) {
    const n = ++this.n; this.pend.push({ n, i: { ...inp } });
    if (this.pend.length > 60) this.pend.shift();
    if (n % 6 === 0) this.sent.set(n, performance.now());
    this.net.sendInput(this.pend.slice(-10).map((p) => pack(p.n, p.i)));
    if (this.view.timer > 0) this.view.timer -= 1 / 60;
    if (this.live) { if (this.sim.cars[this.me]) this.sim.cars[this.me].in = { ...inp }; step(this.sim); }
    if (this.err) for (const e of this.err) { e[0] *= .86; e[1] *= .86; }
  }
  act(a, v) { this.net.act(a, v); }
  drain() { return { ev: this.ev.splice(0), fx: this.sim ? this.sim.ev.splice(0) : [] }; }
}

const CODE = 'abcdefghjkmnpqrstuvwxyz23456789';
export const makeCode = () => Array.from({ length: 4 }, () => CODE[Math.floor(Math.random() * CODE.length)]).join('');

/** Node server over WebSocket. */
export class WsNet {
  constructor(on) { this.on = on; }
  connect() {
    return new Promise((ok, no) => {
      if (!location.host) return no(new Error('Online play needs the game server. Run npm start and open the address it prints.'));
      const w = this.w = new WebSocket(`${location.protocol === 'https:' ? 'wss' : 'ws'}://${location.host}/play`);
      const t = setTimeout(() => { w.close(); no(new Error('The game server did not answer. Try again in a moment.')); }, 7000);
      w.onerror = () => { clearTimeout(t); no(new Error('Could not reach the game server. Start it with npm start, then try again.')); };
      w.onclose = () => { if (this.id && !this.closing) this.on.closed('The connection to the server was lost.'); };
      w.onmessage = (e) => {
        const d = JSON.parse(e.data);
        if (d.id) { this.id = d.id; clearTimeout(t); ok(); }
        if (d.error) this.on.error(d.error);
        if (d.meta) { this.meta = d.meta; this.on.meta(d.meta); }
        if (d.snap) this.on.snap(d.snap);
      };
    });
  }
  send(o) { if (this.w?.readyState === 1) this.w.send(JSON.stringify(o)); }
  quick(mode, hello) { this.send({ quick: mode, hello }); }
  create(mode, hello) { this.send({ create: mode, hello }); }
  join(code, hello) { this.send({ join: code.toLowerCase(), hello }); }
  act(a, v) { this.send({ act: a, v }); }
  sendInput(i) { this.send({ i }); }
  leave() { this.closing = true; this.w?.close(); }
}

/** Hosted page: players share a live room, and one player's page runs the match. */
export class RoomNet {
  constructor(on) { this.on = on; this.acts = []; this.an = 0; }
  async connect() {
    this.lobby = await Promise.race([window.claude.use('room'), new Promise((r) => setTimeout(r, 20000, null))]);
    if (!this.lobby) throw new Error('Online rooms are not available in this view. Sign in to Claude, open the shared game, then try again.');
    for (let i = 0; i < 50 && !this.lobby.connected(); i++) await new Promise((r) => setTimeout(r, 100));
    if (!this.lobby.connected()) throw new Error('Could not connect to the online lobby. Check your connection and try again.');
    await new Promise((r) => setTimeout(r, 900));            // let other players' presence arrive
  }
  adverts(mode) {
    return this.lobby.peers().filter((p) => !p.sameTab && p.presence?.vd?.mode === mode && p.presence.vd.open && /^[a-z0-9]{4}$/.test(p.presence.vd.code)).map((p) => p.presence.vd.code).sort();
  }
  async quick(mode, hello) {
    const c = this.adverts(mode)[0];
    if (c) return this.join(c, hello, () => this.host(mode, 'quick', hello));
    await this.host(mode, 'quick', hello);
    // Two players can open a room at the same moment: the later code moves to the earlier one
    this.merge = setInterval(() => { const o = this.adverts(mode)[0]; if (this.game && this.game.members.size === 1 && this.game.state === 'lobby' && o && o < this.game.code) { this.drop(); this.join(o, hello, () => this.host(mode, 'quick', hello)); } }, 1000);
  }
  create(mode, hello) { return this.host(mode, 'private', hello); }
  async enter(code) { this.room = await this.lobby.join('vd-' + code); this.id = this.room.peers().find((p) => p.sameTab)?.peer ?? this.lobby.peers().find((p) => p.sameTab)?.peer; if (!this.id) throw new Error('The room did not accept this page. Try again.'); }
  async host(mode, kind, hello) {
    const code = makeCode();
    await this.enter(code);
    const g = this.game = new GameRoom({ code, mode, kind, skill: 'pro' });
    g.join(this.id, hello); this.seen = {};
    this.gone = {};
    // Polled, not event-driven, so it also works from the worker clock while the host's tab is hidden
    this.pump = () => {
      const now = performance.now();
      if (!this.room || now - (this.pumped || 0) < 30) return;
      this.pumped = now;
      const peers = this.room.peers();
      for (const p of peers) {
        if (p.sameTab) continue;
        const q = p.presence || {}; this.gone[p.peer] = now;
        if (q.hello && !g.members.has(p.peer)) g.join(p.peer, q.hello);
        if (q.i) g.input(p.peer, q.i);
        if (Array.isArray(q.acts)) for (const a of q.acts) if (Array.isArray(a) && a[0] > (this.seen[p.peer] || 0)) { this.seen[p.peer] = a[0]; g.act(p.peer, a[1], a[2]); }
      }
      for (const id of [...g.members.keys()]) if (id !== this.id && now - (this.gone[id] || 0) > 2500) g.leave(id);
      if (g.rev !== this.rev) { this.rev = g.rev; this.pm = g.meta(); if (kind === 'quick') this.lobby.presence({ vd: { code, mode, open: !g.full } }).catch(() => {}); this.on.meta(this.pm); }
      this.room.presence({ h: 1, m: this.pm, s: g.snap() }).catch(() => {});
    };
    this.timer = setInterval(this.pump, 33);
    this.on.hosting(g, this.id);
  }
  async join(code, hello, fallback) {
    code = code.toLowerCase();
    await this.enter(code);
    let rev = 0, found = false;
    const read = (peers) => {
      const p = peers.find((q) => !q.sameTab && q.presence?.h === 1 && (!this.hostId || q.peer === this.hostId));
      if (!p) { if (found && !this.closing) this.on.closed('The host left, so the match ended.'); return; }
      this.hostId = p.peer;
      const { m, s } = p.presence;
      if (!m || !s) return;
      if (!found) { if (m.mem.length >= m.size) { this.full = true; return; } found = true; }
      if (m.r !== rev) { rev = m.r; this.meta = m; this.on.meta(m); }
      if (m.mem.some((q) => q.id === this.id)) this.on.snap(s);
    };
    this.room.presence({ hello, acts: [], i: [] });
    this.off = this.room.onPeers((c) => read(c.peers));
    await new Promise((r) => setTimeout(r, 3500));
    if (!found && !this.closing) { this.drop(); if (fallback) return fallback(); throw new Error(this.full ? `Room ${code.toUpperCase()} is full.` : `No room with the code ${code.toUpperCase()}. Check it with the host.`); }
  }
  act(a, v) { this.acts = [...this.acts, [++this.an, a, v ?? null]].slice(-6); this.room?.presence({ acts: this.acts }).catch(() => {}); }
  sendInput(i) { this.room?.presence({ i }).catch(() => {}); }
  drop() { this.off?.(); clearInterval(this.timer); clearInterval(this.merge); this.room?.leave(); this.room = this.game = this.hostId = this.pump = null; this.rev = 0; this.full = false; this.lobby?.presence({ vd: null }).catch(() => {}); }
  leave() { this.closing = true; this.drop(); }
}
export const makeNet = (on) => (window.claude?.use ? new RoomNet(on) : new WsNet(on));

// Touch thumbstick, swipe camera, buttons, keyboard and mouse, all feeding one small state object.
import { G, clamp } from './core.js';
import { save } from './theme.js';

export class Input {
  constructor(canvas, act) {
    this.x = this.y = 0; this.lookX = this.lookY = 0; this.lookT = 9; this.keys = new Set(); this.act = act; this.stick = null; this.look = null;
    this.zone = document.getElementById('stickzone'); this.base = document.getElementById('stick'); this.knob = this.base.firstElementChild; this.touch = matchMedia('(pointer: coarse)').matches || 'ontouchstart' in window; document.body.classList.toggle('touch', this.touch);
    const down = (e) => { G.audio?.unlock(); if (e.pointerType === 'touch' && !this.touch) { this.touch = true; document.body.classList.add('touch'); } };
    addEventListener('pointerdown', down, true); for (const n of ['keydown', 'pointerup', 'touchend', 'click']) addEventListener(n, () => G.audio?.unlock(), true); // iPhones allow sound only when the finger lifts
    this.zone.addEventListener('pointerdown', (e) => { if (this.stick) return; e.preventDefault(); const r = this.zone.getBoundingClientRect(); this.stick = { id: e.pointerId, x: clamp(e.clientX - r.left, 56, r.width - 56) + r.left, y: clamp(e.clientY - r.top, 56, r.height - 56) + r.top }; this.zone.setPointerCapture?.(e.pointerId); this.base.style.left = `${this.stick.x - r.left}px`; this.base.style.top = `${this.stick.y - r.top}px`; this.base.classList.add('on'); this.moveStick(e); });
    canvas.addEventListener('pointerdown', (e) => { if (this.look) return; e.preventDefault(); if (e.button === 2) { this.act('parry'); return; } this.look = { id: e.pointerId, x: e.clientX, y: e.clientY, d: 0, t: performance.now() }; canvas.setPointerCapture?.(e.pointerId); });
    addEventListener('pointermove', (e) => { if (this.stick?.id === e.pointerId) this.moveStick(e); else if (this.look?.id === e.pointerId) { const l = this.look, dx = e.clientX - l.x, dy = e.clientY - l.y; l.x = e.clientX; l.y = e.clientY; l.d += Math.abs(dx) + Math.abs(dy); if (l.d > 6) { const k = 0.0052 * save.opt.sens * (this.touch ? 1.25 : 1); this.lookX += dx * k; this.lookY += dy * k; this.lookT = 0; } } });
    const up = (e) => { if (this.stick?.id === e.pointerId) { this.stick = null; this.x = this.y = 0; this.knob.style.transform = ''; this.base.classList.remove('on'); this.base.style.left = this.base.style.top = ''; } if (this.look?.id === e.pointerId) { const l = this.look; this.look = null; if (e.type === 'pointerup' && l.d < 10 && performance.now() - l.t < 260) this.act('strike'); } };
    addEventListener('pointerup', up); addEventListener('pointercancel', up); canvas.addEventListener('contextmenu', (e) => e.preventDefault());
    const map = { Space: 'dash', KeyF: 'parry', KeyQ: 'parry', KeyJ: 'strike', KeyR: 'finisher', KeyE: 'finisher', Digit1: 's0', Digit2: 's1', Digit3: 's2', Digit4: 's3', KeyB: 'book', Tab: 'book', Escape: 'pause', KeyP: 'pause' };
    addEventListener('keydown', (e) => { if (e.target.matches?.('input')) return; const a = map[e.code]; if (a && !(a === 'dash' && e.target.matches?.('button') && G.mode === 'menu')) { if (['Tab', 'Space'].includes(e.code) && (G.mode !== 'menu' && !G.ui.open || e.code === 'Tab' && G.ui.open === 'book')) e.preventDefault(); if (!e.repeat) this.act(a); } this.keys.add(e.code); });
    addEventListener('keyup', (e) => this.keys.delete(e.code)); addEventListener('blur', () => { this.keys.clear(); });
    document.addEventListener('gesturestart', (e) => e.preventDefault()); document.addEventListener('touchmove', (e) => { if (!e.target.closest?.('.scrolls')) e.preventDefault(); }, { passive: false });
  }
  moveStick(e) { const s = this.stick, R = 46; let dx = e.clientX - s.x, dy = e.clientY - s.y; const d = Math.hypot(dx, dy); if (d > R) { dx *= R / d; dy *= R / d; } this.knob.style.transform = `translate(${dx}px,${dy}px)`; const m = Math.min(1, d / R), dead = 0.14, k = m < dead ? 0 : (m - dead) / (1 - dead) / (m || 1); this.x = (dx / R) * k; this.y = (-dy / R) * k; }
  /** Current movement: stick first, then keys. */
  read() {
    this.lookT += 1 / 60; if (this.stick) return this; const k = this.keys, h = (a, b) => (k.has(a) || k.has(b) ? 1 : 0); let x = h('KeyD', 'ArrowRight') - h('KeyA', 'ArrowLeft'), y = h('KeyW', 'ArrowUp') - h('KeyS', 'ArrowDown'); const l = Math.hypot(x, y) || 1; this.x = x / l; this.y = y / l; return this;
  }
}

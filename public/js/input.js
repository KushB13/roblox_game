// Keyboard, mouse, gamepad and touch, merged into one input record.
const down = new Set();
const K = { left: ['KeyA', 'ArrowLeft'], right: ['KeyD', 'ArrowRight'], up: ['KeyW', 'ArrowUp'], down: ['KeyS', 'ArrowDown'], j: ['Space', 'KeyK', 'Mouse2'], b: ['ShiftLeft', 'ShiftRight', 'KeyL', 'Mouse0'], r: ['KeyQ', 'KeyE'] };
const any = (l) => l.some((k) => down.has(k));
export const touch = { x: 0, y: 0, j: 0, b: 0, r: 0 };
export const state = { active: false, press: () => {} };
let padStart = false;
addEventListener('keydown', (e) => {
  if (e.target.matches?.('input,select')) return;
  if (state.active && (e.code === 'Space' || e.code === 'Tab' || e.code.startsWith('Arrow'))) e.preventDefault();
  if (!e.repeat) { down.add(e.code); state.press(e.code); }
});
addEventListener('keyup', (e) => { down.delete(e.code); if (e.code === 'Tab') state.press('-Tab'); });
addEventListener('blur', () => down.clear());
addEventListener('pointerdown', (e) => { if (e.pointerType === 'mouse' && state.active && e.target.tagName === 'CANVAS') down.add('Mouse' + e.button); });
addEventListener('pointerup', (e) => down.delete('Mouse' + e.button));
addEventListener('contextmenu', (e) => { if (state.active) e.preventDefault(); });

export function read() {
  let x = (any(K.right) ? 1 : 0) - (any(K.left) ? 1 : 0), y = (any(K.up) ? 1 : 0) - (any(K.down) ? 1 : 0);
  let j = any(K.j), b = any(K.b), r = any(K.r);
  for (const p of navigator.getGamepads?.() || []) {
    if (!p) continue;
    if (Math.hypot(p.axes[0], p.axes[1]) > .25) { x = p.axes[0]; y = -p.axes[1]; }
    const q = (i) => p.buttons[i]?.pressed;
    x += (q(15) ? 1 : 0) - (q(14) ? 1 : 0); y += (q(12) ? 1 : 0) - (q(13) ? 1 : 0);
    j ||= q(0); b ||= q(1) || q(7); r ||= q(2) || q(4) || q(5);
    if (q(9) && !padStart) state.press('Escape'); padStart = !!q(9);
    break;
  }
  if (touch.x || touch.y) { x = touch.x; y = touch.y; }
  const m = Math.hypot(x, y); if (m > 1) { x /= m; y /= m; }
  return { x, y, j: +(j || !!touch.j), b: +(b || !!touch.b), r: +(r || !!touch.r) };
}
export function bindTouch(root) {
  const pad = root.querySelector('.stick'), nub = pad.firstElementChild; let id = null;
  const move = (e) => { const q = pad.getBoundingClientRect(); let dx = (e.clientX - q.x - q.width / 2) / (q.width / 2), dy = -(e.clientY - q.y - q.height / 2) / (q.height / 2); const h = Math.hypot(dx, dy); if (h > 1) { dx /= h; dy /= h; } touch.x = h > .18 ? dx : 0; touch.y = h > .18 ? dy : 0; nub.style.transform = `translate(${dx * 38}px,${-dy * 38}px)`; };
  pad.addEventListener('pointerdown', (e) => { id = e.pointerId; pad.setPointerCapture(id); move(e); });
  pad.addEventListener('pointermove', (e) => { if (e.pointerId === id) move(e); });
  const end = (e) => { if (e.pointerId === id) { id = null; touch.x = touch.y = 0; nub.style.transform = ''; } };
  pad.addEventListener('pointerup', end); pad.addEventListener('pointercancel', end);
  for (const b of root.querySelectorAll('[data-k]')) { const k = b.dataset.k; b.addEventListener('pointerdown', (e) => { b.setPointerCapture(e.pointerId); touch[k] = 1; e.preventDefault(); }); for (const n of ['pointerup', 'pointercancel']) b.addEventListener(n, () => { touch[k] = 0; }); }
}

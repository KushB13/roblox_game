// Car models. Each body is an original side profile, extruded, with lamps, glass and extras.
import * as T from '../vendor/three.module.js';
import { BLUES, ORANGES, ACCENTS, cleanLoadout } from '../shared/catalog.js';

// hull/glass: side profile (x forward, y up). wheels: [x, radius]. d: body half-width.
const B = {
  kestrel: { d: 1.45, hull: [[-3.7, -.55], [-3.6, .35], [-2.9, .62], [-1, .6], [1.2, .28], [3.3, -.25], [3.8, -.6], [3.5, -.85], [-3.4, -.85]], glass: [[-2.2, .5], [-1.4, 1.25], [.1, 1.2], [1.5, .25]], wheels: [[-2.3, .78], [2.25, .72]],
    extra: (a) => { a.box(-3.3, 1.25, 0, 1.1, .12, 3.1, 'accent'); a.box(-3.3, .85, .9, .2, .8, .14, 'dark'); a.box(-3.3, .85, -.9, .2, .8, .14, 'dark'); a.box(3.2, -.82, 0, 1.2, .1, 3, 'accent'); } },
  ingot: { d: 1.5, hull: [[-3.6, -.7], [-3.6, .5], [-.4, .5], [-.2, .55], [2, .5], [3.4, .3], [3.55, -.7]], glass: [[-.9, .45], [-.7, 1.45], [1.1, 1.45], [1.9, .45]], wheels: [[-2.2, .95], [2.2, .95]],
    extra: (a) => { a.box(-2.3, .75, 1.35, 2.6, .5, .22, 'paint'); a.box(-2.3, .75, -1.35, 2.6, .5, .22, 'paint'); a.box(3.6, -.35, 0, .3, .7, 2.8, 'metal'); a.box(.2, 1.6, 0, .3, .22, 2.3, 'lamp'); a.cyl(-.95, 1.05, 1.2, .14, 1.5, 'metal'); a.cyl(-.95, 1.05, -1.2, .14, 1.5, 'metal'); } },
  pip: { d: 1.4, hull: [[-3, -.7], [-3.25, .1], [-2.9, .8], [-1.5, 1.05], [.8, .75], [2.6, .5], [3.2, 0], [3.2, -.7]], glass: [[-2.5, .8], [-1.7, 1.75], [.1, 1.8], [1.1, 1.3], [1.6, .55]], wheels: [[-1.95, .8], [2, .8]],
    extra: (a) => { a.ball(2.75, .35, .95, .42, 'lamp'); a.ball(2.75, .35, -.95, .42, 'lamp'); a.box(-3.2, -.45, 0, .25, .35, 2.5, 'accent'); a.box(3.2, -.5, 0, .25, .3, 2.5, 'accent'); } },
  mudlark: { d: 1.0, hull: [[-3, -.4], [-3.2, .3], [-1.5, .55], [1, .3], [3.4, .1], [3.6, -.3], [2.8, -.6], [-2.6, -.6]], glass: [[-1, .4], [-.8, .75], [.5, .7], [.7, .3]], wheels: [[-2.4, 1.15], [2.4, 1.05]],
    extra: (a) => { for (const z of [.85, -.85]) { a.bar(-1.9, .4, -1.1, 1.75, z, 'accent'); a.bar(-1.1, 1.75, .6, 1.65, z, 'accent'); a.bar(.6, 1.65, 1.6, .3, z, 'accent'); } a.box(-1.1, 1.75, 0, .16, .16, 1.8, 'accent'); a.box(.6, 1.65, 0, .16, .16, 1.8, 'accent'); a.box(-2.6, .8, 0, 1.1, .7, 1.3, 'metal'); a.ball(.7, 1.9, .5, .25, 'lamp'); a.ball(.7, 1.9, -.5, .25, 'lamp'); } },
  sable: { d: 1.45, hull: [[-3.9, -.5], [-3.85, .55], [-2.6, .65], [.6, .5], [3.3, .35], [3.75, .1], [3.7, -.75], [-3.6, -.75]], glass: [[-2.7, .55], [-1.5, 1.3], [-.1, 1.3], [.9, .45]], wheels: [[-2.35, .9], [2.35, .82]],
    extra: (a) => { a.box(1.8, .72, 0, 1.1, .5, 1.1, 'metal'); a.box(2.1, 1, 0, .5, .16, .9, 'accent'); a.box(-3.7, .72, 0, .5, .2, 2.9, 'accent'); a.box(3.76, -.1, 0, .1, .35, 2.4, 'dark'); a.cyl(.2, -.7, 1.45, .13, 2.4, 'metal', 1); a.cyl(.2, -.7, -1.45, .13, 2.4, 'metal', 1); } },
  bento: { d: 1.5, hull: [[-3.4, -.75], [-3.45, 1.5], [-3.1, 1.75], [1.4, 1.75], [2.6, .6], [3.3, .4], [3.4, -.75]], glass: [[1.0, .55], [1.0, 1.5], [1.5, 1.5], [2.35, .6]], wheels: [[-2.2, .82], [2.2, .82]],
    extra: (a) => { a.box(-1.2, 1.88, 0, 3.6, .14, 2.3, 'accent'); a.box(-2.2, 2.02, 0, .9, .2, 1.2, 'metal'); a.box(-1.2, .95, 1.53, 2.7, .75, .06, 'glass'); a.box(3.4, -.4, 0, .25, .4, 2.7, 'accent'); } },
};
const shape = (p) => { const s = new T.Shape(); p.forEach(([x, y], i) => (i ? s.lineTo(x, y) : s.moveTo(x, y))); s.closePath(); return s; };
const ext = (p, d, b = .14) => { const g = new T.ExtrudeGeometry(shape(p), { depth: d * 2 - b * 2, bevelEnabled: true, bevelSize: b * .6, bevelThickness: b, bevelSegments: 2 }); g.translate(0, 0, -d + b); return g; };

function decalTexture(kind, base, accent) {
  if (kind === 'none') return null;
  const c = document.createElement('canvas'); c.width = 512; c.height = 192;
  const g = c.getContext('2d'); g.fillStyle = base; g.fillRect(0, 0, 512, 192); g.fillStyle = accent; g.strokeStyle = accent;
  if (kind === 'slash') for (const [x, w] of [[150, 60], [235, 26], [280, 12]]) { g.beginPath(); g.moveTo(x, 192); g.lineTo(x + 90, 0); g.lineTo(x + 90 + w, 0); g.lineTo(x + w, 192); g.fill(); }
  if (kind === 'twin') { g.fillRect(0, 84, 512, 14); g.fillRect(0, 108, 512, 7); }
  if (kind === 'spots') for (let i = 0; i < 26; i++) { g.beginPath(); g.arc((i * 83) % 512, (i * 47) % 192, 8 + (i * 7) % 13, 0, 7); g.fill(); }
  if (kind === 'teeth') for (let i = 0; i < 7; i++) { g.beginPath(); g.moveTo(330 + i * 26, 92); g.lineTo(356 + i * 26, 92); g.lineTo(343 + i * 26, 132); g.fill(); }
  if (kind === 'waves') { g.lineWidth = 11; for (const y of [80, 112, 144]) { g.beginPath(); for (let x = 0; x <= 512; x += 8) g.lineTo(x, y + Math.sin(x / 26) * 11); g.stroke(); } }
  const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; t.wrapS = t.wrapT = T.ClampToEdgeWrapping;
  t.repeat.set(1 / 8, 1 / 3); t.offset.set(.5, .38);            // profile units → texture
  return t;
}

function wheel(kind, r, M) {
  const g = new T.Group(), w = .72;
  const cyl = (rr, ww, m, seg = 20) => { const k = new T.Mesh(new T.CylinderGeometry(rr, rr, ww, seg), m); k.rotation.x = Math.PI / 2; k.castShadow = true; g.add(k); return k; };
  const box = (x, y, z, a, b, c, m, rz = 0) => { const k = new T.Mesh(new T.BoxGeometry(a, b, c), m); k.position.set(x, y, z); k.rotation.z = rz; g.add(k); };
  cyl(r, w, M.tyre, kind === 'cog' ? 10 : 22);
  if (kind === 'disc') { cyl(r * .72, w + .08, M.metal); cyl(r * .2, w + .14, M.accent); }
  else if (kind === 'halo') { const t = new T.Mesh(new T.TorusGeometry(r * .66, .09, 8, 24), M.lit); t.position.z = w / 2 + .02; g.add(t); cyl(r * .3, w + .08, M.metal); }
  else {
    cyl(r * .66, w + .04, M.dark);
    const n = kind === 'cog' ? 8 : 5;
    for (let i = 0; i < n; i++) { const a = i / n * Math.PI * 2; box(Math.cos(a) * r * .33, Math.sin(a) * r * .33, w / 2 + .03, r * .62, r * .17, .08, kind === 'cog' ? M.accent : M.metal, a); }
    if (kind !== 'spoke') for (let i = 0; i < 12; i++) { const a = i / 12 * Math.PI * 2; box(Math.cos(a) * r, Math.sin(a) * r, 0, .2, .24, w + .04, kind === 'cog' ? M.metal : M.tyre, a); }
  }
  return g;
}

function topper(kind, M) {
  const g = new T.Group(), add = (geo, m, x = 0, y = 0, z = 0) => { const k = new T.Mesh(geo, m); k.position.set(x, y, z); k.castShadow = true; g.add(k); return k; };
  const c = (h, o = {}) => new T.MeshStandardMaterial({ color: h, roughness: .5, ...o });
  if (kind === 'cone') { add(new T.BoxGeometry(1.1, .12, 1.1), c('#ff6a13'), 0, .06); add(new T.ConeGeometry(.42, 1.2, 16), c('#ff6a13'), 0, .7); add(new T.CylinderGeometry(.2, .29, .26, 16), c('#fff'), 0, .72); }
  if (kind === 'bowler') { add(new T.CylinderGeometry(.85, .85, .1, 20), c('#23282b'), 0, .06); add(new T.SphereGeometry(.55, 16, 10), c('#23282b'), 0, .35); add(new T.CylinderGeometry(.57, .57, .16, 20), M.accent, 0, .2); }
  if (kind === 'prop') { add(new T.SphereGeometry(.5, 16, 8, 0, 7, 0, 1.6), M.accent); add(new T.CylinderGeometry(.05, .05, .4), M.metal, 0, .65); const p = add(new T.BoxGeometry(1.7, .06, .24), c('#ffd84a'), 0, .86); g.userData.spin = p; }
  if (kind === 'crown') { const y = c('#ffc93c', { metalness: .7, roughness: .25 }); add(new T.CylinderGeometry(.55, .48, .35, 16, 1, true), Object.assign(y, { side: T.DoubleSide }), 0, .2); for (let i = 0; i < 6; i++) { const a = i / 6 * 6.283; add(new T.ConeGeometry(.15, .4, 6), y, Math.cos(a) * .52, .55, Math.sin(a) * .52); } }
  if (kind === 'fish') { const f = c('#7fd1d8', { metalness: .4 }); const b = add(new T.SphereGeometry(.5, 16, 10), f, 0, .5); b.scale.set(1.7, .75, .5); add(new T.ConeGeometry(.42, .6, 4), f, -1, .5).rotation.z = -1.57; add(new T.SphereGeometry(.09), c('#111'), .55, .6, .2); }
  if (kind === 'duck') { const y = c('#ffd21f'); add(new T.SphereGeometry(.6, 16, 12), y, 0, .5).scale.set(1.2, .8, .9); add(new T.SphereGeometry(.38, 16, 12), y, .42, 1.15); add(new T.ConeGeometry(.16, .4, 8), c('#ff7a1a'), .88, 1.1).rotation.z = -1.57; add(new T.SphereGeometry(.06), c('#111'), .66, 1.27, .24); }
  return g;
}

export const teamColor = (load, team) => (team ? ORANGES[load.orange] : BLUES[load.blue])[1];

export function buildCar(rawLoad, team) {
  const L = cleanLoadout(rawLoad), S = B[L.body], paint = teamColor(L, team), accent = ACCENTS[L.accent][1];
  const fin = { gloss: { roughness: .28, metalness: .15 }, matte: { roughness: .9, metalness: 0 }, chrome: { roughness: .12, metalness: .85 }, glow: { roughness: .4, emissive: new T.Color(paint), emissiveIntensity: .45 } }[L.finish];
  const std = (color, o = {}) => new T.MeshStandardMaterial({ color, roughness: .5, ...o });
  const M = { paint: std(paint, fin), accent: std(accent, { roughness: .4 }), dark: std('#1a2124', { roughness: .7 }), metal: std('#b9c4c6', { metalness: .6, roughness: .3 }), glass: std('#0e2830', { roughness: .08, metalness: .5 }), tyre: std('#20272a', { roughness: .95 }), lamp: std('#fff7da', { emissive: '#ffe9a8', emissiveIntensity: 1.4 }), tail: std('#ff3b30', { emissive: '#ff2a1f', emissiveIntensity: 1.2 }), lit: std(accent, { emissive: new T.Color(accent), emissiveIntensity: 1 }) };
  const tex = decalTexture(L.decal, paint, accent);
  const side = tex ? std('#ffffff', { ...fin, map: tex }) : M.paint;
  const root = new T.Group(), body = new T.Group(); root.add(body);
  const add = (g, m) => { const k = new T.Mesh(g, m); k.castShadow = true; body.add(k); return k; };
  add(ext(S.hull, S.d), [side, M.paint]);
  add(ext(S.glass, S.d * .8, .1), M.glass);
  const roof = Math.max(...S.glass.map((p) => p[1]), ...S.hull.map((p) => p[1])), rp = [...S.glass, ...S.hull].filter((p) => p[1] > roof - .12), rx = rp.reduce((s, p) => s + p[0], 0) / rp.length;
  const api = {
    box: (x, y, z, a, b, c, m) => add(new T.BoxGeometry(a, b, c), M[m]).position.set(x, y, z),
    ball: (x, y, z, r, m) => add(new T.SphereGeometry(r, 14, 10), M[m]).position.set(x, y, z),
    cyl: (x, y, z, r, h, m, flat) => { const k = add(new T.CylinderGeometry(r, r, h, 10), M[m]); k.position.set(x, y, z); if (flat) k.rotation.z = Math.PI / 2; },
    bar: (x1, y1, x2, y2, z, m) => { const k = add(new T.CylinderGeometry(.09, .09, Math.hypot(x2 - x1, y2 - y1), 8), M[m]); k.position.set((x1 + x2) / 2, (y1 + y2) / 2, z); k.rotation.z = Math.atan2(y2 - y1, x2 - x1) - Math.PI / 2; },
  };
  S.extra(api);
  const nose = Math.max(...S.hull.map((p) => p[0])), tail = Math.min(...S.hull.map((p) => p[0]));
  for (const z of [S.d * .62, -S.d * .62]) { if (L.body !== 'pip' && L.body !== 'mudlark') api.box(nose - .28, -.12, z, .42, .24, .6, 'lamp'); add(new T.BoxGeometry(.12, .24, .6), M.tail).position.set(tail - .02, .1, z); }
  const jet = add(new T.CylinderGeometry(.42, .3, .7, 14, 1, true), Object.assign(M.metal.clone(), { side: T.DoubleSide })); jet.rotation.z = Math.PI / 2; jet.position.set(tail - .25, -.25, 0);
  const wheels = [];
  for (const [x, r] of S.wheels) for (const z of [S.d + .02, -S.d - .02]) { const w = wheel(L.wheels, r, M); w.position.set(x, r - 1.6, z); if (z < 0) w.rotation.y = Math.PI; w.userData.r = r; body.add(w); wheels.push(w); }
  const top = topper(L.topper, M); top.position.set(rx, roof + .06, 0); body.add(top);
  if (L.body === 'mudlark') top.position.set(-.25, 1.75, 0);
  root.userData = { wheels, top, tail, load: L, paint, dispose() { root.traverse((o) => { o.geometry?.dispose(); }); for (const k in M) M[k].dispose(); side.dispose(); tex?.dispose(); } };
  return root;
}

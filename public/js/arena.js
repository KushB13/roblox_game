// "Tidewater Yard": a floating dockside stadium at dusk. All geometry and textures are made here.
import * as T from '../vendor/three.module.js';
import { A } from '../shared/sim.js';
export const BLUE = '#2f7bff', ORANGE = '#ff7a1a';
const Z0 = -15, Z1 = 9;
const tex = (w, h, f, srgb = true) => { const c = document.createElement('canvas'); c.width = w; c.height = h; f(c.getContext('2d'), w, h); const t = new T.CanvasTexture(c); if (srgb) t.colorSpace = T.SRGBColorSpace; t.anisotropy = 8; return t; };
const FONT = '"Big Shoulders", Impact, sans-serif';

// Rectangular sheet swept along a 2D path; u follows x so textures line up with the pitch
function sheet(path, z0, z1, u) {
  const p = [], uv = [], ix = [];
  path.forEach(([x, y], i) => { p.push(x, y, z0, x, y, z1); const k = u ? u(x, y, i) : i / (path.length - 1); uv.push(k, 1, k, 0); if (i) { const a = i * 2 - 2; ix.push(a, a + 1, a + 2, a + 1, a + 3, a + 2); } });
  const g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(p, 3)); g.setAttribute('uv', new T.Float32BufferAttribute(uv, 2)); g.setIndex(ix); g.computeVertexNormals(); return g;
}
const arc = (cx, cy, r, a0, a1, n) => Array.from({ length: n + 1 }, (_, i) => { const a = a0 + (a1 - a0) * i / n; return [cx + Math.cos(a) * r, cy + Math.sin(a) * r]; });

export function buildArena(scene) {
  const add = (g, m, x = 0, y = 0, z = 0) => { const k = new T.Mesh(g, m); k.position.set(x, y, z); scene.add(k); return k; };
  const std = (color, o = {}) => new T.MeshStandardMaterial({ color, roughness: .8, ...o });
  const lit = (color, i = 1) => new T.MeshBasicMaterial({ color: new T.Color(color).multiplyScalar(i) });

  // Sky, sun haze and sea
  add(new T.PlaneGeometry(900, 330), new T.MeshBasicMaterial({ fog: false, map: tex(1024, 512, (g, w, h) => {
    const k = g.createLinearGradient(0, 0, 0, h); [[0, '#0d3142'], [.38, '#1f6673'], [.62, '#6fa79a'], [.78, '#f0c58a'], [.9, '#f28f6b'], [1, '#c96a63']].forEach(([a, c]) => k.addColorStop(a, c)); g.fillStyle = k; g.fillRect(0, 0, w, h);
    for (let i = 0; i < 130; i++) { g.fillStyle = `rgba(255,255,255,${Math.random() * .7})`; g.fillRect(Math.random() * w, Math.random() * h * .4, 1.4, 1.4); }
    for (let i = 0; i < 26; i++) { const x = Math.random() * w, y = h * (.45 + Math.random() * .42), l = 60 + Math.random() * 190; const c = g.createLinearGradient(x, 0, x + l, 0); c.addColorStop(0, 'rgba(255,220,190,0)'); c.addColorStop(.5, 'rgba(255,226,200,.33)'); c.addColorStop(1, 'rgba(255,220,190,0)'); g.fillStyle = c; g.beginPath(); g.ellipse(x + l / 2, y, l / 2, 3 + Math.random() * 7, 0, 0, 7); g.fill(); }
  }) }), 0, 120, -330);
  add(new T.PlaneGeometry(900, 330), std('#1c5560', { roughness: .35, metalness: .3 }), 0, -26, -170).rotation.x = -Math.PI / 2;

  // Cranes and stacked containers on the far quay
  const sil = new T.MeshBasicMaterial({ color: '#21505a' }), sil2 = new T.MeshBasicMaterial({ color: '#2f6a70' });
  for (const [x, h, s] of [[-190, 90, 1], [-120, 70, -1], [128, 82, -1], [205, 66, 1]]) {
    for (const dx of [-7, 7]) add(new T.BoxGeometry(2, h, 2), sil, x + dx, h / 2 - 24, -240);
    add(new T.BoxGeometry(76, 3, 3), sil, x + s * 14, h - 24, -240); add(new T.BoxGeometry(2, 20, 2), sil, x, h - 14, -240);
    const c = add(new T.BoxGeometry(44, .8, .8), sil, x + s * 20, h - 14, -240); c.rotation.z = -s * .42;
    add(new T.BoxGeometry(.6, 26, .6), sil, x + s * 38, h - 38, -240); add(new T.SphereGeometry(1.4), lit('#ff6a55', 1.4), x, h - 3, -238);
  }
  for (let i = 0; i < 46; i++) add(new T.BoxGeometry(17, 8, 8), i % 3 ? sil2 : sil, -270 + (i * 53) % 540, -20 + (i % 3) * 8.2, -225);

  // Stands and crowd
  const stand = std('#12313a');
  for (let r = 0; r < 9; r++) add(new T.BoxGeometry(236, 3.2, 6.4), r % 2 ? stand : std('#153840'), 0, 4 + r * 3.2, -31 - r * 5.6);
  add(new T.BoxGeometry(240, 2.4, 30), std('#0f2a33'), 0, 48, -78); add(new T.BoxGeometry(240, .5, .6), lit('#ffe7b0', 1.2), 0, 46.6, -62.8);
  for (let x = -110; x <= 110; x += 44) add(new T.BoxGeometry(1.6, 20, 1.6), std('#0f2a33'), x, 38, -76);
  const N = 1150, crowd = new T.InstancedMesh(new T.CapsuleGeometry(.75, 1.1, 3, 7), std('#fff'), N), M = new T.Matrix4(), C = new T.Color(), seats = [];
  const mix = ['#e9f3ee', '#ffd84a', '#1b2a30', '#79c9c0', '#ff6a55'];
  for (let i = 0; i < N; i++) { const r = i % 9, x = -114 + Math.random() * 228; seats.push([x, 6.9 + r * 3.2, -30.5 - r * 5.6 + Math.random() * 2, Math.random() * 6.28]); C.set(Math.random() < .5 ? (x < 0 ? BLUE : ORANGE) : mix[i % 5]).multiplyScalar(.3); crowd.setColorAt(i, C); }
  crowd.name = 'crowd'; scene.add(crowd);

  // Pitch, ramps and front skirt
  const ramp = (s) => arc(s * A.RAMPX, A.RAMP, A.RAMP, -Math.PI / 2, -Math.PI / 2 + s * Math.PI / 4, 12);
  const floor = [...ramp(-1).reverse(), ...ramp(1)];
  const deck = tex(2048, 512, (g, w, h) => {
    const X = (x) => (x / A.W + 1) / 2 * w;
    const k = g.createLinearGradient(0, 0, w, 0); [[0, '#2a5fd0'], [.16, '#2b6f9e'], [.42, '#2f8577'], [.58, '#3f8a68'], [.84, '#a97a3c'], [1, '#d9692a']].forEach(([a, c]) => k.addColorStop(a, c)); g.fillStyle = k; g.fillRect(0, 0, w, h);
    for (let i = 0; i < 30; i++) if (i % 2) { g.fillStyle = 'rgba(255,255,255,.055)'; g.fillRect(i * w / 30, 0, w / 30, h); }
    for (let y = 0; y < h; y += 32) { g.fillStyle = 'rgba(0,25,30,.13)'; g.fillRect(0, y, w, 2); }
    g.strokeStyle = g.fillStyle = 'rgba(244,255,248,.92)'; g.lineWidth = 7;
    g.fillRect(w / 2 - 4, 0, 8, h);
    // Compass mark at centre: four darts, not a ring of spokes
    for (let q = 0; q < 4; q++) { g.save(); g.translate(w / 2, h / 2); g.scale(1, 1.55); g.rotate(q * Math.PI / 2 + Math.PI / 4); g.beginPath(); g.moveTo(26, -20); g.lineTo(112, 0); g.lineTo(26, 20); g.fillStyle = q === 0 || q === 3 ? '#ff9a4d' : '#6fa5ff'; g.fill(); g.restore(); }
    g.beginPath(); g.ellipse(w / 2, h / 2, 24, 37, 0, 0, 7); g.fillStyle = '#f4fff8'; g.fill();
    for (const s of [-1, 1]) for (let i = 0; i < 4; i++) { const x = X(s * (30 + i * 6)); g.beginPath(); g.moveTo(x, h * .3); g.lineTo(x + s * 34, h * .5); g.lineTo(x, h * .7); g.lineWidth = 11; g.strokeStyle = `rgba(244,255,248,${.2 + i * .18})`; g.stroke(); }
    for (const s of [-1, 1]) { g.fillStyle = 'rgba(244,255,248,.9)'; g.fillRect(X(s * 63) - 4, 0, 8, h); }
  });
  const fl = add(sheet(floor, Z0, Z1, (x) => (x / A.W + 1) / 2), std('#fff', { map: deck, roughness: .55, side: T.DoubleSide })); fl.receiveShadow = true;
  const skirt = new T.Shape(); skirt.moveTo(-A.W - A.POCKET - 3, -14); [[-A.W - A.POCKET - 3, A.LIP], ...floor, [A.W + A.POCKET + 3, A.LIP], [A.W + A.POCKET + 3, -14]].forEach((p) => skirt.lineTo(...p));
  add(new T.ShapeGeometry(skirt), std('#0f2c35'), 0, 0, Z1);
  for (let x = -84; x <= 84; x += 12) add(new T.BoxGeometry(.5, 9, .4), std('#1b444e'), x, -8, Z1 + .2);
  add(new T.BoxGeometry(190, 1.2, .5), std('#ffd84a'), 0, -4.4, Z1 + .3);

  // Neon edges
  const tube = (pts, col, r = .22, i = 1.25) => add(new T.TubeGeometry(new T.CatmullRomCurve3(pts, false, 'catmullrom', .02), pts.length * 3, r, 6), lit(col, i));
  for (const s of [-1, 1]) {
    const col = s < 0 ? BLUE : ORANGE, soft = s < 0 ? '#79aaff' : '#ffae70';
    const wall = [[s * A.W, A.TOP], [s * A.W, A.H - A.RT], ...arc(s * (A.W - A.RT), A.H - A.RT, A.RT, s > 0 ? 0 : Math.PI, Math.PI / 2, 12), [0, A.H]];
    for (const z of [Z0, Z1]) { tube([[0, 0], ...ramp(s)].map((p) => new T.Vector3(p[0], p[1] + .1, z)), soft); tube(wall.map((p) => new T.Vector3(p[0], p[1], z)), soft, .18); }
    const glass = new T.MeshStandardMaterial({ color: col, transparent: true, opacity: .13, side: T.DoubleSide, depthWrite: false, roughness: .1 });
    add(sheet(wall, Z0, Z1), glass);
    // Goal bay: floor, roof, back, net and lit mouth
    const gx = s * (A.W + A.POCKET / 2), gh = A.TOP - A.LIP, gd = Z1 - Z0, zc = (Z0 + Z1) / 2;
    add(new T.BoxGeometry(A.POCKET, .8, gd), std(col, { emissive: col, emissiveIntensity: .25 }), gx, A.LIP - .4, zc).receiveShadow = true;
    add(new T.BoxGeometry(A.POCKET + 1, 1, gd + .6), std('#173b45'), gx, A.TOP + .5, zc);
    add(new T.BoxGeometry(1, gh + 2, gd + .6), std('#173b45'), s * (A.W + A.POCKET + .5), A.LIP + gh / 2, zc);
    const net = tex(128, 128, (g) => { g.strokeStyle = '#fff'; g.lineWidth = 5; for (const a of [0, 64]) { g.beginPath(); g.moveTo(a, 0); g.lineTo(a + 64, 64); g.lineTo(a, 128); g.moveTo(a + 64, 0); g.lineTo(a, 64); g.lineTo(a + 64, 128); g.stroke(); } });
    net.wrapS = net.wrapT = T.RepeatWrapping; net.repeat.set(4, 5);
    const nm = new T.MeshBasicMaterial({ map: net, color: soft, transparent: true, opacity: .4, side: T.DoubleSide, depthWrite: false });
    add(new T.PlaneGeometry(A.POCKET, gh), nm, gx, A.LIP + gh / 2, Z0); 
    const nb = add(new T.PlaneGeometry(gd, gh), nm, s * (A.W + A.POCKET - .1), A.LIP + gh / 2, zc); nb.rotation.y = Math.PI / 2;
    add(new T.PlaneGeometry(A.POCKET, gh), new T.MeshBasicMaterial({ color: col, transparent: true, opacity: .16, depthWrite: false }), gx, A.LIP + gh / 2, Z0 + .2);
    for (const z of [Z0, Z1]) add(new T.BoxGeometry(1, gh + 1, 1), lit(col, 1.5), s * (A.W + .2), A.LIP + gh / 2, z);
    for (const y of [A.LIP, A.TOP]) add(new T.BoxGeometry(1, 1, gd), lit(col, 1.5), s * (A.W + .2), y, zc);
    const pl = new T.PointLight(col, 1500, 75, 1.7); pl.position.set(s * (A.W - 2), 15, 4); scene.add(pl);
    // Float tanks under each end
    for (const z of [-10, 2]) { const f = add(new T.CylinderGeometry(4, 4, 26, 20), std(col, { roughness: .4 }), s * 84, -16, z); f.rotation.z = Math.PI / 2; }
    // Lamp masts with soft beams
    add(new T.BoxGeometry(2, 90, 2), std('#0f2a33'), s * 104, 22, -26); add(new T.BoxGeometry(17, 8, 1.6), std('#16363f'), s * 101, 66, -25);
    for (let i = 0; i < 8; i++) add(new T.CircleGeometry(1.5, 16), lit('#fff4d2', 2), s * (95 + (i % 4) * 4), 68 - (i > 3 ? 4 : 0), -24);
    const beam = add(new T.ConeGeometry(30, 100, 32, 1, true), new T.MeshBasicMaterial({ transparent: true, depthWrite: false, side: T.DoubleSide, blending: T.AdditiveBlending, color: '#ffeec4', map: tex(4, 128, (g) => { const k = g.createLinearGradient(0, 0, 0, 128); k.addColorStop(0, '#2b2b2b'); k.addColorStop(1, '#000'); g.fillStyle = k; g.fillRect(0, 0, 4, 128); }) }), s * 74, 26, -24); beam.rotation.z = s * -.55; beam.name = 'beam';
  }
  // Barrier boards behind the pitch
  const words = ['VOLT DERBY', 'TIDEWATER YARD', 'GASKET & SONS', 'MARLOW ROPEWORKS', 'BRINE COLA', 'HALYARD TYRES'];
  const boards = tex(4096, 128, (g, w, h) => { const n = 8; for (let i = 0; i < n; i++) { const l = i < n / 2; g.fillStyle = i % 2 ? '#0f2c35' : l ? '#2461d4' : '#e8651a'; g.fillRect(i * w / n, 0, w / n, h); g.fillStyle = '#f4fff8'; g.font = `900 82px ${FONT}`; g.textAlign = 'center'; g.textBaseline = 'middle'; g.fillText(words[i % words.length], (i + .5) * w / n, h / 2 + 5, w / n - 50); } });
  add(new T.PlaneGeometry(176, 5.5), new T.MeshBasicMaterial({ map: boards }), 0, 3, Z0 - 6); add(new T.BoxGeometry(176, .5, .8), lit('#ffd84a'), 0, 6, Z0 - 6);
  add(new T.PlaneGeometry(176, 14), std('#123640'), 0, 0, Z0 - 3).rotation.x = -Math.PI / 2;
  // Lantern strings
  const lp = [], lc = [];
  for (let k = 0; k < 4; k++) for (let i = 0; i <= 26; i++) { const t = i / 26; lp.push(-104 + t * 208, 62 - Math.sin((t * 4 % 1) * Math.PI) * 7 - k * 1.5, -30 - k * 9); C.set(['#ffd99a', '#ffb37a', '#fff0cf', '#9fe6d6'][(i + k) % 4]); lc.push(C.r, C.g, C.b); }
  const lg = new T.BufferGeometry(); lg.setAttribute('position', new T.Float32BufferAttribute(lp, 3)); lg.setAttribute('color', new T.Float32BufferAttribute(lc, 3));
  const dot = tex(64, 64, (g) => { const k = g.createRadialGradient(32, 32, 2, 32, 32, 32); k.addColorStop(0, '#fff'); k.addColorStop(.3, 'rgba(255,255,255,.8)'); k.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = k; g.fillRect(0, 0, 64, 64); });
  scene.add(new T.Points(lg, new T.PointsMaterial({ size: 4.4, map: dot, vertexColors: true, transparent: true, depthWrite: false, blending: T.AdditiveBlending })));

  scene.add(new T.HemisphereLight('#bfe6e4', '#2d4a4a', 1.5));
  const sun = new T.DirectionalLight('#ffe6c2', 2.6); sun.position.set(-26, 95, 48); sun.castShadow = true; sun.shadow.mapSize.set(2048, 1024); sun.shadow.bias = -.0006; sun.shadow.normalBias = .04;
  Object.assign(sun.shadow.camera, { left: -95, right: 95, top: 45, bottom: -45, near: 20, far: 170 }); scene.add(sun);
  const rim = new T.DirectionalLight('#8fd8ff', 1.1); rim.position.set(30, 30, -50); scene.add(rim);

  let cheer = 0;
  return {
    sun, cheer(v) { cheer = Math.max(cheer, v); },
    update(t, dt) {
      cheer *= Math.exp(-.7 * dt);
      seats.forEach((s, i) => { M.makeTranslation(s[0], s[1] + Math.max(0, Math.sin(t * (4 + cheer * 7) + s[3])) * (.18 + cheer * 1.7), s[2]); crowd.setMatrixAt(i, M); });
      crowd.instanceMatrix.needsUpdate = true;
    },
  };
}

export function buildBall() {
  const map = tex(1024, 512, (g, w, h) => {
    g.fillStyle = '#eef3ea'; g.fillRect(0, 0, w, h);
    g.fillStyle = '#17414c'; g.fillRect(0, h * .43, w, h * .14);
    g.fillStyle = '#ffd84a'; g.fillRect(0, h * .485, w, h * .03);
    for (let i = 0; i < 4; i++) { const x = (i + .5) * w / 4; g.fillStyle = '#17414c'; g.beginPath(); g.arc(x, h / 2, 62, 0, 7); g.fill(); g.fillStyle = '#ff6a55'; g.beginPath(); g.arc(x, h / 2, 40, 0, 7); g.fill(); g.fillStyle = '#eef3ea'; g.beginPath(); g.arc(x, h / 2, 15, 0, 7); g.fill(); g.fillStyle = '#17414c'; g.fillRect(i * w / 4 - 7, 0, 14, h); }
    g.fillRect(0, 0, w, 46); g.fillRect(0, h - 46, w, 46);
  });
  const m = new T.Mesh(new T.SphereGeometry(4, 40, 28), new T.MeshStandardMaterial({ map, roughness: .4, emissive: '#fff', emissiveMap: map, emissiveIntensity: .22 })); m.castShadow = true; m.rotation.x = Math.PI / 2 - .35;
  const root = new T.Group(), spin = new T.Group(); spin.add(m); root.add(spin);
  const halo = new T.Mesh(new T.RingGeometry(4.15, 4.5, 56), new T.MeshBasicMaterial({ color: '#ffffff', transparent: true, opacity: .75, blending: T.AdditiveBlending, depthWrite: false })); root.add(halo);
  root.userData = { spin, halo };
  return root;
}

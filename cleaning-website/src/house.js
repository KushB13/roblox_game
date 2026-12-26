// Builds the cutaway house out of simple shapes. No model files to download.
import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { dirtify } from './dirt.js';

export const C = {
  pink: '#ff6b93', blush: '#ffb3c6', cobalt: '#2149d8', sky: '#8fc4ff', white: '#fffaf2',
  mint: '#86dcc4', teal: '#12958a', sun: '#ffce2e', peach: '#ffb88a', wood: '#c98850',
  oak: '#e6b67c', ink: '#1c2347', steel: '#c9d3de', leaf: '#3f9d56', lawn: '#4faf5c', red: '#ee4b3a',
};
export const W = 4.1, H = 3, D = 3.8;
// Rooms, left to right, ground floor then upstairs.
export const ROOMS = [
  { id: 'kitchen', name: 'Kitchen', col: -1, floor: 0 },
  { id: 'living', name: 'Living room', col: 0, floor: 0 },
  { id: 'office', name: 'Office', col: 1, floor: 0 },
  { id: 'bathroom', name: 'Bathroom', col: -1, floor: 1 },
  { id: 'bedroom', name: 'Bedroom', col: 0, floor: 1 },
  { id: 'empty', name: 'Empty room', col: 1, floor: 1 },
];
for (const r of ROOMS) {
  r.at = new THREE.Vector3(r.col * W, r.floor * H, 0);
  r.box = new THREE.Box3(
    new THREE.Vector3(r.at.x - W / 2, r.at.y - 0.12, -2.2), new THREE.Vector3(r.at.x + W / 2, r.at.y + H - 0.1, 2.6));
}

/* ---------- materials ---------- */
function canvasTex(w, h, draw, rx = 1, ry = 1) {
  const c = document.createElement('canvas'); c.width = w; c.height = h;
  draw(c.getContext('2d'), w, h);
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace; t.wrapS = t.wrapT = THREE.RepeatWrapping; t.repeat.set(rx, ry); t.anisotropy = 4;
  return t;
}
const planks = (a, b, line, rx, ry) => canvasTex(256, 256, (g, w, h) => {
  for (let i = 0; i < 4; i++) {
    g.fillStyle = i % 2 ? a : b; g.fillRect(0, i * 64, w, 64);
    g.fillStyle = line; g.fillRect(0, i * 64, w, 2); g.fillRect((i * 97) % 256, i * 64, 2, 64);
  }
}, rx, ry);
const checks = (a, b, rx, ry) => canvasTex(128, 128, (g) => {
  g.fillStyle = a; g.fillRect(0, 0, 128, 128); g.fillStyle = b; g.fillRect(0, 0, 64, 64); g.fillRect(64, 64, 64, 64);
}, rx, ry);
const tiles = (a, grout, rx, ry) => canvasTex(128, 128, (g) => {
  g.fillStyle = grout; g.fillRect(0, 0, 128, 128); g.fillStyle = a;
  g.beginPath(); g.roundRect(4, 4, 120, 120, 8); g.fill();
}, rx, ry);

const T = {
  woodfloor: () => planks('#d59a5f', '#c98b50', '#a86d3a', 1.6, 2.4),
  palefloor: () => planks('#ecc794', '#e4ba82', '#c4945a', 1.6, 2.4),
  checks: () => checks('#fffaf2', '#2149d8', 3.5, 3.2),
  tilefloor: () => tiles('#cfe3ff', '#ffffff', 9, 8),
  tilewall: () => tiles('#ffffff', '#a8c6f2', 11, 8),
  roof: () => canvasTex(128, 64, (g) => {
    g.fillStyle = '#2149d8'; g.fillRect(0, 0, 128, 64); g.strokeStyle = '#1636a8'; g.lineWidth = 4;
    for (const [x, y] of [[0, 0], [64, 0], [-32, 32], [32, 32], [96, 32]]) { g.beginPath(); g.roundRect(x, y - 8, 64, 40, 16); g.stroke(); }
  }, 11, 5),
  sky: () => canvasTex(128, 128, (g) => {
    const l = g.createLinearGradient(0, 0, 0, 128); l.addColorStop(0, '#5fb1ff'); l.addColorStop(1, '#d8f0ff');
    g.fillStyle = l; g.fillRect(0, 0, 128, 128); g.fillStyle = '#fff';
    for (const [x, y, r] of [[34, 52, 11], [48, 46, 15], [64, 53, 11], [92, 84, 8], [102, 80, 11], [114, 85, 8]]) { g.beginPath(); g.arc(x, y, r, 0, 7); g.fill(); }
    g.fillStyle = '#62bd62'; g.beginPath(); g.arc(30, 170, 62, 0, 7); g.arc(110, 176, 62, 0, 7); g.fill();
  }),
  rug: () => canvasTex(256, 128, (g) => {
    g.fillStyle = '#fffaf2'; g.fillRect(0, 0, 256, 128); g.fillStyle = '#ffce2e';
    for (let i = 0; i < 8; i += 2) g.fillRect(i * 32 + 8, 0, 24, 128);
  }),
  screen: () => canvasTex(128, 80, (g) => {
    g.fillStyle = '#2149d8'; g.fillRect(0, 0, 128, 80); g.fillStyle = '#fffaf2'; g.fillRect(12, 12, 50, 8); g.fillRect(12, 28, 78, 5); g.fillRect(12, 38, 64, 5);
    g.fillStyle = '#ffce2e'; g.fillRect(12, 54, 34, 14);
  }),
};
const mats = new Map();
function mat(color, { rough = 0.55, metal = 0, tex, glow = 0 } = {}) {
  const k = [color, rough, metal, tex, glow].join();
  if (!mats.has(k)) mats.set(k, dirtify(new THREE.MeshStandardMaterial({
    color: tex ? '#ffffff' : color, roughness: rough, metalness: metal, map: tex ? T[tex]() : null,
    emissive: glow ? color : '#000000', emissiveIntensity: glow,
  })));
  return mats.get(k);
}

/* ---------- shape helpers: y is always the bottom of the piece ---------- */
const geos = new Map();
const geo = (k, make) => geos.get(k) || (geos.set(k, make()), geos.get(k));
function put(p, g, m, x, y, z) {
  const o = new THREE.Mesh(g, m); o.position.set(x, y, z); o.castShadow = o.receiveShadow = true; p.add(o); return o;
}
const box = (p, w, h, d, color, x, y, z, { r = 0.04, ...o } = {}) => {
  r = Math.min(r, w / 2.01, h / 2.01, d / 2.01);
  return put(p, geo(['b', w, h, d, r].join(), () => new RoundedBoxGeometry(w, h, d, r > 0.06 ? 4 : 2, r)), mat(color, o), x, y + h / 2, z);
};
const cyl = (p, r1, r2, h, color, x, y, z, o) =>
  put(p, geo(['c', r1, r2, h].join(), () => new THREE.CylinderGeometry(r1, r2, h, 28)), mat(color, o), x, y + h / 2, z);
const ball = (p, r, color, x, y, z, o) => put(p, geo('s' + r, () => new THREE.SphereGeometry(r, 24, 18)), mat(color, o), x, y, z);
const torus = (p, r, t, color, x, y, z, o) => put(p, geo(['t', r, t].join(), () => new THREE.TorusGeometry(r, t, 12, 28)), mat(color, o), x, y, z);
const group = (p, x = 0, y = 0, z = 0) => { const g = new THREE.Group(); g.position.set(x, y, z); p.add(g); return g; };

function windowOn(p, x, y, w, h, curtain) {
  const z = -D / 2 + 0.05;
  box(p, w + 0.2, h + 0.2, 0.08, C.white, x, y - 0.1, z);
  box(p, w, h, 0.05, '', x, y, z + 0.04, { tex: 'sky', rough: 0.08, r: 0.01 });
  box(p, 0.06, h, 0.05, C.white, x, y, z + 0.07, { r: 0.01 });
  box(p, w, 0.06, 0.05, C.white, x, y + h * 0.52, z + 0.07, { r: 0.01 });
  box(p, w + 0.36, 0.08, 0.24, C.white, x, y - 0.17, z + 0.1);
  if (!curtain) return;
  const rod = cyl(p, 0.025, 0.025, w + 0.9, C.ink, x, 0, z + 0.2); rod.position.y = y + h + 0.2; rod.rotation.z = Math.PI / 2;
  for (const s of [-1, 1]) for (let i = 0; i < 3; i++)
    cyl(p, 0.075, 0.09, h + 0.42, curtain, x + s * (w / 2 + 0.3 - i * 0.12), y - 0.22, z + 0.17, { rough: 0.9 });
}
function frame(p, x, y, w, h, color, dot) {
  box(p, w, h, 0.06, C.white, x, y, -D / 2 + 0.04);
  box(p, w - 0.12, h - 0.12, 0.03, color, x, y + 0.06, -D / 2 + 0.07, { r: 0.01 });
  const b = cyl(p, w * 0.22, w * 0.22, 0.02, dot, x, 0, -D / 2 + 0.09); b.position.y = y + h / 2; b.rotation.x = Math.PI / 2;
}
function plant(p, x, y, z, s = 1) {
  const g = group(p, x, y, z); g.scale.setScalar(s);
  cyl(g, 0.17, 0.12, 0.26, C.pink, 0, 0, 0);
  for (let i = 0; i < 9; i++) {
    const l = ball(g, 0.15, C.leaf, 0, 0, 0); const a = i * 2.4, u = 0.35 + (i % 3) * 0.17;
    l.scale.set(0.42, 1.5, 0.2); l.position.set(Math.cos(a) * 0.13, 0.26 + u * 0.6, Math.sin(a) * 0.13);
    l.rotation.set(Math.sin(a) * 0.6, -a, -Math.cos(a) * 0.6);
  }
}

export function buildHouse(scene) {
  const still = new THREE.Group();   // never moves: merged into one mesh per material
  const live = new THREE.Group();    // moves: tidied, spun or thrown away
  scene.add(live);
  const tidy = [], clutter = [], fans = [];
  // An object that starts askew and settles into place once its room is clean.
  const messy = (room, o, dx, dy, dz, rx, ry, rz) => {
    const to = { p: o.position.clone(), q: o.quaternion.clone() };
    const from = { p: o.position.clone().add(new THREE.Vector3(dx, dy, dz)), q: o.quaternion.clone().multiply(new THREE.Quaternion().setFromEuler(new THREE.Euler(rx, ry, rz))) };
    tidy.push({ room, o, to, from }); return o;
  };
  const junk = (room, o) => { clutter.push({ room, o }); return o; };

  /* shell */
  const wallColors = { kitchen: C.mint, living: C.blush, office: C.sky, bathroom: '', bedroom: C.peach, empty: '#fff0c9' };
  const floors = { kitchen: 'checks', living: 'woodfloor', office: 'palefloor', bathroom: 'tilefloor', bedroom: 'palefloor', empty: 'woodfloor' };
  const R = {}, L = {};
  ROOMS.forEach((r) => {
    const g = (R[r.id] = group(still, r.at.x, r.at.y, 0)); L[r.id] = group(live, r.at.x, r.at.y, 0);
    const bath = r.id === 'bathroom';
    box(g, W, H - 0.12, 0.12, wallColors[r.id], 0, 0, -D / 2 - 0.05, bath ? { tex: 'tilewall', rough: 0.15, r: 0.01 } : { rough: 0.85, r: 0.01 });
    box(g, W - 0.1, 0.05, D, '', 0, -0.03, 0, { tex: floors[r.id], rough: r.id === 'kitchen' || bath ? 0.16 : 0.4, r: 0.01 });
    box(g, W - 0.12, 0.16, 0.05, C.white, 0, 0.02, -D / 2 + 0.035, { r: 0.015 });
    for (const s of [-1, 1]) {
      box(g, 0.02, H - 0.14, D - 0.06, bath ? '#eaf3ff' : wallColors[r.id], s * (W / 2 - 0.075), 0, 0, { rough: bath ? 0.15 : 0.85, r: 0.005 });
      box(g, 0.04, 0.16, D - 0.06, C.white, s * (W / 2 - 0.095), 0.02, 0, { r: 0.012 });
    }
  });
  for (const x of [-1.5, -0.5, 0.5, 1.5]) box(still, 0.14, H * 2, D + 0.1, C.white, x * W, 0, 0, { rough: 0.7, r: 0.03 });
  for (const y of [-0.17, H - 0.15, H * 2 - 0.15]) box(still, W * 3 + 0.2, 0.15, D + 0.16, C.white, 0, y, 0, { rough: 0.7, r: 0.03 });
  const slope = Math.atan2(1.75, 2.35), len = Math.hypot(1.75, 2.35) + 0.12;
  for (const s of [1, -1]) {
    const f = box(still, W * 3 + 0.9, 0.16, len, '', 0, 0, s * 1.17, { tex: 'roof', rough: 0.5, r: 0.04 });
    f.position.y = H * 2 + 0.93; f.rotation.x = s * slope;
  }
  const tri = new THREE.Shape([new THREE.Vector2(-1.95, 0), new THREE.Vector2(1.95, 0), new THREE.Vector2(0, 1.5)]);
  const gable = put(still, new THREE.ExtrudeGeometry(tri, { depth: W * 3, bevelEnabled: false }), mat(C.white, { rough: 0.7 }), -W * 1.5, H * 2, 0);
  gable.rotation.y = Math.PI / 2;
  box(still, 0.75, 1.5, 0.75, C.pink, 3.7, 6.9, -0.5); box(still, 0.95, 0.18, 0.95, C.white, 3.7, 8.35, -0.5);

  /* kitchen */
  { const g = R.kitchen, l = L.kitchen, id = 'kitchen', b = -D / 2;
    box(g, 2.5, 0.85, 0.75, C.white, 0.6, 0.02, b + 0.42); box(g, 2.6, 0.09, 0.84, C.wood, 0.6, 0.87, b + 0.44, { rough: 0.35 });
    for (const x of [-0.3, 0.35, 1.5]) { box(g, 0.56, 0.66, 0.04, C.teal, x, 0.12, b + 0.81); box(g, 0.2, 0.03, 0.04, C.steel, x, 0.68, b + 0.85, { metal: 0.9, rough: 0.2 }); }
    box(g, 0.68, 0.72, 0.05, C.steel, 0.93, 0.1, b + 0.81, { metal: 0.6, rough: 0.2 }); box(g, 0.5, 0.36, 0.03, C.ink, 0.93, 0.22, b + 0.84, { rough: 0.08 });
    for (const [x, z] of [[0.78, 0.3], [1.1, 0.3], [0.78, 0.58], [1.1, 0.58]]) cyl(g, 0.11, 0.11, 0.02, C.ink, x, 0.96, b + z);
    box(g, 0.95, 2.15, 0.85, C.pink, -1.4, 0.03, b + 0.47, { r: 0.14, rough: 0.25 });
    box(g, 0.97, 0.03, 0.02, C.ink, -1.4, 1.42, b + 0.9, { r: 0.005 });
    for (const y of [0.85, 1.55]) box(g, 0.05, 0.4, 0.06, C.steel, -1.05, y, b + 0.93, { metal: 0.9, rough: 0.2 });
    box(g, 0.95, 0.72, 0.42, C.teal, 1.45, 1.75, b + 0.25); box(g, 0.68, 0.42, 0.4, C.steel, 0.93 - 0.42, 1.8, b + 0.24, { metal: 0.6, rough: 0.2 }); box(g, 0.42, 0.28, 0.03, C.ink, 0.46, 1.87, b + 0.45, { rough: 0.08 });
    windowOn(g, -0.32, 1.38, 0.8, 0.95);
    cyl(g, 0.02, 0.02, 0.3, C.steel, -0.32, 0.95, b + 0.2, { metal: 0.9, rough: 0.15 }); box(g, 0.5, 0.03, 0.4, C.steel, -0.32, 0.95, b + 0.46, { metal: 0.8, rough: 0.2 });
    // island and dishes
    box(g, 1.5, 0.78, 0.65, C.cobalt, 0.3, 0.02, 0.55); box(g, 1.7, 0.08, 0.82, C.white, 0.3, 0.8, 0.55, { rough: 0.2 });
    for (const x of [-0.1, 0.7]) { cyl(g, 0.2, 0.2, 0.07, C.sun, x, 0.52, 1.35); for (const s of [-1, 1]) cyl(g, 0.02, 0.025, 0.52, C.ink, x + s * 0.12, 0, 1.35); }
    for (let i = 0; i < 5; i++) messy(id, cyl(l, 0.19, 0.12, 0.04, i % 2 ? C.white : C.mint, -0.1, 0.88 + i * 0.045, 0.5), Math.sin(i * 2.1) * 0.16, i * 0.012, Math.cos(i * 1.7) * 0.1, 0.1 * Math.sin(i * 3), 0, 0.14 * Math.cos(i * 2));
    messy(id, cyl(l, 0.08, 0.06, 0.18, C.pink, 0.5, 0.88, 0.6, { rough: 0.2 }), 0.1, -0.02, 0.1, 0, 0, 1.5);
    messy(id, cyl(l, 0.08, 0.06, 0.18, C.sun, 0.72, 0.88, 0.5, { rough: 0.2 }), 0.12, 0, 0.12, 0, 0, 0);
    junk(id, box(l, 0.42, 0.05, 0.42, C.oak, 0.95, 0.88, 0.7, { r: 0.01 })); junk(id, ball(l, 0.09, C.white, -1.1, 0.1, 1.1)); junk(id, ball(l, 0.07, C.sun, -0.8, 0.08, 1.45));
  }
  /* living room */
  { const g = R.living, l = L.living, id = 'living';
    windowOn(g, 0.1, 1.25, 1.5, 1.15, C.cobalt);
    box(g, 2.3, 0.4, 0.95, C.cobalt, 0.1, 0.14, -1.05, { r: 0.12, rough: 0.9 }); box(g, 2.3, 0.75, 0.32, C.cobalt, 0.1, 0.42, -1.42, { r: 0.14, rough: 0.9 });
    for (const s of [-1, 1]) { box(g, 0.32, 0.62, 0.98, C.cobalt, 0.1 + s * 1.15, 0.14, -1.05, { r: 0.13, rough: 0.9 }); box(g, 0.96, 0.18, 0.76, '#3b66f2', 0.1 + s * 0.49, 0.5, -0.94, { r: 0.08, rough: 0.9 }); }
    messy(id, box(l, 0.5, 0.46, 0.18, C.sun, -0.62, 0.68, -1.12, { r: 0.08, rough: 0.9 }), 0.1, -0.62, 1.2, 1.4, 0.3, 0.4);
    messy(id, box(l, 0.44, 0.42, 0.18, C.pink, 0.8, 0.68, -1.12, { r: 0.08, rough: 0.9 }), -0.2, 0.02, 0.15, 0.7, 0.2, 0.9);
    const rug = box(l, 2.4, 0.03, 1.3, '', 0.1, 0.025, 0.5, { tex: 'rug', rough: 1, r: 0.01 }); messy(id, rug, 0.12, 0, 0.12, 0, 0.16, 0);
    cyl(g, 0.5, 0.5, 0.06, C.oak, 0.15, 0.42, 0.45); for (const a of [0, 2.1, 4.2]) cyl(g, 0.03, 0.02, 0.4, C.wood, 0.15 + Math.cos(a) * 0.32, 0.03, 0.45 + Math.sin(a) * 0.32);
    messy(id, box(l, 0.4, 0.05, 0.28, C.red, 0.1, 0.485, 0.4, { r: 0.01 }), 0.05, 0, 0.1, 0, 0.7, 0); messy(id, box(l, 0.36, 0.05, 0.26, C.mint, 0.1, 0.535, 0.4, { r: 0.01 }), 0.1, 0.01, 0.05, 0, -0.5, 0.05);
    cyl(g, 0.17, 0.2, 0.04, C.ink, 1.68, 0.02, -1.35); cyl(g, 0.022, 0.022, 1.6, C.ink, 1.68, 0.05, -1.35); cyl(g, 0.16, 0.28, 0.34, '#ffe08a', 1.68, 1.55, -1.35, { glow: 0.5 });
    plant(g, -1.62, 0.02, -1.3, 1.45); frame(g, -1.4, 1.65, 0.6, 0.75, C.sun, C.pink);
    junk(id, box(l, 0.2, 0.07, 0.36, C.white, -1.3, 0.03, 0.9, { r: 0.03, rough: 1 })).rotation.y = 0.8; junk(id, box(l, 0.18, 0.07, 0.34, C.mint, 1.45, 0.03, 1.1, { r: 0.03, rough: 1 })).rotation.y = -0.6;
    junk(id, cyl(l, 0.07, 0.05, 0.16, C.red, 0.38, 0.48, 0.62)); junk(id, ball(l, 0.08, C.white, -0.6, 0.1, 1.4));
  }
  /* office */
  { const g = R.office, l = L.office, id = 'office', b = -D / 2;
    windowOn(g, 1.05, 1.3, 1, 1.05);
    box(g, 2.2, 0.08, 0.9, C.white, 0.1, 0.92, -0.85, { rough: 0.25 }); for (const [x, z] of [[-0.9, -1.2], [1.1, -1.2], [-0.9, -0.5], [1.1, -0.5]]) cyl(g, 0.035, 0.025, 0.92, C.ink, x, 0, z);
    box(g, 0.5, 0.55, 0.65, C.pink, 0.8, 0.32, -0.85);
    box(g, 0.06, 0.3, 0.06, C.ink, -0.1, 1, -1.05); box(g, 0.34, 0.02, 0.2, C.ink, -0.1, 1, -1.05, { r: 0.01 }); box(g, 1, 0.62, 0.06, C.ink, -0.1, 1.2, -1.03); box(g, 0.92, 0.54, 0.02, '', -0.1, 1.24, -0.99, { tex: 'screen', rough: 0.1, r: 0.005 });
    messy(id, box(l, 0.62, 0.03, 0.2, C.steel, -0.1, 1.0, -0.62, { r: 0.012 }), -0.12, 0, 0.05, 0, 0.35, 0);
    messy(id, cyl(l, 0.07, 0.06, 0.15, C.sun, 0.55, 1.0, -0.65), 0.1, 0, 0.05, 0, 0, 1.5);
    const ch = messy(id, group(l, -0.15, 0.02, 0.1), 0.45, 0, 0.35, 0, 0.9, 0);
    cyl(ch, 0.28, 0.3, 0.04, C.ink, 0, 0.03, 0); cyl(ch, 0.035, 0.035, 0.42, C.steel, 0, 0.05, 0, { metal: 0.8, rough: 0.2 }); box(ch, 0.6, 0.12, 0.58, C.cobalt, 0, 0.45, 0, { r: 0.06, rough: 0.9 }); box(ch, 0.56, 0.62, 0.1, C.cobalt, 0, 0.62, 0.27, { r: 0.05, rough: 0.9 });
    for (const y of [1.55, 2.05]) { box(g, 1.5, 0.06, 0.32, C.oak, -0.95, y, b + 0.2);
      [C.red, C.sun, C.cobalt, C.white, C.teal, C.pink].forEach((c, i) => { if (y > 2 && i > 3) return; box(g, 0.09, 0.3 + (i % 3) * 0.04, 0.22, c, -1.5 + i * 0.115, y + 0.06, b + 0.2, { r: 0.01 }); }); }
    plant(g, -0.45, 1.61, b + 0.2, 0.42); plant(g, 1.62, 0.02, -0.1, 1.2);
    cyl(g, 0.2, 0.15, 0.42, C.sun, -1.45, 0.02, -0.4);
    [[-1.1, 0.9], [-0.6, 1.35], [0.95, 0.9], [1.3, 1.3], [-1.5, 0.35]].forEach(([x, z], i) => { const p = put(l, geo('ico', () => new THREE.IcosahedronGeometry(0.11, 0)), mat(C.white, { rough: 1 }), x, 0.1, z); p.rotation.y = i; junk(id, p); });
    junk(id, box(l, 0.3, 0.02, 0.4, C.white, -0.75, 1.0, -0.7, { r: 0.005 })).rotation.y = 0.5;
  }
  /* bathroom */
  { const g = R.bathroom, l = L.bathroom, id = 'bathroom', b = -D / 2;
    box(g, W - 0.15, 0.16, 0.03, C.cobalt, 0, 1.35, b + 0.03, { r: 0.005, rough: 0.15 });
    box(g, 2.1, 0.62, 0.95, C.white, -0.85, 0.05, -1.2, { r: 0.2, rough: 0.12 }); box(g, 1.8, 0.04, 0.68, '#7fd0ff', -0.85, 0.635, -1.2, { r: 0.015, rough: 0.05 });
    cyl(g, 0.03, 0.03, 0.35, C.steel, -1.7, 0.66, -1.5, { metal: 0.9, rough: 0.1 }); box(g, 0.24, 0.05, 0.05, C.steel, -1.6, 1, -1.5, { metal: 0.9, rough: 0.1 });
    const rod = cyl(g, 0.022, 0.022, 2.2, C.steel, -0.85, 0, -0.72, { metal: 0.9, rough: 0.1 }); rod.position.y = 2.35; rod.rotation.z = Math.PI / 2;
    for (let i = 0; i < 5; i++) messy(id, cyl(l, 0.07, 0.09, 1.95, i % 2 ? C.pink : C.white, -1.82 + i * 0.12, 0.4, -0.72, { rough: 0.8 }), i * 0.13, -0.05, 0, 0, 0, 0.03);
    box(g, 0.85, 0.75, 0.55, C.teal, 1.2, 0.05, -1.55); box(g, 0.95, 0.1, 0.62, C.white, 1.2, 0.8, -1.54, { rough: 0.1 }); cyl(g, 0.24, 0.18, 0.12, C.white, 1.2, 0.88, -1.5, { rough: 0.1 });
    cyl(g, 0.025, 0.025, 0.28, C.steel, 1.2, 0.9, -1.76, { metal: 0.9, rough: 0.1 });
    const mir = cyl(g, 0.42, 0.42, 0.05, C.sun, 1.2, 0, b + 0.05); mir.rotation.x = Math.PI / 2; mir.position.y = 1.95;
    const mg = cyl(g, 0.36, 0.36, 0.03, '#dff1ff', 1.2, 0, b + 0.08, { rough: 0.03, metal: 0.6 }); mg.rotation.x = Math.PI / 2; mg.position.y = 1.95;
    cyl(g, 0.17, 0.13, 0.4, C.white, 1.35, 0.03, -0.35, { rough: 0.1 }); cyl(g, 0.26, 0.2, 0.12, C.white, 1.3, 0.4, -0.35, { rough: 0.1 }); box(g, 0.2, 0.55, 0.5, C.white, 1.72, 0.42, -0.35, { r: 0.06, rough: 0.1 });
    messy(id, box(l, 1.2, 0.05, 0.7, C.sun, -0.7, 0.03, -0.1, { r: 0.02, rough: 1 }), 0.15, 0, 0.25, 0, -0.4, 0);
    cyl(l, 0.06, 0.07, 0.22, C.pink, 0.88, 0.9, -1.45, { rough: 0.2 });
    const duck = group(l, -0.5, 0.7, -1.1); ball(duck, 0.12, C.sun, 0, 0.05, 0); ball(duck, 0.08, C.sun, 0.07, 0.19, 0); box(duck, 0.07, 0.03, 0.06, C.red, 0.16, 0.16, 0, { r: 0.01 }); duck.rotation.y = -0.7;
    messy(id, duck, 0.6, -0.62, 1.9, 0, 0.6, 1.3);
    junk(id, box(l, 0.6, 0.08, 0.34, C.cobalt, 0.4, 0.03, 0.75, { r: 0.04, rough: 1 })).rotation.y = 0.5; junk(id, box(l, 0.44, 0.1, 0.3, C.white, 0.72, 0.03, 0.5, { r: 0.05, rough: 1 })).rotation.y = -0.4; junk(id, cyl(l, 0.09, 0.09, 0.14, C.white, 0.8, 0.03, 0.05));
  }
  /* bedroom */
  { const g = R.bedroom, l = L.bedroom, id = 'bedroom', b = -D / 2;
    windowOn(g, 1.15, 1.2, 0.95, 1.1, C.pink);
    box(g, 1.95, 1.15, 0.16, C.wood, -0.6, 0.1, b + 0.2, { r: 0.07 }); box(g, 1.9, 0.22, 2.1, C.wood, -0.6, 0.12, -0.72);
    box(g, 1.8, 0.32, 2.0, C.white, -0.6, 0.33, -0.7, { r: 0.12, rough: 0.9 });
    messy(id, box(l, 1.92, 0.18, 1.35, C.cobalt, -0.6, 0.54, -0.36, { r: 0.08, rough: 1 }), 0.32, 0.03, 0.18, 0.05, 0.28, -0.05);
    messy(id, box(l, 1.94, 0.1, 0.3, C.sky, -0.6, 0.65, -0.92, { r: 0.05, rough: 1 }), 0.25, 0.02, 0.2, 0, 0.32, 0);
    for (const s of [-1, 1]) messy(id, box(l, 0.72, 0.2, 0.42, s < 0 ? C.white : C.sun, -0.6 + s * 0.42, 0.65, -1.4, { r: 0.09, rough: 1 }), s < 0 ? 0.2 : 0.75, s < 0 ? 0.03 : -0.55, s < 0 ? 0.2 : 1.7, s < 0 ? 0.1 : 0, s < 0 ? 0.6 : 1.1, 0.1);
    box(g, 0.55, 0.5, 0.45, C.pink, 0.85, 0.03, -1.55); cyl(g, 0.1, 0.13, 0.06, C.ink, 0.85, 0.53, -1.55); cyl(g, 0.025, 0.025, 0.18, C.ink, 0.85, 0.58, -1.55); cyl(g, 0.11, 0.2, 0.24, '#ffe08a', 0.85, 0.74, -1.55, { glow: 0.5 });
    frame(g, -1.05, 1.6, 0.55, 0.55, C.mint, C.cobalt); frame(g, -0.3, 1.6, 0.55, 0.55, C.pink, C.sun);
    const fan = group(l, 0.1, 2.52, 0.1); cyl(g, 0.03, 0.03, 0.22, C.ink, 0.1, 2.62, 0.1); cyl(fan, 0.12, 0.12, 0.1, C.ink, 0, 0, 0);
    for (let i = 0; i < 4; i++) { const a = group(fan); a.rotation.y = i * Math.PI / 2 + 0.4; box(a, 0.85, 0.025, 0.2, C.white, 0.5, 0.03, 0, { r: 0.01 }); }
    fans.push({ room: id, o: fan, v: 0 });
    box(g, 0.75, 0.55, 0.42, C.oak, 1.4, 0.03, 0.55); box(g, 0.77, 0.06, 0.44, C.white, 1.4, 0.58, 0.55);
    junk(id, box(l, 0.5, 0.09, 0.4, C.red, 0.75, 0.03, 0.9, { r: 0.04, rough: 1 })).rotation.y = 0.5; junk(id, box(l, 0.2, 0.07, 0.34, C.mint, -0.2, 0.03, 1.3, { r: 0.03, rough: 1 })).rotation.y = 1.1; junk(id, box(l, 0.2, 0.07, 0.34, C.white, -1.3, 0.03, 1.15, { r: 0.03, rough: 1 }));
  }
  /* empty room */
  { const g = R.empty, l = L.empty, id = 'empty', b = -D / 2;
    windowOn(g, -0.75, 1.1, 1.2, 1.25);
    box(g, 1.2, 2.3, 0.4, C.white, 1.05, 0.03, b + 0.22); for (const s of [-1, 1]) { box(g, 0.54, 2.1, 0.04, '#cfe3ff', 1.05 + s * 0.29, 0.13, b + 0.44); cyl(g, 0.03, 0.03, 0.05, C.ink, 1.05 + s * 0.07, 1.15, b + 0.48); }
    const carton = (x, y, z, w, h, r) => { const c = group(l, x, y, z); c.rotation.y = r; box(c, w, h, w * 0.85, C.oak, 0, 0, 0, { r: 0.015, rough: 0.95 }); box(c, 0.12, h + 0.006, w * 0.85 + 0.008, C.pink, 0, 0, 0, { r: 0.01, rough: 0.5 }); return c; };
    messy(id, carton(-1.15, 0.03, -0.75, 0.8, 0.62, 0), 0.1, 0, 0.35, 0, 0.45, 0); messy(id, carton(-0.35, 0.03, -0.75, 0.7, 0.52, 0), 0.35, 0, 0.7, 0, -0.5, 0); messy(id, carton(-1.15, 0.65, -0.75, 0.55, 0.42, 0.1), 0.95, -0.62, 1.4, 0, 0.7, 0);
    const lamp = group(l, 0, 2.3, 0); cyl(lamp, 0.012, 0.012, 0.5, C.ink, 0, 0.1, 0); ball(lamp, 0.1, '#ffe08a', 0, 0.05, 0, { glow: 0.9 });
    // step stool and bucket
    box(g, 0.5, 0.05, 0.3, C.cobalt, 1.2, 0.45, 0.3); for (const s of [-1, 1]) box(g, 0.04, 0.45, 0.26, C.cobalt, 1.2 + s * 0.22, 0.02, 0.3);
    [[0.3, 1.1], [-0.4, 1.35], [0.8, 0.95], [1.5, 1.3]].forEach(([x, z], i) => junk(id, box(l, 0.16 + i * 0.03, 0.02, 0.12, C.oak, x, 0.03, z, { r: 0.005 })).rotation.y = i);
  }

  /* garden */
  const lawn = cyl(still, 9.6, 9.3, 0.5, C.lawn, 0, -0.72, 1.2, { rough: 1 }); lawn.geometry = new THREE.CylinderGeometry(8.6, 8.3, 0.5, 72); lawn.scale.z = 0.74;
  for (let i = 0; i < 4; i++) cyl(still, 0.55, 0.55, 0.06, C.white, 0.2 * Math.sin(i * 2), -0.25, 2.9 + i * 1.25, { rough: 0.8 });
  for (const [x, z, s] of [[-7.2, -0.5, 0.72], [-7.7, 0.2, 0.42], [7.2, 0.4, 0.68], [7.5, 1.2, 0.46]]) ball(still, 1, '#3f9d56', x, -0.25 + s * 0.7, z, { rough: 1 }).scale.setScalar(s);
  // supply caddy on the lawn
  const cad = group(still, -5.9, -0.24, 3.1); cad.rotation.y = 0.35; cad.scale.setScalar(1.25);
  box(cad, 1.1, 0.42, 0.6, C.red, 0, 0, 0, { r: 0.06 }); box(cad, 0.08, 0.75, 0.08, C.red, 0, 0.35, 0); box(cad, 0.55, 0.08, 0.1, C.red, 0, 1.05, 0);
  for (const [x, c] of [[-0.35, C.cobalt], [0.3, C.sun]]) { cyl(cad, 0.13, 0.14, 0.45, c, x, 0.35, 0, { rough: 0.2 }); cyl(cad, 0.05, 0.09, 0.14, C.white, x, 0.8, 0); box(cad, 0.26, 0.1, 0.09, C.white, x + 0.05, 0.92, 0); }

  /* cat (always clean) */
  const cat = group(live, 0.72, 0.68, -0.72); cat.rotation.y = 0.1;
  const fur = new THREE.MeshStandardMaterial({ color: '#33344a', roughness: 0.9 }), eye = new THREE.MeshStandardMaterial({ color: C.sun, roughness: 0.2 }), nose = new THREE.MeshStandardMaterial({ color: C.pink });
  const cm = (g, m, x, y, z, sx = 1, sy = 1, sz = 1) => { const o = put(cat, g, m, x, y, z); o.scale.set(sx, sy, sz); return o; };
  const sph = new THREE.SphereGeometry(0.17, 24, 18), ear = new THREE.ConeGeometry(0.06, 0.12, 4);
  cm(sph, fur, 0, 0.17, 0, 1, 1.2, 0.95); cm(sph, fur, 0, 0.44, 0.05, 0.92, 0.8, 0.8);
  for (const s of [-1, 1]) { cm(ear, fur, s * 0.09, 0.59, 0.04); cm(sph, eye, s * 0.06, 0.46, 0.175, 0.14, 0.18, 0.08); cm(sph, fur, s * 0.07, 0.03, 0.14, 0.3, 0.25, 0.4); }
  cm(sph, nose, 0, 0.41, 0.19, 0.09, 0.07, 0.07);
  const tail = group(cat, 0.12, 0.06, -0.08); { const c = new THREE.CatmullRomCurve3([[0, 0, 0], [0.2, 0, 0], [0.34, 0.1, 0], [0.36, 0.28, 0]].map((v) => new THREE.Vector3(...v))); put(tail, new THREE.TubeGeometry(c, 16, 0.04, 8), fur, 0, 0, 0); }
  cat.userData.cat = true;

  /* merge everything that never moves */
  still.updateMatrixWorld(true); live.updateMatrixWorld(true);
  const byMat = new Map(), targets = [];
  still.traverse((o) => {
    if (!o.isMesh) return; targets.push(o);
    const g = (o.geometry.index ? o.geometry.toNonIndexed() : o.geometry.clone()).applyMatrix4(o.matrixWorld);
    g.clearGroups();
    byMat.has(o.material) ? byMat.get(o.material).push(g) : byMat.set(o.material, [g]);
  });
  for (const [m, list] of byMat) { const o = new THREE.Mesh(mergeGeometries(list), m); o.castShadow = o.receiveShadow = true; scene.add(o); }
  live.traverse((o) => o.isMesh && targets.push(o));
  for (const c of clutter) c.scale = c.o.scale.clone();
  return { targets, tidy, clutter, fans, cat, tail };
}

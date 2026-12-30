// Model-building helpers: shaped geometry, shared materials and a jointed rig that merges parts to save draw calls.
import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { damp } from './core.js';

/** Turned shape from [radius, height] pairs. `sx`/`sz` flatten it into a body section. */
export function lathe(profile, seg = 14, sx = 1, sz = 1) {
  const g = new THREE.LatheGeometry(profile.map(([r, y]) => new THREE.Vector2(Math.max(0.0001, r), y)), seg);
  return g.scale(sx, 1, sz);
}
/** Limb hanging down from the joint: r0 at the top, `bulge` for muscle, r1 at the end. */
export const limb = (r0, r1, len, bulge = 0.12, seg = 9) => lathe([
  [0, r0 * 0.6], [r0 * 0.8, r0 * 0.35], [r0, 0], [r0 * (1 + bulge), -len * 0.3], [(r0 + r1) / 2, -len * 0.62], [r1, -len], [r1 * 0.7, -len - r1 * 0.5], [0, -len - r1 * 0.7],
].reverse(), seg);
export const box = (x, y, z) => new THREE.BoxGeometry(x, y, z);
export const cyl = (a, b, h, n = 12, open = false) => new THREE.CylinderGeometry(a, b, h, n, 1, open);
export const ball = (r, w = 12, h = 9) => new THREE.SphereGeometry(r, w, h);
export const torus = (r, t, n = 28, m = 6, arc = Math.PI * 2) => new THREE.TorusGeometry(r, t, m, n, arc);
export const octa = (r, d = 0) => new THREE.OctahedronGeometry(r, d);
/** Flat plate cut from a 2D outline, with bevelled edges. */
export function plate(points, depth = 0.05, bevel = 0.015) {
  const s = new THREE.Shape(points.map(([x, y]) => new THREE.Vector2(x, y)));
  const g = new THREE.ExtrudeGeometry(s, { depth, bevelEnabled: bevel > 0, bevelSize: bevel, bevelThickness: bevel, bevelSegments: 1, curveSegments: 6 });
  return g.translate(0, 0, -depth / 2);
}
/** Curved shell plate, like a pauldron or helmet section. */
export const shellCap = (r, phi = Math.PI * 1.2, theta = 1.3, sx = 1, sy = 1, sz = 1) =>
  new THREE.SphereGeometry(r, 14, 7, -phi / 2 + Math.PI / 2, phi, 0, theta).scale(sx, sy, sz);

const flat = (g) => { const n = g.index ? g.toNonIndexed() : g; n.computeVertexNormals(); return n; };

const e = new THREE.Euler(), q = new THREE.Quaternion(), m4 = new THREE.Matrix4(), v = new THREE.Vector3(), s = new THREE.Vector3();
export function place(g, { p = [0, 0, 0], r = [0, 0, 0], s: sc = 1, color, faceted } = {}) {
  let o = g.index ? g.toNonIndexed() : g.clone();
  if (faceted) o = flat(o);
  s.set(...(Array.isArray(sc) ? sc : [sc, sc, sc]));
  o.applyMatrix4(m4.compose(v.set(...p), q.setFromEuler(e.set(...r)), s));
  if (s.x * s.y * s.z < 0) { // mirrored: turn the faces back out
    const a = o.attributes.position.array, n = o.attributes.normal.array, u = o.attributes.uv?.array;
    const sw = (arr, k, i) => { for (let j = 0; j < k; j++) { const t = arr[(i + 1) * k + j]; arr[(i + 1) * k + j] = arr[(i + 2) * k + j]; arr[(i + 2) * k + j] = t; } };
    for (let i = 0; i < a.length / 3; i += 3) { sw(a, 3, i); sw(n, 3, i); if (u) sw(u, 2, i); }
  }
  for (const k of Object.keys(o.attributes)) if (!['position', 'normal', 'uv'].includes(k)) o.deleteAttribute(k);
  if (!o.attributes.uv) o.setAttribute('uv', new THREE.BufferAttribute(new Float32Array(o.attributes.position.count * 2), 2));
  const c = new THREE.Color(color ?? 0xffffff), n = o.attributes.position.count, col = new Float32Array(n * 3);
  for (let i = 0; i < n; i++) col.set([c.r, c.g, c.b], i * 3);
  o.setAttribute('color', new THREE.BufferAttribute(col, 3));
  return o;
}
export const merge = (list) => mergeGeometries(list, false);

/** Named joints plus parts. Parts on one joint with the same material become one mesh. */
export class Rig {
  constructor(mats) { this.root = new THREE.Group(); this.j = { root: this.root }; this.mats = mats; this.parts = new Map(); this.pose = {}; this.meshes = []; }
  joint(name, parent, x = 0, y = 0, z = 0) {
    const g = new THREE.Group(); g.position.set(x, y, z); g.userData.rest = g.position.clone();
    this.j[parent].add(g); this.j[name] = g; this.pose[name] = [0, 0, 0]; return g;
  }
  add(joint, mat, geo, o) {
    const key = `${joint}|${mat}`;
    if (!this.parts.has(key)) this.parts.set(key, []);
    this.parts.get(key).push(place(geo, o)); return this;
  }
  /** Adds the part on the left and its mirror image on the right. */
  both(joint, mat, geo, o = {}) {
    const [x, y, z] = o.p ?? [0, 0, 0], [a, b, c] = o.r ?? [0, 0, 0], sc = Array.isArray(o.s) ? o.s : [o.s ?? 1, o.s ?? 1, o.s ?? 1];
    const sided = this.j[`${joint}L`];
    this.add(sided ? `${joint}L` : joint, mat, geo, o);
    return this.add(sided ? `${joint}R` : joint, mat, geo, { ...o, p: [-x, y, z], r: [a, -b, -c], s: [-sc[0], sc[1], sc[2]] });
  }
  bake({ shadow = true } = {}) {
    for (const [key, list] of this.parts) {
      const [joint, mat] = key.split('|'), m = new THREE.Mesh(merge(list), this.mats[mat]);
      m.castShadow = shadow && !this.mats[mat].transparent; m.receiveShadow = false; m.userData.mat = mat;
      this.j[joint].add(m); this.meshes.push(m);
    }
    this.parts.clear(); return this;
  }
  /** Eases joints towards the target pose. Joints the pose leaves out return to rest. */
  apply(pose, k, dt, only) {
    for (const n in this.pose) {
      if (only && !only.includes(n)) continue;
      const c = this.pose[n], t = pose[n] ?? ZERO, r = this.j[n].rotation;
      c[0] = damp(c[0], t[0], k, dt); c[1] = damp(c[1], t[1], k, dt); c[2] = damp(c[2], t[2], k, dt);
      r.set(c[0], c[1], c[2]);
    }
  }
}
const ZERO = [0, 0, 0];

export const metal = (color, rough = 0.35, o = {}) => new THREE.MeshStandardMaterial({ color, roughness: rough, metalness: 0.72, vertexColors: true, envMapIntensity: 2.4, ...o });
export const cloth = (color, o = {}) => new THREE.MeshStandardMaterial({ color, roughness: 0.82, metalness: 0.05, vertexColors: true, ...o });
export const glowing = (color, power = 2.4) => { const m = new THREE.MeshBasicMaterial({ vertexColors: true }); m.color.copy(new THREE.Color(color)).multiplyScalar(power); return m; };

/** Adds a coloured edge light to a lit material, so characters stay readable against the dark city. */
export function rimLight(mat, color, power = 1.6, sharp = 2.6) {
  const u = { value: new THREE.Color(color).multiplyScalar(power) };
  mat.onBeforeCompile = (s) => { s.uniforms.uRim = u; s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nuniform vec3 uRim;').replace('#include <lights_fragment_end>', `#include <lights_fragment_end>\ntotalEmissiveRadiance+=uRim*pow(1.-saturate(dot(normal,normalize(vViewPosition))),${sharp.toFixed(2)})*(.55+.45*normal.y);`); };
  mat.customProgramCacheKey = () => `rim${sharp.toFixed(2)}`; mat.needsUpdate = true; return u;
}

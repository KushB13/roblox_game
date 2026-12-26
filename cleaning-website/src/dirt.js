// The dirt lives in a small 3D texture that covers the whole house.
// Red = how dirty a spot is, green = how much suds are on it.
// Every house material reads it by world position, so one wipe cleans
// whatever is there: wall, sofa or floor.
import * as THREE from 'three';

const MIN = new THREE.Vector3(-7, -0.4, -2.6);
const SIZE = new THREE.Vector3(14, 9.6, 5.6);
const RES = 7; // cells per unit
const [NX, NY, NZ] = [SIZE.x, SIZE.y, SIZE.z].map((s) => Math.ceil(s * RES));
const data = new Uint8Array(NX * NY * NZ * 2);
let foamAlive = false;

const mask = new THREE.Data3DTexture(data, NX, NY, NZ);
mask.format = THREE.RGFormat;
mask.minFilter = mask.magFilter = THREE.LinearFilter;
mask.unpackAlignment = 1;

// Soft tiling noise, blurred ahead of time so grime has no visible squares.
const NS = 64;
const noiseData = new Uint8Array(NS ** 3);
let seed = 7;
const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
for (const [cells, weight] of [[16, 185], [32, 70]]) {
  const v = Float32Array.from({ length: cells ** 3 }, rnd), k = cells / NS;
  const axis = Array.from({ length: NS }, (_, i) => { const f = (i * k) % 1; return [Math.floor(i * k), (Math.floor(i * k) + 1) % cells, f * f * (3 - 2 * f)]; });
  let i = 0;
  for (const [z0, z1, fz] of axis) for (const [y0, y1, fy] of axis) for (const [x0, x1, fx] of axis) {
    const row = (y, z) => { const o = cells * (y + cells * z); return v[o + x0] + (v[o + x1] - v[o + x0]) * fx; };
    const near = row(y0, z0) + (row(y1, z0) - row(y0, z0)) * fy, far = row(y0, z1) + (row(y1, z1) - row(y0, z1)) * fy;
    noiseData[i++] += (near + (far - near) * fz) * weight;
  }
}
const noise = new THREE.Data3DTexture(noiseData, NS, NS, NS);
noise.format = THREE.RedFormat;
noise.minFilter = noise.magFilter = THREE.LinearFilter;
noise.wrapS = noise.wrapT = noise.wrapR = THREE.RepeatWrapping;
noise.unpackAlignment = 1;
noise.needsUpdate = true;

const uniforms = {
  uMask: { value: mask },
  uNoise: { value: noise },
  uMin: { value: MIN },
  uSize: { value: SIZE },
};

const PARS = /* glsl */ `
varying vec3 vWP;
uniform highp sampler3D uMask;
uniform highp sampler3D uNoise;
uniform vec3 uMin, uSize;
float gDirt;
float gFoam;
float smoke(vec3 p) { return texture(uNoise, p * 1.5).r; }
float suds(vec3 p) {
  vec3 c = floor(p), f = fract(p);
  float d1 = 9., d2 = 9.;
  for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
    vec3 g = vec3(x, y, z);
    vec3 o = fract(sin(vec3(dot(c + g, vec3(12.9, 78.2, 37.7)), dot(c + g, vec3(26.6, 16.3, 91.1)), dot(c + g, vec3(63.7, 10.9, 45.2)))) * 4375.5);
    float d = length(g + o - f);
    if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) d2 = d;
  }
  return smoothstep(0., .28, d2 - d1);
}`;

const COLOR = /* glsl */ `
{
  vec2 m = texture(uMask, (vWP - uMin) / uSize).rg;
  float n1 = smoke(vWP * vec3(.045, .032, .045));
  float n2 = smoke(vWP.yzx * .13 + .3);
  float n3 = smoke(vWP.zxy * .47 + .7);
  float n = n1 * .4 + n2 * .35 + n3 * .25;
  gDirt = smoothstep(.36, .62, m.r + (n - .5) * .55) * step(vWP.z, 2.75) * step(abs(vWP.x), 6.8);
  vec3 grime = mix(vec3(.15, .105, .06), vec3(.34, .27, .17), smoothstep(.25, .75, n2 * .55 + n3 * .45));
  float grey = dot(diffuseColor.rgb, vec3(.3, .6, .1));
  vec3 dull = mix(vec3(grey), diffuseColor.rgb, .3) * vec3(.62, .55, .44);
  diffuseColor.rgb = mix(diffuseColor.rgb, mix(dull, grime, .42 + .4 * smoothstep(.3, .7, n)), gDirt);
  gFoam = 0.;
  if (m.g > .03) {
    float s = suds(vWP * 13.);
    gFoam = smoothstep(.32, .6, m.g + (n3 - .5) * .5);
    diffuseColor.rgb = mix(diffuseColor.rgb, mix(vec3(.62, .82, 1.), vec3(1.), s), gFoam * .92);
  }
}`;

export function dirtify(mat) {
  mat.onBeforeCompile = (s) => {
    Object.assign(s.uniforms, uniforms);
    s.vertexShader = s.vertexShader
      .replace('#include <common>', '#include <common>\nvarying vec3 vWP;')
      .replace('#include <project_vertex>', '#include <project_vertex>\nvWP = (modelMatrix * vec4(transformed, 1.)).xyz;');
    s.fragmentShader = s.fragmentShader
      .replace('#include <common>', '#include <common>\n' + PARS)
      .replace('#include <color_fragment>', '#include <color_fragment>\n' + COLOR)
      .replace('#include <roughnessmap_fragment>', '#include <roughnessmap_fragment>\nroughnessFactor = mix(roughnessFactor, .96, gDirt);')
      .replace('#include <emissivemap_fragment>', '#include <emissivemap_fragment>\ntotalEmissiveRadiance *= 1. - gDirt;');
  };
  mat.customProgramCacheKey = () => 'dirt';
  return mat;
}

const cell = (v, axis, n) => Math.min(n - 1, Math.max(0, Math.floor((v - MIN[axis]) * RES)));

export function soil() {
  for (let i = 0; i < data.length; i += 2) { data[i] = 255; data[i + 1] = 0; }
  // Nothing above the lawn outside the walls is dirty.
  for (let z = 0; z < NZ; z++) for (let y = 0; y < NY; y++) for (let x = 0; x < NX; x++) {
    if (MIN.y + y / RES < -0.22) data[(x + NX * (y + NY * z)) * 2] = 0;
  }
  mask.needsUpdate = true;
}

export function wipe(p, r) {
  const [x0, x1] = [cell(p.x - r, 'x', NX), cell(p.x + r, 'x', NX)];
  const [y0, y1] = [cell(p.y - r, 'y', NY), cell(p.y + r, 'y', NY)];
  const [z0, z1] = [cell(p.z - r, 'z', NZ), cell(p.z + r, 'z', NZ)];
  for (let z = z0; z <= z1; z++) for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) {
    const d = Math.hypot(MIN.x + (x + 0.5) / RES - p.x, MIN.y + (y + 0.5) / RES - p.y, MIN.z + (z + 0.5) / RES - p.z) / r;
    if (d >= 1) continue;
    const i = (x + NX * (y + NY * z)) * 2;
    const keep = d < 0.62 ? 0 : ((d - 0.62) / 0.38) * 255;
    if (keep < data[i]) {
      // Only spots that were dirty get suds.
      if (data[i] > 90) data[i + 1] = Math.max(data[i + 1], 255 * (1 - d * 0.55));
      data[i] = keep;
    }
  }
  foamAlive = true;
  mask.needsUpdate = true;
}

/** Fade leftover dirt inside a box. Returns true once it is all gone. */
export function rinse(b, amount) {
  let left = 0;
  for (let z = cell(b.min.z, 'z', NZ); z <= cell(b.max.z, 'z', NZ); z++)
    for (let y = cell(b.min.y, 'y', NY); y <= cell(b.max.y, 'y', NY); y++)
      for (let x = cell(b.min.x, 'x', NX); x <= cell(b.max.x, 'x', NX); x++) {
        const i = (x + NX * (y + NY * z)) * 2;
        if (data[i]) { data[i] = Math.max(0, data[i] - amount); left |= data[i]; }
      }
  mask.needsUpdate = true;
  return !left;
}

export function dryFoam(dt) {
  if (!foamAlive) return;
  const a = Math.max(1, Math.round(dt * 170));
  foamAlive = false;
  for (let i = 1; i < data.length; i += 2) if (data[i]) { data[i] = data[i] > a ? data[i] - a : 0; foamAlive = true; }
  mask.needsUpdate = true;
}

export const dirtAt = (p) => data[(cell(p.x, 'x', NX) + NX * (cell(p.y, 'y', NY) + NY * cell(p.z, 'z', NZ))) * 2] / 255;
export const everywhere = new THREE.Box3(MIN.clone(), MIN.clone().add(SIZE));

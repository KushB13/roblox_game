// Chapter 1, frame by frame. frame(t) returns the picture at t seconds as SVG.
// Backgrounds are the generated frames; the cast is always the locked rig.
import { readFileSync } from 'node:fs';
import { POSES, joints, stickman, tween } from '../../character/stickman.mjs';

const cues = JSON.parse(readFileSync(new URL('./cues.json', import.meta.url)));
export const FPS = cues.fps;
export const END = cues.end;
export const LAYERS = ['wall', 'tile', 'aerial', 'back', 'floor', 'lip', 'ice'];
const { cuts: C, beats: B, vo: V } = cues;
const [W, H, TILE] = [1920, 1080, 840];
const INK = '#010B33';

const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));
const lerp = (a, b, k) => a + (b - a) * k;
const seg = (t, a, len) => clamp((t - a) / len);
const smooth = (k) => k * k * (3 - 2 * k);
const outBack = (k) => 1 + 2.4 * (k - 1) ** 3 + 1.4 * (k - 1) ** 2;
const outCubic = (k) => 1 - (1 - k) ** 3;
const wave = (t, hz, phase = 0) => Math.sin((t * hz + phase) * 2 * Math.PI);
const n = (v) => +v.toFixed(2);
const g = (inner, transform, extra = '') => `<g transform="${transform}" ${extra}>${inner}</g>`;
const layer = (id, x = 0, y = 0, extra = '') => `<use href="#${id}" x="${n(x)}" y="${n(y)}" ${extra}/>`;
const camera = (inner, zoom, cx = W / 2, cy = H / 2, dx = 0, dy = 0) => g(inner, `translate(${n(cx + dx)} ${n(cy + dy)}) scale(${n(zoom * 1000) / 1000}) translate(${n(-cx)} ${n(-cy)})`);
function random(seed) {
  let s = seed * 7919 + 17;
  return () => ((s = (s * 16807) % 2147483647) / 2147483647);
}
const shake = (t, size) => [size * wave(t, 11.3), size * wave(t, 9.1, 0.3)];

// ---- props ----
const PEBBLE = 'M-13 -4Q-11 -12 -2 -12Q9 -13 13 -4Q15 6 8 11Q-3 14 -10 9Q-16 4 -13 -4Z';
const pebble = (x, y, size = 1, spin = 0) => g(`<path d="${PEBBLE}" fill="#9AA3B2" stroke="${INK}" stroke-width="4" stroke-linejoin="round"/><path d="M-6 -6Q-2 -8 3 -7" fill="none" stroke="#DDE3EC" stroke-width="3" stroke-linecap="round"/>`, `translate(${n(x)} ${n(y)}) rotate(${n(spin)}) scale(${size})`);
const straw = (x, y, a, len, w = 7, o = 1) => {
  const line = `M${n(-len / 2)} 0Q0 ${n(len * 0.14)} ${n(len / 2)} 0`;
  return g(`<path d="${line}" stroke="${INK}" stroke-width="${w + 5}"/><path d="${line}" stroke="#F7D154" stroke-width="${w}"/>`, `translate(${n(x)} ${n(y)}) rotate(${n(a)})`, `fill="none" stroke-linecap="round" opacity="${n(o)}"`);
};
function speedLines(t, count, seed, opacity) {
  const r = random(seed);
  let d = '';
  for (let i = 0; i < count; i++) {
    const [x, len, v, off] = [r() * W, 160 + r() * 260, 2600 + r() * 1400, r()];
    const span = H + len * 2;
    const y = span - ((t * v + off * span) % span) - len;
    d += `M${n(x)} ${n(y)}v${n(len)}`;
  }
  return `<path d="${d}" stroke="#FFFFFF" stroke-width="5" stroke-linecap="round" opacity="${opacity}"/>`;
}
const wallFall = (t, speed) => {
  const y = -((t * speed) % TILE);
  return layer('tile', 0, y) + layer('tile', 0, y + TILE - 1) + layer('tile', 0, y + 2 * TILE - 2) + speedLines(t, 22, 5, 0.6);
};
const star = (x, y, size, spin = 0) => {
  if (size <= 0.01) return '';
  let d = '';
  for (let i = 0; i < 8; i++) {
    const [a, q] = [(i * Math.PI) / 4, i % 2 ? 0.26 : 1];
    d += `${i ? 'L' : 'M'}${n(Math.sin(a) * q * 40)} ${n(-Math.cos(a) * q * 40)}`;
  }
  return g(`<path d="${d}Z" fill="#FFFFFF" stroke="${INK}" stroke-width="5" stroke-linejoin="round"/>`, `translate(${n(x)} ${n(y)}) rotate(${n(spin)}) scale(${n(size)})`);
};
// Short lines bursting out of a hit.
function burst(x, y, k, r0, r1, count, color = '#FFFFFF') {
  if (k <= 0 || k >= 0.72) return '';
  let d = '';
  for (let i = 0; i < count; i++) {
    const a = ((i + 0.25) / count) * Math.PI * 2;
    const [from, to] = [lerp(r0, r1, outCubic(k)), lerp(r0, r1, outCubic(clamp(k * 1.6)))];
    d += `M${n(x + Math.cos(a) * from)} ${n(y + Math.sin(a) * from)}L${n(x + Math.cos(a) * to)} ${n(y + Math.sin(a) * to)}`;
  }
  return `<g fill="none" stroke-linecap="round"><path d="${d}" stroke="${INK}" stroke-width="15"/><path d="${d}" stroke="${color}" stroke-width="8"/></g>`;
}
const flash = (k) => (k > 0 ? `<rect width="${W}" height="${H}" fill="#FFFFFF" opacity="${n(k)}"/>` : '');

// ---- cast in the air ----
const windy = (pose, t, phase = 0, amount = 1) => {
  const p = typeof pose === 'string' ? POSES[pose] : pose;
  const [a, b, c] = p.tail;
  return { ...p, tail: [a + 5 * amount * wave(t, 2.3, phase), b + 12 * amount * wave(t, 3.1, phase), c + 14 * amount * wave(t, 4.3, phase)] };
};
// His near-scarf arm flaps low, so the scarf in Bucket's hand stays in view.
const flailing = (t, hz = 1.9) => {
  const p = windy(tween('flail', 'flailB', 0.5 + 0.5 * wave(t, hz)), t);
  const flap = 0.5 + 0.5 * wave(t, hz, 0.35);
  return { ...p, arms: [[lerp(-78, -48, flap), lerp(-34, -76, flap)], p.arms[1]] };
};
const holding = (t) => {
  const p = tween('hold', 'flailB', 0.16 + 0.16 * wave(t, 2.1));
  return { ...p, arms: [p.arms[0], POSES.hold.arms[1]] };
};
const countingPose = (t) => {
  const p = POSES.counting;
  const tap = 9 * wave(t, 2.4);
  return { ...p, arms: [p.arms[0], [p.arms[1][0] + tap, p.arms[1][1] - tap]], legs: [[34 + 10 * wave(t, 1.6), -24], [-10 - 10 * wave(t, 1.6), -56]] };
};
// Bucket hangs on to the end of Pip's scarf, wherever it goes.
function pipAndBucket(pipPose, pip, bucketPose, turn = 0) {
  const at = joints(pipPose, { anchor: 'middle', ...pip }).scarfTip;
  const base = { who: 'bucket', scale: pip.scale, rotate: turn, anchor: 'middle' };
  const hand = joints(bucketPose, base).nearHand;
  const spot = { ...base, x: at[0] - hand[0] - 4 * pip.scale, y: at[1] - hand[1] + 6 * pip.scale, rim: pip.rim };
  return { art: stickman(pipPose, { anchor: 'middle', ...pip }) + stickman(bucketPose, spot), bucket: spot, tip: at };
}

function formation(t, { dy = 0, scale = 1.4 } = {}) {
  const pip = { x: 960 + 26 * wave(t, 0.31), y: 735 + 22 * wave(t, 0.43) + dy, scale, rotate: 9 * wave(t, 0.52) };
  const pair = pipAndBucket(flailing(t), pip, holding(t), -8 + 7 * wave(t, 0.6, 0.2));
  const dot = stickman(countingPose(t), { who: 'dot', x: 1480 + 20 * wave(t, 0.37, 0.4), y: 500 + 26 * wave(t, 0.33) + dy, scale, anchor: 'middle', rotate: 184 + 16 * wave(t, 0.4) });
  return pair.art + dot + pebble(1300 + 12 * wave(t, 0.7), 890 + 30 * wave(t, 0.5) + dy, 1.6, t * 210);
}

function fall(t) {
  const enter = -1050 * (1 - outCubic(seg(t, 0, 0.8)));
  const leave = 1500 * seg(t, 9.05, 0.55) ** 2;
  return wallFall(t, 2300) + formation(t, { dy: enter + leave }) + speedLines(t, 5, 9, 0.8);
}

const CLOUD = 'M-230 26Q-190 -14 -128 -14Q-104 -66 -44 -58Q-6 -104 52 -70Q112 -76 128 -24Q190 -22 236 26Q120 44 0 40Q-120 44 -230 26Z';
const cloud = (x, y, s, o = 1) => g(`<path d="${CLOUD}" fill="#E4F5FE" stroke="#8FB4D4" stroke-width="3"/><path d="M-200 25Q-120 4 -30 14Q70 -4 200 24Q110 42 0 38Q-110 42 -200 25Z" fill="#C3E1F3"/>`, `translate(${n(x)} ${n(y)}) scale(${n(s)})`, `opacity="${n(o)}"`);
const BALE = [960, 533];

function aerial(t) {
  const u = t - C.aerial;
  const zoom = lerp(1, 1.42, smooth(seg(u, 0, 6.8)));
  const shot = (inner) => camera(inner, zoom, ...BALE);
  // Three crumbs falling away from us, off to one side of the hay.
  const k = 1 - (1 - seg(u, 0, 6.8)) ** 2;
  const s = lerp(0.62, 0.085, k);
  const [x, y] = [lerp(560, 868, k), lerp(-60, 436, k)];
  const spin = u * 110;
  const trio = stickman(flailing(t, 2.4), { x, y, scale: s, anchor: 'middle', rotate: spin * 0.5 })
    + stickman(tween('hold', 'flailB', 0.5 + 0.5 * wave(t, 2)), { who: 'bucket', x: x - 175 * s, y: y - 190 * s, scale: s, anchor: 'middle', rotate: -spin * 0.4 })
    + stickman(countingPose(t), { who: 'dot', x: x + 330 * s, y: y - 90 * s, scale: s, anchor: 'middle', rotate: 180 + spin });
  // "The yellow speck."
  const drawn = seg(t, V['03'] + 0.7, 0.55);
  const pop = seg(t, V['03'] + 1.25, 0.3);
  const nudge = 7 * wave(t, 1.4);
  const ring = drawn ? g(`<g fill="none" stroke-linecap="round" stroke-linejoin="round"><path id="r" d="M44 -8C40 -42 -34 -46 -44 -6C-50 34 34 44 46 4C48 -14 34 -32 12 -38" pathLength="100" stroke="${INK}" stroke-width="10" stroke-dasharray="${n(drawn * 100)} 200"/><path d="M44 -8C40 -42 -34 -46 -44 -6C-50 34 34 44 46 4C48 -14 34 -32 12 -38" pathLength="100" stroke="#FFFFFF" stroke-width="5.5" stroke-dasharray="${n(drawn * 100)} 200"/></g>`, `translate(${BALE[0]} ${BALE[1]}) scale(1.05)`)
    + (pop ? g(`<path d="M150 -120Q120 -60 70 -40M66 -72L66 -38L101 -34" fill="none" stroke="${INK}" stroke-width="13" stroke-linecap="round" stroke-linejoin="round"/><path d="M150 -120Q120 -60 70 -40M66 -72L66 -38L101 -34" fill="none" stroke="#FFFFFF" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/>`, `translate(${n(BALE[0] + nudge)} ${n(BALE[1] - nudge)}) scale(${n(outBack(pop))})`) : '') : '';
  const drift = [[250, 980, 1.5, 0.9], [1720, 250, 1.1, 0.6], [1560, 1040, 1.9, 1.1]].map(([cx, cy, cs, v]) => {
    const q = 1 + u * 0.09 * v;
    return cloud(BALE[0] + (cx - BALE[0]) * q, BALE[1] + (cy - BALE[1]) * q, cs * q, clamp(1.15 - u * 0.05));
  }).join('');
  return shot(layer('aerial') + ring + trio) + drift;
}

// ---- the freeze: time stops, the camera doesn't ----
const frozenWall = (x) => layer('wall', x) + `<rect x="${x}" width="${W}" height="${H}" fill="#DDEBFA" opacity=".38"/>${g(speedLines(3.3, 16, 21, 0.75), `translate(${x} 0)`)}`;

function pipFreeze(t) {
  const moving = t < C.freeze;
  const at = Math.min(t, C.freeze);
  const zoom = moving ? lerp(1.0, 1.08, seg(t, C.pip, 0.65)) : lerp(1.08, 1.16, seg(t, C.freeze, 7.8));
  const pose = moving ? windy(tween('flail', 'scream', smooth(seg(t, C.pip, 0.5))), at) : windy('scream', C.freeze);
  const pip = stickman(pose, { x: 760, y: 590, scale: 2, anchor: 'middle', rotate: lerp(-16, 8, seg(at, C.pip, 0.65)), rim: !moving });
  if (moving) return camera(wallFall(t, 2300) + pip, zoom);
  // The sign: it said no. Pip took that as an opinion.
  const up = seg(t, V['04'] + 1.5, 0.35);
  const off = t - (V['04'] + 5.05);
  const swing = off > 0 ? 74 * (1 - Math.exp(-3.2 * off) * Math.cos(off * 9)) : 0;
  const plank = g(`<path d="M-168 -62L160 -70L172 58L-160 66Z" fill="#D9A566" stroke="${INK}" stroke-width="9" stroke-linejoin="round"/><path d="M-140 -24Q-60 -34 -20 -26M60 36Q110 30 146 34M-136 40Q-100 36 -84 40" fill="none" stroke="#A8743C" stroke-width="6" stroke-linecap="round"/><text x="4" y="38" font-size="116" text-anchor="middle" fill="${INK}">NO</text><circle cx="-138" cy="-40" r="8" fill="${INK}"/>${off < 0 ? `<circle cx="138" cy="-46" r="8" fill="${INK}"/>` : ''}`, `rotate(${n(swing)} -138 -40)`);
  const sign = up ? g(`<g stroke="#FFFFFF" stroke-width="30" stroke-linejoin="round"><path d="M-22 -40H22V330H-22Z" fill="#FFFFFF"/></g><path d="M-22 -40H22V330H-22Z" fill="#B47B45" stroke="${INK}" stroke-width="9" stroke-linejoin="round"/>${plank}`, `translate(1420 ${n(430 + 60 * (1 - up))}) rotate(-4) scale(${n(outBack(up))})`) : '';
  return camera(frozenWall(0) + pip + sign, zoom) + flash(0.85 * (1 - seg(t, C.freeze, 0.22)));
}

function dotFreeze(t) {
  const zoom = lerp(1.04, 1.14, seg(t, C.dot, 8.9));
  const dot = stickman(countingPose(0.1), { who: 'dot', x: 800, y: 540, scale: 2, anchor: 'middle', rotate: 188, rim: true });
  // Everything has stopped except the pebble.
  const y = lerp(-120, 1240, seg(t, V['05'] + 4.75, 3.2));
  const trail = `<path d="M-22 -50V-120M0 -62V-170M22 -50V-110" stroke="#FFFFFF" stroke-width="7" stroke-linecap="round"/>`;
  // One, two, three.
  const tally = [0, 1, 2].map((i) => {
    const k = seg(t, V['05'] + 3.0 + i * 0.42, 0.22);
    return k ? g(`<path d="M0 -46L${i * 3 - 2} 46" stroke="${INK}" stroke-width="27"/><path d="M0 -46L${i * 3 - 2} 46" stroke="#FFFFFF" stroke-width="14"/>`, `translate(${330 + i * 46} 760) scale(${n(outBack(k))})`, 'stroke-linecap="round"') : '';
  }).join('');
  return camera(layer('wall', -160, -60, 'transform="scale(1.12)"') + frozenWall(0).replace(/<use[^>]*>/, '') + dot + tally + g(trail, `translate(1380 ${n(y)})`) + pebble(1380, y, 2.5, y * 0.35), zoom, 900, 560);
}

function bucketFreeze(t) {
  const zoom = lerp(1.04, 1.15, seg(t, C.bucket, 7.8));
  const pose = { ...windy('flail', 0.35), arms: [[-52, -22], POSES.flail.arms[1]] };
  const { art, bucket } = pipAndBucket(pose, { x: 1210, y: 900, scale: 1.9, rotate: -4, rim: true }, POSES.hold, -10);
  const [hx, hy] = joints(POSES.hold, bucket).head;
  const glint = (from, dx, dy, size) => {
    const k = seg(t, from, 0.75);
    return star(hx + dx, hy + dy, size * Math.sin(Math.PI * k), k * 60);
  };
  const p = V['06'];
  return camera(layer('wall', -60, -20, 'transform="scale(1.06)"') + frozenWall(0).replace(/<use[^>]*>/, '') + art
    + glint(p + 3.4, -66, -128, 1.7) + glint(p + 5.5, -66, -128, 1.9) + glint(p + 5.75, 74, -70, 1.1) + glint(p + 6.0, 16, -176, 1.2), zoom, 780, 480);
}

function freezes(t) {
  const PAN = 0.42;
  for (const [cut, from, to] of [[C.dot, pipFreeze, dotFreeze], [C.bucket, dotFreeze, bucketFreeze]]) {
    const k = seg(t, cut - PAN / 2, PAN);
    if (k > 0 && k < 1) {
      const x = -W * smooth(k);
      const smear = Math.sin(Math.PI * k) * 60;
      return `<filter id="pan" x="-10%" width="120%"><feGaussianBlur stdDeviation="${n(smear)} 0"/></filter><g filter="url(#pan)">${g(from(t), `translate(${n(x)} 0)`)}${g(to(t), `translate(${n(x + W)} 0)`)}</g>`;
    }
  }
  return t < C.dot ? pipFreeze(t) : t < C.bucket ? dotFreeze(t) : bucketFreeze(t);
}

// ---- five seconds ----
function ball(t, x, y, scale, spin) {
  const who = ['pip', 'bucket', 'dot'];
  const parts = who.map((w, i) => {
    const a = spin + i * 120;
    const q = (a * Math.PI) / 180;
    return stickman(windy('tuck', t, 0, 0.7), { who: w, x: x + Math.sin(q) * 62 * scale, y: y - Math.cos(q) * 62 * scale, scale, anchor: 'middle', rotate: a + 60, rim: true });
  });
  return parts[1] + parts[2] + parts[0];
}
const swirl = (x, y, r, spin) => g(`<path d="M${r} 0A${r} ${r} 0 0 1 0 ${r}M${-r} 0A${r} ${r} 0 0 1 0 ${-r}" fill="none" stroke="#FFFFFF" stroke-width="9" stroke-linecap="round" opacity=".85"/>`, `translate(${n(x)} ${n(y)}) rotate(${n(spin)})`);

function five(t) {
  const u = t - C.five;
  const slam = shake(t, 16 * (1 - seg(u, 0, 0.7)));
  const bg = wallFall(t, 2900);
  const crack = B.crack;
  if (t < crack + 0.45) {
    const glide = smooth(seg(t, 43.5, 0.5));
    const dartK = smooth(seg(t, 44.7, 0.4));
    const run = smooth(seg(t, 45.8, 0.4));
    const taut = smooth(seg(t, crack - 0.3, 0.28));
    const pull = seg(t, crack, 0.45) ** 1.6;

    const pipPose = tween(tween(flailing(t), windy('glide', t), glide), { ...POSES.tuck, view: 'front' }, pull);
    pipPose.tail = tween({ ...pipPose }, { ...pipPose, tail: [-128, -128, 0] }, taut).tail;
    const sway = glide * (1 - pull);
    const pip = { x: lerp(960 + 26 * wave(t, 0.31) + sway * 70 * wave(t, 0.42), 960, pull), y: lerp(735 + 22 * wave(t, 0.43), 560, pull), scale: 1.32, rotate: 9 * wave(t, 0.52) * (1 - glide) + sway * 15 * wave(t, 0.42, 0.2) };
    const legs = tween('runA', 'runB', 0.5 + 0.5 * wave(t, 3.2));
    const hold = holding(t);
    const bucketPose = run ? { ...tween(hold, { ...legs, headTilt: 0, arms: [legs.arms[0], hold.arms[1]] }, run), view: run > 0.5 ? 'side' : 'front' } : hold;
    const pair = pipAndBucket(pipPose, pip, bucketPose, lerp(-8 + 7 * wave(t, 0.6, 0.2), 0, run));

    // Dot folds up her arms and goes head first.
    const zip = dartK * (Math.sin(seg(t, 44.9, 2.0) * Math.PI) * 330 + 26 * wave(t, 0.8));
    const dotPose = tween(countingPose(t), 'dart', dartK);
    const dot = { who: 'dot', x: lerp(1480 + 20 * wave(t, 0.37, 0.4), 960, pull), y: lerp(480 + 26 * wave(t, 0.33) * (1 - dartK) + zip, 560, pull), scale: 1.32, anchor: 'middle', rotate: lerp(184 + 16 * wave(t, 0.4), 180 + 5 * wave(t, 1.7), dartK) };
    const wake = dartK * (1 - pull) > 0.5 ? `<path d="M${n(dot.x - 34)} ${n(dot.y - 230)}v-120M${n(dot.x)} ${n(dot.y - 250)}v-190M${n(dot.x + 34)} ${n(dot.y - 230)}v-110" stroke="#FFFFFF" stroke-width="8" stroke-linecap="round" opacity=".9"/>` : '';
    const mid = [lerp(pip.x, pair.tip[0], 0.7), lerp(pip.y, pair.tip[1], 0.7)];
    return g(bg + wake + pair.art + stickman(dotPose, dot) + pebble(1300 + 12 * wave(t, 0.7), 890 + 30 * wave(t, 0.5), 1.6, t * 210)
      + burst(...mid, seg(t, crack, 0.4), 60, 230, 10) + speedLines(t, 6, 9, 0.8), `translate(${n(slam[0])} ${n(slam[1])})`) + flash(0.7 * (1 - seg(u, 0, 0.18)));
  }
  const v = t - crack;
  const spin = v * 330;
  const [x, y] = [960 + 90 * wave(v, 0.27), 560 + 46 * wave(v, 0.41)];
  return bg + swirl(x, y, 330, spin) + ball(t, x, y, 1.45, spin) + pebble(1370 + 12 * wave(t, 0.7), 700 + 30 * wave(t, 0.5), 1.35, t * 210) + burst(960, 560, seg(t, crack + 0.35, 0.35), 200, 380, 12) + speedLines(t, 6, 9, 0.8);
}

function dive(t) {
  const k = seg(t, C.dive, C.hay - C.dive);
  const zoom = 1.25 * (6.6 / 1.25) ** (k ** 1.7);
  const s = lerp(1.25, 0.5, outCubic(k));
  const [x, y] = [lerp(960, 960, k), lerp(120, 500, smooth(k))];
  const [sx, sy] = shake(t, 10 * k);
  const r = random(4);
  let rays = '';
  for (let i = 0; i < 30; i++) {
    const a = r() * Math.PI * 2;
    const q = (r() + t * (1.6 + k * 2)) % 1;
    const [r0, r1] = [420 + q * 700, 420 + q * 700 + 90 + 200 * q];
    rays += `M${n(960 + Math.cos(a) * r0)} ${n(533 + Math.sin(a) * r0)}L${n(960 + Math.cos(a) * r1)} ${n(533 + Math.sin(a) * r1)}`;
  }
  return camera(layer('aerial'), zoom, ...BALE, sx, sy) + `<path d="${rays}" stroke="#FFFFFF" stroke-width="7" stroke-linecap="round" opacity=".75"/>` + ball(t, x, y, s, (t - B.crack) * 330);
}

// ---- layer one ----
const SPOTS = [['bucket', 800, 1, 846], ['pip', 962, 0, 955], ['dot', 1124, 2, 1068]]; // who, where, turn, where the arm comes up
const FEET = 905;
const SCALE = 0.95;
const JAG = [[963, 640], [948, 668], [974, 700], [944, 742], [970, 790], [936, 842], [978, 896], [940, 960], [984, 1020], [950, 1090]];
const HORIZON = 655;

function meadowBursts(t) {
  const u = t - C.hay;
  if (u > 5.5) return '';
  const r = random(31);
  let out = '';
  for (let i = 0; i < 150; i++) {
    const [a, v, life, spin, len, start] = [-Math.PI * (0.06 + 0.88 * r()), 700 + r() * 1500, 0.9 + r() * 3.6, (r() - 0.5) * 900, 34 + r() * 44, r() * 360];
    if (u > life) continue;
    const drag = 1.9;
    const reach = (1 - Math.exp(-drag * u)) / drag;
    const x = 962 + (r() - 0.5) * 300 + Math.cos(a) * v * reach + 24 * wave(u, 0.6, r());
    const y = 740 + Math.sin(a) * v * reach + 210 * u * u * Math.min(1, 1.6 / (0.6 + u));
    out += straw(x, y, start + spin * Math.min(u, 1.2) + 30 * wave(u, 0.7, r()), len, 7, clamp((life - u) * 4));
  }
  let puff = '';
  if (u < 0.8) {
    const k = outCubic(seg(u, 0, 0.8));
    const q = random(8);
    for (let i = 0; i < 26; i++) {
      const [a, d] = [-Math.PI * (0.02 + 0.96 * ((i * 0.618) % 1)), 0.25 + 0.75 * q()];
      const size = (80 + 90 * q()) * (1 - seg(u, 0.12 + 0.3 * q(), 0.36) ** 2);
      if (size > 3) puff += `<circle cx="${n(962 + Math.cos(a) * d * (240 + 430 * k))}" cy="${n(800 + Math.sin(a) * d * (110 + 400 * k))}" r="${n(size)}"/>`;
    }
    // Outlines first, then fills, so the puffs read as one cloud.
    puff = `<g stroke="${INK}" stroke-width="14" fill="${INK}">${puff}</g><g fill="#FBE49A">${puff}</g>`;
  }
  return puff + out;
}

function castInHay(t) {
  const tense = seg(t, B.click, 0.12);
  return SPOTS.map(([who, x, order, armX]) => {
    const up = B.arms + order * 0.7;
    if (t < up) return '';
    const heads = seg(t, B.heads + order * 0.08, 0.42);
    const rise = outBack(seg(t, up, 0.4));
    if (!heads) {
      // Just an arm at first, feeling about. Placed by the hand, so it clears the hay.
      const w = 13 * wave(t, 1.7, order * 0.3);
      const arm = { ...POSES.armUp, arms: [[-10, -6], [64 + w * 0.35, 68 + w]] };
      const at = { who, x: 0, y: 0, scale: SCALE, anchor: 'middle', rotate: -115 };
      const still = joints({ ...arm, arms: [arm.arms[0], [64, 68]] }, at).nearHand;
      at.x = armX - still[0];
      at.y = lerp(830, 662, rise) - still[1];
      return `<clipPath id="arm-${who}"><path d="M${armX - 40} 0H${armX + 40}L${armX + 40} ${n(at.y + still[1] + 26)}L${armX + 19} ${n(at.y + still[1] + 60)}V1080H${armX - 19}V${n(at.y + still[1] + 60)}L${armX - 40} ${n(at.y + still[1] + 26)}Z"/></clipPath><g clip-path="url(#arm-${who})">${stickman(arm, at)}</g>`;
    }
    const [k, bob] = [outBack(heads), Math.abs(wave(t, 2.2, order * 0.17))];
    let pose = POSES.stiff;
    let turn = 0;
    let lift = 0;
    const happy = smooth(seg(t, B.heads + 0.5, 0.4)) * (1 - tense);
    if (who === 'pip') {
      pose = tween('stiff', { ...POSES.laugh, headTilt: -13 + 7 * wave(t, 4.4) }, happy);
      lift = 15 * bob * happy;
    } else if (who === 'dot') {
      const cheer = smooth(seg(t, 65.9, 0.35)) * (1 - tense);
      pose = tween(tween('stiff', { ...POSES.curious, headTilt: 7 * wave(t, 0.7) }, happy), 'cheer', cheer);
      lift = 13 * bob * cheer;
    } else {
      const cheer = (smooth(seg(t, 64.5, 0.35)) * (1 - seg(t, 67.7, 0.3)) + smooth(seg(t, 70.9, 0.35))) * (1 - tense);
      const hit = t > B.tink ? Math.exp(-4.5 * (t - B.tink)) * Math.sin((t - B.tink) * 34) : 0;
      pose = tween(tween('stiff', 'idle', happy), 'cheer', cheer);
      pose = { ...pose, headTilt: (pose.headTilt ?? 0) + 15 * hit };
      lift = 13 * bob * cheer;
    }
    // The laughing stops. Then they look down.
    if (t > B.click) {
      const look = smooth(seg(t, B.click + 0.9 + order * 0.35, 0.4));
      pose = { ...tween(pose, 'stiff', tense), headTilt: look * [0, 9, -9][order] + 1.5 * wave(t, 7) * seg(t, 79, 2) };
    }
    if (t > C.split + 0.5) {
      const panic = smooth(seg(t, C.split + 0.5, 0.4));
      const hang = seg(t, B.drop - 0.75, 0.15); // a beat of thin air
      const spin = tween('flail', 'flailB', 0.5 + 0.5 * wave(t, 3, order * 0.3));
      pose = tween(tween(pose, spin, panic), { ...POSES.stiff, headTilt: [0, 9, -9][order] }, hang);
      if (t > B.drop) pose = tween(pose, windy('drop', t), seg(t, B.drop, 0.12));
      turn = 7 * wave(t, 0.9, order * 0.3) * panic * (1 - hang);
    }
    const gone = seg(t, B.drop + order * 0.07, 0.95) ** 1.9;
    const stand = FEET - 199 * SCALE;
    return stickman(pose, {
      who, anchor: 'middle', scale: lerp(SCALE, 0.03, gone), rotate: lerp(-115, 0, k) + turn + gone * 60,
      x: lerp(lerp(armX, x, k), 962, gone), y: lerp(lerp(800, stand, k) - lift, 955, gone),
    });
  });
}

function meadow(t) {
  const u = t - C.hay;
  const p = smooth(seg(t, C.split, 3.0));
  const [slide, skew] = [210 * p, 0.95 * p];
  const rumble = p > 0 ? 9 * (1 - seg(t, C.split + 2.4, 1)) + 2 : t > B.click ? 11 * (1 - seg(t, B.click, 0.35)) + 1.2 * seg(t, 78.5, 2.5) : 0;
  const [sx, sy] = shake(t, 26 * (1 - seg(u, 0, 0.6)) ** 2 + rumble);
  const half = (inner, side) => g(inner, `translate(${n(side * slide)} 0) translate(0 ${HORIZON}) skewX(${n(side * (Math.atan(skew) * 180) / Math.PI)}) translate(0 ${-HORIZON})`);
  const jag = JAG.map(([x, y]) => `${x} ${y}`).join('L');
  const edge = `M963 -20L963 640L${jag}`;
  const clips = `<clipPath id="L"><path d="${edge}L950 1200H-1400V-20Z"/></clipPath><clipPath id="R"><path d="${edge}L950 1200H3300V-20Z"/></clipPath>`;

  // Cracks creep out of the hay while he counts the layers.
  const CRACKS = [[75.6, 'M1385 868L1450 878L1482 912L1556 916L1602 958L1690 964L1760 1010'], [77.0, 'M540 874L470 886L440 922L362 926L318 966L230 970L150 1012'], [79.4, 'M960 912L936 940L974 966L944 1000L978 1030L956 1100']];
  const cracks = CRACKS.map(([at, d]) => {
    const k = outCubic(seg(t, at, 0.9));
    return k ? `<path d="${d}" fill="none" stroke="${INK}" stroke-width="11" stroke-linejoin="round" stroke-linecap="round" pathLength="100" stroke-dasharray="${n(k * 100)} 200"/>` : '';
  }).join('');
  const ground = (id) => layer(id) + (id === 'floor' ? cracks : '');
  const split = (id) => (p === 0 ? ground(id) : half(`<g clip-path="url(#L)">${ground(id)}</g>`, -1) + half(`<g clip-path="url(#R)">${ground(id)}</g>`, 1));

  let gap = '';
  if (p > 0) {
    // Broken rock under the turf, on both sides of the hole.
    const rock = (side) => half(`<path d="M${jag}L${JAG.map(([x, y]) => `${x - side * (34 + (y - 640) * 0.14)} ${y + 46 + (y - 640) * 0.12}`).reverse().join('L')}Z" fill="#8FA3BF" stroke="${INK}" stroke-width="8" stroke-linejoin="round"/>`, side);
    // The far edge of the hole: a last strip of grass with rock under it.
    const [l, e] = [963 - slide - 20, (2 * slide + 40) / 8];
    const rim = [0, 1, 2, 3, 4, 5, 6, 7, 8].map((i) => `${n(l + e * i)} ${662 + (i % 2 ? 9 : -3) + (i % 3) * 3}`);
    const under = [...rim].reverse().map((q, i) => { const [x, y] = q.split(' ').map(Number); return `${x} ${y + 24 + (i % 2) * 8}`; }).join('L');
    const far = `<path d="M${n(l)} 640H${n(l + 8 * e)}L${under}Z" fill="#8FA3BF"/><path d="M${under}" fill="none" stroke="${INK}" stroke-width="6" stroke-linejoin="round"/><path d="M${n(l)} 634H${n(l + 8 * e)}L${[...rim].reverse().join('L')}Z" fill="#B5DDBB"/><path d="M${rim.join('L')}" fill="none" stroke="${INK}" stroke-width="6" stroke-linejoin="round"/>`;
    gap = layer('ice', 0, 470 - 60 * p) + `<rect y="560" width="${W}" height="150" fill="url(#cold)"/>${rock(-1)}${rock(1)}`;
    gap = `<linearGradient id="cold" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#F4F8FF"/><stop offset="1" stop-color="#F4F8FF" stop-opacity="0"/></linearGradient><clipPath id="hole"><path d="M${n(963 - slide - 26)} ${HORIZON - 6}H${n(963 + slide + 26)}L${n(963 + slide + skew * 545 + 60)} 1200H${n(963 - slide - skew * 545 - 60)}Z"/></clipPath><g clip-path="url(#hole)">${gap}</g>${far}`;
  }
  const cast = castInHay(t);
  const order = [cast[2], cast[0], cast[1]].join('');

  // The pebble turns up late, off Bucket's helmet and into the hay.
  let stone = '';
  const head = joints(tween('stiff', 'idle', 1), { x: SPOTS[0][1], y: FEET, scale: SCALE }).head;
  const top = head[1] - 78 * SCALE - 14;
  if (t > B.tink - 0.5 && t < B.tink) stone = pebble(head[0] + 8, lerp(-160, top, seg(t, B.tink - 0.5, 0.5)), 1.35, t * 300);
  else if (t >= B.tink) {
    const q = Math.min(t - B.tink, 0.95);
    const sink = seg(t, B.drop, 0.8) ** 1.8;
    stone = pebble(lerp(head[0] + 8 + q * 410, 1010, sink), lerp(top - 620 * q + 905 * q * q, 960, sink), 1.35 * (1 - 0.8 * sink), q * 520);
  }
  const zoom = 1.08 + 0.4 * smooth(seg(t, 59.6, 1.6)) + 0.06 * smooth(seg(t, 62.5, 8)) - 0.28 * smooth(seg(t, 74.4, 1.4)) + 0.05 * smooth(seg(t, 76, 5)) - 0.29 * smooth(seg(t, C.split - 0.1, 1.8));
  const behind = t < B.drop && t > B.tink + 0.4;
  // Cold air streaming up out of the hole.
  let gusts = '';
  if (p > 0.15) {
    const r = random(77);
    for (let i = 0; i < 16; i++) {
      const [x, off, len] = [560 + r() * 800, r(), 90 + r() * 160];
      const y = 1100 - ((t * 0.9 + off) % 1) * 1000;
      gusts += `M${n(x)} ${n(y)}q${n(16 * wave(t, 0.7, off))} ${n(-len / 2)} 0 ${n(-len)}`;
    }
    gusts = `<path d="${gusts}" fill="none" stroke="#FFFFFF" stroke-width="6" stroke-linecap="round" opacity="${n(0.75 * p)}"/>`;
  }
  const falling = t > B.drop;
  const scene = `<defs>${clips}</defs>` + (p > 0 ? layer('back') + gap : layer('back')) + split('floor') + (falling ? '' : order) + (behind ? stone : '')
    + split('lip') + (falling ? order : '') + (behind ? '' : stone) + burst(head[0] + 8, top + 6, seg(t, B.tink, 0.32), 22, 84, 8) + meadowBursts(t) + gusts;
  return camera(scene, zoom, 960, 730, sx, sy) + flash(1 - seg(u, 0.04, 0.16));
}

// ---- and below it ----
function ice(t) {
  const u = t - C.ice;
  const k = seg(u, 0, C.black - C.ice);
  const zoom = lerp(1.02, 1.3, k);
  const far = 1 - (1 - k) ** 2.2;
  const s = lerp(1.25, 0.13, far);
  const [x, y] = [960, lerp(210, 640, far)];
  const trio = stickman(countingPose(t), { who: 'dot', x: x + 300 * s, y: y - 60 * s, scale: s, anchor: 'middle', rotate: 170 + 40 * u, rim: true })
    + stickman(tween('hold', 'flailB', 0.5 + 0.5 * wave(t, 2)), { who: 'bucket', x: x - 290 * s, y: y - 110 * s, scale: s, anchor: 'middle', rotate: -14 * u, rim: true })
    + stickman(flailing(t, 2.2), { x, y: y + 70 * s, scale: s, anchor: 'middle', rotate: 18 * wave(t, 0.4), rim: true });
  const r = random(52);
  let bits = '';
  for (let i = 0; i < 16; i++) {
    const [a, d, q] = [r() * Math.PI * 2, 240 + r() * 620, clamp(far * (0.8 + r() * 0.3))];
    const w = lerp(1.1, 0.12, q);
    bits += straw(x + Math.cos(a) * d * w, y + Math.sin(a) * d * w * 0.7, r() * 360 + u * (r() - 0.5) * 200, 62 * w, 8 * w + 0.6);
  }
  const fog = `<radialGradient id="fog" cx="50%" cy="58%" r="60%"><stop offset="0" stop-color="#FFFFFF" stop-opacity=".55"/><stop offset="1" stop-color="#FFFFFF" stop-opacity="0"/></radialGradient><rect width="${W}" height="${H}" fill="url(#fog)"/>`;
  return camera(layer('ice') + fog + bits + trio + pebble(x + 140 * s, y - 260 * s, 1.5 * s, t * 200), zoom, 960, 640, ...shake(t, 2.5));
}

export function frame(t) {
  if (t >= C.black) return `<rect width="${W}" height="${H}" fill="#000000"/>`;
  if (t < C.aerial) return fall(t);
  if (t < C.pip) return aerial(t);
  if (t < C.five) return freezes(t);
  if (t < C.dive) return five(t);
  if (t < C.hay) return dive(t);
  if (t < C.ice) return meadow(t);
  return ice(t);
}

// The locked stickman. Every scene draws him through this file.
//
// DESIGN is fixed: colors, proportions, line weight and scarf never change.
// A scene chooses a pose (angles only), a position, a size and a direction.
// Angles are in degrees: 0 points straight down, positive swings toward +x,
// which is the way he faces in side-on poses.

const lock = (o) => { Object.values(o).forEach((v) => v && typeof v === 'object' && lock(v)); return Object.freeze(o); };

export const DESIGN = lock({
  navy: '#010B33', // whole body
  line: '#00041A', // outline
  white: '#FFFFFF', // scarf, fierce eyes, rim
  fold: '#C6CFEE', // shaded folds in the scarf
  head: 50, // radius; everything below is on this scale
  neck: 78, // shoulder to head center
  torso: { length: 84, top: 15, hip: 23 },
  arm: { upper: 49, lower: 50, radii: [10, 13, 16.5] },
  leg: { upper: 70, lower: 70, radii: [14, 15, 17] },
  spread: { front: [9, 9], side: [4, 4] }, // shoulders, hips
  outline: 4.5,
  tail: { length: 122, width: 52 },
  rim: 5, // white edge for busy or dark backgrounds
});
const D = DESIGN;

// The friends share his exact body. Each has one color and one accessory.
// Pip is the main character: DESIGN itself, and the only one with the scarf.
export const CAST = lock({
  pip: { accessory: 'scarf' },
  dot: { body: '#FF7F73', shade: '#D6524C', accessory: 'goggles' },
  bucket: { body: '#F6E8C6', shade: '#CDB585', accessory: 'bucket' },
});

// arms/legs: [far, near], each [upper, lower]. In front views far = viewer's left.
// feet: which way each toe points (90 = flat, facing +x), or null for a pointed foot.
// tail: [angle at the neck, angle at the tip, ripple]. One tail, always.
export const POSES = lock({
  front: { view: 'front', arms: [[-29, -27], [29, 27]], legs: [[-12, -12], [12, 12]], feet: [-90, 90], tail: [-84, -58, 10] },
  threeQuarter: { view: 'front', arms: [[-29, -25], [23, 20]], legs: [[-11, -11], [9, 9]], feet: [-90, 90], tail: [-88, -64, 14] },
  side: { view: 'side', arms: [[16, 12], [-19, -14]], legs: [[4, 2], [-6, -4]], feet: [90, 90], tail: [-58, -24, 10] },
  back: { view: 'back', arms: [[-29, -27], [29, 27]], legs: [[-12, -12], [12, 12]], feet: [-90, 90], tail: [-74, -46, 10] },

  hero: { view: 'front', lean: -2, arms: [[-27, -24], [18, 15]], legs: [[-16, -15], [10, 7]], feet: [-90, 90], tail: [-106, -58, -14] },
  sprint: { view: 'side', lean: 42, headTilt: -14, arms: [[-78, -20], [16, 118]], legs: [[68, -52], [-52, -54]], feet: [null, null], tail: [-112, -62, -16] },
  leap: { view: 'side', lean: 24, headTilt: -6, lift: 34, arms: [[92, 112], [70, 92]], legs: [[6, -52], [104, 2]], feet: [null, null], tail: [-112, -62, -18] },
  stride: { view: 'side', lean: 5, arms: [[34, 40], [-40, -14]], legs: [[24, 5], [-24, -20]], feet: [90, null], tail: [-108, -58, -18] },
  land: { view: 'side', lean: 86, headTilt: -38, arms: [[-48, 48], [44, 48]], legs: [[34, -84], [-58, -66]], feet: [null, null], tail: [-122, -70, -20] },
  strike: { view: 'side', lean: 44, headTilt: -28, arms: [[104, 106], [-40, -4]], legs: [[78, -14], [-54, -54]], feet: [90, null], hands: ['point', null], tail: [-112, -60, -18] },
  idle: { view: 'front', arms: [[-24, -20], [24, 20]], legs: [[-12, -12], [12, 12]], feet: [-90, 90], tail: [-54, -18, 12] },
  menace: { view: 'front', headTilt: 7, eyes: 'fierce', arms: [[-136, 178], [27, 25]], legs: [[-16, -14], [9, 6]], feet: [-90, 90], armOverHead: true, tail: [-104, -60, -14] },
  dash: { view: 'side', lean: 34, headTilt: -22, lift: 12, arms: [[-66, 8], [108, 110]], legs: [[-42, -42], [72, -36]], feet: [null, null], hands: [null, 'point'], tail: [-110, -60, -18] },

  fierce: { view: 'front', eyes: 'fierce', arms: [[-33, -25], [33, 25]], legs: [[-14, -12], [14, 12]], feet: [-90, 90], tail: [-80, -44, 10] },
  curious: { view: 'front', headTilt: 13, arms: [[-27, -24], [27, 24]], legs: [[-12, -12], [12, 12]], feet: [-90, 90], tail: [-94, -52, -12] },
  down: { view: 'side', lean: 10, headTilt: 26, arms: [[9, 6], [-6, 2]], legs: [[5, 2], [-5, -4]], feet: [90, 90], tail: [-34, -6, 6] },

  // Mid-air: the wind comes from below, so the scarf streams up.
  flail: { view: 'front', headTilt: -10, arms: [[-150, -112], [104, 152]], legs: [[-52, 6], [30, 58]], tail: [-112, -158, 14] },
  flailB: { view: 'front', headTilt: 8, arms: [[-98, -152], [150, 116]], legs: [[-26, -58], [54, 2]], tail: [-106, -148, -14] },
  scream: { view: 'front', headTilt: -12, arms: [[-126, -152], [122, 150]], legs: [[-44, -14], [40, 16]], tail: [-108, -152, 16] },
  counting: { view: 'side', lean: 4, arms: [[84, 122], [30, 128]], legs: [[34, -24], [-10, -56]], hands: [null, 'point'], tail: [-120, -160, 10] },
  hold: { view: 'front', headTilt: 10, arms: [[-128, -146], [74, 54]], legs: [[-34, -6], [24, 48]], tail: [-120, -160, 10] },
  glide: { view: 'front', arms: [[-90, -98], [90, 98]], legs: [[-30, -12], [30, 12]], tail: [-122, -164, 12] },
  dart: { view: 'side', arms: [[-5, -3], [-9, -5]], legs: [[3, 2], [-2, -2]], tail: [-20, -4, 8] },
  runA: { view: 'side', lean: 12, arms: [[-58, 24], [62, 128]], legs: [[84, -12], [-34, -78]], tail: [-112, -158, 12] },
  runB: { view: 'side', lean: 12, arms: [[62, 128], [-58, 24]], legs: [[-34, -78], [84, -12]], tail: [-116, -150, -12] },
  tuck: { view: 'side', lean: 46, headTilt: 22, arms: [[58, 104], [48, 92]], legs: [[112, -28], [100, -38]], tail: [-116, -70, -16] },
  drop: { view: 'front', arms: [[-132, -158], [132, 158]], legs: [[-14, -6], [14, 6]], tail: [-116, -160, 12] },

  // On the ground.
  armUp: { view: 'front', arms: [[-24, -20], [100, 106]], legs: [[-12, -12], [12, 12]], feet: [-90, 90], tail: [-70, -30, 10] },
  cheer: { view: 'front', arms: [[-120, -146], [120, 146]], legs: [[-14, -12], [14, 12]], feet: [-90, 90], tail: [-84, -44, 12] },
  laugh: { view: 'front', headTilt: -14, arms: [[-46, 62], [46, -62]], legs: [[-14, -12], [14, 12]], feet: [-90, 90], tail: [-84, -50, 12] },
  stiff: { view: 'front', arms: [[-40, -62], [40, 62]], legs: [[-10, -8], [10, 8]], feet: [-90, 90], tail: [-60, -20, 8] },
});

const POSE_KEYS = new Set(['view', 'lean', 'headTilt', 'lift', 'arms', 'legs', 'feet', 'hands', 'eyes', 'armOverHead', 'tail']);
const OPTION_KEYS = new Set(['x', 'y', 'scale', 'flip', 'rim', 'shadow', 'who', 'rotate', 'anchor']);
const only = (obj, allowed, what) => {
  for (const k of Object.keys(obj)) {
    if (!allowed.has(k)) throw new Error(`Locked design: "${k}" is not a ${what} setting (allowed: ${[...allowed].join(', ')})`);
  }
};

/** A pose part-way between two others, for animating. k runs from 0 to 1. */
export function tween(from, to, k) {
  const [a, b] = [from, to].map((p) => (typeof p === 'string' ? POSES[p] : p));
  const mix = (x, y) => (Array.isArray(x) ? x.map((v, i) => mix(v, y[i])) : x + (y - x) * k);
  const out = { ...(k < 0.5 ? a : b) };
  for (const key of ['lean', 'headTilt', 'lift']) out[key] = mix(a[key] ?? 0, b[key] ?? 0);
  for (const key of ['arms', 'legs', 'tail']) if (a[key] && b[key]) out[key] = mix(a[key], b[key]);
  return out;
}

const n = (v) => +v.toFixed(2);
const rad = (a) => (a * Math.PI) / 180;
const step = ([x, y], len, a) => [x + len * Math.sin(rad(a)), y + len * Math.cos(rad(a))];
const pt = ([x, y]) => `${n(x)} ${n(y)}`;

// Two circles joined by their outer tangents: a tapered limb segment.
function capsule([x1, y1], r1, [x2, y2], r2) {
  const d = Math.hypot(x2 - x1, y2 - y1);
  if (d <= Math.abs(r1 - r2) + 0.01) {
    const [x, y, r] = r1 > r2 ? [x1, y1, r1] : [x2, y2, r2];
    return `M${n(x - r)} ${n(y)}a${r} ${r} 0 1 1 ${2 * r} 0a${r} ${r} 0 1 1 ${-2 * r} 0Z`;
  }
  const t = Math.atan2(y2 - y1, x2 - x1);
  const f = Math.acos((r1 - r2) / d);
  const on = (x, y, r, a) => [x + r * Math.cos(a), y + r * Math.sin(a)];
  return `M${pt(on(x1, y1, r1, t + f))}A${r1} ${r1} 0 ${r1 > r2 ? 1 : 0} 1 ${pt(on(x1, y1, r1, t - f))}`
    + `L${pt(on(x2, y2, r2, t - f))}A${r2} ${r2} 0 ${r2 > r1 ? 1 : 0} 1 ${pt(on(x2, y2, r2, t + f))}Z`;
}

// Smooth curve through points.
function curve(pts, first = 'M') {
  let d = `${first}${pt(pts[0])}`;
  for (let i = 0; i < pts.length - 1; i++) {
    const [a, b, c, e] = [pts[i - 1] ?? pts[i], pts[i], pts[i + 1], pts[i + 2] ?? pts[i + 1]];
    d += `C${pt([b[0] + (c[0] - a[0]) / 6, b[1] + (c[1] - a[1]) / 6])} ${pt([c[0] - (e[0] - b[0]) / 6, c[1] - (e[1] - b[1]) / 6])} ${pt(c)}`;
  }
  return d;
}

function limb(start, spec, [a, b]) {
  const joint = step(start, spec.upper, a);
  const end = step(joint, spec.lower, b);
  const [r0, r1, r2] = spec.radii;
  return { end, angle: b, d: capsule(start, r0, joint, r1) + capsule(joint, r1, end, r2) };
}

// Flat sole, rounded heel and toe.
function foot(ankle, shin, toe, long) {
  const flip = Math.cos(rad(toe + 90 - shin)) > 0 ? 90 : -90;
  const put = (along, drop) => step(step(ankle, along, toe), drop, toe + flip);
  const [heel, tip] = [put(-7, 7), put(long, 6)];
  return capsule(ankle, 17, heel, 10) + capsule(ankle, 17, tip, 11) + capsule(heel, 10, tip, 11);
}

function pointingHand(wrist, a) {
  const up = a > 0 ? 90 : -90;
  const from = step(wrist, 7, a + up);
  const curled = step(step(wrist, 17, a), 6, a - up);
  return capsule(from, 9, step(from, 36, a), 6.5) + capsule(wrist, 15, curled, 7.5);
}

// Cloth is laid out in equal steps from the neck, so its length never changes.
function cloth(anchor, spec, [a0, a1, ripple]) {
  const STEPS = 12;
  const low = a0 < 0 ? 90 : -90; // the edge nearer the ground
  const spine = [];
  let p = anchor;
  for (let i = 0; i <= STEPS; i++) {
    const s = i / STEPS;
    const a = a0 + (a1 - a0) * s + ripple * Math.sin(2 * Math.PI * s);
    const ease = s * s * (3 - 2 * s);
    spine.push({ p, a, half: 6 + (spec.width / 2 - 6) * (0.6 * s + 0.4 * ease) });
    p = step(p, spec.length / STEPS, a);
  }
  const at = (s, across) => {
    const i = Math.min(STEPS, Math.round(s * STEPS));
    return step(spine[i].p, across * spine[i].half, spine[i].a + low);
  };
  const row = (from, to, across) => {
    const out = [];
    for (let i = Math.round(from * STEPS); i <= Math.round(to * STEPS); i++) out.push(at(i / STEPS, across((i / STEPS - from) / (to - from))));
    return out;
  };
  const end = spine[STEPS];
  const hem = [[-0.99, 5], [-0.8, 5], [-0.52, -3], [-0.15, -5], [0.3, 0], [0.68, 9], [0.92, 11], [1, 6]]
    .map(([t, out]) => step(step(end.p, t * end.half, end.a + low), out, end.a));
  const top = row(0, 0.92, () => -1);
  const under = row(0, 0.92, () => 1).reverse();
  const shade = (from, to, c, w) => {
    const taper = (u) => w * (from ? Math.sin(Math.PI * u) : 1 - u);
    return `${curve([...row(from, to, (u) => c - taper(u)), ...row(from, to, (u) => c + taper(u)).reverse()])}Z`;
  };
  return {
    shape: `${curve([...top, ...hem])}${curve([hem.at(-1), ...under], 'L')}Z`,
    folds: shade(0, 0.75, 0.28, 0.34) + shade(0, 0.5, -0.5, 0.2) + shade(0.45, 0.95, 0.78, 0.16),
    pts: [...top, ...hem, ...under],
    tip: end.p,
  };
}

function resolve(pose) {
  const p = typeof pose === 'string' ? POSES[pose] : pose;
  if (!p) throw new Error(`Unknown pose "${pose}" (have: ${Object.keys(POSES).join(', ')})`);
  only(p, POSE_KEYS, 'pose');
  return { view: 'side', lean: 0, headTilt: 0, lift: 0, feet: [null, null], hands: [null, null], ...p };
}

function build(pose) {
  const p = resolve(pose);
  const sideOn = p.view === 'side';
  const [sh, hp] = D.spread[sideOn ? 'side' : 'front'];
  const hip = [0, 0];
  const shoulder = step(hip, -D.torso.length, -p.lean);
  const neckAngle = p.lean + p.headTilt;
  const head = step(shoulder, -D.neck, -neckAngle);
  const across = (c, w, a) => [c[0] + w * Math.cos(rad(a)), c[1] + w * Math.sin(rad(a))];
  // Side-on, the far limbs sit a touch forward of the near ones.
  const sign = sideOn ? [1, -1] : [-1, 1];

  const arms = p.arms.map((a, i) => limb(across(shoulder, sign[i] * sh, p.lean), D.arm, a));
  arms.forEach((a, i) => { if (p.hands[i] === 'point') a.d += pointingHand(a.end, a.angle); });
  const legs = p.legs.map((a, i) => limb(across(hip, sign[i] * hp, p.lean), D.leg, a));
  legs.forEach((l, i) => { if (p.feet[i] !== null) l.d += foot(l.end, l.angle, p.feet[i], sideOn ? 19 : 12); });
  const torso = capsule(shoulder, D.torso.top, hip, D.torso.hip);

  const onHead = ([x, y]) => across(across(head, x, neckAngle), y, neckAngle + 90);
  if (!p.tail) p.tail = [-90, -60, 10];
  const tail = cloth(onHead([Math.sign(p.tail[0]) * 16, 54]), D.tail, p.tail);

  const ends = [...legs.map((l) => [...l.end, 17]), ...arms.map((a) => [...a.end, 16.5]), [...hip, D.torso.hip]];
  const dy = -Math.max(...ends.map(([, y, r]) => y + r)) - p.lift; // feet on y = 0
  const m = D.outline;
  const all = [...ends.map(([x, y, r]) => [x, y, r + 16]), [...head, D.head + m], ...tail.pts.map((q) => [...q, m])];
  const middle = [(hip[0] + shoulder[0]) / 2, (hip[1] + shoulder[1]) / 2];
  const box = {
    x0: Math.min(...all.map(([x, , r]) => x - r)),
    x1: Math.max(...all.map(([x, , r]) => x + r)),
    y0: Math.min(...all.map(([, y, r]) => y - r)) + dy,
    y1: m,
  };
  const contact = ends.filter(([, y, r]) => y + r > -dy - p.lift - 75).map(([x]) => x);
  const [c0, c1] = [Math.min(...contact), Math.max(...contact)];
  return { p, arms, legs, torso, shoulder, middle, head, neckAngle, tail, dy, box, shadow: [(c0 + c1) / 2, (c1 - c0) / 2 + 55] };
}

const BAND = 'M-19 42.5C-25 41.5 -27 49.5 -22 52.5C-27.5 55 -26 65 -19.5 63.5Q0 68 19.5 63.5C26 65 27.5 55 22 52.5C27 49.5 25 41.5 19 42.5Q0 46.5 -19 42.5Z';
const BAND_FOLDS = 'M-20 53.5Q-6 58 19 52.5Q4 63 -20 53.5ZM5 47Q14 48 21 47Q13 51 5 47ZM-16 61.5Q-7 60.5 0 62.5Q-7 66 -16 61.5Z';
const BAND_CREASE = 'M-22 52.5Q-16 55.5 -10 55.5M22 52.5Q17 55 12.5 55';
const EYES = 'M-32 1L-6 15Q-14 21 -23 17Q-30 12 -32 1ZM32 1L6 15Q14 21 23 17Q30 12 32 1Z';

const GOGGLES = {
  front: '<path d="M-50 -6Q0 -14 50 -6L50 6Q0 -2 -50 6Z" fill="#010B33"/>'
    + [-19, 19].map((x) => `<circle cx="${x}" cy="2" r="17" fill="#D6F1FF" stroke="#010B33" stroke-width="6"/><path d="M${x - 8} -3a9 9 0 0 1 8 -7" fill="none" stroke="#FFFFFF" stroke-width="4.5" stroke-linecap="round"/>`).join(''),
  side: '<path d="M-50 -4Q-10 -13 26 -7L26 7Q-10 1 -49 9Z" fill="#010B33"/>'
    + '<ellipse cx="33" cy="1" rx="14" ry="17" fill="#D6F1FF" stroke="#010B33" stroke-width="6"/><path d="M27 -4a8 9 0 0 1 7 -7" fill="none" stroke="#FFFFFF" stroke-width="4.5" stroke-linecap="round"/>',
};
const HELMET = 'M-60 -2L-43 -74Q0 -84 43 -74L60 -2Q0 14 -60 -2Z';
const BUCKET = '<path d="M-55 -4Q0 88 55 -4" fill="none" stroke="#010B33" stroke-width="8" stroke-linecap="round"/><path d="M-55 -4Q0 88 55 -4" fill="none" stroke="#C3CBD6" stroke-width="3" stroke-linecap="round"/>'
  + `<path d="${HELMET}" fill="#8F9BAB" stroke="#010B33" stroke-width="7" stroke-linejoin="round"/>`
  + '<path d="M22 -78L43 -74L60 -2Q46 3 32 5Z" fill="#6F7B8D"/><path d="M-38 -66L-50 -16" stroke="#D5DCE5" stroke-width="6" stroke-linecap="round"/>'
  + '<path d="M-56 -20Q0 -4 56 -20M-46 -60Q0 -70 46 -60" fill="none" stroke="#010B33" stroke-width="3.5"/>'
  + '<circle cx="-54" cy="-5" r="5.5" fill="#C3CBD6" stroke="#010B33" stroke-width="3"/><circle cx="54" cy="-5" r="5.5" fill="#C3CBD6" stroke="#010B33" stroke-width="3"/>';
const HEAD = 'M-50 0a50 50 0 1 1 100 0a50 50 0 1 1 -100 0Z';

// Same body and layering as Pip, with a bold outline so light colors read on any scene.
function drawFriend(f, who, rim) {
  const { p } = f;
  const { body, shade, accessory } = CAST[who];
  const turn = (s) => `<g transform="translate(${pt(f.head)}) rotate(${n(f.neckAngle)})">${s}</g>`;
  const neck = capsule(f.shoulder, 13, step(f.head, 40, -f.neckAngle), 12);
  const parts = [f.arms[0].d, f.legs[0].d, f.torso + neck + f.legs[1].d, f.arms[1].d];
  const w = 9 + rim * 2;
  const edge = (c) => parts.map((d) => `<path d="${d}" fill="${c}" stroke="${c}" stroke-width="${w}" stroke-linejoin="round"/>`).join('')
    + turn(`<path d="${HEAD}${accessory === 'bucket' ? HELMET : ''}" fill="${c}" stroke="${c}" stroke-width="${w}"/>`);
  if (rim) return edge(D.white);
  const fill = (d) => `<path d="${d}" fill="${body}" stroke="${shade}" stroke-width="3" paint-order="stroke"/>`;
  const gear = accessory === 'goggles' ? GOGGLES[p.view === 'side' ? 'side' : 'front'] : BUCKET;
  const order = p.armOverHead ? [1, 2, 3] : [0, 1, 2, 3];
  return edge(D.navy) + order.map((i) => fill(parts[i])).join('') + turn(fill(HEAD) + gear) + (p.armOverHead ? fill(parts[0]) : '');
}

function draw(f, rim) {
  const { p } = f;
  const w = n(D.outline * 2 + rim * 2);
  const paint = rim ? `fill="${D.white}" stroke="${D.white}"` : null;
  const body = (d) => `<path d="${d}" ${paint ?? `fill="${D.navy}" stroke="${D.line}"`} stroke-width="${3 + rim * 2}" stroke-linejoin="round" paint-order="stroke"/>`;
  const fabric = (d) => `<path d="${d}" ${paint ?? `fill="${D.white}" stroke="${D.navy}"`} stroke-width="${w}" stroke-linejoin="round" paint-order="stroke"/>`;
  const folds = (d) => (rim ? '' : `<path d="${d}" fill="${D.fold}"/>`);

  const tail = fabric(f.tail.shape) + folds(f.tail.folds);
  const turn = (s) => `<g transform="translate(${pt(f.head)}) rotate(${n(f.neckAngle)})">${s}</g>`;
  const head = turn(body(`M-50 0a50 50 0 1 1 100 0a50 50 0 1 1 -100 0Z`) + (p.eyes === 'fierce' && !rim ? `<path d="${EYES}" fill="${D.white}"/>` : ''));
  const band = turn(fabric(BAND) + folds(BAND_FOLDS) + (rim ? '' : `<path d="${BAND_CREASE}" fill="none" stroke="${D.navy}" stroke-width="2.6" stroke-linecap="round"/>`));
  const [far, near] = f.arms.map((a) => body(a.d));
  // Side-on, the far leg gets its own outline; otherwise hips and legs are one shape.
  const lower = p.view === 'side'
    ? body(f.legs[0].d) + body(f.torso + f.legs[1].d)
    : body(f.torso + f.legs[0].d + f.legs[1].d);
  return tail + (p.armOverHead ? '' : far) + lower + near + head + band + (p.armOverHead ? far : '');
}

const place = (f, { x = 0, y = 0, scale = 1, flip = false, rotate = 0, anchor = 'feet' }) => {
  const [ox, oy] = anchor === 'middle' ? [-f.middle[0], -f.middle[1]] : [0, f.dy];
  return { x, y, rotate, sx: flip ? -scale : scale, sy: scale, ox, oy };
};

/**
 * SVG <g> with his feet on (x, y). Use this inside a scene.
 * who: 'pip' (default), 'dot' or 'bucket'. For mid-air shots, anchor: 'middle'
 * puts the middle of the body on (x, y) and rotate spins him around it.
 */
export function stickman(pose, options = {}) {
  only(options, OPTION_KEYS, 'scene');
  const { who = 'pip', rim = false, shadow = false } = options;
  if (!CAST[who]) throw new Error(`Unknown character "${who}" (have: ${Object.keys(CAST).join(', ')})`);
  const f = build(pose);
  const t = place(f, options);
  const paint = who === 'pip' ? draw : (g, r) => drawFriend(g, who, r);
  const ground = shadow ? `<ellipse cx="${n(f.shadow[0])}" cy="${n(t.oy - f.dy - 3)}" rx="${n(f.shadow[1])}" ry="9" fill="#A9BDE9"/>` : '';
  return `<g transform="translate(${n(t.x)} ${n(t.y)}) rotate(${n(t.rotate)}) scale(${t.sx} ${t.sy})">${ground}<g transform="translate(${n(t.ox)} ${n(t.oy)})">${rim ? paint(f, D.rim) : ''}${paint(f, 0)}</g></g>`;
}

/** Scene positions of his head, hands and scarf tip, for lining things up. */
export function joints(pose, options = {}) {
  const f = build(pose);
  const t = place(f, options);
  const [c, s] = [Math.cos(rad(t.rotate)), Math.sin(rad(t.rotate))];
  const at = ([px, py]) => {
    const [u, v] = [(px + t.ox) * t.sx, (py + t.oy) * t.sy];
    return [t.x + u * c - v * s, t.y + u * s + v * c];
  };
  return { head: at(f.head), farHand: at(f.arms[0].end), nearHand: at(f.arms[1].end), scarfTip: at(f.tail.tip) };
}

/** Bounds of a pose at scale 1, feet at y = 0. */
export const bounds = (pose) => build(pose).box;

/** Standalone transparent SVG of one pose. */
export function stickmanSvg(pose, options = {}) {
  const pad = 12;
  const b = build(pose).box;
  const w = Math.ceil(b.x1 - b.x0 + pad * 2);
  const h = Math.ceil(b.y1 - b.y0 + pad * 2);
  const x = options.flip ? pad + b.x1 : pad - b.x0;
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}">${stickman(pose, { ...options, x, y: pad - b.y0 })}</svg>`;
}

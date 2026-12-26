import * as THREE from 'three';
import { RoomEnvironment } from 'three/addons/environments/RoomEnvironment.js';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';
import { SERVICES, OFTEN, PHONE, ICONS, COLORS } from './content.js';
import { soil, wipe, rinse, dryFoam, dirtAt, everywhere } from './dirt.js';
import { buildHouse, ROOMS, W, H, C } from './house.js';

const $ = (id) => document.getElementById(id);
const root = document.documentElement;
const calm = matchMedia('(prefers-reduced-motion: reduce)').matches;
const touch = matchMedia('(hover: none)').matches;
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));
const ease = (t) => t * t * (3 - 2 * t);

/* ---------- page content that works with or without 3D ---------- */
$('services').innerHTML = SERVICES.map((s) => `
  <section class="stop service" id="${s.id}" data-stop="${s.id}">
    <div class="panel"><h2>${s.title}</h2><p>${s.text}</p>
      <ul>${s.list.map((l) => `<li>${l}</li>`).join('')}</ul>
      <p class="row needs3d"><button class="btn" type="button" data-clean="${s.room}">Clean this room</button></p></div>
  </section>`).join('');
$('cells').innerHTML = [...ROOMS].sort((a, b) => b.floor - a.floor || a.col - b.col).map((r) =>
  `<button type="button" data-go="${r.id}" style="--c:${COLORS[r.id]}"><i></i>${ICONS[r.id]}</button>`).join('');
if (touch) $('hint').textContent = 'Swipe sideways on the house to clean it, or scroll down to step inside.';

const radios = (name, list, on) => list.map((v, i) => `<label><input type="radio" name="${name}" value="${v}" id="${name}${i}"${i === on ? ' checked' : ''}><span>${v}</span></label>`).join('');
$('chips').innerHTML = radios('service', SERVICES.map((s) => s.title), 0);
$('often').innerHTML = radios('often', OFTEN, 1);
const form = $('form'), count = { beds: 3, baths: 2 };
function compose() {
  const f = new FormData(form), name = f.get('name').trim(), when = f.get('when').trim(), n = (k, w) => `${k} ${w}${k === 1 ? '' : 's'}`;
  const service = f.get('service'), freq = f.get('often');
  const place = service.startsWith('Office') ? '' : ` for ${n(count.beds, 'bedroom')} and ${n(count.baths, 'bathroom')}`;
  const text = `Hi${name ? `, this is ${name}` : ''}! I’d like an estimate: ${service.toLowerCase()}${place}, ${freq.toLowerCase()}.${$('pets').checked ? ' I have pets.' : ''}${when ? ` Best time: ${when}.` : ''}`;
  $('msg').textContent = text;
  $('sms').href = `sms:${PHONE}?&body=${encodeURIComponent(text)}`;
}
form.addEventListener('input', compose);
form.addEventListener('submit', (e) => { e.preventDefault(); $('sms').click(); });
form.addEventListener('click', (e) => {
  const b = e.target.closest('[data-step]'); if (!b) return;
  const k = b.dataset.step; count[k] = clamp(count[k] + +b.dataset.by, k === 'beds' ? 0 : 1, 9); $(k).textContent = count[k]; compose();
});
$('copy').addEventListener('click', async () => {
  let ok = true;
  try { await navigator.clipboard.writeText($('msg').textContent); }
  catch { const r = document.createRange(); r.selectNodeContents($('msg')); const s = getSelection(); s.removeAllRanges(); s.addRange(r); ok = document.execCommand('copy'); if (ok) s.removeAllRanges(); }
  $('copy').textContent = ok ? 'Copied' : 'Message selected, copy it now';
  setTimeout(() => ($('copy').textContent = 'Copy message'), 2200);
});
compose();

/* ---------- 3D ---------- */
function start3D() {
  const canvas = $('stage'), debug = location.search.includes('debug');
  const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, alpha: true, powerPreference: 'high-performance' });
  renderer.toneMapping = THREE.NeutralToneMapping; renderer.toneMappingExposure = 1.05;
  renderer.shadowMap.enabled = true; renderer.shadowMap.type = THREE.PCFShadowMap; renderer.shadowMap.autoUpdate = false;
  let dpr = Math.min(devicePixelRatio, touch ? 1.6 : 1.8);
  const scene = new THREE.Scene(), camera = new THREE.PerspectiveCamera(32, 1, 0.5, 90);
  scene.environment = new THREE.PMREMGenerator(renderer).fromScene(new RoomEnvironment(), 0.04).texture; scene.environmentIntensity = 0.5;
  scene.add(new THREE.HemisphereLight('#ffffff', '#ffe6b0', 0.9));
  const sun = new THREE.DirectionalLight('#fff3dc', 2.5); sun.position.set(-7, 10, 17); sun.target.position.set(0, 3, 0);
  sun.castShadow = true; sun.shadow.mapSize.setScalar(touch ? 2048 : 4096); sun.shadow.bias = -0.0004; sun.shadow.normalBias = 0.03; sun.shadow.radius = 4;
  Object.assign(sun.shadow.camera, { left: -11, right: 11, top: 9, bottom: -9, near: 1, far: 42 });
  scene.add(sun, sun.target);

  soil();
  const house = buildHouse(scene);

  /* sponge */
  const sponge = new THREE.Group(), smat = (c) => new THREE.MeshStandardMaterial({ color: c, roughness: 0.95 });
  const part = (h, c, z) => { const m = new THREE.Mesh(new RoundedBoxGeometry(0.62, 0.42, h, 4, 0.06), smat(c)); m.position.z = z; m.castShadow = false; sponge.add(m); };
  part(0.1, C.teal, 0.05); part(0.24, C.pink, 0.2); scene.add(sponge);
  const spTo = { p: new THREE.Vector3(2.4, 3, 3.6), q: new THREE.Quaternion(), s: 1 };
  sponge.position.copy(spTo.p);

  /* bubbles and sparkles share one simple particle pool each */
  const dummy = new THREE.Object3D();
  function pool(n, geometry, material, step) {
    const m = new THREE.InstancedMesh(geometry, material, n), a = Array.from({ length: n }, () => ({ life: 0 })); let next = 0;
    m.frustumCulled = false; m.count = n; scene.add(m);
    return {
      add(p, o) { Object.assign(a[next], { x: p.x, y: p.y, z: p.z, life: 1, ...o }); next = (next + 1) % n; },
      run(dt, t) { a.forEach((b, i) => { if (b.life > 0) { b.life -= dt / b.span; step(b, dt, t, i); } dummy.scale.setScalar(b.life > 0 ? b.now : 0); if (b.life > 0) dummy.position.set(b.x, b.y, b.z); dummy.updateMatrix(); m.setMatrixAt(i, dummy.matrix); }); m.instanceMatrix.needsUpdate = true; },
    };
  }
  const bubbles = pool(70, new THREE.SphereGeometry(1, 16, 12), new THREE.MeshPhysicalMaterial({ color: '#dff0ff', roughness: 0, transparent: true, opacity: 0.42, iridescence: 1, iridescenceIOR: 1.6, envMapIntensity: 2.4, depthWrite: false }),
    (b, dt, t, i) => { b.y += dt * b.up; b.x += Math.sin(t * 2 + i) * dt * 0.18; b.z += dt * 0.25; b.now = b.size * Math.min(1, (1 - b.life) * 8) * (b.life < 0.06 ? 1.35 : 1); dummy.rotation.set(0, 0, 0); });
  const star = new THREE.Shape(); for (let i = 0; i < 8; i++) { const r = i % 2 ? 0.2 : 1, a = (i * Math.PI) / 4; star[i ? 'lineTo' : 'moveTo'](Math.cos(a) * r, Math.sin(a) * r); }
  const sparks = pool(60, new THREE.ShapeGeometry(star), new THREE.MeshBasicMaterial({ color: '#ffffff', side: THREE.DoubleSide, toneMapped: false }),
    (b, dt) => { b.now = b.size * Math.sin(clamp(b.life < 0.8 ? b.life / 0.8 : 0) * Math.PI); dummy.quaternion.copy(camera.quaternion); });
  const rand = (a, b) => a + Math.random() * (b - a);

  /* progress: sample points a visitor can actually see */
  const ray = new THREE.Raycaster(), dir = new THREE.Vector3();
  scene.updateMatrixWorld(true);
  for (const r of ROOMS) {
    r.points = []; r.clean = 0; r.t = 0; r.done = false; r.state = 'dirty';
    for (let i = 0; i < 18; i++) for (let j = 0; j < 14; j++) {
      ray.set(dir.set(r.at.x + ((i + 0.5) / 18 - 0.5) * (W - 0.3), r.at.y + 0.1 + (j / 13) * (H - 0.4) + 1.2, 5).clone(), new THREE.Vector3(0, -0.24, -1).normalize());
      const h = ray.intersectObjects(house.targets, false)[0]; if (h && r.box.containsPoint(h.point)) r.points.push(h.point.clone());
    }
  }
  const cellsEl = Object.fromEntries([...$('cells').children].map((b) => [b.dataset.go, b]));
  let shown = '';
  function score() {
    let total = 0;
    for (const r of ROOMS) {
      if (r.state !== 'clean') { let n = 0; for (const p of r.points) n += dirtAt(p) < 0.45; r.clean = r.points.length ? n / r.points.length : 1; if (r.state === 'dirty' && r.clean > 0.82) r.state = 'finishing'; }
      total += r.clean;
    }
    const pct = Math.floor((total / ROOMS.length) * 100), key = ROOMS.map((r) => Math.round(r.clean * 50)).join();
    if (key === shown) return; shown = key;
    for (const r of ROOMS) { const b = cellsEl[r.id], v = Math.round(r.clean * 100); b.style.setProperty('--p', r.clean); b.setAttribute('aria-label', `${r.name}, ${v}% clean`); b.title = `${r.name}, ${v}% clean`; }
    $('score').textContent = pct === 100 ? 'Spotless' : `${pct}% clean`;
    root.style.setProperty('--clean', (total / ROOMS.length).toFixed(2));
  }
  function finished(r) {
    r.state = 'clean'; r.clean = 1;
    for (let i = 0; i < 16 && !calm; i++) sparks.add(r.points[Math.floor(Math.random() * r.points.length)].clone().add(new THREE.Vector3(0, 0, 0.2)), { size: rand(0.08, 0.24), span: rand(0.7, 1.5), now: 0 });
    document.querySelectorAll(`[data-clean="${r.id}"]`).forEach((b) => { b.textContent = 'All clean'; b.disabled = true; });
    if (ROOMS.every((x) => x.state === 'clean')) { $('cleanAll').textContent = 'Make a mess again'; finale = true; }
  }

  /* wiping */
  const ndc = new THREE.Vector2(); let last = null, finale = false;
  const zAxis = new THREE.Vector3(0, 0, 1), nrm = new THREE.Vector3();
  function scrub(point, normal, radius) {
    spTo.p.copy(point).addScaledVector(normal, 0.03); spTo.q.setFromUnitVectors(zAxis, normal); spTo.s = 1;
    const gap = last ? last.distanceTo(point) : 0, steps = last && gap < 2.2 ? Math.max(1, Math.ceil(gap / (radius * 0.5))) : 1, from = last ? last.clone() : point, wasDirty = dirtAt(point) > 0.4;
    for (let i = 1; i <= steps; i++) wipe(steps > 1 ? from.clone().lerp(point, i / steps) : point, radius);
    if (wasDirty && !calm) for (let i = 0; i < 2; i++) bubbles.add(point.clone().addScaledVector(normal, 0.15).add(new THREE.Vector3(rand(-0.3, 0.3), rand(-0.1, 0.2), rand(0, 0.2))), { size: rand(0.03, 0.12), span: rand(1, 2.6), up: rand(0.25, 0.8), now: 0 });
    last = point.clone();
  }
  let hop = 0;
  function aim(x, y) {
    ndc.set((x / innerWidth) * 2 - 1, -(y / view.h) * 2 + 1); ray.setFromCamera(ndc, camera);
    const h = ray.intersectObjects(house.targets, false)[0];
    if (!h) { last = null; ray.ray.at(camera.position.distanceTo(look) - 2, spTo.p); spTo.q.copy(camera.quaternion); return; }
    if (h.object.parent.userData.cat && hop <= 0 && !calm) hop = 1;
    nrm.copy(h.face.normal).transformDirection(h.object.matrixWorld);
    scrub(h.point, nrm, 0.52);
  }
  let pending = null, userWiped = false;
  let was = null; // browsers can fire a move with no real movement, so wait for a change
  canvas.addEventListener('pointermove', (e) => { const at = [e.clientX, e.clientY]; if (was && String(was) !== String(at)) { userWiped = true; pending = at; } was = at; });
  canvas.addEventListener('pointerdown', (e) => { last = null; userWiped = true; pending = [e.clientX, e.clientY]; });
  for (const n of ['pointerleave', 'pointerup', 'pointercancel']) canvas.addEventListener(n, () => { last = null; });

  /* automatic cleaning, used by the buttons and the closing scene */
  let job = null;
  const queue = [];
  function autoClean(id) { const r = ROOMS.find((x) => x.id === id); if (r.state === 'clean' || queue.includes(r) || job?.r === r) return; if (calm) { rinse(r.box, 255); finished(r); shown = ''; score(); still = true; return; } queue.push(r); }
  function runJob(dt) {
    if (!job) { if (!queue.length) return; job = { r: queue.shift(), t: 0 }; last = null; }
    const { r } = job; job.t += dt / (queue.length ? 1.1 : 2); const t = clamp(job.t), rows = 5;
    const u = t * rows, k = Math.floor(u), f = k % 2 ? 1 - (u - k) : u - k;
    if (r.state === 'dirty') {
      ray.set(new THREE.Vector3(r.at.x + (f - 0.5) * (W - 0.4), r.at.y + H + 0.9 - t * (H - 0.2), 5), nrm.set(0, -0.24, -1).normalize().clone());
      const h = ray.intersectObjects(house.targets, false).find((x) => r.box.containsPoint(x.point));
      if (h) { const n = h.face.normal.clone().transformDirection(h.object.matrixWorld); if (last && last.distanceTo(h.point) > 2.2) last = null; scrub(h.point, n, 0.62); }
    }
    if (t >= 1 || r.state !== 'dirty') { if (r.state === 'dirty') r.state = 'finishing'; job = null; last = null; }
  }
  document.addEventListener('click', (e) => {
    const c = e.target.closest('[data-clean]'), g = e.target.closest('[data-go]');
    if (c) { autoClean(c.dataset.clean); if (!c.disabled) c.textContent = 'Cleaning…'; }
    if (g) $(SERVICES.find((s) => s.room === g.dataset.go).id).scrollIntoView();
  });
  $('cleanAll').addEventListener('click', () => {
    if (ROOMS.every((r) => r.state === 'clean')) {
      soil(); finale = false; shown = '';
      for (const r of ROOMS) { r.state = 'dirty'; r.clean = 0; }
      document.querySelectorAll('[data-clean]').forEach((b) => { b.textContent = 'Clean this room'; b.disabled = false; });
      $('cleanAll').textContent = 'Clean the whole house';
    } else for (const id of ['bathroom', 'bedroom', 'empty', 'office', 'living', 'kitchen']) autoClean(id);
  });

  /* camera path: one view per section, blended by scroll */
  const view = { w: 1, h: 1 }, look = new THREE.Vector3(), slopeV = Math.tan((16 * Math.PI) / 180);
  let stops = [];
  function layout() {
    view.w = innerWidth; view.h = canvas.clientHeight;
    renderer.setPixelRatio(dpr); renderer.setSize(view.w, view.h, false); camera.aspect = view.w / view.h;
    const tall = view.w <= 760;
    const make = (el, at, dist, side, width, sx, sy, up) => {
      const d = Math.max(dist, width / 2 / (slopeV * camera.aspect * (tall ? 0.94 : 0.58)));
      const dirV = new THREE.Vector3(side, up, 1).normalize().multiplyScalar(d);
      const top = el.offsetTop + (el.offsetParent && el.offsetParent !== document.body ? el.offsetParent.offsetTop : 0);
      return { y: top + (el.offsetHeight - innerHeight) / 2, look: at, pos: at.clone().add(dirV), sx, sy, el };
    };
    stops = [...document.querySelectorAll('[data-stop]')].map((el) => {
      const id = el.dataset.stop;
      if (id === 'hero') return { ...make(el, new THREE.Vector3(0, 3.7, 0), 25, 0.2, 16.4, tall ? 0 : 0.205, tall ? 0.21 : 0.06, 0.13), y: 0 };
      if (id === 'quote') { const m = make(el, new THREE.Vector3(0, 3.7, 0), 25, -0.2, tall ? 15.6 : 19.5, tall ? 0 : -0.235, tall ? 0.24 : 0, 0.15); if (tall) m.y = el.offsetTop; return m; }
      const s = SERVICES.find((x) => x.id === id), r = ROOMS.find((x) => x.id === s.room), [x, y, z, d, side] = s.look;
      const v = make(el, new THREE.Vector3(r.at.x + x, r.at.y + y, z), d, side / d, d < 5.5 ? 2.7 : 4.3, tall ? 0 : 0.17, tall ? 0.2 : 0, 0.12);
      if (tall) v.y += (el.offsetHeight - innerHeight) / 2; // on phones the panel sits at the bottom of its section
      return v;
    });
    still = true;
  }
  const pos = new THREE.Vector3(), shift = { x: 0, y: 0 }; let current = '', visible = true, still = true, first = true;
  function moveCamera(dt) {
    const y = scrollY; let i = 0; while (i < stops.length - 2 && y > stops[i + 1].y) i++;
    const a = stops[i], b = stops[i + 1], t = ease(clamp((clamp((y - a.y) / (b.y - a.y)) - 0.18) / 0.64)), k = first || calm ? 1 : 1 - Math.exp(-dt * 6); first = false;
    const p = a.pos.clone().lerp(b.pos, t); p.z += Math.sin(t * Math.PI) * 2.2;
    pos.lerp(p, k); look.lerp(a.look.clone().lerp(b.look, t), k);
    shift.x += (a.sx + (b.sx - a.sx) * t - shift.x) * k; shift.y += (a.sy + (b.sy - a.sy) * t - shift.y) * k;
    camera.position.copy(pos); camera.lookAt(look); camera.setViewOffset(view.w, view.h, -shift.x * view.w, shift.y * view.h, view.w, view.h); camera.updateMatrixWorld();
    const near = t < 0.5 ? a : b;
    if (near.el.id !== current) {
      current = near.el.id; const s = SERVICES.find((x) => x.id === current);
      for (const [id, el] of Object.entries(cellsEl)) el.setAttribute('aria-current', String(s?.room === id));
      if (current === 'quote') for (const r of ROOMS) autoClean(r.id);
    }
  }

  /* loop */
  const solid = document.querySelector('.solid'), qa = new THREE.Quaternion(), va = new THREE.Vector3();
  let prev = performance.now(), slow = 0, frames = 0, scoreIn = 0, demo = calm ? 9 : -0.9;
  function frame(now) {
    const raw = (now - prev) / 1000, dt = Math.min(raw, debug ? 0.3 : 0.05), t = now / 1000; prev = now;
    const b = solid.getBoundingClientRect(), q = $('quote').getBoundingClientRect();
    visible = !(b.top <= 0 && b.bottom >= innerHeight) && q.bottom > 0;
    $('plan').classList.toggle('off', b.top < innerHeight * 0.75);
    if (!visible) return;
    moveCamera(dt);
    // On load the sponge makes one pass by itself, to show what it does.
    if (demo < 1 && !userWiped && scrollY < 40) { demo += dt / 1.7; if (demo > 0 && demo < 1) { ray.set(new THREE.Vector3(-5.2 + demo * 10.4, 5.3 + Math.sin(demo * 9) * 0.55, 6), new THREE.Vector3(0, -0.1, -1).normalize()); const h = ray.intersectObjects(house.targets, false)[0]; if (h) scrub(h.point, nrm.copy(h.face.normal).transformDirection(h.object.matrixWorld), 0.55); } if (demo >= 1) last = null; }
    if (job || queue.length) { pending = null; runJob(dt); } else if (pending) { aim(...pending); pending = null; }
    const k = 1 - Math.exp(-dt * 22);
    sponge.position.lerp(spTo.p, k); sponge.quaternion.slerp(spTo.q, k);
    const wantS = scrollY > 40 && touch && !job ? 0 : 1; sponge.scale.setScalar(sponge.scale.x + (wantS - sponge.scale.x) * k);
    dryFoam(dt);
    if ((scoreIn -= dt) < 0) { scoreIn = 0.15; score(); }
    for (const r of ROOMS) {
      if (r.state === 'finishing') { r.clean = Math.max(r.clean, 0.9); if (rinse(r.box, Math.ceil(dt * 420))) finished(r); }
      const to = r.state === 'clean' ? 1 : 0; if (r.t !== to) { r.t = calm ? to : clamp(r.t + Math.sign(to - r.t) * dt * 1.5); still = true; }
    }
    if (still) {
      for (const o of house.tidy) { const e = ease(roomT(o.room)); o.o.position.lerpVectors(o.from.p, o.to.p, e); o.o.position.y += Math.sin(e * Math.PI) * 0.35; o.o.quaternion.copy(qa.slerpQuaternions(o.from.q, o.to.q, e)); }
      for (const c of house.clutter) { const e = ease(roomT(c.room)); c.o.scale.copy(va.copy(c.scale).multiplyScalar(Math.max(0.0001, 1 - e))); c.o.visible = e < 0.99; }
      renderer.shadowMap.needsUpdate = true; still = false;
    }
    if (finale) finale = !rinse(everywhere, Math.ceil(dt * 300));
    for (const f of house.fans) { f.v += ((roomT(f.room) === 1 && !calm ? 3.2 : 0) - f.v) * dt; f.o.rotation.y += f.v * dt; }
    if (!calm) house.tail.rotation.set(0, Math.sin(t * 1.7) * 0.45, Math.sin(t * 1.1) * 0.1);
    if (hop > 0) { hop -= dt * 2.2; house.cat.position.y = 0.68 + Math.sin(clamp(hop) * Math.PI) * 0.45; }
    bubbles.run(dt, t); sparks.run(dt, t);
    renderer.render(scene, camera);
    // Drop resolution, then shadows, on devices that can't keep up.
    if (raw < 0.4) { slow = slow * 0.95 + raw * 0.05; if (++frames > 70 && slow > 0.03) { frames = 0; if (dpr > 1) { dpr = Math.max(1, dpr - 0.4); layout(); } else if (sun.castShadow && slow > 0.045) sun.castShadow = false; } }
  }
  const roomT = (id) => ROOMS.find((r) => r.id === id).t;

  addEventListener('resize', layout); new ResizeObserver(layout).observe(document.body); document.fonts?.ready.then(layout);
  layout(); score(); renderer.setAnimationLoop(frame);
  canvas.addEventListener('webglcontextlost', () => { renderer.setAnimationLoop(null); root.classList.add('no3d'); });
  if (debug) window.__app = { ROOMS, autoClean, renderer, get slow() { return slow; } };
}
try { start3D(); } catch (e) { console.error(e); root.classList.add('no3d'); }

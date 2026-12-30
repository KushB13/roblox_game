// Plays the built game from start to finish and checks the rules. Run `npm run build` first.
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { open } from './lib.mjs';
const part = process.argv[2]; // "rules" or "run"; with neither, both halves run side by side
if (!part) { const codes = await Promise.all(['rules', 'run'].map((n) => new Promise((r) => spawn(process.execPath, [fileURLToPath(import.meta.url), n], { stdio: 'inherit' }).on('exit', r)))); process.exit(codes.some(Boolean) ? 1 : 0); }
let bad = 0, n = 0; const ok = (c, m) => { n++; if (!c) { bad++; console.log(`  FAIL ${m}`); } else if (process.env.V) console.log(`  ok   ${m}`); };
const { browser, page, errors } = await open({ w: 844, h: 390 });
await page.evaluate(() => {
  window.dojo = () => { AW.save.seenHelp = true; AW.startDojo(); go(0.5); };
  /** A plain but attentive player: parries gold, dashes red, keeps mid range, casts whatever is ready. `skill` is how often it reacts. */
  window.bot = (max, skill = 0.75) => { let t = 0, seen = null, will = false, lag = 0; const p = AW.player, d = 1 / 60; const real = AW.input.read.bind(AW.input), mv = { x: 0, y: 0 }; AW.input.read = () => mv; const stage = AW.stage, deaths = [];
    while (t < max && !p.dead && AW.boss && !AW.boss.dead) { const b = AW.boss, key = b.goldT > 0 ? 'g' : b.redT > 0 ? 'r' : ''; if (key !== seen) { seen = key; will = Math.random() < skill; } const dist = Math.hypot(p.pos.x - b.pos.x, p.pos.z - b.pos.z), at = Math.atan2(b.pos.x - p.pos.x, b.pos.z - p.pos.z); AW.camYaw = at; mv.y = dist > 7 ? 1 : dist < 3 ? -0.6 : 0; mv.x = Math.sin(t * 0.7) > 0 ? 0.8 : -0.8; lag -= d;
      if (key === 'g' && will && b.goldT < 0.24) { AW.act('parry'); will = false; } else if (key === 'r' && will && b.redT < 0.2) { AW.act('dash'); will = false; } else if (lag <= 0 && !key) { if (AW.finisherReady) AW.act('finisher'); else { const r = [0, 1, 2, 3].find((i) => !(AW.cds()[AW.save.slots[i]] > 0) && p.mana >= AW.SPELL[AW.save.slots[i]].mana); if (r !== undefined) { AW.act('s' + r); lag = 0.45; } else if (dist < 4.5) { AW.act('strike'); lag = 0.2; } else mv.y = 1; } } AW.step(d); t += d; }
    AW.input.read = real; return { stage, t: +t.toFixed(1), hp: Math.round(p.hp), dead: p.dead, boss: Math.round(AW.boss?.hp ?? 0), parries: AW.stats?.parries, combos: AW.stats?.combos }; };
});
const ev = (f, a) => page.evaluate(f, a);

if (part === 'rules') {
console.log('Spells'); await ev(() => dojo());
for (const id of await ev(() => AW.SPELLS.map((s) => s.id))) {
  const r = await ev((id) => { const b = AW.boss, p = AW.player; dojo(); AW.player.pos.set(0, 0, 5); go(0.2); AW.stats.dealt = 0; let cast; try { cast = AW.castSpell(id); go(4.5); } catch (e) { return { err: e.stack.slice(0, 300) }; } return { cast, dealt: AW.stats.dealt, hp: AW.player.hp, y: AW.player.pos.y, nan: Number.isNaN(AW.player.pos.x) }; }, id);
  ok(!r.err, `${id} runs ${r.err ?? ''}`); ok(r.cast, `${id} casts`); ok(!r.nan, `${id} keeps the player valid`); if (process.env.V) console.log(`       ${id}: ${Math.round(r.dealt)} damage`);
  const role = { buckler: 0, mirrors: 0, blink: 0, dome: 0, counter: 0, skystep: 0, rewind: 0, chrono: 0, vortex: 0 }; if (!(id in role)) ok(r.dealt > 0, `${id} hurts the target`);
}
console.log('Combos'); for (const [a, b, name] of [['chains', 'beam', 'Astral Shatter'], ['vortex', 'starfall', 'Meteor Singularity'], ['chrono', 'saws', 'Time Shredder']]) { const r = await ev(([a, b]) => { dojo(); AW.player.pos.set(0, 0, 4); document.getElementById('banner').replaceChildren(); let seen = ''; AW.castSpell(a); go(1); AW.castSpell(b); for (let i = 0; i < 240; i++) { AW.step(1 / 60); seen ||= document.getElementById('banner').textContent; } return seen; }, [a, b]); ok(r === name, `${a} then ${b} gives "${name}" (saw "${r}")`); }

console.log('Dojo'); ok(await ev(() => { dojo(); AW.player.mana = 100; for (let i = 0; i < 30; i++) { AW.castSpell('nova'); go(0.3); } return AW.player.mana > 50 && AW.boss.hp > 0; }), 'mana refills and the dummy cannot die');
ok(await ev(() => { dojo(); document.getElementById('dfire').click(); let k = 0; for (let i = 0; i < 600; i++) { AW.step(1 / 60); k = Math.max(k, AW.shots.length); } return k > 0 && AW.player.hp > 0; }), 'the dummy fires when switched on');

console.log('Time'); ok(await ev(() => { dojo(); const t = AW.time; AW.act('book'); go(1); const d = AW.time - t; AW.act('book'); return Math.abs(d - 0.1) < 0.03; }), 'the spell book slows time to 10%');
ok(await ev(() => { dojo(); AW.act('pause'); const t = AW.time; go(1); const d = AW.time - t; AW.act('pause'); return d === 0; }), 'pause stops time');

console.log('Parry and dodge'); const pd = await ev(() => { AW.startRun(); go(2.7); let parry = 0, dodge = 0; const p = AW.player, b = AW.boss; const pw = p.parryWin, dg = p.perfectDodge.bind(p); p.parryWin = (f) => { parry++; pw(f); }; p.perfectDodge = (...a) => { dodge++; dg(...a); }; for (let i = 0; i < 60 * 40 && !(parry && dodge); i++) { p.hp = 100; b.hp = b.maxHp; if (b.goldT > 0 && b.goldT < 0.2 && !parry) AW.act('parry'); if (b.redT > 0 && b.redT < 0.16) AW.act('dash'); AW.step(1 / 60); } p.parryWin = pw; p.perfectDodge = dg; return { parry, dodge }; }); ok(pd.parry > 0, 'a timed parry works'); ok(pd.dodge > 0, 'a last-moment dash is a perfect dodge');

console.log('Finisher'); const fin = await ev(() => { dojo(); AW.style.v = 1e4; AW.style.update(0.016); AW.style.v = 1e4; go(0.1); const ready = AW.finisherReady, s = AW.real; AW.stats.dealt = 0; AW.act('finisher'); const on = !!AW.cine; while (AW.cine) AW.step(1 / 60); return { ready, on, t: AW.real - s, d: AW.stats.dealt }; }); ok(fin.on && Math.abs(fin.t - 2.5) < 0.1 && fin.d > 300, `finisher: ${JSON.stringify(fin)}`);

} else {
console.log('Gauntlet'); await ev(() => { AW.save.shards = 0; AW.startRun(); });
for (let i = 0; i < 5; i++) { const r = await ev(() => { go(2.6); const phases = new Set(); const p = AW.player, h = p.hurt?.bind(p); let out; for (let k = 0; k < 60; k++) { if (AW.player.hp < 45) AW.player.hp = 60; out = bot(5, 0.8); phases.add(AW.boss.phase); if (AW.boss.dead || p.dead) break; } return { ...out, name: AW.boss.name, dead: AW.boss.dead, phases: [...phases], pd: p.dead }; }); ok(r.dead && !r.pd, `${r.name} can be beaten: ${JSON.stringify(r)}`); ok(r.phases.length >= 2, `${r.name} changes phase`);
  if (i < 4) { const c = await ev(() => { go(4); return document.querySelectorAll('.cards button').length; }); ok(c === 3, 'three relics are offered'); await page.waitForTimeout(400); await page.click('#relic0'); ok(await ev(() => Object.keys(AW.player.relics).length) === i + 1, 'the relic is kept'); } }
const end = await ev(() => { go(4); return { t: document.querySelector('#screen h2')?.textContent, s: AW.save.shards, st: JSON.parse(localStorage.getItem('astral-warden-save-1')).shards }; }); ok(end.t === 'The sky is closed' && end.s >= 430 && end.st === end.s, `results and saved shards: ${JSON.stringify(end)}`);

console.log('Wardrobe'); await page.click('#rward'); await ev(() => { AW.save.shards = 5000; go(0.2); }); const items = await ev(() => [...document.querySelectorAll('.items button')].map((b) => b.id)); ok(items.length === 5, 'five capes'); for (const id of items) { await page.click(`#${id}`); if (await page.isEnabled('#wbuy')) await page.click('#wbuy'); await ev(() => go(0.3)); } await page.click('#tthemes'); const th = await ev(() => [...document.querySelectorAll('.items button')].map((b) => b.id)); ok(th.length === 5, 'five spell colours'); for (const id of th) { await page.click(`#${id}`); if (await page.isEnabled('#wbuy')) await page.click('#wbuy'); await ev(() => go(0.3)); }
const wd = await ev(() => { const s = JSON.parse(localStorage.getItem('astral-warden-save-1')); return [s.capes.length, s.themes.length, s.shards < 5000, getComputedStyle(document.documentElement).getPropertyValue('--main')]; }); ok(wd[0] === 5 && wd[1] === 5 && wd[2], `all ten can be bought and are saved: ${wd}`); await page.click('#wback'); ok(await page.isVisible('#mstart'), 'back to the menu');

console.log('Losing'); const lose = await ev(() => { AW.startRun(); go(3); AW.player.hit(9999, { pos: AW.boss.pos }); go(4); return document.querySelector('#screen h2')?.textContent; }); ok(/^Felled by/.test(lose ?? ''), `defeat screen (saw "${lose}")`);
}
const errs = [...new Set(errors)].filter((e) => !/parallel_shader/.test(e)); ok(!errs.length, `no console errors: ${errs.slice(0, 5).join('\n')}`);
await browser.close(); console.log(bad ? `${part}: ${bad} of ${n} checks failed` : `${part}: all ${n} checks passed`); process.exit(bad ? 1 : 0);

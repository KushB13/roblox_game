// Everything drawn over the 3D view: combat display, spell book, relic draft, menus, wardrobe and results.
import * as THREE from 'three';
import { G, clamp, shuffle } from './core.js';
import { icon, emblem } from './icons.js';
import { SPELLS, SPELL, PAIRS } from './spells.js';
import { RELICS } from './relics.js';
import { THEMES, CAPES, save, store, applyTheme, wipeSave, pal } from './theme.js';
import { style } from './combat.js';

const $ = (s, r = document) => r.querySelector(s);
const RANK_COL = ['#9fb4c8', '#7fd8ff', '#7dffb0', '#ffd56a', '#ff9a3a', '#ff5a7a'];
const BUTTONS = [ // x, y from the bottom-right corner
  { id: 'strike', cls: 'big', x: 56, y: 58, key: 'Click', label: 'Whip strike' }, { id: 'dash', cls: 'mid', x: 138, y: 40, key: 'Space', label: 'Dash' }, { id: 'parry', cls: 'mid', x: 122, y: 110, key: 'F', label: 'Parry' },
  { id: 's0', cls: 'spell', x: 202, y: 36, key: '1' }, { id: 's1', cls: 'spell', x: 191, y: 101, key: '2' }, { id: 's2', cls: 'spell', x: 158, y: 160, key: '3' }, { id: 's3', cls: 'spell', x: 96, y: 178, key: '4' }, { id: 'book', cls: '', x: 36, y: 148, key: 'B', label: 'Spell book' }, { id: 'finisher', cls: 'fin', x: 44, y: 222, key: 'R', label: 'Finisher' },
];

export class UI {
  constructor(act) {
    this.act = act; this.open = null; this.slot = 0; this.el = {}; const box = $('#act');
    for (const b of BUTTONS) { const e = document.createElement('button'); e.className = `ab ${b.cls}`; e.style.setProperty('--x', b.x); e.style.setProperty('--y', b.y); e.innerHTML = `${icon(b.id)}<u></u><em></em><kbd>${b.key}</kbd>`; e.setAttribute('aria-label', b.label ?? 'Spell'); const dn = (ev) => { ev.preventDefault(); e.classList.add('dn'); this.act(b.id); }, up = () => e.classList.remove('dn'); e.addEventListener('pointerdown', dn); e.addEventListener('pointerup', up); e.addEventListener('pointercancel', up); e.addEventListener('pointerleave', up); e.addEventListener('keydown', (k) => { if (k.code === 'Enter') this.act(b.id); }); box.append(e); this.el[b.id] = e; }
    this.el.finisher.hidden = true; $('#bpause').innerHTML = icon('pause'); $('#bpause').onclick = () => this.act('pause');
    this.nums = Array.from({ length: 26 }, () => { const b = document.createElement('b'); b.style.opacity = 0; $('#nums').append(b); return { b, t: 9, p: new THREE.Vector3(), v: 0, x: 0 }; }); this.ni = 0; this.ghost = 1; this.last = {};
    $('#dfire').onclick = (e) => { const on = e.currentTarget.getAttribute('aria-checked') !== 'true'; e.currentTarget.setAttribute('aria-checked', on); if (G.boss) { G.boss.fire = on; G.boss.script = null; } G.audio.play('ui'); }; $('#dexit').onclick = () => this.act('menu'); this.refreshSlots();
  }

  // ---------- combat display ----------
  refreshSlots() { save.slots.forEach((id, i) => { const s = SPELL[id], e = this.el[`s${i}`]; e.style.setProperty('--c', `var(--${s.role})`); e.querySelector('svg').outerHTML = icon(id); e.setAttribute('aria-label', s.name); }); }
  refreshRelics() { $('#relics').innerHTML = RELICS.filter((r) => G.player.relics[r.id]).map((r) => `<span title="${r.name}">${emblem(r.sides)}</span>`).join(''); }
  set(k, v, fn) { if (this.last[k] !== v) { this.last[k] = v; fn(v); } }
  showHud(on) { $('#hud').hidden = !on; }
  bossBar(b) { $('#bname').textContent = b?.name ?? ''; $('#boss').style.visibility = b ? '' : 'hidden'; $('#notches').innerHTML = (b?.phases ?? []).map((p) => `<b style="left:${p * 100}%"></b>`).join(''); this.ghost = 1; document.body.classList.remove('phase2'); $('#dojobar').hidden = G.mode !== 'dojo'; if (G.mode === 'dojo') $('#dfire').setAttribute('aria-checked', 'false'); }
  frame(dt, cds) {
    const p = G.player, b = G.boss; this.set('hp', Math.ceil(p.hp) + '/' + p.maxHp, (v) => { $('.hp i').style.transform = `scaleX(${p.hp / p.maxHp})`; $('.hp b').textContent = Math.ceil(p.hp); }); this.set('mp', Math.round(p.mana), () => { $('.mp i').style.transform = `scaleX(${p.mana / p.maxMana})`; });
    if (b) { const k = clamp(b.hp / b.maxHp); this.ghost += (k - this.ghost) * Math.min(1, dt * 2.5); this.set('bh', k.toFixed(3), () => { $('#boss .bar i').style.transform = `scaleX(${k})`; }); $('#boss .bar s').style.transform = `scaleX(${Math.max(k, this.ghost)})`; this.set('bs', b.stunT > 0 ? 'Stunned' : b.wards > 0 ? 'Shielded' : b.inv > 0 ? 'Changing' : b.phase > 1 ? `Phase ${b.phase}` : '', (v) => { $('#bstate').textContent = v; }); this.set('ph', b.phase > 1, (v) => document.body.classList.toggle('phase2', v)); }
    this.set('rk', style.name, (v) => { const e = $('#rank b'); e.textContent = v; e.style.color = RANK_COL[style.rank]; }); this.set('rf', style.fill.toFixed(2), (v) => { $('#rank .meter i').style.transform = `scaleX(${v})`; });
    save.slots.forEach((id, i) => { const e = this.el[`s${i}`], c = cds[id] ?? 0, s = SPELL[id]; this.set(`c${i}`, c > 0 ? c.toFixed(1) : '', (v) => { if (!v && this.last[`w${i}`]) { e.classList.remove('ready'); void e.offsetWidth; e.classList.add('ready'); } this.last[`w${i}`] = !!v; e.classList.toggle('cool', !!v); e.style.setProperty('--k', `${(c / (G.cdMax?.[id] || s.cd)) * 100}%`); e.querySelector('em').textContent = c > 0 ? (c < 1 ? c.toFixed(1) : Math.ceil(c)) : ''; }); this.set(`d${i}`, p.mana < s.mana, (v) => e.classList.toggle('dry', v)); });
    this.set('dash', p.charges > 0, (v) => { this.el.dash.classList.toggle('cool', !v); }); this.set('pin', !!(b && b.goldT > 0 && !b.busy), (v) => this.el.parry.classList.toggle('pinch', v)); this.set('dng', !!(b && b.redT > 0 && !b.busy), (v) => this.el.dash.classList.toggle('danger', v)); this.set('fin', !!G.finisherReady, (v) => { this.el.finisher.hidden = !v; if (v) G.audio.play('rank', null, 5); });
    if (G.mode === 'dojo' && b) { this.dpsT = (this.dpsT ?? 0) + dt; if (this.dpsT > 0.5) { const v = (b.dps ?? 0) / this.dpsT; b.dps = 0; this.dpsT = 0; this.dps = (this.dps ?? 0) * 0.65 + v * 0.35; $('#ddps').textContent = `${Math.round(this.dps)} per second`; } }
    const w = innerWidth / 2, h = innerHeight / 2; for (const n of this.nums) { if (n.t > 0.9) { if (n.on) { n.on = false; n.b.style.opacity = 0; } continue; } n.t += dt; n.p.y += dt * 1.5 * (1 - n.t); _v.copy(n.p).project(G.camera); const k = n.t / 0.9, s = n.t < 0.1 ? 1.7 - n.t * 7 : 1; n.b.style.opacity = _v.z > 1 ? 0 : k > 0.6 ? (1 - k) / 0.4 : 1; n.b.style.transform = `translate(${(_v.x * w + w + n.x).toFixed(1)}px,${(-_v.y * h + h).toFixed(1)}px) translate(-50%,-50%) scale(${s.toFixed(2)})`; }
  }
  damage(pos, v, kind) { const n = this.nums[this.ni]; this.ni = (this.ni + 1) % this.nums.length; n.t = 0; n.on = true; n.p.copy(pos); n.p.y += 0.3; n.x = (Math.random() - 0.5) * 60; n.b.className = kind; n.b.textContent = kind === 'heal' ? `+${v}` : v; }
  pop(text, cls = 'gold') { const e = $('#pops'); e.replaceChildren(); const b = document.createElement('b'); b.className = cls; b.textContent = text; e.append(b); }
  banner(text, cls = '') { const e = $('#banner'); e.replaceChildren(); const d = document.createElement('div'); d.className = cls; d.textContent = text; e.append(d); }
  rankUp() { const e = $('#rank'); e.classList.remove('up'); void e.offsetWidth; e.classList.add('up'); }
  hurt() { $('#hurt').animate([{ opacity: 0.9 }, { opacity: 0 }], { duration: 420 }); }
  whiteout(a) { $('#fade').animate([{ opacity: a }, { opacity: 0 }], { duration: 520, easing: 'ease-out' }); }
  intro(b) { const e = $('#intro'); $('h2', e).textContent = b.name; $('p', e).textContent = b.title; e.classList.add('on'); }
  /** Clears every passing message, so nothing from the last fight hangs over the next screen. */
  wipe() { $('#intro').classList.remove('on'); $('#pops').replaceChildren(); $('#banner').replaceChildren(); for (const n of this.nums) { n.t = 9; n.b.style.opacity = 0; } this.tips(false); }
  tips(on) { const t = G.input.touch, e = $('#tips'); e.hidden = !on; if (on) e.innerHTML = [['parry', 'gold', `Gold flash: ${t ? 'tap Parry' : 'press F'} to stun the boss`], ['dash', 'red', `Red marker: ${t ? 'tap Dash' : 'press Space'} to slip through`], ['book', 'cyan', `${t ? 'Open the Spell Book' : 'Press B'} to swap any of 25 spells`]].map(([i, c, s]) => `<p><span class="${c}">${icon(i)}</span>${s}</p>`).join(''); }

  // ---------- screens ----------
  show(name, html, cls = name) { this.open = name; document.body.classList.add('over'); const s = $('#screen'); s.innerHTML = `<section class="${cls} scrolls">${html}</section>`; s.onclick = (e) => { const b = e.target.closest('[data-do]'); if (b && !b.disabled) { this.click?.(b.dataset.do, b.dataset.v, b); } }; return s.firstElementChild; }
  close() { this.open = null; document.body.classList.remove('over'); $('#screen').innerHTML = ''; this.click = null; }
  menu() {
    const best = save.best.bosses ? `Best run: ${save.best.bosses} of 5 bosses, rank ${save.best.rank}` : 'Five bosses wait on the roof';
    this.show('menu', `<claude-share></claude-share><div><h1>Astral<br>Warden</h1><p class="lead">Five things have come through the sky above the city. You have one roof, a whip of light and 25 spells.</p></div>
      <nav class="glass"><button class="btn go" id="mstart" data-do="start">Start Boss Gauntlet</button><button class="btn" id="mdojo" data-do="dojo">Training Dojo</button><button class="btn" id="mward" data-do="wardrobe">Sanctum Wardrobe</button><div class="foot"><span>${best}</span><span class="shards">${icon('shard')}${save.shards}</span><button id="mset" data-do="settings" aria-label="Settings">${icon('gear')}</button></div></nav>`);
    this.click = (d) => { G.audio.play('ui'); if (d === 'settings') this.settings(() => this.menu()); else this.act(d); };
  }
  book() {
    const draw = () => { const pick = SPELL[this.pick ?? save.slots[this.slot]]; const top = $('#screen section')?.scrollTop ?? 0;
      const s = this.show('book', `<div class="sheet glass"><header><h2>Spell Book</h2><button class="x" id="bclose" data-do="close" aria-label="Close">${icon('close')}</button></header>
        <div class="slots">${save.slots.map((id, i) => `<button data-do="slot" data-v="${i}" aria-pressed="${i === this.slot}" style="--c:var(--${SPELL[id].role})">${icon(id)}<span>${SPELL[id].name}</span></button>`).join('')}</div>
        <div class="about"><b>${pick.name}</b><span>${pick.cd} s recharge, ${pick.mana} mana</span><p>${pick.note}</p></div>
        <div class="spells">${SPELLS.map((q) => `<button data-do="spell" data-v="${q.id}" class="${save.slots.includes(q.id) ? 'in' : ''} ${pick.id === q.id ? 'sel' : ''}" style="--c:var(--${q.role})">${icon(q.id)}<span>${q.name}</span></button>`).join('')}</div>
        <div class="about" style="margin-bottom:8px"><b>Combo reactions</b><p>Land both spells within 3 seconds. Tap one to equip the pair.</p></div>
        <div class="combos">${PAIRS.map((c) => `<button data-do="pair" data-v="${c.id}"><span style="color:var(--${SPELL[c.a].role})">${icon(c.a)}</span><i>and</i><span style="color:var(--${SPELL[c.b].role})">${icon(c.b)}</span><b>${c.name}</b></button>`).join('')}</div></div>`); s.style.animation = this.drawn ? 'none' : ''; this.drawn = true; s.scrollTop = top; };
    this.drawn = false; this.pick = null; draw();
    this.click = (d, v) => { if (d === 'close') { this.act('book'); return; } if (d === 'slot') { this.slot = +v; this.pick = null; } if (d === 'spell') { const at = save.slots.indexOf(v); if (at >= 0 && at !== this.slot) save.slots[at] = save.slots[this.slot]; save.slots[this.slot] = v; this.pick = v; } if (d === 'pair') { const c = PAIRS.find((q) => q.id === v), rest = save.slots.filter((q) => q !== c.a && q !== c.b); save.slots = [c.a, c.b, ...rest].slice(0, 4); this.pick = c.a; } G.audio.play('equip'); store(); this.refreshSlots(); draw(); };
  }
  draft(done) {
    const opts = shuffle(RELICS.filter((r) => !G.player.relics[r.id])).slice(0, 3), cols = shuffle(['main', 'cyan', 'violet', 'ember', 'blood']); this.show('draft', `<h2>Take one relic</h2><div class="cards">${opts.map((r, i) => `<button class="glass" id="relic${i}" data-do="take" data-v="${r.id}" style="--c:var(--${cols[i]})">${emblem(r.sides)}<b>${r.name}</b><p>${r.text}</p></button>`).join('')}</div>`); const t0 = performance.now(); this.click = (_, v) => { if (performance.now() - t0 < 350) return; G.audio.play('buy'); this.close(); done(v); };
  }
  pause() { this.show('pause', `<div class="sheet glass"><h2>Paused</h2><div class="stack"><button class="btn go" id="presume" data-do="resume">Resume</button><button class="btn" id="pbook" data-do="spells">Spell Book</button><button class="btn" id="pset" data-do="settings">Settings</button><button class="btn" id="pquit" data-do="menu">${G.mode === 'dojo' ? 'Leave the dojo' : 'Abandon run'}</button></div></div>`, 'panel'); this.click = (d) => { G.audio.play('ui'); if (d === 'resume') this.act('pause'); else if (d === 'spells') { this.close(); this.act('book'); } else if (d === 'settings') this.settings(() => this.pause()); else this.act(d); }; }
  settings(back) {
    const o = save.opt, s = this.show('settings', `<div class="sheet glass"><h2>Settings</h2><div class="set"><label>Effects volume<input id="osound" type="range" min="0" max="1" step="0.05" value="${o.sound}"></label><label>Music volume<input id="omusic" type="range" min="0" max="1" step="0.05" value="${o.music}"></label><label>Camera speed<input id="osens" type="range" min="0.4" max="2" step="0.1" value="${o.sens}"></label><label>Screen shake<input id="oshake" type="range" min="0" max="1" step="0.1" value="${o.shake}"></label><label>Camera follows the boss<input id="oassist" type="checkbox" ${o.assist ? 'checked' : ''}></label><label>Graphics<select id="oquality">${[['auto', 'Automatic'], ['high', 'High'], ['medium', 'Medium'], ['low', 'Low']].map(([v, n]) => `<option value="${v}" ${o.quality === v ? 'selected' : ''}>${n}</option>`).join('')}</select></label></div><div class="stack"><button class="btn go" id="sdone" data-do="back">Done</button></div></div>`, 'panel');
    s.addEventListener('input', (e) => { const k = e.target.id.slice(1); o[k] = e.target.type === 'checkbox' ? e.target.checked : k === 'quality' ? e.target.value : +e.target.value; store(); G.audio.volumes(); if (k === 'quality') G.setQuality(); }); this.click = () => { G.audio.play('ui'); back(); };
  }
  results(r, again, menu) {
    this.show('results', `<div class="sheet glass"><h2>${r.won ? 'The sky is closed' : `Felled by ${r.by}`}</h2><div class="result"><div class="r" style="color:${RANK_COL[r.rank]}">${r.name}</div><p>Bosses beaten<b>${r.bosses} of 5</b></p><p>Time<b>${Math.floor(r.time / 60)}:${String(Math.floor(r.time % 60)).padStart(2, '0')}</b></p><p>Parries<b>${r.parries}</b></p><p>Combo reactions<b>${r.combos}</b></p></div><p class="shards" style="font-size:20px;margin-top:12px">${icon('shard')}${r.shards} Astral Shards earned</p><div class="stack"><button class="btn go" id="ragain" data-do="again">Go again</button><button class="btn" id="rward" data-do="wardrobe">Spend them in the wardrobe</button><button class="btn" id="rmenu" data-do="menu">Main menu</button></div></div>`, 'panel'); this.click = (d) => { G.audio.play('ui'); d === 'again' ? again() : menu(d); };
  }
  wardrobe() {
    let tab = 'capes', cape = save.cape, theme = save.theme; const apply = () => { const o = [save.cape, save.theme]; save.cape = cape; save.theme = theme; applyTheme(theme); G.player.refreshLook(); [save.cape, save.theme] = o; };
    const draw = (first) => { const list = tab === 'capes' ? CAPES : THEMES, own = save[tab], cur = tab === 'capes' ? cape : theme, it = list.find((x) => x.id === cur), has = own.includes(cur), worn = save[tab === 'capes' ? 'cape' : 'theme'] === cur; const y = $('.ward .sheet')?.scrollTop ?? 0;
      const s = this.show('ward', `<div class="sheet glass scrolls"><header><h2>Wardrobe</h2><span class="shards">${icon('shard')}${save.shards}</span><button class="x" id="wback" data-do="back" aria-label="Back">${icon('close')}</button></header><div class="tabs" role="tablist"><button id="tcapes" role="tab" aria-selected="${tab === 'capes'}" data-do="tab" data-v="capes">Capes</button><button id="tthemes" role="tab" aria-selected="${tab === 'themes'}" data-do="tab" data-v="themes">Spell colours</button></div>
        <div class="items">${list.map((x) => `<button id="w-${x.id}" data-do="see" data-v="${x.id}" aria-pressed="${x.id === cur}"><i style="background:${tab === 'capes' ? `linear-gradient(150deg,${x.base} 62%,${x.trim} 64%)` : `conic-gradient(${x.main} 0 34%,${x.violet} 0 56%,${x.cyan} 0 74%,${x.blood} 0 88%,${x.light} 0)`}"></i><span>${x.name}${x.note ? `<small>${x.note}</small>` : ''}</span><em>${own.includes(x.id) ? (save[tab === 'capes' ? 'cape' : 'theme'] === x.id ? 'Worn' : 'Owned') : `<span class="shards">${icon('shard')}${x.cost}</span>`}</em></button>`).join('')}</div>
        <button class="btn go" id="wbuy" data-do="buy" ${worn || (!has && save.shards < it.cost) ? 'disabled' : ''}>${worn ? 'Wearing this' : has ? 'Wear it' : save.shards < it.cost ? `${it.cost - save.shards} more shards needed` : `Unlock for ${it.cost} shards`}</button></div>`); if (!first) s.style.animation = 'none'; $('.ward .sheet').scrollTop = y; }; draw(true);
    this.click = (d, v) => { if (d === 'back') { cape = save.cape; theme = save.theme; apply(); this.refreshSlots(); G.audio.play('ui'); this.act('menu'); return; } if (d === 'tab') tab = v; if (d === 'see') { tab === 'capes' ? (cape = v) : (theme = v); apply(); G.preview?.(tab); } if (d === 'buy') { const list = tab === 'capes' ? CAPES : THEMES, id = tab === 'capes' ? cape : theme, it = list.find((x) => x.id === id); if (!save[tab].includes(id)) { if (save.shards < it.cost) { G.audio.play('no'); return; } save.shards -= it.cost; save[tab].push(id); } save[tab === 'capes' ? 'cape' : 'theme'] = id; store(); apply(); G.audio.play('buy'); G.preview?.(tab); draw(); return; } G.audio.play('ui'); draw(); };
  }
}
const _v = new THREE.Vector3();

// Menus, built with real DOM nodes so player names are only ever text.
import { ITEMS, BLUES, ORANGES, ACCENTS, levelOf, xpFor } from '../shared/catalog.js';
import * as audio from './audio.js';
const h = (tag, p = {}, ...kids) => { const e = document.createElement(tag); for (const k in p) k === 'on' ? (e.onclick = (v) => { audio.wake(); audio.play('ui'); p.on(v); }) : k in e && k !== 'style' && k !== 'list' ? (e[k] = p[k]) : e.setAttribute(k, p[k]); e.append(...kids.flat().filter((x) => x != null && x !== false)); return e; };
const btn = (t, on, sub, cls = '', p = {}) => h('button', { type: 'button', className: 'go ' + cls, on, ...p }, t, sub && h('small', {}, sub));
const SKILLS = [['rookie', 'Rookie'], ['pro', 'Pro'], ['ace', 'Ace']];

export function makeUI(g) {
  const root = document.querySelector('#ui'), toastEl = document.querySelector('#toast'), s = g.save;
  let gar = null, score = null, tt;
  const put = (...n) => { gar = null; score = null; root.replaceChildren(...n); };
  const seg = (opts, val, on) => h('div', { className: 'seg', role: 'group' }, opts.map(([v, t]) => h('button', { type: 'button', className: v === val ? 'on' : '', 'aria-pressed': v === val, on: () => on(v) }, t)));
  const table = (m, me, mvp) => h('table', {}, h('thead', {}, h('tr', {}, ['Player', 'Points', 'Goals', 'Assists', 'Saves', 'Shots'].map((t) => h('th', {}, t)))), h('tbody', {}, [...m.seats.entries()].sort((a, b) => a[1].team - b[1].team || b[1].st.p - a[1].st.p).map(([i, q]) => h('tr', { className: i === me ? 'me' : '', 'data-k': q.team }, h('td', {}, q.name + (q.bot ? ' (bot)' : '') + (q === mvp ? ', best player' : '')), ['p', 'g', 'a', 'v', 's'].map((k) => h('td', {}, String(q.st[k])))))));

  const ui = {
    get garage() { return gar; },
    toast(t) { toastEl.textContent = t; toastEl.classList.add('on'); clearTimeout(tt); tt = setTimeout(() => toastEl.classList.remove('on'), 3600); },
    close() { put(); },
    home() {
      const lv = levelOf(s.xp), a = xpFor(lv), b = xpFor(lv + 1);
      const name = h('input', { id: 'name', maxLength: 14, value: s.name, autocomplete: 'off', spellcheck: false }); name.oninput = () => { s.name = name.value.trim() || 'Player'; g.store(); };
      put(h('div', { className: 'home' }, h('h1', {}, 'Volt', h('br'), 'Derby'),
        btn('Play 2v2', () => g.solo('2v2'), 'You and a bot against two bots', 'main'),
        h('div', { className: 'two' }, btn('Duel 1v1', () => g.solo('1v1'), 'You against one bot'), btn('Free play', () => g.solo('1v1', 'free'), 'Practise with no clock')),
        seg(SKILLS, s.skill, (v) => { s.skill = v; g.store(); ui.home(); }),
        btn('Play online', () => ui.online(), 'Quick match, or a room code for friends'),
        btn('Garage', () => ui.openGarage(), 'Cars, paint, wheels, boosts and goal bursts'),
        h('div', { className: 'two' }, btn('How to play', () => ui.help()), btn('Settings', () => ui.settings())),
      h('div', { className: 'who' }, h('label', { htmlFor: 'name' }, 'Your name'), name, h('p', { style: 'margin-top:10px' }, `Level ${lv}`), h('div', { className: 'bar' }, h('i', { style: `width:${(s.xp - a) / (b - a) * 100}%` })), h('p', { style: 'margin-top:8px;font-weight:500;font-size:15px' }, `${s.stats.won} won of ${s.stats.played}. ${s.stats.goals} goals, ${s.stats.saves} saves.`))));
    },
    help(back = () => ui.home()) {
      const k = [['A D', 'Drive left and right'], ['W A S D', 'Point the car in the air'], ['Space', 'Jump. Hold it to go higher'], ['Space ×2', 'Double jump, with no direction held'], ['Space + direction', 'Flip into the ball for a power hit'], ['Shift', 'Boost. It refills whenever your wheels touch a surface'], ['Q or E', 'Roll the car over in the air'], ['1 to 8', 'Quick chat'], ['Tab', 'Scores'], ['R', 'Bring the ball to you in free play']];
      put(h('div', { className: 'sheet' }, h('h2', {}, 'How to play'), h('div', { className: 'keys' }, k.map(([a, b]) => h('div', {}, h('kbd', {}, a), h('span', {}, b)))),
        h('p', {}, 'To fly, jump, point the nose up and boost. Drive up the ramps to launch at the goal. Touch the ball with all four wheels in the air to get your flip back. Hit a rival nose-first at top speed to wreck them.'),
        h('p', {}, 'Arrow keys, a mouse (left boosts, right jumps), a gamepad and touch controls also work.'), btn('Back', back)));
    },
    settings(back = () => ui.home()) {
      const range = (id, t) => { const i = h('input', { id, type: 'range', min: 0, max: 1, step: .05 }); i.value = s[id]; i.oninput = () => { s[id] = +i.value; g.store(); }; return h('div', { className: 'slide' }, h('label', { htmlFor: id }, t), i); };
      const sh = h('input', { id: 'shake', type: 'checkbox', checked: s.shake }); sh.onchange = () => { s.shake = sh.checked; g.store(); };
      put(h('div', { className: 'sheet' }, h('h2', {}, 'Settings'), range('sfx', 'Effects'), range('music', 'Music'), h('div', { className: 'slide' }, h('label', { htmlFor: 'shake' }, 'Camera shake'), sh), btn('Back', back)));
    },
    busy(t) { put(h('div', { className: 'sheet' }, h('h2', {}, t), h('p', {}, 'This can take a few seconds.'), btn('Cancel', () => g.quit()))); },
    online(err) {
      const code = h('input', { id: 'code', className: 'code', maxLength: 4, placeholder: 'Room code', autocomplete: 'off', spellcheck: false, 'aria-label': 'Room code' }), join = () => { const c = code.value.trim(); c.length === 4 ? g.online('join', c) : ui.toast('A room code has 4 characters'); };
      code.onkeydown = (e) => { if (e.key === 'Enter') join(); };
      put(h('div', { className: 'sheet' }, h('h2', {}, 'Play online'), err && h('p', { className: 'err', role: 'alert' }, err),
        h('h3', {}, 'Quick match'), h('div', { className: 'row' }, btn('2v2', () => g.online('quick', '2v2'), 'Bots fill any empty seats', 'main', { style: 'flex:1 1 220px' }), btn('1v1', () => g.online('quick', '1v1'), 'One rival', '', { style: 'flex:1 1 220px' })),
        h('h3', {}, 'With friends'), h('div', { className: 'row' }, btn('Create 2v2 room', () => g.online('create', '2v2'), null, '', { style: 'flex:1 1 220px' }), btn('Create 1v1 room', () => g.online('create', '1v1'), null, '', { style: 'flex:1 1 220px' })),
        h('div', { className: 'row' }, h('div', { style: 'flex:1 1 220px' }, code), btn('Join room', join, null, '', { style: 'flex:1 1 220px' })), btn('Back', () => g.quit())));
    },
    lobby(ses, quick) {
      const m = ses.meta, v = ses.view, host = m.host === ses.id;
      const team = (t) => h('ul', {}, h('li', {}, h('h3', {}, t ? 'Orange' : 'Blue')), m.mem.filter((q) => q.team === t).map((q) => h('li', {}, q.name + (q.id === ses.id ? ' (you)' : q.id === m.host ? ' (host)' : ''))), Array.from({ length: Math.max(0, m.size / 2 - m.mem.filter((q) => q.team === t).length) }, () => h('li', { style: 'opacity:.7' }, 'Bot')));
      const key = JSON.stringify([m.r, v.wait]); if (root.firstChild?.dataset?.key === key) return;
      put(h('div', { className: 'sheet', 'data-key': key }, m.kind === 'quick' ? h('h2', {}, 'Finding players') : h('h2', {}, 'Room code'),
        m.kind === 'quick' ? h('p', {}, `Starts when the room is full, or in ${Math.max(0, v.wait)} seconds with bots.`) : h('p', { className: 'big' }, m.code.toUpperCase()),
        m.kind !== 'quick' && h('p', {}, 'Friends choose Play online, type this code and press Join room.'),
        h('div', { className: 'teams' }, team(0), team(1)),
        m.kind !== 'quick' && host && seg(SKILLS, m.skill, (k) => g.act('skill', k)),
        h('div', { className: 'row' }, m.kind !== 'quick' && (host ? btn('Start match', () => g.act('start'), null, 'main') : h('p', {}, 'Waiting for the host to start.')), m.kind !== 'quick' && btn('Switch team', () => g.act('team')), btn('Leave', () => g.quit()))));
    },
    pause(online, free) {
      const back = () => ui.pause(online, free);
      put(h('div', { className: 'sheet', style: 'width:min(410px,calc(100% - 24px))' }, h('h2', {}, online ? 'Menu' : 'Paused'), online && h('p', {}, 'The match keeps going while this is open.'), btn('Resume', () => g.resume(), null, 'main'), btn('How to play', () => ui.help(back)), btn('Settings', () => ui.settings(back)), btn('Leave match', () => g.quit(), online ? 'A bot takes over your car' : null)));
    },
    scores(m, sc, me) { if (score) return; score = h('div', { className: 'sheet' }, h('h2', {}, `${sc[0]} to ${sc[1]}`), table(m, me)); root.append(score); },
    hideScores() { score?.remove(); score = null; },
    results(r) {
      put(h('div', { className: 'sheet' }, h('h2', {}, r.won ? 'You won' : 'You lost', ` ${Math.max(...r.score)} to ${Math.min(...r.score)}`), table(r.meta, r.me, r.mvp),
        h('p', {}, `${r.gain} XP earned.${r.up ? ` You reached level ${r.up}. Check the garage for new parts.` : ''}`),
        h('div', { className: 'row' }, r.solo ? btn('Play again', () => g.rematch(), null, 'main') : h('p', {}, 'Back to the room in a few seconds.'), btn('Main menu', () => g.quit()))));
    },
    openGarage(tab = 'body', team = 0) {
      const lv = levelOf(s.xp), L = s.load;
      const set = (k, v) => { L[k] = v; g.store(); audio.play('pick'); if (k === 'orange') team = 1; if (k === 'blue') team = 0; g.show(team ? 'orange' : 'blue'); const y = root.firstChild.scrollTop; ui.openGarage(tab, team); root.firstChild.scrollTop = y; if (k === 'burst') g.previewBurst(); };
      const names = { body: 'Car', paint: 'Paint', decal: 'Decal', finish: 'Finish', wheels: 'Wheels', topper: 'Topper', boost: 'Boost', burst: 'Goal burst' };
      const sw = (k, list) => h('div', {}, h('h3', { style: 'margin:4px 0 8px;font:700 22px/1 var(--big)' }, { blue: 'On the blue team', orange: 'On the orange team', accent: 'Accent' }[k]), h('div', { className: 'sw' }, list.map(([n, c], i) => h('button', { type: 'button', title: n, 'aria-label': n, className: L[k] === i ? 'on' : '', style: `background:${c}`, on: () => set(k, i) }))));
      put(h('div', { className: 'garage' }, h('h2', {}, 'Garage'), h('div', { className: 'tabs' }, Object.keys(names).map((k) => h('button', { type: 'button', className: k === tab ? 'on' : '', on: () => ui.openGarage(k, team) }, names[k]))),
        tab === 'paint' ? [sw('blue', BLUES), sw('orange', ORANGES), sw('accent', ACCENTS)] : h('div', { className: 'items' }, ITEMS[tab].map((q) => h('button', { type: 'button', disabled: q.lv > lv, className: L[tab] === q.id ? 'on' : '', on: () => set(tab, q.id) }, q.name, h('small', {}, q.lv > lv ? `Unlocks at level ${q.lv}` : L[tab] === q.id ? 'Equipped' : 'Tap to equip')))),
        btn('Done', () => { g.show('blue'); ui.home(); }, null, 'main')));
      gar = { tab, team };
    },
  };
  return ui;
}

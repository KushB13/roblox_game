// Spell colour themes, cape styles and saved progress.
import * as THREE from 'three';

// Every spell draws with one of these six roles, so changing the theme recolours all 25 at once.
// main: core magic, ember: hot accents, blood: binding and draining, violet: void, cyan: time, light: starlight.
export const THEMES = [
  { id: 'gold', name: 'Classic Gold', cost: 0, main: '#ffb03a', ember: '#ff6a1a', blood: '#ff2440', violet: '#9a4dff', cyan: '#36dcff', light: '#fff0c8' },
  { id: 'void', name: 'Void Purple', cost: 150, main: '#a24dff', ember: '#ff48c8', blood: '#e0218f', violet: '#5b35ff', cyan: '#8aa0ff', light: '#ecdcff' },
  { id: 'cyber', name: 'Cyber Cyan', cost: 200, main: '#22e6ff', ember: '#2f8dff', blood: '#ff2f8e', violet: '#6a6cff', cyan: '#4dffd2', light: '#dcfbff' },
  { id: 'eclipse', name: 'Crimson Eclipse', cost: 260, main: '#ff3a3a', ember: '#ff7a2a', blood: '#d00f3c', violet: '#a81f6a', cyan: '#ff9c7a', light: '#ffe0d0' },
  { id: 'emerald', name: 'Emerald Flame', cost: 350, main: '#3dff7c', ember: '#c4ff3a', blood: '#12c26a', violet: '#1fae9a', cyan: '#7dffd9', light: '#e8ffd8' },
];

export const CAPES = [
  { id: 'crimson', name: 'Crimson Classic', cost: 0, base: '#8c0f1c', trim: '#ffb35a', style: 0, note: 'Deep red wool, brass hem' },
  { id: 'royal', name: 'Royal Astral', cost: 120, base: '#141a5e', trim: '#b9c8ff', style: 1, note: 'A slow-turning star field' },
  { id: 'cyber', name: 'Cyber Neon', cost: 180, base: '#0a1420', trim: '#28f0ff', style: 2, note: 'Live circuit traces' },
  { id: 'shadow', name: 'Shadow Tattered', cost: 240, base: '#16131c', trim: '#8a5cff', style: 3, note: 'Torn edge, smouldering threads' },
  { id: 'celestial', name: 'Celestial Gold', cost: 400, base: '#d99a2b', trim: '#fff1c0', style: 4, note: 'Woven sunbursts' },
];

/** Live colours. Materials share these objects, so a theme change shows immediately. */
export const pal = {};
for (const k of ['main', 'ember', 'blood', 'violet', 'cyan', 'light']) pal[k] = new THREE.Color();
pal.gold = new THREE.Color('#ffc23a'); // parry signal, never themed
pal.red = new THREE.Color('#ff1f2e'); // danger signal, never themed

export function applyTheme(id) {
  const t = THEMES.find((x) => x.id === id) ?? THEMES[0];
  for (const k of ['main', 'ember', 'blood', 'violet', 'cyan', 'light']) pal[k].set(t[k]);
  const css = document.documentElement.style;
  for (const k of ['main', 'ember', 'blood', 'violet', 'cyan', 'light']) css.setProperty(`--${k}`, t[k]);
  return t;
}

const KEY = 'astral-warden-save-1';
const fresh = () => ({
  shards: 0, capes: ['crimson'], themes: ['gold'], cape: 'crimson', theme: 'gold',
  slots: ['lance', 'chains', 'beam', 'buckler'],
  best: { bosses: 0, rank: 'D', time: 0 }, runs: 0, wins: 0, seenHelp: false,
  opt: { sound: 0.8, music: 0.6, shake: 1, assist: true, quality: 'auto', sens: 1 },
});

function load() {
  const base = fresh();
  try {
    const raw = JSON.parse(localStorage.getItem(KEY) ?? 'null');
    if (!raw || typeof raw !== 'object') return base;
    const s = { ...base, ...raw, best: { ...base.best, ...raw.best }, opt: { ...base.opt, ...raw.opt } };
    s.shards = Math.max(0, Math.floor(Number(s.shards) || 0));
    s.capes = [...new Set(['crimson', ...(Array.isArray(s.capes) ? s.capes : [])])].filter((id) => CAPES.some((c) => c.id === id));
    s.themes = [...new Set(['gold', ...(Array.isArray(s.themes) ? s.themes : [])])].filter((id) => THEMES.some((c) => c.id === id));
    if (!s.capes.includes(s.cape)) s.cape = 'crimson';
    if (!s.themes.includes(s.theme)) s.theme = 'gold';
    if (!Array.isArray(s.slots) || s.slots.length !== 4) s.slots = base.slots;
    return s;
  } catch { return base; }
}

export const save = load();
export function store() { try { localStorage.setItem(KEY, JSON.stringify(save)); } catch { /* private mode: play on without saving */ } }
export function wipeSave() { Object.assign(save, fresh()); store(); }

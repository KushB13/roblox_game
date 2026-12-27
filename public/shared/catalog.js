// Everything a player can equip. `lv` is the level that unlocks it.
export const BLUES = [['Harbour', '#2f7bff'], ['Glacier', '#39b8ff'], ['Cobalt', '#1f4fe0'], ['Reef', '#17c3d9'], ['Midnight', '#2a3f9e'], ['Iris', '#6a6bff']];
export const ORANGES = [['Buoy', '#ff7a1a'], ['Apricot', '#ffa23d'], ['Ember', '#f4511e'], ['Marigold', '#ffb400'], ['Rust', '#c4501b'], ['Coral', '#ff6a55']];
export const ACCENTS = [['Chalk', '#f3f6f2'], ['Tar', '#1b2226'], ['Lime', '#b9f23c'], ['Rose', '#ff4f8b'], ['Mint', '#4ff0b4'], ['Gold', '#f2c14e'], ['Violet', '#9b5cff'], ['Scarlet', '#e8283c']];
const o = (id, name, lv = 1) => ({ id, name, lv });
export const ITEMS = {
  body: [o('kestrel', 'Kestrel'), o('ingot', 'Ingot'), o('pip', 'Pip'), o('mudlark', 'Mudlark', 3), o('sable', 'Sable', 5), o('bento', 'Bento', 8)],
  decal: [o('none', 'Clean'), o('slash', 'Slash'), o('twin', 'Twin bar'), o('spots', 'Spots', 2), o('teeth', 'Teeth', 4), o('waves', 'Waves', 6)],
  finish: [o('gloss', 'Gloss'), o('matte', 'Matte'), o('chrome', 'Chrome', 4), o('glow', 'Lit', 7)],
  wheels: [o('spoke', 'Five spoke'), o('disc', 'Moon disc'), o('knob', 'Knobbly', 2), o('halo', 'Halo', 5), o('cog', 'Cog', 9)],
  topper: [o('none', 'Nothing'), o('cone', 'Road cone'), o('bowler', 'Bowler'), o('prop', 'Propeller', 2), o('crown', 'Crown', 4), o('fish', 'Fresh catch', 6), o('duck', 'Bath duck', 10)],
  boost: [o('flame', 'Flame'), o('ion', 'Ion'), o('bubble', 'Bubbles', 2), o('petal', 'Petals', 3), o('spark', 'Sparks', 5), o('rainbow', 'Spectrum', 8)],
  burst: [o('firework', 'Fireworks'), o('splash', 'Breaker'), o('confetti', 'Ticker tape', 3), o('storm', 'Storm ring', 6), o('blackhole', 'Collapse', 10)],
};
export const DEFAULT = { body: 'kestrel', decal: 'slash', finish: 'gloss', wheels: 'spoke', topper: 'none', boost: 'flame', burst: 'firework', blue: 0, orange: 0, accent: 0 };
export const CHATS = ['Great hit!', 'I got it!', 'Defending', 'Nice save!', 'So close!', 'My bad', 'Good game', 'One more?'];

export function cleanLoadout(l) {
  const r = { ...DEFAULT };
  if (l && typeof l === 'object') {
    for (const k in ITEMS) if (ITEMS[k].some((i) => i.id === l[k])) r[k] = l[k];
    for (const [k, a] of [['blue', BLUES], ['orange', ORANGES], ['accent', ACCENTS]]) if (Number.isInteger(l[k]) && a[l[k]]) r[k] = l[k];
  }
  return r;
}
export function randomLoadout(rnd = Math.random) {
  const p = (a) => a[Math.floor(rnd() * a.length)], r = {};
  for (const k in ITEMS) r[k] = p(ITEMS[k]).id;
  r.blue = Math.floor(rnd() * BLUES.length); r.orange = Math.floor(rnd() * ORANGES.length); r.accent = Math.floor(rnd() * ACCENTS.length);
  if (rnd() < 0.5) r.finish = 'gloss';
  return r;
}
export const cleanName = (n) => String(n ?? '').replace(/[^\p{L}\p{N} _.\-!]/gu, '').trim().slice(0, 14) || 'Player';
export const levelOf = (xp) => Math.floor(Math.sqrt((xp || 0) / 150)) + 1;
export const xpFor = (lv) => (lv - 1) ** 2 * 150;
export const BOT_NAMES = ['Gasket', 'Dipstick', 'Marlow', 'Tugboat', 'Sprocket', 'Juniper', 'Clutch', 'Brine', 'Pickle', 'Halyard', 'Rivet', 'Osprey'];

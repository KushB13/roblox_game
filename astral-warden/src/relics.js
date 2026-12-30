// Relics: one is chosen after each boss and lasts for the rest of the run.
import { G } from './core.js';
export const RELICS = [
  { id: 'hourglass', name: 'Quickened Hourglass', text: 'Spells recharge 30% faster.', sides: 6 },
  { id: 'guard', name: 'Vesper Guard', text: 'Each parry heals 20% of your health.', sides: 4 },
  { id: 'prism', name: 'Split Prism', text: 'Ranged spells fire one extra projectile.', sides: 3 },
  { id: 'showman', name: 'Showman\'s Mask', text: 'Style Rank rises twice as fast.', sides: 5 },
  { id: 'comet', name: 'Comet Heel', text: 'Your dash explodes where it starts.', sides: 7 },
  { id: 'glass', name: 'Glass Star', text: 'Deal 25% more damage. Lose 15 maximum health.', sides: 8, take: (p) => { p.maxHp = Math.max(40, p.maxHp - 15); p.hp = Math.min(p.hp, p.maxHp); } },
  { id: 'well', name: 'Deep Well', text: '40 more mana, and it refills 50% faster.', sides: 10, take: (p) => { p.maxMana += 40; p.mana = p.maxMana; } },
  { id: 'halo', name: 'Iron Halo', text: '35 more maximum health, filled right away.', sides: 12, take: (p) => { p.maxHp += 35; p.hp = Math.min(p.maxHp, p.hp + 35); } },
  { id: 'shadow', name: 'Long Shadow', text: 'Hold two dashes, each safe for longer.', sides: 4, take: (p) => { p.charges = 2; } },
  { id: 'echo', name: 'Echo Strike', text: 'The third whip hit throws a free Astral Lance.', sides: 5 },
  { id: 'storm', name: 'Stormglass', text: 'Combo reactions deal double damage.', sides: 9 },
  { id: 'lastlight', name: 'Last Light', text: 'Once per boss, survive a killing blow with 1 health.', sides: 6 },
];
export function take(id) { const r = RELICS.find((x) => x.id === id); G.player.relics[id] = true; r.take?.(G.player); return r; }

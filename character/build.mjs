// Rebuilds the character sheet, the clean AI reference and the pose files.
// Run: node character/build.mjs   (needs Playwright with Chromium)
import { createRequire } from 'node:module';
import { execSync } from 'node:child_process';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { DESIGN, POSES, bounds, stickman, stickmanSvg } from './stickman.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const require = createRequire(import.meta.url);
let chromium;
try {
  ({ chromium } = require('playwright'));
} catch {
  ({ chromium } = require(join(execSync('npm root -g').toString().trim(), 'playwright')));
}

const font = readFileSync(join(here, 'fonts/signika-latin-700-normal.woff2')).toString('base64');
const { navy: NAVY, white: WHITE } = DESIGN;
const PAPER = '#FCFDFF';

const text = (x, y, str, size, fill = NAVY, anchor = 'start') =>
  `<text x="${x}" y="${y}" font-size="${size}" fill="${fill}" text-anchor="${anchor}">${str}</text>`;
const tag = (cx, y, str, w) =>
  `<rect x="${cx - w / 2}" y="${y}" width="${w}" height="36" rx="10" fill="${NAVY}"/>${text(cx, y + 25, str, 22, WHITE, 'middle')}`;
let clips = 0;
function panel(x, y, w, h, title, tabW, content = '') {
  const id = `p${clips++}`;
  return `<clipPath id="${id}"><rect x="${x}" y="${y}" width="${w}" height="${h}" rx="14"/></clipPath>`
    + `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="14" fill="${WHITE}"/><g clip-path="url(#${id})">${content}</g>`
    + `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="14" fill="none" stroke="${NAVY}" stroke-width="4"/>`
    + `<rect x="${x - 2}" y="${y - 20}" width="${tabW}" height="46" rx="13" fill="${NAVY}"/>${text(x + 14, y + 13, title, 30, WHITE)}`;
}
const centered = (pose, cx, scale) => {
  const b = bounds(pose);
  return cx - ((b.x0 + b.x1) / 2) * scale;
};

function brush() {
  let seed = 11;
  const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
  const dir = [0.57, -0.82];
  const blade = (cx, cy, len, w, fill, o = 1) => {
    const [ax, ay, bx, by] = [cx - dir[0] * len / 2, cy - dir[1] * len / 2, cx + dir[0] * len / 2, cy + dir[1] * len / 2];
    const [qx, qy] = [-dir[1] * w, dir[0] * w];
    const f = (v) => v.toFixed(1);
    return `<path d="M${f(ax)} ${f(ay)}Q${f(cx + qx)} ${f(cy + qy)} ${f(bx)} ${f(by)}Q${f(cx - qx)} ${f(cy - qy)} ${f(ax)} ${f(ay)}Z" fill="${fill}" opacity="${o}"/>`;
  };
  // Blades fill a slanted block; the ones near its edge are short and ragged.
  const spot = (inset) => [24 + inset + rnd() * (384 - inset * 2), 44 + inset + rnd() * (386 - inset * 2)];
  const out = ['<defs><linearGradient id="sky" gradientUnits="userSpaceOnUse" x1="0" y1="30" x2="0" y2="460"><stop offset="0" stop-color="#2E57B6"/><stop offset="1" stop-color="#78A3F4"/></linearGradient></defs>'];
  for (let i = 0; i < 90; i++) out.push(blade(...spot(8), 60 + rnd() * 60, 10 + rnd() * 12, 'url(#sky)'));
  for (let i = 0; i < 150; i++) out.push(blade(...spot(74), 170 + rnd() * 90, 22 + rnd() * 22, 'url(#sky)'));
  for (let i = 0; i < 34; i++) out.push(blade(...spot(110), 120 + rnd() * 120, 6 + rnd() * 12, i % 3 ? '#8FB4FA' : '#24489E', 0.28));
  for (let i = 0; i < 12; i++) out.push(blade(...spot(26), 70 + rnd() * 70, 4 + rnd() * 4, PAPER, 0.85));
  return out.join('');
}

const views = [['front', 'Front', 600], ['threeQuarter', '3/4', 804], ['side', 'Side', 994], ['back', 'Back', 1172]];
const vibes = [['front', 'Calm', 132], ['curious', 'Curious', 268], ['fierce', 'Fierce', 404], ['down', 'Down', 518]];
const actions = [['sprint', 'Sprint'], ['leap', 'Leap'], ['stride', 'Stride'], ['land', 'Land'], ['strike', 'Strike'], ['idle', 'Idle'], ['menace', 'Menace'], ['dash', 'Dash']];

function sheet() {
  const out = [brush(), stickman('hero', { x: 272, y: 482, scale: 1.26, rim: true, shadow: true })];

  out.push(panel(446, 34, 812, 450, '', 0, views.map(([p, , x]) => stickman(p, { x, y: 420, scale: 0.88, shadow: true })).join('')));
  out.push(`<path d="M444 72V28a14 14 0 0 1 14 -14H1246a14 14 0 0 1 14 14V72Z" fill="${NAVY}"/>`, text(466, 55, 'Character Sheet', 38, WHITE),
    `<line x1="752" x2="1236" y1="43" y2="43" stroke="${WHITE}" stroke-width="2.5"/>`);
  views.forEach(([, label, x]) => out.push(tag(x, 436, label, 100)));

  out.push(panel(1276, 36, 244, 206, 'Color Palette', 206,
    [[NAVY, 'Navy', 'Body', 1340], [WHITE, 'White', 'Scarf', 1460]].map(([c, name, use, x]) =>
      `<circle cx="${x}" cy="112" r="39" fill="${c}" stroke="${NAVY}" stroke-width="3.5"/>${text(x, 180, name, 23, NAVY, 'middle')}${text(x, 201, `(${use})`, 19, NAVY, 'middle')}${text(x, 225, c, 18, '#46548A', 'middle')}`).join('')));
  out.push(panel(1276, 284, 244, 200, 'Details', 122, stickman('front', { x: 1418, y: 818, scale: 1.55 })));

  out.push(panel(14, 526, 594, 268, 'Expressions / Vibes', 286,
    vibes.map(([p, , x]) => stickman(p, { x, y: 836, scale: 0.72 })).reverse().join('')));
  vibes.forEach(([, label, x]) => out.push(tag(x, 748, label, 98)));

  out.push(panel(14, 838, 594, 170, 'Quick Facts', 206,
    `<path d="M452 1010L560 836H604L496 1010ZM520 1010L628 836H660L552 1010Z" fill="${NAVY}"/>`
    + ['One Color: Navy', 'One Accessory: White Scarf', 'Simple. Clean. Iconic.'].map((t, i) =>
      `<circle cx="40" cy="${895 + i * 39}" r="4.5" fill="${NAVY}"/>${text(54, 904 + i * 39, t, 27)}`).join('')));

  const swoosh = (d, o) => `<path d="${d}" fill="#8FAAE6" opacity="${o}"/>`;
  const back = swoosh('M1300 902C1262 850 1290 776 1372 764C1312 784 1282 842 1300 902Z', 0.75) + swoosh('M1504 792C1530 868 1470 960 1366 966C1452 946 1508 880 1504 792Z', 0.85);
  const front = swoosh('M1290 866C1316 896 1366 900 1404 884C1366 912 1306 910 1290 866Z', 0.95);
  const spots = [[742, 736], [962, 736], [1168, 736], [1390, 736], [748, 966], [966, 966], [1176, 966], [1396, 966]];
  out.push(panel(624, 526, 896, 482, 'Action Poses', 204, actions.map(([p], i) => {
    const [cx, y] = spots[i];
    const figure = stickman(p, { x: centered(p, cx, 0.51), y, scale: 0.51, shadow: true });
    const around = (d) => `<g transform="translate(1396 966) scale(0.84) translate(-1396 -962)">${d}</g>`;
    return p === 'dash' ? around(back) + figure + around(front) : figure;
  }).join('')));
  actions.forEach(([, label], i) => out.push(text(spots[i][0], spots[i][1] + 28, label, 20, NAVY, 'middle')));

  return `<svg xmlns="http://www.w3.org/2000/svg" width="1536" height="1024" viewBox="0 0 1536 1024" font-family="Signika"><rect width="1536" height="1024" fill="${PAPER}"/>${out.join('')}</svg>`;
}

// No labels or panels: AI image and video tools copy any text they see.
const cleanReference = () =>
  `<svg xmlns="http://www.w3.org/2000/svg" width="1920" height="1080" viewBox="0 0 1920 1080"><rect width="1920" height="1080" fill="${WHITE}"/>${views
    .map(([p], i) => stickman(p, { x: centered(p, 290 + i * 450, 2.2), y: 940, scale: 2.2 })).join('')}</svg>`;

mkdirSync(join(here, 'poses'), { recursive: true });
const browser = await chromium.launch();
async function shoot(svg, file, scale) {
  const [, w, h] = svg.match(/width="([\d.]+)" height="([\d.]+)"/).map(Number);
  const page = await browser.newPage({ viewport: { width: w, height: h }, deviceScaleFactor: scale });
  await page.setContent(`<style>@font-face{font-family:Signika;src:url(data:font/woff2;base64,${font})}body{margin:0}svg{display:block}</style>${svg}`);
  await page.evaluate(() => document.fonts.ready);
  await page.screenshot({ path: join(here, file), omitBackground: true });
  await page.close();
}
await shoot(sheet(), 'character-sheet.png', 2.5);
await shoot(cleanReference(), 'reference-clean.png', 1);
for (const pose of Object.keys(POSES)) {
  writeFileSync(join(here, 'poses', `${pose}.svg`), stickmanSvg(pose));
  await shoot(stickmanSvg(pose), `poses/${pose}.png`, 3);
}
await browser.close();
console.log(`Built the sheet, the clean reference and ${Object.keys(POSES).length} poses.`);

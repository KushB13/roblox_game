// Opens the built game in headless Chromium. Game time is stepped by hand, so tests don't depend on drawing speed.
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';
import path from 'node:path';
let pw; try { pw = await import('playwright'); } catch { pw = createRequire('/')('playwright'); }
const file = path.join(path.dirname(fileURLToPath(import.meta.url)), '../dist/index.html');
export async function open({ w = 844, h = 390, touch = true, scale = 1, seed = 7 } = {}) {
  const browser = await (pw.chromium ?? pw.default.chromium).launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const cx = await browser.newContext({ viewport: { width: w, height: h }, deviceScaleFactor: scale, hasTouch: touch, isMobile: touch }), page = await cx.newPage(), errors = [];
  page.on('pageerror', (e) => errors.push(`${e.message} ${(e.stack ?? '').split('\n').slice(1, 4).join(' | ')}`)); page.on('console', (m) => { if (['error', 'warning'].includes(m.type()) && !/GPU stall|swiftshader|GL Driver|software WebGL|preserveDrawingBuffer/i.test(m.text())) errors.push(`${m.type()}: ${m.text().slice(0, 700)}`); });
  await page.addInitScript((s) => { let a = s; Math.random = () => { a |= 0; a = (a + 0x6d2b79f5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }, seed);
  await page.goto(`file://${file}`); await page.waitForFunction(() => window.AW?.ready, null, { timeout: 90000 }); await page.evaluate(() => { AW.manual = true; document.getElementById('load').style.display = 'none'; window.go = (t, d = 1 / 60) => { for (let i = 0; i < Math.round(t / d); i++) AW.step(d); }; });
  return { browser, page, errors, shot: async (name) => { await page.evaluate(() => AW.draw()); await page.screenshot({ path: name }); } };
}

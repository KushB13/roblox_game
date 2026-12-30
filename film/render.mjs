// Draws a chapter's pictures.
//   node film/render.mjs ch1                  every frame -> film/build/ch1/picture.mp4
//   node film/render.mjs ch1 57 62            only redraw 57 s to 62 s
//   node film/render.mjs ch1 stills 1.5 20 …  those seconds -> film/build/ch1/stills/
import { execSync, spawn } from 'node:child_process';
import { once } from 'node:events';
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const require = createRequire(import.meta.url);
let chromium;
try { ({ chromium } = require('playwright')); } catch { ({ chromium } = require(join(execSync('npm root -g').toString().trim(), 'playwright'))); }

const [chapter, mode, ...rest] = process.argv.slice(2);
const { END, FPS, LAYERS, frame } = await import(`./${chapter}/scenes.mjs`);
const build = join(here, 'build', chapter);
const font = readFileSync(join(here, '../character/fonts/signika-latin-700-normal.woff2')).toString('base64');
const images = LAYERS.map((id) => `<image id="${id}" width="1920" ${id === 'tile' ? '' : 'height="1080"'} preserveAspectRatio="none" href="data:image/png;base64,${readFileSync(join(build, `${id}.png`)).toString('base64')}"/>`).join('');
const html = `<style>@font-face{font-family:S;src:url(data:font/woff2;base64,${font})}body{margin:0;overflow:hidden;background:#000;font-family:S}svg{position:absolute;inset:0}</style>`
  + `<svg width="1920" height="1080"><defs>${images}</defs></svg><svg id="f" width="1920" height="1080" overflow="hidden"></svg><span style="position:absolute;left:-99px">NO</span>`;

async function open() {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1920, height: 1080 } });
  await page.setContent(html);
  await page.evaluate(async (ids) => {
    await document.fonts.ready;
    const f = document.getElementById('f');
    f.innerHTML = ids.map((i) => `<use href="#${i}" opacity=".5"/>`).join('');
    await Promise.all(ids.map((i) => document.getElementById(i).decode?.()));
  }, LAYERS);
  await page.screenshot();
  const cdp = await page.context().newCDPSession(page);
  const shoot = async (t) => {
    await page.evaluate((s) => { document.getElementById('f').innerHTML = s; }, frame(t));
    const { data } = await cdp.send('Page.captureScreenshot', { format: 'jpeg', quality: 96, optimizeForSpeed: true });
    return Buffer.from(data, 'base64');
  };
  return { shoot, close: () => browser.close() };
}

if (mode === 'stills') {
  mkdirSync(join(build, 'stills'), { recursive: true });
  const { shoot, close } = await open();
  for (const t of rest.map(Number)) writeFileSync(join(build, 'stills', `${t.toFixed(2).padStart(6, '0')}.jpg`), await shoot(t));
  await close();
} else {
  // The film is kept as four-second pieces. Workers share them out, each with its own browser.
  const [from, to] = mode ? [Number(mode), Number(rest[0])] : [0, END];
  const parts = join(build, 'parts');
  mkdirSync(parts, { recursive: true });
  const total = Math.round(END * FPS);
  const size = 4 * FPS;
  const pieces = Array.from({ length: Math.ceil(total / size) }, (_, i) => i);
  const name = (i) => join(parts, `${String(i).padStart(3, '0')}.mp4`);
  const queue = pieces.filter((i) => !existsSync(name(i)) || (i * size < to * FPS && (i + 1) * size > from * FPS));
  const count = queue.length;
  const began = Date.now();
  await Promise.all([1, 2, 3, 4].map(async () => {
    const { shoot, close } = await open();
    for (let i = queue.shift(); i !== undefined; i = queue.shift()) {
      const ff = spawn('ffmpeg', ['-y', '-v', 'error', '-f', 'image2pipe', '-c:v', 'mjpeg', '-r', `${FPS}`, '-i', '-', '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '18', '-threads', '1', '-pix_fmt', 'yuv420p', '-vf', 'scale=out_color_matrix=bt709:out_range=tv', '-colorspace', 'bt709', '-color_primaries', 'bt709', '-color_trc', 'bt709', name(i)], { stdio: ['pipe', 'inherit', 'inherit'] });
      const done = once(ff, 'close');
      for (let j = i * size; j < Math.min(total, (i + 1) * size); j++) if (!ff.stdin.write(await shoot(j / FPS))) await once(ff.stdin, 'drain');
      ff.stdin.end();
      const [code] = await done;
      if (code) throw new Error(`ffmpeg failed on piece ${i}`);
    }
    await close();
  }));
  writeFileSync(join(parts, 'list.txt'), pieces.map((i) => `file '${name(i)}'`).join('\n'));
  execSync(`ffmpeg -y -v error -f concat -safe 0 -i "${join(parts, 'list.txt')}" -c copy "${join(build, 'picture.mp4')}"`);
  console.log(`${count} of ${pieces.length} pieces drawn in ${((Date.now() - began) / 1000).toFixed(0)} s`);
}

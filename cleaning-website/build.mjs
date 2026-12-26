// npm run build
//   dist/main.js              the script index.html loads
//   dist/trusted-cleaning.html  the whole site in one file, opens with a double-click
import { build } from 'esbuild';
import { readFile, writeFile } from 'node:fs/promises';
const { outputFiles: [js] } = await build({ entryPoints: ['src/main.js'], bundle: true, minify: true, format: 'iife', write: false });
await (await import('node:fs/promises')).mkdir('dist', { recursive: true });
await writeFile('dist/main.js', js.text);
let css = await readFile('style.css', 'utf8'), html = await readFile('index.html', 'utf8');
for (const m of [...css.matchAll(/url\(((?:fonts|img)\/[^)]+)\)/g)]) {
  const type = m[1].endsWith('.jpg') ? 'image/jpeg' : 'font/woff2';
  css = css.replace(m[0], () => `url(data:${type};base64,${''}__${m[1]}__)`);
  css = css.replace(`__${m[1]}__`, (await readFile(m[1])).toString('base64'));
}
html = html.replace('<link rel="stylesheet" href="style.css">', () => `<style>${css}</style>`)
  .replace('<script src="dist/main.js"></script>', () => `<script>${js.text.replaceAll('</script', '<\\/script')}</script>`);
await writeFile('dist/trusted-cleaning.html', html);
console.log('built', (html.length / 1e6).toFixed(2), 'MB');

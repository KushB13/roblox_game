import { defineConfig } from 'vite';
import { viteSingleFile } from 'vite-plugin-singlefile';

// One self-contained HTML file: code, styles and fonts are all inlined, so it runs with no other files.
export default defineConfig({
  base: './',
  plugins: [viteSingleFile()],
  build: { minify: process.env.DEBUG ? false : undefined, target: 'es2022', assetsInlineLimit: 1e8, chunkSizeWarningLimit: 4000 },
});

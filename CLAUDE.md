# Project notes

- The main character is a locked design. Before making any scene, image, video or prompt with the stickman, read `character/DESIGN.md` and use `character/stickman.mjs`, `character/poses/` or `character/reference-clean.png`. Never redraw him from scratch.
- New poses go in `POSES` in `character/stickman.mjs`. Do not change `DESIGN` or the scarf unless the user asks. After any change, run `node character/build.mjs`.
- The film "The Dropper" lives in `film/`, one folder per chapter (`film/README.md`). Pip is the locked stickman. The narrator is Kokoro's `am_michael` at speed 0.9, with a faint echo until chapter 5.

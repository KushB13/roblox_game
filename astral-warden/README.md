# Astral Warden

A 3D boss-rush game for phones and desktop browsers. Five bosses, 25 spells, one rain-soaked rooftop. Everything (models, shaders, music, sound effects) is made in code, so there are no asset files to download.

## Play it

    npm install
    npm run dev        # play while editing
    npm run build      # makes dist/index.html, one file that runs on its own
    npm test           # plays the built game from start to finish (needs Playwright with Chromium)

To try it on a phone, run `npm run dev -- --host` and open the address it prints on the same Wi-Fi.

## Controls

| | Phone | Desktop |
|---|---|---|
| Move | Left thumbstick | W A S D |
| Look | Swipe anywhere else | Hold and drag |
| Whip strike | Big button, or a short tap on the scene | Click or J |
| Dash | Arrow button | Space |
| Parry | Shield button | F or right-click |
| Spells | Four coloured buttons | 1 2 3 4 |
| Spell Book | Book button | B |
| Finisher | Gold button, when it appears | R |
| Pause | Top right | Esc |

- **Gold flash:** parry it to stun the boss. **Red marker:** dash through it. Dashing at the last moment slows time for 2 seconds.
- **Finisher:** ready at S rank, or while a boss is stunned. It then rests for 16 seconds.
- **Combos** (both within 3 seconds): Chains and Beam, Vortex and Starfall, Chrono and Sawblades.

## Where things are

| File | What it does |
|---|---|
| `src/main.js` | Start-up, frame loop, camera, rendering, game flow, finisher |
| `src/player.js` | The hero: model, cape cloth, movement, whip, dash, parry |
| `src/spells.js` | All 25 spells and the 3 combo reactions |
| `src/bosses.js` | The five bosses and the training dummy |
| `src/combat.js` | Style rank, boss projectiles, attack shapes |
| `src/relics.js` | The relics offered between bosses |
| `src/world.js` | City, roof, rain, reflections and breakable props |
| `src/fx.js` | Glow materials, particles, flashes, debris |
| `src/ui.js`, `src/style.css` | Combat display, menus, spell book, wardrobe |
| `src/audio.js` | Sound effects and the music, which builds with each phase |
| `src/theme.js` | Capes, spell colours, prices and the saved game |

Quick balance changes: boss health is `hp:` in `src/bosses.js`, spell recharge and mana are `cd:` and `mana:` in `src/spells.js`, and prices are `cost:` in `src/theme.js`.

# Stickman: locked design

This is the one main character. He looks exactly like this in every scene.

![Character sheet](character-sheet.png)

## What never changes

| Part | Locked to |
| --- | --- |
| Body | Solid navy `#010B33`, head to feet |
| Head | Plain round circle, no hair, no mouth |
| Height | About 3.7 heads tall |
| Limbs | Wider toward the hands and feet, round hands, small feet |
| Neck wrap | White `#FFFFFF`, small and snug, narrower than the head |
| Scarf tail | **One strand only**, always the same length and width |
| Scarf outline | Navy, so it still shows on a white background |
| Eyes | None. White angry eyes only in the `fierce` and `menace` poses |

No other colors, clothes, props worn on the body, or patterns.

## What a scene can change

- The pose, where he stands, his size, and which way he faces.
- How the scarf tail blows. It trails behind him when he moves.
- `rim: true` adds a thin white edge. Use it on dark or busy backgrounds.
- `shadow: true` adds the soft blue ground shadow.

## His friends

They use his exact body, each with one color and one accessory. Only he has the scarf.

| Name | Color | Accessory |
| --- | --- | --- |
| Pip (him) | Navy `#010B33` | White scarf |
| Dot | Coral pink `#FF7F73` | Round goggles |
| Bucket | Cream `#F6E8C6` | Iron bucket worn as a helmet |

Draw them with `stickman(pose, { who: 'dot' })` or `{ who: 'bucket' }`.

## Using him

- **Video editor or slides:** drop in a transparent image from `poses/` (PNG or SVG).
- **Code:** `stickman.mjs` draws him. It rejects any setting that would change the design.

  ```js
  import { stickman } from './character/stickman.mjs';
  stickman('sprint', { x: 400, y: 600, scale: 1.2, rim: true }); // SVG group, feet at (x, y)
  ```

- **AI image or video tools:** attach `reference-clean.png` and paste this:

  > Use the exact character in the reference image. A simple flat 2D stickman, solid dark navy blue (#010B33) all over, with a plain round head and no face. His only accessory is a plain white scarf: a small, snug wrap around the neck with exactly one tail trailing behind him, outlined in navy. Limbs widen slightly toward round hands and small feet. Keep the same proportions, colors and scarf in every shot. No second scarf tail, no other clothes, no hair, no extra colors.

## Changing the design

Edit `stickman.mjs`, then run `node character/build.mjs` to redraw the sheet and every pose together.

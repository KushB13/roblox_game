# Trusted House Cleaning Services McKinney: website

An interactive 3D site. The house starts dirty; visitors wipe it clean with a sponge, and scrolling visits a room for each service.

- **See it:** open `dist/trusted-cleaning.html` (the whole site in one file).
- **Put it online:** upload that file as `index.html`, or this whole folder, to any static host.
- **Edit services or phone number for texts:** `src/content.js`. Other text and phone links: `index.html`. Colours: top of `style.css`, and `C` in `src/house.js`.
- **Rebuild after editing:** `npm install`, then `npm run build`.

The code is plain Three.js. `src/dirt.js` holds the wipe effect, `src/house.js` the model, `src/main.js` the camera and controls.

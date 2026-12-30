# The Dropper

Each chapter folder holds its generated frames (`plates/`, Nano Banana 2.1 at 1K), its timing (`cues.json`) and its animation (`scenes.mjs`). The characters are always drawn by `character/stickman.mjs`, so they never drift from the locked design.

To build chapter 1:

1. `python3 film/ch1/prep.py` cuts the frames into layers.
2. `film/ch1/voice.py` records the narration into `film/build/ch1/vo/`.
3. Put the sound effects in `film/build/ch1/sfx/` as `<name>.mp3`. The names and Epidemic Sound ids are under `sounds` in `cues.json`. They are licensed, so they are not stored here.
4. `node film/render.mjs ch1` draws the picture. Add two times, like `57 62`, to redraw only those seconds.
5. `python3 film/mix.py ch1` mixes the sound and writes `film/build/ch1/the-dropper-ch1.mp4`.

`film/build/` is not committed.

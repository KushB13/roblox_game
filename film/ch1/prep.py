"""Cut the four Nano Banana frames into layers the characters can move between.
Run: python3 film/ch1/prep.py"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

here = Path(__file__).parent
out = here.parent / 'build' / 'ch1'
out.mkdir(parents=True, exist_ok=True)
W, H = 1920, 1080
load = lambda n: Image.open(here / 'plates' / f'{n}.png').convert('RGB')
fit = lambda im, k=1: im.resize((W * k, H * k), Image.LANCZOS)

wall = fit(load('wall')); wall.save(out / 'wall.png')
fit(load('aerial'), 2).save(out / 'aerial.png')
fit(load('ice')).save(out / 'ice.png')

# Falling: the wall as a loop, smeared upward like a camera would see it.
a = np.asarray(wall, float)
lap = 240
k = np.linspace(0, 1, lap)[:, None, None]
tile = a[:H - lap].copy()
tile[:lap] = a[:lap] * k + a[H - lap:] * (1 - k)
n = 46
c = np.cumsum(np.concatenate([tile[-n:], tile, tile[:n]]), 0)
blur = (c[2 * n:] - c[:-2 * n]) / (2 * n)
Image.fromarray(blur[:len(tile)].clip(0, 255).astype('uint8')).save(out / 'tile.png')

# Meadow: back wall without the hay, then the floor with the hay as its own layer.
hay = fit(load('hay')); p = np.asarray(hay, float)
r, g, b = p[..., 0], p[..., 1], p[..., 2]
yy, xx = np.mgrid[:H, :W]
pile = Image.new('L', (W, H), 0)
ImageDraw.Draw(pile).polygon([(505, 700), (575, 640), (625, 585), (715, 588), (800, 628), (860, 660), (965, 712), (1075, 668), (1150, 625), (1215, 602),
                              (1290, 604), (1365, 645), (1400, 700), (1500, 860), (420, 860)], fill=255)
pile = np.asarray(pile) > 0
yellow = (r - b > 45) & (r > g - 5)
ink = (r + g + b < 330)
hayish = np.asarray(Image.fromarray(((yellow | ink) & pile & (yy < 720)).astype('uint8') * 255).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(5))) > 0
green = (g - b > 18) & (g > r)
floor = (hayish | (green & (yy > 600)) | (yy > 690))
floor &= ~((xx < 185) & (yy < 684)) & ~((xx > 1545) & (yy < 678))
mask = Image.fromarray(floor.astype('uint8') * 255).filter(ImageFilter.MedianFilter(5)).filter(ImageFilter.GaussianBlur(.8))
f = hay.convert('RGBA'); f.putalpha(mask); f.save(out / 'floor.png')
back = p.copy()
hole = np.asarray(Image.fromarray(floor.astype('uint8') * 255).filter(ImageFilter.MaxFilter(9))) > 0
last = back[560].copy()
for y in range(561, H):
    m = hole[y]
    back[y][m] = back[y - 1][m]
soft = Image.fromarray(back.clip(0, 255).astype('uint8')).filter(ImageFilter.GaussianBlur(14))
Image.composite(soft, Image.fromarray(back.astype('uint8')), Image.fromarray(hole.astype('uint8') * 255).filter(ImageFilter.GaussianBlur(4))).save(out / 'back.png')

# Near lip of the hay, so they can sit down inside the pile.
s = W / 1376
lip = [(430, 520), (500, 500), (548, 500), (560, 512), (572, 524), (580, 518), (590, 535), (604, 530), (612, 545), (630, 538), (640, 548), (655, 542),
       (668, 553), (682, 546), (692, 557), (706, 548), (720, 556), (733, 545), (748, 553), (762, 541), (778, 546), (790, 534), (806, 538), (818, 525),
       (832, 528), (842, 514), (856, 516), (870, 505), (920, 500), (980, 520), (1100, 620), (1100, 690), (300, 690), (300, 610)]
m = Image.new('L', (W * 2, H * 2), 0)
ImageDraw.Draw(m).polygon([(x * s * 2, y * s * 2 * H / (768 * s)) for x, y in lip], fill=255)
m = np.minimum(np.asarray(m.resize((W, H), Image.LANCZOS)), np.asarray(mask))
f = hay.convert('RGBA'); f.putalpha(Image.fromarray(m)); f.save(out / 'lip.png')
print('layers written to', out)

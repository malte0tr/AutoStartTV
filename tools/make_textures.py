"""Kleine Vegetations-Texturen (Blattwerk, Gras), vollstaendig gezeichnet -> game/tex/"""
import math, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'game', 'tex'); os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(12); Q = 1024
def leaf(d, x, y, l, w, a, col):
    c, s = math.cos(a), math.sin(a); d.polygon([(x + c * u - s * v, y + s * u + c * v) for u, v in ((0, 0), (l * .3, w), (l * .65, w * .8), (l, 0), (l * .65, -w * .8), (l * .3, -w))], fill=col)
def finish(im, bg, n, name):
    a = np.asarray(im.resize((n, n), Image.LANCZOS)).astype(float); al = a[..., 3:] / 255
    rgb = a[..., :3] * al + np.array(bg) * (1 - al); Image.fromarray(np.dstack([rgb, a[..., 3]]).astype(np.uint8), 'RGBA').save(f'{OUT}/{name}.png')
im = Image.new('RGBA', (Q, Q), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
for k in range(1500):
    r = min(abs(rng.normal(0, .23)), .43) * Q; t = rng.uniform(0, 6.28); g = rng.uniform(.55, 1.1) * (.7 + .4 * k / 1500)
    leaf(d, Q / 2 + r * math.cos(t), Q / 2 + r * math.sin(t), rng.uniform(34, 60), rng.uniform(9, 16), rng.uniform(0, 6.28), tuple(int(v * g) for v in (104, 134, 58)) + (255,))
finish(im, (74, 96, 42), 256, 'leaves')
im = Image.new('RGBA', (Q, Q), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
for k in range(260):
    t = rng.uniform(.06, .94) * Q; y = rng.uniform(.1, .95) * Q; g = rng.uniform(.6, 1.1)
    for j in range(9): leaf(d, t, y, rng.uniform(60, 120), 5, math.pi / 2 + rng.uniform(-1.1, 1.1), tuple(int(v * g) for v in (58, 88, 50)) + (255,))
finish(im, (42, 64, 38), 256, 'needles')
im = Image.new('RGBA', (Q, Q), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
for k in range(120):
    x = rng.uniform(.08, .92) * Q; h = rng.uniform(.35, .95) * Q; b = rng.uniform(-.16, .16) * Q; g = rng.uniform(.65, 1.15); w = rng.uniform(7, 13); col = tuple(int(v * g) for v in ((112, 138, 62) if rng.random() < .8 else (150, 146, 84))) + (255,)
    p = [(x + b * (i / 8) ** 2, Q - h * i / 8) for i in range(9)]; d.polygon([(q[0] - w * (1 - i / 8), q[1]) for i, q in enumerate(p)] + [(q[0] + w * (1 - i / 8), q[1]) for i, q in reversed(list(enumerate(p)))], fill=col)
finish(im, (96, 118, 54), 256, 'grass')

"""Startsymbole fuer Android (anpassbares Symbol: Hintergrund, Vordergrund, einfarbig) -> game/icons_android."""
import os
from PIL import Image, ImageDraw
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'game', 'icons_android'); os.makedirs(OUT, exist_ok=True)
Q = 4                                      # Ueberabtastung
def canvas(n, bg=(0, 0, 0, 0)): im = Image.new('RGBA', (n * Q, n * Q), bg); return im, ImageDraw.Draw(im)
def tram(d, cx, cy, k, mono=None):         # Wagenfront, k = Masse in Bildpunkten je Einheit (Hoehe etwa 100)
    s = k * Q; X = lambda v: cx * Q + v * s; Y = lambda v: cy * Q + v * s
    c = lambda v: mono if mono else v
    box = lambda x0, y0, x1, y1, r, col: d.rounded_rectangle([X(x0), Y(y0), X(x1), Y(y1)], r * s, fill=col)
    line = lambda p, w, col: d.line([(X(a), Y(b)) for a, b in p], fill=col, width=int(w * s), joint='curve')
    line([(-16, -52), (0, -43), (16, -52)], 2.2, c((205, 205, 212, 255))); line([(-17, -52), (17, -52)], 2.2, c((205, 205, 212, 255)))
    box(-34, -42, 34, 40, 9, c((243, 178, 0, 255)))
    hole = (0, 0, 0, 0) if mono else None
    d.polygon([(X(-29), Y(-34)), (X(29), Y(-34)), (X(31.5), Y(4)), (X(-31.5), Y(4))], fill=hole or (23, 24, 26, 255))
    if not mono:
        box(-16, -32.5, 16, -26, 1.2, (255, 150, 30, 255)); d.polygon([(X(-25.5), Y(-23)), (X(25.5), Y(-23)), (X(27.5), Y(1)), (X(-27.5), Y(1))], fill=(124, 160, 178, 255))
    for x in (-20, 20): d.ellipse([X(x - 6.4), Y(13), X(x + 6.4), Y(25.8)], fill=hole or (255, 250, 232, 255))
    if not mono:
        for x in (-7.5, 7.5): d.ellipse([X(x - 3), Y(16.4), X(x + 3), Y(22.4)], fill=(181, 22, 15, 255))
    box(-32, 33, 32, 41, 2, c((44, 46, 50, 255)))
def rails(d, n, top, k):
    s = Q; m = n / 2
    d.polygon([((m - 12 * k) * s, top * s), ((m + 12 * k) * s, top * s), ((m + 34 * k) * s, n * s), ((m - 34 * k) * s, n * s)], fill=(88, 38, 110, 255))
    for g in (-1, 1): d.line([((m + g * 13 * k) * s, top * s), ((m + g * 36 * k) * s, n * s)], fill=(200, 200, 208, 255), width=int(3.2 * k * s))
def save(im, n, name): im.resize((n, n), Image.LANCZOS).save(os.path.join(OUT, name), optimize=True)
LILA = (125, 60, 152, 255)
im, d = canvas(432, LILA); rails(d, 432, 272, 2.35); save(im, 432, 'hintergrund.png')
im, d = canvas(432); tram(d, 216, 214, 2.35); save(im, 432, 'vordergrund.png')
im, d = canvas(432); tram(d, 216, 214, 2.35, (255, 255, 255, 255)); save(im, 432, 'einfarbig.png')
im, d = canvas(192); d.rounded_rectangle([4 * Q, 4 * Q, 188 * Q, 188 * Q], 42 * Q, fill=LILA); r, e = canvas(192); rails(e, 192, 126, 1.35); m = Image.new('L', im.size); ImageDraw.Draw(m).rounded_rectangle([4 * Q, 4 * Q, 188 * Q, 188 * Q], 42 * Q, fill=255); im.paste(r, (0, 0), Image.composite(r.getchannel('A'), Image.new('L', im.size), m)); tram(ImageDraw.Draw(im), 96, 95, 1.45); save(im, 192, 'symbol.png')
open(os.path.join(OUT, '.gdignore'), 'w').close(); print(sorted(os.listdir(OUT)))

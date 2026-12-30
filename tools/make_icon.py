import sys
from PIL import Image, ImageDraw
Q = 4; im = Image.new('RGBA', (256*Q,)*2, (0,0,0,0)); d = ImageDraw.Draw(im); s = lambda *a: [v*Q for v in a]
d.rounded_rectangle(s(8,8,248,248), 52*Q, fill=(125,60,152)); d.polygon(s(96,248,118,200,138,200,160,248), fill=(70,34,88))
d.rounded_rectangle(s(58,36,198,206), 26*Q, fill=(245,184,0)); d.polygon(s(68,54,188,54,192,126,64,126), fill=(22,24,28)); d.polygon(s(76,72,180,72,184,120,72,120), fill=(120,160,178))
d.rectangle(s(98,57,158,68), fill=(255,170,40)); d.rectangle(s(62,188,194,206), fill=(58,61,64))
for x in (84,172): d.ellipse(s(x-13,146,x+13,172), fill=(255,250,235))
for x in (112,144): d.ellipse(s(x-7,152,x+7,166), fill=(170,24,16))
d.line(s(84,250,104,206), fill=(190,192,196), width=5*Q); d.line(s(172,250,152,206), fill=(190,192,196), width=5*Q); d.line(s(100,36,128,14,156,36), fill=(150,155,160), width=4*Q); d.line(s(96,14,160,14), fill=(150,155,160), width=4*Q)
im.resize((256,256), Image.LANCZOS).save(sys.argv[1])

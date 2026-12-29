"""Draw the app icon in every size.

Usage: make_icon.py FONT.ttf    (Noto Sans Devanagari, from github.com/google/fonts, under the Open Font License)
"""
import json, os, sys
from PIL import Image, ImageDraw, ImageFont

if len(sys.argv) != 2:
    sys.exit(__doc__)
folder = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                      'ios/Runner/Assets.xcassets/AppIcon.appiconset')
S = 2048  # Drawn at twice the largest size.
top, bottom = (0xE8, 0x6A, 0x12), (0x9C, 0x2A, 0x0A)
column = Image.new('RGB', (1, S))
for y in range(S):
    column.putpixel((0, y), tuple(round(a + (b - a) * y / S) for a, b in zip(top, bottom)))
icon = column.resize((S, S))
draw = ImageDraw.Draw(icon)
arch, x, y = '#F48A2B', S * .14, S * .13
draw.ellipse((x, y, S - x, y + S - 2 * x), fill=arch)
draw.rectangle((x, y + S / 2 - x, S - x, S), fill=arch)
font = ImageFont.truetype(sys.argv[1], round(S * .62))
font.set_variation_by_axes([100, 700] if font.get_variation_axes()[0]['name'] in (b'Width', 'Width') else [700, 100])
box = draw.textbbox((0, 0), 'ॐ', font=font)
draw.text((S / 2 - (box[0] + box[2]) / 2, S * .53 - (box[1] + box[3]) / 2), 'ॐ', font=font, fill='#FFF1CF')
for image in json.load(open(folder + '/Contents.json'))['images']:
    size = round(float(image['size'].split('x')[0]) * int(image['scale'][0]))
    icon.resize((size, size), Image.LANCZOS).save(f"{folder}/{image['filename']}")

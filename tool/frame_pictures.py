"""Turn plain iPhone screenshots into App Store pictures: a headline above the screen.

Usage: frame_pictures.py IN_FOLDER OUT_FOLDER FONT.ttf   (1320 x 2868, the size Apple asks for)
"""
import os, sys
from PIL import Image, ImageDraw, ImageFont

SIZE = (1320, 2868)
PICTURES = [
    ('1-verse', 'A verse and\nwhat it means', '#C2410C', '#FFFFFF'),
    ('2-home-widgets', 'Verses on your\nHome Screen', '#FFCB57', '#2B1D04'),
    ('3-lock-widgets', 'Verses on your\nLock Screen', '#0B4F6C', '#FFFFFF'),
    ('4-interval', 'A new verse as\noften as you like', '#F9D5DC', '#3A1418'),
    ('5-chapter', 'Read the whole\nchapter', '#1F5B3A', '#FFFFFF'),
    ('6-next-verse', 'Swipe up for\nthe next one', '#EFDDBF', '#2E2212'),
    ('7-topics', 'Ten topics to\nchoose from', '#8E1B1B', '#FFFFFF'),
    ('8-menu', 'Keep the verses\nyou love', '#FFF3DC', '#10263D'),
    ('9-wallpapers', 'Wallpapers for\nyour iPhone', '#2A1A3E', '#FFFFFF'),
]
source, out, font_file = sys.argv[1:]
os.makedirs(out, exist_ok=True)
for name, headline, ground, ink in PICTURES:
    shot = Image.open(f'{source}/{name}.png').convert('RGB')
    page = Image.new('RGB', SIZE, ground)
    draw = ImageDraw.Draw(page)
    font = ImageFont.truetype(font_file, 122)
    draw.multiline_text((SIZE[0] / 2, 330), headline, font=font, fill=ink, anchor='mm', align='center', spacing=24)
    width = 1060
    height = round(shot.height * width / shot.width)
    x, y = (SIZE[0] - width) // 2, 640
    draw.rounded_rectangle((x - 18, y - 18, x + width + 18, y + height + 18), 158, fill='#111111')
    mask = Image.new('L', (width, height), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, width - 1, height - 1), 140, fill=255)
    page.paste(shot.resize((width, height), Image.LANCZOS), (x, y), mask)
    page.save(f'{out}/{name}.png')

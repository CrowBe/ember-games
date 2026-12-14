# /// script
# requires-python = ">=3.10"
# dependencies = ["pillow"]
# ///
"""Draw the app icon (snowflake over a sea with a little boat) and the launch image.

Run: uv run tools/gen_icons.py        (writes Resources/AppIcon*.png, Resources/LaunchLandscape.png)
     uv run tools/gen_icons.py play   (Ember Play: doctor bag and shop awning, into play/Resources/)

Each run also writes the 1024x1024 App Store icon (opaque RGB, as App Store Connect requires)
into the App Store project's asset catalog: appstore/<App>/Assets.xcassets/AppIcon.appiconset/.
"""
import json
import math
import os
import sys

from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(__file__), "..", "Resources")
MASTER = 1024


def gradient(size, top, bottom):
    w, h = size
    img = Image.new("RGB", size)
    d = ImageDraw.Draw(img)
    for y in range(h):
        f = y / max(h - 1, 1)
        d.line([(0, y), (w, y)], fill=tuple(int(a + (b - a) * f) for a, b in zip(top, bottom)))
    return img


def snowflake(d, cx, cy, r, width, color):
    for k in range(6):
        a = math.pi / 3 * k + math.pi / 2
        ex, ey = cx + r * math.cos(a), cy - r * math.sin(a)
        d.line([(cx, cy), (ex, ey)], fill=color, width=width)
        for frac, blen in ((0.5, 0.32), (0.75, 0.22)):
            bx, by = cx + r * frac * math.cos(a), cy - r * frac * math.sin(a)
            for s in (-1, 1):
                ba = a + s * math.pi / 4
                d.line([(bx, by), (bx + r * blen * math.cos(ba), by - r * blen * math.sin(ba))],
                       fill=color, width=int(width * 0.8))
        d.ellipse([ex - width, ey - width, ex + width, ey + width], fill=color)
    d.ellipse([cx - width * 1.4, cy - width * 1.4, cx + width * 1.4, cy + width * 1.4], fill=color)


def icon_master():
    s = MASTER
    img = gradient((s, s), (120, 190, 255), (60, 110, 220))
    d = ImageDraw.Draw(img)
    # Sea.
    d.rectangle([0, s * 0.70, s, s], fill=(30, 150, 200))
    for i in range(9):
        x = i * s / 8
        d.ellipse([x - 80, s * 0.66, x + 80, s * 0.74], fill=(30, 150, 200))
    # Boat.
    hull = [(s * 0.56, s * 0.72), (s * 0.94, s * 0.72), (s * 0.88, s * 0.82), (s * 0.62, s * 0.82)]
    d.polygon(hull, fill=(235, 70, 70))
    d.rectangle([s * 0.745, s * 0.48, s * 0.765, s * 0.72], fill=(120, 80, 50))
    d.polygon([(s * 0.775, s * 0.49), (s * 0.775, s * 0.70), (s * 0.90, s * 0.70)], fill=(255, 250, 240))
    # Big snowflake.
    snowflake(d, s * 0.40, s * 0.40, s * 0.27, int(s * 0.045), (255, 255, 255))
    # Little stars.
    for (x, y, r) in ((0.80, 0.18, 0.035), (0.88, 0.32, 0.022), (0.12, 0.78, 0.025)):
        cx, cy, rr = x * s, y * s, r * s
        pts = []
        for k in range(10):
            a = math.pi / 5 * k - math.pi / 2
            rad = rr if k % 2 == 0 else rr * 0.45
            pts.append((cx + rad * math.cos(a), cy + rad * math.sin(a)))
        d.polygon(pts, fill=(255, 215, 80))
    return img


def launch_image():
    w, h = 1024, 768
    img = gradient((w, h), (150, 205, 255), (210, 235, 255))
    d = ImageDraw.Draw(img)
    d.ellipse([-200, h * 0.72, w * 0.6, h * 1.4], fill=(250, 252, 255))
    d.ellipse([w * 0.35, h * 0.76, w + 250, h * 1.4], fill=(240, 246, 255))
    snowflake(d, w / 2, h * 0.42, 120, 20, (255, 255, 255))
    return img


def star(d, cx, cy, rr, color):
    pts = []
    for k in range(10):
        a = math.pi / 5 * k - math.pi / 2
        rad = rr if k % 2 == 0 else rr * 0.45
        pts.append((cx + rad * math.cos(a), cy + rad * math.sin(a)))
    d.polygon(pts, fill=color)


def awning(d, x0, y0, x1, y1, stripes, c1, c2):
    """Striped shop awning with a scalloped edge."""
    w = (x1 - x0) / stripes
    for i in range(stripes):
        c = c1 if i % 2 == 0 else c2
        d.polygon([(x0 + i * w, y0), (x0 + (i + 1) * w, y0), (x0 + (i + 1) * w + 6, y1), (x0 + i * w - 6, y1)], fill=c)
        d.ellipse([x0 + i * w - 6, y1 - w * 0.4, x0 + (i + 1) * w + 6, y1 + w * 0.4], fill=c)


def play_icon_master():
    s = MASTER
    img = gradient((s, s), (255, 214, 120), (255, 150, 90))
    d = ImageDraw.Draw(img)
    # Shop awning across the top.
    awning(d, s * 0.06, s * 0.10, s * 0.94, s * 0.26, 8, (232, 52, 60), (255, 250, 240))
    # Counter.
    d.rounded_rectangle([s * 0.06, s * 0.80, s * 0.94, s * 0.95], radius=40, fill=(150, 90, 55))
    # Doctor bag: body, handle, white cross.
    bx0, by0, bx1, by1 = s * 0.22, s * 0.42, s * 0.78, s * 0.80
    d.arc([s * 0.36, s * 0.30, s * 0.64, s * 0.56], 180, 360, fill=(90, 50, 35), width=int(s * 0.045))
    d.rounded_rectangle([bx0, by0, bx1, by1], radius=int(s * 0.08), fill=(215, 45, 55))
    d.rounded_rectangle([bx0, by0, bx1, by0 + s * 0.07], radius=int(s * 0.04), fill=(180, 30, 42))
    cx, cy, a, t = s * 0.50, s * 0.62, s * 0.15, s * 0.055
    d.rectangle([cx - a, cy - t, cx + a, cy + t], fill=(255, 255, 255))
    d.rectangle([cx - t, cy - a, cx + t, cy + a], fill=(255, 255, 255))
    for (x, y, r) in ((0.84, 0.46, 0.04), (0.14, 0.50, 0.03), (0.88, 0.66, 0.025)):
        star(d, x * s, y * s, r * s, (255, 255, 255))
    return img


def play_launch_image():
    w, h = 1024, 768
    img = gradient((w, h), (255, 226, 160), (255, 190, 130))
    d = ImageDraw.Draw(img)
    awning(d, w * 0.30, h * 0.20, w * 0.70, h * 0.32, 8, (232, 52, 60), (255, 250, 240))
    cx, cy, a, t = w / 2, h * 0.58, 90, 32
    d.ellipse([cx - 150, cy - 150, cx + 150, cy + 150], fill=(255, 250, 240))
    d.rectangle([cx - a, cy - t, cx + a, cy + t], fill=(232, 52, 60))
    d.rectangle([cx - t, cy - a, cx + t, cy + a], fill=(232, 52, 60))
    return img


def main():
    global OUT
    play = "play" in sys.argv[1:]
    if play:
        OUT = os.path.join(os.path.dirname(__file__), "..", "play", "Resources")
    master = play_icon_master() if play else icon_master()
    sizes = {
        "AppIcon29x29": 29, "AppIcon29x29@2x": 58,
        "AppIcon40x40": 40, "AppIcon40x40@2x": 80,
        "AppIcon76x76": 76, "AppIcon76x76@2x": 152,
        "AppIcon83.5x83.5@2x": 167,
    }
    for name, px in sizes.items():
        master.resize((px, px), Image.LANCZOS).save(os.path.join(OUT, f"{name}.png"), optimize=True)
    (play_launch_image() if play else launch_image()).save(os.path.join(OUT, "LaunchLandscape.png"), optimize=True)
    write_appstore_icon(master, "EmberPlay" if play else "EmberGames")


def write_appstore_icon(master, app):
    """Single-size app icon for the Xcode asset catalog (Xcode 14+ derives every size from it)."""
    out = os.path.join(os.path.dirname(__file__), "..", "appstore", app, "Assets.xcassets", "AppIcon.appiconset")
    os.makedirs(out, exist_ok=True)
    master.convert("RGB").resize((1024, 1024), Image.LANCZOS).save(os.path.join(out, "AppIcon-1024.png"), optimize=True)
    contents = {
        "images": [{"filename": "AppIcon-1024.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}],
        "info": {"author": "xcode", "version": 1},
    }
    with open(os.path.join(out, "Contents.json"), "w") as f:
        json.dump(contents, f, indent=2)
        f.write("\n")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Modele (volumes, reflets, ombres) des sprites de vehicules dessines a la main.

Lit les aplats de tools/vehicles/ (les sources) et ecrit dans
src/Actors/Props/Vehicle/<dir>/ : relancable sans cumuler les ombres.
Seule la valeur (HSV) change, par paliers francs ; le masque des pixels pleins
reste identique (collisions). Vu de dessus : symetrique gauche/droite (sauf le
reflet des vitres), le vehicule tourne en ville.
    nix develop --command python3 tools/vehicleShading.py
puis godot --headless --script tools/vehicleSprites.gd (ecar),
python3 tools/citySprites.py traffic, et godot --headless --import.
"""
import colorsys
import os

from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SOURCES = os.path.join(ROOT, "tools/vehicles")
VEH = os.path.join(ROOT, "src/Actors/Props/Vehicle")
FRAME = 150

PAINT = {
    "car": (88, 24, 18),
    "truck": (38, 140, 84),
    "big_truck": (170, 40, 54),
    "scooter": (171, 63, 55),
}
BOX = (150, 156, 166)
GLASS = [(78, 112, 162), (53, 121, 217)]
HUBS = [(76, 76, 76), (80, 83, 89)]
CHASSIS = [(38, 38, 38), (64, 64, 64), (51, 51, 51)]
SEAT = (26, 26, 26)
SHADOW = (0, 0, 0, 97)

# Phares : teintes que Recolor et traffic_cars ne repeignent pas
LENS = (255, 246, 200)
GLINT = (255, 255, 255)
AMBER = (206, 168, 60)
# Couleur du contour deja present dans chaque sprite
RIM = {"car": (30, 9, 7), "truck": (14, 72, 44), "big_truck": (98, 18, 32)}
# Coin haut gauche : de dessus le phare gauche, de profil celui de l'image 0
HEAD_UP = {"car": (57, 3), "truck": (57, 8), "big_truck": (57, 8)}
HEAD_SIDE = {"car": (121, 76), "truck": (129, 78), "big_truck": (135, 77)}
# L : verre, W : reflet, A : ambre, R : cerclage, . : rien
LAMP_UP = [
    "LWWLLLLLR",
    "LWLLLLLLR",
    "LLLLLLLLR",
    "AAAAAAAAR",
    "RRRRRRRR.",
]
LAMP_SIDE = [
    ".RRRR.",
    "RLLWWL",
    "RLLLWL",
    "RLLLLL",
    "RAAAAA",
    ".RRRR.",
]


def shade(color, factor):
    """Change la valeur en gardant teinte et saturation."""
    r, g, b, a = color
    h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
    out = [round(k * 255) for k in colorsys.hsv_to_rgb(h, s, max(0.12, min(1.0, v * factor)))]
    # Recolor ne repeint qu'a partir de 0,3 de saturation : l'arrondi ne doit
    # pas faire passer un pixel de peinture en dessous
    if s >= 0.299:
        while (max(out) - min(out)) / max(out) < 0.302:
            out[out.index(min(out))] -= 1
    return tuple(out) + (a,)


def pixels(im, colors):
    px = im.load()
    return {(x, y) for y in range(im.height) for x in range(im.width)
            if px[x, y][3] == 255 and px[x, y][:3] in colors}


def parts(points):
    """Zones connexes d'un ensemble de pixels."""
    left = set(points)
    while left:
        todo = [left.pop()]
        part = []
        while todo:
            x, y = todo.pop()
            part.append((x, y))
            for n in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if n in left:
                    left.remove(n)
                    todo.append(n)
        yield part


def glass(im, factors):
    """Vitres : bas plus sombre, reflet clair en biais."""
    for part in parts(pixels(im, GLASS)):
        xs = [p[0] for p in part]
        ys = [p[1] for p in part]
        low = max(ys) - (max(ys) - min(ys)) * 0.3
        mid = (min(xs) + max(xs)) // 2 + (min(ys) + max(ys)) // 2
        for x, y in part:
            d = x + y - mid
            if -6 <= d <= -2 or 1 <= d <= 2:
                factors[x, y] = 1.3
            elif y > low:
                factors[x, y] = 0.75


def top(kind, src):
    """Vue de dessus, nez en haut : lumiere au zenith."""
    factors = {}
    px = src.load()
    solid = {(x, y) for y in range(src.height) for x in range(src.width) if px[x, y][3] > 127}
    paint = pixels(src, [PAINT[kind]])
    box = pixels(src, [BOX])
    windows = pixels(src, GLASS)
    # Axe du dessin : le milieu de la peinture
    axis = (min(p[0] for p in paint) + max(p[0] for p in paint)) / 2
    half = max(abs(p[0] - axis) for p in paint)
    rows = {}
    for x, y in solid:
        rows[y] = max(rows.get(y, 0), abs(x - axis))
    win_top = min((p[1] for p in windows), default=0)
    win_bottom = max((p[1] for p in windows), default=0)
    box_top = min((p[1] for p in box), default=None)
    for x, y in paint:
        dx = abs(x - axis)
        edge = (rows[y] if kind == "scooter" else half) - dx
        # Scooter etroit : lisere plus fin, sa peinture doit rester dominante
        dark, mid = (1, 2) if kind == "scooter" else (3, 5)
        if edge < dark:
            f = 0.64
        elif edge < mid:
            f = 0.82
        elif dx <= (1 if kind == "scooter" else 7):
            f = 1.38
        else:
            f = 1.0
        # Ombre de l'habitacle sur le capot et le coffre
        if windows and (win_top - 6 <= y < win_top - 1
                        or (box_top is None and win_bottom + 1 < y <= win_bottom + 4)):
            f = min(f, 0.7)
        # Ombre de la caisse sur l'arriere de la cabine
        if box_top is not None and box_top - 7 <= y < box_top:
            f = 0.62
        factors[x, y] = f
    if box:
        x0, x1 = min(p[0] for p in box), max(p[0] for p in box)
        y0, y1 = box_top, max(p[1] for p in box)
        count = 2 if y1 - y0 < 60 else 3
        ribs = [y0 + round((y1 - y0) * (i + 1) / (count + 1)) for i in range(count)]
        for x, y in box:
            edge = min(x - x0, x1 - x, y - y0, y1 - y)
            if edge < 1:
                f = 1.38
            elif min(x - x0, x1 - x) < 4 or y1 - y < 3:
                f = 0.74
            elif any(0 <= y - r < 2 for r in ribs):
                f = 1.3
            elif any(2 <= y - r < 4 for r in ribs):
                f = 0.66
            else:
                f = 1.0
            factors[x, y] = f
    if kind == "scooter":
        # Selle : un reflet le long de l'axe
        for x, y in pixels(src, [SEAT]):
            if abs(x - axis) <= 2:
                factors[x, y] = 1.6
    glass(src, factors)
    return factors


def side(kind, src):
    """Une image de profil (avant a droite) : lumiere du haut."""
    factors = {}
    px = src.load()
    paint = pixels(src, [PAINT[kind]])
    box = pixels(src, [BOX])
    black = pixels(src, [(0, 0, 0)])

    def empty(x, y):
        return y < 0 or px[x, y][3] < 128

    bottom = max(p[1] for p in paint)
    box_right = max((p[0] for p in box), default=None)
    low, lower = (4, 8) if kind == "scooter" else (8, 13)
    for x, y in paint:
        f = 1.0
        if y > bottom - low:
            f = 0.64
        elif y > bottom - lower:
            f = 0.82
        # Passages de roue
        if y > bottom - 16 and any((x + i, y + j) in black
                                   for i in range(-5, 6) for j in range(0, 6)):
            f = 0.64
        # Ombre de la caisse sur la cabine
        if box_right is not None and x - box_right <= 6:
            f = 0.64
        # Lisere clair en haut des volumes
        if any(empty(x, y - k) for k in range(1, 5)):
            f = 1.4
        factors[x, y] = f
    if box:
        x0, x1 = min(p[0] for p in box), max(p[0] for p in box)
        y0, y1 = min(p[1] for p in box), max(p[1] for p in box)
        step = 18
        for x, y in box:
            f = 1.0
            if y - y0 < 3:
                f = 1.38
            elif y1 - y < 7:
                f = 0.74
            elif x0 + 8 < x < x1 - 8:
                rib = (x - x0) % step
                if rib < 2:
                    f = 0.68
                elif rib < 4:
                    f = 1.22
            factors[x, y] = f
        # Ombre sous la caisse
        for x, y in pixels(src, CHASSIS):
            if x0 <= x <= x1 and y1 < y <= y1 + 7:
                factors[x, y] = 0.62
    glass(src, factors)
    return factors


def hub_lights(im):
    """Un point clair sur chaque moyeu."""
    px = im.load()
    for part in parts(pixels(im, HUBS)):
        if len(part) < 12:
            continue
        xs = sorted(p[0] for p in part)
        ys = sorted(p[1] for p in part)
        cx, cy = (xs[0] + xs[-1]) // 2, (ys[0] + ys[-1]) // 2
        for x in (cx - 1, cx):
            for y in (cy - 1, cy):
                px[x, y] = (158, 160, 168, 255)


def ground_shadow(kind, im):
    """Ombre au sol aplatie, aux bouts en escalier, dans l'emprise de l'ancienne."""
    px = im.load()
    old = [(x, y) for y in range(im.height) for x in range(im.width) if 0 < px[x, y][3] < 128]
    x0, x1 = min(p[0] for p in old), max(p[0] for p in old)
    y1 = max(p[1] for p in old)
    for p in old:
        px[p] = (0, 0, 0, 0)
    # Retrait aux bouts, ligne par ligne en partant du haut
    insets = [4, 0, 4] if kind == "scooter" else [7, 3, 1, 0, 1, 4]
    for row, inset in enumerate(insets):
        y = y1 - len(insets) + 1 + row
        for x in range(x0 + inset, x1 - inset + 1):
            if px[x, y][3] == 0:
                px[x, y] = SHADOW


def apply(im, factors):
    px = im.load()
    for p, f in factors.items():
        if f != 1.0:
            px[p] = shade(px[p], f)


def headlights(kind, view, src, im):
    """Phares peints dans la sortie, apres le modele : ils ne sont pas assombris."""
    colors = {"L": LENS, "W": GLINT, "A": AMBER, "R": RIM[kind]}
    px = im.load()
    if view == "up":
        lamp, (x0, y0) = LAMP_UP, HEAD_UP[kind]
    else:
        lamp, (x0, y0) = LAMP_SIDE, HEAD_SIDE[kind]
        # La carrosserie vibre : meme ecart que le haut de la peinture
        first = src[0]
        src = src[1]
        y0 += (min(p[1] for p in pixels(src, [PAINT[kind]]))
               - min(p[1] for p in pixels(first, [PAINT[kind]])))
    for j, row in enumerate(lamp):
        for i, key in enumerate(row):
            if key == ".":
                continue
            # De dessus : le phare droit en miroir de l'axe x = 78,5
            for x in (x0 + i, 157 - x0 - i) if view == "up" else (x0 + i,):
                if px[x, y0 + j][3] == 255:
                    px[x, y0 + j] = colors[key] + (255,)


def main():
    for kind in PAINT:
        for view in ("up", "right"):
            name = "%s_idle_%s.png" % (kind, view)
            sheet = Image.open(os.path.join(SOURCES, name)).convert("RGBA")
            first = sheet.crop((0, 0, FRAME, sheet.height))
            for x in range(0, sheet.width, FRAME):
                frame = sheet.crop((x, 0, x + FRAME, sheet.height))
                factors = top(kind, frame) if view == "up" else side(kind, frame)
                out = frame.copy()
                apply(out, factors)
                if kind in HEAD_UP:
                    headlights(kind, view, frame if view == "up" else (first, frame), out)
                if view == "right":
                    hub_lights(out)
                    ground_shadow(kind, out)
                sheet.paste(out, (x, 0))
            sheet.save(os.path.join(VEH, kind, name))


if __name__ == "__main__":
    main()

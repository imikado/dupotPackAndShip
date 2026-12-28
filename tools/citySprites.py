#!/usr/bin/env python3
"""Decor du step 3 (ville). Genere dans src/Levels/City/ :
- city_ground.png      : rues, trottoirs, parcs, depot, mobilier, ombres ;
- city_buildings.png   : atlas des immeubles et des arbres ;
- CityDecor.tscn       : scene editable (un Sprite2D + collision par immeuble) ;
- traffic-<n>.png      : la voiture vue de dessus repeinte pour la circulation.
- police.png, police-icon.png : voiture de police, derivee de la voiture, et
  l'icone de sa carte (seules avec l'argument "police", a relancer apres
  vehicleShading.py).
L'argument "traffic" n'ecrit que les traffic-<n>.png.
Les sprites des vehicules (Vehicle/<dir>/<dir>_idle_up.png) sont dessines a la
main (tools/vehicles/, modeles par vehicleShading.py) : ce script ne les
modifie jamais.
La grille suit les constantes de City.gd. Puis : godot --headless --import
"--variant 1" ou "--variant 2" : autre ville (memes rues, depot et entrepot),
sol, toits et scene dans src/Levels/City/Variant<n>/.
"""
import colorsys
import os
import random
import sys

from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
VEH = os.path.join(ROOT, "src/Actors/Props/Vehicle")
CITY = os.path.join(ROOT, "src/Levels/City")

GRID, CELL, MARGIN, ROAD, WALK = 4, 400, 84, 72, 16
WORLD = MARGIN * 2 + CELL * (GRID - 1)
# Pates de maisons (colonne, rangee) ; -1 et GRID-1 = bandes du bord du monde
DEPOT = (0, 2)
WAREHOUSE = (-1, 2)
# Par variante : graine, parcs, places, parkings (0 = la ville d'origine).
# Toujours des pates interieurs, hors depot
VARIANTS = {
    0: (4, [(2, 1)], [(1, 0)], [(0, 1)]),
    1: (14, [(0, 0)], [(2, 2)], [(1, 1)]),
    2: (25, [(1, 2)], [(0, 1)], [(2, 0)]),
}
VARIANT = 0
SEED, PARKS, PLAZAS, PARKINGS = VARIANTS[VARIANT]
SIZE = GRID + 1  # pates par axe, bords compris
YARD = 112  # cour du depot, dans l'angle bas gauche de son pate

rng = random.Random(SEED)

# Remplis par city() pour tools/city3dSprites.py : mobilier (type, x, y,
# horizontal) et style (mur, tuiles ou None) de chaque immeuble, hors entrepot
FURNITURE = []
STYLES = []


def set_variant(variant):
    """Choisit la ville a generer, avant city()."""
    global VARIANT, SEED, PARKS, PLAZAS, PARKINGS, rng
    VARIANT = variant
    SEED, PARKS, PLAZAS, PARKINGS = VARIANTS[variant]
    rng = random.Random(SEED)


def variant_arg(argv):
    """Valeur de "--variant n" dans les arguments, 0 sinon."""
    return int(argv[argv.index("--variant") + 1]) if "--variant" in argv else 0


def out_dir():
    return os.path.join(CITY, "Variant%d" % VARIANT) if VARIANT else CITY


def rgb(c, f=1.0):
    return tuple(max(0, min(255, int(v * f))) for v in c[:3]) + (255,)


def rect(d, x, y, w, h, c):
    if w > 0 and h > 0:
        d.rectangle([x, y, x + w - 1, y + h - 1], fill=c)


def noise(d, x, y, w, h, colors, density):
    for _ in range(int(w * h * density)):
        d.point((x + rng.randrange(w), y + rng.randrange(h)), fill=rng.choice(colors))


def has_lights(i, j):
    """Meme regle que CityLayout.has_lights."""
    corner = i in (0, GRID - 1) and j in (0, GRID - 1)
    return (i + j) % 2 == 0 and not corner


def span(k):
    """Etendue (debut, fin) du pate k sur un axe."""
    a = 0 if k < 0 else MARGIN + k * CELL + ROAD // 2
    b = WORLD if k >= GRID - 1 else MARGIN + (k + 1) * CELL - ROAD // 2
    return a, b


# --- sol ------------------------------------------------------------------

ASPHALT = (52, 56, 72)
PAINT = (196, 198, 210)
YELLOW = (214, 170, 66)


def roads(d):
    rect(d, 0, 0, WORLD, WORLD, rgb(ASPHALT))
    noise(d, 0, 0, WORLD, WORLD, [rgb(ASPHALT, 1.12), rgb(ASPHALT, 0.88), rgb(ASPHALT, 1.06)], 0.09)
    centers = [MARGIN + i * CELL for i in range(GRID)]
    h = ROAD // 2
    for c in centers:
        # Traces de pneus et ligne centrale en pointilles
        for off in (-22, -14, 14, 22):
            noise(d, c + off - 1, 0, 3, WORLD, [rgb(ASPHALT, 0.86)], 0.3)
            noise(d, 0, c + off - 1, WORLD, 3, [rgb(ASPHALT, 0.86)], 0.3)
        for t in range(2, WORLD, 14):
            if all(abs(t + 4 - o) > h + 18 for o in centers):
                rect(d, c - 1, t, 2, 8, rgb(YELLOW))
                rect(d, t, c - 1, 8, 2, rgb(YELLOW))
    for cx in centers:
        for cy in centers:
            for s in (-1, 1):
                # Passages pietons (4 cotes) et ligne d'arret sur la voie d'arrivee
                edge = h + 3 if s > 0 else -h - 13
                for i in range(-h + 3, h - 4, 8):
                    rect(d, cx + i, cy + edge, 4, 10, rgb(PAINT, 0.92))
                    rect(d, cx + edge, cy + i, 10, 4, rgb(PAINT, 0.92))
                # Ligne d'arret aux seuls carrefours a feux, voie de droite
                if has_lights(centers.index(cx), centers.index(cy)):
                    stop = h + 15 if s > 0 else -h - 18
                    rect(d, cx - h + 2 if s < 0 else cx, cy + stop, h - 2, 3, rgb(PAINT))
                    rect(d, cx + stop, cy if s < 0 else cy - h + 2, 3, h - 2, rgb(PAINT))
            if rng.random() < 0.6:
                mx, my = cx + rng.choice((-12, 8)), cy + rng.choice((-12, 8))
                d.ellipse([mx, my, mx + 6, my + 6], fill=rgb(ASPHALT, 0.7), outline=rgb(ASPHALT, 1.3))


def sidewalk(d, x0, y0, x1, y1):
    base = (138, 134, 142)
    rect(d, x0, y0, x1 - x0, y1 - y0, rgb(base))
    for x in range(x0, x1, 8):
        rect(d, x, y0, 1, y1 - y0, rgb(base, 0.86))
    for y in range(y0, y1, 8):
        rect(d, x0, y, x1 - x0, 1, rgb(base, 0.86))
    noise(d, x0, y0, x1 - x0, y1 - y0, [rgb(base, 1.08), rgb(base, 0.9)], 0.05)
    # Bordure claire et caniveau
    d.rectangle([x0 - 1, y0 - 1, x1, y1], outline=rgb((30, 32, 44)))
    d.rectangle([x0, y0, x1 - 1, y1 - 1], outline=rgb((182, 180, 188)))


def tree(r):
    """Arbre vu de dessus, ombre comprise dans le dessin du sol."""
    im = Image.new("RGBA", (r * 2 + 1, r * 2 + 1), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    green = rng.choice([(62, 128, 72), (84, 140, 62), (52, 112, 82)])
    d.ellipse([0, 0, r * 2, r * 2], fill=rgb(green, 0.5))
    d.ellipse([1, 1, r * 2 - 2, r * 2 - 2], fill=rgb(green, 0.85))
    d.ellipse([2, 2, int(r * 1.3), int(r * 1.3)], fill=rgb(green, 1.15))
    for _ in range(r * r):
        x, y = rng.randrange(2, r * 2 - 1), rng.randrange(2, r * 2 - 1)
        if (x - r) ** 2 + (y - r) ** 2 < (r - 1) ** 2:
            d.point((x, y), fill=rgb(green, rng.choice((0.7, 1.3))))
    return im


def shadow(overlay, box, dx=6, dy=6):
    ImageDraw.Draw(overlay).rectangle([box[0] + dx, box[1] + dy, box[2] + dx - 1, box[3] + dy - 1], fill=(8, 8, 24, 100))


def furniture(d, x0, y0, x1, y1, sides):
    """Lampadaires, jardinieres, bancs... sur le trottoir cote rue (sans collision)."""
    for side in sides:
        horizontal = side in "tb"
        a, b = (x0, x1) if horizontal else (y0, y1)
        for t in range(a + 24, b - 16, 22):
            u = {"t": y0 + 5, "b": y1 - 6, "l": x0 + 5, "r": x1 - 6}[side]
            x, y = (t, u) if horizontal else (u, t)
            kind = rng.choice(["lamp", "tree", "tree", "bin", "hydrant", "bench", "", ""])
            if kind:
                FURNITURE.append((kind, x, y, horizontal))
            if kind == "lamp":
                d.ellipse([x - 7, y - 7, x + 7, y + 7], fill=(255, 224, 150, 30))
                d.ellipse([x - 4, y - 4, x + 4, y + 4], fill=(255, 224, 150, 45))
                rect(d, x - 2, y - 2, 4, 4, rgb((40, 42, 54)))
                rect(d, x - 1, y - 1, 2, 2, rgb((255, 232, 160)))
            elif kind == "tree":
                rect(d, x - 4, y - 4, 9, 9, rgb((88, 70, 58)))
                d.ellipse([x - 2, y - 2, x + 6, y + 6], fill=(8, 8, 24, 80))
                d.ellipse([x - 4, y - 4, x + 4, y + 4], fill=rgb((58, 116, 66)))
                d.ellipse([x - 3, y - 3, x + 1, y + 1], fill=rgb((86, 148, 80)))
            elif kind == "bin":
                rect(d, x - 2, y - 2, 5, 5, rgb((58, 96, 92)))
                rect(d, x - 1, y - 1, 3, 3, rgb((34, 56, 56)))
            elif kind == "hydrant":
                rect(d, x - 2, y - 1, 5, 3, rgb((196, 62, 52)))
                rect(d, x - 1, y - 2, 3, 5, rgb((226, 90, 70)))
            elif kind == "bench":
                w, h = (10, 4) if horizontal else (4, 10)
                rect(d, x - w // 2, y - h // 2, w, h, rgb((126, 86, 54)))
                rect(d, x - w // 2, y - h // 2, w if horizontal else 1, 1 if horizontal else h, rgb((168, 120, 74)))


def park(d, x0, y0, x1, y1):
    grass = (60, 106, 68)
    rect(d, x0, y0, x1 - x0, y1 - y0, rgb(grass))
    noise(d, x0, y0, x1 - x0, y1 - y0, [rgb(grass, 1.2), rgb(grass, 0.85)], 0.14)
    cx, cy = (x0 + x1) // 2, (y0 + y1) // 2
    path = (164, 142, 112)
    rect(d, cx - 6, y0, 12, y1 - y0, rgb(path))
    rect(d, x0, cy - 6, x1 - x0, 12, rgb(path))
    noise(d, cx - 6, y0, 12, y1 - y0, [rgb(path, 0.85)], 0.15)
    noise(d, x0, cy - 6, x1 - x0, 12, [rgb(path, 0.85)], 0.15)
    d.ellipse([cx - 17, cy - 17, cx + 17, cy + 17], fill=rgb(path), outline=rgb(path, 0.7))
    d.ellipse([cx - 11, cy - 11, cx + 11, cy + 11], fill=rgb((70, 118, 170)), outline=rgb((172, 172, 184)), width=2)
    d.arc([cx - 6, cy - 6, cx + 6, cy + 6], 190, 300, fill=rgb((180, 214, 244)))
    for _ in range(14):
        x, y = rng.randrange(x0 + 3, x1 - 3), rng.randrange(y0 + 3, y1 - 3)
        if abs(x - cx) > 10 and abs(y - cy) > 10:
            rect(d, x, y, 2, 2, rgb(rng.choice([(236, 120, 130), (244, 214, 92), (222, 222, 240)])))


def plaza(d, x0, y0, x1, y1):
    base = (164, 122, 100)
    rect(d, x0, y0, x1 - x0, y1 - y0, rgb(base))
    for y in range(y0, y1, 6):
        rect(d, x0, y, x1 - x0, 1, rgb(base, 0.85))
        for x in range(x0 + (y // 6 % 2) * 4, x1, 8):
            rect(d, x, y, 1, 6, rgb(base, 0.85))
    cx, cy = (x0 + x1) // 2, (y0 + y1) // 2
    for r, c in ((22, (184, 176, 172)), (18, (70, 118, 170)), (7, (184, 176, 172)), (4, (150, 200, 236))):
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=rgb(c), outline=rgb(c, 0.7))
    # Terrasses de cafe : parasols aux quatre coins
    for x, y in ((x0 + 14, y0 + 14), (x1 - 14, y0 + 14), (x0 + 14, y1 - 14), (x1 - 14, y1 - 14)):
        c = rng.choice([(206, 74, 70), (232, 188, 76), (80, 150, 160)])
        d.ellipse([x - 5, y - 5, x + 11, y + 11], fill=(8, 8, 24, 70))
        d.ellipse([x - 8, y - 8, x + 8, y + 8], fill=rgb(c))
        for a in range(0, 360, 90):
            d.pieslice([x - 8, y - 8, x + 8, y + 8], a, a + 45, fill=rgb((236, 232, 220)))
        rect(d, x - 1, y - 1, 2, 2, rgb((60, 50, 50)))


def bays(d, x0, y0, w, rows, color):
    for y in rows:
        for x in range(x0, x0 + w + 1, 20):
            rect(d, x, y, 1, 36, color)


def depot(d, x0, y0, x1, y1):
    base = (86, 88, 100)
    rect(d, x0, y0, x1 - x0, y1 - y0, rgb(base))
    noise(d, x0, y0, x1 - x0, y1 - y0, [rgb(base, 1.1), rgb(base, 0.9)], 0.1)
    bays(d, x0 + 4, 0, 80, [y0 + 8, y0 + 56], rgb(YELLOW))
    # Allee de sortie, a droite, avec ses fleches vers la rue du bas
    for y in (y0 + 26, y0 + 58, y0 + 90):
        d.polygon([(x1 - 22, y), (x1 - 10, y), (x1 - 16, y + 8)], fill=rgb(PAINT, 0.9))
    # Cloture jaune et noire au nord et a l'est
    for x in range(x0, x1, 8):
        rect(d, x, y0, 4, 3, rgb(YELLOW))
        rect(d, x + 4, y0, 4, 3, rgb((34, 34, 40)))
    for y in range(y0, y1 - 24, 8):
        rect(d, x1 - 3, y, 3, 4, rgb(YELLOW))
        rect(d, x1 - 3, y + 4, 3, 4, rgb((34, 34, 40)))


# --- immeubles --------------------------------------------------------------

WALLS = [(184, 112, 84), (196, 170, 128), (104, 136, 150), (150, 96, 108),
         (120, 140, 108), (168, 158, 166), (110, 100, 146), (204, 140, 90)]
TILES = [(168, 74, 62), (92, 98, 132), (138, 90, 64)]
LIT = (250, 214, 124)
DARK_GLASS = (56, 70, 104)


def facade_height(h):
    return 10 if h < 36 else rng.choice((14, 18, 22))


def facade(d, w, h, fh, wall):
    top = h - fh
    rect(d, 0, top, w, fh, rgb(wall, 0.72))
    rect(d, 0, top, w, 1, rgb(wall, 0.45))
    door = rng.randrange(4, max(5, w - 10))
    for y in range(top + 3, h - 4, 7):
        for x in range(3, w - 5, 7):
            if y + 7 >= h - 4 and abs(x - door) < 7:
                continue
            rect(d, x, y, 4, 4, rgb(LIT if rng.random() < 0.3 else DARK_GLASS))
            rect(d, x, y + 4, 4, 1, rgb(wall, 1.15))
    rect(d, door, h - 7, 6, 7, rgb((52, 36, 34)))
    rect(d, door + 4, h - 4, 1, 1, rgb(LIT))
    # Store raye au-dessus de la porte
    if rng.random() < 0.5:
        c = rng.choice([(206, 74, 70), (78, 140, 190), (90, 160, 92)])
        for i in range(12):
            rect(d, door - 3 + i, h - 10, 1, 3, rgb(c if i // 3 % 2 == 0 else (232, 228, 214)))
    rect(d, 0, h - 1, w, 1, rgb(wall, 0.4))


def roof_detail(d, x, y, w, h, roof):
    """Un equipement de toit dans la case (x, y, w, h)."""
    kind = rng.choice(["ac", "ac", "vent", "sky", "tank", "solar", "hatch", "garden", "", ""])
    if w < 12 or h < 12 or not kind:
        return
    cx, cy = x + w // 2, y + h // 2
    dark = rgb(roof, 0.65)
    if kind == "ac":
        rect(d, cx - 3, cy - 2, 9, 9, dark)
        rect(d, cx - 5, cy - 4, 9, 9, rgb((172, 176, 188)))
        d.ellipse([cx - 4, cy - 3, cx + 2, cy + 3], fill=rgb((74, 78, 94)))
        d.line([cx - 4, cy, cx + 2, cy], fill=rgb((140, 144, 158)))
    elif kind == "vent":
        for i in (-5, 1):
            d.ellipse([cx + i + 1, cy, cx + i + 5, cy + 4], fill=dark)
            d.ellipse([cx + i, cy - 2, cx + i + 4, cy + 2], fill=rgb((150, 154, 168)))
    elif kind == "sky":
        rect(d, cx - 6, cy - 4, 12, 9, rgb((210, 212, 222)))
        rect(d, cx - 5, cy - 3, 10, 7, rgb((92, 140, 190)))
        rect(d, cx, cy - 3, 1, 7, rgb((210, 212, 222)))
        d.line([cx - 4, cy + 2, cx - 1, cy - 1], fill=rgb((170, 212, 240)))
    elif kind == "tank":
        d.ellipse([cx - 3, cy - 2, cx + 8, cy + 9], fill=dark)
        d.ellipse([cx - 6, cy - 6, cx + 5, cy + 5], fill=rgb((150, 108, 72)), outline=rgb((90, 62, 46)))
        d.line([cx - 4, cy - 1, cx + 3, cy - 1], fill=rgb((190, 144, 96)))
    elif kind == "solar":
        for j in (-5, 1):
            rect(d, cx - 6, cy + j, 13, 5, rgb((40, 62, 118)))
            for i in range(-6, 7, 4):
                rect(d, cx + i, cy + j, 1, 5, rgb((120, 156, 208)))
    elif kind == "hatch":
        rect(d, cx - 4, cy - 4, 8, 8, dark)
        rect(d, cx - 4, cy - 4, 7, 7, rgb(roof, 1.25))
        rect(d, cx - 1, cy - 1, 2, 1, rgb((40, 40, 50)))
    elif kind == "garden":
        rect(d, cx - 6, cy - 5, 12, 11, rgb((76, 128, 70)))
        noise(d, cx - 6, cy - 5, 12, 11, [rgb((112, 168, 84)), rgb((50, 92, 56))], 0.3)


def roof_top(d, w, top, wall, tiles):
    """Le toit sur (0, 0, w, top) ; tiles = couleur des tuiles, None = toit plat."""
    if tiles:
        # Maison a toit de tuiles : deux pans et un faitage
        half = top // 2
        rect(d, 0, 0, w, half, rgb(tiles, 1.18))
        rect(d, 0, half, w, top - half, rgb(tiles, 0.88))
        for y in range(3, top, 4):
            rect(d, 0, y, w, 1, rgb(tiles, 0.95 if y < half else 0.72))
        rect(d, 0, half - 1, w, 2, rgb(tiles, 1.45))
        rect(d, w - 11, 4, 6, 8, rgb((110, 92, 88)))
        rect(d, w - 11, 4, 6, 2, rgb((52, 44, 48)))
    else:
        roof = tuple(int(c * 0.55 + g * 0.45) for c, g in zip(wall, (118, 118, 132)))
        rect(d, 0, 0, w, top, rgb(roof))
        noise(d, 0, 0, w, top, [rgb(roof, 1.08), rgb(roof, 0.92)], 0.08)
        # Acrotere : rebord clair en haut a gauche, ombre interieure
        d.rectangle([0, 0, w - 1, top - 1], outline=rgb(wall, 1.25), width=2)
        rect(d, 2, 2, w - 4, 2, rgb(roof, 0.7))
        rect(d, 2, 2, 2, top - 4, rgb(roof, 0.7))
        step = 18
        for y in range(6, top - 14, step):
            for x in range(6, w - 14, step):
                roof_detail(d, x, y, step - 2, step - 2, roof)


def building(w, h):
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    wall = rng.choice(WALLS)
    fh = facade_height(h)
    top = h - fh
    tiles = rng.choice(TILES) if w <= 56 and top <= 56 and rng.random() < 0.45 else None
    STYLES.append((wall, tiles))
    roof_top(d, w, top, wall, tiles)
    facade(d, w, h, fh, wall)
    d.rectangle([0, 0, w - 1, h - 1], outline=rgb((26, 22, 36)))
    return im


def warehouse(w, h):
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    roof = (112, 124, 146)
    rect(d, 0, 0, w, h, rgb(roof))
    for y in range(2, h - 16, 5):
        rect(d, 0, y, w, 2, rgb(roof, 0.82))
    # Bande orange dupot et portes de quai
    rect(d, 0, h - 18, w, 18, rgb((190, 120, 62)))
    rect(d, 0, h - 18, w, 3, rgb((236, 160, 70)))
    for x in range(4, w - 12, 16):
        rect(d, x, h - 12, 11, 12, rgb((66, 62, 74)))
        for y in range(h - 10, h, 3):
            rect(d, x, y, 11, 1, rgb((104, 100, 112)))
    d.rectangle([0, 0, w - 1, h - 1], outline=rgb((26, 22, 36)))
    return im


def split(x0, y0, x1, y1):
    """Decoupe un pate en immeubles jointifs (2 px d'ombre entre eux)."""
    w, h = x1 - x0, y1 - y0
    if max(w, h) >= 56 and (max(w, h) > 110 or rng.random() < 0.8):
        if w >= h:
            m = x0 + rng.randrange(28, w - 27)
            return split(x0, y0, m, y1) + split(m, y0, x1, y1)
        m = y0 + rng.randrange(28, h - 27)
        return split(x0, y0, x1, m) + split(x0, m, x1, y1)
    return [(x0, y0, x1, y1)]


# --- assemblage ----------------------------------------------------------------

def city(flat=True):
    """flat=False : sol nu, sans le mobilier ni les ombres peints a plat."""
    FURNITURE.clear()
    STYLES.clear()
    ground = Image.new("RGBA", (WORLD, WORLD))
    d = ImageDraw.Draw(ground)
    roads(d)
    shade = Image.new("RGBA", ground.size, (0, 0, 0, 0))
    deco = Image.new("RGBA", ground.size, (0, 0, 0, 0))
    dd = ImageDraw.Draw(deco)
    buildings, trees, props = [], [], []
    for row in range(SIZE):
        for col in range(SIZE):
            block = (col - 1, row - 1)
            x0, x1 = span(block[0])
            y0, y1 = span(block[1])
            sidewalk(d, x0, y0, x1, y1)
            sides = ("l" if block[0] >= 0 else "") + ("r" if block[0] < GRID - 1 else "")
            sides += ("t" if block[1] >= 0 else "") + ("b" if block[1] < GRID - 1 else "")
            inner = (x0 + (WALK if "l" in sides else 0), y0 + (WALK if "t" in sides else 0),
                     x1 - (WALK if "r" in sides else 0), y1 - (WALK if "b" in sides else 0))
            ix0, iy0, ix1, iy1 = inner

            def build(box):
                for b in split(*box):
                    buildings.append((b, building(b[2] - b[0], b[3] - b[1])))
                    shadow(shade, b)

            if block == DEPOT:
                # La cour touche la rue a gauche et en bas : immeubles au nord
                # et a l'est, a 8 px ; pas de mobilier devant la cour
                top, right = y1 - YARD, x0 + YARD
                furniture(dd, x0, y0, x1, top - 8, sides.replace("b", ""))
                furniture(dd, right + 8, y0, x1, y1, sides.replace("l", ""))
                depot(d, x0, top, right, y1)
                build((ix0, iy0, right, top - 8))
                build((right + 8, iy0, ix1, iy1))
                continue
            furniture(dd, x0, y0, x1, y1, sides)
            if block == WAREHOUSE:
                buildings.append((inner, warehouse(ix1 - ix0, iy1 - iy0)))
                shadow(shade, inner)
            elif block in PARKS:
                park(d, *inner)
                # Trois arbres par quart, hors des allees et du bassin
                cx, cy = (ix0 + ix1) // 2, (iy0 + iy1) // 2
                for sx in (-1, 1):
                    for sy in (-1, 1):
                        for ox, oy in ((118, 112), (50, 100), (100, 42)):
                            r = rng.randrange(9, 13)
                            x = cx + sx * ox + rng.randrange(-3, 4)
                            y = cy + sy * oy + rng.randrange(-3, 4)
                            ImageDraw.Draw(shade).ellipse([x - r + 5, y - r + 5, x + r + 5, y + r + 5], fill=(8, 8, 24, 90))
                            trees.append(((x - r, y - r), tree(r)))
            elif block in PLAZAS:
                middle = (iy0 + iy1) // 2
                plaza(d, ix0, iy0, ix1, middle)
                build((ix0, middle + 8, ix1, iy1))
            elif block in PARKINGS:
                middle = (iy0 + iy1) // 2
                rect(d, ix0, iy0, ix1 - ix0, middle - iy0, rgb((70, 74, 88)))
                noise(d, ix0, iy0, ix1 - ix0, middle - iy0, [rgb((82, 86, 100))], 0.1)
                bays(d, ix0, 0, ix1 - ix0 - 1, [iy0 + 2, middle - 38], rgb(PAINT, 0.8))
                for slot in range((ix1 - ix0) // 20):
                    for y in (iy0 + 6, middle - 34):
                        if rng.random() < 0.45:
                            props.append((ix0 + 2 + slot * 20, y, rng.randrange(3)))
                build((ix0, middle + 8, ix1, iy1))
            else:
                build(inner)
    if flat:
        ground.alpha_composite(shade)
        ground.alpha_composite(deco)
    return ground, buildings, trees, props


def pack(images, width=1024):
    """Rangees successives ; renvoie l'atlas et la region de chaque image."""
    regions, x, y, line = [], 0, 0, 0
    for im in images:
        if x + im.width > width:
            x, y, line = 0, y + line + 1, 0
        regions.append((x, y, im.width, im.height))
        x, line = x + im.width + 1, max(line, im.height)
    atlas = Image.new("RGBA", (width, y + line), (0, 0, 0, 0))
    for im, r in zip(images, regions):
        atlas.paste(im, r[:2])
    return atlas, regions


def scene(buildings, trees, regions):
    res = "res://src/Levels/City/" + ("Variant%d/" % VARIANT if VARIANT else "")
    out = ['[gd_scene format=3]', '',
           '[ext_resource type="Texture2D" path="%scity_ground.png" id="1"]' % res,
           '[ext_resource type="Texture2D" path="%scity_buildings.png" id="2"]' % res, '']
    nodes = ['[node name="CityDecor" type="Node2D"]', '',
             '[node name="Ground" type="Sprite2D" parent="."]',
             'texture = ExtResource("1")', 'centered = false', '',
             '[node name="Buildings" type="Node2D" parent="."]', 'z_index = 5', '']

    def sprite(name, parent, pos, region):
        nodes.extend(['[node name="%s" type="Sprite2D" parent="%s"]' % (name, parent),
                      'position = Vector2(%d, %d)' % pos, 'texture = ExtResource("2")', 'centered = false',
                      'region_enabled = true', 'region_rect = Rect2(%d, %d, %d, %d)' % region, ''])

    sizes = {}
    for i, ((x0, y0, x1, y1), _) in enumerate(buildings):
        name = "Building%d" % i
        sprite(name, "Buildings", (x0, y0), regions[i])
        w, h = x1 - x0, y1 - y0
        sizes[(w, h)] = "Shape_%d_%d" % (w, h)
        nodes.extend(['[node name="Body" type="StaticBody2D" parent="Buildings/%s"]' % name, '',
                      '[node name="Collision" type="CollisionShape2D" parent="Buildings/%s/Body"]' % name,
                      'position = Vector2(%s, %s)' % (w / 2, h / 2),
                      'shape = SubResource("%s")' % sizes[(w, h)], ''])
    for i, (pos, _) in enumerate(trees):
        sprite("Tree%d" % i, "Buildings", pos, regions[len(buildings) + i])
    for (w, h), name in sorted(sizes.items()):
        out.extend(['[sub_resource type="RectangleShape2D" id="%s"]' % name, 'size = Vector2(%d, %d)' % (w, h), ''])
    with open(os.path.join(out_dir(), "CityDecor.tscn"), "w") as f:
        f.write("\n".join(out + nodes))


def traffic_cars():
    """La voiture dessinee a la main, carrosserie repeinte."""
    car = Image.open(os.path.join(VEH, "car", "car_idle_up.png")).convert("RGBA")
    car = car.crop(car.getchannel("A").point(lambda a: 255 if a > 40 else 0).getbbox())
    cars = []
    for hue, sat, light in ((0.60, 0.8, 1.9), (0.13, 0.9, 2.6), (0.45, 0.6, 1.8), (0.0, 0.05, 2.8), (0.76, 0.55, 1.8)):
        # La source est deja modelee : plafonne pour que les reflets ne
        # saturent pas tous a la meme valeur
        light = min(light, 0.74 / (88 / 255))
        im = car.copy()
        px = im.load()
        for y in range(im.height):
            for x in range(im.width):
                r, g, b, a = px[x, y]
                h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
                # Seuls les rouges (la carrosserie) changent
                if (h < 0.06 or h > 0.94) and s > 0.4 and v > 0.08:
                    c = colorsys.hsv_to_rgb(hue, sat, min(1.0, v * light))
                    px[x, y] = tuple(int(k * 255) for k in c) + (a,)
        cars.append(im)
    return cars


def police_car():
    """Voiture de police vue de dessus (nez en haut), 2 images de gyrophare :
    la voiture du joueur en livree noire et blanche."""
    car = Image.open(os.path.join(VEH, "car", "car_idle_up.png")).convert("RGBA")
    # Pixels pleins seulement : la taille exacte de CityVehicle.body_of("car")
    car = car.crop(car.getchannel("A").point(lambda a: 255 if a > 127 else 0).getbbox())
    black, white, outline = (44, 48, 66), (232, 234, 242), (20, 20, 28)
    px = car.load()
    for y in range(car.height):
        # Toit et portieres blancs ; capot, ailes et coffre noirs
        roof = 34 <= y < 60
        for x in range(car.width):
            r, g, b, a = px[x, y]
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            # Meme critere de rouge que traffic_cars
            if not ((h < 0.06 or h > 0.94) and s > 0.4 and v > 0.08):
                continue
            if v < 0.16:
                c = outline
            elif roof:
                # Paliers du modele resserres pour ne pas saturer le blanc
                c = rgb(white, min(1.0, (v / 0.47) ** 0.5))
            else:
                c = rgb(black, v / 0.35)
            px[x, y] = tuple(c[:3]) + (a,)
    dark, red, blue = outline + (255,), (240, 60, 60), (70, 120, 255)
    sheet = Image.new("RGBA", (car.width * 2, car.height), (0, 0, 0, 0))
    for frame in range(2):
        im = car.copy()
        d = ImageDraw.Draw(im)
        # Gyrophare en travers du toit, centre sur l'axe
        rect(d, 12, 43, 30, 9, dark)
        for i, (x, color) in enumerate(((13, red), (30, blue))):
            on = i == frame
            rect(d, x, 44, 11, 7, rgb(color, 1.0 if on else 0.4))
            rect(d, x, 49, 11, 2, rgb(color, 0.75 if on else 0.3))
            if on:
                rect(d, x + 2, 45, 4, 2, tuple(k + (255 - k) * 2 // 3 for k in color))
        rect(d, 24, 44, 6, 7, (200, 204, 214, 255))
        rect(d, 25, 45, 4, 2, (255, 255, 255, 255))
        sheet.paste(im, (frame * car.width, 0))
    return sheet


def police_icon(sheet):
    """Icone de la carte "bribe" : la premiere image reduite au tiers."""
    im = sheet.crop((0, 0, sheet.width // 2, sheet.height)).resize((18, 27), Image.NEAREST)
    im.putalpha(im.getchannel("A").point(lambda a: 255 if a > 127 else 0))
    return im


def main():
    # "traffic" : n'ecrit que les traffic-<n>.png, sans toucher au decor
    if sys.argv[1:] == ["traffic"]:
        for i, im in enumerate(traffic_cars()):
            im.save(os.path.join(CITY, "traffic-%d.png" % i))
        return
    set_variant(variant_arg(sys.argv))
    os.makedirs(out_dir(), exist_ok=True)
    cars = traffic_cars()
    # Police et circulation sont communes a toutes les villes
    if not VARIANT:
        # "police" : ne genere que cette image, sans toucher au decor
        police = police_car()
        police.save(os.path.join(CITY, "police.png"))
        police_icon(police).save(os.path.join(CITY, "police-icon.png"))
        if sys.argv[1:] == ["police"]:
            return
        for i, im in enumerate(cars):
            im.save(os.path.join(CITY, "traffic-%d.png" % i))
    ground, buildings, trees, props = city()
    # Voitures en stationnement, peintes dans le sol
    for x, y, i in props:
        im = cars[i]
        ground.alpha_composite(im.resize((round(im.width / 3), round(im.height / 3)), Image.NEAREST), (x, y))
    ground.save(os.path.join(out_dir(), "city_ground.png"))
    atlas, regions = pack([b[1] for b in buildings] + [t[1] for t in trees])
    atlas.save(os.path.join(out_dir(), "city_buildings.png"))
    scene(buildings, trees, regions)
    print("ville : %d px, %d immeubles, %d arbres" % (WORLD, len(buildings), len(trees)))


if __name__ == "__main__":
    main()

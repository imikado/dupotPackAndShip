#!/usr/bin/env python3
"""Textures et donnees de la ville en 3D. Genere dans src/Levels/City/View3D/ :
- ground.png      : sol nu et ombres d'immeubles ;
- wall-<n>.png    : facades repetables, une par couleur de mur ;
- shop-<n>.png    : rez-de-chaussee repetables ;
- roofs.png       : atlas des toits, a la taille complete de chaque immeuble ;
- light-<etat>.png, carton, ring, halo, arrow, check : feux et clients ;
- CityBlocks.gd   : emprises, hauteurs, arbres, mobilier et voitures
                    des parkings.
La ville est celle de citySprites.py (memes positions) : lancer celui-ci d'abord
s'il a change. Puis : godot --headless --import
"--variant 1" ou "--variant 2" : seuls ground.png, roofs.png et CityBlocks<n>.gd,
dans src/Levels/City/Variant<n>/ (murs, vitrines et reperes sont communs).
"""
import os
import random
import sys

from PIL import Image, ImageDraw

import citySprites as c

OUT = os.path.join(c.CITY, "View3D")

SHADOW = (8, 8, 24, 100)
SHADOW_SLOPE = 0.25
GROUND_FLOOR = 12  # hauteur d'un etage et du rez-de-chaussee
FRAME = (26, 22, 36)
WAREHOUSE_HEIGHT = 36
WAREHOUSE_WALL, WAREHOUSE_SHOP = 7, 3
ORANGE = (190, 120, 62)


def wall_texture(wall):
    """4 etages x 4 travees de 12 px, fenetres encadrees."""
    im = Image.new("RGBA", (48, 48), c.rgb(wall))
    d = ImageDraw.Draw(im)
    c.noise(d, 0, 0, 48, 48, [c.rgb(wall, 1.05), c.rgb(wall, 0.95)], 0.08)
    for y in range(0, 48, 12):
        c.rect(d, 0, y + 11, 48, 1, c.rgb(wall, 0.8))
        for x in range(0, 48, 12):
            c.rect(d, x + 2, y + 2, 8, 8, c.rgb(wall, 0.55))
            glass = c.LIT if c.rng.random() < 0.3 else c.DARK_GLASS
            c.rect(d, x + 3, y + 3, 6, 6, c.rgb(glass))
            c.rect(d, x + 2, y + 9, 8, 1, c.rgb(wall, 1.25))
    return im


def shop_texture(base, awning, lit):
    """Une porte, deux vitrines et un store raye."""
    im = Image.new("RGBA", (48, 12), c.rgb(base))
    d = ImageDraw.Draw(im)
    glass = c.LIT if lit else c.DARK_GLASS
    for x, w in ((3, 16), (31, 14)):
        c.rect(d, x - 1, 4, w + 2, 7, c.rgb(base, 0.55))
        c.rect(d, x, 5, w, 5, c.rgb(glass))
        c.rect(d, x + w // 2, 5, 1, 5, c.rgb(base, 0.55))
    c.rect(d, 22, 3, 6, 9, c.rgb((52, 36, 34)))
    c.rect(d, 23, 4, 4, 3, c.rgb(c.DARK_GLASS))
    c.rect(d, 26, 8, 1, 1, c.rgb(c.LIT))
    # Store raye, au-dessus des vitrines seulement
    for x0, w in ((1, 20), (29, 18)):
        for i in range(w):
            color = awning if i // 3 % 2 == 0 else (232, 228, 214)
            c.rect(d, x0 + i, 1, 1, 3 if i // 3 % 2 == 0 else 2, c.rgb(color))
    c.rect(d, 0, 0, 48, 1, c.rgb(base, 0.6))
    c.rect(d, 0, 11, 22, 1, c.rgb(base, 0.45))
    c.rect(d, 28, 11, 20, 1, c.rgb(base, 0.45))
    return im


def roof_texture(w, h, wall, tiles):
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    c.roof_top(d, w, h, wall, tiles)
    d.rectangle([0, 0, w - 1, h - 1], outline=c.rgb(FRAME))
    return im


def warehouse_roof(w, h):
    """Toit de tole et bande orange, sans les portes de quai peintes."""
    im = c.warehouse(w, h)
    d = ImageDraw.Draw(im)
    c.rect(d, 1, h - 15, w - 2, 14, c.rgb(ORANGE))
    return im


def disc(size, color, inner=0.0):
    """Disque de pixels ; inner > 0 : anneau."""
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    half = size / 2
    for y in range(size):
        for x in range(size):
            r = ((x + 0.5 - half) ** 2 + (y + 0.5 - half) ** 2) ** 0.5
            if inner <= r <= half:
                im.putpixel((x, y), color)
    return im


def halo_texture():
    """Lumiere au sol d'un lampadaire : quatre paliers, 1 px par px du monde."""
    im = Image.new("RGBA", (22, 22), (0, 0, 0, 0))
    for size, alpha in ((22, 64), (17, 128), (12, 192), (7, 255)):
        ring = disc(size, (255, 255, 255, alpha))
        im.paste(ring, ((22 - size) // 2,) * 2, ring.point(lambda v: 255 if v else 0))
    return im


def pattern(rows, palette):
    im = Image.new("RGBA", (len(rows[0]), len(rows)), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x, key in enumerate(row):
            if key in palette:
                im.putpixel((x, y), palette[key])
    return im


def marker_textures():
    """Feux, carton, anneau, fleche, coche et halo : aucun tirage au sort."""
    lamps = ((255, 51, 38), (255, 166, 13), (51, 255, 89))
    for lit, name in enumerate(("red", "orange", "green")):
        # Boitier horizontal, a l'americaine : rouge, orange, vert de gauche
        # a droite pour le conducteur
        im = Image.new("RGBA", (18, 8), c.rgb((242, 191, 38)))
        d = ImageDraw.Draw(im)
        c.rect(d, 1, 1, 16, 6, c.rgb((20, 20, 26)))
        for k, lamp in enumerate(lamps):
            color = c.rgb(lamp, 1.0 if k == lit else 0.22)
            c.rect(d, 2 + k * 5, 3, 4, 2, color)
            c.rect(d, 3 + k * 5, 2, 2, 4, color)
        c.rect(d, 3 + lit * 5, 3, 1, 1, (255, 240, 225, 255))
        im.save(os.path.join(OUT, "light-%s.png" % name))

    carton = Image.new("RGBA", (10, 10), c.rgb((61, 41, 26)))
    d = ImageDraw.Draw(carton)
    c.rect(d, 1, 1, 8, 8, c.rgb((184, 133, 77)))
    c.rect(d, 4, 1, 2, 8, c.rgb((230, 199, 128)))
    carton.save(os.path.join(OUT, "carton.png"))

    gold = (255, 214, 92, 255)
    disc(24, gold, 10.0).save(os.path.join(OUT, "ring.png"))
    halo_texture().save(os.path.join(OUT, "halo.png"))
    pattern(("...#####...",
             "...#ooo#...",
             "...#ooo#...",
             "...#ooo#...",
             "...#ooo#...",
             "####ooo####",
             "#ooooooooo#",
             ".#ooooooo#.",
             "..#ooooo#..",
             "...#ooo#...",
             "....#o#....",
             ".....#....."), {"#": c.rgb(FRAME), "o": gold}).save(os.path.join(OUT, "arrow.png"))
    pattern(("......##",
             ".....###",
             "##..###.",
             "#####...",
             ".###....",
             "..#....."), {"#": (115, 217, 128, 255)}).save(os.path.join(OUT, "check.png"))


def height_of(area):
    if area < 1200:
        return c.rng.choice((24, 36))
    if area < 2500:
        return c.rng.choice((36, 48, 60))
    return c.rng.choice((60, 72, 84))


def shadows(ground, blocks):
    """Ombres balayees depuis le pied des murs, sans cumul des opacites."""
    overlay = Image.new("RGBA", ground.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(overlay)
    for (x0, y0, x1, y1), height in blocks:
        s = round(height * SHADOW_SLOPE)
        x1, y1 = x1 - 1, y1 - 1
        d.polygon([(x0, y0), (x1, y0), (x1 + s, y0 + s), (x1 + s, y1 + s),
                   (x0 + s, y1 + s), (x0, y1)], fill=SHADOW)
    ground.alpha_composite(overlay)


def num(v):
    return "%g" % v


def blocks_script(entries, trees, furniture, parked, name):
    out = ["# Généré par tools/city3dSprites.py, ne pas modifier",
           "class_name %s" % name, "extends RefCounted", "",
           "## rect : emprise au sol dans le monde ; roof : region dans roofs.png",
           "const BUILDINGS: Array[Dictionary] = ["]
    for r, height, wall, shop, roof in entries:
        out.append('\t{"rect": Rect2(%d, %d, %d, %d), "height": %.1f, "wall": %d, "shop": %d, "roof": Rect2(%d, %d, %d, %d)},'
                   % (r + (height, wall, shop) + roof))
    out += ["]", "", "const TREES: Array[Dictionary] = ["]
    for x, y, radius in trees:
        out.append('\t{"pos": Vector2(%s, %s), "radius": %.1f},' % (num(x), num(y), radius))
    out += ["]", "", "const FURNITURE: Array[Dictionary] = ["]
    for kind, x, y, horizontal in furniture:
        out.append('\t{"kind": "%s", "pos": Vector2(%d, %d), "horizontal": %s},'
                   % (kind, x, y, "true" if horizontal else "false"))
    out += ["]", "", "## Voitures des parkings : centre, et couleur (traffic-<skin>.png)",
            "const PARKED: Array[Dictionary] = ["]
    for x, y, skin in parked:
        out.append('\t{"pos": Vector2(%s, %s), "skin": %d},' % (num(x), num(y), skin))
    out += ["]", ""]
    return "\n".join(out)


def main():
    variant = c.variant_arg(sys.argv)
    c.set_variant(variant)
    out = c.out_dir() if variant else OUT
    name = "CityBlocks%s" % (variant or "")
    os.makedirs(out, exist_ok=True)
    ground, buildings, trees, props = c.city(flat=False)
    styles = list(c.STYLES)
    furniture = list(c.FURNITURE)
    # Nos tirages n'ont aucun effet sur la ville, deja construite
    c.rng = random.Random(7)

    for i, wall in enumerate(c.WALLS):
        texture = wall_texture(wall)
        if not variant:
            texture.save(os.path.join(OUT, "wall-%d.png" % i))
    shops = (((92, 78, 84), (206, 74, 70), True), ((104, 104, 120), (78, 140, 190), False),
             ((120, 96, 80), (90, 160, 92), True), ((78, 82, 100), (232, 188, 76), False))
    for i, shop in enumerate(shops):
        if not variant:
            shop_texture(*shop).save(os.path.join(OUT, "shop-%d.png" % i))

    warehouse_rect = (0, c.span(c.WAREHOUSE[1])[0] + c.WALK)
    roofs, meta, shadowed = [], [], []
    style = iter(styles)
    for box, _ in buildings:
        x0, y0, x1, y1 = box
        w, h = x1 - x0, y1 - y0
        if (x0, y0) == warehouse_rect:
            height, wall_index, shop = WAREHOUSE_HEIGHT, WAREHOUSE_WALL, WAREHOUSE_SHOP
            roofs.append(warehouse_roof(w, h))
        else:
            wall, tiles = next(style)
            height, wall_index, shop = height_of(w * h), c.WALLS.index(wall), c.rng.randrange(len(shops))
            roofs.append(roof_texture(w, h, wall, tiles))
        meta.append(((x0, y0, w, h), height, wall_index, shop))
        shadowed.append((box, height))
    assert next(style, None) is None, "un style d'immeuble n'a pas ete utilise"

    shadows(ground, shadowed)
    # Voitures en stationnement : plus peintes dans le sol, ce sont des sprites
    cars = c.traffic_cars()
    parked = []
    for x, y, i in props:
        w, h = round(cars[i].width / 3), round(cars[i].height / 3)
        parked.append((x + w / 2, y + h / 2, i))
    ground.save(os.path.join(out, "ground.png"))

    if not variant:
        marker_textures()
    atlas, regions = c.pack(roofs)
    atlas.save(os.path.join(out, "roofs.png"))

    centers = []
    for (x, y), im in trees:
        radius = (im.width - 1) // 2
        centers.append((x + radius, y + radius, radius))
    entries = [m + (region,) for m, region in zip(meta, regions)]
    with open(os.path.join(out, name + ".gd"), "w", encoding="utf-8") as f:
        f.write(blocks_script(entries, centers, furniture, parked, name))
    print("ville 3D : %d immeubles, %d arbres, %d objets" % (len(entries), len(centers), len(furniture)))


if __name__ == "__main__":
    main()

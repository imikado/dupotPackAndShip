#!/usr/bin/env python3
"""Gordon a pied en ville, vu de dessus : un loup gris (grosse tete, grandes
oreilles, museau, queue touffue), aux couleurs des sprites du joueur.
Genere src/Actors/Players/Gordon/city-walk.png : images de 48x48,
4 colonnes de marche, 2 lignes (mains vides, puis portant). Le haut de l'image
est l'avant, son centre la position de Gordon (16 px du monde par image).
    nix develop --command python3 tools/cityGordonSprites.py
Et city-scooter.png, 3 images en ligne : au guidon du scooter, a terre, se
releve. Leur tete est reprise de city-walk.png, retouche a la main : la planche
de marche n'est donc reecrite qu'avec --walk.
puis : godot --headless --import
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "src",
                   "Actors", "Players", "Gordon", "city-walk.png")
SCOOTER = os.path.join(os.path.dirname(OUT), "city-scooter.png")
# Contour de la tete (oreilles couchees comprises) dans la premiere image de
# marche les bras tendus : la seule sans pattes contre les joues
HEAD = [(20, 0), (27, 0), (30, 9), (36, 15), (38, 22), (34, 26), (13, 26),
        (9, 22), (11, 15), (17, 9)]
SIZE = 48

GREY = (132, 126, 135)
DARK_GREY = (107, 103, 110)
LIGHT_GREY = (190, 184, 194)
LINE = (34, 32, 52)
PANTS = (63, 63, 116)
TRIM = (232, 148, 58)
WHITE = (255, 255, 255)
EYE = (106, 190, 48)


def mirror(points):
    """Symetrique gauche/droite autour du milieu de l'image."""
    return [(SIZE - 1 - x, y) for x, y in points]


def stamp(im, mask, color):
    """Colle un masque plein cerne d'un contour de 1 px."""
    im.paste(LINE + (255,), (0, 0), mask.filter(ImageFilter.MaxFilter(3)))
    im.paste(color + (255,), (0, 0), mask)


def part(im, shape, xy, color):
    """Une forme pleine cernee, sans antialiasing."""
    mask = Image.new("L", im.size, 0)
    d = ImageDraw.Draw(mask)
    if shape == "oval":
        d.ellipse(xy, fill=255)
    else:
        d.polygon(xy, fill=255)
    stamp(im, mask, color)


def tail(im, step):
    """Queue touffue : base etroite, courbe, bout clair, balance a la marche."""
    pts = [(23.5, 32), (22 - step * 2, 41), (25 + step * 3, 44),
           (36 + step * 4, 39)]
    fur = Image.new("L", im.size, 0)
    tip = Image.new("L", im.size, 0)
    for i in range(31):
        t = i / 30
        w = ((1 - t) ** 3, 3 * t * (1 - t) ** 2, 3 * t ** 2 * (1 - t), t ** 3)
        x, y = [sum(k * p[axis] for k, p in zip(w, pts)) for axis in (0, 1)]
        # Rayon : mince a la base, gonfle aux deux tiers, pointe au bout
        r = 1.2 + 2.8 * t / 0.65 if t < 0.65 else 4 - 3.2 * (t - 0.65) / 0.35
        for mask in ([fur, tip] if t >= 0.75 else [fur]):
            ImageDraw.Draw(mask).ellipse([x - r, y - r, x + r, y + r], fill=255)
    stamp(im, fur, GREY)
    im.paste(LIGHT_GREY + (255,), (0, 0), tip)


def paw(im, x, y):
    """Une patte : boule de poils aux doigts clairs, x, y son coin."""
    part(im, "oval", [x, y, x + 6, y + 7], DARK_GREY)
    d = ImageDraw.Draw(im)
    d.rectangle([x + 1, y + 1, x + 5, y + 2], fill=LIGHT_GREY)
    d.line([(x + 3, y), (x + 3, y + 2)], fill=LINE)


def frame(step, carrying):
    im = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # step : 0 pieds joints, 1 pied gauche devant, -1 pied droit devant
    # Pattes arriere, ecartees de la queue
    for x, side in ((10, 1), (31, -1)):
        paw(im, x, 29 - step * side * 5)
    tail(im, step)
    # Pattes avant, a l'oppose de la patte arriere du meme cote
    for side, flip in ((1, list), (-1, mirror)):
        if carrying:
            # Tendues devant, ecartees de la largeur du carton
            part(im, "poly", flip([(9, 22), (14, 24), (8, 8), (3, 9)]), GREY)
        else:
            lead = -step * side
            x = 5 if side == 1 else SIZE - 12
            y = 19 - lead * 7
            part(im, "poly", flip([(10, 22), (15, 26), (11, y + 5), (6, y + 4)]), GREY)
            paw(im, x, y)
    # Hanches, puis epaules, bas du dos violet et sangle orange en travers
    part(im, "oval", [16, 26, 31, 34], GREY)
    part(im, "oval", [12, 20, 35, 31], GREY)
    d.chord([14, 20, 33, 30], 35, 145, fill=PANTS)
    d.line([(14, 24), (20, 28), (31, 29)], fill=TRIM, width=2)
    # Grandes oreilles dressees, ecartees, interieur clair
    for flip in (list, mirror):
        part(im, "poly", flip([(13, 18), (8, 3), (21, 11)]), GREY)
        d.polygon(flip([(13, 14), (10, 6), (17, 11)]), fill=LIGHT_GREY)
    # Mains tendues, a cote des oreilles
    if carrying:
        for x in (3, SIZE - 10):
            paw(im, x, 4)
    # Tete aux joues en touffes de poils
    cheek = [(18, 11), (14, 14), (13, 18), (8, 21), (13, 22), (10, 26),
             (16, 25), (18, 28), (23, 26)]
    part(im, "poly", cheek + mirror(cheek)[::-1], GREY)
    # Museau qui s'affine en pointe, petite truffe
    muzzle = [(17, 18), (19, 12), (21, 5), (22, 3)]
    part(im, "poly", muzzle + mirror(muzzle)[::-1], GREY)
    bridge = [(21, 15), (22, 8), (23, 6)]
    d.polygon(bridge + mirror(bridge)[::-1], fill=LIGHT_GREY)
    d.rectangle([22, 3, 25, 4], fill=LINE)
    # Sourcils epais et yeux verts, comme le joueur
    for x, s in ((15, 1), (32, -1)):
        d.polygon([(x, 15), (x + s * 1, 14), (x + s * 5, 17), (x + s * 5, 18),
                   (x, 16)], fill=LINE)
        d.rectangle(sorted_x(x + s * 2, x + s * 2, 17, 18), fill=WHITE)
        d.rectangle(sorted_x(x + s * 3, x + s * 4, 18, 19), fill=EYE)
    return im


def sorted_x(x0, x1, y0, y1):
    """Rectangle dont les abscisses peuvent etre donnees dans le desordre."""
    return [min(x0, x1), y0, max(x0, x1), y1]


def head(im, dy=0, closed=False):
    """La tete de la planche de marche, descendue de dy, yeux fermes ou non."""
    walk = Image.open(OUT).convert("RGBA").crop((0, SIZE, SIZE, SIZE * 2))
    mask = Image.new("L", walk.size, 0)
    ImageDraw.Draw(mask).polygon(HEAD, fill=255)
    cut = Image.new("RGBA", walk.size, (0, 0, 0, 0))
    cut.paste(walk, (0, 0), mask)
    if closed:
        d = ImageDraw.Draw(cut)
        for x in (17, 28):
            d.rectangle([x, 17, x + 2, 18], fill=GREY)
            d.line([(x, 18), (x + 2, 18)], fill=LINE)
    im.alpha_composite(cut, (0, dy))


def body(im, dy=0):
    """Hanches, epaules, bas du dos violet et sangle orange en travers."""
    part(im, "oval", [16, 26 + dy, 31, 34 + dy], GREY)
    part(im, "oval", [12, 20 + dy, 35, 31 + dy], GREY)
    d = ImageDraw.Draw(im)
    d.chord([14, 20 + dy, 33, 30 + dy], 35, 145, fill=PANTS)
    d.line([(14, 24 + dy), (20, 28 + dy), (31, 29 + dy)], fill=TRIM, width=2)


def limbs(im, paws, roots):
    """Pattes du cote gauche et leurs symetriques : bras depuis la racine
    jusqu'a la patte, puis la patte."""
    for (x, y), root in zip(paws, roots):
        for flip, px in ((list, x), (mirror, SIZE - 7 - x)):
            part(im, "poly", flip(root + [(x + 5, y + 5), (x + 1, y + 4)]), GREY)
            paw(im, px, y)


def blank():
    return Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))


def riding():
    """Assis au guidon : bras tendus et resserres, pattes arriere aux flancs."""
    im = blank()
    for x in (11, SIZE - 18):
        paw(im, x, 33)
    tail(im, 0)
    limbs(im, [(12, 1)], [[(12, 27), (18, 29)]])
    body(im, 4)
    head(im, 3)
    return im


def sprawled():
    """Etale a plat ventre : membres ecartes, yeux fermes."""
    im = blank()
    tail(im, 1)
    limbs(im, [(1, 6), (4, 39)], [[(13, 22), (17, 28)], [(17, 27), (21, 33)]])
    body(im)
    head(im, closed=True)
    return im


def rising():
    """A quatre pattes, ramasse, en train de se relever."""
    im = blank()
    tail(im, -1)
    limbs(im, [(4, 12), (8, 35)], [[(12, 23), (16, 28)], [(17, 27), (21, 32)]])
    body(im, 2)
    head(im, 1)
    return im


def walk_sheet():
    sheet = Image.new("RGBA", (SIZE * 4, SIZE * 2), (0, 0, 0, 0))
    for row in range(2):
        for col, step in enumerate((0, 1, 0, -1)):
            sheet.paste(frame(step, row == 1), (col * SIZE, row * SIZE))
    sheet.save(OUT)
    print(os.path.normpath(OUT))


def main():
    if "--walk" in sys.argv:
        walk_sheet()
    sheet = Image.new("RGBA", (SIZE * 3, SIZE), (0, 0, 0, 0))
    for col, image in enumerate((riding(), sprawled(), rising())):
        sheet.paste(image, (col * SIZE, 0))
    sheet.save(SCOOTER)
    print(os.path.normpath(SCOOTER))


if __name__ == "__main__":
    main()

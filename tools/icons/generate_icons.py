#!/usr/bin/env python3
"""Genere les icones de Pack & Ship (style des autres jeux dupot : coin orange
avec le « d », disque en degrade, pictogramme pixel art du jeu).

Pictogramme : Gordon (sprite du jeu) a cote d'un carton ferme, un produit
lance au-dessus du carton, ombres = shadow.png du jeu. Les sprites sont agrandis en entier (nearest) sur
l'image 512, le reste est lisse (sur-echantillonne).

Sorties :
  icon.png                      icone du projet Godot (fenetre, export HTML5), 256
  export/icons/<n>x<n>.png      16 a 512 (itch.io, futurs paquets Linux)

Usage : python3 tools/icons/generate_icons.py   (python3-pil)
"""
import os
from PIL import Image, ImageDraw

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))
SIZE = 512
SUPER = 4
# Coordonnees de l'icone SVG commune (viewBox 148.09 x 148.22)
K = SIZE / 148.09265
ORANGE = (238, 95, 0, 255)
GRAD_FROM = (255, 255, 255)
GRAD_TO = (214, 225, 245)
SIZES = [16, 24, 32, 48, 64, 128, 256, 512]


def sprite(path, frame_w=None, frame=0):
    im = Image.open(os.path.join(ROOT, path)).convert("RGBA")
    if frame_w:
        im = im.crop((frame * frame_w, 0, (frame + 1) * frame_w, im.height))
    return im.crop(im.getbbox())


def paste_scaled(canvas, im, scale, center):
    big = im.resize((im.width * scale, im.height * scale), Image.NEAREST)
    x = round(center[0] - big.width / 2)
    y = round(center[1] - big.height / 2)
    canvas.alpha_composite(big, (x, y))


def background():
    s = SIZE * SUPER
    k = K * SUPER
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # coin orange
    d.rounded_rectangle((64.941448 * k, 0, 148.09265 * k, 83.151207 * k), radius=8.9396687 * k, fill=ORANGE)
    # disque en degrade horizontal
    grad = Image.new("RGBA", (s, 1))
    for x in range(s):
        t = x / (s - 1)
        grad.putpixel((x, 0), tuple(round(a + (b - a) * t) for a, b in zip(GRAD_FROM, GRAD_TO)) + (255,))
    grad = grad.resize((s, s))
    mask = Image.new("L", (s, s), 0)
    cx, cy, r = 74.04 * k, 74.11 * k, 74.05 * k
    ImageDraw.Draw(mask).ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)
    img.paste(grad, (0, 0), mask)
    # « d » blanc
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((139.4 * k, 5.2 * k, 143.3 * k, 24.8 * k), radius=0.8 * k, fill="white")
    ex, ey = 134.9 * k, 17.6 * k
    d.ellipse((ex - 6.3 * k, ey - 6.6 * k, ex + 6.3 * k, ey + 6.6 * k), fill="white")
    hole = Image.new("L", (s, s), 0)
    ImageDraw.Draw(hole).ellipse((ex - 2.6 * k, ey - 3.1 * k, ex + 2.6 * k, ey + 3.1 * k), fill=255)
    img.paste(Image.new("RGBA", (s, s), (0, 0, 0, 0)), (0, 0), hole)
    # le trou du « d » ne doit pas percer le coin orange
    corner = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    ImageDraw.Draw(corner).rounded_rectangle((64.941448 * k, 0, 148.09265 * k, 83.151207 * k), radius=8.9396687 * k, fill=ORANGE)
    corner.alpha_composite(img)
    return corner.resize((SIZE, SIZE), Image.LANCZOS)


def main():
    img = background()
    gordon = sprite("src/Actors/Players/Gordon/Player-idle.png", 32, 0)
    box = sprite("src/Actors/Props/Box/box.png", 24, 2)
    product = sprite("src/Actors/Props/Products/product-usbkey.png")
    # ombre pixel du jeu, agrandie comme les sprites (pas d'ellipse lisse)
    shadow = Image.open(os.path.join(ROOT, "src/Actors/Players/Gordon/shadow.png")).convert("RGBA")

    paste_scaled(img, shadow, 10, (185, 436))
    paste_scaled(img, shadow, 7, (372, 431))
    paste_scaled(img, gordon, 10, (185, 290))
    paste_scaled(img, box, 7, (372, 360))
    paste_scaled(img, product, 7, (378, 196))

    out = os.path.join(ROOT, "export", "icons")
    os.makedirs(out, exist_ok=True)
    open(os.path.join(ROOT, "export", ".gdignore"), "a").close()
    for n in SIZES:
        path = os.path.join(out, f"{n}x{n}.png")
        (img if n == SIZE else img.resize((n, n), Image.LANCZOS)).save(path, optimize=True)
        print(path)
    img.resize((256, 256), Image.LANCZOS).save(os.path.join(ROOT, "icon.png"), optimize=True)
    print(os.path.join(ROOT, "icon.png"))


if __name__ == "__main__":
    main()

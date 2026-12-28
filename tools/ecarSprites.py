"""Genere les sprites de la voiture electrique (`ecar`) : petit utilitaire
turquoise a habitacle ouvert, arceau noir, benne a ridelles en carton et
grandes roues degagees. Meme cadrage que `car/` (images de 150x150).

    python3 tools/ecarSprites.py
    godot --headless --import

Teintes : `Recolor.gd` ne doit repeindre que la carrosserie. Le carton, les
clignotants et les phares restent donc dans la plage jaune epargnee
(teinte 0.12 a 0.2), les vitres dans la plage bleue, le reste en gris.
"""
from pathlib import Path

from PIL import Image, ImageDraw

OUT_DIR = Path(__file__).resolve().parent.parent / "src/Actors/Props/Vehicle/ecar"
SIZE = 150

TEAL_HI = (150, 244, 222, 255)
TEAL = (92, 218, 192, 255)
TEAL_MID = (62, 178, 156, 255)
TEAL_LO = (40, 132, 116, 255)
TEAL_OUT = (16, 60, 53, 255)
BOARD_HI = (222, 200, 144, 255)
BOARD = (192, 170, 112, 255)
BOARD_LO = (146, 128, 82, 255)
BOARD_OUT = (74, 65, 42, 255)
BLACK = (14, 14, 16, 255)
FRAME = (36, 37, 41, 255)
FRAME_HI = (84, 86, 92, 255)
SEAT = (54, 55, 60, 255)
SEAT_HI = (92, 94, 100, 255)
FLOOR = (24, 25, 28, 255)
GLASS = (78, 112, 162, 255)
GLASS_HI = (120, 164, 222, 255)
GLASS_LO = (58, 84, 122, 255)
LIGHT = (255, 246, 200, 255)
WHITE = (255, 255, 255, 255)
AMBER = (240, 190, 50, 255)
HUB = (150, 152, 160, 255)


def box(d, x0, y0, x1, y1, fill, outline=None):
    """Rectangle, bornes incluses."""
    d.rectangle((x0, y0, x1, y1), fill=fill, outline=outline)


def side_wheel(d, x, y):
    """Grande roue de 20 px a jante percee ; (x, y) = coin haut gauche."""
    d.ellipse((x, y, x + 19, y + 19), fill=BLACK)
    d.arc((x + 1, y + 1, x + 18, y + 18), 200, 300, fill=FRAME_HI)
    d.ellipse((x + 4, y + 4, x + 15, y + 15), fill=SEAT)
    # Trous de la jante, puis moyeu
    for hx, hy in ((9, 5), (13, 7), (13, 11), (9, 13), (5, 11), (5, 7)):
        box(d, x + hx, y + hy, x + hx + 1, y + hy + 1, BLACK)
    box(d, x + 8, y + 8, x + 11, y + 11, FRAME_HI)
    box(d, x + 9, y + 9, x + 10, y + 10, HUB)


def side_body(d):
    """Caisse de profil, avant a droite."""
    # Chassis sombre, visible entre les roues et sous la benne
    box(d, 54, 90, 122, 95, BLACK)
    # Ridelle en carton
    box(d, 51, 66, 78, 75, BOARD, BOARD_OUT)
    box(d, 52, 67, 77, 67, BOARD_HI)
    box(d, 52, 73, 77, 74, BOARD_LO)
    d.point((51, 66), (0, 0, 0, 0))
    box(d, 72, 69, 73, 70, BOARD_OUT)
    box(d, 75, 69, 76, 70, BOARD_OUT)
    # Benne turquoise en deux panneaux rivetes
    box(d, 49, 75, 79, 91, TEAL, TEAL_OUT)
    box(d, 50, 76, 78, 76, TEAL_HI)
    box(d, 50, 84, 78, 84, TEAL_LO)
    box(d, 50, 85, 78, 90, TEAL_MID)
    for x in (52, 64, 76):
        d.point((x, 78), TEAL_OUT)
        d.point((x, 82), TEAL_OUT)
    box(d, 75, 87, 76, 88, AMBER)
    box(d, 49, 78, 49, 81, AMBER)
    # Interieur : plancher et cloison basse (le haut reste ajoure)
    box(d, 80, 79, 105, 93, FLOOR)
    # Siege : dossier incline, appuie-tete, assise
    d.polygon([(83, 68), (87, 67), (91, 87), (85, 87)], fill=SEAT, outline=BLACK)
    d.line([(84, 69), (87, 85)], fill=SEAT_HI)
    box(d, 86, 86, 97, 90, SEAT, BLACK)
    box(d, 88, 87, 96, 87, SEAT_HI)
    # Volant et colonne
    d.line([(96, 73), (99, 79)], fill=BLACK, width=2)
    d.line([(98, 76), (104, 79)], fill=FRAME_HI)
    # Bas de caisse qui relie la benne au capot
    box(d, 78, 92, 106, 97, TEAL_MID, TEAL_OUT)
    box(d, 79, 93, 105, 93, TEAL)
    # Barre laterale et sangle de portiere
    box(d, 80, 80, 106, 82, FRAME, BLACK)
    d.line([(82, 83), (88, 85), (97, 85), (103, 83)], fill=TEAL)
    # Capot plat, aile echancree, calandre noire
    d.polygon([(105, 76), (121, 77), (124, 79), (124, 91), (105, 91)], fill=TEAL, outline=TEAL_OUT)
    d.line([(106, 77), (121, 78)], fill=TEAL_HI)
    box(d, 106, 85, 123, 90, TEAL_MID)
    box(d, 109, 81, 113, 82, TEAL_OUT)
    box(d, 123, 78, 126, 93, FRAME, BLACK)
    box(d, 125, 80, 125, 91, FRAME_HI)
    # Phare rond et clignotant
    box(d, 121, 80, 126, 85, LIGHT, BLACK)
    box(d, 124, 81, 125, 81, WHITE)
    box(d, 117, 82, 119, 82, AMBER)
    # Pare-brise incline
    d.polygon([(98, 63), (101, 63), (109, 76), (104, 76)], fill=GLASS)
    d.line([(100, 65), (106, 75)], fill=GLASS_HI)
    # Arceau : montant arriere, toit, montant avant
    box(d, 78, 63, 81, 91, FRAME, BLACK)
    box(d, 79, 61, 101, 63, FRAME, BLACK)
    box(d, 80, 61, 100, 61, FRAME_HI)
    box(d, 79, 65, 79, 89, FRAME_HI)
    d.line([(101, 62), (109, 76)], fill=BLACK, width=2)
    d.line([(97, 64), (104, 77)], fill=FRAME, width=2)
    # Retroviseur
    box(d, 101, 72, 103, 77, FRAME_HI, BLACK)


def side_frame(bob):
    """Une image de profil : la caisse vibre de `bob` px, pas les roues."""
    body = Image.new("RGBA", (SIZE, SIZE))
    side_body(ImageDraw.Draw(body))
    frame = Image.new("RGBA", (SIZE, SIZE))
    # alpha_composite refuse un decalage negatif : passer par paste
    frame.paste(body, (0, bob), body)
    d = ImageDraw.Draw(frame)
    side_wheel(d, 53, 84)
    side_wheel(d, 107, 84)
    return frame


def top_wheel(d, x, y):
    box(d, x, y, x + 6, y + 19, BLACK)
    for row in range(y + 2, y + 19, 3):
        box(d, x + 1, row, x + 5, row, FRAME)


def top_view():
    """Vue du dessus, avant en haut ; axe de symetrie entre x = 79 et 80."""
    image = Image.new("RGBA", (SIZE, SIZE))
    d = ImageDraw.Draw(image)
    # Roues degagees et essieux
    box(d, 56, 14, 103, 16, BLACK)
    box(d, 56, 67, 103, 69, BLACK)
    for y in (6, 59):
        top_wheel(d, 53, y)
        top_wheel(d, 100, y)
    # Calandre nervuree, phares, clignotants
    box(d, 61, 2, 98, 7, FRAME, BLACK)
    for x in range(73, 88, 3):
        box(d, x, 3, x, 5, FRAME_HI)
    for x in (62, 89):
        box(d, x, 2, x + 8, 6, LIGHT, BLACK)
        box(d, x + 1, 3, x + 3, 3, WHITE)
    box(d, 58, 5, 60, 6, AMBER)
    box(d, 99, 5, 101, 6, AMBER)
    # Capot
    box(d, 60, 7, 99, 24, TEAL, TEAL_OUT)
    box(d, 61, 8, 98, 8, TEAL_HI)
    box(d, 61, 9, 63, 23, TEAL_MID)
    box(d, 96, 9, 98, 23, TEAL_MID)
    box(d, 72, 9, 87, 22, TEAL_HI)
    box(d, 61, 23, 98, 23, TEAL_LO)
    # Bas de caisse de chaque cote de l'habitacle ouvert
    box(d, 60, 24, 99, 54, TEAL_MID, TEAL_OUT)
    box(d, 63, 25, 96, 53, FLOOR)
    # Pare-brise incline
    d.polygon([(61, 24), (98, 24), (95, 33), (64, 33)], fill=GLASS, outline=BLACK)
    box(d, 65, 31, 94, 32, GLASS_LO)
    d.line([(72, 32), (78, 26)], fill=GLASS_HI, width=3)
    d.line([(77, 32), (83, 26)], fill=GLASS_HI)
    # Retroviseurs
    box(d, 56, 28, 60, 31, FRAME_HI, BLACK)
    box(d, 99, 28, 103, 31, FRAME_HI, BLACK)
    # Volant (a gauche), puis les deux sieges
    d.ellipse((66, 35, 76, 40), outline=FRAME_HI)
    box(d, 70, 37, 72, 38, FRAME_HI)
    for x in (65, 82):
        box(d, x, 41, x + 12, 50, SEAT, BLACK)
        box(d, x + 2, 43, x + 10, 45, SEAT_HI)
        box(d, x + 3, 48, x + 9, 52, SEAT_HI, BLACK)
    # Arceau : longerons et traverses
    box(d, 62, 33, 64, 54, FRAME, BLACK)
    box(d, 95, 33, 97, 54, FRAME, BLACK)
    box(d, 62, 32, 97, 34, FRAME, BLACK)
    box(d, 63, 33, 96, 33, FRAME_HI)
    box(d, 60, 53, 99, 56, FRAME, BLACK)
    box(d, 61, 54, 98, 54, FRAME_HI)
    # Benne : bord turquoise, ridelles en carton, plancher a lattes
    box(d, 59, 57, 100, 81, TEAL, TEAL_OUT)
    box(d, 60, 58, 60, 80, TEAL_HI)
    box(d, 99, 58, 99, 80, TEAL_MID)
    box(d, 62, 57, 97, 79, BOARD_HI, BOARD_OUT)
    box(d, 65, 60, 94, 76, BOARD_LO, BOARD_OUT)
    for y in (62, 66, 70, 74):
        box(d, 66, y, 93, y + 1, BOARD)
    box(d, 61, 80, 64, 81, AMBER)
    box(d, 95, 80, 98, 81, AMBER)
    return image


def main():
    sheet = Image.new("RGBA", (SIZE * 3, SIZE))
    for i, bob in enumerate((0, 1, -1)):
        sheet.paste(side_frame(bob), (SIZE * i, 0))
    sheet.save(OUT_DIR / "ecar_idle_right.png")
    top_view().save(OUT_DIR / "ecar_idle_up.png")


if __name__ == "__main__":
    main()

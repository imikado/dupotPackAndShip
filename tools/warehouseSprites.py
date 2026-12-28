# Sprites de l'entrepot de Pack And Ship (remake pixel art de Logistique en
# Folie) : produits, etageres, cartons, tapis roulant, sol, mur, coeurs.
# Chaque objet recoit un contour sombre de 1 px, comme Gordon. Chaque sprite
# est ecrit a cote du code qui l'utilise (voir SPRITE_DIRS).
#
#   python3 tools/warehouseSprites.py            ecrit dans src/
#   python3 tools/warehouseSprites.py <dossier>  ecrit aussi des apercus agrandis
import os
import sys
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
SRC = os.path.join(ROOT, 'src')
# Dossier de chaque famille de sprites, par perimetre
SPRITE_DIRS = {
    'product': 'Actors/Props/Products',
    'crates': 'Actors/Props/Shelf',
    'shelf': 'Actors/Props/Shelf',
    'box': 'Actors/Props/Box',
    'shadow': 'Actors/Players/Gordon',
    'cart': 'Actors/Props/TRex',
    'belt': 'Levels/Warehouse',
    'hazard': 'Levels/Warehouse',
    'floor': 'Levels/Warehouse',
    'wall': 'Levels/Warehouse',
    'arrow': 'Levels/Warehouse',
    'heart': 'UI/Hud',
    'title': 'UI/Screens/Menu',
    'fragile': 'Actors/Props/Box',
    'broken': 'Actors/Props/Shelf',
    'powerup': 'Actors/Props/PowerUp',
    'puddle': 'Levels/Warehouse',
    'vehicle': 'Actors/Props/Vehicle',
}

OUTLINE = (20, 22, 48)

PAL = {
    'k': OUTLINE,
    'w': (255, 255, 255),
    'W': (220, 226, 240),    # blanc casse
    'x': (40, 42, 66),       # ecran / interieur sombre
    'X': (64, 70, 108),      # reflet d'ecran
    's': (150, 156, 176),    # metal clair
    'S': (104, 110, 134),    # metal
    'q': (72, 76, 100),      # metal sombre
    'y': (255, 214, 92),     # or (couleur focus de SaveTheSheep)
    'Y': (208, 150, 48),
    # carton
    'c': (206, 150, 88),
    'C': (160, 106, 60),
    'v': (230, 186, 122),
    'V': (112, 70, 42),
    't': (236, 220, 170),    # scotch
    'r': (220, 60, 60),      # tampon rouge
    'R': (150, 30, 40),
}

# Produits : (nom, couleur principale, couleur sombre, couleur claire)
PRODUCTS = [
    ('camera', (60, 168, 96), (34, 112, 66), (120, 214, 140)),
    ('usbkey', (210, 58, 66), (140, 32, 46), (246, 120, 120)),
    ('tablet', (122, 98, 220), (78, 62, 160), (170, 156, 248)),
    ('headphones', (240, 140, 40), (176, 88, 24), (255, 196, 110)),
]


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.px = {}

    def put(self, x, y, c):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[(x, y)] = c

    def rect(self, x, y, w, h, c):
        for j in range(h):
            for i in range(w):
                self.put(x + i, y + j, c)

    def art(self, rows, x0=0, y0=0, colors=None):
        colors = colors or {}
        for j, row in enumerate(rows):
            for i, ch in enumerate(row):
                if ch in '. ':
                    continue
                self.put(x0 + i, y0 + j, colors.get(ch, PAL.get(ch, ch)))

    def outline(self, color=OUTLINE):
        ring = {}
        for (x, y) in list(self.px):
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                p = (x + dx, y + dy)
                if p not in self.px and 0 <= p[0] < self.w and 0 <= p[1] < self.h:
                    ring[p] = color
        self.px.update(ring)
        return self

    def paste(self, other, x0, y0):
        for (x, y), c in other.px.items():
            self.put(x0 + x, y0 + y, c)

    def image(self):
        im = Image.new('RGBA', (self.w, self.h), (0, 0, 0, 0))
        for (x, y), c in self.px.items():
            im.putpixel((x, y), tuple(c) + (255,) if len(c) == 3 else c)
        return im


# --- produits (14x14, contour compris) -------------------------------------

def product_icon(name, main, dark, light):
    cv = Canvas(14, 14)
    col = {'m': main, 'd': dark, 'l': light}
    if name == 'camera':
        cv.art([
            '...ll.......',
            '..mmmm..W...',
            'llllllllllll',
            'mmmmdddmmmmm',
            'mmmdxxxdmmmm',
            'mmdxXxxxdmmm',
            'mmdxxxxxdmmm',
            'mmmdxxxdmmmm',
            'dddddddddddd',
        ], 1, 3, col)
    elif name == 'usbkey':
        cv.art([
            '.........',
            'lllllll..',
            'mmmmmmmssss',
            'mmmWmmmsqqs',
            'mmmmmmmsqqs',
            'mmmmmmmssss',
            'ddddddd..',
        ], 1, 3, col)
    elif name == 'tablet':
        cv.art([
            'llllllllll',
            'mxxxxxxxxm',
            'mxXXxxxxxm',
            'mxXxxxxxxm',
            'mxxxxxxxxm',
            'mxxxxxxxxm',
            'mxxxxxxxxm',
            'mmmmWWmmmm',
            'dddddddddd',
        ], 2, 2, col)
    elif name == 'headphones':
        cv.art([
            '...llll...',
            '.ll....ll.',
            'l........l',
            'm........m',
            'm........m',
            'dmm....mmd',
            'mlmm..mmlm',
            'mmmm..mmmm',
            'mmmm..mmmm',
            'dddd..dddd',
        ], 2, 2, col)
    return cv.outline()


# --- etageres (64x48) -------------------------------------------------------

SHELF_W, SHELF_H = 64, 48


def shelf():
    cv = Canvas(SHELF_W, SHELF_H)
    # dessus de l'etagere (vue 3/4)
    cv.rect(1, 1, 62, 6, PAL['s'])
    cv.rect(1, 1, 62, 1, (186, 192, 210))
    # montants
    cv.rect(1, 7, 3, 39, PAL['q'])
    cv.rect(60, 7, 3, 39, PAL['q'])
    cv.rect(2, 7, 1, 39, PAL['S'])
    cv.rect(61, 7, 1, 39, PAL['S'])
    # fond
    cv.rect(4, 7, 56, 39, (46, 50, 78))
    # deux tablettes
    for y in (24, 42):
        cv.rect(4, y, 56, 3, PAL['S'])
        cv.rect(4, y, 56, 1, PAL['s'])
    # ombre sous le dessus
    cv.rect(4, 7, 56, 1, (30, 32, 56))
    # contour exterieur
    border = Canvas(SHELF_W, SHELF_H)
    border.rect(0, 0, 64, 1, OUTLINE)
    border.rect(0, 47, 64, 1, OUTLINE)
    border.rect(0, 0, 1, 48, OUTLINE)
    border.rect(63, 0, 1, 48, OUTLINE)
    cv.paste(border, 0, 0)
    return cv


# Rangee de petits cartons d'un produit, posee sur une tablette (52x10)
def crates(product):
    name, main, dark, light = product
    cv = Canvas(52, 10)
    for i in range(4):
        bx = i * 13
        cv.rect(bx, 0, 11, 10, main)
        cv.rect(bx, 0, 11, 2, light)
        cv.rect(bx, 8, 11, 2, dark)
        cv.rect(bx + 4, 3, 3, 3, PAL['W'])
    return cv


# --- carton (frames de 24x24) ----------------------------------------------

GOLD_BOX = {
    'c': (236, 186, 60),
    'C': (176, 120, 30),
    'v': (255, 222, 120),
    'V': (120, 76, 20),
    't': (255, 250, 210),
}


def box_frame(kind, gold=False):
    pal = dict(PAL)
    if gold:
        pal.update(GOLD_BOX)
    cv = Canvas(24, 24)
    # face avant
    cv.rect(2, 12, 20, 10, pal['c'])
    cv.rect(2, 20, 20, 2, pal['C'])
    if kind == 'closed' or kind == 'failed':
        # dessus ferme avec scotch
        cv.rect(2, 5, 20, 7, pal['v'])
        cv.rect(2, 11, 20, 1, pal['C'])
        cv.rect(11, 5, 2, 7, pal['t'])
        cv.rect(11, 12, 2, 4, pal['t'])
    else:
        # ouverture sombre et rabats ouverts
        cv.rect(4, 6, 16, 6, pal['V'])
        cv.rect(4, 6, 16, 1, (80, 48, 30))
        cv.rect(2, 6, 2, 6, pal['v'])
        cv.rect(20, 6, 2, 6, pal['v'])
        cv.rect(4, 3, 16, 3, pal['v'])
        cv.rect(4, 3, 16, 1, (246, 210, 150))
        if kind == 'full':
            cv.rect(7, 7, 10, 4, (90, 96, 130))
            cv.rect(7, 7, 10, 1, (130, 136, 170))
    if gold:
        # reflet en diagonale sur la face avant
        for i in range(4):
            cv.put(5 + i, 20 - i * 2, (255, 246, 200))
            cv.put(5 + i, 19 - i * 2, (255, 246, 200))
        cv.rect(4, 4, 2, 1, (255, 252, 230))
    cv.outline()
    if kind == 'failed':
        # tampon rouge en croix
        for i in range(10):
            for (x, y) in ((7 + i, 8 + i), (16 - i, 8 + i)):
                cv.put(x, y, pal['r'])
                cv.put(x + 1, y, pal['R'])
    return cv


# Etiquette FRAGILE : verre a pied blanc sur fond rouge (12x8)
def fragile_label():
    cv = Canvas(12, 8)
    cv.rect(0, 0, 12, 8, PAL['k'])
    cv.rect(1, 1, 10, 6, PAL['r'])
    cv.art([
        'w...w',
        'wwwww',
        '.www.',
        '..w..',
        '.www.',
    ], 4, 1)
    cv.put(1, 1, (250, 120, 120))
    return cv


# Ruban de chantier en croix sur une etagere en panne (64x48)
def broken_tape():
    cv = Canvas(SHELF_W, SHELF_H)
    for t in range(-2, 66):
        for k in range(5):
            for (x, y) in ((t, int(t * 0.62) + 4 + k), (t, SHELF_H - 6 - int(t * 0.62) + k)):
                stripe = ((t + k) // 3) % 2 == 0
                cv.put(x, y, PAL['y'] if stripe else PAL['k'])
    # bords du ruban
    ring = {}
    for (x, y) in list(cv.px):
        for dy in (-1, 1):
            if (x, y + dy) not in cv.px:
                ring[(x, y + dy)] = OUTLINE
    for p, c in ring.items():
        cv.put(p[0], p[1], c)
    return cv


# --- bonus (14x14) ----------------------------------------------------------

def powerup(kind):
    cv = Canvas(14, 14)
    if kind == 'coffee':
        cv.art([
            '..w.w....',
            '...w.w...',
            'WWWWWWW..',
            'wccccCWWW',
            'wVVVVVW.W',
            'wwwwwwWWW',
            'wwwwwwW..',
            '.WWWWW...',
            '.........',
        ], 2, 2, {'c': (150, 90, 50), 'C': (120, 70, 40), 'V': (90, 54, 30)})
        cv.rect(1, 11, 10, 1, (150, 156, 176))
    elif kind == 'clock':
        cv.art([
            '..yyyyy..',
            '.yWWWWWy.',
            'yWWWkWWWy',
            'yWWWkWWWy',
            'yWWWkkkWy',
            'yWWWWWWWy',
            'yWWWWWWWy',
            '.yWWWWWy.',
            '..YYYYY..',
        ], 2, 2)
        cv.put(4, 1, PAL['Y'])
        cv.put(8, 1, PAL['Y'])
    elif kind == 'backpack':
        cv.art([
            '..bbbbb..',
            '.bBBBBBb.',
            'bBBBBBBBb',
            'bBpppppBb',
            'bBpYYYpBb',
            'bBpppppBb',
            'bBBBBBBBb',
            '.bbbbbbb.',
            '.........',
        ], 2, 2, {'b': (60, 100, 60), 'B': (90, 150, 80), 'p': (70, 120, 70), 'Y': (240, 200, 70)})
    elif kind == 'heart':
        cv.art([
            '.cc...cc.',
            'cllc.cccc',
            'clcccccdc',
            'cccccccdc',
            '.cccccdc.',
            '..cccdc..',
            '...cdc...',
            '....c....',
        ], 2, 3, {'c': (230, 60, 70), 'd': (160, 30, 50), 'l': (255, 150, 150)})
    return cv.outline()


# Flaque d'eau vue de dessus (40x16)
def puddle():
    cv = Canvas(40, 16)
    # flaque de pipi du mouton : jaune
    water = (232, 202, 74, 190)
    deep = (205, 168, 46, 205)
    light = (255, 242, 165, 230)
    for y in range(16):
        for x in range(40):
            # deux ellipses fondues pour une forme irreguliere
            a = ((x - 17) / 16.0) ** 2 + ((y - 8) / 6.5) ** 2
            b = ((x - 28) / 10.0) ** 2 + ((y - 9) / 5.0) ** 2
            if a <= 1.0 or b <= 1.0:
                cv.put(x, y, deep if min(a, b) > 0.65 else water)
    for (x, y) in ((10, 5), (11, 5), (12, 5), (9, 6), (25, 7), (26, 7), (30, 10)):
        cv.put(x, y, light)
    return cv


# --- chariot du T-Rex (30x18, poignee a gauche, le contenu est ajoute en code)

def cart():
    cv = Canvas(30, 18)
    # poignee que pousse le T-Rex
    cv.rect(1, 2, 3, 1, PAL['s'])
    cv.rect(2, 3, 1, 9, PAL['S'])
    # panier grillage
    cv.rect(4, 5, 25, 8, PAL['q'])
    for x in range(5, 28, 3):
        cv.rect(x, 6, 1, 6, PAL['S'])
    cv.rect(4, 5, 25, 1, PAL['s'])
    cv.rect(4, 11, 25, 1, PAL['S'])
    # chassis et roues
    cv.rect(4, 13, 25, 1, PAL['S'])
    for wx in (7, 24):
        cv.rect(wx - 1, 14, 3, 3, (40, 42, 58))
        cv.put(wx, 15, PAL['s'])
    cv.outline()
    return cv


# --- vehicules de livraison (vus de dessus, avant vers le bas) --------------
# Garés dans l'allée centrale au step 2 : le grand camion et le camion moyen
# prennent un emplacement entier, la voiture une demi-place, le scooter un
# quart (GlobalGame.VEHICLES).

def vehicle(kind):
    if kind == 'truck_big':
        cv = Canvas(64, 42)
        # remorque : caisse blanche cotelee
        cv.rect(2, 0, 60, 26, PAL['W'])
        cv.rect(2, 0, 60, 2, (240, 244, 255))
        for x in range(6, 60, 7):
            cv.rect(x, 3, 1, 22, (190, 196, 216))
        cv.rect(2, 24, 60, 2, PAL['S'])
        # cabine rouge, pare-brise vers le bas
        cv.rect(8, 26, 48, 14, (200, 60, 58))
        cv.rect(8, 26, 48, 2, (232, 96, 88))
        cv.rect(12, 33, 40, 5, PAL['x'])
        cv.rect(12, 33, 40, 1, PAL['X'])
        cv.rect(9, 38, 4, 2, PAL['y'])
        cv.rect(51, 38, 4, 2, PAL['y'])
        # roues
        cv.rect(3, 28, 5, 9, (34, 36, 52))
        cv.rect(56, 28, 5, 9, (34, 36, 52))
        cv.rect(14, 40, 8, 2, (34, 36, 52))
        cv.rect(42, 40, 8, 2, (34, 36, 52))
        cv.outline()
        return cv
    if kind == 'truck_med':
        cv = Canvas(56, 36)
        # caisse bleue
        cv.rect(2, 0, 52, 20, (90, 140, 220))
        cv.rect(2, 0, 52, 2, (130, 176, 244))
        cv.rect(6, 4, 44, 12, (72, 120, 200))
        cv.rect(2, 18, 52, 2, PAL['S'])
        # cabine
        cv.rect(6, 20, 44, 13, (70, 116, 190))
        cv.rect(10, 26, 36, 5, PAL['x'])
        cv.rect(10, 26, 36, 1, PAL['X'])
        cv.rect(7, 31, 4, 2, PAL['y'])
        cv.rect(45, 31, 4, 2, PAL['y'])
        cv.rect(3, 22, 4, 9, (34, 36, 52))
        cv.rect(49, 22, 4, 9, (34, 36, 52))
        cv.rect(12, 33, 7, 3, (34, 36, 52))
        cv.rect(37, 33, 7, 3, (34, 36, 52))
        cv.outline()
        return cv
    if kind == 'car':
        cv = Canvas(40, 24)
        # roues aux quatre coins
        cv.rect(2, 4, 3, 7, (34, 36, 52))
        cv.rect(35, 4, 3, 7, (34, 36, 52))
        cv.rect(4, 18, 7, 3, (34, 36, 52))
        cv.rect(29, 18, 7, 3, (34, 36, 52))
        # carrosserie verte
        cv.rect(3, 2, 34, 18, (80, 190, 110))
        cv.rect(5, 3, 30, 8, (58, 158, 90))       # toit
        cv.rect(7, 11, 26, 5, PAL['x'])           # pare-brise
        cv.rect(7, 11, 26, 1, PAL['X'])
        cv.rect(6, 17, 28, 2, (130, 226, 156))    # capot
        cv.rect(6, 19, 5, 2, PAL['y'])
        cv.rect(29, 19, 5, 2, PAL['y'])
        cv.outline()
        return cv
    if kind == 'scooter':
        cv = Canvas(22, 18)
        cv.rect(6, 0, 10, 7, PAL['y'])            # caisse de livraison
        cv.rect(6, 0, 10, 1, (255, 232, 140))
        cv.rect(8, 7, 6, 4, PAL['S'])             # selle / corps
        cv.rect(7, 11, 8, 2, (220, 80, 70))       # guidon
        cv.rect(9, 13, 4, 2, PAL['s'])            # fourche
        cv.rect(8, 15, 6, 3, (34, 36, 52))        # roue avant
        cv.rect(5, 5, 2, 4, (34, 36, 52))
        cv.rect(15, 5, 2, 4, (34, 36, 52))
        cv.outline()
        return cv
    raise ValueError('vehicule inconnu : ' + kind)


# --- convoyeur a rouleaux (frames de 16x32) ---------------------------------
# Cadres 0-3 : rouleaux (un tous les 4 px) qui tournent, une couture sombre
# traverse chaque rouleau vers la droite ; cadre 4 : plaque de metal au bout
# gauche, sous Canon Rex.

def roller_frame(phase):
    cv = Canvas(16, 32)
    # cadre haut
    cv.rect(0, 0, 16, 3, PAL['S'])
    cv.rect(0, 0, 16, 1, PAL['s'])
    # fond entre les rouleaux
    cv.rect(0, 3, 16, 22, (26, 26, 40))
    for rx in range(0, 16, 4):
        cv.rect(rx, 4, 1, 20, (132, 138, 164))      # reflet
        cv.rect(rx + 1, 4, 1, 20, (98, 102, 130))
        cv.rect(rx + 2, 4, 1, 20, (66, 70, 94))     # cote dans l'ombre
        if phase < 3:
            cv.rect(rx + phase, 5, 1, 18, (50, 52, 72))
        cv.rect(rx, 23, 3, 1, (48, 50, 68))         # bas du rouleau
    cv.rect(0, 3, 16, 1, (28, 28, 44))
    _belt_bottom(cv)
    return cv


def plate_frame():
    cv = Canvas(16, 32)
    cv.rect(0, 0, 16, 3, PAL['S'])
    cv.rect(0, 0, 16, 1, PAL['s'])
    cv.rect(0, 3, 16, 22, PAL['q'])
    cv.rect(0, 3, 16, 1, (28, 28, 44))
    cv.rect(0, 4, 16, 1, PAL['S'])
    cv.rect(15, 4, 1, 21, (56, 60, 82))             # joint entre plaques
    for x, y in ((3, 8), (11, 8), (3, 19), (11, 19)):
        cv.put(x, y, PAL['s'])
        cv.put(x + 1, y + 1, (52, 56, 76))
    _belt_bottom(cv)
    return cv


def _belt_bottom(cv):
    # cadre bas avec boulons
    cv.rect(0, 25, 16, 7, PAL['q'])
    cv.rect(0, 25, 16, 1, PAL['S'])
    for x in (3, 11):
        cv.rect(x, 27, 3, 3, PAL['s'])
        cv.put(x + 1, 28, PAL['q'])


def hazard():
    cv = Canvas(16, 4)
    for x in range(16):
        for y in range(4):
            cv.put(x, y, PAL['y'] if ((x + y) // 4) % 2 == 0 else PAL['k'])
    return cv


# --- sol, mur ---------------------------------------------------------------

def floor_tile():
    cv = Canvas(32, 32)
    base = (78, 86, 120)
    cv.rect(0, 0, 32, 32, base)
    # dalles de beton 16x16 avec joints et quelques taches
    for i in range(32):
        cv.put(i, 0, (64, 70, 102))
        cv.put(0, i, (64, 70, 102))
        cv.put(i, 16, (64, 70, 102))
        cv.put(16, i, (64, 70, 102))
        cv.put(i, 1, (90, 98, 134))
        cv.put(i, 17, (90, 98, 134))
    for (x, y) in ((5, 6), (6, 6), (22, 10), (9, 25), (27, 23), (28, 23), (12, 12)):
        cv.put(x, y, (70, 78, 110))
    return cv


def wall_tile():
    cv = Canvas(32, 40)
    cv.rect(0, 0, 32, 40, (52, 40, 70))
    # briques
    for row in range(5):
        y = row * 8
        off = 0 if row % 2 == 0 else 8
        cv.rect(0, y, 32, 1, (36, 28, 52))
        for x in range(-8 + off, 32, 16):
            cv.rect(x, y, 1, 8, (36, 28, 52))
            cv.rect(x + 1, y + 1, 15, 1, (66, 52, 86))
    # plinthe
    cv.rect(0, 36, 32, 4, (34, 26, 48))
    cv.rect(0, 36, 32, 1, (24, 18, 36))
    return cv


# --- coeurs, bulle, fleche --------------------------------------------------

def heart(full):
    cv = Canvas(11, 10)
    c, d, l = ((230, 60, 70), (160, 30, 50), (255, 150, 150)) if full else \
        ((60, 46, 70), (44, 32, 56), (76, 60, 90))
    cv.art([
        '.cc...cc.',
        'cllc.cccc',
        'clcccccdc',
        'cccccccdc',
        '.cccccdc.',
        '..cccdc..',
        '...cdc...',
        '....c....',
    ], 1, 1, {'c': c, 'd': d, 'l': l})
    return cv.outline()


def arrow():
    cv = Canvas(9, 7)
    cv.art([
        'yyyyyyy',
        '.yyyyy.',
        '..yYy..',
        '...Y...',
    ], 1, 1)
    return cv.outline()


# Ombre de Gordon : plus large que ses pieds (8 px) pour deborder des deux
# cotes, assez sombre pour se voir sur le sol bleute
def shadow():
    cv = Canvas(20, 7)
    c = (8, 10, 30, 140)
    cv.art([
        '....cccccccccccc....',
        '.cccccccccccccccccc.',
        'cccccccccccccccccccc',
        '.cccccccccccccccccc.',
        '....cccccccccccc....',
    ], 0, 1, {'c': c})
    return cv


# --- titre ------------------------------------------------------------------

def title_ampersand():
    # Le & absent de la police Pixeled : 10 pixels de haut, traits de 2, comme
    # ses capitales a la taille 8 (agrandi dans le menu, contour par shader)
    # Marge transparente (1 px a gauche et en haut, 2 px a droite et en bas) :
    # sans elle, le contour est rogne
    cv = Canvas(12, 13)
    cv.art([
        '..####...',
        '.##..##..',
        '.##..##..',
        '.##.##...',
        '..###....',
        '.####.##.',
        '##..###..',
        '##...##..',
        '##..####.',
        '.####..##',
    ], 1, 1, {'#': (160, 165, 245)})    # Ui.COLOR_DIM
    return cv


def title_truck():
    # Camion a plateau du titre (MenuTruck.tscn) : la cabine et les roues
    # viennent du gros camion, 3 cadres comme lui (vibration du moteur)
    src = Image.open(os.path.join(SRC, 'Actors/Props/Vehicle/big_truck',
                                  'big_truck_idle_right.png')).convert('RGBA')
    black, hub, cap, shade = (0, 0, 0, 255), (76, 76, 76, 255), (158, 160, 168, 255), (0, 0, 0, 97)
    frames = []
    for k, dy in enumerate((0, 2, 1)):
        cv = Canvas(308, 67)
        # ombre au sol : les lignes du camion, prolongees sous tout le plateau
        for y in range(40, 107):
            xs = [x for x in range(150) if src.getpixel((k * 150 + x, y)) == shade]
            if xs:
                cv.rect(min(xs), y - 40, max(xs) + 158 - min(xs) + 1, 1, shade)
        # cabine (x 91..149 du cadre)
        for y in range(40, 107):
            for x in range(91, 150):
                c = src.getpixel((k * 150 + x, y))
                if c[3] and c != shade:
                    cv.put(x + 158, y - 40, c)
        # plateau et longeron
        top = 44 + dy
        for j, c in enumerate(((207, 215, 229), (180, 187, 199), (150, 156, 166), (150, 156, 166),
                               (150, 156, 166), (64, 64, 64), (38, 38, 38))):
            cv.rect(0, top + j, 249, 1, c)
        cv.rect(0, top, 1, 7, (38, 38, 38))
        cv.rect(8, top + 7, 241, 2, (40, 40, 40))
        cv.rect(8, top + 9, 241, 1, (31, 31, 31))
        # roues fixes : deux a l'arriere, une vers l'avant
        for wx in (14, 37, 196):
            for y in range(91, 107):
                for x in range(30, 50):
                    c = src.getpixel((x, y))
                    if c in (black, hub, cap):
                        cv.put(wx + x - 30, y - 40, c)
        frames.append(cv)
    return strip(frames)


# --- export -----------------------------------------------------------------

def strip(frames):
    w = sum(f.w for f in frames)
    out = Canvas(w, frames[0].h)
    x = 0
    for f in frames:
        out.paste(f, x, 0)
        x += f.w
    return out


def save(name, cv, preview_dir=None):
    im = cv.image()
    out_dir = os.path.join(SRC, SPRITE_DIRS[name.split('-')[0]])
    os.makedirs(out_dir, exist_ok=True)
    im.save(os.path.join(out_dir, name + '.png'))
    if preview_dir:
        im.resize((im.width * 6, im.height * 6), Image.NEAREST).save(
            os.path.join(preview_dir, name + '.png'))


def main():
    preview_dir = sys.argv[1] if len(sys.argv) > 1 else None
    if preview_dir:
        os.makedirs(preview_dir, exist_ok=True)

    for p in PRODUCTS:
        save('product-' + p[0], product_icon(*p), preview_dir)
        save('crates-' + p[0], crates(p), preview_dir)
    save('shelf', shelf(), preview_dir)
    save('box', strip([box_frame(k) for k in ('open', 'full', 'closed', 'failed')]), preview_dir)
    save('box-gold', strip([box_frame(k, True) for k in ('open', 'full', 'closed', 'failed')]), preview_dir)
    save('fragile', fragile_label(), preview_dir)
    save('broken-tape', broken_tape(), preview_dir)
    for kind in ('coffee', 'clock', 'heart', 'backpack'):
        save('powerup-' + kind, powerup(kind), preview_dir)
    save('puddle', puddle(), preview_dir)
    save('belt', strip([roller_frame(i) for i in range(4)] + [plate_frame()]), preview_dir)
    save('hazard', hazard(), preview_dir)
    save('floor', floor_tile(), preview_dir)
    save('wall', wall_tile(), preview_dir)
    save('heart-full', heart(True), preview_dir)
    save('heart-empty', heart(False), preview_dir)
    save('arrow', arrow(), preview_dir)
    save('shadow', shadow(), preview_dir)
    save('cart', cart(), preview_dir)
    for kind in ('truck_big', 'truck_med', 'car', 'scooter'):
        save('vehicle-' + kind, vehicle(kind), preview_dir)
    save('title-ampersand', title_ampersand(), preview_dir)
    save('title-truck', title_truck(), preview_dir)


if __name__ == '__main__':
    main()

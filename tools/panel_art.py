"""Generate the downloadable MiSTer panels, layout and VFD stencils."""

import argparse
import math
from pathlib import Path
from zlib import crc32

from panel_layout import (
    CAP_INSET,
    HEIGHT,
    KEY_H,
    KEY_W,
    NAMES,
    WIDTH,
    key_origin,
    rtl_header,
    segment_stencil,
)

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "rtl/panel"
PANELS = ROOT / "panels"

# Five by seven lettering, one byte per column with the top pixel in bit 0.
# fmt: off
FONT = dict(zip("ABCDEFGHIJKLMNOPQRSTUVWXYZ", [
    "7e0909097e", "7f49494936", "3e41414122", "7f4141221c", "7f49494941",
    "7f09090901", "3e4149497a", "7f0808087f", "41417f4141", "2040413f01",
    "7f08142241", "7f40404040", "7f0204027f", "7f0408107f", "3e4141413e",
    "7f09090906", "3e4151215e", "7f09192946", "2649494932", "01017f0101",
    "3f4040403f", "1f2040201f", "3f4030403f", "6314081463", "0708700807",
    "6151494543",
]))
FONT.update({"&": "3655492250", " ": "0000", "?": "0201510906", "'": "0503", "#": "147f147f14"})
# Narrow capitals for the Spanish CH, LL and RR keys.
FONT.update({"c": "3e414122", "h": "7f08087f", "l": "7f404040", "r": "7f091966"})
SMALL = dict(zip("ABCDEFGHIJKLMNOPQRSTUVWXYZ", [
    "1e051e","1f150a","0e1111","1f110e","1f1511","1f0501","0e111d","1f041f",
    "1f","08100f","1f041b","1f1010","1f021f","1f02081f","0e110e","1f0502",
    "0e191e","1f051a","121509","011f01","0f100f","071807","1f081f","1b041b",
    "031c03","191513",
]))


SMALL.update({"-": "040404", "2": "191512"})

# fmt: on
INK = "201d34"
CREAM = "fff6da"
LEMON = "ffec55"
canvas = [[INK] * WIDTH for _ in range(HEIGHT)]


def box(x, y, w, h, color, radius=0):
    for j in range(h):
        d = max(0, radius - min(j, h - 1 - j))
        inset = radius - round(math.sqrt(max(0, radius**2 - d * d)))
        if inset * 2 < w:
            canvas[y + j][x + inset : x + w - inset] = [color] * (w - 2 * inset)


def lettering(word, small=False):
    font = SMALL if small else FONT
    columns = []
    for c in word:
        columns.extend(bytes.fromhex(font[c]))
        columns.append(0)
    return columns[:-1]


def text(cx, cy, word, color, scale=1, small=False):
    columns = lettering(word, small)
    height = 5 if small else 7
    for i, mask in enumerate(columns):
        for j in range(height):
            if mask & (1 << j):
                box(
                    cx - len(columns) * scale // 2 + i * scale,
                    cy - height * scale // 2 + j * scale,
                    scale,
                    scale,
                    color,
                )


def sprite(x, y, rows, colors):
    for j, line in enumerate(rows):
        for i, ch in enumerate(line):
            if ch in colors:
                canvas[y + j][x + i] = colors[ch]


def english_logo(model):
    if model == "SpeakNRead":
        name, positions = "Read", (170, 185, 198, 211)
        badge, shine, first, amp, last = "172e99", "2c5acd", "7ee42c", "22c4cf", "ffea25"
    elif model == "SpeakNMath":
        name, positions = "Math", (170, 187, 200, 211)
        badge, shine, first, amp, last = "1454b4", "338aed", "ffb040", "50baf9", "8ff4ff"
    else:
        name, positions = "Spell", (170, 185, 198, 211, 220)
        badge, shine, first, amp, last = "ffca21", "ffea66", "bd3420", "14528f", "14528f"
    box(86, 2, 148, 21, "9e1d30", 5)
    box(87, 2, 146, 20, badge, 4)
    box(91, 3, 138, 1, shine)
    glyphs = {
        "R": ["######.", ".##..##", ".##..##", ".#####.", ".##.##.", ".##..##", "###..##"],
        "d": ["...###", "....##", ".#####", "##..##", "##..##", "##..##", ".#####"],
        "M": ["##....##", "###..###", "########", "##.##.##", "##....##", "##....##", "##....##"],
        "t": [".##..", ".##..", "#####", ".##..", ".##..", ".##.#", "..###"],
        "h": ["###...", ".##...", ".####.", ".##.##", ".##.##", ".##.##", "###.##"],
        "S": ["..####.", ".##..##", ".##....", "..####.", ".....##", ".##..##", "..####."],
        "p": [
            ".......",
            ".......",
            "#####..",
            ".##.##.",
            ".##.##.",
            ".####..",
            ".##....",
            "####...",
        ],
        "e": ["......", "......", ".####.", "##..##", "######", "##....", ".####."],
        "a": ["......", "......", ".####.", "....##", ".#####", "##..##", ".#####"],
        "k": ["###...", ".##...", ".##.##", ".####.", ".###..", ".####.", "###.##"],
        "l": ["###.", ".##.", ".##.", ".##.", ".##.", ".##.", "####"],
        "&": ["..###..", ".##.##.", ".####..", "..##.##", ".##.##.", "##..##.", ".###.##"],
    }
    for word, xs, color in (
        ("Speak", (89, 104, 117, 130, 143), first),
        ("&", (155,), amp),
        (name, positions, last),
    ):
        for ch, x in zip(word, xs):
            for j, line in enumerate(glyphs[ch]):
                for i, pixel in enumerate(line):
                    if pixel == "#":
                        box(x + 2 * i, 5 + 2 * j, 2, 2, color)


def french_logo():
    box(75, 1, 170, 23, "b83516", 5)
    box(76, 1, 168, 22, "ffb719", 4)
    box(80, 2, 160, 1, "ffda59")
    glyphs = {
        "L": ["##...", "##...", "##...", "##...", "##...", "#####"],
        "a": [".....", "####.", "...##", ".####", "##.##", ".####"],
        "D": ["####.", "##.##", "##.##", "##.##", "##.##", "####."],
        "i": ["##", "..", "##", "##", "##", "##"],
        "c": [".....", ".####", "##...", "##...", "##...", ".####"],
        "t": [".##.", "####", ".##.", ".##.", ".##.", "..##"],
        "e": [".....", ".###.", "##.##", "#####", "##...", ".####"],
        "M": ["##...##", "###.###", "#######", "##.#.##", "##...##", "##...##"],
        "g": [".....", ".####", "##.##", "##.##", ".####", "...##", "####."],
        "q": [".....", ".####", "##.##", "##.##", "##.##", ".####", "...##"],
        "u": [".....", "##.##", "##.##", "##.##", "##.##", ".####"],
    }
    red, blue = "d82e12", "0063ad"
    x = 81
    for word, y, color in (("La", 5, red), ("Dictée", 5, red), ("Magique", 8, blue)):
        for ch in word:
            if ch == "é":
                box(x + 5, y - 2, 4, 2, red)
                box(x + 3, y, 4, 1, red)
            if word == "Magique" and ch == "i":
                sprite(
                    x + 2,
                    2,
                    [
                        ".......+...",
                        ".....+.++..",
                        "...#..+++.+",
                        "..#.#..+...",
                        ".#.#.+...+.",
                        "#.#........",
                        ".#.........",
                    ],
                    {"#": blue, "+": "fff5ad"},
                )
            rows = glyphs["e" if ch == "é" else ch]
            for j, line in enumerate(rows):
                for i, pixel in enumerate(line):
                    if pixel == "#":
                        box(x + 2 * i, y + 2 * j, 2, 2, red if ch == "i" else color)
            x += 2 * len(rows[0]) + 1
        x += 3


def header(model):
    # Moulded red housing and two slotted speaker grilles.
    box(0, 0, 320, HEIGHT, "891b30", 9)
    box(1, 0, 318, HEIGHT - 3, "b02031", 8)
    box(3, 1, 314, HEIGHT - 7, "ff7660", 7)
    box(4, 3, 312, HEIGHT - 10, "ed3834", 6)
    box(6, 5, 308, HEIGHT - 15, "e72b30", 5)
    width = 52 if model == "DicteeMagique" else 64
    for x in (20, 300 - width):
        for j in range(4):
            box(x, 8 + j * 4, width, 3, "ff6855", 1)
            box(x, 7 + j * 4, width, 3, "9e1d30", 1)
            box(x + 1, 7 + j * 4, width - 2, 2, "551c2a", 1)

    if model == "DicteeMagique":
        french_logo()
    elif model != "Grillo":
        english_logo(model)
    else:
        # Custom lettering for the lowercase wordmark.
        logo = [
            ".................##.##.##.......",
            "....................##.##.......",
            ".######.######...##.##.##..#####.",
            "##...##.##...##..##.##.##.##...##",
            "##...##.##.......##.##.##.##...##",
            ".######.##.......##.##.##..#####.",
            ".....##.........................",
            ".#####..........................",
        ]
        for offset, color in [(1, "9e1d30"), (0, LEMON)]:
            for j, line in enumerate(logo):
                for i, bit in enumerate(line):
                    if bit == "#":
                        box(104 + 2 * i + offset, 5 + 2 * j + offset, 2, 2, color)
        text(197, 15, "PARLANTE", "9e1d30")
        text(197, 14, "PARLANTE", CREAM)
        for x in (94, 225):
            box(x - 2, 12, 5, 1, LEMON)
            box(x, 10, 1, 5, LEMON)

    # Recessed glass. The digits are added live by the FPGA.
    box(9, 26, 302, 56, "ff7660", 9)
    box(9, 24, 302, 57, "a32030", 9)
    box(10, 25, 300, 55, "271c2c", 8)
    box(12, 26, 296, 52, "4c3942", 7)
    box(13, 28, 294, 50, "141c29", 6)
    box(16, 30, 288, 45, "060f1a", 4)
    box(17, 32, 286, 42, "071a21", 3)
    box(20, 32, 280, 2, "122d34", 1)


def icon(cx, cy, name):
    def mark(rows):
        sprite(cx - len(rows[0]) // 2, cy - len(rows) // 2, rows, {"#": INK})

    if name == "STOP":
        box(cx - 7, cy - 2, 15, 5, CREAM, 1)
    elif name == "VIA":
        mark(
            [
                "##..#####......",
                "##########...##",
                "###############",
                "###############",
                "###############",
                "###############",
                "####...########",
                "##.......####..",
                "##.............",
                "##.............",
                "##.............",
                "##.............",
            ]
        )
    elif name == "RITORNO":
        mark(
            [
                "...############",
                "...############",
                ".............##",
                ".....#.......##",
                "....##.......##",
                "...###.......##",
                "..#############",
                ".##############",
                "..####.........",
                "...###.........",
                "....##.........",
                ".....#.........",
            ]
        )
    elif name == "REPLICA":
        for x in (cx - 1, cx + 7):
            for dy in range(-6, 7):
                box(x - 6 + abs(dy), cy + dy, 7 - abs(dy), 1, INK)
    elif name == "AIUTO":
        text(cx, cy, "SOS", INK)
    elif name == "INDOVINA":
        text(cx, cy, "?", INK, 2)
    elif name == "CODICE":
        mark(
            [
                "..#####..",
                ".#######.",
                "#########",
                "#########",
                "#########",
                ".#######.",
                "..#####..",
                "...###...",
                "..#####..",
                "..#####..",
                ".#######.",
                ".#######.",
                "#########",
            ]
        )
    elif name == "ALFABETO":
        text(cx, cy - 3, "AB", INK, small=True)
        text(cx, cy + 3, "C", INK, small=True)
    elif name == "RIPETI":
        box(cx - 7, cy - 7, 15, 15, INK, 7)
        box(cx - 5, cy - 5, 11, 11, "ffda27", 5)
        for dx in (-3, 2):
            box(cx + dx, cy - 3, 2, 3, INK)
            box(cx + dx, cy + 1, 2, 2, INK)
        box(cx - 2, cy + 3, 5, 1, INK)
    elif name == "SCRIVI":
        box(cx - 7, cy - 1, 15, 3, INK)
        box(cx - 1, cy - 7, 3, 15, INK)
    elif name == "CONTROLLO":
        box(cx - 7, cy - 7, 15, 15, CREAM, 7)
        box(cx - 4, cy - 4, 9, 9, "ee3d34", 4)
    else:
        text(cx, cy, {"APOSTROFO": "'", "MODULI": "#", "CANCELLA": "X"}.get(name, name), CREAM, 2)


def italian_keyboard():
    box(5, 83, 310, 129, "a32030", 12)
    box(6, 83, 308, 127, "72b12c", 11)
    box(7, 83, 306, 125, LEMON, 10)
    box(9, 85, 302, 121, "4a9d42", 9)
    box(11, 87, 298, 117, "b84b26", 7)
    box(11, 88, 298, 116, "ffb447", 7)
    box(12, 90, 296, 113, "ff9133", 6)
    box(13, 90, 294, 10, "ffb447", 3)
    colors = {
        "blue": ("18477c", "207ece", "56caff", "169efa"),
        "gold": ("9d5021", "ed9019", "fff780", "ffda27"),
        "red": ("922030", "c02831", "ff8170", "ee3d34"),
        "green": ("186345", "329346", "b8f95f", "79da44"),
    }
    for i, name in enumerate(NAMES):
        x, y = key_origin(i)
        if i < 10:
            text(x + 12, y - 6, name, INK, small=True)
        style = "red" if i == 0 or i >= 36 else "green" if i == 9 else "gold" if i < 10 else "blue"
        rim, shadow, shine, face = colors[style]
        box(x, y + 1, 25, 22, "b84b26", 3)
        box(x, y, 25, 22, rim, 3)
        box(x + 1, y + 1, 23, 20, shadow, 2)
        box(x + 1, y + 1, 23, 18, shine, 2)
        box(x + 2, y + 3, 21, 16, face, 1)
        icon(x + 12, y + 10, name)


def function_icon(cx, cy, index, ink=INK):
    def mark(rows):
        sprite(cx - len(rows[0]) // 2, cy - len(rows) // 2, rows, {"#": ink})

    if index == 0:
        mark(
            [
                ".###..####.####",
                "#####.####.####",
                "##.##.##...##..",
                "##.##.###..###.",
                "##.##.###..###.",
                "##.##.##...##..",
                "#####.##...##..",
                ".###..##...##..",
            ]
        )
    elif index == 1:
        mark(
            [
                ".#####...####.",
                "#######.######",
                "##......##..##",
                "##......##..##",
                "##..###.##..##",
                "##..###.##..##",
                "##...##.##..##",
                "##...##.##..##",
                "#######.######",
                ".#####...####.",
            ]
        )
    elif index == 9:
        mark(
            [
                ".####..##...##",
                "######.###..##",
                "##..##.###..##",
                "##..##.####.##",
                "##..##.#######",
                "##..##.#######",
                "##..##.##.####",
                "##..##.##..###",
                "######.##..###",
                ".####..##...##",
            ]
        )
    elif index == 2:
        mark(
            [
                "...#########..",
                "...##########.",
                "..........####",
                "...........###",
                "....#......###",
                "..###.....####",
                ".############.",
                "############..",
                ".####.........",
                "...##.........",
                "....#.........",
            ]
        )
    elif index in (3, 36):
        for dx in (-3, 3) if index == 3 else (0,):
            for dy in range(8):
                box(cx + dx + 1 - dy // 2, cy - 4 + dy, 3, 1, ink)
    elif index == 4:
        box(cx - 7, cy - 1, 15, 3, ink)
    elif index in (5, 6):
        icon(cx, cy, NAMES[index])
    elif index == 7:
        for dx, dy in ((0, -3), (-5, 3), (5, 3)):
            text(cx + dx, cy + dy, "?", ink)
    elif index == 8:
        for dx in (-5, 2):
            box(cx + dx, cy - 6, 4, 4, ink, 1)
        for j, width in enumerate((15, 15, 13, 13, 11, 9, 5)):
            box(cx - width // 2, cy + j, width, 1, ink)
    elif index == 38:
        for j in range(12):
            box(cx - 7 + j, cy - 6 + j, 3, 1, ink)
    elif index == 39:
        for j in range(8):
            box(cx - j * 3 // 4, cy - 7 + j, 1 + 2 * (j * 3 // 4), 1, ink)
        box(cx - 2, cy, 5, 7, ink)
    else:
        text(cx, cy, "#" if index == 37 else NAMES[index], ink, 2)


def round_inset(width, height, dy):
    # Sample at pixel centres so the top and bottom have no single-pixel tips.
    v = (2 * dy + 1 - height) / height
    return round(width * (1 - math.sqrt(1 - v * v)) / 2)


def disc(cx, y, w, h, color):
    for j in range(h):
        inset = round_inset(w, h, j)
        box(cx - w // 2 + inset, y + j, w - 2 * inset, 1, color)


def spanish_icon(cx, cy, index, name, face):
    if index == 1:  # Listo
        for j in range(10):
            radius = 7 - (j * 7 // 9)
            box(cx - radius, cy - 5 + j, 2 * radius + 1, 1, INK)
    elif index in (8, 9):
        box(cx - 6, cy - 6, 12, 12, INK)
        if index == 9:
            box(cx - 4, cy - 4, 8, 8, face)
    elif index < 10:
        function_icon(cx, cy, {0: 36, 2: 37, 3: 38, 4: 3, 5: 2, 6: 5, 7: 8}[index])
    elif index == 39:
        function_icon(cx, cy, 39)
    elif name == "Ñ":
        text(cx, cy + 1, "N", INK, 2)
        sprite(cx - 4, cy - 8, [".###..##", "##..###."], {"#": INK})
    else:
        text(cx, cy, name.lower() if len(name) == 2 else name, INK, 2)


def keyboard(model):
    round_keys = model == "Speak1978"
    french = model == "DicteeMagique"
    spanish = model == "SpeakSpain"
    names = NAMES
    if spanish:
        box(5, 82, 310, 139, "ffca21", 12)
        box(9, 83, 302, 130, "f04a23", 10)
        box(12, 90, 296, 121, "087e99", 8)
    elif french:
        box(5, 82, 310, 139, "ffb719", 12)
        box(9, 83, 302, 136, "f04a0d", 10)
        box(12, 90, 296, 121, "087dca", 8)
    elif round_keys:
        box(5, 82, 310, 139, "ffca21", 12)
        box(9, 83, 302, 136, "c6301c", 10)
        box(12, 90, 296, 121, "206eb4", 8)
    else:
        box(10, 89, 300, 123, INK, 9)
        box(12, 91, 296, 119, "075eac", 7)
    if spanish:
        names = (
            "ACENTO LISTO PROGRAMA BORRA REPITE OTRAVEZ SECRETA DILO OFF ON "
            "A B C CH D E F G H I J K L LL M N Ñ O P Q R RR S T U V X Y Z ENTRA"
        ).split()
        above = ((5, "OTRA"), (6, "PALABRA"), (9, "DELETREA"))
        labels = (*names[:5], "VEZ", *names[6:10])
        below = ("ENTRA",)
    elif french:
        above = ((5, "MOT"), (6, "CODE"))
        labels = ("REJOUE", "REPETE", "AIDE", "MYSTERE", "SECRET", "LETTRE", "DIS-LE", "EPELLE")
        below = ("MODULE", "EFFACE", "ESSAIE")
    else:
        above = ((5, "MYSTERY"), (6, "SECRET"), (8, "SAY"))
        labels = ("REPLAY", "REPEAT", "CLUE", "WORD", "CODE", "LETTER", "IT", "SPELL")
        below = ("MODULE", "ERASE", "ENTER")
    for i, label in above:
        text(key_origin(i)[0] + 12, 86, label, LEMON, small=True)
    for i, label in enumerate(labels, 10 - len(labels)):
        text(key_origin(i)[0] + 12, 95, label, LEMON, small=True)
    for i, label in enumerate(below, 40 - len(below)):
        text(key_origin(i)[0] + 12, 206, label, LEMON, small=True)
    if not spanish:
        text(key_origin(37)[0] + 12, 215, "2" if french else "SELECT", LEMON, small=True)

    for i, name in enumerate(names):
        x, y = key_origin(i)
        cx = x + 12
        vowel = name in ("A", "E", "I", "O", "U") or (french and name == "Y")
        action = i < 10 or i >= (39 if spanish else 36)
        if round_keys:
            if vowel:
                disc(cx, y - 2, 27, 26, "ef3423")
            dark, face, glint = (
                ("962020", "ef4029", "ff8a59") if action else ("ad4b1a", "ffa02c", "ffdc71")
            )
            disc(cx, y, 23, 22, INK)
            disc(cx, y + 1, 21, 20, dark)
            disc(cx, y + 1, 19, 18, glint)
            disc(cx, y + 2, 19, 18, face)
        else:
            if french or spanish:
                dark, face, glint = (
                    ("c33216", "fb491b", "ff8752")
                    if action
                    else ("e29009", "ffc124", "ffed72")
                    if vowel
                    else ("d64a0a", "ff790e", "ffac43")
                )
            else:
                dark, face, glint = (
                    ("bc2026", "f03b32", "ff7660")
                    if action
                    else ("c3ad1b", "f7ee29", "fff780")
                    if vowel
                    else ("be4d12", "ff8019", "ffb447")
                )
            box(x, y, 25, 22, "076880" if spanish else "075eac" if french else INK, 4)
            box(x + 1, y + 1, 23, 20, dark, 3)
            box(x + 1, y + 1, 23, 18, glint, 3)
            box(x + 2, y + 2, 21, 17, face, 2)
        if spanish:
            spanish_icon(cx, y + 11, i, name, face)
        elif french and i in (0, 1, 9):
            label = {0: "ARRET", 1: "DEPART", 9: "MARCHE"}[i]
            text(cx, y + 11, label, INK, small=True)
            if i == 0:
                sprite(cx + 3, y + 6, [".#.", "#.#"], {"#": INK})
            elif i == 1:
                sprite(cx - 7, y + 6, ["..#", ".#."], {"#": INK})
        else:
            function_icon(cx, y + 11, i)


# fmt: off
READ_SYMBOLS = {
    3: ["......#......", "..#...#...#..", "...#.###.#...", "....#####....",
        "...#######...", "#############", "...#######...", "....#####....",
        "...#.###.#...", "..#...#...#..", "......#......"],
    4: ["..#####..", ".#######.", ".##...##.", ".##...##.", ".#######.",
        "..#####..", "...###...", "...###...", "...#####.", "...###...", "...#####.", "...###..."],
    5: ["...#####...", ".#########.", "##.......##", "##.......##", "##.......##",
        ".##.....##.", "..##...##..", "...##.##...", "...#####...", "...#####...", "....###...."],
    6: [".#####...#####.", "##...##.##...##", "##....###....##", "##.....#.....##",
        "##.....#.....##", "##.....#.....##", "##.....#.....##", "##.....#.....##",
        "######.#.######", ".....#####....."],
    7: ["...#########...", ".###..###..###.", "###.#.###.#.###", "##..#.###.#..##",
        "##.##.###.##.##", "##....###....##", "###############", ".###..###..###.",
        "..###.....###..", "....#######...."],
    8: ["............##", "..........####", ".......#######", "..#########.##",
        ".###...####.##", "###....####.##", ".###...####.##", "..#########.##",
        ".......#######", "..........####", "............##"],
}


# fmt: on
def read_keyboard():
    box(5, 82, 310, 139, "172e99", 13)
    box(9, 85, 302, 133, "008db0", 11)
    box(13, 86, 294, 131, "70dc26", 9)
    ink = "10312d"
    for i, words in enumerate(
        (
            "REPLAY",
            "WORD ZAPPER",
            "WORD MAKER",
            "READ IT",
            "PICTURE READ",
            "LETTER STUMPER",
            "HEAR IT",
            "WORD ZAP",
        ),
        2,
    ):
        for j, word in enumerate(reversed(words.split())):
            text(key_origin(i)[0] + 12, 96 - j * 6, word, ink, small=True)
    for i, word in enumerate(("MODULE", "ERASE", "ENTER"), 37):
        text(key_origin(i)[0] + 12, 206, word, ink, small=True)
    text(key_origin(37)[0] + 12, 212, "SELECT", ink, small=True)
    for i in range(40):
        x, y = key_origin(i)
        action = i < 10 or i >= 36
        dark, edge, face = (
            ("006787", "36bfd0", "008aa9") if action else ("d3ae09", "fff96b", "ffe321")
        )
        box(x, y, 25, 22, dark, 4)
        box(x + 1, y + 1, 23, 18, edge, 3)
        box(x + 1, y + 2, 23, 17, face, 3)
        if i in READ_SYMBOLS:
            rows = READ_SYMBOLS[i]
            sprite(x + 12 - len(rows[0]) // 2, y + 10 - len(rows) // 2, rows, {"#": "e1ff66"})
        else:
            function_icon(x + 12, y + 10, i, "e1ff66" if action else "1c2426")


FONT.update(
    dict(
        zip(
            "0123456789",
            [
                "3e4549513e",
                "00427f4000",
                "6251494946",
                "2241494936",
                "1814127f10",
                "2f49494931",
                "3e49494932",
                "0101710907",
                "3649494936",
                "264949493e",
            ],
        )
    )
)
FONT.update(
    {
        "+": "08083e0808",
        "-": "0808080808",
        "/": "08082a0808",
        ">": "0041221408",
        "<": "0814224100",
        ".": "000c0c0c00",
    }
)
SMALL.update({"4": "07041f", " ": "00", "/": "180403"})
MATH_COLUMNS = (0, 2, 3, 4, 5, 8, 9)


def math_keyboard():
    # Empty columns hold the activity labels.
    blue, pale = "1352ad", "d4f7ff"
    box(6, 83, 308, 136, "16356c", 11)
    box(7, 84, 306, 134, "256bd2", 10)
    box(8, 85, 304, 60, "2886e8", 10)
    box(8, 128, 304, 23, "2886e8")
    box(8, 151, 304, 26, "2078e1")
    box(73, 99, 116, 104, "c4e3fa")
    for x in (73, 102, 131, 160, 189, 276):
        box(x, 94, 1, 114, "94d1f6")
    for y in (88, 90, 99, 125, 151, 177, 203, 212, 214):
        box(15, y, 290, 1, "9cdcff")
    for x, y, label in (
        (29, 95, "REPEAT"),
        (290, 95, "SOLVE IT"),
        (29, 208, "CLEAR"),
        (145, 208, "MIX IT"),
        (290, 208, "ENTER"),
    ):
        text(x, y, label, pale, small=True)
    for row, lines in enumerate(
        (("WORD", "PROBLEMS"), ("GREATER", "/LESS"), ("WRITE", "IT"), ("NUMBER", "STUMPER"))
    ):
        for j, label in enumerate(lines):
            text(219, 108 + row * 26 + j * 7, label, pale, small=True)
    rows = (
        ("repeat", "7", "8", "9", "/", "word", "ON"),
        (">", "4", "5", "6", "X", "compare", "OFF"),
        ("<", "1", "2", "3", "-", "24", "GO"),
        ("C", "0", ".", "mix", "+", "#", "enter"),
    )
    for row, keys in enumerate(rows):
        for col, key in zip(MATH_COLUMNS, keys):
            x, y = key_origin(10 * row + col)
            cx, cy = x + 12, y + 10
            if 2 <= col <= 5:
                rim, edge, face = "1754b0", "efffff", "8febff"
            else:
                rim, edge, face = "fc9b39", "fffce7", "ffdfa4"
            disc(cx, y, 23, 22, rim)
            disc(cx, y + 2, 19, 17, edge)
            disc(cx, y + 3, 19, 16, face)
            if key == "word":
                sprite(
                    cx - 6,
                    cy - 5,
                    [
                        "#############",
                        "#############",
                        "##.........##",
                        "##..#####..##",
                        "##..#####..##",
                        "##.....##..##",
                        "##.....##..##",
                        "##..#####..##",
                        "##..#####..##",
                        "##.........##",
                        "#############",
                    ],
                    {"#": blue},
                )
            elif key == "compare":
                text(cx - 4, cy, ">", blue, 2)
                text(cx + 5, cy, "<", blue, 2)
            elif key == "mix":
                sprite(cx - 6, cy - 5, READ_SYMBOLS[3], {"#": blue})
            elif key in ("repeat", "enter"):
                function_icon(cx, cy, 3 if key == "repeat" else 39, blue)
            elif key == "24":
                text(cx, cy, key, blue, 2, small=True)
                for i in range(12):
                    box(cx + 5 - i, cy - 6 + i, 2, 1, blue)
            elif key in ("GO", "OFF", "ON"):
                function_icon(cx, cy, {"GO": 1, "OFF": 0, "ON": 9}[key], blue)
            else:
                text(cx, cy, key, blue, 2)


def draw(model):
    header(model)
    if model == "Grillo":
        italian_keyboard()
    elif model == "SpeakNRead":
        read_keyboard()
    elif model == "SpeakNMath":
        math_keyboard()
    else:
        keyboard(model)


# Japan uses the same round key mould and legends as 1978. Substitute
# palette entries after indexing so the pixels and selection masks match.
JAPAN_PALETTE = {
    # Grey case, dark grille and display surround
    "891b30": "676b72",
    "b02031": "92979e",
    "ff7660": "f5f6f7",
    "ed3834": "dfe1e4",
    "e72b30": "c9cbce",
    "a32030": "767c84",
    "ff6855": "f2f4f6",
    "9e1d30": "858b93",
    "551c2a": "343941",
    "271c2c": "23282e",
    "4c3942": "50565b",
    # Printed badge, green border and blue key field
    "ffca21": "f3f5f6",
    "ffea66": "ffffff",
    "bd3420": "009760",
    "14528f": "305993",
    "c6301c": "009c68",
    "206eb4": "366aa1",
    LEMON: "f8fcff",
    INK: "142632",
    # Vowel rings, letter keys and function keys
    "ef3423": "38e6a2",
    "ad4b1a": "006945",
    "ffa02c": "0cc078",
    "ffdc71": "69f6b6",
    "962020": "858d96",
    "ef4029": "e1e3e5",
    "ff8a59": "ffffff",
}


READ_HOUSING = {
    "891b30": "948c0c",
    "b02031": "cfbe0b",
    "ff7660": "ffff8b",
    "ed3834": "fff62d",
    "e72b30": "f5e91b",
    "a32030": "a89b0a",
    "ff6855": "fff968",
    "9e1d30": "908714",
    "551c2a": "463f16",
    "271c2c": "10172e",
    "4c3942": "374362",
}

MATH_HOUSING = {
    "891b30": "70787f",
    "b02031": "b6bec2",
    "ff7660": "ffffff",
    "ed3834": "f1f3f4",
    "e72b30": "dfe4e6",
    "a32030": "929ea3",
    "ff6855": "ffffff",
    "9e1d30": "929ca5",
    "551c2a": "44505e",
    "271c2c": "111d33",
    "4c3942": "374965",
}

FRENCH_HOUSING = {
    "891b30": "9b3116",
    "b02031": "c6370d",
    "ed3834": "ff681e",
    "e72b30": "ff5710",
    "ff7660": "ff9e50",
    "a32030": "c23c0a",
    "ff6855": "ff9341",
    "9e1d30": "bd3708",
    "551c2a": "59281e",
}


def panel_artwork(model):
    """64 RGB triples and 320x224 indexed pixels with key mask."""
    japan = model == "SpeakJapan"
    if japan:
        model = "Speak1978"
    draw(model)
    palette = sorted({c for line in canvas for c in line})
    assert len(palette) <= 64
    indices = {color: i for i, color in enumerate(palette)}
    pixels = bytearray(indices[c] for line in canvas for c in line)
    for i in range(len(NAMES)):
        if model == "SpeakNMath" and i % 10 not in MATH_COLUMNS:
            continue
        x, y = key_origin(i)
        w, h = KEY_W - 2 * CAP_INSET, KEY_H - 2 * CAP_INSET
        for dy in range(h):
            edge_y = min(dy, h - 1 - dy)
            if model in ("Speak1978", "SpeakNMath"):
                inset = 1 + round_inset(w - 2, h, dy)
            else:
                inset = max(0, 3 - edge_y)
            for dx in range(inset, w - inset):
                pixels[(y + dy) * WIDTH + x + dx] |= 0x40
    if japan:
        palette = [JAPAN_PALETTE.get(c, c) for c in palette]
    elif model == "DicteeMagique":
        palette = [FRENCH_HOUSING.get(c, c) for c in palette]
    elif model == "SpeakNRead":
        palette = [READ_HOUSING.get(c, c) for c in palette]
    elif model == "SpeakNMath":
        palette = [MATH_HOUSING.get(c, c) for c in palette]
    return bytes.fromhex("".join(palette)).ljust(192, b"\0") + pixels


def segment_hex():
    words = (
        list(segment_stencil())
        + list(segment_stencil(True))
        + list(segment_stencil(reading=True))
        + list(segment_stencil(spanish=True))
    )
    return "".join(
        " ".join(f"{word:02x}" for word in words[i : i + 16]) + "\n"
        for i in range(0, len(words), 16)
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    files = {"layout.svh": rtl_header(), "segments.hex": segment_hex()}
    for filename, data in files.items():
        path = OUT / filename
        if args.check:
            if path.read_text() != data:
                raise SystemExit(f"Regenerate {path} with tools/panel_art.py")
        else:
            path.write_text(data)

    if not args.check:
        PANELS.mkdir(exist_ok=True)
    # Stable set IDs consumed by rtl/mame_loader.sv. Several machines
    # have identical artwork but use different chips in a merged archive.
    variants = {
        "Grillo":        [(1, "snspellit")],
        "DicteeMagique": [(2, "snspellfr")],
        "Speak1980":     [(3, "snspell"), (7, "snspellub"), (8, "snspelluka")],
        "SpeakJapan":    [(4, "snspelljp")],
        "Speak1978":     [(5, "snspellua"), (6, "snspelluk"), (10, "snspellp")],
        "SpeakSpain":    [(9, "snspellsp")],
        "SpeakNRead":    [(11, "snread")],
        "SpeakNMath":    [(12, "snmath"), (13, "snmatha"), (14, "snmathp")],
    }
    for model, sets in variants.items():
        artwork = panel_artwork(model)
        for set_id, name in sets:
            data = b"SN2" + bytes([set_id]) + artwork
            data += crc32(data).to_bytes(4, "little")
            path = PANELS / (name + ".pnl")
            if args.check:
                if path.read_bytes() != data:
                    raise SystemExit(f"Regenerate {path} with tools/panel_art.py")
            else:
                path.write_bytes(data)

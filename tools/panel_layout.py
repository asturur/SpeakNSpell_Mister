"""Fixed 4:3 panel geometry. Artwork changes belong in panel_art.py."""

import math

WIDTH, HEIGHT = 320, 224
NAMES = [
    "STOP",
    "VIA",
    "RITORNO",
    "REPLICA",
    "AIUTO",
    "INDOVINA",
    "CODICE",
    "ALFABETO",
    "RIPETI",
    "SCRIVI",
    *"ABCDEFGHIJKLMNOPQRSTUVWXYZ",
    "APOSTROFO",
    "MODULI",
    "CANCELLA",
    "CONTROLLO",
]

# Origins include the entire cell. The key cap is inset by two pixels.
VFD_X, VFD_Y, DIGIT_W, DIGIT_H = 25, 33, 30, 40
READ_DIGIT_W = 9 * DIGIT_W // 10  # Same glass, ten positions, nine connected.
US_VFD_X = (WIDTH - 8 * DIGIT_W) // 2
KEY_X, KEY_Y, KEY_W, KEY_H = 15, 99, 29, 26
CAP_INSET = 2


def key_origin(index):
    row, col = divmod(index, 10)
    return KEY_X + col * KEY_W + CAP_INSET, KEY_Y + row * KEY_H + CAP_INSET


def rtl_header():
    lines = ["// Generated from tools/panel_layout.py by tools/panel_art.py"]
    for name in (
        "VFD_X",
        "US_VFD_X",
        "VFD_Y",
        "DIGIT_W",
        "READ_DIGIT_W",
        "DIGIT_H",
        "KEY_X",
        "KEY_Y",
        "KEY_W",
        "KEY_H",
    ):
        value = globals()[name]
        bits = 9 if name.endswith(("_X", "_Y")) else 6 if name == "DIGIT_H" else 5
        lines.append(f"localparam [{bits - 1}:0] {name} = {bits}'d{value};")
    return "\n".join(lines) + "\n"


def segment_stencil(english=False, reading=False, spanish=False):
    # Each pixel stores its nearest segment (low nibble) and glow level.
    lines = [
        (8, 4, 23, 4),
        (25, 6, 25, 17),
        (25, 22, 25, 33),
        (8, 35, 23, 35),
        (6, 22, 6, 33),
        (6, 6, 6, 17),
        (8, 19.5, 14, 19.5),
        (17, 19.5, 23, 19.5),
        (15.5, 6, 15.5, 17),
        (15.5, 22, 15.5, 33),
        (14, 21, 8, 33),
        (8, 6, 14, 18),
        (17, 18, 23, 6),
        (17, 21, 23, 33),
        (1, 34, 1, 34),
        (1, 37, 0, 38),
    ]
    if reading or spanish:
        # Bit 14 drives the triangle above the letter on both displays.
        # Shift the bars down slightly to leave a gap below the mark.
        lines = [(a - 2, max(b, 6), c - 2, max(d, 6)) for a, b, c, d in lines[:14]]
        if spanish:
            lines.append((26, 36, 26, 36))
    if english:
        # Decimal and apostrophe are to the right of each US character.
        lines = [(a - 2, b, c - 2, d) for a, b, c, d in lines[:14]]
        lines.extend([(26, 36, 26, 36), (28, 2, 28, 8)])

    def distance(x, y, line):
        a, b, c, d = line
        u, v = c - a, d - b
        t = min(1, max(0, ((x - a) * u + (y - b) * v) / max(1, u * u + v * v)))
        return math.hypot(x - a - t * u, y - b - t * v)

    for y in range(DIGIT_H):
        for x in range(DIGIT_W):
            if (reading or spanish) and y < 3 and abs(x - READ_DIGIT_W // 2) <= 2 - y:
                yield 6 * 16 + 14
                continue
            r, bit = min((distance(x, y, line), i) for i, line in enumerate(lines))
            if spanish and bit == 14:
                bit = 15  # The triangle occupies bit 14, leaving 15 for the point.
            elif 8 <= bit <= 9 or bit == 15:
                r += 0.42
            elif 10 <= bit <= 13:
                r += 0.15
            level = sum(r <= threshold for threshold in (0.55, 1.05, 1.38, 1.9, 2.4, 3.2))
            yield level * 16 + bit

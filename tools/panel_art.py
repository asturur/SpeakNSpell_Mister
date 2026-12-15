"""Generate the MiSTer panel's indexed tiles, captions and VFD stencil."""
import argparse
import math
from pathlib import Path

from panel_layout import HEIGHT, WIDTH, NAMES, key_origin, rtl_header, segment_stencil

OUT = Path(__file__).resolve().parents[1] / "rtl/panel"

# Five by seven lettering, one byte per column with the top pixel in bit 0.
FONT = dict(zip("ABCDEFGHIJKLMNOPQRSTUVWXYZ", [
    "7e0909097e", "7f49494936", "3e41414122", "7f4141221c", "7f49494941",
    "7f09090901", "3e4149497a", "7f0808087f", "41417f4141", "2040413f01",
    "7f08142241", "7f40404040", "7f0204027f", "7f0408107f", "3e4141413e",
    "7f09090906", "3e4151215e", "7f09192946", "2649494932", "01017f0101",
    "3f4040403f", "1f2040201f", "3f4030403f", "6314081463", "0708700807",
    "6151494543",
]))
FONT.update({"?": "0201510906", "'": "0503", "#": "147f147f14"})
SMALL = dict(zip("ABCDEFGHIJKLMNOPQRSTUVWXYZ", [
    "1e051e","1f150a","0e1111","1f110e","1f1511","1f0501","0e111d","1f041f",
    "1f","08100f","1f041b","1f1010","1f021f","1f02081f","0e110e","1f0502",
    "0e191e","1f051a","121509","011f01","0f100f","071807","1f081f","1b041b",
    "031c03","191513",
]))

INK = "201d34"
CREAM = "fff6da"
LEMON = "ffec55"
canvas = [[INK] * WIDTH for _ in range(HEIGHT)]


def box(x, y, w, h, color, radius=0):
    for j in range(h):
        d = max(0, radius - min(j, h-1-j))
        inset = radius - round(math.sqrt(max(0, radius**2-d*d)))
        if inset * 2 < w:
            canvas[y+j][x+inset:x+w-inset] = [color] * (w-2*inset)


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
                box(cx-len(columns)*scale//2+i*scale, cy-height*scale//2+j*scale,
                    scale, scale, color)


def sprite(x, y, rows, colors):
    for j, line in enumerate(rows):
        for i, ch in enumerate(line):
            if ch in colors:
                canvas[y+j][x+i] = colors[ch]


def header():
    # Moulded red housing and two slotted speaker grilles.
    box(0, 0, 320, 240, "891b30", 9)
    box(1, 0, 318, 237, "b02031", 8)
    box(3, 1, 314, 233, "ff7660", 7)
    box(4, 3, 312, 230, "ed3834", 6)
    box(6, 5, 308, 225, "e72b30", 5)
    for x in (20, 236):
        for j in range(4):
            box(x, 8+j*4, 64, 3, "ff6855", 1)
            box(x, 7+j*4, 64, 3, "9e1d30", 1)
            box(x+1, 7+j*4, 62, 2, "551c2a", 1)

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
    for offset, color in [(1,"9e1d30"), (0,LEMON)]:
        for j, line in enumerate(logo):
            for i, bit in enumerate(line):
                if bit == "#":
                    box(104+2*i+offset, 5+2*j+offset, 2, 2, color)
    text(197, 15, "PARLANTE", "9e1d30")
    text(197, 14, "PARLANTE", CREAM)
    for x in (94, 225):
        box(x-2, 12, 5, 1, LEMON)
        box(x, 10, 1, 5, LEMON)

    # Recessed glass. All nine digits are added live by the FPGA.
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
        sprite(cx-len(rows[0])//2, cy-len(rows)//2, rows, {"#": INK})
    if name == "STOP":
        box(cx-7, cy-2, 15, 5, CREAM, 1)
    elif name == "VIA":
        mark(["##..#####......","##########...##","###############","###############",
              "###############","###############","####...########","##.......####..",
              "##.............","##.............","##.............","##............."])
    elif name == "RITORNO":
        mark(["...############","...############",".............##",".....#.......##",
              "....##.......##","...###.......##","..#############",".##############",
              "..####.........","...###.........","....##.........",".....#........."])
    elif name == "REPLICA":
        for x in (cx-1,cx+7):
            for dy in range(-6,7):
                box(x-6+abs(dy),cy+dy,7-abs(dy),1,INK)
    elif name == "AIUTO":
        text(cx,cy,"SOS",INK)
    elif name == "INDOVINA":
        text(cx,cy,"?",INK,2)
    elif name == "CODICE":
        mark(["..#####..",".#######.","#########","#########","#########",
              ".#######.","..#####..","...###...","..#####..","..#####..",
              ".#######.",".#######.","#########"])
    elif name == "ALFABETO":
        text(cx,cy-3,"AB",INK,small=True)
        text(cx,cy+3,"C",INK,small=True)
    elif name == "RIPETI":
        box(cx-7,cy-7,15,15,INK,7)
        box(cx-5,cy-5,11,11,"ffda27",5)
        for dx in (-3,2):
            box(cx+dx,cy-3,2,3,INK)
            box(cx+dx,cy+1,2,2,INK)
        box(cx-2,cy+3,5,1,INK)
    elif name == "SCRIVI":
        box(cx-7,cy-1,15,3,INK)
        box(cx-1,cy-7,3,15,INK)
    elif name == "CONTROLLO":
        box(cx-7,cy-7,15,15,CREAM,7)
        box(cx-4,cy-4,9,9,"ee3d34",4)
    else:
        text(cx,cy,{"APOSTROFO":"'","MODULI":"#","CANCELLA":"X"}.get(name,name),CREAM,2)


def keyboard():
    box(5, 83, 310, 129, "a32030", 12)
    box(6, 83, 308, 127, "72b12c", 11)
    box(7, 83, 306, 125, LEMON, 10)
    box(9, 85, 302, 121, "4a9d42", 9)
    box(11, 87, 298, 117, "b84b26", 7)
    box(11, 88, 298, 116, "ffb447", 7)
    box(12, 90, 296, 113, "ff9133", 6)
    box(13, 90, 294, 10, "ffb447", 3)
    colors = {
        'blue': ("18477c","207ece","56caff","169efa"),
        'gold': ("9d5021","ed9019","fff780","ffda27"),
        'red': ("922030","c02831","ff8170","ee3d34"),
        'green': ("186345","329346","b8f95f","79da44"),
    }
    for i, name in enumerate(NAMES):
        x, y = key_origin(i)
        if i < 10:
            text(x+12,y-6,name,INK,small=True)
        style = 'red' if i == 0 or i >= 36 else 'green' if i == 9 else 'gold' if i < 10 else 'blue'
        rim, shadow, shine, face = colors[style]
        box(x,y+1,25,22,"b84b26",3)
        box(x,y,25,22,rim,3)
        box(x+1,y+1,23,20,shadow,2)
        box(x+1,y+1,23,18,shine,2)
        box(x+2,y+3,21,16,face,1)
        icon(x+12,y+10,name)


def controls():
    box(7,213,306,22,"ff6855",6)
    box(7,212,306,22,"891b30",6)
    box(8,213,304,20,INK,5)
    # D-pad and selected key name on the left.
    box(16,221,13,5,CREAM,1)
    box(20,217,5,13,CREAM,1)
    box(21,222,3,3,"4c3942")
    box(91,217,1,13,"4c3942")
    for x,button,name,color in [(105,"A","PREMI","79da44"),(155,"B","CANC.","ff8170"),
                                 (204,"X","CONTROLLO","56caff"),(279,"Y","VIA","ffda27")]:
        box(x-6,217,13,13,color,6)
        text(x,223,button,INK)
        text(x+10+len(name)*3-1,223,name.rstrip("."),CREAM)
        if name.endswith("."):
            box(x+35,225,2,2,CREAM)


def build():
    header()
    keyboard()
    controls()
    palette = sorted({c for line in canvas for c in line})
    tiles, layout = {}, []
    for y in range(0,HEIGHT,4):
        for x in range(0,WIDTH,4):
            tile = tuple(palette.index(c) for line in canvas[y:y+4] for c in line[x:x+4])
            layout.append(tiles.setdefault(tile,len(tiles)))
    assert len(tiles) <= 1024 and len(palette) <= 64
    print(f"{len(tiles)} tiles, {len(palette)} colors")
    # Fixed ROM depths leave room for edits without changing the RTL.
    pixels = [index for tile in tiles for index in tile]
    pixels.extend([0] * (16384 - len(pixels)))
    palette.extend(["000000"] * (64 - len(palette)))
    captions = []
    for name in NAMES:
        columns = lettering(name)
        for row in range(8):
            captions.append(sum(((col >> row) & 1) << i for i,col in enumerate(columns)))
    return {
        "map": (3,layout),
        "tiles": (2,pixels),
        "palette": (6,[int(c,16) for c in palette]),
        "captions": (14,captions),
        "segments": (2,list(segment_stencil())),
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    files = {"layout.svh": rtl_header()}
    for name, (width, words) in build().items():
        files[name+".hex"] = "".join(f"{word:0{width}x}" + ("\n" if i%16 == 15 else " ")
                       for i,word in enumerate(words)).rstrip()+"\n"
    for filename, data in files.items():
        path = OUT / filename
        if args.check:
            if path.read_text() != data:
                raise SystemExit(f"Regenerate {path} with tools/panel_art.py")
        else:
            path.write_text(data)

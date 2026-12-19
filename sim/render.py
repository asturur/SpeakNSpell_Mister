"""Render one RGB frame from the MiSTer video RTL using Icarus."""

import argparse
import subprocess
import tempfile
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--focus", type=int, choices=range(40), metavar="KEY")
    language = parser.add_mutually_exclusive_group()
    language.add_argument("--read", action="store_true", help="Speak & Read, first exercise")
    language.add_argument("--math", action="store_true", help="Speak & Math, first exercise")
    language.add_argument(
        "--french", action="store_true", help="use La Dictée Magique and its boot prompt"
    )
    language.add_argument("--spanish", action="store_true", help="Spanish prototype with accents")
    language.add_argument("--english", action="store_true", help="use the eight-digit English VFD")
    parser.add_argument("--panel", type=Path, help="override the default panel ROM")
    parser.add_argument("--pressed", action="store_true", help="hold the selected key")
    parser.add_argument("--digits", help="nine 16-bit VFD masks, leftmost digit first")
    parser.add_argument("--scale", type=int, default=1)
    args = parser.parse_args()
    if args.scale < 1:
        parser.error("--scale must be positive")
    if args.focus is None:
        args.focus = 29 if args.math else 1
    with tempfile.TemporaryDirectory() as tmp:
        sim = Path(tmp) / "video"
        raw = Path(tmp) / "frame.rgb"
        subprocess.run(
            [
                "iverilog",
                "-g2012",
                "-s",
                "video_tb",
                "-o",
                sim,
                "rtl/panel_rom.sv",
                "rtl/vfd_video.sv",
                "sim/video_tb.sv",
            ],
            cwd=ROOT,
            check=True,
        )
        command = ["vvp", sim, f"+rgb={raw}", f"+focus={args.focus}"]
        panel = args.panel
        if args.read or args.math:
            command.append("+read" if args.read else "+math")
            panel = panel or ROOT / (
                "panels/Speak & Read (1980).rdr" if args.read else "panels/Speak & Math (1980).mth"
            )
        elif args.spanish:
            command.append("+spanish")
            panel = panel or ROOT / "panels/Speak & Spell (Spanish).pro"
        elif args.french:
            command.append("+french")
            panel = panel or ROOT / "panels/La Dictee Magique (1981).pnl"
        elif args.english:
            command.append("+english")
            panel = panel or ROOT / "panels/Speak & Spell (US 1980).p80"
        else:
            panel = panel or ROOT / "panels/Il Grillo Parlante (1983).pnl"
        command.append(f"+panel={panel.resolve()}")
        if args.pressed:
            command.append(f"+pressed={1 << args.focus:x}")
        if args.digits:
            if len(args.digits) != 36 or not all(
                c in "0123456789abcdefABCDEF" for c in args.digits
            ):
                parser.error("--digits requires 36 hex digits")
            command.append("+digits=" + "".join(args.digits[i : i + 4] for i in range(32, -1, -4)))
        subprocess.run(command, cwd=ROOT, check=True)
        frame = Image.frombytes("RGB", (320, 224), raw.read_bytes())
        frame.resize((320 * args.scale, 224 * args.scale), Image.Resampling.NEAREST).save(
            args.output
        )


if __name__ == "__main__":
    main()

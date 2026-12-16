"""Run Speak & Spell firmware on the board RTL and optionally compare MAME audio."""

import argparse
import math
import os
import struct
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def compare(work, mame, rompath, audio, model):
    # Schedule Go one frame ahead of the RTL press (MAME 0.288).
    start = 245 if model.startswith(("snmath", "snread")) else 89
    row, mask = (3, 4) if model.startswith("snmath") else (7, 2)
    (work / "via.lua").write_text(f"""
local frame = 0
local via = manager.machine.ioport.ports[":IN.{row}"]:field({mask})
subscribe = emu.add_machine_frame_notifier(function()
    frame = frame + 1
    if frame == {start} then via:set_value(1) end
    if frame == {start + 6} then via:clear_value() end
end)
""")
    subprocess.run(
        [
            mame.resolve(),
            model,
            "-noreadconfig",
            "-rompath",
            rompath.resolve(),
            "-video",
            "none",
            "-sound",
            "none",
            "-wavwrite",
            "reference.wav",
            "-samplerate",
            "8000",
            "-nothrottle",
            "-seconds_to_run",
            str(1 + len(audio) // 16000),
            "-keyboardprovider",
            "none",
            "-skip_gameinfo",
            "-autoboot_delay",
            "0",
            "-autoboot_script",
            "via.lua",
        ],
        cwd=work,
        check=True,
        timeout=30,
        env=dict(os.environ, SDL_VIDEODRIVER="dummy"),
    )
    with wave.open(str(work / "reference.wav")) as reference:
        if (reference.getframerate(), reference.getnchannels(), reference.getsampwidth()) != (
            8000,
            1,
            2,
        ):
            raise SystemExit("Expected 8 kHz mono 16-bit MAME audio")
        expected = reference.readframes(len(audio) // 2)
    if len(expected) != len(audio):
        raise SystemExit("Short MAME recording")

    # MAME exports at half gain. Compare levels over 25 ms speech frames
    # because the excitation and DAC differ between the two implementations.
    def rms(values):
        return math.sqrt(sum(x * x for x in values) / len(values))

    def envelope(values):
        return [rms(values[i : i + 200]) for i in range(0, samples, 200)]

    samples = len(audio) // 2
    rtl = struct.unpack(f"<{samples}h", audio)
    ref = [2 * x for x in struct.unpack(f"<{samples}h", expected)]
    level = rms(ref)
    if not level:
        raise SystemExit("Silent MAME recording")
    error = rms([a - b for a, b in zip(envelope(rtl), envelope(ref))]) / level
    if error > 0.10:
        raise SystemExit(f"Speech envelope differs from MAME by {error:.2%} (limit 10%)")
    print(f"PASS {samples} samples, frame RMS error against MAME {error:.2%}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--model",
        default="snspellit",
        choices=(
            "snread",
            "snmath",
            "snmatha",
            "snspellit",
            "snspell",
            "snspellua",
            "snspelluk",
            "snspelljp",
            "snspellfr",
        ),
    )
    parser.add_argument("--rompath", type=Path, default=Path.home() / ".mame/roms-local")
    parser.add_argument("--mame", type=Path, help="compare RTL audio with MAME 0.288")
    parser.add_argument("--wav", type=Path, help="save the TMS51xx output")
    parser.add_argument("--trace", action="store_true")
    args = parser.parse_args()
    sources = [
        line.split()[3]
        for line in (ROOT / "files.qip").read_text().splitlines()
        if "VERILOG_FILE rtl/" in line
    ]
    with tempfile.TemporaryDirectory() as temp:
        work = Path(temp)
        image = work / "firmware.bin"
        subprocess.run(
            [
                sys.executable,
                ROOT / "tools/pack_rom.py",
                "--rompath",
                args.rompath,
                "--model",
                args.model,
                "-o",
                image,
            ],
            check=True,
        )
        subprocess.run(
            [
                "verilator",
                "--binary",
                "--timing",
                "-j",
                "4",
                "-CFLAGS",
                "-std=c++20",
                "-MAKEFLAGS",
                "PYTHON3=python3",
                "--Mdir",
                work / "obj",
                "--top-module",
                "firmware_tb",
                *sources,
                "sim/firmware_tb.sv",
            ],
            cwd=ROOT,
            check=True,
        )
        recording = work / "audio.pcm"
        command = [
            work / "obj/Vfirmware_tb",
            f"+image={image}",
            f"+pcm={recording}",
        ]
        if args.model in ("snread", "snmath", "snmatha"):
            command.append("+" + args.model)
        elif args.model == "snspellfr":
            command.append("+french")
        elif args.model != "snspellit":
            command.append("+english")
        if args.trace:
            command.append("+trace")
        subprocess.run(command, cwd=work, check=True)
        audio = recording.read_bytes()
        samples = 64000 if args.model.startswith(("snmath", "snread")) else 49000
        if len(audio) != samples * 2:
            raise SystemExit("Unexpected RTL recording length")
        if args.wav:
            args.wav.parent.mkdir(parents=True, exist_ok=True)
            with wave.open(str(args.wav), "wb") as out:
                out.setparams((1, 2, 8000, 0, "NONE", ""))
                out.writeframes(audio)
        if args.mame:
            compare(work, args.mame, args.rompath, audio, args.model)


if __name__ == "__main__":
    main()

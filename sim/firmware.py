"""Run Speak & Spell firmware on the board RTL and optionally compare MAME audio."""

import argparse
import math
import os
import struct
import subprocess
import sys
import tarfile
import tempfile
import wave
from pathlib import Path
from zipfile import BadZipFile

ROOT = Path(__file__).resolve().parents[1]
BUCO_START = 73500  # Quiet interval between "Esatto" and the next prompt, at 8 kHz.


def compare(work, mame, rompath, audio, model, buco=False):
    # Schedule the keys one frame ahead of the RTL presses (MAME 0.288).
    start = 245 if model.startswith(("snmath", "snread")) else 89
    row, mask = (3, 4) if model.startswith("snmath") else (7, 2)
    keys = [(start, row, mask)]
    if buco:
        # VIA, B, A, C, O, Controllo
        keys = [(55, 7, 2), (252, 0, 2), (315, 0, 1), (378, 0, 4), (441, 2, 16), (504, 5, 16)]
    events = ", ".join(f"{{{frame},{row},{mask}}}" for frame, row, mask in keys)
    offset = BUCO_START if buco else 0
    (work / "via.lua").write_text(f"""
local frame = 0
local keys = {{{events}}}
subscribe = emu.add_machine_frame_notifier(function()
    frame = frame + 1
    for _, key in ipairs(keys) do
        if frame == key[1] or frame == key[1] + 6 then
            local field = manager.machine.ioport.ports[":IN." .. key[2]]:field(key[3])
            if frame == key[1] then field:set_value(1) else field:clear_value() end
        end
    end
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
            str(1 + (offset + len(audio) // 2) // 8000),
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
        reference.setpos(offset)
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
    print(f"Diagnostic only, {samples} samples, frame RMS difference from MAME {error:.2%}")


def main():
    sys.path.insert(0, str(ROOT))
    from tools import pack_rom, prepare_sd

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--model", default="snspellit", choices=pack_rom.MODELS)
    parser.add_argument("--rompath", type=Path, default=pack_rom.ROMPATH)
    parser.add_argument("--mame", type=Path, help="compare RTL audio with MAME 0.288")
    parser.add_argument("--wav", type=Path, help="save the TMS51xx output")
    parser.add_argument(
        "--buco", action="store_true", help="record Grillo's second prompt and BUCO"
    )
    parser.add_argument("--trace", action="store_true")
    args = parser.parse_args()
    if args.buco and args.model != "snspellit":
        parser.error("--buco requires the Italian model (snspellit)")
    sources = [
        line.split()[3]
        for line in (ROOT / "files.qip").read_text().splitlines()
        if "VERILOG_FILE rtl/" in line
    ]
    with tempfile.TemporaryDirectory() as temp:
        work = Path(temp)
        # Exercise the machine selection used by the actual MGL and OSD.
        filename = pack_rom.MODELS[args.model].filename
        launcher, panel = prepare_sd.read_launchers(ROOT / "releases")[filename]
        top = (ROOT / "SpeakNSpell.sv").read_text()
        options = top.split("O[14:12],Machine,")[1].split(";")[0].split(",")
        machine = options.index(prepare_sd.MACHINES[args.model])
        print(f"{launcher.name} selects machine {machine}, {filename}, {panel.name}", flush=True)
        image = work / filename
        try:
            image.write_bytes(pack_rom.build(args.rompath, args.model))
        except (ValueError, OSError, BadZipFile, tarfile.TarError) as exc:
            parser.error(str(exc))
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
            f"+model={args.model}",
            f"+machine={machine}",
            f"+image={image}",
            f"+pcm={recording}",
        ]
        if args.trace:
            command.append("+trace")
        if args.buco:
            command.append("+buco")
        subprocess.run(command, cwd=work, check=True)
        audio = recording.read_bytes()
        samples = 64000 if args.model.startswith(("snmath", "snread")) else 49000
        if args.buco:
            samples = 100000
        if len(audio) != samples * 2:
            raise SystemExit("Unexpected RTL recording length")
        if args.buco:
            audio = audio[BUCO_START * 2 :]
        if args.wav:
            args.wav.parent.mkdir(parents=True, exist_ok=True)
            with wave.open(str(args.wav), "wb") as out:
                out.setparams((1, 2, 8000, 0, "NONE", ""))
                out.writeframes(audio)
        if args.mame:
            compare(work, args.mame, args.rompath, audio, args.model, args.buco)


if __name__ == "__main__":
    main()

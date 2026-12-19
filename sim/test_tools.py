"""Pack synthetic chips and check the firmware-free release."""

import io
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest.mock import patch
from zipfile import ZipFile
from zlib import crc32

from tools import pack_rom, package, prepare_sd


class ReleaseTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)

    def test_split_set_and_packed_crc(self):
        voice = bytes(range(256)) * 64
        program = bytes(4096)
        pla = b".e\n"
        image = voice + program + bytes(2048) + bytes.fromhex("c33f0400") * 64 + bytes(128)
        spec = pack_rom.Model(
            "Grillo.bin", crc32(image), crc32(program), crc32(pla), crc32(pla), (crc32(voice),)
        )
        with ZipFile(self.root / "snspellit.zip", "w") as archive:
            archive.writestr("voice", voice)
            archive.writestr("program", program)
        with (
            patch.dict(pack_rom.MODELS, snspellit=spec),
            patch.object(pack_rom, "INSTRUCTION_PLA", crc32(pla)),
        ):
            with self.assertRaises(pack_rom.MissingChip):
                pack_rom.build(self.root)
            with ZipFile(self.root / "snspell.zip", "w") as archive:
                archive.writestr("shared/decode.pla", pla)
            self.assertEqual(pack_rom.build(self.root), image)
            pack_rom.MODELS["snspellit"] = spec._replace(image_crc=spec.image_crc ^ 1)
            with self.assertRaisesRegex(ValueError, "Invalid snspellit image"):
                pack_rom.build(self.root)

    def test_grillo_key_mask(self):
        # The panel mask replaces the original RTL key outlines.
        pixels = (package.ROOT / "panels/Grillo.pnl").read_bytes()[196:-4]
        for y in range(224):
            for x in range(320):
                dx, dy = (x - 15) % 29, (y - 99) % 26
                edge_x, edge_y = min(dx, 28 - dx), min(dy, 25 - dy)
                expected = (
                    15 <= x < 305
                    and 99 <= y < 203
                    and min(edge_x, edge_y) >= 2
                    and edge_x + edge_y >= 7
                )
                self.assertEqual(bool(pixels[y * 320 + x] & 0x40), expected, (x, y))

    def test_invalid_panel(self):
        panel = self.root / "test.pnl"
        valid = (package.ROOT / "panels/Grillo.pnl").read_bytes()
        panel.write_bytes(valid[:-1] + bytes([valid[-1] ^ 1]))
        with self.assertRaises(ValueError):
            prepare_sd.check_panel(panel)
        pixels = valid[:196] + b"\x80" + valid[197:-4]
        panel.write_bytes(pixels + crc32(pixels).to_bytes(4, "little"))
        with self.assertRaises(ValueError):
            prepare_sd.check_panel(panel)

    def test_launcher_requires_panel(self):
        launcher = self.root / "Grillo.mgl"
        launcher.write_text(
            "<mistergamedescription><rbf>_Other/SpeakNSpell</rbf>"
            '<file index="1" path="Grillo.bin"/></mistergamedescription>'
        )
        with self.assertRaisesRegex(ValueError, "Invalid core or file slots"):
            prepare_sd.read_launchers(self.root)

    def test_launcher_machine(self):
        launcher = self.root / "test.mgl"
        for option in ("", '<option name="Machine" value="Speak n Math"/>'):
            launcher.write_text(
                "<mistergamedescription><rbf>_Other/SpeakNSpell</rbf>"
                f"{option}"
                '<file index="1" path="SpeakNRead.bin"/>'
                '<file index="3" path="SpeakNRead.pnl"/></mistergamedescription>'
            )
            with self.assertRaisesRegex(ValueError, "Expected Machine Speak n Read"):
                prepare_sd.read_launchers(self.root)

    def test_machine_option_order(self):
        top = (package.ROOT / "SpeakNSpell.sv").read_text()
        labels = [
            "Grillo",
            "Dictee Magique",
            "Speak n Spell",
            "Speak n Read",
            "Speak n Math",
            "Speak n Spell ES",
            "Spell US 1981",
            "Spell UK 1981",
        ]
        self.assertIn("O[14:12],Machine," + ",".join(labels) + ";", top)
        self.assertEqual(set(prepare_sd.MACHINES.values()), set(labels))

    def test_invalid_panel_path(self):
        launcher = self.root / "test.mgl"
        launcher.write_text(
            "<mistergamedescription><rbf>_Other/SpeakNSpell</rbf>"
            '<file index="1" path="SpeakNRead.bin"/>'
            '<file index="3" path="../outside.pnl"/></mistergamedescription>'
        )
        with self.assertRaisesRegex(ValueError, "Invalid panel name"):
            prepare_sd.read_launchers(self.root)

    def test_bad_archive_does_not_block_other_models(self):
        other = self.root / "_Other"
        other.mkdir()
        (other / "SpeakNSpell.rbf").write_bytes(b"test core")

        def build(directory, model):
            if model == "snread":
                raise ValueError("Invalid image")
            if model == "snspellit":
                return b"test firmware"
            raise pack_rom.MissingChip()

        with patch.object(prepare_sd, "build", build), redirect_stdout(io.StringIO()) as output:
            prepare_sd.prepare(self.root, self.root)
        self.assertIn("Skipped snread", output.getvalue())
        self.assertEqual(list(other.glob("*.mgl")), [other / "Il Grillo Parlante.mgl"])
        games = self.root / "games/SpeakNSpell"
        self.assertEqual((games / "Grillo.bin").read_bytes(), b"test firmware")
        self.assertEqual(
            (games / "Grillo.pnl").read_bytes(), (package.ROOT / "panels/Grillo.pnl").read_bytes()
        )
        self.assertEqual(len(list(games.iterdir())), 2)

    def test_shared_panels(self):
        launchers = prepare_sd.read_launchers(package.ROOT / "releases")
        for model, original in (
            ("snspellub", "snspell"),
            ("snspelluka", "snspell"),
            ("snspellp", "snspellua"),
            ("snmathp", "snmath"),
        ):
            with self.subTest(model=model):
                launcher, panel = launchers[pack_rom.MODELS[model].filename]
                other, shared = launchers[pack_rom.MODELS[original].filename]
                self.assertNotEqual(launcher, other)
                self.assertEqual(panel, shared)

    def test_setup_archive(self):
        rbf = self.root / "test.rbf"
        rbf.write_bytes(b"test core")
        output = self.root / "setup.zip"
        package.package(rbf, output)
        with ZipFile(output) as archive:
            self.assertEqual(archive.read("SD/_Other/SpeakNSpell.rbf"), rbf.read_bytes())
            self.assertEqual(archive.read("LICENSE"), (package.ROOT / "LICENSE").read_bytes())
            for name in ("BSD-3-Clause", "GPL-2.0-or-later", "LGPL-3.0-or-later"):
                path = f"LICENSES/{name}.txt"
                self.assertEqual(archive.read(path), (package.ROOT / path).read_bytes())
            names = archive.namelist()
            self.assertEqual(sum(name.endswith(".mgl") for name in names), 14)
            self.assertEqual(sum(name.endswith(".pnl") for name in names), 8)
            self.assertFalse(any(name.endswith((".bin", ".vsm", ".zip", ".7z")) for name in names))
            archive.extractall(self.root)
        launchers = prepare_sd.read_launchers(self.root / "releases")
        self.assertEqual(len(launchers), len(pack_rom.MODELS))
        for _, panel in launchers.values():
            self.assertEqual(panel.parent, self.root / "panels")

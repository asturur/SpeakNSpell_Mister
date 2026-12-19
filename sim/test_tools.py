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
        spec = pack_rom.MODELS["snspellit"]._replace(
            image_crc=crc32(image),
            program=crc32(program),
            micro=crc32(pla),
            output=crc32(pla),
            speech=(crc32(voice),),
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
            panel = (pack_rom.PANELS / spec.panel).read_bytes()
            self.assertEqual(pack_rom.build(self.root), b"SNS1" + bytes(12) + image + panel)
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
            pack_rom.read_panel(panel)
        pixels = valid[:196] + b"\x80" + valid[197:-4]
        panel.write_bytes(pixels + crc32(pixels).to_bytes(4, "little"))
        with self.assertRaises(ValueError):
            pack_rom.read_panel(panel)

    def test_presets(self):
        names = set()
        raw = self.root / "firmware.bin"
        for model, spec in pack_rom.MODELS.items():
            with self.subTest(model=model):
                self.assertNotIn(spec.filename, names)
                names.add(spec.filename)
                self.assertTrue(spec.filename.endswith(".sns"))
                one_bank = model in ("snspellit", "snspellfr", "snspellub", "snspelluka")
                size = 22912 if one_bank else 39296
                raw.write_bytes(bytes([0xA5]) * size)
                preset = pack_rom.build(self.root, model, firmware=raw)
                self.assertEqual(len(preset), 94808 if one_bank else 111192)
                self.assertEqual(preset[:16], b"SNS1" + bytes([spec.machine]) + bytes(11))
                self.assertEqual(preset[16 : 16 + size], raw.read_bytes())
                self.assertEqual(preset[16 + size :], (pack_rom.PANELS / spec.panel).read_bytes())
        self.assertEqual(len(names), 14)
        self.assertEqual({s.machine for s in pack_rom.MODELS.values()}, set(range(8)))

    def test_custom_panel_and_modified_firmware(self):
        raw = self.root / "modified.bin"
        panel = pack_rom.PANELS / "SpeakJapan.pnl"
        raw.write_bytes(bytes(22912))
        with self.assertRaisesRegex(ValueError, "39296"):
            pack_rom.build(self.root, "snspell", firmware=raw)
        raw.write_bytes(bytes(39296))
        preset = pack_rom.build(self.root, "snspell", firmware=raw, panel=panel)
        self.assertEqual(preset[16 + 39296 :], panel.read_bytes())

    def test_default_machine(self):
        def build(directory, model):
            if model in ("snspell", "snspellit"):
                return model.encode()
            raise pack_rom.MissingChip()

        boot = self.root / "games/SpeakNSpell/boot.rom"
        with patch.object(prepare_sd, "build", build), redirect_stdout(io.StringIO()):
            prepare_sd.prepare(self.root, self.root)
            self.assertEqual(boot.read_bytes(), b"snspellit")
            prepare_sd.prepare(self.root, self.root, "snspell")
            self.assertEqual(boot.read_bytes(), b"snspell")
            prepare_sd.prepare(self.root, self.root)
            self.assertEqual(boot.read_bytes(), b"snspell")
            with self.assertRaisesRegex(ValueError, "snread"):
                prepare_sd.prepare(self.root, self.root, "snread")
            self.assertEqual(boot.read_bytes(), b"snspell")

    def test_bad_archive_does_not_block_other_models(self):
        def build(directory, model):
            if model == "snread":
                raise ValueError("Invalid image")
            if model == "snspellit":
                return b"test firmware"
            raise pack_rom.MissingChip()

        with patch.object(prepare_sd, "build", build), redirect_stdout(io.StringIO()) as output:
            prepare_sd.prepare(self.root, self.root)
        self.assertIn("Skipped snread", output.getvalue())
        games = self.root / "games/SpeakNSpell"
        self.assertEqual({p.name for p in games.iterdir()}, {"Il Grillo Parlante.sns", "boot.rom"})
        self.assertEqual((games / "Il Grillo Parlante.sns").read_bytes(), b"test firmware")
        self.assertEqual((games / "boot.rom").read_bytes(), b"test firmware")

    def test_shared_panels(self):
        for model, original in (
            ("snspellub", "snspell"),
            ("snspelluka", "snspell"),
            ("snspellp", "snspellua"),
            ("snmathp", "snmath"),
        ):
            with self.subTest(model=model):
                self.assertEqual(pack_rom.MODELS[model].panel, pack_rom.MODELS[original].panel)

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
            panels = {"panels/" + spec.panel for spec in pack_rom.MODELS.values()}
            self.assertEqual({n for n in names if n.endswith(".pnl")}, panels)
            self.assertEqual(len(panels), 8)
            private = (".bin", ".vsm", ".sns", ".rom", ".zip", ".7z")
            self.assertFalse(any(name.endswith(private) for name in names))
            self.assertFalse(any(name.startswith("releases/") for name in names))
            archive.extractall(self.root)
        for panel in panels:
            pack_rom.read_panel(self.root / panel)

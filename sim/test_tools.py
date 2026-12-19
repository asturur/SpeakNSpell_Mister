"""Exercise the OSD transfers with synthetic chips and check the release."""

from contextlib import ExitStack
import subprocess
import tempfile
import unittest
from pathlib import Path
from zipfile import ZipFile
from zlib import crc32

from tools import package
from sim.mame_files import PANELS, addons, transfers


class ReleaseTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)

    def compile_loader(self):
        subprocess.run(
            ["iverilog", "-g2012", "-s", "loader_tb", "-o", self.root / "run",
             "rtl/pla_loader.sv", "rtl/mame_loader.sv", "sim/loader_driver.sv", "sim/loader_tb.sv"],
            check=True,
        )

    def test_split_set(self):
        # The Italian set shares two tables with the US parent. The parent's
        # program and microcode must never replace the Italian ones.
        voice = bytes(range(256)) * 64
        program = b"AB" * 2048
        micro = b".i 6\r\n100000 1" + b"~" * 20 + b"1\r\n.e\r\n"
        instr = b"# comment\n1-------- 1" + b"0" * 21 + b"  # odd\n"
        instr += b"-1------- 01" + b"0" * 20 + b"\n.e\n"
        with ZipFile(self.root / "snspellit.zip", "w") as archive:
            archive.writestr("cd62190", voice)
            archive.writestr("cd2702an2l", program)
            archive.writestr("tms0270_common1_micro.pla", micro)
        self.compile_loader()
        (self.root / "incomplete").mkdir()
        transfers(self.root, "snspellit", self.root / "incomplete")
        with ZipFile(self.root / "snspell.zip", "w") as archive:
            archive.writestr("tms0980_common1_instr.pla", instr)
            archive.writestr("tms0270_tmc271h_output.pla", b"------ 0000000000000001")
            archive.writestr("tmc0271h-n2l_fds", bytes(4096))
            archive.writestr("tms0270_common2_micro.pla", b"------ " + b"0" * 22)
        with ZipFile(self.root / "snspellub.zip", "w") as archive:
            archive.writestr("cd2350a", bytes(16384))
        (self.root / "us81").mkdir()
        transfers(self.root, "snspellub", self.root / "us81")
        transfers(self.root, "snspellit", self.root)
        subprocess.run(
            ["vvp", "-N", "run", "+switch", "+machine=0", "+size=22912"],
            cwd=self.root,
            check=True,
        )
        actual = (self.root / "actual").read_bytes()
        self.assertEqual(actual[:0x5000], voice + program)
        self.assertEqual(actual[0x5000:0x5800], b"".join(
            (i & 3).to_bytes(4, "little") for i in range(512)
        ))
        self.assertEqual(actual[0x5800:0x5900], b"".join(
            (0x43FC3 ^ (0x200001 if i == 32 else 0)).to_bytes(4, "little") for i in range(64)
        ))
        self.assertEqual(actual[0x5900:], b"\x00\x80" * 64)

    def test_merged_sets(self):
        # Distinct byte patterns expose accidental cross-loading between
        # variants that share artwork, a program or voice ROMs.
        self.compile_loader()
        paths = addons(3) + addons(4)
        self.assertEqual([Path(p).name for p in addons(3) + addons(4)[:13]],
                         [Path(p).name for p in addons()[:38]])
        parts = {}
        with ExitStack() as stack:
            archives = {
                name: stack.enter_context(ZipFile(self.root / name, "w"))
                for name in ("snspell.zip", "snmath.zip", "snread.zip")
            }
            for i, path in enumerate(paths, 1):
                name, member = path[1:].split("/", 1)
                if member.endswith(".pla"):
                    inputs = 9 if "instr" in member else 6
                    outputs = 16 if "output" in member else 22
                    data = ("-" * inputs + " " + f"{i:0{outputs}b}"[::-1]).encode()
                else:
                    data = bytes([i]) * (4096 if i in (15, 16, 17, 18, 19, 31, 32, 33, 34, 35) else 16384)
                archives[name].writestr(member, data)
                parts[member] = data

        cases = {
            "snspellit": (0, "snspellit/cd62190", "snspellfr/cd2702an2l", None),
            "snspellua": (2, "snspellp/tmc0351nl", "snspellua/tmc0271nl_dbs", "snspellp/tmc0352nl"),
            "snspellp": (2, "snspellp/tmc0351nl", "snspellp/us4189779", "snspellp/tmc0352nl"),
            "snmatha": (4, "snmatha/cd2381", "snmatha/cd2708-n2l", "snmatha/cd2614"),
            "snmathp": (4, "cd2392", "snmathp/us4946391_t2074", "cd2393"),
            "snread": (3, "cd2394a", "cd2705b-n2l", "cd2395a"),
        }
        for model, (machine, voice, program, second) in cases.items():
            with self.subTest(model=model):
                work = self.root / model
                work.mkdir()
                transfers(self.root, model, work, merged=True)
                bank = parts[second] if second else b""
                subprocess.run(
                    ["vvp", "-N", self.root / "run", f"+machine={machine}",
                     f"+size={0x5980 + len(bank)}"],
                    cwd=work, check=True,
                )
                actual = (work / "actual").read_bytes()
                self.assertEqual(actual[:0x4000], parts[voice])
                self.assertEqual(actual[0x4000:0x5000], parts[program])
                self.assertEqual(actual[0x5980:], bank)
                # The Math and Read ZIPs contain their own copies of these PLAs.
                instr = 20 if machine in (0, 2) else 41 if machine == 3 else 39
                self.assertEqual(actual[0x5000:0x5800], instr.to_bytes(4, "little") * 512)

    def test_grillo_key_mask(self):
        # The panel mask replaces the original RTL key outlines.
        pixels = (package.ROOT / "panels/snspellit.pnl").read_bytes()[196:-4]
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
        valid = (package.ROOT / "panels/snspellit.pnl").read_bytes()
        panel.write_bytes(valid[:-1] + bytes([valid[-1] ^ 1]))
        with self.assertRaises(ValueError):
            package.check_panel(panel)
        pixels = valid[:196] + b"\x80" + valid[197:-4]
        panel.write_bytes(pixels + crc32(pixels).to_bytes(4, "little"))
        with self.assertRaises(ValueError):
            package.check_panel(panel)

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
            panels = {f"SD/games/SpeakNSpell/{p.name}" for p in PANELS.glob("*.pnl")}
            self.assertEqual(len(panels), 14)
            self.assertEqual({name for name in names if name.startswith("SD/")},
                             panels | {"SD/_Other/SpeakNSpell.rbf"})
            self.assertTrue(all(name.startswith(("SD/", "LICENSE", "START-HERE")) for name in names))

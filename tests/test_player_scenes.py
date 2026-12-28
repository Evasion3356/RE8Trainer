"""Tests tools/make_player_scenes.py on made-up scenes, and the files in natives/.

    python tests/test_player_scenes.py
"""
import re
import struct
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
import make_player_scenes as swap

START = tuple(range(1, 9))


def pad(data, to):
    return data + bytes(-len(data) % to)


def field(s):
    return struct.pack("<I", len(s) + 1) + swap.text(s)


def scene(player="pl1000", start=START, before=0):
    """A scene like c02_player: one folder and the start position marker."""
    path = f"{swap.PL}{player}/{player}.scn"
    strings = [path, "A/InitPositionMarker.pfb", "B/data.user"]
    at, offsets = 0x40 + 8 + 8 + 16, []
    blob = b""
    for s in strings:
        offsets.append(at + len(blob))
        blob += swap.text(s)
    blob += bytes(before)
    rsz = at + len(blob)
    head = b"SCN\0" + struct.pack("<5I5Q", 2, 1, 1, 1, 1, 0x40, 0x40, 0x48, 0x50, rsz)
    head += struct.pack("<QQIIQ", offsets[0], offsets[1], 7, 0, offsets[2])
    data = pad(head + blob + b"RSZ\0", 4)
    data = pad(data + field(player), 4)
    data += struct.pack("<IHBBB3x", 1, 0, 1, 1, 1)
    data = pad(data + field(path), 4)
    data = pad(data + field(swap.MARKER), 4) + struct.pack("<IHBBf", 1, 0, 1, 1, -1)
    return pad(data, 16) + struct.pack("<8f", *start) + b"end"


def strings_of(data):
    offsets = [struct.unpack_from("<Q", data, o)[0] for o in (0x40, 0x48, 0x58)]
    return [data[o:].decode("utf-16le", "replace").split("\0")[0] for o in offsets]


def pak(files):
    offset, table, body = 16 + 48 * len(files), b"", b""
    for path, data in files.items():
        table += struct.pack("<6Q", swap.path_hash(path), offset + len(body), len(data), len(data), 0, 0)
        body += data
    return struct.pack("<4sBBHII", b"KPKA", 4, 0, 0, len(files), 0) + table + body


class Scenes(unittest.TestCase):
    def test_same_length_changes_only_the_names(self):
        self.assertEqual(swap.set_player(scene(), swap.CHRIS[0]), scene("pl2000"))

    def test_any_length_keeps_everything_else(self):
        for before in (0, 2, 6):
            for target in ["_GE/x.scn", *(t for pair in swap.CHARACTERS.values() for t in pair)]:
                old = scene(before=before)
                new = swap.set_player(old, target)
                self.assertEqual(strings_of(new), [target, *strings_of(old)[1:]])
                self.assertEqual((len(new) - len(old)) % 16, 0)
                rsz = struct.unpack_from("<Q", new, 0x38)[0]
                self.assertEqual(new[rsz:rsz + 4], b"RSZ\0")
                self.assertIn(field(target), new[rsz:])
                self.assertEqual(struct.unpack("<8f", swap.marker(new)[1]), START)
                self.assertTrue(new.endswith(b"end"))

    def test_ending_keeps_its_own_start_position(self):
        there = tuple(range(11, 19))
        built = swap.build("c03_2", {"c02_player": scene(), "c03_2_player": scene(start=there)}, "x.scn")
        self.assertEqual(struct.unpack("<8f", swap.marker(built)[1]), there)

    def test_unknown_files_are_refused(self):
        for bad in (b"nope" + bytes(100), scene().replace(b"RSZ\0", b"????")):
            with self.assertRaises(ValueError):
                swap.set_player(bad, "x.scn")

    def test_later_paks_win(self):
        with tempfile.TemporaryDirectory() as folder:
            game, path = Path(folder), swap.scene_path("c02_player", False)
            (game / "re_chunk_000.pak").write_bytes(pak({path: b"old"}))
            (game / "re_chunk_000.pak.patch_001.pak").write_bytes(pak({path: b"new"}))
            self.assertEqual(swap.read_paks(game, [path]), {path: b"new"})


def grip(name, item, lefty=0):
    return name, item, bytes([len(name)] * 4), "R_Wep", struct.pack("<8f", *START), lefty


class Grips(unittest.TestCase):
    TYPES = b"gripgrip", b"listlist"

    def test_reads_what_it_writes(self):
        grips = [grip("ri1", "ri1"), grip("ri22", "ri22"), grip("ri1_Lefty", "ri1", 1)]
        for n in range(4):
            data = swap.write_grips(grips[:n] if n else grips, self.TYPES)
            self.assertEqual(swap.read_grips(data), (grips[:n] if n else grips, self.TYPES))

    def test_merging_keeps_own_entries(self):
        own, other = [grip("ri1", "own")], [grip("ri1", "other"), grip("ri2", "ri2")]
        merged = swap.merge_grips(*(swap.write_grips(g, self.TYPES) for g in (own, other)))
        self.assertEqual(swap.read_grips(merged)[0], [own[0], other[1]])

    def test_unknown_files_are_refused(self):
        with self.assertRaises(ValueError):
            swap.read_grips(b"nope" + bytes(200))


class Moves(unittest.TestCase):
    def test_only_the_names_change(self):
        for files in swap.ETHANS_MOVES:
            old = b"".join(b"x" + swap.text("a/" + name) for name, _ in files)
            new = b"".join(b"x" + swap.text("a/" + name) for _, name in files)
            self.assertEqual(swap.with_ethans_moves(old, files), new)
            with self.assertRaises(ValueError):
                swap.with_ethans_moves(new, files)


class BulletAnimation(unittest.TestCase):
    def test_replaces_only_the_wrong_number(self):
        new = swap.with_bullet_animation(b"before" + swap.MISSING_BULLET + b"after")
        self.assertEqual(new, b"before" + swap.BULLET + b"after")

    def test_refuses_an_unknown_file(self):
        for data in (b"", swap.BULLET, swap.MISSING_BULLET * 2, swap.MISSING_BULLET + swap.BULLET):
            with self.assertRaises(ValueError):
                swap.with_bullet_animation(data)


class Shipped(unittest.TestCase):
    """The files in git have to match each other and the names the trainer asks for."""

    def test_index_lists_every_scene_inactive(self):
        index = (ROOT / swap.INDEX).read_bytes()
        scenes = {f.name.split(".")[0] for f in (ROOT / "natives").rglob("trainer_*.scn.20")}
        self.assertEqual(index, swap.folder_scene([]) if not scenes else index)
        names = [n.decode("utf-16le") for n in re.findall(rb"(?:t\0r\0a\0i\0n\0e\0r\0_\0)(?:[a-z0-9_]\0)+(?=\0\0)", index)]
        self.assertEqual(set(names), scenes)
        self.assertEqual(struct.unpack_from("<2I", index, 8), (0, len(scenes)))
        self.assertEqual(index, swap.folder_scene([(n, f"{swap.PL}{n}.scn", 0) for n in names]))

    def test_chris_can_hold_ethans_weapons(self):
        data = (ROOT / swap.CHRIS_GRIPS).read_bytes()
        grips, types = swap.read_grips(data)
        self.assertEqual(swap.write_grips(grips, types), data)
        # one of his own, then some of Ethan's
        self.assertLessEqual({"ri3113", "ri3021", "ri3022", "ri3116"}, {g[0] for g in grips})

    def test_chris_uses_ethans_moves(self):
        for path, files in zip(swap.CHARACTERS["chris"], swap.ETHANS_MOVES):
            data = (ROOT / swap.file_path(path)).read_bytes()
            for old, new in files:
                self.assertNotIn(swap.text(old), data)
                self.assertIn(swap.text(new), data)

    def test_mercenaries_chris_can_insert_bullets(self):
        data = (ROOT / swap.MERC_STATES).read_bytes()
        self.assertEqual((data.count(swap.BULLET), data.count(swap.MISSING_BULLET)), (1, 0))

    def test_trainer_asks_for_shipped_scenes(self):
        lua = (ROOT / "reframework/autorun/re8_trainer.lua").read_text(encoding="utf-8")
        table = lua[lua.index("local CHARACTERS"):]
        ids = re.findall(r'\{ "[^"]+", "(\w+)" \}', table[:table.index("\n}")])
        self.assertEqual(ids, list(swap.CHARACTERS))


if __name__ == "__main__":
    unittest.main()

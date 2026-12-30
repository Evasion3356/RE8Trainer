"""Builds the scene files in natives/ that the trainer's "Play as" option uses.

    python tools/make_player_scenes.py [game folder]     needs: pip install zstandard

Only needed after a game update that changes the player scenes; the results are in git.

Each story chapter has a small scene that points to the scene of its player. This writes
a copy of it for every other character, under a new name, and lists the copies in the
game's Blank scene, which the PC version does not use. They are all inactive there, so
nothing changes until the trainer activates one.

Story Chris only knows his own weapons, so he gets two more things:
- A copy of his scene that uses Ethan's animations and states. They have the same
  skeleton, and the game picks animations by weapon. With his own he starts to draw most
  of Ethan's weapons and never finishes, and swings the knife without an attack.
- How to hold each weapon. This replaces a game file, with his own entries kept and the
  missing ones added from the Chris of the Mercenaries.

Mercenaries Chris has a mistake in the game's own file: inserting a bullet into a revolver
plays an animation that does not exist, and he waits forever for it to end. This replaces
that file with the right number in it.

The flash of a flashbang crashed the game for these characters. An exact copy under another
name, which the trainer loads beforehand, does not.
"""
import os
import re
import struct
import sys
import zlib
from pathlib import Path

DEFAULT = r"E:\SteamLibrary\steamapps\common\Resident Evil Village BIOHAZARD VILLAGE"
PL = "Character/Ch/Prefab/Pl/"
MERCENARIES = "_GE/GameFlow/Mercenaries/Player/"
ROOT = Path(__file__).resolve().parent.parent
INDEX = "natives/stm/gameflow/blank.scn.20"
FOLDER_TYPE = bytes.fromhex("ccd9a2ae92035ac3")  # via.Folder
MARKER = "InitPositionMarker"
CHRIS_GRIPS = "natives/stm/character/ch/prefab/pl/pl2000/userdata/const/pl2000constuserdata.user.2"
ALL_GRIPS = "natives/stm/_ge/character/ch/prefab/pl/pl2001/userdata/const/pl2001playerconstuserdata.user.2"
MERC_STATES = "natives/stm/_ge/character/ch/animation/ch01_2001/fsm/ch01_2001weapon.motfsm2.42"
FLASH = "natives/stm/vfx/editor/efd_resouceitem/efd_ri_common/efd_explosion/efd_0005_explosion_flash_00.efx.2621998"
FLASH_COPY = "natives/stm/vfx/editor/trainer/trainer_flash.efx.2621998"
# The animation of the state GunReloadRevolverLoop: action ID, two zeros, animation, speed.
# Ethan's file has the same action with the second number.
BULLET_ACTION = struct.Struct("<4If")
MISSING_BULLET, BULLET = (BULLET_ACTION.pack(0x466E6E3C, 0, 0, n, 1.0) for n in (0x9CE, 0x9D0))

# name -> (scene in first person, scene in third person). The Mercenaries characters
# other than Ethan only exist in first person.
CHARACTERS = {
    "chris": (PL + "chris_story.scn", PL + "chris_story_tps.scn"),
    "mercchris": (MERCENARIES + "MercenariesPl2000.scn",) * 2,
    "heisenberg": (MERCENARIES + "MercenariesPl4000.scn",) * 2,
    "dimitrescu": (MERCENARIES + "MercenariesPl6000.scn",) * 2,
}
# chapter -> (scene to replace, scene to build it from). Ethan is built into c03_2
# itself, so that one is made from the village's scene with its own start position.
CHAPTERS = {
    "c01": ("c01_player", "c01_player"),
    "c02": ("c02_player", "c02_player"),
    "c03_1": ("c03_1_player", "c03_1_player"),
    "c03_2": ("c03_2_player", "c02_player"),
}
CHRIS = (PL + "pl2000/pl2000.scn", "_GE/" + PL + "pl2000/pl2000.scn")
ETHANS_MOVES = (  # (Chris's file, Ethan's) for first and third person
    [("ch01_2000Base.motfsm2", "ch01_0000Base.motfsm2"),
     ("ch01_2000Weapon.motfsm2", "ch01_0000Weapon.motfsm2"),
     ("ch01_2000Bank.motbank", "ch01_0000Bank.motbank")],
    [("ch01_2000Body.motfsm2", "ch01_1000Body.motfsm2"),
     ("ch01_2000UpperBody.motfsm2", "ch01_1000UpperBody.motfsm2"),
     ("ch01_2000Weapon.motfsm2", "ch01_0000Weapon.motfsm2"),
     ("ch01_2100Bank.motbank", "ch01_1000Bank.motbank")],
)
u = struct.unpack_from


def murmur3(data, h=0xFFFFFFFF):
    mask, whole = 0xFFFFFFFF, len(data) // 4 * 4

    def mix(k):
        k = k * 0xCC9E2D51 & mask
        return ((k << 15 | k >> 17) & mask) * 0x1B873593 & mask

    for (k,) in struct.iter_unpack("<I", data[:whole]):
        h ^= mix(k)
        h = ((h << 13 | h >> 19) & mask) * 5 + 0xE6546B64 & mask
    if data[whole:]:
        h ^= mix(int.from_bytes(data[whole:], "little"))
    h ^= len(data)
    h = (h ^ h >> 16) * 0x85EBCA6B & mask
    h = (h ^ h >> 13) * 0xC2B2AE35 & mask
    return h ^ h >> 16


def path_hash(path):
    return murmur3(path.lower().encode("utf-16le")) | murmur3(path.upper().encode("utf-16le")) << 32


def read_paks(game, paths):
    """-> {path: bytes}. Later patches replace earlier ones."""
    wanted, found = {path_hash(p): p for p in paths}, {}
    paks = [game / "re_chunk_000.pak", *sorted(game.glob("re_chunk_000.pak.patch_*.pak"))]
    for pak in paks:
        with open(pak, "rb") as f:
            magic, major, _, features, count, _ = struct.unpack("<4sBBHII", f.read(16))
            if magic != b"KPKA" or major != 4 or features:
                sys.exit(f"{pak.name} has a format this script does not know. Did a game update change it?")
            for key, offset, packed, size, flags, _ in struct.iter_unpack("<6Q", f.read(48 * count)):
                if key in wanted:
                    f.seek(offset)
                    found[wanted[key]] = unpack(f.read(packed), flags & 15, size)
    if missing := set(paths) - set(found):
        sys.exit("Not found in the game's files: " + ", ".join(sorted(missing)))
    return found


def unpack(data, method, size):
    if method == 1:
        return zlib.decompress(data, -15)
    if method == 2:
        try:
            import zstandard
        except ImportError:
            sys.exit("Needs: pip install zstandard")
        return zstandard.ZstdDecompressor().decompress(data, max_output_size=size)
    return data


def text(s):
    return (s + "\0").encode("utf-16le")


def align(n, to):
    return -n % to


def set_player(scene, target):
    """Points the scene's player folder at another scene file."""
    if scene[:4] != b"SCN\0":
        raise ValueError("not a scene file")
    infos, resources, folders, prefabs, userdatas = u("<5I", scene, 4)
    resource_at, prefab_at, userdata_at, rsz = u("<4Q", scene, 0x20)
    if scene[rsz:rsz + 4] != b"RSZ\0":
        raise ValueError("unexpected scene layout")

    # The resource table is a list of string offsets, followed by the strings.
    strings = []
    for i in range(resources):
        o = u("<I", scene, resource_at + 8 * i)[0]
        s = scene[o:].decode("utf-16le", "replace").split("\0")[0]
        if re.search(r"/pl\d000\.scn$", s, re.I):
            strings.append((o, s))
    if len(strings) != 1:
        raise ValueError(f"expected one player scene, found {len(strings)}")
    at, source = strings[0]
    cut = at + len(text(source))
    first_string = min([u("<I", scene, resource_at + 8 * i)[0] for i in range(resources)])

    # Folder record: name, tag, three flags, path. Strings are a length and UTF-16 text,
    # aligned to 4. Data after it can need 16 byte alignment, which counts from the start of
    # the file, so everything has to move by multiples of 16. The name takes up the slack.
    path = struct.pack("<I", len(source) + 1) + text(source)
    path_at = scene.find(path, rsz)
    name = Path(source).stem
    name_field = struct.pack("<I", len(name) + 1) + text(name)
    name_at = scene.rfind(name_field, rsz, path_at)
    if path_at < 0 or name_at < 0 or scene.count(path, rsz) != 1:
        raise ValueError("player folder not found")
    name_end = name_at + len(name_field)
    between = scene[name_end + align(name_end, 4):path_at]
    if len(between) != 12:
        raise ValueError("unexpected player folder layout")
    path_end = path_at + len(path)
    path_end += align(path_end, 4)

    new_name = Path(target).stem
    while True:
        record = b""
        for part in (struct.pack("<I", len(new_name) + 1) + text(new_name), between,
                     struct.pack("<I", len(target) + 1) + text(target)):
            record += part + bytes(align(len(part), 4))
        if (len(record) - (path_end - name_at)) % 16 == 0:
            break
        new_name += "_"
    data = scene[rsz:name_at] + record + scene[path_end:]

    # Everything behind the changed string moves.
    grown = len(text(target)) - len(text(source))
    head = bytearray(scene[:first_string])
    tables = [(resource_at, resources, 8, 0), (prefab_at, prefabs, 8, 0), (userdata_at, userdatas, 16, 8)]
    for table, count, size, field in tables:
        for i in range(count):
            o = table + size * i + field
            value = u("<I", head, o)[0]
            if value > at:
                struct.pack_into("<I", head, o, value + grown)
    body = scene[first_string:at] + text(target) + scene[cut:rsz] + bytes(align(grown, 16))
    struct.pack_into("<Q", head, 0x38, len(head) + len(body))
    return bytes(head) + body + data


def marker(scene):
    """-> (offset, position and rotation) of where the player starts without a checkpoint."""
    field = struct.pack("<I", len(MARKER) + 1) + text(MARKER)
    if scene.count(field) != 1:
        raise ValueError("start position not found")
    o = scene.find(field) + len(field)
    o += align(o, 4) + 12  # tag, flags, time scale
    o += align(o, 16)
    return o, scene[o:o + 32]


def build(chapter, scenes, target):
    """scenes: name -> bytes, for the names CHAPTERS lists."""
    replaced, source = CHAPTERS[chapter]
    scene = set_player(scenes[source], target)
    if replaced != source:
        o, _ = marker(scene)
        scene = scene[:o] + marker(scenes[replaced])[1] + scene[o + 32:]
    return scene


def scene_path(name, third_person):
    return f"natives/stm/{'_ge/' if third_person else ''}{PL.lower()}{name}.scn.20"


def folder_scene(folders):
    """-> a scene with only folders. folders: [(name, scene path, active)]"""
    listed = [path for _, path, active in folders if active]  # only these load with the scene
    n = len(folders)
    infos = b"".join(struct.pack("<2i", i, -1) for i in range(n))
    infos += bytes(align(len(infos), 16))
    resources = 0x40 + len(infos)
    strings = resources + 8 * len(listed)
    strings += align(strings, 16)
    table, blob = b"", b""
    for path in listed:
        table += struct.pack("<Q", strings + len(blob))
        blob += text(path)
    rsz = strings + len(blob)
    data = b"SCN\0" + struct.pack("<5I5Q", 0, len(listed), n, 0, 0, 0x40, resources, strings, strings, rsz)
    data += infos + table + bytes(strings - resources - len(table)) + blob
    types = 0x30 + 4 * n
    start = types + 8 * (n + 1)
    start += align(rsz + start, 16)
    data += b"RSZ\0" + struct.pack("<5I3Q", 16, n, n + 1, 0, 0, types, start, start)
    data += struct.pack(f"<{n}I", *range(1, n + 1)) + bytes(8) + FOLDER_TYPE * n
    data += bytes(rsz + start - len(data))
    for name, path, active in folders:
        for part in (struct.pack("<I", len(name) + 1) + text(name),
                     struct.pack("<IH3B", 1, 0, 1, 1, active),
                     struct.pack("<I", len(path) + 1) + text(path)):
            data += bytes(align(len(data), 4)) + part
    return data


def read_grips(data):
    """app.ConstUserData -> ([(name, item, item hash, joint, position and angle, lefty)], types)"""
    rsz = 0x30
    magic, version, objects, count, _, _, types, start, _ = u("<4s5I3Q", data, rsz)
    if data[:4] != b"USR\0" or (magic, version, objects) != (b"RSZ\0", 16, 1):
        raise ValueError("Unknown weapon list format")
    o, grips = rsz + start, []

    def string():
        nonlocal o
        o += align(o, 4)
        end = o + 4 + u("<I", data, o)[0] * 2
        value, o = data[o + 4:end - 2].decode("utf-16le"), end
        return value

    for _ in range(count - 2):  # without the empty first one and the list itself
        name, item = string(), string()
        o += align(o, 4)
        item_hash = data[o:o + 4]
        o += 4
        joint = string()
        o += align(o, 16)
        grips.append((name, item, item_hash, joint, data[o:o + 32], data[o + 32]))
        o += 33
    first = rsz + types + 8
    return grips, (data[first:first + 8], data[first + 8 * (count - 2):first + 8 * (count - 1)])


def write_grips(grips, types):
    n = len(grips)
    start = 0x34 + 8 * (n + 2)
    start += align(start, 16)
    data = b"USR\0" + bytes(12) + struct.pack("<4Q", 0x30, 0x30, 0x30, 0)
    data += b"RSZ\0" + struct.pack("<5I3Q", 16, 1, n + 2, 0, 0, 0x34, start, start)
    data += struct.pack("<I", n + 1) + bytes(8) + types[0] * n + types[1]
    data += bytes(align(len(data), 16))
    for name, item, item_hash, joint, place, lefty in grips:
        for part in (struct.pack("<I", len(name) + 1) + text(name),
                     struct.pack("<I", len(item) + 1) + text(item),
                     item_hash,
                     struct.pack("<I", len(joint) + 1) + text(joint)):
            data += bytes(align(len(data), 4)) + part
        data += bytes(align(len(data), 16)) + place + bytes([lefty])
    data += bytes(align(len(data), 4))
    return data + struct.pack(f"<{n + 1}I", n, *range(1, n + 1))


def merge_grips(own, other):
    grips, types = read_grips(own)
    names = {g[0] for g in grips}
    return write_grips(grips + [g for g in read_grips(other)[0] if g[0] not in names], types)


def file_path(path):
    return f"natives/stm/{path.lower()}.20"


def with_ethans_moves(scene, files):
    """Same length names, so nothing else in the scene has to change."""
    for old, new in files:
        old, new = text("/" + old), text("/" + new)
        if len(old) != len(new) or old not in scene or new in scene:
            raise ValueError("Unexpected animation files in Chris's scene")
        scene = scene.replace(old, new)
    return scene


def with_bullet_animation(states):
    if states.count(MISSING_BULLET) != 1 or BULLET in states:
        raise ValueError("Unexpected revolver reload in Mercenaries Chris's states")
    return states.replace(MISSING_BULLET, BULLET)


def make(scenes):
    """scenes: path -> bytes. -> {path: bytes} of the files to ship."""
    output = {CHRIS_GRIPS: merge_grips(scenes[CHRIS_GRIPS], scenes[ALL_GRIPS]),
              MERC_STATES: with_bullet_animation(scenes[MERC_STATES]),
              FLASH_COPY: scenes[FLASH]}
    folders = []
    for source, target, files in zip(CHRIS, CHARACTERS["chris"], ETHANS_MOVES):
        output[file_path(target)] = with_ethans_moves(scenes[file_path(source)], files)
    for third_person in (False, True):
        inputs = {n: scenes[scene_path(n, third_person)] for pair in CHAPTERS.values() for n in pair}
        for character, targets in CHARACTERS.items():
            for chapter in CHAPTERS:
                if (character, chapter) == ("chris", "c03_1"):
                    continue  # that is what the game loads itself
                name = f"trainer_{character}_{chapter}{'_tps' if third_person else ''}"
                output[scene_path(name, False)] = build(chapter, inputs, targets[third_person])
                folders.append((name, PL + name + ".scn", 0))
    output[INDEX] = folder_scene(folders)
    return output


def main():
    game = Path(sys.argv[1] if len(sys.argv) > 1 else os.environ.get("RE8_DIR", DEFAULT))
    names = {n for pair in CHAPTERS.values() for n in pair}
    files = make(read_paks(game, [scene_path(n, tp) for n in names for tp in (False, True)]
                           + [CHRIS_GRIPS, ALL_GRIPS, MERC_STATES, FLASH, *map(file_path, CHRIS)]))
    for path, data in files.items():
        (ROOT / path).parent.mkdir(parents=True, exist_ok=True)
        (ROOT / path).write_bytes(data)
    print(f"Wrote {len(files)} files, {sum(map(len, files.values())) // 1024} KB")


if __name__ == "__main__":
    main()

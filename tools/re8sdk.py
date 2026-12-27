"""Reads RE Engine type information and code straight from re8.exe, without running it.

    python tools/re8sdk.py dump  <re8.exe> [out.txt]       every type, field and method
    python tools/re8sdk.py dis   <re8.exe> <Type::method>  disassemble a method
    python tools/re8sdk.py calls <re8.exe> <Type::method>  who calls a method directly

"dis" and "calls" need: pip install capstone numpy. They cache method addresses in
build/, keyed by the exe's size and date.

Supports type database (TDB) version 69, which RE8 uses. Struct layouts come from
REFramework's shared/sdk/RETypeDB.hpp and RETypeDefinition.hpp. Notes:
- Field offsets are relative to the end of the object header. For normal objects add
  0x10 to get the offset seen in disassembly.
- Small getters are often merged or inlined, so "calls" can miss or mislabel them.
"""
import bisect
import mmap
import pickle
import struct
import sys
from pathlib import Path

BUILD = Path(__file__).resolve().parent.parent / "build"
TYPE_MASK = (1 << 18) - 1
unpack = struct.unpack_from


class Exe:
    def __init__(self, path):
        self.path = Path(path)
        with open(path, "rb") as f:
            self.m = mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ)
        self._sections()
        self._tdb()
        self._names = {}

    def _sections(self):
        m = self.m
        pe = unpack("<I", m, 0x3C)[0]
        count, opt = unpack("<H", m, pe + 6)[0], unpack("<H", m, pe + 20)[0]
        self.base = unpack("<Q", m, pe + 24 + 24)[0]
        self.sections = {}  # name -> (address, size, file offset)
        for i in range(count):
            o = pe + 24 + opt + 40 * i
            _, rva, size, raw = unpack("<4I", m, o + 8)
            self.sections[m[o:o + 8].rstrip(b"\0").decode()] = (self.base + rva, size, raw)

    def offset(self, address):
        for start, size, raw in self.sections.values():
            if start <= address < start + size:
                return raw + address - start
        return None

    def _tdb(self):
        self.tdb = self.m.find(b"TDB\0" + struct.pack("<I", 69))
        if self.tdb < 0:
            sys.exit("No version 69 type database found. Did a game update change it?")
        self.num_types, self.num_methods, self.num_fields = unpack("<3I", self.m, self.tdb + 12)
        names = ("modules types types_impl methods methods_impl fields fields_impl props props_impl "
                 "events params attributes init_data attributes2 strings bytes interned").split()
        self.at = {n: self.tdb + v for n, v in zip(names, unpack("<17Q", self.m, self.tdb + 0x58))}

    def string(self, offset):
        o = self.at["strings"] + offset
        return self.m[o:self.m.find(b"\0", o)].decode("utf-8", "replace")

    def type(self, i):
        """-> dict of the parts of a type definition we need."""
        o = self.at["types"] + i * 80
        a, b = unpack("<QQ", self.m, o)
        first_method, first_field = unpack("<2I", self.m, o + 40)
        impl = unpack("<4iBBHi", self.m, self.at["types_impl"] + ((b >> 36) & TYPE_MASK) * 48)
        return dict(parent=(a >> 18) & TYPE_MASK, declaring=(a >> 36) & TYPE_MASK, name=impl[0],
                    namespace=impl[1], first_method=first_method, num_methods=impl[6],
                    first_field=first_field, num_fields=max(0, impl[7]))

    def type_name(self, i):
        if i not in self._names:
            if i >= self.num_types:
                return f"?{i}"
            t = self.type(i)
            if t["declaring"] and t["declaring"] != i:
                prefix = self.type_name(t["declaring"])
            else:
                prefix = self.string(t["namespace"])
            self._names[i] = (prefix + "." if prefix else "") + self.string(t["name"])
        return self._names[i]

    def _method(self, i):
        a = unpack("<Q", self.m, self.at["methods"] + i * 16)[0]
        flags, _, name = unpack("<HHI", self.m, self.at["methods_impl"] + ((a >> 18) & 0xFFFFF) * 12 + 4)
        return flags, self.string(name), self.at["bytes"] + (a >> 38)

    def method_name(self, i):
        return self._method(i)[1]

    def _param(self, i):
        name, type_ = unpack("<II", self.m, self.at["params"] + i * 12 + 4)
        # The top two bits mark ref and out parameters: the method wants the address of a variable.
        return ("ref " if name >> 30 else "") + self.type_name(type_ & TYPE_MASK), self.string(name & 0x3FFFFFFF)

    def describe_method(self, i):
        flags, name, sig = self._method(i)
        count, _, returns = unpack("<HHI", self.m, sig)
        params = [" ".join(self._param(p)) for p in unpack(f"<{count}I", self.m, sig + 8)]
        kind = ("static " if flags & 0x10 else "") + ("virtual " if flags & 0x40 else "")
        return f"  M {kind}{self._param(returns)[0]} {name}({', '.join(params)})"

    CONSTANTS = {"System.Single": "<f", "System.Double": "<d", "System.UInt32": "<I", "System.Int64": "<q",
                 "System.UInt64": "<Q", "System.Int16": "<h", "System.UInt16": "<H", "System.Byte": "<B",
                 "System.SByte": "<b", "System.Boolean": "<?"}

    def describe_field(self, i):
        a = unpack("<Q", self.m, self.at["fields"] + i * 8)[0]
        _, flags, x, y = unpack("<HHII", self.m, self.at["fields_impl"] + ((a >> 18) & 0xFFFFF) * 12)
        type_ = self.type_name(x & TYPE_MASK)
        text = f"  F {'static ' if flags & 0x10 else ''}{type_} {self.string(y & 0x3FFFFFFF)} +{a >> 38:x}"
        constant = (x >> 18) | ((y >> 30) << 14)
        if flags & 0x40 and constant:
            v = unpack("<i", self.m, self.at["init_data"] + 4 * constant)[0]
            if v >= 0:
                text += f" = {unpack(self.CONSTANTS.get(type_, '<i'), self.m, self.at['bytes'] + v)[0]}"
        return text

    def dump(self, out):
        for i in range(1, self.num_types):
            t = self.type(i)
            out.write(f"\nT {self.type_name(i)} : {self.type_name(t['parent'])}\n")
            for f in range(t["first_field"], t["first_field"] + t["num_fields"]):
                out.write(self.describe_field(f) + "\n")
            for f in range(t["first_method"], t["first_method"] + t["num_methods"]):
                out.write(self.describe_method(f) + "\n")

    def symbols(self):
        """-> {address: [names]}, {name: [addresses]}

        Each type has a 0x38 byte record: u32 type id at +0, u32 method count at +0xC
        and a pointer to its table of method addresses at +0x18. They are spread over
        several arrays, so look for anything in the data sections with that shape.
        """
        import numpy as np
        stat = self.path.stat()
        cache = BUILD / f"symbols-{stat.st_size}-{int(stat.st_mtime)}.pickle"
        if cache.exists():
            return pickle.loads(cache.read_bytes())
        counts = np.array([self.type(i)["num_methods"] for i in range(self.num_types)], dtype=np.int64)
        text, text_size, _ = self.sections[".text"]
        by_address, by_name = {}, {}
        for section in (".rdata", ".data"):
            _, size, raw = self.sections[section]
            q = np.frombuffer(self.m, dtype="<u8", count=size // 8, offset=raw)
            types = (q[:-3] & 0xFFFFFFFF).astype(np.int64)
            methods = (q[1:-2] >> np.uint64(32)).astype(np.int64)
            hits = np.nonzero((types > 0) & (types < self.num_types) & (methods > 0))[0]
            hits = hits[counts[types[hits]] == methods[hits]]
            for k in hits:
                type_, count = int(types[k]), int(methods[k])
                table = self.offset(int(q[k + 3]))
                if table is None or table % 8 or table + 8 * count > len(self.m):
                    continue
                addresses = unpack(f"<{count}Q", self.m, table)
                if not any(addresses) or any(a and not text <= a < text + text_size for a in addresses):
                    continue
                first = self.type(type_)["first_method"]
                for i, a in enumerate(addresses):
                    if a:
                        name = f"{self.type_name(type_)}::{self.method_name(first + i)}"
                        by_address.setdefault(a, []).append(name)
                        if a not in by_name.setdefault(name, []):
                            by_name[name].append(a)
        BUILD.mkdir(exist_ok=True)
        cache.write_bytes(pickle.dumps((by_address, by_name)))
        return by_address, by_name

    def disassemble(self, name):
        from capstone import CS_ARCH_X86, CS_MODE_64, Cs
        by_address, by_name = self.symbols()
        for start in by_name.get(name) or sys.exit(f"No address known for {name}"):
            print(f"\n== {name} {start:#x}")
            o, furthest = self.offset(start), start
            for x in Cs(CS_ARCH_X86, CS_MODE_64).disasm(self.m[o:o + 0x8000], start):
                target = int(x.op_str, 16) if x.op_str.startswith("0x") else None
                label = f"  ; {by_address[target][0]}" if target in by_address else ""
                print(f"{x.address:x}  {x.mnemonic} {x.op_str}{label}")
                if x.mnemonic[0] == "j" and target and start < target < start + 0x8000 and not label:
                    furthest = max(furthest, target)
                if x.mnemonic == "int3" or (x.mnemonic in ("ret", "jmp") and x.address >= furthest):
                    break

    def callers(self, name):
        import numpy as np
        by_address, by_name = self.symbols()
        targets = by_name.get(name) or sys.exit(f"No address known for {name}")
        text, size, raw = self.sections[".text"]
        code = np.frombuffer(self.m, dtype=np.uint8, count=size, offset=raw)
        at = np.nonzero((code[:-5] == 0xE8) | (code[:-5] == 0xE9))[0]
        rel = sum(code[at + 1 + i].astype(np.int64) << (8 * i) for i in range(4))
        rel = np.where(rel >= 2 ** 31, rel - 2 ** 32, rel)
        starts = sorted(by_address)
        for target in targets:
            print(f"{name} {target:#x}")
            found = {by_address[starts[bisect.bisect_right(starts, int(text + s)) - 1]][0]
                     for s in at[text + at + 5 + rel == target]}
            for caller in sorted(found):
                print("   ", caller)


def main():
    if len(sys.argv) < 3 or sys.argv[1] not in ("dump", "dis", "calls"):
        sys.exit(__doc__)
    command, exe = sys.argv[1], Exe(sys.argv[2])
    if command == "dump":
        out = Path(sys.argv[3]) if len(sys.argv) > 3 else BUILD / "sdk.txt"
        out.parent.mkdir(parents=True, exist_ok=True)
        with open(out, "w", encoding="utf-8", newline="\n") as f:
            exe.dump(f)
        print(f"Wrote {out}")
    else:
        for name in sys.argv[3:]:
            (exe.disassemble if command == "dis" else exe.callers)(name)


if __name__ == "__main__":
    main()

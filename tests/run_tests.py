"""Runs the trainer against a mock engine on Lua 5.4, the version REFramework embeds.

    pip install lupa
    python tests/run_tests.py [--sdk build/sdk.txt [--exe <re8.exe>]]

--sdk also checks that every game method the script calls by name exists in a dump
made by tools/re8sdk.py. --exe also checks that the game really calls every hooked method:
the compiler may have built it into its callers, and then the hook never runs. And that no other
method shares its code: identical methods are merged, and then the hook runs for all of them.
Do both after a game update.
"""
import argparse
import contextlib
import io
import re
import sys
from pathlib import Path

from lupa import lua54

ROOT = Path(__file__).resolve().parent.parent
SCRIPT = ROOT / "reframework" / "autorun" / "re8_trainer.lua"

parser = argparse.ArgumentParser()
parser.add_argument("--sdk", type=Path)
parser.add_argument("--exe", type=Path)
args = parser.parse_args()
failed = False

lua = lua54.LuaRuntime()
lua.globals().SCRIPT = SCRIPT.as_posix()
try:
    lua.execute((ROOT / "tests" / "test_trainer.lua").read_text(encoding="utf-8"))
except Exception as e:
    print("FAIL", e)
    failed = True

if args.sdk:
    types = set(re.findall(r"^T (\S+) ", args.sdk.read_text(encoding="utf-8"), re.M))
    named = set(re.findall(r'"((?:app|via)\.[A-Za-z0-9_.`]+)"', SCRIPT.read_text(encoding="utf-8")))
    # Resource types are not in the dump, only their holders are.
    resources = set(re.findall(r'create_resource\("([\w.]+)"', SCRIPT.read_text(encoding="utf-8")))
    named = {name + "Holder" if name in resources else name for name in named}
    unknown = sorted(named - types)
    print(f"{len(named)} game types named, missing from the dump: {unknown or 'none'}")
    failed = failed or bool(unknown)

    methods = re.findall(r"^  M .*?([\w.<>|]+)\((.*)\)$", args.sdk.read_text(encoding="utf-8"), re.M)
    known = {name for name, _ in methods}
    source = SCRIPT.read_text(encoding="utf-8")
    source = re.sub(r'"\s*\.\.\s*"', "", source)  # names split over several strings
    used = set(re.findall(r'(?:call\(|try_call\([^"\n]*?)"(\w+)', source))
    missing = sorted(used - known)
    print(f"{len(used)} game methods used, missing from the dump: {missing or 'none'}")
    failed |= bool(missing)

    # Lua cannot pass a variable by reference. Passing the object instead corrupts the engine.
    by_ref, by_value = set(), set()
    for name, params in methods:
        (by_ref if re.search(r"(^|, )ref ", params) else by_value).add(name)
        types = ", ".join(p.rsplit(" ", 1)[0].removeprefix("ref ") for p in params.split(", ")) if params else ""
        (by_ref if re.search(r"(^|, )ref ", params) else by_value).add(f"{name}({types})")
    called = set(re.findall(r'(?:call|get_method)\("([^"]+)"', source))
    unsafe = sorted(n for n in called if n in by_ref and n not in by_value)
    print(f"calls with ref parameters: {unsafe or 'none'}")
    failed |= bool(unsafe)

if args.sdk and args.exe:
    sys.path.insert(0, str(ROOT / "tools"))
    from re8sdk import Exe

    exe, unused = Exe(args.exe), []
    virtual, type_name = set(), None
    for line in args.sdk.read_text(encoding="utf-8").splitlines():
        if line.startswith("T "):
            type_name = line.split()[1]
        elif line.startswith("  M virtual "):
            virtual.add(f"{type_name}::{re.search(r'([^ ]+)[(]', line)[1]}")
    hooked = {f"{t}::{m}" for t, m in re.findall(r'\bhook\("(app[^"]*[^".])", "(\w+)', source)}
    for name in sorted(hooked - virtual):  # virtual methods are called through a table
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            exe.callers(name)
        if not re.search(r"^ {4}", out.getvalue(), re.M):
            unused.append(name)
    print(f"{len(hooked)} methods hooked by name, never called: {unused or 'none'}")
    failed |= bool(unused)

    at_address, addresses = exe.symbols()
    shared = {n: len(at_address[a]) for n in sorted(hooked) for a in addresses.get(n, ()) if len(at_address[a]) > 1}
    print(f"hooked methods that share their code with others: {shared or 'none'}")
    failed |= bool(shared)

print("FAILED" if failed else "All tests passed")
sys.exit(failed)

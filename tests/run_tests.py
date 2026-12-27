"""Runs the trainer against a mock engine on Lua 5.4, the version REFramework embeds.

    pip install lupa
    python tests/run_tests.py [--sdk build/sdk.txt]

--sdk also checks that every game method the script calls by name exists in a dump
made by tools/re8sdk.py. Do that after a game update.
"""
import argparse
import re
import sys
from pathlib import Path

from lupa import lua54

ROOT = Path(__file__).resolve().parent.parent
SCRIPT = ROOT / "reframework" / "autorun" / "re8_trainer.lua"

parser = argparse.ArgumentParser()
parser.add_argument("--sdk", type=Path)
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

print("FAILED" if failed else "All tests passed")
sys.exit(failed)

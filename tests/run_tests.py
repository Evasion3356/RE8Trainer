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
    known = set(re.findall(r"^  M .*?([\w.<>|]+)\(", args.sdk.read_text(encoding="utf-8"), re.M))
    source = SCRIPT.read_text(encoding="utf-8")
    used = set(re.findall(r'(?:call\(|try_call\([^"\n]*?)"(\w+)', source))
    missing = sorted(used - known)
    print(f"{len(used)} game methods used, missing from the dump: {missing or 'none'}")
    failed |= bool(missing)

print("FAILED" if failed else "All tests passed")
sys.exit(failed)

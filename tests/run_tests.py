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
parser.add_argument("--unseen", action="store_true", help="list translations that the tests never show")
args = parser.parse_args()
failed = False

lua = lua54.LuaRuntime()
lua.globals().SCRIPT = SCRIPT.as_posix()
try:
    lua.execute((ROOT / "tests" / "test_trainer.lua").read_text(encoding="utf-8"))
except Exception as e:
    print("FAIL", e)
    failed = True

# Translations: every text that was shown has one, and none is left of a text that is gone.
source = re.sub(r'"\s*\.\.\s*"', "", SCRIPT.read_text(encoding="utf-8"))
literals = {s.partition("##")[0] for s in re.findall(r'"((?:[^"\\\n]|\\.)*)"', source)}
shown = {s for s in lua.globals().SEEN or () if s in literals and re.search("[A-Za-z]{2}", s)} - {"XL", "XXL", "%.2fx", "Numpad ."}
languages = re.findall(r'\{ "(\w+)", "([^"]+)"[^}]* \}', re.search(r"LIST = \{(.*?)\n    OF_GAME", source, re.S)[1])[1:]
shown -= {name for _, name in languages}  # "Arabic" is in ar.lua: the font for the other languages cannot show it
without_percent = lambda s: re.sub(r"(?<=\d)\s?%(?![sdf])", "", s)  # "30%"
placeholders = lambda s: re.findall(r"%[-+ 0#]*[\d.]*[a-zA-Z]", without_percent(s))
# The font in REFramework has all characters of these encodings, except for JIS level 2 kanji.
in_font = lambda s: all(any(c.encode(e, "ignore") for e in ("gb2312", "big5", "cp1252", "cp1250", "cp1251", "euc_kr", "euc_jp")) for c in s)
# Arabic and Thai have their own fonts, made for these. What lang.visual does to them is checked in test_trainer.lua.
in_arabic_font = lambda s: all(c < "\u017f" or "\u0621" <= c <= "\u065f" or c in "،؛؟" for c in s)
in_thai_font = lambda s: all(c < "\u017f" or "\u0e01" <= c <= "\u0e5b" or c in "\u200b–—‘’“”…" for c in s)
font_of = {"ar": in_arabic_font, "th": in_thai_font}
files = {path.stem for path in (SCRIPT.with_suffix("") / "lang").glob("*.lua")}
if files != {code for code, _ in languages} - {"en"}:
    print("languages in the menu and files differ:", sorted(files ^ {code for code, _ in languages} - {"en"}))
    failed = True
for code in sorted(files):
    table = lua.execute((SCRIPT.with_suffix("") / "lang" / f"{code}.lua").read_text(encoding="utf-8"))
    texts = dict(table.items())
    problems = {
        "missing": sorted(shown - set(texts)),
        "not in the script": sorted(set(texts) - literals),
        "different placeholders": [s for s, t in texts.items() if s != " percent" and placeholders(s) != placeholders(t)],
        "stray %": [s for s, t in texts.items() if "%" in re.sub(r"%[-+ 0#]*[\d.]*[a-zA-Z]", "", without_percent(t))],
        "characters without a glyph": [t for t in texts.values() if not font_of.get(code, in_font)(t)],
    }
    problems = {k: v for k, v in problems.items() if v}
    if args.unseen:
        print("never shown in the tests:", sorted(set(texts) - shown))
    print(f"{code}: {len(texts)} texts, {len(shown)} seen in the tests, problems: {problems or 'none'}")
    failed |= bool(problems)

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

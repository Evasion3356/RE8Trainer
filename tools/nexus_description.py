"""Puts nexus_description.bbcode on the mod's Nexus page.

The key comes from NEXUS_API_KEY, or else ~/.nexus_api_key. The mod id is the one in release.yml.
--check only tells whether the page has this text.
"""
import argparse
import html
import json
import os
import re
import sys
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def request(mod_id, key, body=None):
    req = urllib.request.Request(
        "https://api.nexusmods.com/v3/mods/" + mod_id,
        data=None if body is None else json.dumps(body).encode("utf-8"),
        method="GET" if body is None else "PATCH",
        headers={"apikey": key, "Content-Type": "application/json", "User-Agent": "nexus-description"},
    )
    try:
        with urllib.request.urlopen(req, timeout=30) as response:
            return response.read()
    except urllib.error.HTTPError as e:
        sys.exit(f"Nexus answered {e.code}: {e.read().decode('utf-8', 'replace')[:500]}")


def plain(text):
    """Without what Nexus changes when it stores the text: line breaks, [/*] and HTML entities."""
    return re.sub(r"\s+", "", html.unescape(re.sub(r"<br ?/?>|\[/\*\]", "", text)))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    key = os.environ.get("NEXUS_API_KEY") or (Path.home() / ".nexus_api_key").read_text(encoding="utf-8")
    key = key.strip()
    workflow = (ROOT / ".github/workflows/release.yml").read_text(encoding="utf-8")
    mod_id = re.search(r"NEXUS_MOD_ID: '(\d+)'", workflow)[1]
    text = (ROOT / "nexus_description.bbcode").read_text(encoding="utf-8").strip()

    def is_live():
        answer = json.loads(request(mod_id, key))
        return plain(answer.get("data", answer).get("description") or "") == plain(text)

    if is_live():
        print("The Nexus page already has this description.")
    elif args.check:
        sys.exit("The Nexus page has a different description.")
    else:
        request(mod_id, key, {"description": text})
        if not is_live():
            sys.exit("Nexus accepted the description, but the page does not show it (yet).")
        print("Updated the description on Nexus.")


if __name__ == "__main__":
    main()

"""Builds RE8Trainer.zip. Its layout matches the game folder, so it can be extracted
there or installed with a mod manager."""
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent
output = ROOT / "RE8Trainer.zip"

with zipfile.ZipFile(output, "w", zipfile.ZIP_DEFLATED) as zf:
    for file in [*sorted((ROOT / "reframework").rglob("*.lua")), *sorted((ROOT / "natives").rglob("*.*.*"))]:
        zf.write(file, file.relative_to(ROOT).as_posix())

print(f"Created {output}")

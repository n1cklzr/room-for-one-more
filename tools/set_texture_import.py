"""Sets how Godot imports every texture. Run after adding library files, then
run  godot --headless --import --path .

Library textures: compressed on the graphics card, with mipmaps.
Generated masks and signs: lossless, with mipmaps.
"""
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent


def patch(path: pathlib.Path, values: dict[str, str]) -> bool:
    old = path.read_text()
    new = old
    for key, value in values.items():
        new = re.sub(rf"^{re.escape(key)}=.*$", f"{key}={value}", new, flags=re.M)
    if new != old:
        path.write_text(new)
    return new != old


count = 0
for file in sorted((ROOT / "assets").rglob("*.import")):
    name = file.name.lower()
    if not name.endswith((".jpg.import", ".png.import")):
        continue
    values = {"mipmaps/generate": "true", "detect_3d/compress_to": "0"}
    if {"polyhaven", "rocketbox"} & set(file.parts):
        values["compress/mode"] = "2"
        values["compress/normal_map"] = "1" if "_nor_" in name or "_normal." in name else "2"
    count += patch(file, values)
print(count, "import files changed")

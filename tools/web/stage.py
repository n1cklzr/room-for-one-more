"""Turns a fresh copy of the project into the browser version of it.

    python3 tools/web/stage.py COPY

Smaller textures in a format every phone and computer can read, the browser
scene as main scene, the light baker switched on, and the export settings.
"""
import pathlib
import re
import sys

copy = pathlib.Path(sys.argv[1]).resolve()
assert (copy / "project.godot").exists() and copy != pathlib.Path(__file__).resolve().parents[2], "needs a copy"


def patch(path: pathlib.Path, values: dict[str, str]) -> None:
    text = path.read_text()
    for key, value in values.items():
        text = re.sub(rf"^{re.escape(key)}=.*$", f"{key}={value}", text, flags=re.M)
    path.write_text(text)


# seen from close by, so they keep their full size
SHARP = ("linoleum", "beige_wall", "wood_table_worn", "metal_office_desk", "notepads", "clipboard")
for file in (copy / "assets").rglob("*.import"):
    name = file.name.lower()
    if not name.endswith((".jpg.import", ".png.import")):
        continue
    if "polyhaven" in file.parts:
        size = 1024 if "_arm_" not in name or any(word in name for word in SHARP) else 512
        # 4 = Basis Universal: one small file that each device unpacks to its own format
        patch(file, {"compress/mode": "4", "process/size_limit": str(size)})
    else:
        patch(file, {"process/size_limit": "1024"})

project = copy / "project.godot"
text = project.read_text()
text = text.replace("res://scenes/office/office.tscn", "res://scenes/web/office_web.scn")
text = text.replace("textures/lossless_compression/force_png=true\n", "")
text = text.replace("[display]\n", "[display]\n\nwindow/dpi/allow_hidpi=true", 1)
text = text.replace("anti_aliasing/quality/use_taa=true", "anti_aliasing/quality/use_taa=false\nanti_aliasing/quality/msaa_3d=1")
text = text.replace("positional_shadow/atlas_size=4096", "positional_shadow/atlas_size=2048")
text = text.replace("[layer_names]", '[editor_plugins]\n\nenabled=PackedStringArray("res://addons/baker/plugin.cfg")\n\n[layer_names]')
text += "\nlightmapping/bake_performance/region_size=256\nlightmapping/lightmap_gi/use_bicubic_filter=true\nreflections/reflection_atlas/reflection_size=256\nreflections/specular_occlusion/enabled=false\n"
project.write_text(text)

(copy / "addons").mkdir(exist_ok=True)
(copy / "tools/web/baker").rename(copy / "addons/baker")
(copy / "scenes/web").mkdir(exist_ok=True)

(copy / "export_presets.cfg").write_text('''[preset.0]

name="Web"
platform="Web"
runnable=true
advanced_options=false
dedicated_server=false
custom_features=""
export_filter="scenes"
export_files=PackedStringArray("res://scenes/web/office_web.scn")
include_filter="config/*.cfg"
exclude_filter=""
export_path="play/index.html"
script_export_mode=2

[preset.0.options]

custom_template/debug=""
custom_template/release=""
variant/extensions_support=false
variant/thread_support=false
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=false
html/export_icon=false
html/custom_html_shell="res://tools/web/shell.html"
html/head_include=""
html/canvas_resize_policy=2
html/focus_canvas_on_start=true
html/experimental_virtual_keyboard=false
progressive_web_app/enabled=false
''')
print("staged", copy)

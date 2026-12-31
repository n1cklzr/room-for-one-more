"""Turns a fresh copy of the project into the browser version of it.

    python3 tools/web/stage.py COPY [--code]     --code: only patch the scripts again

Smaller textures in a format every phone and computer can read, the browser
scene as main scene, the light baker switched on, and the export settings.
"""
import json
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


# the game loads the baked scenes instead of the live ones
for script, scene, own in (("src/core/game.gd", "scenes/office/office.tscn", "office_web"), ("src/night/shift.gd", "scenes/motel/hall.tscn", "hall_web")):
    code = (copy / script).read_text()
    assert f'"res://{scene}"' in code, script
    (copy / script).write_text(code.replace(f'"res://{scene}"', f'"res://scenes/web/{own}.scn"'))
if "--code" in sys.argv:
    sys.exit()

# A face has 67 shapes and the game moves some 15 of them. The rest only costs memory.
person = (copy / "src/guests/person.gd").read_text()
for file in (copy / "assets/rocketbox").glob("*/*.gltf"):
    model = json.loads(file.read_text())
    for mesh in model.get("meshes", []):  # movements have none
        names = mesh.get("extras", {}).get("targetNames", [])
        keep = [i for i, name in enumerate(names) if f'&"{name}"' in person or name.startswith("EyeLook")]
        if not names:
            continue
        assert len(keep) > 10, file
        mesh["extras"]["targetNames"] = [names[i] for i in keep]
        mesh["weights"] = [mesh["weights"][i] for i in keep]
        for part in mesh["primitives"]:
            part["targets"] = [part["targets"][i] for i in keep]
    file.write_text(json.dumps(model))

# Things that only stand in the hall and the rooms are seen in passing.
models = {part: set(re.findall(r"assets/polyhaven/models/([^/]+)/", "".join(f.read_text() for f in (copy / "scenes" / part).glob("*.tscn")))) for part in ("office", "motel")}
passing = models["motel"] - models["office"]

# Room surfaces and things on the counter keep the most detail.
LARGE = ("beige_wall_001", "old_linoleum_flooring_01", "wood_table_worn", "metal_office_desk", "walnut_veneer_02",
    "dirty_carpet", "decrepit_wallpaper", "oak_veneer_05")
PAPER = ("calendar", "day_note", "fire_plan", "framed_print", "guest_page", "licence", "registration_card",
    "rent_envelope", "sign_bell", "sign_heater", "sign_rates", "key_tags", "water_stain", "drip_streaks", "hall_floor_map", "exit_sign", "ice_sign", "desk_floor_map", "lobby_floor_map")
for file in (copy / "assets").rglob("*.import"):
    name = file.name.lower()
    if name.endswith(".exr.import"):
        # phones can't read compressed high dynamic range pictures: 3 = uncompressed
        patch(file, {"compress/mode": "3", "process/size_limit": "512"})
    elif not name.endswith((".jpg.import", ".png.import")):
        continue
    elif "rocketbox" in file.parts:
        # faces are seen from half a metre away, coats and bumps are not
        size = 1024 if name.startswith("head_color") else 256 if "_mask" in name else 512
        patch(file, {"compress/mode": "4", "compress/rdo_quality_loss": "1.0", "process/size_limit": str(size)})
    elif "polyhaven" in file.parts:
        size = 1024 if name.startswith(LARGE) else 512
        if "_arm_" in name or "_rough" in name:
            size //= 2
        if passing.intersection(file.parts) and "_diff" not in name:
            size = 256
        if "_disp_" in name:
            size = 64  # the browser shaders have no room for height maps
        # 4 = Basis Universal: one small file that each device unpacks to its own format
        patch(file, {"compress/mode": "4", "compress/rdo_quality_loss": "1.0", "process/size_limit": str(size)})
    elif name.startswith(PAPER):
        patch(file, {"compress/mode": "4", "process/size_limit": "1024"})
    else:
        patch(file, {"process/size_limit": "512" if name.startswith(("macro", "glass_smears", "puddle", "scratches")) else "1024"})

for file in (copy / "assets/generated/sound").glob("*.import"):
    patch(file, {"compress/mode": "2"})  # Quite OK Audio, a fifth of the size

# the PC version's eye adapts to bright neon, this one would burn it out to white
for name, energy in {"neon_red": 6, "neon_white": 2}.items():
    file = copy / "materials" / (name + ".tres")
    file.write_text(re.sub(r"^shader_parameter/energy = .*$", f"shader_parameter/energy = {energy}", file.read_text(), flags=re.M))

# bare steel only mirrors, and this version has too little to mirror
file = copy / "materials/tray_steel.tres"
assert "metallic_scale" not in file.read_text()
file.write_text(file.read_text().rstrip() + "\nshader_parameter/metallic_scale = 0.3\n")

project = copy / "project.godot"
text = project.read_text()
text = text.replace("textures/lossless_compression/force_png=true\n", "")
text = text.replace("[display]\n", "[display]\n\nwindow/dpi/allow_hidpi=true", 1)
text = text.replace("anti_aliasing/quality/use_taa=true", "anti_aliasing/quality/use_taa=false\nanti_aliasing/quality/msaa_3d=1")
text = text.replace("positional_shadow/atlas_size=4096", "positional_shadow/atlas_size=2048")
text = text.replace("[layer_names]", '[editor_plugins]\n\nenabled=PackedStringArray("res://addons/baker/plugin.cfg")\n\n[layer_names]')
text += "\nlightmapping/bake_performance/region_size=256\nlightmapping/lightmap_gi/use_bicubic_filter=true\ntextures/basis_universal/zstd_supercompression_level=19\nreflections/reflection_atlas/reflection_size=256\nreflections/specular_occlusion/enabled=false\n"
project.write_text(text)

(copy / "addons").mkdir(exist_ok=True)
(copy / "tools/web/baker").rename(copy / "addons/baker")
(copy / "scenes/web").mkdir(exist_ok=True)

# Godot follows links from the scene by itself, but not things found by name
people = {re.search(r'look = &"(\w+)"', file.read_text())[1] for file in (copy / "data/guests").glob("*.tres")}
extra = [*(copy / "data").rglob("*.tres"), *(copy / "assets/generated/sound").glob("*.wav"), *(copy / "assets/generated/id").glob("*.jpg"),
    *(copy / "assets/rocketbox/motion").glob("*.gltf"), *(copy / f"scenes/web/{name}" for name in
    ("hall_web.scn", "hall_web.lmbake", "hall_web_light.res", "office_web.scn", "office_web.lmbake", "office_web_light.res"))]
for who in people:
    extra += [copy / f"assets/rocketbox/{who}/{who}.gltf", *(copy / f"assets/rocketbox/{who}").glob("*.jpg"), *(copy / f"assets/rocketbox/{who}").glob("*.png")]
extra += [*(copy / "src").rglob("*.gd"), *(copy / "shaders").glob("*.gdshader*"), *(copy / "assets/fonts").glob("*.ttf")]
wanted = ", ".join(f'"res://{path.relative_to(copy).as_posix()}"' for path in extra)
(copy / "export_presets.cfg").write_text('''[preset.0]

name="Web"
platform="Web"
runnable=true
advanced_options=false
dedicated_server=false
custom_features=""
export_filter="resources"
export_files=PackedStringArray("res://scenes/main/game.tscn", WANTED)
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
'''.replace("WANTED", wanted))
print("staged", copy)

# Room for One More

A photorealistic first-person horror game about the night desk at a roadside motel. Some guests aren't human.

**Status:** the front office is built and ready for review. You can walk around behind the desk, but there is no gameplay yet.

**[Walk around the office in your browser](https://n1cklzr.github.io/room-for-one-more/)**, on a phone or a computer. It is a simpler picture than the PC version below.

- [DESIGN.md](DESIGN.md): the whole game (full spoilers)
- [PLAN.md](PLAN.md): milestones, risks and open decisions
- [ASSETS.md](ASSETS.md): what is downloaded, what comes later, and what's missing
- [Office review log](docs/office_review/README.md): every round of screenshots, what looked fake, and the fix
- [CREDITS.md](CREDITS.md): every licence

## Install Godot on your PC

The game uses **Godot 4.8 stable**, standard version (not .NET).

1. Download [Godot 4.8 for Windows](https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_win64.exe.zip) or [for Linux](https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_linux.x86_64.zip).
2. Unzip it anywhere. There is no installer.
3. Start it, choose **Import**, and select `project.godot` from this folder. The first import takes a few minutes.
4. Press **F5** to run.

You need a graphics card that supports Vulkan or Direct3D 12, with a current driver.

## Controls

| Key | Does |
|---|---|
| Mouse, W A S D | Look and walk |
| Esc | Free the mouse. Click to grab it again |
| F5 in the game | Reload `config/tuning.cfg`, where every tuning number lives |

## Check the frame rate

Run this from the project folder. It takes about three minutes, tries all four quality presets, and saves the result as `benchmark.txt`:

```
Godot_v4.8-stable_win64.exe --path . --fullscreen res://tools/flythrough.tscn -- --benchmark
```

To play on another preset, add `-- --quality=low`, `medium`, `high` or `ultra`. High is the default and the target for an RX 6600 at 1080p. The frame rate is **unconfirmed** until this runs on a real graphics card.

## Browser version

The web page lives in `docs/`. To rebuild the playable part, install Godot's web export templates and run this on Linux:

```
tools/web/build.sh
```

It works on a copy of the project in `build/`. It bakes the room's light into textures, because browsers can't do live bounce light, then exports to `docs/play`. Add `all --draft` for a quick, rough bake.

## Tests

```
godot --headless --path . res://tests/run.tscn
```

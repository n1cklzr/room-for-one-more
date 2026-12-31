# Room for One More

A photorealistic first-person horror game about the night desk at a roadside motel. Some guests aren't human.

**Status:** Night 1 is playable from 11 PM to 6 AM and ready for review. There are no monsters yet: the first night has five human guests, and two of them act badly.

**[Play Night 1 in your browser](https://n1cklzr.github.io/room-for-one-more/)**, on a phone or a computer. It is a simpler picture than the PC version below. A night takes eight minutes.

- [DESIGN.md](DESIGN.md): the whole game (full spoilers)
- [PLAN.md](PLAN.md): milestones, risks and open decisions
- [ASSETS.md](ASSETS.md): what is downloaded, what comes later, and what's missing
- [Office review log](docs/office_review/README.md): every round of screenshots, what looked fake, and the fix
- [Night 1 review log](docs/night_1_review/README.md): the same for people, hall, rooms and events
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
| E or left click | Use what the dot points at: talk, take a key, read papers, answer the phone, open a door |
| 1 to 9 | Pick a question or a room to call |
| Mouse while reading | Tilt the papers |
| Esc | Free the mouse. Click to grab it again |
| F1 | Debug menu: skip time, start any event, send any guest, free camera, quality. Not in release builds |
| F5 in the game | Reload `config/tuning.cfg`, where every tuning number lives |

## Check the frame rate

Run this from the project folder. It takes about five minutes, walks through office and hall in all four quality presets, and saves the result as `benchmark.txt`:

```
Godot_v4.8-stable_win64.exe --path . --fullscreen res://tools/flythrough.tscn -- --benchmark
```

To play on another preset, add `-- --quality=low`, `medium`, `high` or `ultra`. High is the default and the target for an RX 6600 at 1080p. The frame rate is **unconfirmed** until this runs on a real graphics card.

## Browser version

The web page lives in `docs/`. To rebuild the playable part, install Godot's web export templates and run this on Linux:

```
tools/web/build.sh
```

It works on a copy of the project in `build/`. Add `?debug` to the page's address for the debug menu. The build bakes the light of office and hall into textures, because browsers can't do live bounce light, then exports to `docs/play`. Add `all --draft` for a quick, rough bake.

## Tests

```
godot --headless --path . res://tests/run.tscn                      rules, scenes, tuning
godot --headless --fixed-fps 20 --path . res://tests/run_shift.tscn check-ins and every event in the real office
godot --headless --fixed-fps 20 --path . res://tests/run_game.tscn  a whole night won, and one lost
```

#!/bin/bash
# Builds the browser version into docs/play.
#   tools/web/build.sh [stage|scene|bake|export] [--draft]   one step, or everything (all)
# The light bake takes about 20 minutes without a graphics card, or 2 with --draft.
# Needs Godot 4.8 with its web export templates, and a display (or xvfb).
set -euo pipefail
here=$(cd "$(dirname "$0")/../.." && pwd)
work=$here/build/web_project
step=${1:-all}
draft=${2:-}
# the browser scene doesn't exist yet during the first import
errors() { grep -E 'ERROR|WARNING|rror:' | grep -vE "(office|hall)_web.scn" || true; }
display() { if [ -n "${DISPLAY:-}" ]; then "$@"; else xvfb-run -a -s "-screen 0 1280x720x24" "$@"; fi; }

if [[ $step == all || $step == stage ]]; then
	rm -rf "$work"; mkdir -p "$work"; touch "$here/build/.gdignore"
	(cd "$here" && cp -r assets config data materials scenes shaders src tools project.godot "$work/")
	python3 "$here/tools/web/stage.py" "$work"
	godot --headless --import --path "$work" 2>&1 | errors
fi
if [[ $step == all || $step == stage || $step == scene ]]; then
	for part in src data shaders config tools; do cp -r "$here/$part/." "$work/$part/"; done
	python3 "$here/tools/web/stage.py" "$work" --code
	rm -rf "$work/tools/web/baker"
	godot --headless --path "$work" res://tools/web/prepare.tscn -- $draft 2>&1 | grep -v '^Godot'
fi
if [[ $step == all || $step == bake ]]; then
	display godot --editor --path "$work" --rendering-driver vulkan --audio-driver Dummy --resolution 640x360 2>&1 | grep --line-buffered -aE 'ERROR|baking|^save|Done|share the light'
	cp "$here/tools/web/pack_light.gd" "$work/tools/web/"
	godot --headless --import --path "$work" 2>&1 | errors
	display godot --path "$work" --rendering-method gl_compatibility --rendering-driver opengl3 --audio-driver Dummy -s tools/web/pack_light.gd 2>&1 | grep -E 'ERROR|MB'
fi
if [[ $step == all || $step == export ]]; then
	mkdir -p "$work/play"
	godot --headless --path "$work" --export-release Web play/index.html 2>&1 | errors
	for id in office_web hall_web; do
		if ! grep -aq "scenes/web/${id}_light.res" "$work/play/index.pck"; then echo "the light of $id is not in the package"; exit 1; fi
	done
	if [ "$(stat -c %s "$work/play/index.pck")" -gt 95000000 ]; then echo "index.pck is too big for a phone and close to GitHub's limit"; exit 1; fi
	mkdir -p "$here/docs/play"
	cp "$work"/play/*.{html,js,wasm,pck} "$here/docs/play/"
	cp "$here/docs/media/cover.jpg" "$here/docs/play/"
	du -sh "$here/docs/play"
fi

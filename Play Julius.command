#!/bin/bash
set -e
cd "$(dirname "$0")"
engine="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
if [[ ! -x "$engine" ]]; then engine="$(command -v godot)"; fi
if [[ ! -d .godot/imported ]]; then "$engine" --headless --path . --import; fi
exec "$engine" --path .

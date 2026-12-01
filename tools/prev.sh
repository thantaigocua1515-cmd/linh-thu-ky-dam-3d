#!/bin/bash
# tools/prev.sh <species> <out> <dist> anim:t:yaw ...
set -e
cd "$(dirname "$0")/.."
~/tools/blender-4.2.23-linux-x64/blender -b -P blender/beasts.py -- $1 game/assets/models 2>&1 | grep -E "EXPORTED|Error|Traceback|line [0-9]" || true
cd game && godot --headless --import >/dev/null 2>&1 || true
DISPLAY=:0 godot --path . --resolution 800x640 -s res://tools/preview.gd -- res://assets/models/$1.glb idle 0 ${2:-/tmp/p.png} 0 ${3:-3} "${@:4}" 2>&1 | grep -E "SAVED|SCRIPT ERROR" || true

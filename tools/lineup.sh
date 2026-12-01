#!/bin/bash
# tools/lineup.sh <out> <anim> <t> <yaw> ids...  (ids built first)
cd "$(dirname "$0")/.."
OUT=$1; AN=$2; T=$3; YAW=$4; shift 4
IDS=$(echo "$@" | tr ' ' ',')
~/tools/blender-4.2.23-linux-x64/blender -b -P blender/beasts.py -- $IDS game/assets/models 2>&1 | grep -E "EXPORTED|Error|Traceback|line [0-9]" || true
cd game && godot --headless --import >/dev/null 2>&1 || true
DISPLAY=:0 godot --path . --resolution 1600x700 -s res://tools/lineup.gd -- $OUT $AN $T $YAW "$@" 2>&1 | grep -E "SAVED|SCRIPT ERROR" || true

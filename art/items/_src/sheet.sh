#!/usr/bin/env bash
# Renders a contact sheet of item SVGs with Godot's own SVG rasteriser (ThorVG).
# usage: sheet.sh out.png cell [ids...]
RP=/tmp/claude-0/-home-user/92a2ac0b-752e-5501-b3eb-e75350308442/scratchpad/rp
OUT="$1"; CELL="$2"; shift 2
/home/user/Antiques/.tools/godot --headless --path "$RP" --script res://render.gd -- /home/user/Antiques/art/items "$OUT" "$CELL" "$@" 2>&1 | grep -v -E "^$|Godot Engine|ALSA" | tail -5

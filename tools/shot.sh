#!/usr/bin/env bash
# Usage: tools/shot.sh tests/shots/<script>.gd [outdir]
# Copies the project to a private temp dir, imports it, runs the shot script under Xvfb.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-$(command -v godot || echo "$ROOT/.tools/godot")}"
SCRIPT="$1"; SCRIPT="${SCRIPT#res://}"
NAME="$(basename "$SCRIPT" .gd)"
OUT="${2:-$ROOT/shots/$NAME}"
mkdir -p "$OUT"; OUT="$(cd "$OUT" && pwd)"
rm -f "$OUT"/*.png
WORK="$(mktemp -d /tmp/patina-shot-XXXXXX)"
CACHE="${PATINA_IMPORT_CACHE:-/tmp/patina-import-cache}"
tar -C "$ROOT" --exclude=./.git --exclude=./shots --exclude=./.godot --exclude=./.tools -cf - . | tar -C "$WORK" -xf -
# reuse a shared import cache when available to speed things up (copy, never shared-write)
if [ -d "$CACHE/.godot" ]; then cp -r "$CACHE/.godot" "$WORK/.godot" 2>/dev/null || true; fi
timeout 300 "$GODOT" --headless --path "$WORK" --import >"$WORK/import.log" 2>&1 || true
grep -E "ERROR|SCRIPT ERROR|Parse Error" "$WORK/import.log" | grep -v -E "audio|ALSA" | head -20
timeout "${SHOT_WALL:-300}" xvfb-run -a -s "-screen 0 1280x720x24" "$GODOT" --path "$WORK" --rendering-driver opengl3 --audio-driver Dummy \
  --resolution 1280x720 -- --shotscript="res://$SCRIPT" --shotdir="$OUT" 2>&1 \
  | grep -v -E "ALSA|audio_driver|audio drivers|audio_server|^\s*at: init|^\s*at: initialize" | tail -60
CODE=${PIPESTATUS[0]}
rm -rf "$WORK"
echo "shots in $OUT:"; ls "$OUT"
exit $CODE

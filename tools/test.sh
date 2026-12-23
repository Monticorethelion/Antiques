#!/usr/bin/env bash
# Usage: tools/test.sh tests/<test>.gd   — headless logic test (no rendering)
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-$(command -v godot || echo "$ROOT/.tools/godot")}"
SCRIPT="$1"; SCRIPT="${SCRIPT#res://}"
WORK="$(mktemp -d /tmp/patina-test-XXXXXX)"
tar -C "$ROOT" --exclude=./.git --exclude=./shots --exclude=./.godot --exclude=./.tools -cf - . | tar -C "$WORK" -xf -
timeout 300 "$GODOT" --headless --path "$WORK" --import >"$WORK/import.log" 2>&1 || true
grep -E "SCRIPT ERROR|Parse Error" "$WORK/import.log" | head -20
timeout ${TEST_TIMEOUT:-300} "$GODOT" --headless --audio-driver Dummy --path "$WORK" -- --testscript="res://$SCRIPT" 2>&1 | grep -v -E "ALSA|audio" | tail -${TEST_TAIL:-60}
CODE=${PIPESTATUS[0]}
rm -rf "$WORK"
exit $CODE

#!/usr/bin/env bash
# Render the game and save screenshots, no phone or display needed.
#
#   tools/capture/capture.sh [out_dir]        (default: ./screenshots)
#
# Runs a scripted tour (Tour.gd): title, surface, hub, shop, digging, then a
# teleport through every band. Writes one PNG per stop plus sheet.png, a
# contact sheet of them all. Needs: Godot 4.3 (GODOT=/path/to/godot, or
# `godot` on PATH) and xvfb-run with Mesa (software GL is fine).
#
# The tour is injected into a TEMP COPY of game/ as an extra autoload, so
# the real project never contains it and a save on this machine is never
# touched (HOME points at a throwaway directory).
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/../.." && pwd)"
out="$(mkdir -p "${1:-screenshots}" && cd "${1:-screenshots}" && pwd)"
godot="${GODOT:-godot}"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

cp -r "$repo/game" "$work/game"
rm -rf "$work/game/.godot"
cp "$here/Tour.gd" "$work/game/Tour.gd"
# Register the tour as the last autoload.
sed -i 's|^DebugOverlay=.*|&\nTour="*res://Tour.gd"|' "$work/game/project.godot"
grep -q '^Tour=' "$work/game/project.godot" || { echo "could not inject Tour autoload" >&2; exit 1; }

export HOME="$work/home"
export CAPTURE_OUT="$out"
mkdir -p "$HOME"
cd "$work/game"
timeout 180 "$godot" --headless --import >/dev/null 2>&1 || true
# 880x1760 screen holds the 440x880 portrait window with room to spare.
timeout 180 xvfb-run -a -s "-screen 0 880x1760x24" \
	"$godot" --rendering-driver opengl3 --resolution 440x880 2>&1 \
	| tee "$work/run.log" | grep -E "^TOUR" || true

if grep -qiE "SCRIPT ERROR|SHADER ERROR|Parse Error|Failed to load script|Invalid call" "$work/run.log"; then
	echo "capture run logged a script or shader error:" >&2
	grep -iE "SCRIPT ERROR|SHADER ERROR|Parse Error|Failed to load script|Invalid call" -A3 "$work/run.log" >&2
	exit 1
fi
[ -f "$out/sheet.png" ] || { echo "no contact sheet written" >&2; exit 1; }
echo "screenshots in $out"

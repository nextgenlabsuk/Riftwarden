#!/usr/bin/env bash
# Renders the battle scene at the reference resolutions (docs/TESTING_PLAN.md)
# using the Compatibility renderer under a virtual display.
# Usage: tools/screenshot.sh        GODOT env var overrides the binary.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
OUT=build/screenshots
mkdir -p "$OUT"
touch build/.gdignore  # keep Godot from importing generated files
RESOLUTIONS=(${ONLY:+"$ONLY"})
[[ -n "${ONLY:-}" ]] || RESOLUTIONS=("desktop_16x9:1920x1080" "phone_20x9:2400x1080" "iphone_19.5x9:2556x1179" "ultrawide_21x9:2520x1080" "tablet_4x3:2048x1536" "tablet_16x10:2560x1600")
for entry in "${RESOLUTIONS[@]}"; do
  name="${entry%%:*}"; res="${entry##*:}"; w="${res%x*}"; h="${res#*x}"
  xvfb-run -a -s "-screen 0 ${w}x${h}x24" "$GODOT" --path . --rendering-method gl_compatibility \
    --rendering-driver opengl3 --audio-driver Dummy --resolution "$res" --position 0,0 \
    -s res://tests/visual/capture_battle.gd -- "--out=res://$OUT/$name.png" 2>&1 | grep -E "Saved|ERROR|SCRIPT" || true
  xvfb-run -a -s "-screen 0 ${w}x${h}x24" "$GODOT" --path . --rendering-method gl_compatibility \
    --rendering-driver opengl3 --audio-driver Dummy --resolution "$res" --position 0,0 \
    -s res://tests/visual/capture_battle.gd -- "--out=res://$OUT/${name}_combat.png" --combat 2>&1 | grep -E "Saved|ERROR|SCRIPT" || true
done

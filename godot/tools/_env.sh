# Sourced by the other scripts.
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
export DISPLAY="${DISPLAY:-:0}"
mkdir -p .godot .shots
# One import at a time: several agents share this folder.
import() { flock .godot/.import.lock timeout 600 godot --headless --path . --import 2>&1 | grep -E "SCRIPT ERROR|Parse Error|ERROR: Failed|Error importing" ; true; }

#!/usr/bin/env bash
# Regenere les .glb du mobilier. Puis : godot --headless --import
# (vehicles.py n'est plus lance : les vehicules sont des sprites)
set -euo pipefail
cd "$(dirname "$0")/../.."
for script in props; do
	flatpak run --filesystem="$PWD" org.blender.Blender --background --factory-startup \
		--python-exit-code 1 --python "$PWD/tools/blender/$script.py" -- "$PWD/src/Levels/City/View3D/Models"
done

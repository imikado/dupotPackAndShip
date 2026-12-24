#!/usr/bin/env bash
# Exporte Pack & Ship en HTML5 (preset « Web ») puis crée le zip à publier
# sur itch.io (index.html à la racine du zip).
# NixOS : se relance tout seul dans nix develop (flake.nix) si godot ou zip manque.
set -e

cd "$(dirname "$0")"

ORIG_ARGS=("$@"); . tools/nix-shell-reenter.sh godot zip

GODOT="${GODOT:-$(command -v godot || echo "$HOME/apps/Godot_v4.7.2-stable_linux.x86_64")}"
PRESET="Web"
EXPORT_DIR="export/html5"
# Version du jeu : application/config/version de project.godot
VERSION="$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)"
ZIP_NAME="dupotPackAndShip-${VERSION}-html5.zip"

if [ ! -x "$GODOT" ]; then
	echo "Godot introuvable ($GODOT) : définir la variable GODOT" >&2
	exit 1
fi

# export_presets.cfg doit contenir le preset « Web »
if ! grep -q "^name=\"$PRESET\"" export_presets.cfg 2>/dev/null; then
	echo "Preset « $PRESET » absent de export_presets.cfg : le créer dans Godot (Projet > Exporter)" >&2
	exit 1
fi

# Les modèles d'export Web doivent correspondre à la version de Godot
GODOT_VERSION="$("$GODOT" --version | sed -E "s/^([0-9]+(\.[0-9]+)+\.[a-z0-9]+)\..*/\1/")"
TEMPLATES="$HOME/.local/share/godot/export_templates/$GODOT_VERSION"
if [ ! -f "$TEMPLATES/web_nothreads_release.zip" ]; then
	echo "Modèles d'export Web absents pour Godot $GODOT_VERSION ($TEMPLATES)" >&2
	exit 1
fi

# Godot ne doit pas importer (ni embarquer dans le .pck) les fichiers exportés :
# build web, captures, GIF de démo...
mkdir -p export
touch export/.gdignore

rm -rf "$EXPORT_DIR"
mkdir -p "$EXPORT_DIR"

# Import des ressources puis export avec la version de Godot du projet
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . --export-release "$PRESET" "$EXPORT_DIR/index.html"

# le zip est rangé avec l'export, sans s'inclure lui-même
(cd "$EXPORT_DIR" && rm -f "$ZIP_NAME" && zip -r -q "$ZIP_NAME" . -x "*.import" "$ZIP_NAME")

echo "Version: $VERSION"
echo "Export : $EXPORT_DIR"
echo "Zip    : $EXPORT_DIR/$ZIP_NAME ($(du -h "$EXPORT_DIR/$ZIP_NAME" | cut -f1))"

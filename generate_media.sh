#!/usr/bin/env bash
# Joue une partie pilotée automatiquement (tools/capture/capture.gd) et en tire :
#   - les captures      export/screenshots/*.png (1440x810)
#   - le GIF de démo    export/promo/pack_and_ship.gif (720x405, 1,5 Mo au plus)
# Ouvre une fenêtre du jeu. Nécessite ffmpeg.
#
# Usage : ./generate_media.sh [screenshots|gif]   (par défaut les deux)
# Variable : GODOT (chemin de Godot s'il n'est pas dans le PATH)
set -e

cd "$(dirname "$0")"
ORIG_ARGS=("$@"); . tools/nix-shell-reenter.sh ffmpeg

GODOT="${GODOT:-$(command -v godot || echo "$HOME/apps/Godot_v4.7.2-stable_linux.x86_64")}"
FPS=30
SIZE="1440x810"
SCREENSHOTS_DIR="export/screenshots"
GIF="export/promo/pack_and_ship.gif"
GIF_WIDTH=720
GIF_FPS=10
# poids maximal visé : 1,5 Mo
GIF_MAX_BYTES=1500000
ONLY="${1:-}"
case "$ONLY" in
	""|screenshots|gif) ;;
	*) echo "Argument inconnu ($ONLY) : screenshots ou gif" >&2; exit 1 ;;
esac

command -v ffmpeg >/dev/null || { echo "ffmpeg est requis" >&2; exit 1; }
if [ ! -x "$GODOT" ]; then
	echo "Godot introuvable ($GODOT) : définir la variable GODOT" >&2
	exit 1
fi

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

# Godot ne doit pas importer les fichiers exportés
mkdir -p export
touch export/.gdignore

# Fenêtre visible : il faut le rendu. Son muet : le jeu dépasse le temps réel.
"$GODOT" --path . --resolution "$SIZE" --fixed-fps "$FPS" --disable-vsync \
	--audio-driver Dummy -s "$PWD/tools/capture/capture.gd" -- "$WORK_DIR" "$ONLY"
[ -e "$WORK_DIR/marks.txt" ] || { echo "La partie ne s'est pas terminée" >&2; exit 1; }

if [ "$ONLY" != "gif" ]; then
	rm -rf "$SCREENSHOTS_DIR"
	mkdir -p "$SCREENSHOTS_DIR"
	cp "$WORK_DIR"/shots/*.png "$SCREENSHOTS_DIR/"
	echo "Captures : $SCREENSHOTS_DIR ($(ls "$SCREENSHOTS_DIR" | wc -l) images)"
fi

[ "$ONLY" = "screenshots" ] && exit 0

mkdir -p "$(dirname "$GIF")"
ffmpeg -v error -y -f concat -safe 0 -r "$GIF_FPS" -i "$WORK_DIR/gif.txt" \
	-vf "scale=$GIF_WIDTH:-1:flags=neighbor,split[a][b];[a]palettegen=max_colors=48:stats_mode=diff[p];[b][p]paletteuse=dither=none:diff_mode=rectangle" \
	"$GIF"

echo "GIF      : $GIF ($(du -h "$GIF" | cut -f1))"
if (( $(stat -c %s "$GIF") > GIF_MAX_BYTES )); then
	echo "Attention : GIF au-delà de 1,5 Mo, raccourcir SEGMENTS (capture.gd)" >&2
fi

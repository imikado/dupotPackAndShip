#!/usr/bin/env bash
# Joue une partie pilotée automatiquement (tools/capture/capture.gd) et en tire :
#   - les captures      export/screenshots/*.png (1440x810)
#   - le GIF de démo    export/promo/pack_and_ship.gif (480x270, 1,5 Mo au plus)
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
# taille native du jeu : pixels exacts, et la ville (qui défile) reste légère
GIF_WIDTH=480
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
# Deux parties ne se déroulent pas à l'identique : on rejoue si un des 3 stages manque.
for attempt in 1 2 3; do
	RUN_DIR="$WORK_DIR/$attempt"
	mkdir -p "$RUN_DIR"
	"$GODOT" --path . --resolution "$SIZE" --fixed-fps "$FPS" --disable-vsync \
		--audio-driver Dummy -s "$PWD/tools/capture/capture.gd" -- "$RUN_DIR" "$ONLY" || true
	[ -e "$RUN_DIR/complete.txt" ] && break
	echo "Partie $attempt incomplète" >&2
done
[ -e "$RUN_DIR/complete.txt" ] || { echo "Aucune partie complète : images précédentes conservées" >&2; exit 1; }

if [ "$ONLY" != "gif" ]; then
	rm -rf "$SCREENSHOTS_DIR"
	mkdir -p "$SCREENSHOTS_DIR"
	cp "$RUN_DIR"/shots/*.png "$SCREENSHOTS_DIR/"
	echo "Captures : $SCREENSHOTS_DIR ($(ls "$SCREENSHOTS_DIR" | wc -l) images)"
fi

[ "$ONLY" = "screenshots" ] && exit 0

mkdir -p "$(dirname "$GIF")"
ffmpeg -v error -y -f concat -safe 0 -r "$GIF_FPS" -i "$RUN_DIR/gif.txt" \
	-vf "scale=$GIF_WIDTH:-1:flags=neighbor,split[a][b];[a]palettegen=max_colors=128:stats_mode=full[p];[b][p]paletteuse=dither=none:diff_mode=rectangle" \
	"$GIF"

echo "GIF      : $GIF ($(du -h "$GIF" | cut -f1))"
if (( $(stat -c %s "$GIF") > GIF_MAX_BYTES )); then
	echo "Attention : GIF au-delà de 1,5 Mo, raccourcir SEGMENTS (capture.gd)" >&2
fi

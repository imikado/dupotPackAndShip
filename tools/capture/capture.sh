#!/usr/bin/env bash
# Enregistre une partie pilotée automatiquement (capture.gd, Movie Maker de
# Godot) puis en extrait :
#   - les captures      export/screenshots/*.png (1440x810)
#   - le GIF de démo    export/promo/pack_and_ship.gif (720x405, 1,5 Mo au plus)
#
# Temps fixe à 30 images/s et graine fixe : la partie est reproductible.
# capture.gd note les moments marquants dans marks.txt (« nom image ») :
# les captures et les extraits du GIF s'y calent, pas de numéros en dur.
# Le pilote joue tout le cycle : step 1, bilan, flotte (FleetPicker),
# step 2 au quai (transpalette, départ de véhicule) et bilan animé, step 3 en
# ville (ordre de conduite, livraisons, changement de véhicule) et son bilan.
#
# Usage : ./tools/capture/capture.sh [dossier_images]
#   dossier_images : réutilise un enregistrement existant (f*.png + marks.txt)
#                    au lieu de relancer la partie, ou y garde le nouveau
# Variable : CAPTURE_ONLY=screenshots|gif (une seule sortie ; par défaut les deux)
set -e

cd "$(dirname "$0")/../.."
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
ONLY="${CAPTURE_ONLY:-}"
case "$ONLY" in
	""|screenshots|gif) ;;
	*) echo "CAPTURE_ONLY inconnu ($ONLY) : screenshots ou gif" >&2; exit 1 ;;
esac

command -v ffmpeg >/dev/null || { echo "ffmpeg est requis" >&2; exit 1; }

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT
FRAMES_DIR="$(realpath -m "${1:-$WORK_DIR}")"

# Godot ne doit pas importer les fichiers exportés
mkdir -p export
touch export/.gdignore

if [ ! -e "$FRAMES_DIR/marks.txt" ]; then
	if [ ! -x "$GODOT" ]; then
		echo "Godot introuvable ($GODOT) : définir la variable GODOT" >&2
		exit 1
	fi
	mkdir -p "$FRAMES_DIR"
	# Enregistrement (fenêtre visible : le Movie Maker a besoin du rendu)
	"$GODOT" --path . --resolution "$SIZE" --fixed-fps "$FPS" \
		--write-movie "$FRAMES_DIR/f.png" -s "$PWD/tools/capture/capture.gd" -- "$FRAMES_DIR"
fi

declare -A MARKS
while read -r name value; do
	[ -n "$name" ] && MARKS[$name]=$value
done < "$FRAMES_DIR/marks.txt"
LAST=$(ls "$FRAMES_DIR"/f*.png | wc -l)

frame() { printf "%s/f%08d.png" "$FRAMES_DIR" "$1"; }
# numéro d'image : repère + décalage en secondes, borné à l'enregistrement
at() {
	local n=$(( ${MARKS[$1]:-0} + $(awk "BEGIN { print int($2 * $FPS) }") ))
	(( n < 0 )) && n=0
	(( n >= LAST )) && n=$(( LAST - 1 ))
	echo "$n"
}
# un segment dont un repère manque est sauté (le pilote ne l'a pas atteint)
has_marks() {
	[ -n "${MARKS[$1]}" ] && [ -n "${MARKS[$3]}" ]
}

# Captures : nom -> repère + décalage (s) ; absentes si le repère manque
SHOTS=(
	"menu menu 0"
	"controls controls 0"
	"game game_begin 9"
	"throw throw 0.2"
	"sheep sheep 7"
	"trex trex 3"
	"restock restock 2.5"
	"streak streak 0.3"
	"dockstack dockpile 1.2"
	"late_game game_end -1"
	"summary1 summary_1 0.6"
	"fleet fleet 1.6"
	"dock dock_begin 3"
	"pallet pallet_full 0.3"
	"push unload -1"
	"unload unload 0.3"
	"depart depart 0.4"
	"minimap carry 0.75"
	"summary2 summary_2 2"
	"order city_order 0.8"
	"city city 1"
	"delivery delivery 0.25"
	"next_vehicle next_vehicle 0.8"
	"summary3 summary_3 2"
)
if [ "$ONLY" != "gif" ]; then
rm -rf "$SCREENSHOTS_DIR"
mkdir -p "$SCREENSHOTS_DIR"
for shot in "${SHOTS[@]}"; do
	read -r name mark offset <<< "$shot"
	if [ -n "${MARKS[$mark]}" ]; then
		cp "$(frame "$(at "$mark" "$offset")")" "$SCREENSHOTS_DIR/$name.png"
	else
		echo "Repère « $mark » absent : pas de capture $name" >&2
	fi
done
echo "Captures : $SCREENSHOTS_DIR ($(ls "$SCREENSHOTS_DIR" | wc -l) images)"
fi

[ "$ONLY" = "screenshots" ] && exit 0

# GIF : menu + écran des touches, puis des extraits de chaque stage du cycle
# (step 1, bilan, flotte, quai avec transpalette et départ, bilan animé, ville)
SEGMENTS=(
	"menu -0.5 menu 0.5"
	"game_begin 7 game_begin 10"
	"fleet 0.8 fleet 2.8"
	"pallet_full -1.2 unload 0.8"
	"depart -0.6 depart 0.9"
	"city_order 0.3 city_order 1.8"
	"delivery -1.5 delivery 1"
	"next_vehicle -0.3 next_vehicle 1.5"
	"summary_3 1 summary_3 2.4"
)
LIST="$WORK_DIR/gif.txt"
: > "$LIST"
for segment in "${SEGMENTS[@]}"; do
	read -r from_mark from_offset to_mark to_offset <<< "$segment"
	if ! has_marks "$from_mark" x "$to_mark"; then
		echo "Repère manquant : segment $segment ignoré" >&2
		continue
	fi
	first=$(at "$from_mark" "$from_offset")
	last=$(at "$to_mark" "$to_offset")
	for ((i = first; i < last; i += FPS / GIF_FPS)); do
		echo "file '$(frame "$i")'" >> "$LIST"
	done
done
mkdir -p "$(dirname "$GIF")"
ffmpeg -v error -y -f concat -safe 0 -r "$GIF_FPS" -i "$LIST" \
	-vf "scale=$GIF_WIDTH:-1:flags=neighbor,split[a][b];[a]palettegen=max_colors=96:stats_mode=diff[p];[b][p]paletteuse=dither=none" \
	"$GIF"

echo "GIF      : $GIF ($(du -h "$GIF" | cut -f1))"
if (( $(stat -c %s "$GIF") > GIF_MAX_BYTES )); then
	echo "Attention : GIF au-delà de 1,5 Mo, raccourcir SEGMENTS" >&2
fi

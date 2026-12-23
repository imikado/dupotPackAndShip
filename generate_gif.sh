#!/usr/bin/env bash
# Génère le GIF de démo export/promo/pack_and_ship.gif (README, itch.io) :
# menu, écran des touches puis des extraits de chaque stage du cycle piloté
# par tools/capture/capture.gd (step 1, bilan, flotte, quai avec transpalette
# et départ de véhicule, bilan animé, livraisons en ville). Ouvre une fenêtre du jeu (~3 min).
# Nécessite ffmpeg.
#
# Usage : ./generate_gif.sh [dossier_images]
#   dossier_images : réutilise (ou garde) l'enregistrement de generate_screenshots.sh
# Variable : GODOT (chemin de Godot s'il n'est pas dans le PATH)
set -e
cd "$(dirname "$0")"
CAPTURE_ONLY=gif exec ./tools/capture/capture.sh "$@"

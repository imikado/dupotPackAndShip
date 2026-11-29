#!/bin/bash
# Génère le GIF de démo export/promo/pack_and_ship.gif (README, itch.io) :
# menu, écran des touches puis ~25 s de partie pilotée par
# tools/capture/capture.gd. Ouvre une fenêtre du jeu (~1 min 30). Nécessite ffmpeg.
#
# Usage : ./generate_gif.sh [dossier_images]
#   dossier_images : réutilise (ou garde) l'enregistrement de generate_screenshots.sh
# Variable : GODOT (chemin de Godot s'il n'est pas dans le PATH)
set -e
cd "$(dirname "$0")"
CAPTURE_ONLY=gif exec ./tools/capture/capture.sh "$@"

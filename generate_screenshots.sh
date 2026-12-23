#!/usr/bin/env bash
# Génère les captures d'écran export/screenshots/*.png (README, itch.io) :
# une partie pilotée par tools/capture/capture.gd est enregistrée puis les
# images sont choisies d'après ses repères. Ouvre une fenêtre du jeu (~1 min 30).
#
# Usage : ./generate_screenshots.sh [dossier_images]
#   dossier_images : réutilise (ou garde) l'enregistrement, ex. pour enchaîner
#                    avec ./generate_gif.sh sans rejouer la partie
# Variable : GODOT (chemin de Godot s'il n'est pas dans le PATH)
set -e
cd "$(dirname "$0")"
CAPTURE_ONLY=screenshots exec ./tools/capture/capture.sh "$@"

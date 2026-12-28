#!/usr/bin/env bash
# Envoie le dernier .snap construit (export_snap.sh) sur le Snap Store.
# Passe par snapcraft s'il est installé, sinon par son image officielle (podman).
# Premier envoi : demande le compte Ubuntu One, puis garde un jeton limité à ce
# snap dans ~/.config/dupotPackAndShip/ (hors du dépôt).
#
# Usage :
#   ./upload_snap.sh [canal]    # stable par défaut ; edge, beta, candidate
#   ./upload_snap.sh --login    # refait la connexion (jeton expiré ou révoqué)
set -euo pipefail

cd "$(dirname "$0")"

TOOLS=(podman)
if command -v snapcraft >/dev/null; then TOOLS=(snapcraft); fi
IN_NIX_SHELL="${IN_NIX_SHELL:-}"
ORIG_ARGS=("$@"); . tools/nix-shell-reenter.sh "${TOOLS[@]}"
if ! command -v "${TOOLS[0]}" >/dev/null; then
	echo "${TOOLS[0]} introuvable : sous NixOS, quitter ce shell nix et relancer (il date d'avant la mise à jour de flake.nix)" >&2
	exit 1
fi

SNAP_DIR="$PWD/export/Linux/snap"
SNAP_NAME="$(sed -n 's/^name:[[:space:]]*//p' "$SNAP_DIR/snapcraft.yaml")"
BASE="$(sed -n 's/^base:[[:space:]]*//p' "$SNAP_DIR/snapcraft.yaml")"
VERSION="$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)"
IMAGE="${SNAPCRAFT_IMAGE:-ghcr.io/canonical/snapcraft:9_$BASE}"
CONF_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/dupotPackAndShip"
CREDENTIALS="$CONF_DIR/snapcraft-credentials"

# run_snapcraft <dossier de travail> <arguments…>
run_snapcraft() {
	local dir="$1"
	shift
	if command -v snapcraft >/dev/null; then
		(cd "$dir" && snapcraft "$@")
		return
	fi
	if ! podman image exists "$IMAGE"; then
		echo "Image $IMAGE absente : lancer ./export_snap.sh d'abord" >&2
		return 1
	fi
	local tty=()
	if [ -t 0 ] && [ -t 1 ]; then tty=(-t); fi
	# -e sans valeur : le jeton n'apparaît pas dans la liste des processus
	podman run --rm -i "${tty[@]}" --network=host -e SNAPCRAFT_STORE_CREDENTIALS \
		-v "$dir:/work" -w /work --entrypoint /bin/snapcraft "$IMAGE" "$@"
}

login() {
	echo "Connexion au Snap Store (compte Ubuntu One)"
	mkdir -p "$CONF_DIR"
	chmod 700 "$CONF_DIR"
	rm -f "$CREDENTIALS.tmp"
	(
		umask 077
		unset SNAPCRAFT_STORE_CREDENTIALS
		run_snapcraft "$CONF_DIR" export-login --snaps "$SNAP_NAME" \
			--acls package_access,package_push,package_update,package_release \
			"$(basename "$CREDENTIALS").tmp"
	)
	chmod 600 "$CREDENTIALS.tmp"
	mv "$CREDENTIALS.tmp" "$CREDENTIALS"
	echo "Jeton enregistré : $CREDENTIALS"
}

if [ "${1:-}" = "--login" ]; then
	login
	exit 0
fi

CHANNEL="${1:-stable}"
case "$CHANNEL" in
	stable | candidate | beta | edge) ;;
	*)
		echo "Canal inconnu : $CHANNEL (stable, candidate, beta ou edge)" >&2
		exit 1
		;;
esac

# Dernier .snap construit
SNAP_FILE="$(find "$SNAP_DIR" -maxdepth 1 -name "${SNAP_NAME}_*.snap" -printf '%T@ %f\n' | sort -rn | head -1 | cut -d' ' -f2-)"
if [ -z "$SNAP_FILE" ]; then
	echo "Aucun .snap dans $SNAP_DIR : lancer ./export_snap.sh d'abord" >&2
	exit 1
fi
if [ "$SNAP_FILE" != "${SNAP_NAME}_${VERSION}_amd64.snap" ]; then
	echo "Le dernier snap ($SNAP_FILE) n'est pas à la version du jeu ($VERSION) : relancer ./export_snap.sh" >&2
	exit 1
fi

echo "Snap  : $SNAP_FILE ($(du -h "$SNAP_DIR/$SNAP_FILE" | cut -f1), construit le $(date -r "$SNAP_DIR/$SNAP_FILE" '+%F %H:%M'))"
echo "Canal : $CHANNEL"
read -r -p "Publier sur le Snap Store ? [o/N] " answer || answer=""
case "$answer" in
	o | O | oui) ;;
	*)
		echo "Annulé"
		exit 1
		;;
esac

[ -s "$CREDENTIALS" ] || login
SNAPCRAFT_STORE_CREDENTIALS="$(cat "$CREDENTIALS")"
export SNAPCRAFT_STORE_CREDENTIALS
if ! run_snapcraft "$SNAP_DIR" upload "$SNAP_FILE" --release="$CHANNEL"; then
	echo "Échec de l'envoi. Si le jeton est refusé ou expiré : ./upload_snap.sh --login" >&2
	exit 1
fi

#!/usr/bin/env bash
# Reporte le numéro de version de la dernière release déclarée dans l'appdata
# Flathub (première balise <release>) dans le reste du projet :
#   - project.godot                       application/config/version
#   - export/Linux/snap/snapcraft.yaml    version: "X.Y.Z"
#
# Usage :
#   ./update_version.sh                        # recopie la version de l'appdata
#   ./update_version.sh 0.2.0 ["changement"…]  # ajoute d'abord la <release> du jour
set -e
# « & » littéral dans les remplacements ${var//x/&amp;} (bash ≥ 5.2)
shopt -u patsub_replacement 2>/dev/null || true

cd "$(dirname "$0")"

APPDATA="export/Linux/flatpak/org.dupot.packandship.appdata.xml"
PROJECT="project.godot"
SNAPCRAFT="export/Linux/snap/snapcraft.yaml"

read_version() {
	grep -m1 -oP '<release\b[^>]*\bversion="\K[^"]+' "$APPDATA" || true
}

if [ $# -gt 0 ]; then
	NEW="$1"
	shift
	if ! [[ "$NEW" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
		echo "Version attendue au format X.Y.Z : $NEW" >&2
		exit 1
	fi
	if grep -qF "version=\"$NEW\">" "$APPDATA"; then
		echo "Release $NEW déjà déclarée dans $APPDATA" >&2
		exit 1
	fi
	[ $# -gt 0 ] || set -- "Improvements and bug fixes"
	ITEMS=""
	for change in "$@"; do
		change="${change//&/&amp;}"
		change="${change//</&lt;}"
		change="${change//>/&gt;}"
		ITEMS+="          <li>$change</li>"$'\n'
	done
	BLOCK="    <release date=\"$(date +%F)\" version=\"$NEW\">
      <description>
        <ul>
${ITEMS}        </ul>
      </description>
    </release>"
	# insérée juste après <releases> ; passée par l'environnement pour qu'awk
	# n'interprète ni « & » ni « \ »
	BLOCK="$BLOCK" awk '{ print } /<releases>/ { print ENVIRON["BLOCK"] }' "$APPDATA" > "$APPDATA.tmp"
	mv "$APPDATA.tmp" "$APPDATA"
	echo "Release $NEW ajoutée dans $APPDATA"
fi

VERSION="$(read_version)"
if [ -z "$VERSION" ]; then
	echo "Aucune <release version=\"...\"> trouvée dans $APPDATA" >&2
	exit 1
fi
echo "Version de l'appdata : $VERSION"

# project.godot : remplace config/version, ou l'ajoute après config/name
if grep -q '^config/version=' "$PROJECT"; then
	sed -i -E "s|^config/version=.*|config/version=\"$VERSION\"|" "$PROJECT"
else
	sed -i -E "/^config\/name=/a config/version=\"$VERSION\"" "$PROJECT"
fi
echo "  $PROJECT"

sed -i -E "s|^version:.*|version: \"$VERSION\"|" "$SNAPCRAFT"
echo "  $SNAPCRAFT"

# Contrôle : chaque fichier doit maintenant contenir la version
for f in "$PROJECT" "$SNAPCRAFT"; do
	if ! grep -q "\"$VERSION\"" "$f"; then
		echo "Version non mise à jour dans $f" >&2
		exit 1
	fi
done
echo "OK"

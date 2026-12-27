# À sourcer : relance le script dans `nix develop` si une commande manque (NixOS).
# Usage : . "$(dirname "$0")/tools/nix-shell-reenter.sh" python3 ffmpeg ...
if [ -z "$IN_NIX_SHELL" ] && command -v nix >/dev/null; then
	for _c in "$@"; do
		if ! command -v "$_c" >/dev/null; then
			echo "« $_c » absent : relance dans nix develop" >&2
			exec nix develop "$(dirname "${BASH_SOURCE[0]}")/.." --command "$0" "${ORIG_ARGS[@]}"
		fi
	done
fi

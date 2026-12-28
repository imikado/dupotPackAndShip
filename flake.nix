{
  description = "Pack & Ship : environnement des scripts (export, captures, itch.io, sprites)";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forAll = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in {
      devShells = forAll (pkgs: {
        default = pkgs.mkShell {
          packages = with pkgs; [
            godot_4_7                              # doit correspondre aux modèles d'export (4.7.2.stable)
            (python3.withPackages (p: [ p.pillow ])) # warehouseSprites.py, generate_icons.py, generate_itchio.sh
            ffmpeg                                 # generate_media.sh (GIF)
            zip                                    # export_html5.sh
            podman                                 # export_snap.sh (image officielle de snapcraft)
            squashfsTools                          # export_snap.sh (contrôle du .snap)
          ];
          # godot du shell, prioritaire sur celui du système ou de ~/apps
          shellHook = ''
            export GODOT="$(command -v godot)"
          '';
        };
      });
    };
}

#!/usr/bin/env bash
# Tests unitaires : ./run_tests.sh [filtre sur le nom du fichier]
# (NixOS : nix develop --command ./run_tests.sh)
cd "$(dirname "$0")"
exec godot --headless --path . res://tests/TestRunner.tscn -- "$@"

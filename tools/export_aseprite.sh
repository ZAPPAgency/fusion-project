#!/usr/bin/env bash
# Réexporte tous les fichiers .aseprite de assets/ en PNG, puis reconstruit les animations Godot.
#
# Chaque tag d'un fichier .aseprite devient une bande horizontale <tag>.png dans le même dossier
# (ex. le tag "Idle" de assets/sprites/aldric/aldric.aseprite → assets/sprites/aldric/Idle.png).
#
# Usage : tools/export_aseprite.sh            (depuis la racine du projet)
#         tools/export_aseprite.sh <fichier.aseprite>...   (seulement ces fichiers)
# Variables : ASEPRITE et GODOT pour changer le chemin des exécutables,
#             OUT_DIR pour exporter ailleurs (vérification) sans toucher au projet ni à Godot.
set -euo pipefail
cd "$(dirname "$0")/.."

ASEPRITE="${ASEPRITE:-/Applications/Aseprite.app/Contents/MacOS/aseprite}"
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"

if [ $# -gt 0 ]; then
	files=("$@")
else
	files=()
	while IFS= read -r f; do files+=("$f"); done < <(find assets -name "*.aseprite" | sort)
fi

for file in "${files[@]}"; do
	dir="${OUT_DIR:-$(dirname "$file")}"
	mkdir -p "$dir"
	count=$("$ASEPRITE" -b "$file" --script-param dir="$dir" --script tools/aseprite/export_strips.lua | wc -l)
	echo "$file → $((count)) bandes"
done

if [ -z "${OUT_DIR:-}" ]; then
	"$GODOT" --headless --path . --import > /dev/null 2>&1
	"$GODOT" --headless --path . -s tools/build_sprite_frames.gd 2>&1 | grep -E "sprite_frames|ERREUR" || true
fi

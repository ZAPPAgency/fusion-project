#!/usr/bin/env bash
# Réexporte tous les fichiers .aseprite de assets/ en PNG, puis reconstruit les ressources Godot.
#
# - Sprites : chaque tag devient une bande horizontale <tag>.png dans le même dossier
#   (ex. le tag "idle" de assets/sprites/aldric/aldric.aseprite → assets/sprites/aldric/idle.png),
#   calque "glow" à part (<tag>_glow.png), repères du calque "#markers" dans markers.json,
#   puis tools/build_sprite_frames.gd refait les animations.
# - Tilesets (assets/tilesets/<nom>.aseprite + <nom>.json) : <nom>.png, <nom>_n.png (relief),
#   tiles de bord composées (tools/aseprite/export_tileset.lua), puis tools/build_tileset.gd
#   refait <nom>.tres.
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
	if [[ "$file" == assets/tilesets/* ]]; then
		"$ASEPRITE" -b "$file" --script-param dir="$dir" --script tools/aseprite/export_tileset.lua > /dev/null
		echo "$file → tileset + relief"
	else
		count=$("$ASEPRITE" -b "$file" --script-param dir="$dir" --script tools/aseprite/export_strips.lua | wc -l)
		echo "$file → $((count)) bandes"
	fi
done

if [ -z "${OUT_DIR:-}" ]; then
	"$GODOT" --headless --path . --import > /dev/null 2>&1
	"$GODOT" --headless --path . -s tools/build_sprite_frames.gd 2>&1 | grep -E "sprite_frames|ERREUR" || true
	"$GODOT" --headless --path . -s tools/build_tileset.gd 2>&1 | grep -E "tileset|ERREUR" || true
fi

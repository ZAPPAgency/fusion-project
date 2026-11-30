# Fusion Project

**Fusion Project** (nom provisoire) : RPG tour par tour en pixel art, dans un univers médiéval-fantasy. Les combats se jouent au timing : appuie au moment de l'impact pour renforcer tes coups, pare ou esquive ceux des ennemis.

**Jouer dans le navigateur : https://zappagency.github.io/fusion-project/**

## Commandes

| Action | Clavier | Manette |
|---|---|---|
| Se déplacer | ZQSD (AZERTY) / WASD (QWERTY) / flèches | Stick gauche / croix |
| Valider, attaquer au bon moment | Espace / Entrée | A |
| Retour | Échap | B |
| Parade | E | RB |
| Esquive | A (AZERTY) / Q (QWERTY) | LB |
| Menu | Tab | Start |
| Changer de héros sur la carte | R | Y |
| Plein écran | F11 (Ctrl+Cmd+F sur Mac) | — |

En combat : F1 change la difficulté, F2 calibre la latence.

### À la souris

- **Carte** : clic pour aller à un endroit (le héros contourne les obstacles), bouton maintenu pour suivre le curseur, clic sur un personnage ou un coffre pour y aller et interagir. Boutons « Héros » et « Menu » en haut à droite.
- **Menus** : survoler sélectionne, clic gauche choisit, clic droit revient en arrière.
- **Combat** : clic sur une action puis sur un ennemi ; au bon moment, clic gauche pour attaquer ou parer, clic droit pour esquiver.

## Développement

- Moteur : Godot 4.8 (GDScript).
- Tests : `godot --headless --path . -s addons/gut/gut_cmdln.gd`.
- Chaque push sur `main` relance les tests et republie la version web (voir `.github/workflows/pages.yml`).
- Crédits des graphismes : `assets/CREDITS.md`.

## Retoucher les graphismes (Aseprite)

Les sprites et icônes ont leur source dans un fichier `.aseprite` rangé avec leurs PNG (ex. `assets/sprites/aldric/aldric.aseprite`). Chaque tag est une animation.

1. Ouvrir le `.aseprite` dans Aseprite, retoucher, enregistrer. Ne pas renommer les tags : un tag `Idle` produit `Idle.png`, que lit `sprite.json`.
2. Lancer `tools/export_aseprite.sh` : réécrit les PNG de chaque tag et `durations.json`, puis reconstruit les `sprite_frames.tres`.

La durée de chaque image se règle dans Aseprite (clic droit sur une image de la timeline → Frame Properties, ou plusieurs images sélectionnées à la fois). C'est elle que le jeu utilise, QTE compris : le délai avant l'image d'impact (`impact_frame` dans `sprite.json`) suit les durées. Tenir l'image d'armement plus longtemps rend une attaque plus lisible, passer vite sur le geste la rend plus nerveuse. Dans `sprite.json`, `"speed"` accélère ou ralentit une animation entière (ex. `1.4`), et `"fps"` ne sert qu'aux animations sans fichier Aseprite.

Ne pas modifier les PNG directement : le prochain export les écraserait. Pour importer un nouveau pack en bandes PNG, voir `tools/aseprite/import_strips.lua`.

## Changer le nom du jeu

Le nom provisoire est « Fusion Project ». Pour mettre le nom définitif :

1. Dans `project.godot`, changer `config/name` (section `[application]`). C'est la seule source : écran titre, titre de la fenêtre et de la page web la lisent.
2. Mettre à jour le titre en haut de ce README.
3. Si le dépôt GitHub est renommé, mettre à jour le lien « Jouer dans le navigateur » ci-dessus (l'adresse GitHub Pages suit le nom du dépôt).

Attention : sur ordinateur, Godot range les sauvegardes et réglages dans un dossier qui porte ce nom (`~/Library/Application Support/Godot/app_userdata/<nom>` sur Mac). Après un renommage, les anciennes sauvegardes ne sont plus vues : déplacer ce dossier pour les garder.

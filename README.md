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
| Effets du décor (qualité) | F3 | — |
| Lancer / arrêter la pluie | F4 | — |
| Avancer l'heure de 3 h | F5 | — |
| Panneau de l'heure (curseur, vitesse) | F6 | — |

En combat : F1 change la difficulté, F2 calibre la latence.

### À la souris

- **Carte** : clic pour aller à un endroit (le héros contourne les obstacles), bouton maintenu pour suivre le curseur, clic sur un personnage ou un coffre pour y aller et interagir. Boutons « Héros » et « Menu » en haut à droite.
- **Menus** : survoler sélectionne, clic gauche choisit, clic droit revient en arrière.
- **Combat** : clic sur une action puis sur un ennemi ; au bon moment, clic gauche pour attaquer ou parer, clic droit pour esquiver.

## Pêche

- **La canne** : Firmin le pêcheur, au bord de la mare du village, la donne à la première visite (`world/npc.gd`, `fisherman`). Ensuite, il rachète les poissons et ouvre le carnet de pêche.
- **Pêcher** : avec la canne, un « ! » apparaît au bord de l'eau le plus proche (`world/fishing_spot.gd`). Espace (ou clic) lance la ligne vers le large ; l'ombre la plus proche du bouchon vient goûter l'appât. Le bouchon tremble d'abord (faux départs : ne pas tirer), puis plonge : Espace aussitôt pour ferrer. Le ferrage est jugé comme une attaque en combat (`TimingJudge`, calibration de latence comprise). Trop tôt ou trop tard, le poisson s'échappe. Échap ou un déplacement remonte la ligne. Partie de pêche : `world/fishing_session.gd` ; fenêtre de prise : `ui/catch_popup.gd`.
- **Les poissons** : 8 espèces (`data/fish/*.tres`, classe `FishData`), communes à légendaires, avec les couleurs de rareté des cartes. Chaque espèce a ses lieux (`places`), ses moments de la journée (`hours`) et sa météo (`weather` : par tous les temps, plus fréquente ou seulement sous la pluie). Plus elle est rare, plus la fenêtre pour ferrer est courte (`bite_window_ms`), plus il y a de faux départs (`nibbles`), plus elle soigne et plus elle se vend cher. L'Ombre de lune (légendaire) ne nage que dans la rivière, la nuit, sous la pluie, et jamais deux à la fois.
- **Dans l'eau** : chaque point d'eau (cases d'eau reliées ; un pont coupe la rivière) garde 3 à 6 silhouettes (`world/fish_pond.gd`, `world/fish.gd`), tirées selon le lieu, l'heure et la pluie (`world/fish_table.gd`). Elles nagent, fuient quand le héros marche tout près du bord, et sont remplacées 20 à 40 s après une prise ou une fuite. L'ombre (`fx/shaders/fish_shadow.gdshader`) n'apparaît que sur l'eau peinte, jamais dans les flaques de pluie ; elle ondule avec les vagues, s'estompe sous la pluie, et les poissons rares ont des paillettes dorées.
- **Ce que deviennent les poissons** : ce sont des objets. Ils se mangent crus (menu Objets, en combat comme sur la carte), se revendent au pêcheur et sont notés dans l'onglet « Carnet de pêche » du menu (espèces vues, nombre pêché, où et quand les trouver). Ils portent déjà les valeurs de la future cuisine (groupe « Cuisine » de `FishData`, voir `docs/cuisine.md`).
- **Graphismes** : silhouettes `assets/props/poisson` (`tools/aseprite/gen/poisson.lua`), canne et bouchon `assets/props/canne` (`tools/aseprite/gen/canne.lua`). La ligne est dessinée en code.

## Développement

- Moteur : Godot 4.8 (GDScript).
- Tests : `godot --headless --path . -s addons/gut/gut_cmdln.gd`.
- Chaque push sur `main` relance les tests et republie la version web (voir `.github/workflows/pages.yml`).
- Crédits des graphismes : `assets/CREDITS.md`.

## Retoucher les graphismes (Aseprite)

Les sprites et icônes ont leur source dans un fichier `.aseprite` rangé avec leurs PNG (ex. `assets/sprites/aldric/aldric.aseprite`). Chaque tag est une animation.

1. Ouvrir le `.aseprite` dans Aseprite, retoucher, enregistrer. Ne pas renommer les tags : un tag `idle` produit `idle.png`, que lit `sprite.json`. Les tags sont en anglais, en minuscules avec des `_` (`take_hit`, `blow_candle`).
2. Lancer `tools/export_aseprite.sh` : réécrit les PNG de chaque tag et `durations.json`, puis reconstruit les `sprite_frames.tres`.

La durée de chaque image se règle dans Aseprite (clic droit sur une image de la timeline → Frame Properties, ou plusieurs images sélectionnées à la fois). C'est elle que le jeu utilise, QTE compris : le délai avant l'image d'impact (`impact_frame` dans `sprite.json`) suit les durées. Tenir l'image d'armement plus longtemps rend une attaque plus lisible, passer vite sur le geste la rend plus nerveuse. Dans `sprite.json`, `"speed"` accélère ou ralentit une animation entière (ex. `1.4`), et `"fps"` ne sert qu'aux animations sans fichier Aseprite.

Ne pas modifier les PNG directement : le prochain export les écraserait. Pour importer un nouveau pack en bandes PNG, voir `tools/aseprite/import_strips.lua`.

### Décors

Sapins, lanternes et maisons : `assets/props/<décor>/<décor>.aseprite`, exportés comme les sprites (un tag = une bande de PNG).
- Calque `glow` : ce qui brille (flamme, fenêtres, enseigne). Il est exporté à part (`<tag>_glow.png`) et le jeu le dessine en couleurs > 1, pour qu'il rayonne avec le glow.
- Calques dont le nom commence par `#` : jamais exportés en image (repères, croquis). Le calque caché `#markers` place des repères en aplats de couleur pure sur la 1re image de chaque tag : bleu `#0000ff` = fenêtre, rouge `#ff0000` = haut du conduit de cheminée, vert `#00ff00` = pied, jaune `#ffff00` = porte. L'export les écrit dans `markers.json` ; le jeu y lit où allumer les fenêtres et d'où sort la fumée. Déplacer une fenêtre dans le dessin = déplacer son aplat bleu, puis réexporter.
- `sapin` : tags `light` (village) et `dark` (forêt), 6 tailles chacun. Chaque sapin d'une carte prend l'image dont la hauteur est la plus proche de son `height`.
- `lanterne` : 4 images pour la flamme qui bouge.
- `maison` : un tag par modèle et couleur de toit (`<modèle>_red`, `_green`, `_blue`), choisi par `model`, `roof` et `mirrored` sur chaque maison de la carte. Les 3 premières images (`house_red`, `house_green`, `inn_blue`) sont dessinées à la main ; `tools/aseprite/gen/maison_models.lua` fabrique les autres modèles (`small`, `long`, `two_storey`, `gable`) à partir de morceaux de la première et réécrit les repères `#markers`. Retoucher les 3 maisons d'origine puis relancer ce script fait suivre tous les modèles.

Garder les pieds des objets au même endroit dans l'image (bas du cadre moins 3 à 5 pixels) : c'est le point posé sur la carte, et les collisions, la lumière et la fumée sont placées par rapport à lui.

### Sol des cartes

Les cartes se peignent en tiles de 32 px dans l'éditeur (`Ground`, tileset `assets/tilesets/valbrune_tiles`), mais le jeu ne montre pas la grille : au chargement, le sol est redessiné une fois par `fx/shaders/ground_paint.gdshader` (`world/ground_painter.gd`).
- Bords arrondis et ondulés, chemins de largeur variable, herbe qui dépasse en brins sur la terre, transitions tramées entre deux terres, rives arrondies (l'eau ne s'écarte jamais de plus de 13 px du bord des cases : on ne marche pas sur de l'eau dessinée), grandes taches de teinte tramées.
- Pour un chemin ou une rive qui tourne, peindre des cases en escalier (toujours reliées par un côté, pas seulement par un coin) : l'arrondi fait la courbe. Un chemin d'une case reste continu.
- Réglages par terrain dans le bloc `"paint"` du `.json` du tileset (priorité à un bord, ondulation, teintes, taille des taches de texture `patch` : plus grand = sol plus uni). Les dalles (`grid`) gardent exactement le dessin de la carte ; murs et pont ne sont jamais recouverts.
- Détails semés (`world/ground_decor.gd`) : cailloux, pierres plates, touffes, fleurs, trèfle, feuilles mortes, champignons, brindilles, terre nue. Dessins : `assets/props/sol/sol.aseprite` (une image = une variante, générés par `tools/aseprite/gen/sol.lua`) ; densités par terrain dans le bloc `"decor"` du `.json`. Ils évitent les maisons, le pied des objets et les bords de terrain. Les touffes et les fleurs se couchent au vent comme les arbres (`fx/shaders/grass_sway.gdshader`, même vent `wind_strength`).
- Aperçu sans lancer le jeu : `Godot --path . -s tools/preview_ground.gd -- --map=res://world/maps/village.tscn --out=<dossier>` (options `--at=x,y`, `--hour=`, `--wet=1`).

### Tiles des cartes

Source : `assets/tilesets/valbrune_tiles.aseprite`, décrit par `valbrune_tiles.json` (même nom), toutes les cases en 32×32.
- Calque `couleur` : ce qu'on voit. Calque `relief` (caché) : la hauteur en gris, clair = haut. L'export en tire une normal map, et c'est grâce à elle que la lumière des lanternes accroche les pavés, les briques ou l'herbe.
- Ligne 1 : les tiles posées dans les cartes. Ne pas déplacer ses colonnes, les cartes y renvoient.
- Lignes 2 à 4 : les variantes de chaque tile. Le jeu les répartit seul sur les cartes au chargement.
- Ligne 5 : les 8 pièces de frange (N, E, S, O, puis les coins NE, SE, SO, NO), en masque blanc. Elles découpent les bords où l'herbe ou le sous-bois débordent sur la terre et l'eau.
- Ligne 6 : les 8 pièces d'ombre de contact, posées au pied des murs et le long des berges.

`tools/export_aseprite.sh` compose toutes les tiles de bord à partir de ces pièces, puis reconstruit `valbrune_tiles.tres`. Retoucher l'herbe ou une pièce suffit : toutes les transitions suivent. Les règles (quel terrain déborde sur lequel, quelles colonnes bloquent le passage) sont dans le `.json`. Les cartes elles-mêmes ne changent pas : variantes, bords et ombres sont posés au chargement (`world/ground_dressing.gd`), sans toucher aux collisions.

### Jour, nuit, lumière et forêt

- Heure du jour : `autoload/day_cycle.gd` (une journée = 16 min, F5 avance de 3 h, F6 ouvre un panneau avec un curseur 0–24 h et les vitesses pause / x1 / x10 / x60). Tout ce qui dépend de l'heure lit `DayCycle.hour` et `DayCycle.day` : un saut d'heure se répercute partout. La teinte de chaque lieu (`ambience` d'une carte = sa couleur de nuit) passe à l'aube dorée, au jour, au crépuscule ; les lampes faiblissent le jour ; brume, voile, eau et ciel du combat suivent. La pluie coupe les rayons et forcit le vent.
- Village (`world/maps/village.tscn`, 48×30 cases) : 22 maisons de 6 modèles (petite, normale, longue, à étage, pignon sur rue, auberge), 3 couleurs de toit, certaines retournées, le long de deux rues et d'une place pavée ; forge au sud, mare au sud-est.
- Maisons habitées (`world/props/house.tscn`, `house.gd`) : le soir, chaque maison allume sa bougie à son heure, ses fenêtres s'éclairent et dessinent au sol une tache de lumière chaude qui vacille (`assets/props/fenetre_sol`, ajoutée au sol sans vraie lumière), avec une lueur de bougie derrière les vitres (`assets/props/halo_bougie`) ; puis elle s'éteint quand ses habitants se couchent. Les heures se règlent dans l'inspecteur (groupe « Horaires » : plages d'allumage et de coucher, variation d'un jour à l'autre, lève-tôt) et sont tirées pour chaque maison d'après sa position (ou `schedule_seed`) : le village s'éteint fenêtre par fenêtre. Intensités, couleurs et durées dans le groupe « Lumière » ; `interior_light` ajoute une vraie lumière qui éclaire le relief du sol (coûteuse : réservée à quelques maisons, les autres n'ont que de fausses lumières). Signaux `house_lit` et `lights_out` pour brancher des sons.
- Ombres des habitants : sur certaines maisons (groupe « Habitant », `inhabitant`), on devine dans la tache de lumière au sol l'ombre de quelqu'un derrière la fenêtre : un habitant qui mange à table (`EAT`), et à l'heure du coucher un habitant qui se penche et souffle la bougie (`EAT` et `CANDLE`) : la flamme vacille, puis la tache, les fenêtres et la lumière de la maison s'éteignent (signal `candle_blown`). Fausse ombre : les poses sont des images de `assets/props/fenetre_sol` (tags `eat`, `blow_candle`), choisies par `silhouette_window`.
- Fumée des cheminées (`world/props/chimney_smoke.gd`, bouffées `assets/props/fumee`) : elle suit le feu du foyer de chaque maison, léger ou absent le jour (feu de cuisine chez certaines), fort le soir, qui retombe en braises après le coucher (un filet de fumée la nuit) et que les lève-tôt raniment. Grise le jour, gris-bleu de lune la nuit pour rester lisible, chaude juste au-dessus du feu. Réglages dans le groupe « Fumée » de chaque maison.
- Forge (`world/props/forge.tscn`) : fourneau (`forge_furnace.gd`, `assets/props/forge`), enclume et tas de bois (`forge_prop.gd`, `assets/props/atelier`), épée chauffée au rouge (`hot_sword.gd`, `assets/props/epee_chaude`) et Gorm le forgeron (`world/blacksmith.gd`, `assets/props/forgeron`). Entre deux clients, Gorm frappe l'épée (étincelles `assets/props/etincelles` et éclair à chaque coup), va chercher du bois, le jette dans le feu qui s'intensifie puis redescend, et retourne à l'enclume ; nombre de coups, pauses et allure varient. Il travaille de 7 h à 21 h (`work_hours`) ; la nuit il est rentré chez lui et la forge reste en braises. Le foyer est une lumière chaude qui vacille. Réglages dans l'inspecteur (groupe « Routine » du forgeron, « Feu » du fourneau, « Coups de marteau » de l'enclume) ; les points où il se tient sont les Marker2D de la scène. Signaux pour le son : `hammer_hit`, `wood_added` (forgeron), `fire_boosted` (fourneau).
- Rayons de soleil ou de lune en biais (`fx/shaders/mist.gdshader`) et, en forêt, taches de lumière à travers les feuilles (`fx/shaders/canopy_light.gdshader`).
- Arbres : sapins (`assets/props/sapin`) et feuillus, chênes et hêtres (`assets/props/arbre`, `world/props/leafy_tree.gd`). Ils se balancent au vent, leurs feuilles frémissent (`fx/shaders/tree_sway.gdshader`), et ils pâlissent quand le héros passe derrière (`world/props/foliage.gd`).
- Animaux : écureuils, lapins, daims (`assets/props/{ecureuil,lapin,daim}`, `world/critter.gd`). Ils flânent, broutent, filent en travers du chemin et fuient le héros ; `world/critter_spawner.gd` en garde quelques-uns autour de lui (nombre par lieu dans `Atmosphere.PRESETS`, `critters`). Les écureuils ne sortent que le jour.
- Oiseaux : petits groupes de moineaux et de mésanges au bord de l'eau (`assets/props/oiseau`, généré par `tools/aseprite/gen/oiseau.lua` ; `world/bird.gd`, `world/bird_flock.gd`). Ils picorent, boivent face à l'eau et sautillent sur la rive, sans jamais se poser sur l'eau peinte. Quand le héros approche (`BirdFlock.ALARM_DISTANCE`), le plus proche s'envole et les autres suivent en cascade, avec un froissement d'ailes (`AudioManager.play_wings`). En vol, ils passent au-dessus des toits et des arbres, et leur reflet suit dans l'eau. `CritterSpawner` pose les groupes au chargement, loin du héros. Après un envol, un autre groupe revient en vol 30 à 60 s plus tard, ailleurs sur la rive. Ils partent le soir et il en reste moins sous une forte averse. Nombre de groupes par lieu : `bird_flocks` dans `Atmosphere.PRESETS`.
- Feuilles qui tombent (forêt) : le vent détache de temps en temps une feuille d'un chêne ou d'un hêtre proche du héros (`world/leaf_fall.gd`, `world/falling_leaf.gd` ; sprites `assets/props/feuille`, générés par `tools/aseprite/gen/feuille.lua`). Elle tombe en tournoyant, se balance et dérive avec le vent, et son ombre fonce à mesure qu'elle approche du sol. Posée au sol, elle s'efface après 25 à 45 s. Dans l'eau, un petit rond s'élargit au contact, puis elle suit le courant : elle longe les rives, passe sous le pont (cachée dessous) et quitte la carte à l'embouchure. Le courant (`world/river_flow.gd`) va vers le bord indiqué par `river_downstream` sur la carte (`GameMap` ; vers l'est en forêt) et suit les méandres de la rivière ; l'eau qui n'y mène pas (une mare) est dormante. Feuilles par minute : `fallen_leaves` dans `Atmosphere.PRESETS` ; il en tombe plus quand le vent forcit (pluie), moitié moins en qualité basse, et 24 au plus à la fois.

### Eau, pluie et reflets

- Météo : `autoload/weather.gd`. Dehors (village, forêt), des averses espacées (4 à 8 min d'éclaircie) viennent et repartent toutes seules (durées en haut du fichier) ; sous la pluie le sol se mouille. Une courte averse ne fait que l'assombrir : les petites flaques apparaissent après une trentaine de secondes de pluie, à partir d'une humidité `PUDDLE_START` (`fx/shaders/surface.gdshaderinc`), puis sèchent. F4 force la pluie. La pluie continue en combat.
- Eau : `fx/shaders/water.gdshader`, posé sur les tiles d'eau par `tools/build_tileset.gd` (vagues, paillettes de lune, ronds de pluie ; la lumière des lanternes suit les vagues).
- Flaques et sol mouillé : `fx/shaders/puddles.gdshader`. Les flaques se forment sur les terrains `puddles` du `.json` du tileset (terre, chemins, dalles), jamais à l'intérieur.
- Reflets : `fx/reflection.gd`. Le joueur, les ennemis et les objets proches d'une eau ou d'un sol à flaques s'y reflètent, retournés et ondulants. Un objet dessiné en code doit avoir `draw_body(canvas)` pour avoir un reflet.
- Ce qui est commun aux trois shaders (masque eau / flaques de la carte, forme des flaques, ronds de pluie) est dans `fx/shaders/surface.gdshaderinc`.

La brume (`fx/shaders/mist.gdshader`) et les effets d'écran (flou de profondeur et voile de distance, `fx/shaders/hd2d_screen.gdshader`) se règlent par lieu dans `Atmosphere.PRESETS` (`fx/atmosphere.gd`).

## Changer le nom du jeu

Le nom provisoire est « Fusion Project ». Pour mettre le nom définitif :

1. Dans `project.godot`, changer `config/name` (section `[application]`). C'est la seule source : écran titre, titre de la fenêtre et de la page web la lisent.
2. Mettre à jour le titre en haut de ce README.
3. Si le dépôt GitHub est renommé, mettre à jour le lien « Jouer dans le navigateur » ci-dessus (l'adresse GitHub Pages suit le nom du dépôt).

Attention : sur ordinateur, Godot range les sauvegardes et réglages dans un dossier qui porte ce nom (`~/Library/Application Support/Godot/app_userdata/<nom>` sur Mac). Après un renommage, les anciennes sauvegardes ne sont plus vues : déplacer ce dossier pour les garder.

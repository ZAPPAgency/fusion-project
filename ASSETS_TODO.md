# Assets du village vivant (ticket #1)

Assets créés en Aseprite par script Lua (`tools/aseprite/gen/`), source `.aseprite` versionnée
à côté de son export. Pour retoucher : ouvrir le `.aseprite`, modifier, enregistrer, puis
`tools/export_aseprite.sh <fichier.aseprite>`. Relancer le script Lua **écrase** les retouches
faites à la main (il recrée le fichier).

Export : une bande PNG horizontale par tag (`<tag>.png`, `<tag>_glow.png` pour le calque `glow`),
durées dans `durations.json`, repères du calque `#markers` dans `markers.json`.

Auto-évaluation : **ok** = utilisable tel quel ; **à retoucher** = lisible en jeu mais mérite
une passe à la main.

| Fichier | Taille (px) | Images | Durée par image | Description | Auto-évaluation |
|---|---|---|---|---|---|
| `assets/props/fenetre_sol/fenetre_sol.aseprite` — tag `lit` | 32×18 | 1 | 200 ms | Tache de lumière d'une fenêtre au sol, en perspective (part du pied du mur et s'élargit), ombre des croisillons, bord lointain tramé. Calques `tache`, `croisillons`, `silhouette`. Script : `fenetre_sol.lua`. | ok |
| `assets/props/halo_bougie/halo_bougie.aseprite` — tag `flicker` | 12×10 | 3 | 110 / 150 / 90 ms | Lueur d'une bougie derrière une vitre (taille d'une fenêtre, croisillon épargné), qui grandit, se décale et faiblit. Posée sur chaque fenêtre allumée. Script : `halo_bougie.lua`. *Prévu à 16×16 dans le plan : ramené à la taille exacte des fenêtres pour ne pas déborder sur le mur.* | ok |
| `assets/props/maison/maison.aseprite` — calque `#markers` | 128×132 | 16 | — | Repères de toutes les maisons : fenêtres, conduit de cheminée, pied, porte, emprise au sol. Écrits par `maison_models.lua`. | ok |
| `assets/props/maison/maison.aseprite` — tags `small_*`, `long_*`, `two_storey_*`, `gable_*`, `house_blue` | 128×132 (canevas agrandi de 32 lignes en haut, pied en 64, 127) | 1 chacun, 13 nouveaux | — | Nouveaux modèles assemblés à partir de la maison d'origine (poteaux, travées, porte, toiture, cheminée), toits rouges, verts et bleus aux couleurs des maisons d'origine : petite (1 fenêtre, 52 px), longue (3 fenêtres, 108 px), à étage (4 fenêtres), pignon sur rue (triangle à colombages, lucarne). Script : `maison_models.lua`. | ok (raccords de tuiles visibles de près sur les toits élargis) |
| `assets/props/fumee/fumee.aseprite` — tag `puff` | 20×20 | 8 | 150 ms (le jeu choisit l'image d'après l'âge de la bouffée) | Bouffée de cheminée, de la naissance (petite, dense) à la dissipation (large, trouée). Gris très clairs ombrés en bas à droite : le jeu la teinte selon l'heure. Script : `fumee.lua`. | à retoucher (formes un peu régulières ; tient en jeu) |
| `assets/props/forge/forge.aseprite` — tags `fire`, `fire_strong`, `embers` | 48×56 | 6 / 6 / 4 | 110 / 80 / 260 ms | Fourneau de pierre vu de trois-quarts, hotte et conduit, bouche voûtée. Feu normal, feu attisé (flammes qui lèchent la voûte), braises de nuit. Calques `pierre`, `glow` (braises et flammes), `#markers` (pied, emprise, bouche, conduit). Script : `forge.lua`. | ok |
| `assets/props/atelier/atelier.aseprite` — tags `anvil`, `anvil_hammer`, `woodpile` | 32×24 | 1 chacun | — | Enclume sur sa souche (avec ou sans le marteau posé), tas de bûches vues par le bout. Calques `couleur`, `#markers` (pied, emprise, dessus de l'enclume). Script : `atelier.lua`. | ok |
| `assets/props/epee_chaude/epee_chaude.aseprite` — tag `hot` | 24×8 | 4 | 160 ms | Lame sans garde chauffée au rouge, le point le plus chaud ondule. Calques `lame`, `glow` (le jeu le fait rougeoyer selon la chaleur). Script : `epee_chaude.lua`. | ok |
| `assets/props/etincelles/etincelles.aseprite` — tag `spark` | 5×5 | 3 | 80 ms (le jeu suit la vie de la particule) | Étincelle : étoile blanche → point jaune → point orange. Script : `etincelles.lua`. | ok |
| `assets/props/braises/braises.aseprite` — tag `ember` | 3×3 | 3 | 200 ms (le jeu suit la vie de la particule) | Braise qui monte du conduit : orange → point → rouge sombre. Script : `etincelles.lua`. | ok |
| `assets/props/forgeron/forgeron.aseprite` — tag `idle` | 48×48 | 4 | 260 / 240 / 260 / 240 ms | Gorm de profil, marteau à la main, respire. Calques `contour`, `bras_arriere`, `corps`, `outil`, `bras`, `bois`. Script : `forgeron.lua` (squelette et poses). | à retoucher (visage et mains à affiner) |
| `assets/props/forgeron/forgeron.aseprite` — tag `hammer` | 48×48 | 8 | 140 / 90 / 90 / 200 / 50 / 130 / 90 / 120 ms | Lève le marteau, tient en haut (anticipation), abat vite, **impact sur l'image 6 (index 5)**, rebond. La main arrière tient la pince sur l'épée. | à retoucher (bras du haut assez raide) |
| `assets/props/forgeron/forgeron.aseprite` — tag `walk` | 48×48 | 6 | 110 ms | Marche mains vides, balancement des bras, petit rebond. | à retoucher (bras avant peu visible) |
| `assets/props/forgeron/forgeron.aseprite` — tag `pick_wood` | 48×48 | 5 | 120 / 120 / 220 / 160 / 160 ms | Se penche sur le tas, saisit des bûches, se relève avec. | à retoucher |
| `assets/props/forgeron/forgeron.aseprite` — tag `walk_wood` | 48×48 | 6 | 120 ms | Marche, trois bûches dans les bras. | ok |
| `assets/props/forgeron/forgeron.aseprite` — tag `add_wood` | 48×48 | 7 | 150 / 170 / 70 / 70 / 90 / 100 / 170 ms | Élan en arrière, jette les bûches devant lui (elles volent sur 3 images, **tombent dans le feu à l'image 6, index 5**), se redresse. | à retoucher (trajectoire des bûches) |
| `assets/props/fenetre_sol/fenetre_sol.aseprite` — tag `eat` | 32×18 | 8 | 420 / 160 / 160 / 380 / 160 / 300 / 260 / 520 ms | Ombre d'un habitant assis à table dans la tache au sol (carreau de gauche) : porte la cuillère à sa bouche, mâche (la tête bouge), en boucle. Poses dessinées « dans la fenêtre » puis projetées par `fenetre_sol.lua`. Choix de lisibilité : image non retournée (tête en haut). | à retoucher (silhouette petite : la tête fait 3 px) |
| `assets/props/fenetre_sol/fenetre_sol.aseprite` — tag `blow_candle` | 32×18 | 10 | 320 / 280 / 240 / 180 / 200 / 300 / 350 / 250 / 400 / 400 ms | Ombre d'un habitant debout (carreau de droite) qui s'avance, se penche vers la flamme et souffle (**image 7, index 6** : le jeu éteint la maison à ce moment, `House.BLOW_FRAME`). | ok |
| `assets/props/sol/sol.aseprite` — tags `pebbles`, `stone_flat`, `tuft`, `flowers`, `clover`, `leaves`, `mushroom`, `twigs`, `dirt_patch` | 24×24 (centre en 12, 12) | 6 / 4 / 6 / 6 / 3 / 5 / 3 / 3 / 3 (une image = une variante) | — | Détails semés sur le sol des cartes par `world/ground_decor.gd` : cailloux seuls ou en grappe, pierres plates parfois moussues et fendues, touffes d'herbe de 3 à 13 px, bouquets de fleurs (blanc, jaune, mauve, bleu), trèfle, feuilles mortes, champignons, brindilles, terre nue. Ombre portée translucide intégrée. Script : `sol.lua`. | ok (touffes un peu claires sur l'herbe du village) |

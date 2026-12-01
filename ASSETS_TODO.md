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
| `assets/props/maison/maison.aseprite` — calque `#markers` | 128×100 | 3 | — | Repères des 3 maisons existantes : fenêtres, cheminée, pied, porte, emprise au sol. Script : `maison_markers.lua`. | ok |
| `assets/props/fumee/fumee.aseprite` — tag `puff` | 20×20 | 8 | 150 ms (le jeu choisit l'image d'après l'âge de la bouffée) | Bouffée de cheminée, de la naissance (petite, dense) à la dissipation (large, trouée). Gris très clairs ombrés en bas à droite : le jeu la teinte selon l'heure. Script : `fumee.lua`. | à retoucher (formes un peu régulières ; tient en jeu) |

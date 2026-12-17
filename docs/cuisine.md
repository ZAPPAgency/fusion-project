# Cuisine : note de conception

La cuisine n'est pas encore codée. Cette note décrit la suite prévue, pour que les poissons
pêchés aujourd'hui y servent sans changement de données.

## Ce qui existe déjà

- Chaque espèce de poisson (`data/fish/*.tres`, classe `FishData`) a un groupe « Cuisine » :
  `cook_hp`, `cook_attack`, `cook_defense`, `cook_speed`. C'est la puissance de l'ingrédient
  dans chaque stat. Elle monte avec la rareté et suit le caractère de l'espèce : le brochet,
  prédateur, donne de l'attaque ; le silure, massif, de la défense et des PV ; le vairon et la
  truite, vifs, de la vitesse ; l'Ombre de lune un peu de tout.
- Les poissons sont des objets de l'inventaire (`GameState.inventory`). Crus, ils soignent un
  peu (`heal_amount`, d'environ un tiers de potion à une grande potion).
- La revente au pêcheur (`sell_price`) fixe déjà leur valeur relative.

## Ce qu'il faudra ajouter

### Recettes

Une ressource `CookingRecipe` (`data/cooking_recipe.gd`, instances dans `data/recipes/`), sur
le modèle de `FusionRecipe` :

- `ingredients` : id d'objet → quantité (poissons, et plus tard herbes ou champignons) ;
- `gold` : coût éventuel ;
- `result` : l'`ItemData` obtenu (plat ou potion).

Les règles iront dans une classe statique `Cooking`, comme `Forge` : `can_cook(recipe)`,
`cook(recipe)` (paie depuis `GameState`, renvoie le plat ou `null`).

### Où cuisiner

Un lieu avec un feu : l'auberge (l'aubergiste propose « Cuisiner ») ou un feu de camp posé sur
les cartes (un `Interactable`, avec un menu proche de celui de la forge).

### Plats et potions

Deux familles d'`ItemData` :

- **Soins** : comme les potions, mais avec plus de PV ou des PA en plus (`heal_amount`,
  `ap_amount` existent déjà).
- **Plats de combat** : un bonus de stat pour quelques tours (`attack`, `defense` ou `speed`).
  Il faudra ajouter à `ItemData` un bonus par stat et une durée en tours.

Les deux s'utilisent depuis le menu Objets, en combat comme sur la carte. Un plat de combat
mangé sur la carte ne sert à rien : il ne sera proposé qu'en combat.

### Bonus temporaires en combat

`BattleUnit` n'a aujourd'hui que des stats fixes. Il faudra :

- une liste de bonus actifs `{stat, valeur, tours restants}` ;
- les ajouter aux stats lues par `DamageCalculator` et `TurnTimeline` ;
- décompter un tour à chaque tour de l'unité, et retirer le bonus à zéro ;
- une icône dans le HUD (`ui/battle_hud.gd`) avec les tours restants.

### Rôle de la rareté et des valeurs `cook_*`

Deux façons de s'en servir, à trancher au moment de coder :

1. **Recettes fixes** : chaque recette demande des espèces précises, et la rareté décide
   simplement quelles recettes sont accessibles.
2. **Recettes libres** : une recette demande « un poisson » et le résultat additionne les
   `cook_*` des ingrédients. Un plat fait avec un brochet donne plus d'attaque qu'avec un
   gardon. C'est plus riche, mais il faut alors un plat « instance » (comme `CardInstance`
   pour les cartes) qui retient ses valeurs, et sa sauvegarde.

La première est la plus simple à faire et à équilibrer ; la seconde peut venir ensuite sans
changer les données des poissons.

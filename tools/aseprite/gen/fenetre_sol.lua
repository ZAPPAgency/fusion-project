-- Tache de lumière qu'une fenêtre éclairée dessine au sol devant la maison
-- → assets/props/fenetre_sol/fenetre_sol.aseprite
--
-- La lumière d'un chandelier passe par la fenêtre (12×10 px sur la façade, croisillon au milieu)
-- et retombe sur le sol devant le mur : vue de trois-quarts, la tache part du pied du mur et
-- s'élargit en s'éloignant. Libertés prises pour la lisibilité en pixel art : l'image de la
-- fenêtre n'est pas retournée (le haut près du mur), et l'habitant y garde la tête en haut.
-- Ce qui se trouve entre la lumière et la fenêtre (croisillons, habitant) y fait une ombre.
--
-- Calques (tous dessinés en couleurs « de lumière » : le jeu les ajoute au sol, le noir
-- n'ajoute rien et se lit donc comme une ombre) :
--   tache        la lumière, plus forte près du mur
--   croisillons  ombre des montants de la fenêtre (noir)
--   silhouette   ombre de l'habitant (noir), une pose par image
-- Tags :
--   lit           fenêtre allumée, personne devant
--   eat           8 images : assis à table, il porte la cuillère à sa bouche, mâche (en boucle)
--   blow_candle  10 images : il s'approche, se penche vers la flamme et souffle (image 7, index 6) ;
--                 le jeu fait vaciller puis éteint la lumière à ce moment-là
--
-- Les poses sont dessinées « dans la fenêtre » (24×20, deux fois sa taille), puis projetées
-- au sol par project(). Pour retoucher : modifier le .aseprite à la main, ou les poses ici et
-- relancer :
--   aseprite -b --script tools/aseprite/gen/fenetre_sol.lua
-- puis tools/export_aseprite.sh assets/props/fenetre_sol/fenetre_sol.aseprite

local OUT = app.params.out or "assets/props/fenetre_sol/fenetre_sol.aseprite"

local W, H = 32, 18          -- taille d'une image
local TOP = 1                -- 1re ligne de la tache (juste sous le pied du mur)
local ROWS = 16              -- profondeur de la tache au sol
local NEAR, FAR = 16, 26     -- largeur près du mur, au loin
local WIN_W, WIN_H = 24, 20  -- fenêtre en « demi-pixels » (deux fois 12×10)

-- Palette : reprise des fenêtres éclairées de maison.aseprite (calque glow).
local LIGHT = { Color(0xff, 0xd2, 0x7a), Color(0xf8, 0xc4, 0x72), Color(0xf0, 0xa2, 0x4e) }
local SHADOW = Color(0, 0, 0, 255)

-- Ordre de tramage 4×4 (pour passer d'un niveau de lumière à l'autre sans dégradé lisse).
local BAYER = { { 0, 8, 2, 10 }, { 12, 4, 14, 6 }, { 3, 11, 1, 9 }, { 15, 7, 13, 5 } }

-- Point de la fenêtre (u, v en demi-pixels, v = 0 en haut) éclairant le pixel (x, y) au sol,
-- ou nil hors de la tache.
local function project(x, y)
  local t = (y - TOP) / (ROWS - 1)
  if t < 0 or t > 1 then return nil end
  local width = NEAR + (FAR - NEAR) * t
  local u = ((x + 0.5) - W / 2) / width * WIN_W + WIN_W / 2
  -- Haut de la fenêtre près du mur : l'image reste à l'endroit (une vraie projection la
  -- retournerait), bien plus lisible pour deviner l'habitant.
  local v = t * (WIN_H - 1)
  if u < 0 or u >= WIN_W then return nil end
  return u, v, t
end

-- Croisillons : montant vertical et traverse (un peu affinés : au sol, l'ombre s'élargit).
local function on_bars(u, v)
  return (u >= 11 and u < 13) or (v >= 8 and v < 9.5)
end

-- Niveau de lumière (1 = fort, 3 = faible) au pixel, tramé ; 0 = rien (bords qui s'estompent).
local function light_level(x, y, u, t)
  local edge = math.min(u, WIN_W - u) / 3          -- bords latéraux adoucis
  local fade = t * 2.7 + (1 - math.min(edge, 1)) * 1.4
  local threshold = BAYER[y % 4 + 1][x % 4 + 1] / 16
  local level = math.floor(fade + threshold) + 1
  return level > 3 and 0 or level
end

-- Formes de base, dans la fenêtre (u de 0 à 24, v de 0 à 20, v = 0 en haut).
local function ellipse(u, v, cu, cv, ru, rv)
  return ((u - cu) / ru) ^ 2 + ((v - cv) / rv) ^ 2 <= 1
end

local function capsule(u, v, u0, v0, u1, v1, r)
  local du, dv = u1 - u0, v1 - v0
  local t = math.max(0, math.min(1, ((u - u0) * du + (v - v0) * dv) / (du * du + dv * dv)))
  return (u - u0 - du * t) ^ 2 + (v - v0 - dv * t) ^ 2 <= r * r
end

-- Habitant vu de dos ou de profil derrière la vitre : tête, cou, épaules arrondies, buste.
local function person(u, v, head_u, head_v, lean)
  local shoulder_v = head_v + 4
  return ellipse(u, v, head_u, head_v, 3.1, 3.4)
    or capsule(u, v, head_u + lean * 0.3, head_v + 2, head_u + lean * 0.6, shoulder_v, 1.4)
    or (ellipse(u, v, head_u + lean, shoulder_v + 4, 6.2, 4.8) and v >= shoulder_v)
    or (v >= shoulder_v + 3 and math.abs(u - head_u - lean) <= 6.0)
end

-- Repas : assis à table, il porte la cuillère à sa bouche ; hand = position de la main.
local function eating(hand_u, hand_v, nod)
  return function(u, v)
    local head_u, head_v = 6, 10 + nod
    local elbow_u, elbow_v = 13.5, (15 + hand_v) / 2 + 2.5
    return person(u, v, head_u, head_v, 0)
      or capsule(u, v, 10, 15, elbow_u, elbow_v, 1.1)
      or capsule(u, v, elbow_u, elbow_v, hand_u, hand_v, 1.0)
      or capsule(u, v, hand_u, hand_v, hand_u - 1.2, hand_v - 2.0, 0.5)  -- cuillère
  end
end

-- Souffler la bougie : dans le carreau de droite, il se penche vers la flamme (à gauche), souffle.
local function blowing(head_u, head_v, lean, cheeks)
  return function(u, v)
    return person(u, v, head_u, head_v, lean)
      or (cheeks and ellipse(u, v, head_u - 3.4, head_v + 0.8, 1.1, 1.0))
  end
end

local POSES = {
  eat_down = eating(15, 18.5, 0),
  eat_mid = eating(13.5, 15, 0),
  eat_up = eating(9.5, 11.5, 0.5),
  eat_chew = eating(15, 18, 1),
  blow_stand = blowing(19, 6, 0, false),
  blow_step = blowing(18.5, 7, -0.5, false),
  blow_lean = blowing(17.5, 9.5, -1.5, false),
  blow_low = blowing(17, 11.5, -2.5, false),
  blow_puff = blowing(17, 11.5, -2.5, true),
}

local spr = Sprite(W, H, ColorMode.RGB)
local tache = spr.layers[1]
tache.name = "tache"
local croisillons = spr:newLayer()
croisillons.name = "croisillons"
local silhouette = spr:newLayer()
silhouette.name = "silhouette"

-- Animations : { nom, { { pose, durée en ms }, ... } }
-- Le jeu lit le moment où la bougie s'éteint dans le code (House : BLOW_FRAME = 6, l'image
-- « blow_puff ») : garder cette image au même rang si on retouche l'animation.
local ANIMS = {
  { "lit", { { nil, 200 } } },
  { "eat", {
    { "eat_down", 420 }, { "eat_mid", 160 }, { "eat_up", 160 }, { "eat_up", 380 },
    { "eat_mid", 160 }, { "eat_down", 300 }, { "eat_chew", 260 }, { "eat_down", 520 },
  } },
  { "blow_candle", {
    { "blow_stand", 320 }, { "blow_stand", 280 }, { "blow_step", 240 }, { "blow_lean", 180 },
    { "blow_low", 200 }, { "blow_low", 300 }, { "blow_puff", 350 }, { "blow_puff", 250 },
    { "blow_low", 400 }, { "blow_low", 400 },
  } },
}

local function draw_frame(frame_number, pose)
  local light = Image(W, H, ColorMode.RGB)
  local bars = Image(W, H, ColorMode.RGB)
  local shadow = Image(W, H, ColorMode.RGB)
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      local u, v, t = project(x, y)
      if u then
        local level = light_level(x, y, u, t)
        if level > 0 then
          light:drawPixel(x, y, LIGHT[level])
          if on_bars(u, v) then bars:drawPixel(x, y, SHADOW) end
          if pose and pose(u, v) then shadow:drawPixel(x, y, SHADOW) end
        end
      end
    end
  end
  spr:newCel(tache, frame_number, light, Point(0, 0))
  spr:newCel(croisillons, frame_number, bars, Point(0, 0))
  spr:newCel(silhouette, frame_number, shadow, Point(0, 0))
end

-- Toutes les images d'abord, les tags ensuite (un tag qui finit sur la dernière image
-- s'étirerait à chaque nouvelle image).
local spans = {}
local count = 0
for _, anim in ipairs(ANIMS) do
  local first = count + 1
  for _, step in ipairs(anim[2]) do
    count = count + 1
    if count > 1 then spr:newEmptyFrame() end
    draw_frame(count, step[1] and POSES[step[1]] or nil)
    spr.frames[count].duration = step[2] / 1000
  end
  spans[#spans + 1] = { anim[1], first, count }
end
for _, span in ipairs(spans) do
  local tag = spr:newTag(span[2], span[3])
  tag.name = span[1]
end

spr:saveAs(OUT)
print(OUT .. " : " .. count .. " images")

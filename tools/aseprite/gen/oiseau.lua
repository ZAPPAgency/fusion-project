-- Petits oiseaux des rives (moineau, mésange) → assets/props/oiseau/oiseau.aseprite
--
-- Images de 14×12, vue de profil tournée vers la droite (le jeu retourne), pied à la même place
-- (repère foot vert, 3 px au-dessus du bas) sur toutes les images. Oiseau posé : environ 6 px.
-- Les deux espèces ont le même dessin ; seule la palette change (une grille de lettres par
-- image, une couleur par lettre). Tags, l'un après l'autre sur la même ligne de temps :
--   <espèce>_idle    2 images : posé, coup de queue
--   <espèce>_peck    4 images : la tête plonge au sol (picorer, boire)
--   <espèce>_hop     3 images : accroupi, en l'air, retombe
--   <espèce>_takeoff 3 images : s'accroupit, ouvre les ailes, décolle (à l'envers : se pose)
--   <espèce>_fly     4 images : battement d'ailes (haut, milieu, bas, milieu)
-- avec <espèce> = sparrow (moineau : brun, calotte grise, bavette noire) ou tit (mésange :
-- calotte bleue, joue blanche, ventre jaune, dos vert olive).
-- Calques : corps, #markers (foot sur la 1re image de chaque tag).
--
--   aseprite -b --script tools/aseprite/gen/oiseau.lua
--   tools/export_aseprite.sh assets/props/oiseau/oiseau.aseprite

local OUT = app.params.out or "assets/props/oiseau/oiseau.aseprite"
local W, H = 14, 12
local FOOT = { 7, 8 }  -- pixel du pied (sur la ligne des pattes)

local function rgb(hex) return Color(hex >> 16, (hex >> 8) & 0xff, hex & 0xff) end

-- Lettres : c calotte, h joue, e œil, k bec, m bavette / bandeau, b dos, d dos sombre (raies),
-- w aile, l barre claire de l'aile, y ventre, s ventre dans l'ombre, t queue, f pattes.
-- Lumière en haut à gauche : ombres froides, clairs chauds.
local SPECIES = {
  sparrow = {
    c = rgb(0x7d7a80), h = rgb(0xd8cfbd), e = rgb(0x1d1719), k = rgb(0x3b3134), m = rgb(0x2a2226),
    b = rgb(0x9a6a3e), d = rgb(0x5a3a26), w = rgb(0x7c5234), l = rgb(0xe6d6b0),
    y = rgb(0xc9c2b4), s = rgb(0x8f8c94), t = rgb(0x4e3628), f = rgb(0xa07468),
  },
  tit = {
    c = rgb(0x3f78c8), h = rgb(0xf2efe4), e = rgb(0x1c2030), k = rgb(0x2a2e3a), m = rgb(0x22283a),
    b = rgb(0x8a9a48), d = rgb(0x5c6a3a), w = rgb(0x4a7cc0), l = rgb(0xdfe9f2),
    y = rgb(0xf0cc40), s = rgb(0xb48e3a), t = rgb(0x39588e), f = rgb(0x6a6e80),
  },
}

-- Posé, de profil.
local IDLE = {
  "..............",
  "..............",
  ".........ccc..",
  "........cchek.",
  "...ddbbbbhhh..",
  "..tdwwlwbyym..",
  ".ttdwwwwsyys..",
  "......ssss....",
  "......f.f.....",
  "..............",
  "..............",
  "..............",
}

-- Coup de queue : la queue remonte d'un pixel.
local IDLE_FLICK = {
  "..............",
  "..............",
  ".........ccc..",
  "........cchek.",
  "...ddbbbbhhh..",
  "ttddwwlwbyym..",
  "...ddwwwsyys..",
  "......ssss....",
  "......f.f.....",
  "..............",
  "..............",
  "..............",
}

-- Penché en avant, la tête descend.
local PECK_LEAN = {
  "..............",
  "..............",
  "..............",
  ".tt...........",
  "..tddbbbbccc..",
  "...dwwlwbchek.",
  "....dwwwsyhm..",
  "......sssyy...",
  "......f.f.....",
  "..............",
  "..............",
  "..............",
}

-- Bec au sol.
local PECK_DOWN = {
  "..............",
  "..............",
  "..............",
  ".tt...........",
  "..tddbbbb.....",
  "...dwwlwbbcc..",
  "....dwwwsyccc.",
  "......sssyhhe.",
  "......f.f..mk.",
  "..............",
  "..............",
  "..............",
}

-- Bec au sol, queue plus haute (le coup de bec).
local PECK_HIT = {
  "..............",
  "..............",
  "tt............",
  ".tt...........",
  "..tddbbbb.....",
  "...dwwlwbbcc..",
  "....dwwwsyccc.",
  "......sssyhhe.",
  "......f.f..mk.",
  "..............",
  "..............",
  "..............",
}

-- Décolle : ailes levées au-dessus du dos, pattes pendantes.
local TAKEOFF_UP = {
  "....ww........",
  "....lww.......",
  ".....lww.ccc..",
  "...ddbwwcchek.",
  "..tdbbbbbhhh..",
  "..tdwwwwbyym..",
  ".....dssssy...",
  "......f.f.....",
  "..............",
  "..............",
  "..............",
  "..............",
}

-- Ailes rabattues sous le corps, juste après la poussée.
local TAKEOFF_DOWN = {
  "..............",
  ".........ccc..",
  "........cchek.",
  "..tddbbbbhhh..",
  ".tt.dbbbbyym..",
  "...dwwlwsyy...",
  "....lwwlss....",
  ".....lw.f.f...",
  "..............",
  "..............",
  "..............",
  "..............",
}

-- Vol : corps à l'horizontale, ailes en haut, au milieu, en bas.
local FLY_UP = {
  "..............",
  "....ww........",
  "....lww.......",
  ".....lww......",
  ".....dwwb.ccc.",
  "..tddbbbbchhek",
  ".ttdddbbbyym..",
  ".....ssyyys...",
  "..............",
  "..............",
  "..............",
  "..............",
}

local FLY_MID = {
  "..............",
  "..............",
  "..............",
  "..............",
  "....lwww..ccc.",
  "..tdwwwwbchhek",
  ".ttddbbbbyym..",
  ".....ssyyys...",
  "..............",
  "..............",
  "..............",
  "..............",
}

local FLY_DOWN = {
  "..............",
  "..............",
  "..............",
  "..............",
  ".........ccc..",
  "..tddbbbbchhek",
  ".ttdwwwwbyym..",
  ".....lwwyys...",
  "......lww.....",
  ".......lw.....",
  "..............",
  "..............",
}

-- Décale une grille verticalement (dy > 0 : vers le bas) ; `feet` = false efface les pattes.
local function shifted(grid, dy, feet)
  local out = {}
  for y = 1, H do
    local src = grid[y - dy]
    local row = src or string.rep(".", W)
    if feet == false then row = row:gsub("f", ".") end
    out[y] = row
  end
  return out
end

local HOP_CROUCH = shifted(IDLE, 1, false)   -- accroupi : les pattes disparaissent sous le ventre
local HOP_AIR = shifted(IDLE, -2)            -- en l'air, pattes repliées sous le corps
local HOP_LAND = shifted(IDLE, -1)

local TAGS = {
  { "idle", { IDLE, IDLE_FLICK }, { 0.7, 0.16 } },
  { "peck", { PECK_LEAN, PECK_DOWN, PECK_HIT, PECK_LEAN }, { 0.12, 0.09, 0.14, 0.12 } },
  { "hop", { HOP_CROUCH, HOP_AIR, HOP_LAND }, { 0.08, 0.08, 0.08 } },
  { "takeoff", { HOP_CROUCH, TAKEOFF_UP, TAKEOFF_DOWN }, { 0.06, 0.06, 0.06 } },
  { "fly", { FLY_UP, FLY_MID, FLY_DOWN, FLY_MID }, { 0.07, 0.06, 0.07, 0.06 } },
}
local ORDER = { "sparrow", "tit" }

local spr = Sprite(W, H, ColorMode.RGB)
local body = spr.layers[1]
body.name = "corps"
local markers = spr:newLayer()
markers.name = "#markers"
markers.isVisible = false

local function draw(grid, palette)
  local img = Image(W, H, ColorMode.RGB)
  for y = 1, H do
    local row = grid[y]
    for x = 1, W do
      local ch = row:sub(x, x)
      if ch ~= "." then
        local color = palette[ch]
        assert(color, "lettre inconnue : " .. ch)
        img:drawPixel(x - 1, y - 1, color)
      end
    end
  end
  return img
end

local frame = 0
local ranges = {}
for _, species in ipairs(ORDER) do
  local palette = SPECIES[species]
  for _, tag in ipairs(TAGS) do
    local first = frame + 1
    for i, grid in ipairs(tag[2]) do
      frame = frame + 1
      if frame > 1 then spr:newEmptyFrame() end
      spr:newCel(body, frame, draw(grid, palette), Point(0, 0))
      spr.frames[frame].duration = tag[3][i]
      if i == 1 then
        local mark = Image(W, H, ColorMode.RGB)
        mark:drawPixel(FOOT[1], FOOT[2], Color(0, 255, 0))
        spr:newCel(markers, frame, mark, Point(0, 0))
      end
    end
    table.insert(ranges, { species .. "_" .. tag[1], first, frame })
  end
end
-- Tags seulement une fois toutes les images créées (newEmptyFrame étire le dernier tag).
for _, r in ipairs(ranges) do
  local tag = spr:newTag(r[2], r[3])
  tag.name = r[1]
end
spr:saveAs(OUT)
print(OUT .. " : " .. frame .. " images, " .. #ranges .. " tags")

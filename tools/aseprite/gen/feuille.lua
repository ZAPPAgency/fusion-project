-- Feuilles qui tombent des arbres → assets/props/feuille/feuille.aseprite
--
-- Images de 8×8, feuille centrée, vue de dessus : la queue en bas à gauche, la pointe en haut
-- à droite. Trois sortes (une palette chacune, mêmes lettres) : oak (chêne, lobée, brun-roux),
-- beech (hêtre, ovale, ocre doré), green (jeune feuille verte, plus petite). Lumière en haut à
-- gauche ; le dessous de la feuille est plus pâle, nervure claire.
-- Tags, l'un après l'autre sur la même ligne de temps, pour chaque <sorte> :
--   <sorte>_fall  6 images en boucle : à plat, penchée, de profil, retournée (dessous),
--                 retournée penchée, de profil (la feuille tournoie en tombant)
--   <sorte>_rest  1 image : à plat, posée au sol ou sur l'eau
-- Calque : corps. Pas de repère : le jeu centre la feuille.
--
--   aseprite -b --script tools/aseprite/gen/feuille.lua
--   tools/export_aseprite.sh assets/props/feuille/feuille.aseprite

local OUT = app.params.out or "assets/props/feuille/feuille.aseprite"
local W, H = 8, 8

local function rgb(hex) return Color(hex >> 16, (hex >> 8) & 0xff, hex & 0xff) end

-- Lettres : l bord éclairé, b limbe, d bord dans l'ombre, v nervure, s queue.
-- Dessous (images retournées) : L, B, D, V, plus pâles et plus froids.
local SPECIES = {
  oak = {
    l = rgb(0xc07a3a), b = rgb(0x8f5228), d = rgb(0x5c3220), v = rgb(0x6a3a20), s = rgb(0x4a2a1c),
    L = rgb(0xb8906a), B = rgb(0x9a7254), D = rgb(0x6a5040), V = rgb(0xd0a880),
  },
  beech = {
    l = rgb(0xe8b84e), b = rgb(0xc08a2c), d = rgb(0x7e5622), v = rgb(0x9a6a26), s = rgb(0x5c3e1e),
    L = rgb(0xd6bc80), B = rgb(0xb49658), D = rgb(0x7a6444), V = rgb(0xeed8a0),
  },
  green = {
    l = rgb(0x6c8c44), b = rgb(0x46682e), d = rgb(0x2f4a2a), v = rgb(0x34502a), s = rgb(0x5a4424),
    L = rgb(0x8aa070), B = rgb(0x6a8456), D = rgb(0x46583e), V = rgb(0xa8bc88),
  },
}

-- À plat, dessus de la feuille.
local FLAT = {
  oak = {
    "........",
    ".....lb.",
    "...l.lbd",
    "..lblvbd",
    ".lbbvbd.",
    "..bvbbdd",
    ".svdd.d.",
    "s.......",
  },
  beech = {
    "........",
    "......l.",
    "....llbd",
    "...lbvbd",
    "..lbvbd.",
    ".lbvbd..",
    ".bvdd...",
    "s.......",
  },
  green = {
    "........",
    "........",
    ".....lb.",
    "....lvd.",
    "...lvbd.",
    "..bvbd..",
    ".sdd....",
    "........",
  },
}

-- Penchée : la feuille tourne autour de sa nervure, on n'en voit plus qu'un côté.
local TILT = {
  oak = {
    "........",
    "........",
    "......lb",
    "....lbvd",
    "...lvbd.",
    "..lvdd..",
    ".svd....",
    "s.......",
  },
  beech = {
    "........",
    "........",
    "......lb",
    ".....lvd",
    "...lbvd.",
    "..lvbd..",
    ".svd....",
    "s.......",
  },
  green = {
    "........",
    "........",
    "........",
    ".....lb.",
    "....lvd.",
    "...vbd..",
    ".sdd....",
    "........",
  },
}

-- De profil : un trait.
local EDGE = {
  oak = {
    "........",
    "........",
    "........",
    "......bd",
    "....bbd.",
    "..bbd...",
    ".sd.....",
    "s.......",
  },
  beech = {
    "........",
    "........",
    "........",
    "......bd",
    "....bbd.",
    "..bbd...",
    ".sd.....",
    "s.......",
  },
  green = {
    "........",
    "........",
    "........",
    "........",
    ".....bd.",
    "...bbd..",
    ".sbd....",
    "........",
  },
}

-- Retourne une grille de gauche à droite ; `under` = vrai : dessous de la feuille.
local function flipped(grid, under)
  local out = {}
  for y = 1, H do
    local row = grid[y]:reverse()
    if under then
      -- Le côté éclairé change de bord en retournant la feuille : on garde la lumière en haut
      -- à gauche en échangeant les bords clair et sombre.
      row = row:gsub("[lbdv]", { l = "D", b = "B", d = "L", v = "V" })
    end
    out[y] = row
  end
  return out
end

local ORDER = { "oak", "beech", "green" }

local spr = Sprite(W, H, ColorMode.RGB)
local body = spr.layers[1]
body.name = "corps"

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
  local flat, tilt, edge = FLAT[species], TILT[species], EDGE[species]
  local tags = {
    { "fall", { flat, tilt, edge, flipped(flat, true), flipped(tilt, true), flipped(edge, false) },
      { 0.16, 0.1, 0.08, 0.16, 0.1, 0.08 } },
    { "rest", { flat }, { 1.0 } },
  }
  for _, tag in ipairs(tags) do
    local first = frame + 1
    for i, grid in ipairs(tag[2]) do
      frame = frame + 1
      if frame > 1 then spr:newEmptyFrame() end
      spr:newCel(body, frame, draw(grid, palette), Point(0, 0))
      spr.frames[frame].duration = tag[3][i]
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

-- Silhouettes de poissons vues de dessus → assets/props/poisson/poisson.aseprite
--
-- Ombres sous la surface, tête à droite (le jeu les oriente selon leur nage). Gris très
-- clairs : le shader fx/shaders/fish_shadow.gdshader les teinte en ombre d'eau (plus clair =
-- ombre plus dense : le corps est plein, les nageoires plus légères).
-- Images de 24×10, poisson centré. Tags (4 images : queue au milieu, en haut, au milieu, en bas) :
--   small_swim   poisson de 10×5   gardon, vairon
--   medium_swim  poisson de 16×7   carpe, tanche, truite
--   large_swim   poisson de 24×10  brochet, silure, Ombre de lune
-- La 1re image de chaque tag sert aussi d'icône dans les menus.
-- Calque : corps.
--
--   aseprite -b --script tools/aseprite/gen/poisson.lua
--   tools/export_aseprite.sh assets/props/poisson/poisson.aseprite

local OUT = app.params.out or "assets/props/poisson/poisson.aseprite"

-- x corps, o nageoires et queue.
local PALETTE = { x = Color(0xf4, 0xf4, 0xf6), o = Color(0xb4, 0xb4, 0xbc) }

-- Dessin de chaque taille, queue au milieu ; `tail` = colonnes de la queue (qui ondule).
local SHAPES = {
  { name = "small_swim", tail = 3, rows = {
    "..........",
    "o..xxxxx..",
    ".ooxxxxxxx",
    "o..xxxxxx.",
    "..........",
  } },
  { name = "medium_swim", tail = 4, rows = {
    "................",
    "........ooo.....",
    "o...xxxxxxxxxx..",
    ".ooxxxxxxxxxxxxx",
    "o..xxxxxxxxxxxx.",
    ".....xxxxxxxx...",
    ".........oo.....",
  } },
  { name = "large_swim", tail = 6, rows = {
    ".............oooo.......",
    "o.......xxxxxxxxxx......",
    "oo...xxxxxxxxxxxxxxxx...",
    ".oo.xxxxxxxxxxxxxxxxxxx.",
    "..ooxxxxxxxxxxxxxxxxxxxx",
    "..ooxxxxxxxxxxxxxxxxxxxx",
    ".oo.xxxxxxxxxxxxxxxxxxx.",
    "oo...xxxxxxxxxxxxxxxx...",
    "o.......xxxxxxxxxx......",
    ".............oooo.......",
  } },
}

-- La queue (colonnes < tail) décalée de dy lignes : le poisson donne un coup de queue.
local function wiggle(rows, tail, dy)
  local out = {}
  local h = #rows
  for y = 1, h do
    local src = rows[y - dy]
    local head = rows[y]:sub(tail + 1)
    local back = src and src:sub(1, tail) or string.rep(".", tail)
    out[y] = back .. head
  end
  return out
end

local function draw(rows, w, h)
  local img = Image(w, h, ColorMode.RGB)
  for y = 1, h do
    for x = 1, w do
      local ch = rows[y]:sub(x, x)
      if ch ~= "." then img:drawPixel(x - 1, y - 1, PALETTE[ch]) end
    end
  end
  return img
end

-- Un .aseprite n'a qu'une taille d'image : chaque poisson est centré dans une image de 24×10
-- (le jeu tourne la silhouette autour de ce centre).
local W, H = 24, 10
local spr = Sprite(W, H, ColorMode.RGB)
local body = spr.layers[1]
body.name = "corps"
local frame = 0
local ranges = {}
for _, shape in ipairs(SHAPES) do
  local first = frame + 1
  local w, h = #shape.rows[1], #shape.rows
  for i, dy in ipairs({ 0, -1, 0, 1 }) do
    frame = frame + 1
    if frame > 1 then spr:newEmptyFrame() end
    local img = Image(W, H, ColorMode.RGB)
    img:drawImage(draw(wiggle(shape.rows, shape.tail, dy), w, h), Point((W - w) // 2, (H - h) // 2))
    spr:newCel(body, frame, img, Point(0, 0))
    spr.frames[frame].duration = 0.14
  end
  table.insert(ranges, { shape.name, first, frame })
end
for _, r in ipairs(ranges) do
  local tag = spr:newTag(r[2], r[3])
  tag.name = r[1]
end
spr:saveAs(OUT)
print(OUT .. " : " .. frame .. " images, " .. #ranges .. " tags")

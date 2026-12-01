-- Étincelles (coups de marteau) et braises (qui montent du foyer)
-- → assets/props/etincelles/etincelles.aseprite (5×5, tag spark, 3 images)
-- → assets/props/braises/braises.aseprite (3×3, tag ember, 3 images)
-- Images de particules : chaque particule passe de la 1re à la dernière image en vieillissant.
-- Le jeu les dessine en couleurs > 1 (elles brillent).
--
--   aseprite -b --script tools/aseprite/gen/etincelles.lua
--   tools/export_aseprite.sh assets/props/etincelles/etincelles.aseprite assets/props/braises/braises.aseprite

local WHITE, YELLOW, ORANGE, RED = Color(0xff, 0xf8, 0xe6), Color(0xff, 0xd2, 0x7a), Color(0xe8, 0x96, 0x3e), Color(0xc8, 0x6a, 0x2a)
local DEEP = Color(0x8a, 0x2a, 0x14)

local function make(out, size, tag_name, frames, ms)
  local spr = Sprite(size, size, ColorMode.RGB)
  spr.layers[1].name = tag_name
  for i, pixels in ipairs(frames) do
    if i > 1 then spr:newEmptyFrame() end
    local img = Image(size, size, ColorMode.RGB)
    for _, p in ipairs(pixels) do img:drawPixel(p[1], p[2], p[3]) end
    spr:newCel(spr.layers[1], i, img, Point(0, 0))
    spr.frames[i].duration = ms / 1000
  end
  local tag = spr:newTag(1, #frames)
  tag.name = tag_name
  spr:saveAs(out)
  print(out .. " : " .. #frames .. " images")
end

-- Étincelle : petite étoile blanche, puis point jaune, puis orange.
make(app.params.sparks or "assets/props/etincelles/etincelles.aseprite", 5, "spark", {
  { { 2, 2, WHITE }, { 1, 2, YELLOW }, { 3, 2, YELLOW }, { 2, 1, YELLOW }, { 2, 3, YELLOW }, { 0, 2, ORANGE }, { 4, 2, ORANGE } },
  { { 2, 2, WHITE }, { 3, 2, YELLOW }, { 2, 3, ORANGE } },
  { { 2, 2, ORANGE } },
}, 80)

-- Braise : 2×2 orange, puis un point, puis rouge sombre.
make(app.params.embers or "assets/props/braises/braises.aseprite", 3, "ember", {
  { { 1, 1, YELLOW }, { 2, 1, ORANGE }, { 1, 2, ORANGE }, { 2, 2, RED } },
  { { 1, 1, ORANGE }, { 2, 1, RED } },
  { { 1, 1, DEEP } },
}, 200)

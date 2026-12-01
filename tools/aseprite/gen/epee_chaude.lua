-- Lame d'épée chauffée au rouge, posée sur l'enclume → assets/props/epee_chaude/epee_chaude.aseprite
--
-- 24×8, lame vers la droite, soie (sans garde ni poignée : on la forge) à gauche.
-- Calques : lame (fer sombre) ; glow (le métal chaud : le jeu le fait rougeoyer plus ou moins,
-- selon qu'elle sort du feu ou refroidit). Tag : hot (4 images, le point le plus chaud ondule).
--
--   aseprite -b --script tools/aseprite/gen/epee_chaude.lua
--   tools/export_aseprite.sh assets/props/epee_chaude/epee_chaude.aseprite

local OUT = app.params.out or "assets/props/epee_chaude/epee_chaude.aseprite"
local W, H = 24, 8
local IRON, IRON_D = Color(0x3e, 0x3a, 0x37), Color(0x2c, 0x2b, 0x34)
local HEAT = { Color(0xff, 0xe9, 0xb0), Color(0xf6, 0xb8, 0x60), Color(0xe8, 0x96, 0x3e), Color(0xc8, 0x6a, 0x2a), Color(0x8a, 0x2a, 0x14) }

local spr = Sprite(W, H, ColorMode.RGB)
local lame = spr.layers[1]
lame.name = "lame"
local glow = spr:newLayer()
glow.name = "glow"
for f = 1, 4 do
  if f > 1 then spr:newEmptyFrame() end
  local base, hot = Image(W, H, ColorMode.RGB), Image(W, H, ColorMode.RGB)
  -- Soie x 2..6 (1 px), lame x 7..21 (2 px), pointe x 22.
  for x = 2, 6 do base:drawPixel(x, 4, IRON_D) end
  for x = 7, 21 do base:drawPixel(x, 3, IRON); base:drawPixel(x, 4, IRON_D) end
  base:drawPixel(22, 4, IRON)
  -- Chaleur : maximale vers le milieu de la lame, qui se déplace d'un pixel par image.
  local center = 14 + ({ 0, 1, 0, -1 })[f]
  for x = 6, 22 do
    local d = math.abs(x - center) / 8
    local i = math.min(5, 1 + math.floor(d * 5))
    if x >= 7 and x <= 21 then
      hot:drawPixel(x, 3, HEAT[i])
      hot:drawPixel(x, 4, HEAT[math.min(5, i + 1)])
    elseif x == 22 then
      hot:drawPixel(x, 4, HEAT[math.min(5, i)])
    end
  end
  spr:newCel(lame, f, base, Point(0, 0))
  spr:newCel(glow, f, hot, Point(0, 0))
  spr.frames[f].duration = 0.16
end
local tag = spr:newTag(1, 4)
tag.name = "hot"
spr:saveAs(OUT)
print(OUT .. " : 4 images")

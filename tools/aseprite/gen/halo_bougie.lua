-- Halo de bougie vu à travers une fenêtre éclairée → assets/props/halo_bougie/halo_bougie.aseprite
--
-- Même taille que les fenêtres des maisons (12×10, croisillon compris) : le jeu le pose sur
-- chaque fenêtre allumée, par-dessus les vitres (couleurs ajoutées, le croisillon reste sombre).
-- La flamme est en bas, un peu à gauche du montant (bougie sur la table) ; 3 images où elle
-- grandit, se décale et faiblit, pour un vacillement irrégulier.
-- Tag : flicker. Calque : halo.
--
--   aseprite -b --script tools/aseprite/gen/halo_bougie.lua
--   tools/export_aseprite.sh assets/props/halo_bougie/halo_bougie.aseprite

local OUT = app.params.out or "assets/props/halo_bougie/halo_bougie.aseprite"
local W, H = 12, 10
local COLORS = { Color(0xff, 0xf8, 0xe6), Color(0xff, 0xe9, 0xb0), Color(0xff, 0xd2, 0x7a), Color(0xf6, 0xb8, 0x60) }

-- { centre x, centre y, rayon, durée en ms }
local FRAMES = { { 4.0, 7.0, 3.2, 110 }, { 4.5, 6.6, 3.8, 150 }, { 3.6, 7.2, 2.7, 90 } }

local function on_bars(x, y)
  return x == 5 or x == 6 or y == 4
end

local spr = Sprite(W, H, ColorMode.RGB)
local layer = spr.layers[1]
layer.name = "halo"
for i, f in ipairs(FRAMES) do
  if i > 1 then spr:newEmptyFrame() end
  local image = Image(W, H, ColorMode.RGB)
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      if not on_bars(x, y) then
        -- Distance écrasée en hauteur : la lueur s'étale plus en largeur.
        local d = math.sqrt(((x + 0.5 - f[1]) / 1.15) ^ 2 + (y + 0.5 - f[2]) ^ 2) / f[3]
        local level = math.floor(d * 2.2) + 1
        if level <= #COLORS then image:drawPixel(x, y, COLORS[level]) end
      end
    end
  end
  spr:newCel(layer, i, image, Point(0, 0))
  spr.frames[i].duration = f[4] / 1000
end
local tag = spr:newTag(1, #FRAMES)
tag.name = "flicker"
spr:saveAs(OUT)
print(OUT .. " : " .. #FRAMES .. " images")

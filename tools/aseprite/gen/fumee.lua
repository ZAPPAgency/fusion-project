-- Bouffée de fumée de cheminée → assets/props/fumee/fumee.aseprite
--
-- Une bouffée vue de la naissance (petite, dense, sortie du conduit) à la disparition (large,
-- trouée, qui se défait). Le jeu choisit l'image d'après l'âge de chaque bouffée et la teinte
-- selon l'heure (grise le jour, gris-bleu de lune la nuit, chaude au-dessus du feu) : elle est
-- donc dessinée en gris très clairs, ombrée en bas à droite.
-- Tag : puff (8 images, 20×20). Calque : fumee.
--
--   aseprite -b --script tools/aseprite/gen/fumee.lua
--   tools/export_aseprite.sh assets/props/fumee/fumee.aseprite

local OUT = app.params.out or "assets/props/fumee/fumee.aseprite"
local S = 20
local C = S / 2
local LIGHT = Color(0xf0, 0xf0, 0xf2)
local MID = Color(0xd2, 0xd2, 0xd8)
local DARK = Color(0xae, 0xae, 0xb8)
local BAYER = { { 0, 8, 2, 10 }, { 12, 4, 14, 6 }, { 3, 11, 1, 9 }, { 15, 7, 13, 5 } }

-- Par image : lobes {dx, dy, rayon} autour du centre, et part de trous (dissipation).
local FRAMES = {
  { lobes = { { 0, 2, 2.2 } }, holes = 0.0 },
  { lobes = { { -0.5, 1.5, 3.0 }, { 1.2, 0.5, 2.0 } }, holes = 0.0 },
  { lobes = { { -1.0, 1.2, 3.8 }, { 1.6, -0.2, 2.8 }, { 0.8, 2.4, 2.4 } }, holes = 0.05 },
  { lobes = { { -1.4, 1.0, 4.6 }, { 2.0, -0.8, 3.6 }, { 1.0, 2.8, 3.0 } }, holes = 0.15 },
  { lobes = { { -1.8, 0.8, 5.4 }, { 2.4, -1.2, 4.4 }, { 1.2, 3.0, 3.6 } }, holes = 0.28 },
  { lobes = { { -2.0, 0.6, 6.2 }, { 2.8, -1.6, 5.0 }, { 1.4, 3.2, 4.2 } }, holes = 0.42 },
  { lobes = { { -2.2, 0.4, 7.0 }, { 3.0, -2.0, 5.6 }, { 1.6, 3.4, 4.6 } }, holes = 0.58 },
  { lobes = { { -2.4, 0.2, 7.6 }, { 3.2, -2.2, 6.0 }, { 1.8, 3.6, 5.0 } }, holes = 0.74 },
}

local spr = Sprite(S, S, ColorMode.RGB)
local layer = spr.layers[1]
layer.name = "fumee"
for i, f in ipairs(FRAMES) do
  if i > 1 then spr:newEmptyFrame() end
  local image = Image(S, S, ColorMode.RGB)
  for y = 0, S - 1 do
    for x = 0, S - 1 do
      -- Profondeur dans le nuage : 1 au cœur d'un lobe, 0 au bord.
      local depth = 0
      for _, l in ipairs(f.lobes) do
        local d = math.sqrt((x + 0.5 - C - l[1]) ^ 2 + (y + 0.5 - C - l[2]) ^ 2) / l[3]
        depth = math.max(depth, 1 - d)
      end
      local threshold = BAYER[y % 4 + 1][x % 4 + 1] / 16
      if depth > 0 and threshold >= f.holes * (1.2 - depth) then
        -- Lumière en haut à gauche, ombre en bas à droite.
        local shade = (x - C) * 0.06 + (y - C) * 0.09 - depth * 0.6
        local color = shade < -0.35 and LIGHT or (shade < 0.15 and MID or DARK)
        image:drawPixel(x, y, color)
      end
    end
  end
  spr:newCel(layer, i, image, Point(0, 0))
  spr.frames[i].duration = 0.15
end
local tag = spr:newTag(1, #FRAMES)
tag.name = "puff"
spr:saveAs(OUT)
print(OUT .. " : " .. #FRAMES .. " images")

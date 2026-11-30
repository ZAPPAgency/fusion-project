-- Exporte chaque tag du fichier ouvert en bande horizontale <dossier>/<tag>.png
-- (toutes les couches visibles fusionnées, une case par image, sans marge),
-- et la durée de chaque image dans <dossier>/durations.json : {"<tag>": [ms, ms, ...]}.
--
-- Calque « lumiere » (facultatif) : ce qui brille (flamme, fenêtres éclairées). Il n'est pas
-- fusionné dans <tag>.png mais exporté seul dans <tag>_lumiere.png, que le jeu dessine en
-- couleurs > 1 pour qu'il rayonne avec le glow.
--
-- Usage : aseprite -b <fichier.aseprite> --script-param dir=<dossier> --script tools/aseprite/export_strips.lua
-- (appelé par tools/export_aseprite.sh)

local spr = app.sprite
assert(spr, "aucun fichier ouvert")
local dir = app.params.dir
assert(dir, "paramètre attendu : dir")
assert(#spr.tags > 0, spr.filename .. " : aucun tag (un tag = une animation exportée)")

local glow_layer
for _, layer in ipairs(spr.layers) do
  if layer.name == "lumiere" then glow_layer = layer end
end

-- Bande d'un tag avec seulement les calques pour lesquels `keep(layer)` est vrai.
local function strip_of(tag, keep)
  local saved = {}
  for i, layer in ipairs(spr.layers) do
    saved[i] = layer.isVisible
    layer.isVisible = layer.isVisible and keep(layer)
  end
  local count = tag.toFrame.frameNumber - tag.fromFrame.frameNumber + 1
  local strip = Image(spr.width * count, spr.height, spr.colorMode)
  for i = 0, count - 1 do
    local frame = Image(spr.spec)
    frame:drawSprite(spr, tag.fromFrame.frameNumber + i)
    strip:drawImage(frame, Point(i * spr.width, 0), 255, BlendMode.SRC)
  end
  for i, layer in ipairs(spr.layers) do layer.isVisible = saved[i] end
  return strip
end

local durations = {}  -- lignes du JSON, dans l'ordre des tags

for _, tag in ipairs(spr.tags) do
  local base = strip_of(tag, function(layer) return layer ~= glow_layer end)
  base:saveAs{ filename = app.fs.joinPath(dir, tag.name .. ".png"), palette = spr.palettes[1] }
  if glow_layer then
    glow_layer.isVisible = true
    local glow = strip_of(tag, function(layer) return layer == glow_layer end)
    glow:saveAs{ filename = app.fs.joinPath(dir, tag.name .. "_lumiere.png"), palette = spr.palettes[1] }
  end
  local ms = {}
  for number = tag.fromFrame.frameNumber, tag.toFrame.frameNumber do
    ms[#ms + 1] = math.floor(spr.frames[number].duration * 1000 + 0.5)
  end
  durations[#durations + 1] = string.format('\t"%s": [%s]', tag.name, table.concat(ms, ", "))
  print(tag.name)
end

local file = assert(io.open(app.fs.joinPath(dir, "durations.json"), "w"))
file:write("{\n" .. table.concat(durations, ",\n") .. "\n}\n")
file:close()

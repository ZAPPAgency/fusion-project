-- Exporte chaque tag du fichier ouvert en bande horizontale <dossier>/<tag>.png
-- (toutes les couches visibles fusionnées, une case par image, sans marge),
-- et la durée de chaque image dans <dossier>/durations.json : {"<tag>": [ms, ms, ...]}.
--
-- Calque « glow » (facultatif) : ce qui brille (flamme, fenêtres éclairées). Il n'est pas
-- fusionné dans <tag>.png mais exporté seul dans <tag>_glow.png, que le jeu dessine en
-- couleurs > 1 pour qu'il rayonne avec le glow.
--
-- Calques dont le nom commence par « # » : jamais dessinés dans les PNG (repères, croquis).
-- Calque « #markers » (facultatif) : repères posés sur la 1re image de chaque tag, un aplat
-- de couleur pure par repère, exportés dans <dossier>/markers.json :
--   {"<tag>": {"window": [[x, y, l, h], ...], "chimney": [...], "foot": [...], "door": [...]}}
-- Couleurs : bleu #0000ff = fenêtre, rouge #ff0000 = haut du conduit de cheminée (d'où sort
-- la fumée), vert #00ff00 = pied (point posé sur la carte), jaune #ffff00 = porte ou ouverture
-- (bouche d'un foyer, dessus d'une enclume : là où se passe l'action),
-- cyan #00ffff = emprise au sol (ce qui bloque le passage).
-- Chaque tache d'une couleur donne un rectangle (en pixels de l'image), triés de gauche à droite.
--
-- Usage : aseprite -b <fichier.aseprite> --script-param dir=<dossier> --script tools/aseprite/export_strips.lua
-- (appelé par tools/export_aseprite.sh)

local spr = app.sprite
assert(spr, "aucun fichier ouvert")
local dir = app.params.dir
assert(dir, "paramètre attendu : dir")
assert(#spr.tags > 0, spr.filename .. " : aucun tag (un tag = une animation exportée)")

local MARKER_COLORS = {
  ["0,0,255"] = "window",
  ["255,0,0"] = "chimney",
  ["0,255,0"] = "foot",
  ["255,255,0"] = "door",
  ["0,255,255"] = "base",
}

local glow_layer, markers_layer
for _, layer in ipairs(spr.layers) do
  if layer.name == "glow" then glow_layer = layer end
  if layer.name == "#markers" then markers_layer = layer end
end

local function is_reference(layer)
  return layer.name:sub(1, 1) == "#"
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

-- Repères du calque #markers sur une image : {kind = {{x, y, w, h}, ...}}.
local function markers_of(frame_number)
  local cel = markers_layer:cel(frame_number)
  if not cel then return {} end
  local image, origin = cel.image, cel.position
  local pc = app.pixelColor
  local seen, found = {}, {}
  local function kind_at(x, y)
    local v = image:getPixel(x, y)
    if pc.rgbaA(v) == 0 then return nil end
    return MARKER_COLORS[pc.rgbaR(v) .. "," .. pc.rgbaG(v) .. "," .. pc.rgbaB(v)]
  end
  for y = 0, image.height - 1 do
    for x = 0, image.width - 1 do
      local kind = kind_at(x, y)
      if kind and not seen[y * image.width + x] then
        -- Tache de la même couleur (remplissage) → rectangle englobant.
        local x0, y0, x1, y1 = x, y, x, y
        local stack = { { x, y } }
        seen[y * image.width + x] = true
        while #stack > 0 do
          local p = table.remove(stack)
          x0, y0 = math.min(x0, p[1]), math.min(y0, p[2])
          x1, y1 = math.max(x1, p[1]), math.max(y1, p[2])
          for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
            local nx, ny = p[1] + d[1], p[2] + d[2]
            if nx >= 0 and ny >= 0 and nx < image.width and ny < image.height
                and not seen[ny * image.width + nx] and kind_at(nx, ny) == kind then
              seen[ny * image.width + nx] = true
              stack[#stack + 1] = { nx, ny }
            end
          end
        end
        found[kind] = found[kind] or {}
        table.insert(found[kind], { x0 + origin.x, y0 + origin.y, x1 - x0 + 1, y1 - y0 + 1 })
      end
    end
  end
  for _, rects in pairs(found) do
    table.sort(rects, function(a, b) return a[1] < b[1] or (a[1] == b[1] and a[2] < b[2]) end)
  end
  return found
end

local durations = {}  -- lignes du JSON, dans l'ordre des tags
local markers = {}

for _, tag in ipairs(spr.tags) do
  local base = strip_of(tag, function(layer) return layer ~= glow_layer and not is_reference(layer) end)
  base:saveAs{ filename = app.fs.joinPath(dir, tag.name .. ".png"), palette = spr.palettes[1] }
  if glow_layer then
    glow_layer.isVisible = true
    local glow = strip_of(tag, function(layer) return layer == glow_layer end)
    glow:saveAs{ filename = app.fs.joinPath(dir, tag.name .. "_glow.png"), palette = spr.palettes[1] }
  end
  local ms = {}
  for number = tag.fromFrame.frameNumber, tag.toFrame.frameNumber do
    ms[#ms + 1] = math.floor(spr.frames[number].duration * 1000 + 0.5)
  end
  durations[#durations + 1] = string.format('\t"%s": [%s]', tag.name, table.concat(ms, ", "))
  if markers_layer then
    local kinds = {}
    local found = markers_of(tag.fromFrame.frameNumber)
    local names = {}
    for kind in pairs(found) do names[#names + 1] = kind end
    table.sort(names)
    for _, kind in ipairs(names) do
      local rects = {}
      for _, r in ipairs(found[kind]) do rects[#rects + 1] = string.format("[%d, %d, %d, %d]", r[1], r[2], r[3], r[4]) end
      kinds[#kinds + 1] = string.format('"%s": [%s]', kind, table.concat(rects, ", "))
    end
    markers[#markers + 1] = string.format('\t"%s": {%s}', tag.name, table.concat(kinds, ", "))
  end
  print(tag.name)
end

local file = assert(io.open(app.fs.joinPath(dir, "durations.json"), "w"))
file:write("{\n" .. table.concat(durations, ",\n") .. "\n}\n")
file:close()

if markers_layer then
  file = assert(io.open(app.fs.joinPath(dir, "markers.json"), "w"))
  file:write("{\n" .. table.concat(markers, ",\n") .. "\n}\n")
  file:close()
end

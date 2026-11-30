-- Exporte chaque tag du fichier ouvert en bande horizontale <dossier>/<tag>.png
-- (toutes les couches visibles fusionnées, une case par image, sans marge),
-- et la durée de chaque image dans <dossier>/durations.json : {"<tag>": [ms, ms, ...]}.
--
-- Usage : aseprite -b <fichier.aseprite> --script-param dir=<dossier> --script tools/aseprite/export_strips.lua
-- (appelé par tools/export_aseprite.sh)

local spr = app.sprite
assert(spr, "aucun fichier ouvert")
local dir = app.params.dir
assert(dir, "paramètre attendu : dir")
assert(#spr.tags > 0, spr.filename .. " : aucun tag (un tag = une animation exportée)")

local durations = {}  -- lignes du JSON, dans l'ordre des tags

for _, tag in ipairs(spr.tags) do
  local count = tag.toFrame.frameNumber - tag.fromFrame.frameNumber + 1
  local strip = Image(spr.width * count, spr.height, spr.colorMode)
  local ms = {}
  for i = 0, count - 1 do
    local number = tag.fromFrame.frameNumber + i
    local frame = Image(spr.spec)
    frame:drawSprite(spr, number)
    strip:drawImage(frame, Point(i * spr.width, 0), 255, BlendMode.SRC)
    ms[#ms + 1] = math.floor(spr.frames[number].duration * 1000 + 0.5)
  end
  strip:saveAs{ filename = app.fs.joinPath(dir, tag.name .. ".png"), palette = spr.palettes[1] }
  durations[#durations + 1] = string.format('\t"%s": [%s]', tag.name, table.concat(ms, ", "))
  print(tag.name)
end

local file = assert(io.open(app.fs.joinPath(dir, "durations.json"), "w"))
file:write("{\n" .. table.concat(durations, ",\n") .. "\n}\n")
file:close()

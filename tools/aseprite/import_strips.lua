-- Crée un fichier .aseprite à partir de bandes PNG horizontales (une bande = une animation).
--
-- Chaque bande devient un tag du même nom que le fichier (sans .png), pour que
-- tools/export_aseprite.sh réécrive exactement les mêmes PNG. Les cases vides sont ignorées
-- (comme le fait déjà tools/build_sprite_frames.gd).
--
-- Usage :
--   aseprite -b --script-param dir=<dossier> --script-param out=<fichier.aseprite> \
--     --script-param fw=150 --script-param fh=150 \
--     --script-param strips="Idle:8,Run:12,Take Hit:10" --script tools/aseprite/import_strips.lua
-- strips = "<nom de fichier sans .png>:<images par seconde>", séparés par des virgules.

local p = app.params
local fw, fh = tonumber(p.fw), tonumber(p.fh)
assert(p.dir and p.out and fw and fh and p.strips, "paramètres attendus : dir, out, fw, fh, strips")

local spr = Sprite(fw, fh, ColorMode.RGB)
spr.layers[1].name = "sprite"
local used = 0  -- nombre de frames déjà remplies
local ranges = {}  -- tags créés à la fin : un tag qui touche la dernière frame s'agrandirait à chaque ajout

for entry in p.strips:gmatch("[^,]+") do
  local name, fps = entry:match("^(.-):(%d+)$")
  assert(name, "entrée invalide : " .. entry)
  local strip = Image{ fromFile = app.fs.joinPath(p.dir, name .. ".png") }
  assert(strip.height == fh and strip.width % fw == 0,
    string.format("%s : %dx%d n'est pas une bande de cases %dx%d", name, strip.width, strip.height, fw, fh))

  local first = used + 1
  for col = 0, strip.width // fw - 1 do
    local cell = Image(fw, fh, ColorMode.RGB)
    cell:drawImage(strip, Point(-col * fw, 0), 255, BlendMode.SRC)
    if not cell:isEmpty() then
      used = used + 1
      if used > #spr.frames then spr:newEmptyFrame() end
      spr:newCel(spr.layers[1], spr.frames[used], cell, Point(0, 0))
      spr.frames[used].duration = 1 / tonumber(fps)
    end
  end
  assert(used >= first, name .. " : bande vide")
  ranges[#ranges + 1] = { name = name, from = first, to = used }
  print(string.format("  %-12s %2d images  %2d ips", name, used - first + 1, fps))
end

for _, r in ipairs(ranges) do
  spr:newTag(r.from, r.to).name = r.name
end

spr:saveAs(p.out)

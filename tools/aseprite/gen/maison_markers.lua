-- Repères des maisons (calque caché « #markers » de assets/props/maison/maison.aseprite) :
-- fenêtres (bleu), haut du conduit de cheminée (rouge), pied (vert), porte (jaune),
-- emprise au sol qui bloque le passage (cyan).
-- Lus par tools/aseprite/export_strips.lua → markers.json, puis par world/props/house.gd.
-- Retoucher les repères à la main dans Aseprite marche aussi (aplats de couleur pure).
--
-- Usage : aseprite -b assets/props/maison/maison.aseprite --script tools/aseprite/gen/maison_markers.lua
-- (recrée le calque à chaque fois ; seuls les tags listés ci-dessous sont touchés)

local MARKERS = {
  house = { window = { { 33, 63, 12, 10 }, { 83, 63, 12, 10 } }, chimney = { { 78, 3, 8, 1 } },
            foot = { { 64, 95, 1, 1 } }, door = { { 57, 70, 14, 25 } }, base = { { 24, 55, 80, 40 } } },
  house_green = { window = { { 33, 63, 12, 10 }, { 83, 63, 12, 10 } }, chimney = { { 78, 3, 8, 1 } },
                  foot = { { 64, 95, 1, 1 } }, door = { { 57, 70, 14, 25 } }, base = { { 24, 55, 80, 40 } } },
  inn = { window = { { 25, 63, 12, 10 }, { 91, 63, 12, 10 } }, chimney = { { 81, 3, 8, 1 } },
          foot = { { 64, 95, 1, 1 } }, door = { { 57, 70, 14, 25 } }, base = { { 16, 55, 96, 40 } } },
}
local COLORS = {
  window = Color(0, 0, 255), chimney = Color(255, 0, 0), foot = Color(0, 255, 0), door = Color(255, 255, 0),
  base = Color(0, 255, 255),
}
-- Ordre de dessin : l'emprise sous tout (elle couvre le bas de la façade), puis la porte,
-- les fenêtres, et le pied par-dessus (il tombe sur le seuil). L'emprise s'arrête une ligne
-- au-dessus du pied pour ne pas toucher la porte.
local ORDER = { "base", "door", "window", "chimney", "foot" }

local spr = app.sprite
local layer
for _, l in ipairs(spr.layers) do if l.name == "#markers" then layer = l end end
if not layer then
  layer = spr:newLayer()
  layer.name = "#markers"
end
layer.isVisible = false
layer.opacity = 160

for _, tag in ipairs(spr.tags) do
  local marks = MARKERS[tag.name]
  if marks then
    local image = Image(spr.width, spr.height, spr.colorMode)
    for _, kind in ipairs(ORDER) do
      for _, r in ipairs(marks[kind] or {}) do
        for y = r[2], r[2] + r[4] - 1 do
          for x = r[1], r[1] + r[3] - 1 do
            image:drawPixel(x, y, COLORS[kind])
          end
        end
      end
    end
    for number = tag.fromFrame.frameNumber, tag.toFrame.frameNumber do
      spr:newCel(layer, number, image, Point(0, 0))
    end
  end
end
spr:saveAs(spr.filename)

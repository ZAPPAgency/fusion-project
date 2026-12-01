-- Enclume et tas de bois de la forge → assets/props/atelier/atelier.aseprite (32×24, pied en 16, 22)
--
-- Tags (une image chacun) :
--   anvil          enclume en fer sur sa souche
--   anvil_hammer   la même, le marteau posé dessus (quand le forgeron s'en éloigne)
--   woodpile       bûches empilées, vues par le bout
-- Calques : couleur ; #markers : pied (vert), emprise (cyan), dessus de l'enclume (jaune,
-- là où l'épée est posée et où tombe le marteau).
--
--   aseprite -b --script tools/aseprite/gen/atelier.lua
--   tools/export_aseprite.sh assets/props/atelier/atelier.aseprite

local OUT = app.params.out or "assets/props/atelier/atelier.aseprite"
local W, H = 32, 24
local C = {
  out = Color(0x1c, 0x13, 0x0e),
  iron = Color(0x55, 0x50, 0x4b), iron_l = Color(0x91, 0x8a, 0x84), iron_d = Color(0x2c, 0x2b, 0x34),
  wood = Color(0x6c, 0x5a, 0x4a), wood_d = Color(0x4a, 0x34, 0x24), wood_l = Color(0x8c, 0x73, 0x56),
  log_end = Color(0xa3, 0x85, 0x5e), ring = Color(0x7a, 0x63, 0x46), bark = Color(0x4d, 0x3f, 0x2f),
  handle = Color(0x8c, 0x73, 0x56),
}

local function rect(img, x0, y0, x1, y1, color)
  for y = y0, y1 do for x = x0, x1 do img:drawPixel(x, y, color) end end
end

local function anvil(img, with_hammer)
  -- Souche : y 15..22.
  rect(img, 11, 15, 20, 22, C.wood)
  rect(img, 11, 15, 12, 22, C.wood_d)
  rect(img, 19, 16, 20, 22, C.wood_d)
  rect(img, 10, 15, 21, 15, C.wood_l)
  rect(img, 14, 18, 14, 21, C.wood_d)
  -- Enclume : pied y 12..14, taille y 10..11, table y 7..9, bigorne à gauche.
  rect(img, 11, 13, 20, 14, C.iron)
  rect(img, 13, 11, 18, 12, C.iron_d)
  rect(img, 9, 7, 24, 9, C.iron)
  rect(img, 9, 7, 24, 7, C.iron_l)
  rect(img, 5, 8, 8, 8, C.iron)
  rect(img, 3, 8, 4, 8, C.iron_d)
  rect(img, 6, 9, 8, 9, C.iron_d)
  rect(img, 24, 8, 25, 9, C.iron_d)
  if with_hammer then
    rect(img, 15, 5, 24, 5, C.handle)
    rect(img, 12, 3, 14, 6, C.iron)
    rect(img, 12, 3, 14, 3, C.iron_l)
  end
end

local function woodpile(img)
  -- Bûches vues par le bout : 4, 3 puis 2 (rayon 2,5).
  local rows = { { 20, 4 }, { 15, 3 }, { 10, 2 } }
  for _, row in ipairs(rows) do
    local y, n = row[1], row[2]
    local x0 = 16 - (n - 1) * 2.9
    for i = 0, n - 1 do
      local cx = x0 + i * 5.8
      for py = y - 3, y + 3 do
        for px = math.floor(cx - 3), math.ceil(cx + 3) do
          local d = math.sqrt((px + 0.5 - cx) ^ 2 + (py + 0.5 - y) ^ 2)
          if d <= 2.8 then
            local c = d > 1.9 and C.bark or (d > 1.0 and C.log_end or C.ring)
            img:drawPixel(px, py, c)
          end
        end
      end
    end
  end
end

local function outline(img)
  local copy = img:clone()
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      local a = function(px, py)
        return px >= 0 and py >= 0 and px < W and py < H and app.pixelColor.rgbaA(copy:getPixel(px, py)) > 0
      end
      if not a(x, y) and (a(x + 1, y) or a(x - 1, y) or a(x, y + 1) or a(x, y - 1)) then
        img:drawPixel(x, y, C.out)
      end
    end
  end
end

local spr = Sprite(W, H, ColorMode.RGB)
local layer = spr.layers[1]
layer.name = "couleur"
local markers = spr:newLayer()
markers.name = "#markers"
markers.isVisible = false

local TAGS = { "anvil", "anvil_hammer", "woodpile" }
for i, name in ipairs(TAGS) do
  if i > 1 then spr:newEmptyFrame() end
  local img, marks = Image(W, H, ColorMode.RGB), Image(W, H, ColorMode.RGB)
  if name == "woodpile" then
    woodpile(img)
    rect(marks, 6, 16, 25, 22, Color(0, 255, 255))
  else
    anvil(img, name == "anvil_hammer")
    rect(marks, 9, 16, 22, 22, Color(0, 255, 255))
    rect(marks, 12, 6, 21, 6, Color(255, 255, 0))
  end
  outline(img)
  marks:drawPixel(16, 23, Color(0, 255, 0))
  spr:newCel(layer, i, img, Point(0, 0))
  spr:newCel(markers, i, marks, Point(0, 0))
end
for i, name in ipairs(TAGS) do
  local tag = spr:newTag(i, i)
  tag.name = name
end
spr:saveAs(OUT)
print(OUT .. " : " .. #TAGS .. " images")

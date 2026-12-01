-- Modèles de maisons du village → assets/props/maison/maison.aseprite
--
-- Les 3 premières images sont les maisons dessinées à la main (house_red, house_green,
-- inn_blue). Ce script fabrique les autres modèles en assemblant des morceaux de la première
-- (poteaux, travée à fenêtre, travée de porte, soubassement, toiture, cheminée), pour garder
-- exactement le même style et la même palette :
--   small        façade de 52 px, 1 fenêtre
--   long         façade de 108 px, 3 fenêtres
--   two_storey   un étage en plus, 4 fenêtres
--   gable        pignon sur rue : façade étroite, toit vu par le pignon (triangle)
--   house        la maison d'origine (en bleu en plus)
-- chacun en toit rouge, vert ou bleu (tags <modèle>_red, _green, _blue ; couleurs relevées sur
-- les maisons d'origine). Il réécrit aussi tous les repères du calque #markers : fenêtres
-- (bleu), conduit de cheminée (rouge), pied (vert), porte (jaune), emprise au sol (cyan).
--
-- Le canevas passe de 128×100 à 128×132 (32 lignes en haut, pour les étages) : le pied des
-- maisons est en (64, 127). Relancer le script refait les modèles à partir des 3 premières
-- images (les retouches faites à la main sur les modèles assemblés sont alors perdues ;
-- retoucher plutôt les 3 maisons d'origine, puis relancer).
--
--   aseprite -b assets/props/maison/maison.aseprite --script tools/aseprite/gen/maison_models.lua
--   tools/export_aseprite.sh assets/props/maison/maison.aseprite

local spr = app.sprite
assert(spr, "ouvrir maison.aseprite")
local W = 128
local SHIFT = 32
if spr.height == 100 then
  spr:crop(Rectangle(0, -SHIFT, W, 100 + SHIFT))
end
assert(spr.height == 132, "canevas attendu : 128×132")

local FOOT_Y = 95 + SHIFT
local function Y(y) return y + SHIFT end  -- lignes de l'image d'origine → nouveau canevas

-- Couches.
local couleur, glow, markers
for _, l in ipairs(spr.layers) do
  if l.name == "couleur" then couleur = l end
  if l.name == "glow" then glow = l end
  if l.name == "#markers" then markers = l end
end
if not markers then markers = spr:newLayer(); markers.name = "#markers" end
markers.isVisible = false

-- Repart des 3 images d'origine : supprime les modèles déjà fabriqués.
for i = #spr.tags, 1, -1 do
  if spr.tags[i].fromFrame.frameNumber > 3 then spr:deleteTag(spr.tags[i]) end
end
while #spr.frames > 3 do spr:deleteFrame(spr.frames[#spr.frames]) end
local NAMES = { "house_red", "house_green", "inn_blue" }
for i, tag in ipairs(spr.tags) do tag.name = NAMES[i] end

local function layer_image(layer, frame)
  local img = Image(spr.width, spr.height, spr.colorMode)
  local cel = layer:cel(frame)
  if cel then img:drawImage(cel.image, cel.position) end
  return img
end
local SRC = layer_image(couleur, 1)
local SRC_GLOW = layer_image(glow, 1)

local pc = app.pixelColor
local function alpha(v) return pc.rgbaA(v) end

-- Couleurs du toit : rouge (image 1), vert (image 2), bleu (image 3), appariées par luminosité.
local function roof_colors(frame, y0, y1)
  local img = layer_image(couleur, frame)
  local seen, list = {}, {}
  for y = Y(y0), Y(y1) do
    for x = 0, W - 1 do
      local v = img:getPixel(x, y)
      if alpha(v) > 0 and not seen[v] then seen[v] = true; list[#list + 1] = v end
    end
  end
  local function lum(v) return pc.rgbaR(v) * 0.3 + pc.rgbaG(v) * 0.59 + pc.rgbaB(v) * 0.11 end
  table.sort(list, function(a, b) return lum(a) < lum(b) end)
  return list
end
local RED = roof_colors(1, 18, 51)
local GREEN = roof_colors(2, 18, 51)
local BLUE = roof_colors(3, 18, 51)
local function recolor_map(target)
  local map = {}
  for i, v in ipairs(RED) do
    map[v] = target[math.min(#target, math.max(1, math.floor((i - 1) / math.max(1, #RED - 1) * (#target - 1) + 0.5) + 1))]
  end
  return map
end
local ROOFS = { red = {}, green = recolor_map(GREEN), blue = recolor_map(BLUE) }

-- Morceaux de l'image d'origine (x, largeur), lignes du mur 52..98 (soubassement et sol compris).
local POST_L, BAY_A, POST, DOOR, POST2, BAY_B, POST_R = { 24, 3 }, { 27, 26 }, { 53, 2 }, { 55, 18 }, { 73, 2 }, { 75, 26 }, { 101, 3 }
local WALL_TOP, WALL_BOTTOM = 52, 98
local WINDOW_IN = { [27] = { 6, 63, 12, 10 }, [75] = { 8, 63, 12, 10 } }  -- fenêtre dans sa travée
local DOOR_IN = { 2, 70, 14, 25 }

local function copy(dst, dst_glow, sx, sy, w, h, dx, dy, map)
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      local v = SRC:getPixel(sx + x, sy + y)
      if alpha(v) > 0 then
        dst:drawPixel(dx + x, dy + y, (map and map[v]) or v)
      end
      if dst_glow then
        local g = SRC_GLOW:getPixel(sx + x, sy + y)
        if alpha(g) > 0 then dst_glow:drawPixel(dx + x, dy + y, g) end
      end
    end
  end
end

-- Façade : suite de morceaux, des lignes `top` à `bottom` de l'original, posée à partir de
-- (x0, y0). Renvoie les repères trouvés (fenêtres, porte) et la largeur.
local function facade(img, gimg, pieces, top, bottom, x0, y0, marks)
  local x = x0
  for _, p in ipairs(pieces) do
    local h = bottom - top + 1
    if p.fill then
      -- Travée sans fenêtre (étage) : les lignes du haut, puis du plâtre répété.
      local keep = p.fill - top
      copy(img, gimg, p[1], Y(top), p[2], keep, x, y0)
      for y = keep, h - 1 do
        copy(img, gimg, p[1], Y(p.fill - 5 + (y - keep) % 5), p[2], 1, x, y0 + y)
      end
    else
      copy(img, gimg, p[1], Y(top), p[2], h, x, y0)
    end
    local win = WINDOW_IN[p[1]]
    if win and not p.fill and top <= win[2] and bottom >= win[2] + win[4] then
      table.insert(marks.window, { x + win[1], y0 + win[2] - top, win[3], win[4] })
    end
    if p == DOOR and top <= DOOR_IN[2] then
      table.insert(marks.door, { x + DOOR_IN[1], y0 + DOOR_IN[2] - top, DOOR_IN[3], DOOR_IN[4] })
    end
    x = x + p[2]
  end
  return x - x0
end

local function width_of(pieces)
  local w = 0
  for _, p in ipairs(pieces) do w = w + p[2] end
  return w
end

-- Bandes de sol qui débordent du mur (2 px de chaque côté, lignes 95..98).
local function ground_strip(img, x0, w)
  copy(img, nil, 22, Y(95), 2, 4, x0 - 2, Y(95))
  copy(img, nil, 104, Y(95), 2, 4, x0 + w, Y(95))
end

-- Toiture : rangées 17..51 de l'original, élargies ou resserrées autour de cx.
local P = 24
local function roof(img, cx, wall_w, bottom_y, map)
  local rows = 35
  for i = 0, rows - 1 do
    local sy = Y(17 + i)
    local l0, r0 = nil, nil
    for x = 0, W - 1 do
      if alpha(SRC:getPixel(x, sy)) > 0 then l0 = l0 or x; r0 = x end
    end
    local half0 = (r0 - l0 + 1) / 2
    local half = half0 + (wall_w - 80) / 2
    local ln = math.floor(cx - half + 0.5)
    local rn = math.floor(cx + half - 0.5)
    local dy = bottom_y - rows + 1 + i
    for x = ln, rn do
      local sx
      if x - ln < 3 then sx = l0 + (x - ln)
      elseif rn - x < 3 then sx = r0 - (rn - x)
      else sx = l0 + 3 + ((x - ln - 3) % P) end
      local v = SRC:getPixel(sx, sy)
      if alpha(v) > 0 then img:drawPixel(x, dy, map[v] or v) end
    end
  end
  return bottom_y - rows + 1  -- 1re ligne du toit
end

local function chimney(img, x, roof_top, marks)
  copy(img, nil, 77, Y(3), 10, 14, x, roof_top - 14)
  table.insert(marks.chimney, { x + 1, roof_top - 14, 8, 1 })
end

-- Pignon sur rue : triangle de plâtre et colombage sous deux rampants de toit.
local function gable(img, cx, wall_w, wall_top, map, marks)
  local height = 40
  local apex = wall_top - height
  local over = 9
  local plaster = function(x, y) return SRC:getPixel(BAY_A[1] + 3 + (x % 18), Y(57 + (y % 5))) end
  local post_dark, post_mid = SRC:getPixel(53, Y(60)), SRC:getPixel(54, Y(60))
  for y = apex, wall_top - 1 do
    local half = (y - apex) * (wall_w / 2 + over) / height
    for x = math.floor(cx - half), math.ceil(cx + half) - 1 do
      local d = half - math.abs(x + 0.5 - cx)
      if d >= 0 then
        local v
        if d < 1.2 then
          v = RED[1]  -- bord du rampant, le plus sombre
        elseif d < 11 then
          local sy = Y(17 + ((y - apex) * 2 + math.floor(d)) % 34)
          v = SRC:getPixel(40 + (x % P), sy)
        elseif math.abs(x + 0.5 - cx) < wall_w / 2 - 1 then
          if math.abs(x + 0.5 - cx) < 1.2 then v = (x < cx) and post_dark or post_mid
          elseif y == wall_top - 13 or y == wall_top - 12 then v = (y == wall_top - 13) and post_dark or post_mid
          else v = plaster(x, y) end
        end
        if v and alpha(v) > 0 then img:drawPixel(x, y, map[v] or v) end
      end
    end
  end
  -- Petite lucarne sombre au milieu du pignon (fenêtre du grenier, sans lumière).
  local glass = SRC:getPixel(35, Y(64))
  local frame_c = SRC:getPixel(32, Y(64))
  for y = wall_top - 22, wall_top - 16 do
    for x = math.floor(cx) - 4, math.floor(cx) + 3 do
      local edge = y == wall_top - 22 or y == wall_top - 16 or x == math.floor(cx) - 4 or x == math.floor(cx) + 3
      img:drawPixel(x, y, edge and frame_c or glass)
    end
  end
  -- Cheminée sur le rampant de droite.
  local cxh = math.floor(cx + wall_w / 4)
  local slope_y = apex + math.floor((cxh + 5 - cx) * height / (wall_w / 2 + over))
  chimney(img, cxh, slope_y + 2, marks)
end

local function rect_marks(img, list, color)
  for _, r in ipairs(list) do
    for y = r[2], r[2] + r[4] - 1 do
      for x = r[1], r[1] + r[3] - 1 do img:drawPixel(x, y, color) end
    end
  end
end

local function write_markers(frame, marks)
  local img = Image(spr.width, spr.height, spr.colorMode)
  rect_marks(img, marks.base, Color(0, 255, 255))
  rect_marks(img, marks.door, Color(255, 255, 0))
  rect_marks(img, marks.window, Color(0, 0, 255))
  rect_marks(img, marks.chimney, Color(255, 0, 0))
  img:drawPixel(64, FOOT_Y, Color(0, 255, 0))
  spr:newCel(markers, frame, img, Point(0, 0))
end

local function new_marks(wall_x, wall_w)
  return { window = {}, door = {}, chimney = {}, base = { { wall_x, FOOT_Y - 40, wall_w, 40 } } }
end

-- Repères des 3 maisons d'origine.
write_markers(1, { window = { { 33, Y(63), 12, 10 }, { 83, Y(63), 12, 10 } }, door = { { 57, Y(70), 14, 25 } },
  chimney = { { 78, Y(3), 8, 1 } }, base = { { 24, Y(55), 80, 40 } } })
write_markers(2, { window = { { 33, Y(63), 12, 10 }, { 83, Y(63), 12, 10 } }, door = { { 57, Y(70), 14, 25 } },
  chimney = { { 78, Y(3), 8, 1 } }, base = { { 24, Y(55), 80, 40 } } })
write_markers(3, { window = { { 25, Y(63), 12, 10 }, { 91, Y(63), 12, 10 } }, door = { { 57, Y(70), 14, 25 } },
  chimney = { { 81, Y(3), 8, 1 } }, base = { { 16, Y(55), 96, 40 } } })

local GROUND = { POST_L, BAY_A, POST, DOOR, POST2, BAY_B, POST_R }
local MODELS = {
  { "house", GROUND },
  { "small", { POST_L, BAY_A, POST, DOOR, POST_R } },
  { "long", { POST_L, BAY_A, POST, DOOR, POST2, BAY_B, POST2, BAY_B, POST_R } },
  { "two_storey", GROUND, upper = { POST_L, BAY_A, POST, { DOOR[1], DOOR[2], fill = 66 }, POST2, BAY_B, POST_R } },
  { "gable", { POST_L, BAY_A, POST, DOOR, POST_R }, gable = true },
}
local COLORS = { "red", "green", "blue" }

local function build(model, color)
  local img = Image(spr.width, spr.height, spr.colorMode)
  local gimg = Image(spr.width, spr.height, spr.colorMode)
  local pieces = model[2]
  local w = width_of(pieces)
  local x0 = 64 - w // 2
  local map = ROOFS[color]
  local marks = new_marks(x0, w)
  local wall_top = Y(WALL_TOP)
  ground_strip(img, x0, w)
  facade(img, gimg, pieces, WALL_TOP, WALL_BOTTOM, x0, wall_top, marks)
  if model.upper then
    local upper_h = 74 - WALL_TOP + 1
    wall_top = wall_top - upper_h
    facade(img, gimg, model.upper, WALL_TOP, 74, x0, wall_top, marks)
  end
  if model.gable then
    gable(img, 64, w, wall_top, map, marks)
  else
    local roof_top = roof(img, 64, w, wall_top - 1, map)
    local roof_half_top = (68 + (w - 80)) / 2
    chimney(img, 64 + math.min(13, math.floor(roof_half_top) - 12), roof_top, marks)
  end
  return img, gimg, marks
end

local count = #spr.frames
local new_tags = {}
-- Maison d'origine en bleu : l'image 1 recolorée.
do
  spr:newEmptyFrame()
  count = count + 1
  local img = Image(spr.width, spr.height, spr.colorMode)
  copy(img, nil, 0, 0, W, spr.height, 0, 0, ROOFS.blue)
  spr:newCel(couleur, count, img, Point(0, 0))
  spr:newCel(glow, count, SRC_GLOW:clone(), Point(0, 0))
  write_markers(count, { window = { { 33, Y(63), 12, 10 }, { 83, Y(63), 12, 10 } }, door = { { 57, Y(70), 14, 25 } },
    chimney = { { 78, Y(3), 8, 1 } }, base = { { 24, Y(55), 80, 40 } } })
  spr.frames[count].duration = 0.1
  new_tags[#new_tags + 1] = { "house_blue", count }
end
for _, model in ipairs(MODELS) do
  if model[1] ~= "house" then
    for _, color in ipairs(COLORS) do
      spr:newEmptyFrame()
      count = count + 1
      local img, gimg, marks = build(model, color)
      spr:newCel(couleur, count, img, Point(0, 0))
      spr:newCel(glow, count, gimg, Point(0, 0))
      write_markers(count, marks)
      spr.frames[count].duration = 0.1
      new_tags[#new_tags + 1] = { model[1] .. "_" .. color, count }
    end
  end
end
-- Ajouter des images étire un tag qui finit sur la dernière : on remet chaque maison
-- d'origine sur sa seule image.
for i = 1, 3 do
  spr.tags[i].fromFrame = spr.frames[i]
  spr.tags[i].toFrame = spr.frames[i]
end
for _, t in ipairs(new_tags) do
  local tag = spr:newTag(t[2], t[2])
  tag.name = t[1]
end
spr:saveAs(spr.filename)
print(spr.filename .. " : " .. #spr.frames .. " images, " .. #spr.tags .. " modèles")

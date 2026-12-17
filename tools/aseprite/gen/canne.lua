-- Canne à pêche et bouchon → assets/props/canne/canne.aseprite
--
-- Images de 32×26, canne de profil tenue par le héros tourné vers la droite (le jeu retourne).
-- La poignée est toujours au même pixel (repère foot vert, posé sur la main du héros) ; la
-- canne tourne autour selon la pose. Le bout de la canne (repère door jaune, d'où part la
-- ligne, dessinée en code) est noté sur la 1re image de chaque tag.
--   rod_hold    1 image : tenue en l'air, prête
--   rod_cast    3 images : armé derrière l'épaule, à la verticale, lancé vers l'avant
--   rod_wait    2 images : attente, la canne balance un peu
--   rod_strike  2 images : coup sec vers le haut (ferrage)
-- Bouchon, dans le coin bas-droit de la même image ; son repère foot est le point où il
-- touche l'eau (le jeu le pose là) :
--   bobber_float   2 images : flotte et dodeline, petite onde autour
--   bobber_nibble  2 images : touché du bout (faux départ)
--   bobber_plunge  3 images : coule, il ne reste que les ronds dans l'eau
-- Calques : canne, bouchon, #markers.
--
--   aseprite -b --script tools/aseprite/gen/canne.lua
--   tools/export_aseprite.sh assets/props/canne/canne.aseprite

local OUT = app.params.out or "assets/props/canne/canne.aseprite"
local W, H = 32, 26
local GRIP = { 10, 22 }  -- poignée (main du héros)
local LENGTH = 22

local function rgb(hex) return Color(hex >> 16, (hex >> 8) & 0xff, hex & 0xff) end
local C = {
  cork = rgb(0xb98a56), cork_dark = rgb(0x7a5634), rod = rgb(0x5c3a22), rod_light = rgb(0x8c6038),
  tip = rgb(0xd8cfbd), reel = rgb(0x9aa0ac), reel_dark = rgb(0x4c5260),
  k = rgb(0x2a2226), r = rgb(0xd23a2c), h = rgb(0xff8a6a), w = rgb(0xf2efe4), ["~"] = rgb(0xcfe6f2),
}

-- Canne à l'angle `deg` (0 = vers l'avant, 90 = verticale), depuis la poignée.
-- Renvoie l'image et le pixel du bout.
local function rod_image(deg)
  local img = Image(W, H, ColorMode.RGB)
  local a = math.rad(deg)
  local dx, dy = math.cos(a), -math.sin(a)
  local tip
  for i = 0, LENGTH do
    local x = math.floor(GRIP[1] + dx * i + 0.5)
    local y = math.floor(GRIP[2] + dy * i + 0.5)
    local color = C.rod
    if i <= 4 then
      color = (i % 2 == 0) and C.cork or C.cork_dark  -- poignée en liège
      img:drawPixel(x, y + 1, C.cork_dark)            -- poignée plus épaisse
    elseif i >= LENGTH - 3 then
      color = C.tip
    elseif i % 5 == 0 then
      color = C.rod_light  -- ligatures
    end
    img:drawPixel(x, y, color)
    tip = { x, y }
  end
  -- Moulinet, sous la canne, juste au-dessus de la poignée.
  local rx = math.floor(GRIP[1] + dx * 5 + 0.5)
  local ry = math.floor(GRIP[2] + dy * 5 + 0.5) + 1
  img:drawPixel(rx, ry, C.reel)
  img:drawPixel(rx + 1, ry, C.reel_dark)
  img:drawPixel(rx, ry + 1, C.reel_dark)
  return img, tip
end

-- Bouchon (9×7), posé dans le coin bas-droit : ligne d'eau en 5.
local BOBBER = { x = W - 9, y = H - 7 }
local BOBBERS = {
  float = {
    { ".........", "....k....", "...rrr...", "...rhr...", "...www...", "..~...~..", "........." },
    { ".........", ".........", "....k....", "...rrr...", "...rhr...", ".~.www.~.", "........." },
  },
  nibble = {
    { ".........", ".........", ".........", "....k....", "...rrr...", "~..rhr..~", ".~.....~." },
    { ".........", "....k....", "...rrr...", "...rhr...", "...www...", ".~.....~.", "........." },
  },
  plunge = {
    { ".........", ".........", ".........", "....k....", "...rrr...", "~~.....~~", "........." },
    { ".........", ".........", ".........", ".........", "....k....", "~.~...~.~", "........." },
    { ".........", ".........", ".........", ".........", ".........", ".~.~.~.~.", "~.......~" },
  },
}

local function bobber_image(rows)
  local img = Image(W, H, ColorMode.RGB)
  for y = 1, #rows do
    for x = 1, #rows[y] do
      local ch = rows[y]:sub(x, x)
      if ch ~= "." then img:drawPixel(BOBBER.x + x - 1, BOBBER.y + y - 1, C[ch]) end
    end
  end
  return img
end

local spr = Sprite(W, H, ColorMode.RGB)
local rod_layer = spr.layers[1]
rod_layer.name = "canne"
local bob_layer = spr:newLayer()
bob_layer.name = "bouchon"
local markers = spr:newLayer()
markers.name = "#markers"
markers.isVisible = false

local frame = 0
local ranges = {}
local function add_tag(name, frames, durations, make)
  local first = frame + 1
  for i, item in ipairs(frames) do
    frame = frame + 1
    if frame > 1 then spr:newEmptyFrame() end
    local layer, img, tip, foot = make(item)
    spr:newCel(layer, frame, img, Point(0, 0))
    spr.frames[frame].duration = durations[i]
    if i == 1 then
      local mark = Image(W, H, ColorMode.RGB)
      local f = foot or GRIP
      mark:drawPixel(f[1], f[2], Color(0, 255, 0))
      if tip then mark:drawPixel(tip[1], tip[2], Color(255, 255, 0)) end
      spr:newCel(markers, frame, mark, Point(0, 0))
    end
  end
  table.insert(ranges, { name, first, frame })
end

local function rod(deg)
  local img, tip = rod_image(deg)
  return rod_layer, img, tip, nil
end
local function bobber(rows)
  return bob_layer, bobber_image(rows), nil, { BOBBER.x + 4, BOBBER.y + 5 }
end

add_tag("rod_hold", { 55 }, { 0.2 }, rod)
add_tag("rod_cast", { 115, 90, 25 }, { 0.16, 0.06, 0.2 }, rod)
add_tag("rod_wait", { 38, 35 }, { 0.6, 0.6 }, rod)
add_tag("rod_strike", { 75, 86 }, { 0.06, 0.25 }, rod)
add_tag("bobber_float", BOBBERS.float, { 0.5, 0.5 }, bobber)
add_tag("bobber_nibble", BOBBERS.nibble, { 0.08, 0.12 }, bobber)
add_tag("bobber_plunge", BOBBERS.plunge, { 0.06, 0.08, 0.2 }, bobber)

-- Tags seulement une fois toutes les images créées (newEmptyFrame étire le dernier tag).
for _, r in ipairs(ranges) do
  local tag = spr:newTag(r[2], r[3])
  tag.name = r[1]
end
spr:saveAs(OUT)
print(OUT .. " : " .. frame .. " images, " .. #ranges .. " tags")

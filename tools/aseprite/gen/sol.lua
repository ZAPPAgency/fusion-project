-- Détails semés sur le sol des cartes → assets/props/sol/sol.aseprite (24×24, centre en 12, 12)
--
-- Une image = une variante (le jeu en tire une au hasard, la retourne parfois, voir
-- world/ground_decor.gd). Tags :
--   pebbles     petits cailloux, seuls ou en grappe (2 à 6 px)
--   stone_flat  pierres plates, plus grandes (8 à 18 px), parfois moussues
--   tuft        touffes d'herbe de tailles variées (brins verticaux)
--   flowers     petites fleurs en bouquet (blanc, jaune, mauve, bleu)
--   clover      trèfle / feuilles rondes au ras du sol
--   leaves      feuilles mortes (forêt)
--   mushroom    champignons (rouges tachetés, bruns)
--   twigs       brindilles
--   dirt_patch  terre nue dans l'herbe (petite tache usée)
-- Calque couleur seulement ; ombre portée intégrée (noir translucide en bas à droite).
--
--   aseprite -b --script tools/aseprite/gen/sol.lua
--   tools/export_aseprite.sh assets/props/sol/sol.aseprite

local OUT = app.params.out or "assets/props/sol/sol.aseprite"
local W, H = 24, 24
local CX, CY = 12, 12
math.randomseed(1789)

local function rgb(hex, a)
  return Color((hex >> 16) & 0xff, (hex >> 8) & 0xff, hex & 0xff, a or 255)
end

local C = {
  shadow = rgb(0x000000, 70),
  stone = { rgb(0xc4bdb0), rgb(0x9a948a), rgb(0x76716a), rgb(0x4f4b47) },  -- clair → sombre
  stone_warm = { rgb(0xc9b89c), rgb(0xa08c70), rgb(0x7a6852), rgb(0x52443a) },
  moss = { rgb(0x7f9a3e), rgb(0x5d7a2e) },
  grass = { rgb(0xa6cf5a), rgb(0x78aa3c), rgb(0x55862c), rgb(0x3b6223) },
  petals = {
    { rgb(0xf4f1e6), rgb(0xcfc8b6) },
    { rgb(0xf6d553), rgb(0xd49a2a) },
    { rgb(0xc69ae0), rgb(0x8f63b4) },
    { rgb(0x9cc4f0), rgb(0x5f87c8) },
  },
  heart = rgb(0xf2b233),
  clover = { rgb(0x8cc24f), rgb(0x5f9a37), rgb(0x3f6f2a) },
  leaf = { { rgb(0xd88a3a), rgb(0xa45a24) }, { rgb(0xc9a23a), rgb(0x8f6c22) },
    { rgb(0x9c4a2a), rgb(0x6c2e1c) }, { rgb(0x8a7a44), rgb(0x5e522c) } },
  cap_red = { rgb(0xd8483a), rgb(0x9c2c26) }, cap_brown = { rgb(0xb07a4a), rgb(0x7c5232) },
  stem = { rgb(0xeee2c8), rgb(0xbfae90) }, dots = rgb(0xfaf4e6),
  twig = { rgb(0x8a6a44), rgb(0x5e4630) },
  dirt = { rgb(0xa07a4e), rgb(0x86643e), rgb(0x6a4e32), rgb(0x56402a) },
}

local function inside(x, y) return x >= 0 and y >= 0 and x < W and y < H end

local function px(img, x, y, color)
  x, y = math.floor(x), math.floor(y)
  if inside(x, y) then img:drawPixel(x, y, color) end
end

-- Tache irrégulière : ellipse dont le rayon varie avec l'angle. `shade(dx, dy, edge)` → couleur.
local function blob(img, cx, cy, rx, ry, rough, shade)
  local k1, k2 = math.random() * 6.28, math.random() * 6.28
  for y = math.floor(cy - ry - 2), math.ceil(cy + ry + 2) do
    for x = math.floor(cx - rx - 2), math.ceil(cx + rx + 2) do
      local dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
      local a = math.atan(dy, dx)
      local r = 1 + rough * (0.6 * math.sin(3 * a + k1) + 0.4 * math.sin(5 * a + k2))
      local d = math.sqrt(dx * dx + dy * dy) / r
      if d <= 1 then
        local color = shade(dx, dy, d)
        if color then px(img, x, y, color) end
      end
    end
  end
end

-- Ombre portée : un pixel translucide sous / à droite de ce qui est opaque.
local function drop_shadow(img)
  local copy = img:clone()
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      if app.pixelColor.rgbaA(copy:getPixel(x, y)) == 0 then
        local a = app.pixelColor.rgbaA
        if (inside(x, y - 1) and a(copy:getPixel(x, y - 1)) == 255)
            or (inside(x - 1, y - 1) and a(copy:getPixel(x - 1, y - 1)) == 255) then
          img:drawPixel(x, y, C.shadow)
        end
      end
    end
  end
end

local function stone(img, cx, cy, rx, ry, palette, moss)
  blob(img, cx, cy, rx, ry, 0.18, function(dx, dy, d)
    local light = -dx * 0.5 - dy * 0.8 + (math.random() - 0.5) * 0.25
    local c
    if d > 0.82 and dy > -0.2 then c = palette[4]
    elseif light > 0.45 then c = palette[1]
    elseif light > -0.25 then c = palette[2]
    else c = palette[3] end
    if moss and dy < -0.1 and math.random() < 0.35 then c = C.moss[math.random(2)] end
    return c
  end)
end

local function pebbles(img)
  local n = math.random(1, 5)
  for _ = 1, n do
    local r = math.random() * 1.6 + 0.9
    local palette = math.random() < 0.5 and C.stone or C.stone_warm
    stone(img, CX + math.random(-6, 6), CY + math.random(-4, 4), r * 1.25, r, palette, false)
  end
end

local function stone_flat(img, i)
  local rx = 4 + i * 1.6 + math.random() * 1.5
  stone(img, CX, CY, rx, rx * (0.55 + math.random() * 0.15), math.random() < 0.6 and C.stone or C.stone_warm, i % 2 == 0)
  -- Fissure.
  if i > 1 then
    local x, y = CX - rx * 0.3, CY - 1
    for _ = 1, math.floor(rx * 0.8) do
      px(img, x, y, C.stone[4])
      x = x + 1
      y = y + (math.random() < 0.35 and (math.random() < 0.5 and -1 or 1) or 0)
    end
  end
end

-- Brin d'herbe : de (x, base) vers le haut sur `h` pixels, penché de `lean`.
local function blade(img, x, base, h, lean)
  for k = 0, h - 1 do
    local t = k / math.max(h - 1, 1)
    local c = t > 0.75 and C.grass[1] or (t > 0.35 and C.grass[2] or C.grass[3])
    if k == 0 then c = C.grass[4] end
    px(img, x + math.floor(lean * t * t * h / 3 + 0.5), base - k, c)
  end
end

local function tuft(img, i)
  local width = 3 + i * 2
  local base = CY + 4
  for k = 0, width * 2 do
    local x = CX - width / 2 + math.random() * width
    local center = 1 - math.abs(x - CX) / (width / 2 + 1)
    local h = math.max(2, math.floor((2 + i * 1.3) * (0.5 + center * 0.7) + math.random() * 2))
    blade(img, math.floor(x), base + math.random(0, 1), h, (x - CX) / width * 2 + (math.random() - 0.5))
  end
end

local function flower(img, x, y, petals)
  px(img, x, y + 1, C.grass[3])
  px(img, x, y + 2, C.grass[3])
  px(img, x - 1, y, petals[1]); px(img, x + 1, y, petals[1])
  px(img, x, y - 1, petals[1]); px(img, x, y + 1, petals[2])
  px(img, x, y, C.heart)
end

local function flowers(img, i)
  local petals = C.petals[(i - 1) % #C.petals + 1]
  local n = 2 + i % 4
  for _ = 1, n do
    local x, y = CX + math.random(-5, 5), CY + math.random(-3, 4)
    for k = 0, 2 do blade(img, x + k - 1, y + 4, math.random(2, 3), k - 1) end
    flower(img, x, y, (math.random() < 0.25) and C.petals[math.random(#C.petals)] or petals)
  end
end

local function clover(img, i)
  local n = 3 + i * 2
  for _ = 1, n do
    local x, y = CX + math.random(-5, 5), CY + math.random(-3, 3)
    blob(img, x, y, 1.6, 1.3, 0.1, function(dx, dy)
      return (dy < -0.2 and dx < 0.3) and C.clover[1] or C.clover[2]
    end)
    px(img, x, y + 1, C.clover[3])
  end
end

-- Feuilles en pixels : 1 = clair, 2 = sombre, s = queue.
local LEAF_SHAPES = {
  { "..11..", ".1111s", "112222", ".222.." },
  { "...11", "..112", ".1122", "1122.", "s2..." },
  { ".11.", "1112", "1122", ".22.", "..s." },
}

local function leaves(img, i)
  local n = 1 + i
  for _ = 1, n do
    local colors = C.leaf[math.random(#C.leaf)]
    local shape = LEAF_SHAPES[math.random(#LEAF_SHAPES)]
    local flip = math.random() < 0.5
    local x0, y0 = CX + math.random(-7, 3), CY + math.random(-5, 3)
    for row, line in ipairs(shape) do
      for col = 1, #line do
        local ch = line:sub(col, col)
        local x = flip and (x0 + #line - col) or (x0 + col - 1)
        if ch == "1" then px(img, x, y0 + row - 1, colors[1])
        elseif ch == "2" then px(img, x, y0 + row - 1, colors[2])
        elseif ch == "s" then px(img, x, y0 + row - 1, C.twig[2]) end
      end
    end
  end
end

local function mushroom(img, x, y, size, cap)
  for k = 0, size do px(img, x, y - k, C.stem[k == 0 and 2 or 1]) ; px(img, x + 1, y - k, C.stem[2]) end
  blob(img, x + 0.5, y - size - 1, size + 0.9, size * 0.6 + 0.6, 0.05, function(dx, dy)
    if dy > 0.35 then return cap[2] end
    return cap[1]
  end)
  if cap == C.cap_red then
    px(img, x - 1, y - size - 2, C.dots)
    px(img, x + 2, y - size - 1, C.dots)
  end
end

local function twigs(img, i)
  for _ = 1, i do
    local x, y = CX - 6 + math.random(0, 3), CY + math.random(-3, 3)
    local len = math.random(6, 11)
    local slope = (math.random() - 0.5) * 0.8
    for k = 0, len do
      px(img, x + k, y + k * slope, C.twig[1])
      px(img, x + k, y + k * slope + 1, C.twig[2])
      if k == math.floor(len / 2) then px(img, x + k + 1, y + k * slope - 1, C.twig[1]); px(img, x + k + 2, y + k * slope - 2, C.twig[1]) end
    end
  end
end

local function dirt_patch(img, i)
  local rx = 5 + i * 1.5
  blob(img, CX, CY, rx, rx * 0.6, 0.25, function(dx, dy, d)
    if d > 0.8 then return math.random() < 0.5 and C.dirt[3] or nil end
    local r = math.random()
    if r < 0.12 then return C.dirt[1] end
    if r < 0.2 then return C.dirt[4] end
    return C.dirt[2]
  end)
  -- Quelques brins qui repoussent.
  for _ = 1, 2 + i do
    blade(img, CX + math.random(-math.floor(rx) + 1, math.floor(rx) - 1), CY + math.random(-1, 2), math.random(1, 2), 0)
  end
end

local TAGS = {
  { "pebbles", 6, pebbles },
  { "stone_flat", 4, stone_flat },
  { "tuft", 6, tuft },
  { "flowers", 6, flowers },
  { "clover", 3, clover },
  { "leaves", 5, leaves },
  { "mushroom", 3, function(img, i)
      if i == 1 then mushroom(img, CX, CY + 3, 2, C.cap_red)
      elseif i == 2 then mushroom(img, CX - 2, CY + 3, 1, C.cap_brown); mushroom(img, CX + 2, CY + 4, 2, C.cap_brown)
      else mushroom(img, CX - 3, CY + 4, 1, C.cap_red); mushroom(img, CX + 1, CY + 3, 3, C.cap_red); mushroom(img, CX + 4, CY + 5, 1, C.cap_red) end
    end },
  { "twigs", 3, twigs },
  { "dirt_patch", 3, dirt_patch },
}

local spr = Sprite(W, H, ColorMode.RGB)
local layer = spr.layers[1]
layer.name = "couleur"
local frame = 0
local ranges = {}
for _, def in ipairs(TAGS) do
  local name, count, draw = def[1], def[2], def[3]
  local first = frame + 1
  for i = 1, count do
    frame = frame + 1
    if frame > 1 then spr:newEmptyFrame() end
    local img = Image(W, H, ColorMode.RGB)
    draw(img, i)
    if name ~= "dirt_patch" then drop_shadow(img) end
    spr:newCel(layer, frame, img, Point(0, 0))
  end
  ranges[#ranges + 1] = { name, first, frame }
end
for _, r in ipairs(ranges) do
  local tag = spr:newTag(r[2], r[3])
  tag.name = r[1]
end
spr:saveAs(OUT)
print(OUT .. " : " .. frame .. " images")

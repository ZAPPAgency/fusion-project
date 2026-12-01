-- Gorm le forgeron → assets/props/forgeron/forgeron.aseprite
--
-- Vu de profil, tourné vers la droite (le jeu le retourne pour aller à gauche), pieds sur la
-- ligne y = 44 d'une image de 48×48, environ 30 px de haut comme les autres villageois.
-- Chaque image est une pose d'un squelette simple (bassin, torse, tête, bras et jambes en
-- segments) ; les morceaux sont dessinés sur des calques séparés pour la retouche à la main :
--   contour       liseré sombre autour de toute la silhouette
--   bras_arriere  bras gauche (plus sombre) et pince
--   corps         jambes, torse, tablier, tête
--   outil         marteau
--   bras          bras droit (devant)
--   bois          bûches (portées, lancées)
-- Tags :
--   idle        4 images  respire, marteau à la main
--   hammer      8 images  lève le marteau, frappe (impact sur l'image 6, index 5), rebond
--   walk        6 images  marche, mains vides
--   pick_wood   5 images  se penche sur le tas, ramasse des bûches, se relève
--   walk_wood   6 images  marche, bûches dans les bras
--   add_wood    7 images  élan, jette les bûches devant lui (dans le foyer), se redresse
--
--   aseprite -b --script tools/aseprite/gen/forgeron.lua
--   tools/export_aseprite.sh assets/props/forgeron/forgeron.aseprite

local OUT = app.params.out or "assets/props/forgeron/forgeron.aseprite"
local W, H = 48, 48
local FEET = 44
local HIP_X = 18

local C = {
  out = Color(0x1c, 0x13, 0x0e),
  skin = Color(0xe0, 0xb4, 0x8c), skin_d = Color(0xb8, 0x84, 0x5e),
  hair = Color(0x26, 0x1a, 0x13), beard = Color(0x3b, 0x28, 0x16),
  shirt = Color(0x7c, 0x37, 0x2c), shirt_d = Color(0x51, 0x23, 0x27),
  apron = Color(0x5e, 0x44, 0x30), apron_l = Color(0x7a, 0x63, 0x46),
  pants = Color(0x3b, 0x31, 0x28), pants_d = Color(0x28, 0x1c, 0x13),
  boot = Color(0x24, 0x17, 0x0e),
  iron = Color(0x6b, 0x65, 0x60), iron_l = Color(0x91, 0x8a, 0x84), iron_d = Color(0x3e, 0x3a, 0x37),
  handle = Color(0x8c, 0x73, 0x56),
  log = Color(0x7a, 0x63, 0x46), log_d = Color(0x4d, 0x3f, 0x2f), log_end = Color(0xa3, 0x85, 0x5e),
}

-- Angles des membres et des outils en degrés depuis la verticale vers le bas :
-- 0 = vers le bas, 90 = vers l'avant (droite), 180 = vers le haut, -90 ou 270 = vers l'arrière.
local function dir(angle)
  local r = math.rad(angle)
  return math.sin(r), math.cos(r)
end

local function point(x, y, len, angle)
  local dx, dy = dir(angle)
  return x + dx * len, y + dy * len
end

-- Disque plein (centres de pixels à moins de r).
local function stamp(img, cx, cy, r, color)
  for y = math.floor(cy - r - 1), math.ceil(cy + r + 1) do
    for x = math.floor(cx - r - 1), math.ceil(cx + r + 1) do
      if x >= 0 and y >= 0 and x < W and y < H and (x + 0.5 - cx) ^ 2 + (y + 0.5 - cy) ^ 2 <= r * r then
        img:drawPixel(x, y, color)
      end
    end
  end
end

-- Segment épais (r = demi-épaisseur).
local function seg(img, x0, y0, x1, y1, r, color)
  local n = math.max(1, math.ceil(math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2) * 4))
  for i = 0, n do
    local t = i / n
    stamp(img, x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, r, color)
  end
end

local function log(img, cx, cy, angle)
  -- Bûche couchée : angle en degrés depuis l'horizontale.
  local r = math.rad(angle)
  local dx, dy = math.cos(r) * 3.2, math.sin(r) * 3.2
  seg(img, cx - dx, cy - dy, cx + dx, cy + dy, 1.0, C.log)
  seg(img, cx - dx, cy - dy + 0.7, cx + dx, cy + dy + 0.7, 0.4, C.log_d)
  stamp(img, cx + dx, cy + dy, 0.9, C.log_end)
end

local function bundle(img, x, y)
  log(img, x, y - 1.5, 0)
  log(img, x - 1, y + 0.5, 6)
  log(img, x + 1, y + 2.2, -4)
end

local function hammer(img, hx, hy, angle)
  local ex, ey = point(hx, hy, 8, angle)
  seg(img, hx, hy, ex, ey, 0.6, C.handle)
  local px, py = dir(angle + 90)
  seg(img, ex - px * 2.2, ey - py * 2.2, ex + px * 2.2, ey + py * 2.2, 1.4, C.iron)
  stamp(img, ex - px * 1.5, ey - py * 1.5, 0.6, C.iron_l)
end

local function tongs(img, hx, hy, angle)
  local ax, ay = point(hx, hy, 8, angle - 4)
  local bx, by = point(hx, hy, 8, angle + 5)
  seg(img, hx, hy, ax, ay, 0.45, C.iron_d)
  seg(img, hx, hy, bx, by, 0.45, C.iron_d)
end

-- Pose : lean (torse), bob (descente du bassin), legs = {cuisse arr., tibia arr., cuisse av.,
-- tibia av.}, back / front = {bras, avant-bras}, tool = "hammer" (main avant) avec angle
-- `hammer`, tongs = angle de la pince (main arrière), carry = bûches dans les bras,
-- logs = bûches libres {x, y, angle}.
local function draw_pose(layers, p)
  local hip_x, hip_y = HIP_X, FEET - 12 + (p.bob or 0)
  local legs = p.legs or { -8, -4, 10, 4 }
  local lean = p.lean or 0
  local body, back, front, tool, wood = layers.corps, layers.bras_arriere, layers.bras, layers.outil, layers.bois

  -- Jambes : arrière plus sombre, botte au bout.
  local function leg(thigh, shin, color)
    local kx, ky = point(hip_x, hip_y, 6, thigh)
    local fx, fy = point(kx, ky, 6, shin)
    seg(body, hip_x, hip_y, kx, ky, 1.8, color)
    seg(body, kx, ky, fx, fy, 1.5, color)
    seg(body, fx - 0.5, fy - 0.3, fx + 2.4, fy - 0.3, 1.2, C.boot)
  end
  leg(legs[1], legs[2], C.pants_d)
  leg(legs[3], legs[4], C.pants)

  -- Torse, tablier de cuir, tête.
  local nx, ny = point(hip_x, hip_y, 10, 180 - lean)
  local ax, ay = dir(90 - lean)  -- vers l'avant du torse
  local cx, cy = point(hip_x, hip_y, 7, 180 - lean)  -- poitrine
  seg(body, hip_x, hip_y, nx, ny, 3.6, C.shirt)
  stamp(body, cx + ax * 0.5, cy + ay * 0.5, 4.3, C.shirt)  -- carrure
  -- Tablier : sur le devant, de la poitrine jusqu'aux cuisses.
  seg(body, cx + ax * 2.6, cy + ay * 2.6, hip_x + ax * 2.4, hip_y + ay * 2.4 + 4, 1.7, C.apron)
  seg(body, cx + ax * 3.6, cy + ay * 3.6 - 1, cx + ax * 3.6, cy + ay * 3.6 + 2, 0.5, C.apron_l)
  seg(body, hip_x - ax * 2.6, hip_y - 1, hip_x + ax * 3.2, hip_y - 1, 0.6, C.apron)  -- ceinture
  local hx, hy = point(nx, ny, 4, 180 - lean)
  stamp(body, hx, hy, 3.3, C.skin)
  -- Cheveux (dessus et arrière), barbe (bas, devant), œil.
  for y = math.floor(hy - 4), math.ceil(hy + 4) do
    for x = math.floor(hx - 4), math.ceil(hx + 4) do
      local dx, dy = x + 0.5 - hx, y + 0.5 - hy
      if dx * dx + dy * dy <= 3.3 * 3.3 then
        if dy < -1.6 or (dx < -1.6 and dy < 1.0) then body:drawPixel(x, y, C.hair) end
        if dy > 1.2 and dx > -1.0 then body:drawPixel(x, y, C.beard) end
      end
    end
  end
  body:drawPixel(math.floor(hx + 1.5), math.floor(hy - 0.5), C.out)
  seg(body, nx, ny, nx + ax, ny + ay, 1.6, C.shirt)  -- col

  -- Bras : épaule juste sous le cou.
  local shx, shy = point(nx, ny, 1.5, -lean)
  local function arm(img, angles, skin, sleeve)
    local ex, ey = point(shx, shy, 5, angles[1])
    local wx, wy = point(ex, ey, 5, angles[2])
    stamp(img, shx, shy, 2.0, sleeve)
    seg(img, shx, shy, ex, ey, 1.6, sleeve)
    seg(img, ex, ey, wx, wy, 1.35, skin)
    stamp(img, wx, wy, 1.5, skin)
    return wx, wy
  end
  local bwx, bwy = arm(back, p.back or { 5, 10 }, C.skin_d, C.shirt_d)
  if p.tongs then tongs(back, bwx, bwy, p.tongs) end
  local fwx, fwy = arm(front, p.front or { 10, 20 }, C.skin, C.shirt)
  if p.tool == "hammer" then hammer(tool, fwx, fwy, p.hammer or 0) end
  if p.carry then bundle(wood, (bwx + fwx) / 2 - 1, (bwy + fwy) / 2 - 1) end
  for _, l in ipairs(p.logs or {}) do log(wood, l[1], l[2], l[3]) end
end

-- Contour : un pixel sombre autour de tout ce qui est dessiné.
local function outline(layers)
  local img = layers.contour
  local filled = function(x, y)
    if x < 0 or y < 0 or x >= W or y >= H then return false end
    for _, name in ipairs({ "bras_arriere", "corps", "outil", "bras", "bois" }) do
      if app.pixelColor.rgbaA(layers[name]:getPixel(x, y)) > 0 then return true end
    end
    return false
  end
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      if not filled(x, y) and (filled(x + 1, y) or filled(x - 1, y) or filled(x, y + 1) or filled(x, y - 1)) then
        img:drawPixel(x, y, C.out)
      end
    end
  end
end

-- Marche : phase de 0 à 1.
local function walk(phase, extra)
  local p = 2 * math.pi * phase
  local s, c = math.sin(p), math.cos(p)
  local front_thigh, back_thigh = 22 * s, -22 * s
  local pose = {
    lean = 4,
    bob = math.abs(s) < 0.5 and 1 or 0,
    legs = { back_thigh, back_thigh - (c < 0 and -22 * c or 0), front_thigh, front_thigh - (c > 0 and 22 * c or 0) },
    back = { 18 * s, 18 * s + 15 },
    front = { -18 * s, -18 * s + 15 },
  }
  for k, v in pairs(extra or {}) do pose[k] = v end
  return pose
end

local STAND = { -8, -4, 10, 4 }
local WIDE = { -16, -10, 16, 6 }
local TONGS = { back = { 55, 85 }, tongs = 100 }

local function with(base, extra)
  local p = {}
  for k, v in pairs(base) do p[k] = v end
  for k, v in pairs(extra) do p[k] = v end
  return p
end

local HAMMER_BASE = with(TONGS, { legs = WIDE, tool = "hammer" })

-- { tag, { { pose, ms }, ... } }
local ANIMS = {
  { "idle", {
    { { tool = "hammer", hammer = 40, front = { 10, 50 } }, 260 },
    { { tool = "hammer", hammer = 42, front = { 10, 52 }, bob = 0 }, 240 },
    { { tool = "hammer", hammer = 42, front = { 11, 53 }, bob = 1 }, 260 },
    { { tool = "hammer", hammer = 40, front = { 10, 50 }, bob = 1 }, 240 },
  } },
  { "hammer", {
    { with(HAMMER_BASE, { lean = 6, front = { 60, 80 }, hammer = 95 }), 140 },
    { with(HAMMER_BASE, { lean = 4, front = { 95, 140 }, hammer = 150 }), 90 },
    { with(HAMMER_BASE, { lean = 0, front = { 140, 190 }, hammer = 205 }), 90 },
    { with(HAMMER_BASE, { lean = -3, front = { 160, 210 }, hammer = 235 }), 200 },
    { with(HAMMER_BASE, { lean = 8, front = { 110, 120 }, hammer = 125 }), 50 },
    { with(HAMMER_BASE, { lean = 10, front = { 60, 80 }, hammer = 95, bob = 1 }), 130 },
    { with(HAMMER_BASE, { lean = 9, front = { 70, 95 }, hammer = 112, bob = 1 }), 90 },
    { with(HAMMER_BASE, { lean = 7, front = { 62, 84 }, hammer = 100 }), 120 },
  } },
  { "walk", {} },
  { "pick_wood", {
    { { lean = 6 }, 120 },
    { { lean = 30, bob = 2, legs = { -10, -30, 30, -10 }, back = { 25, 35 }, front = { 30, 40 } }, 120 },
    { { lean = 55, bob = 4, legs = { -6, -40, 40, -14 }, back = { 5, 10 }, front = { 10, 15 } }, 220 },
    { { lean = 40, bob = 3, legs = { -8, -34, 34, -12 }, back = { 45, 95 }, front = { 40, 90 }, carry = true }, 160 },
    { { lean = 8, bob = 0, back = { 55, 105 }, front = { 50, 100 }, carry = true }, 160 },
  } },
  { "walk_wood", {} },
  { "add_wood", {
    { { lean = 4, back = { 55, 105 }, front = { 50, 100 }, carry = true }, 150 },
    { { lean = -6, legs = WIDE, back = { 20, 130 }, front = { 15, 125 }, carry = true }, 170 },
    { { lean = 12, legs = WIDE, back = { 95, 110 }, front = { 90, 105 }, carry = true }, 70 },
    { { lean = 16, legs = WIDE, back = { 115, 120 }, front = { 110, 118 },
        logs = { { 35, 23, -10 }, { 34, 25, 6 }, { 36, 27, -4 } } }, 70 },
    { { lean = 14, legs = WIDE, back = { 100, 100 }, front = { 95, 98 },
        logs = { { 40, 25, 15 }, { 39, 28, 30 }, { 41, 30, 8 } } }, 90 },
    { { lean = 10, legs = WIDE, back = { 80, 90 }, front = { 75, 88 },
        logs = { { 44, 31, 35 }, { 43, 34, 50 }, { 45, 35, 20 } } }, 100 },
    { { lean = 4, legs = STAND, back = { 15, 25 }, front = { 20, 30 } }, 170 },
  } },
}
for i = 0, 5 do
  table.insert(ANIMS[3][2], { walk(i / 6), 110 })
  table.insert(ANIMS[5][2], { walk(i / 6, { back = { 55, 105 }, front = { 50, 100 }, carry = true }), 120 })
end

local spr = Sprite(W, H, ColorMode.RGB)
local NAMES = { "contour", "bras_arriere", "corps", "outil", "bras", "bois" }
local L = {}
for i, name in ipairs(NAMES) do
  L[name] = i == 1 and spr.layers[1] or spr:newLayer()
  L[name].name = name
end

local count = 0
local spans = {}
for _, anim in ipairs(ANIMS) do
  local first = count + 1
  for _, step in ipairs(anim[2]) do
    count = count + 1
    if count > 1 then spr:newEmptyFrame() end
    local images = {}
    for _, name in ipairs(NAMES) do images[name] = Image(W, H, ColorMode.RGB) end
    draw_pose(images, step[1])
    outline(images)
    for _, name in ipairs(NAMES) do spr:newCel(L[name], count, images[name], Point(0, 0)) end
    spr.frames[count].duration = step[2] / 1000
  end
  spans[#spans + 1] = { anim[1], first, count }
end
for _, span in ipairs(spans) do
  local tag = spr:newTag(span[2], span[3])
  tag.name = span[1]
end
spr:saveAs(OUT)
print(OUT .. " : " .. count .. " images")

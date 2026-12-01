-- Fourneau de la forge → assets/props/forge/forge.aseprite (48×56)
--
-- Bloc de pierre vu de trois-quarts, hotte et conduit au-dessus, bouche voûtée sur le devant
-- où brûle le feu. Calques :
--   pierre    le fourneau (pierres, joints, bouche sombre)
--   glow      lit de braises et flammes (le jeu le dessine en couleurs > 1 : il rayonne)
--   #markers  pied (vert), emprise au sol (cyan), bouche du foyer (jaune), haut du conduit (rouge)
-- Tags :
--   fire         6 images  feu normal dans la bouche
--   fire_strong  6 images  feu attisé par le bois : flammes plus hautes qui lèchent la voûte
--   embers       4 images  la nuit, braises qui palpitent
--
--   aseprite -b --script tools/aseprite/gen/forge.lua
--   tools/export_aseprite.sh assets/props/forge/forge.aseprite

local OUT = app.params.out or "assets/props/forge/forge.aseprite"
local W, H = 48, 56
local STONE = { Color(0x83, 0x7c, 0x75), Color(0x6b, 0x65, 0x60), Color(0x55, 0x50, 0x4b), Color(0x3e, 0x3a, 0x37) }
local MORTAR = Color(0x2c, 0x2b, 0x34)
local DARK = Color(0x1e, 0x1d, 0x24)
local SOOT = Color(0x28, 0x22, 0x22)
local FIRE = { Color(0xff, 0xf8, 0xe6), Color(0xff, 0xe9, 0xb0), Color(0xf6, 0xb8, 0x60), Color(0xe8, 0x96, 0x3e), Color(0xc8, 0x6a, 0x2a), Color(0x8a, 0x2a, 0x14) }

-- Bouche : arche de x 15 à 32, du bas y 47 jusqu'à la voûte y 37 au milieu.
local MOUTH_L, MOUTH_R, MOUTH_B = 15, 32, 47
local function in_mouth(x, y)
  if x < MOUTH_L or x > MOUTH_R or y > MOUTH_B then return false end
  local cx = (MOUTH_L + MOUTH_R) / 2
  local half = (MOUTH_R - MOUTH_L) / 2 + 0.5
  local top = 41 - math.sqrt(math.max(0, 1 - ((x - cx) / half) ^ 2)) * 5
  return y >= top
end

local function stone_body(img)
  -- Corps : x 6..41, y 24..52 ; dessus (vu de haut) y 20..24 plus clair ; hotte et conduit.
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      local color
      if y >= 24 and y <= 52 and x >= 6 and x <= 41 then
        -- Pierres en quinconce, 6×4, joints sombres.
        local row = math.floor((y - 24) / 4)
        local off = (row % 2) * 3
        local mortar = (y - 24) % 4 == 3 or (x - 6 + off) % 6 == 5
        local shade = ((x * 7 + row * 13) % 5 == 0) and 3 or 2
        if x <= 7 then shade = 3 end
        color = mortar and MORTAR or STONE[shade]
        if y == 24 then color = STONE[1] end
      elseif y >= 20 and y < 24 and x >= 7 and x <= 40 then
        color = (y == 20) and STONE[1] or ((x + y) % 7 == 0 and MORTAR or STONE[2])
      elseif y >= 9 and y < 20 then
        -- Hotte qui se resserre vers le conduit.
        local t = (y - 9) / 11
        local l, r = 18 - t * 8, 29 + t * 8
        if x >= l and x <= r then
          color = (x <= l + 1) and STONE[3] or ((y % 4 == 3) and MORTAR or STONE[2])
        end
      elseif y >= 2 and y < 9 and x >= 19 and x <= 28 then
        color = (y == 2) and DARK or ((y % 4 == 1 or x == 23) and MORTAR or STONE[2])
        if x == 19 then color = STONE[3] end
      end
      if color then img:drawPixel(x, y, color) end
    end
  end
  -- Bouche sombre, suie au-dessus.
  for y = 30, 52 do
    for x = 0, W - 1 do
      if in_mouth(x, y) then img:drawPixel(x, y, DARK)
      elseif in_mouth(x, y + 2) and y < 40 then img:drawPixel(x, y, SOOT) end
    end
  end
  -- Pierre de seuil sous la bouche.
  for x = MOUTH_L - 1, MOUTH_R + 1 do img:drawPixel(x, MOUTH_B + 1, STONE[1]) end
end

-- Feu : hauteur des flammes par colonne, couleur selon la hauteur relative.
local function draw_fire(img, frame, strength)
  local cx = (MOUTH_L + MOUTH_R) / 2
  for x = MOUTH_L + 1, MOUTH_R - 1 do
    -- Lit de braises.
    for y = MOUTH_B - 1, MOUTH_B do
      local c = ((x + frame + y) % 3 == 0) and FIRE[3] or FIRE[5]
      if strength == 0 then c = ((x * 3 + frame) % 4 == 0) and FIRE[4] or FIRE[6] end
      img:drawPixel(x, y, c)
    end
    if strength > 0 then
      local center = 1 - math.abs(x - cx) / ((MOUTH_R - MOUTH_L) / 2)
      local wave = math.sin(x * 1.7 + frame * 1.9) * 1.5 + math.sin(x * 0.6 - frame * 1.1) * 1.2
      local h = (strength == 1 and 4 or 9) * (0.4 + center) + wave
      local top = MOUTH_B - 2 - h
      for y = MOUTH_B - 2, math.floor(top), -1 do
        if strength == 1 and not in_mouth(x, y) then break end
        local rel = (MOUTH_B - 2 - y) / math.max(h, 1)
        local i = rel < 0.2 and 1 or (rel < 0.4 and 2 or (rel < 0.65 and 3 or (rel < 0.85 and 4 or 5)))
        if strength == 1 then i = math.min(i + 1, 5) end
        img:drawPixel(x, y, FIRE[i])
      end
    end
  end
end

local spr = Sprite(W, H, ColorMode.RGB)
local pierre = spr.layers[1]
pierre.name = "pierre"
local glow = spr:newLayer()
glow.name = "glow"
local markers = spr:newLayer()
markers.name = "#markers"
markers.isVisible = false

local ANIMS = { { "fire", 1, 6, 110 }, { "fire_strong", 2, 6, 80 }, { "embers", 0, 4, 260 } }
local count = 0
local spans = {}
for _, a in ipairs(ANIMS) do
  local first = count + 1
  for f = 1, a[3] do
    count = count + 1
    if count > 1 then spr:newEmptyFrame() end
    local stone, fire, marks = Image(W, H, ColorMode.RGB), Image(W, H, ColorMode.RGB), Image(W, H, ColorMode.RGB)
    stone_body(stone)
    draw_fire(fire, f, a[2])
    -- Repères : emprise (cyan), bouche (jaune), conduit (rouge), pied (vert).
    for y = 40, 52 do for x = 6, 41 do marks:drawPixel(x, y, Color(0, 255, 255)) end end
    for y = 40, MOUTH_B do for x = MOUTH_L + 2, MOUTH_R - 2 do marks:drawPixel(x, y, Color(255, 255, 0)) end end
    for x = 21, 26 do marks:drawPixel(x, 2, Color(255, 0, 0)) end
    marks:drawPixel(24, 53, Color(0, 255, 0))
    spr:newCel(pierre, count, stone, Point(0, 0))
    spr:newCel(glow, count, fire, Point(0, 0))
    spr:newCel(markers, count, marks, Point(0, 0))
    spr.frames[count].duration = a[4] / 1000
  end
  spans[#spans + 1] = { a[1], first, count }
end
for _, span in ipairs(spans) do
  local tag = spr:newTag(span[2], span[3])
  tag.name = span[1]
end
spr:saveAs(OUT)
print(OUT .. " : " .. count .. " images")

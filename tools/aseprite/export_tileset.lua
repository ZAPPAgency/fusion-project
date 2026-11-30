-- Exporte un tileset Aseprite (calques « couleur » et « relief ») pour Godot, d'après <nom>.json
-- (même dossier, même nom que le fichier .aseprite) :
--   <dossier>/<nom>.png    : les couleurs, puis les tiles de bord composées ;
--   <dossier>/<nom>_n.png  : la normal map (format OpenGL, vert vers le haut), calculée depuis
--                            « relief » (gris clair = haut) ; chaque tile se raccorde à elle-même.
--
-- Bords : pour chaque jeu de edge_sets, les 46 combinaisons de côtés (N, E, S, O) et de coins
-- (NE, SE, SO, NO, seulement si leurs deux côtés sont absents) sont composées à partir des
-- 8 pièces de la ligne piece_rows[pieces] (masques alpha) et de la texture de la colonne
-- `texture` (ligne 0), ou en noir pour une ombre (texture = -1). Rangées 12 par ligne, 4 lignes
-- par jeu, à partir de first_edge_row. world/ground_dressing.gd énumère les mêmes combinaisons.
--
-- Usage : aseprite -b <nom>.aseprite --script-param dir=<dossier> --script tools/aseprite/export_tileset.lua

local spr = assert(app.sprite, "aucun fichier ouvert")
local dir = assert(app.params.dir, "paramètre attendu : dir")
local title = app.fs.fileTitle(spr.filename)
local config_path = app.fs.joinPath(app.fs.filePath(spr.filename), title .. ".json")
local file = assert(io.open(config_path, "r"), "config introuvable : " .. config_path)
local config = json.decode(file:read("a"))
file:close()

local T = math.floor(config.tile_size)
local COLS = math.floor(config.columns)
local FIRST_EDGE_ROW = math.floor(config.first_edge_row)
local STRENGTH = 3.0  -- relief de la normal map (plus haut = plus marqué)

local function layer_image(name)
  for _, layer in ipairs(spr.layers) do
    if layer.name == name then
      local image = Image(spr.width, spr.height, ColorMode.RGB)
      local cel = layer:cel(1)
      if cel then image:drawImage(cel.image, cel.position, 255, BlendMode.SRC) end
      return image
    end
  end
  error(spr.filename .. " : calque « " .. name .. " » introuvable")
end

local color = layer_image("couleur")
local relief = layer_image("relief")
local pc = app.pixelColor

-- Combinaisons valides de bords : bits 0-3 = côtés N, E, S, O ; bits 4-7 = coins NE, SE, SO, NO.
local CORNER_SIDES = { [4] = { 0, 1 }, [5] = { 2, 1 }, [6] = { 2, 3 }, [7] = { 0, 3 } }
local masks = {}
for m = 1, 255 do
  local ok = true
  for bit, sides in pairs(CORNER_SIDES) do
    if m & (1 << bit) ~= 0 and (m & (1 << sides[1]) ~= 0 or m & (1 << sides[2]) ~= 0) then ok = false end
  end
  if ok then masks[#masks + 1] = m end
end

local rows = FIRST_EDGE_ROW + 4 * #config.edge_sets
local out_color = Image(COLS * T, rows * T, ColorMode.RGB)
local out_relief = Image(COLS * T, rows * T, ColorMode.RGB)
out_color:drawImage(color, Point(0, 0), 255, BlendMode.SRC)
out_relief:drawImage(relief, Point(0, 0), 255, BlendMode.SRC)

for set_index, set in ipairs(config.edge_sets) do
  local piece_row = math.floor(config.piece_rows[set.pieces])
  local texture = math.floor(set.texture)
  for i, m in ipairs(masks) do
    local ox = ((i - 1) % COLS) * T
    local oy = (FIRST_EDGE_ROW + (set_index - 1) * 4 + (i - 1) // COLS) * T
    for y = 0, T - 1 do
      for x = 0, T - 1 do
        local a = 0
        for bit = 0, 7 do
          if m & (1 << bit) ~= 0 then
            a = math.max(a, pc.rgbaA(color:getPixel(bit * T + x, piece_row * T + y)))
          end
        end
        if a > 0 then
          if texture >= 0 then
            local c = color:getPixel(texture * T + x, y)
            out_color:drawPixel(ox + x, oy + y, pc.rgba(pc.rgbaR(c), pc.rgbaG(c), pc.rgbaB(c), a))
            out_relief:drawPixel(ox + x, oy + y, relief:getPixel(texture * T + x, y))
          else
            out_color:drawPixel(ox + x, oy + y, pc.rgba(0, 0, 0, a))
          end
        end
      end
    end
  end
end

-- Normal map : pente du relief, en restant dans la tile (bords raccordés à la tile elle-même).
local out_normal = Image(COLS * T, rows * T, ColorMode.RGB)
local function height(tx, ty, x, y)
  return pc.rgbaR(out_relief:getPixel(tx + x % T, ty + y % T)) / 255
end
for ty = 0, rows * T - 1, T do
  for tx = 0, COLS * T - 1, T do
    for y = 0, T - 1 do
      for x = 0, T - 1 do
        local dx = height(tx, ty, x + 1, y) - height(tx, ty, x - 1, y)
        local dy = height(tx, ty, x, y + 1) - height(tx, ty, x, y - 1)
        local nx, ny, nz = -dx * STRENGTH, dy * STRENGTH, 1.0
        local len = math.sqrt(nx * nx + ny * ny + nz * nz)
        out_normal:drawPixel(tx + x, ty + y, pc.rgba(
          math.floor((nx / len * 0.5 + 0.5) * 255 + 0.5),
          math.floor((ny / len * 0.5 + 0.5) * 255 + 0.5),
          math.floor((nz / len * 0.5 + 0.5) * 255 + 0.5), 255))
      end
    end
  end
end

out_color:saveAs(app.fs.joinPath(dir, title .. ".png"))
out_normal:saveAs(app.fs.joinPath(dir, title .. "_n.png"))
print(title .. ".png")
print(title .. "_n.png")

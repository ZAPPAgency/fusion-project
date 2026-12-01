class_name GroundPainter
extends Sprite2D
## Sol organique d'une carte : redessine la TileMap du sol sans sa grille (contours arrondis
## et ondulés, herbe dentelée, textures sans motif carré, taches de teinte tramées), d'après
## le bloc "paint" du .json du tileset (voir fx/shaders/ground_paint.gdshader).
##
## L'image est « cuite » une seule fois : trois SubViewport (couleurs, normal map, masque des
## surfaces) rendent le shader sur toute la carte au chargement, puis ne bougent plus. En jeu il
## ne reste qu'une texture (CanvasTexture : les lanternes accrochent toujours le relief), même en
## qualité basse. Le masque des surfaces (eau et sol à flaques, au pixel près) remplace celui
## de GroundDressing.publish_surface_mask dans les shaders d'eau, de reflets et de flaques.
## La TileMap reste dessinée dessous : c'est elle qu'on voit par les « trous » (eau animée,
## murs, pont) et, sans rendu (tests headless), partout.

const SHADER := preload("res://fx/shaders/ground_paint.gdshader")
const MAX_TERRAINS := 12  ## Taille des tableaux du shader
const KINDS := {"hole": 0, "organic": 1, "grid": 2, "grass": 3, "path": 4, "water": 5, "bridge": 6}
const NO_TERRAIN := 255
enum Pass { COLOR, NORMAL, SURFACE }

var _viewports: Array[SubViewport] = []


## Vrai si on peut rendre (pas en headless, où il n'y a pas de rendu).
static func supported() -> bool:
	return DisplayServer.get_name() != "headless"


## Indice de chaque terrain dans les tableaux du shader (ordre du bloc "terrains").
static func terrain_indices(config: Dictionary) -> Dictionary:
	var indices := {}
	for terrain: String in config.get("terrains", {}):
		indices[terrain] = indices.size()
	return indices


## Une case = un pixel : r = indice du terrain (255 = rien), g et b = colonne et ligne de la
## tile posée (les dalles gardent exactement le dessin de la carte).
static func terrain_image(ground: TileMapLayer, config: Dictionary) -> Image:
	var used := ground.get_used_rect()
	var image := Image.create(maxi(used.size.x, 1), maxi(used.size.y, 1), false, Image.FORMAT_RGBA8)
	image.fill(Color8(NO_TERRAIN, 0, 0, 255))
	var indices := terrain_indices(config)
	for cell in ground.get_used_cells():
		var terrain := GroundDressing.terrain_at(ground, cell, config)
		if terrain == "":
			continue
		var coords := ground.get_cell_atlas_coords(cell)
		image.set_pixelv(cell - used.position, Color8(indices[terrain], coords.x, coords.y, 255))
	return image


## Paramètres du shader tirés du bloc "paint" (terrain absent du bloc = trou).
static func shader_parameters(config: Dictionary) -> Dictionary:
	var priority := PackedFloat32Array()
	var wobble := PackedFloat32Array()
	var kind := PackedFloat32Array()
	var columns: Array[Vector4] = []
	var tint_low: Array[Vector4] = []
	var tint_high: Array[Vector4] = []
	var puddles := PackedFloat32Array()
	var patch := PackedFloat32Array()
	var water_priority := 0.0
	for i in MAX_TERRAINS:
		priority.append(0.0)
		wobble.append(0.0)
		kind.append(KINDS.hole)
		columns.append(Vector4.ZERO)
		tint_low.append(Vector4.ONE)
		tint_high.append(Vector4.ONE)
		puddles.append(0.0)
		patch.append(0.0)
	var paint: Dictionary = config.get("paint", {})
	var indices := terrain_indices(config)
	for terrain: String in indices:
		var i: int = indices[terrain]
		if i >= MAX_TERRAINS:
			push_warning("GroundPainter : plus de %d terrains, %s ignoré" % [MAX_TERRAINS, terrain])
			continue
		var cols: Array = config.terrains[terrain]
		puddles[i] = 1.0 if (config.get("puddles", []) as Array).has(terrain) else 0.0
		columns[i] = Vector4(cols[0], cols[mini(1, cols.size() - 1)], cols[mini(2, cols.size() - 1)], mini(cols.size(), 3))
		if not paint.has(terrain):
			continue
		var p: Dictionary = paint[terrain]
		priority[i] = p.get("priority", 0.0)
		wobble[i] = p.get("wobble", 1.0)
		kind[i] = KINDS.get(p.get("kind", "organic"), KINDS.organic)
		tint_low[i] = _tint(p.get("tint_low", [1, 1, 1]))
		tint_high[i] = _tint(p.get("tint_high", [1, 1, 1]))
		patch[i] = p.get("patch", 0.0)
		if kind[i] == KINDS.water:
			water_priority = p.get("priority", 0.0)
	return {"water_priority": water_priority, "t_puddles": puddles, "t_patch": patch, "t_priority": priority, "t_wobble": wobble, "t_kind": kind, "t_columns": columns,
		"t_tint_low": tint_low, "t_tint_high": tint_high, "variant_rows": float(config.variant_rows)}


static func _tint(rgb: Array) -> Vector4:
	return Vector4(rgb[0], rgb[1], rgb[2], 1.0)


## Crée le sol organique juste au-dessus de `ground` (même z, frère suivant), ou null si
## le tileset n'a pas de bloc "paint".
static func paint(ground: TileMapLayer, config: Dictionary) -> GroundPainter:
	if not config.has("paint"):
		return null
	var painter := GroundPainter.new()
	painter.name = "SolOrganique"
	painter.setup(ground, config)
	ground.add_sibling(painter)
	ground.get_parent().move_child(painter, ground.get_index() + 1)
	return painter


func setup(ground: TileMapLayer, config: Dictionary) -> void:
	var tile_size := Vector2(ground.tile_set.tile_size)
	var used := ground.get_used_rect()
	var origin := ground.position + Vector2(used.position) * tile_size
	var size := Vector2i(Vector2(used.size) * tile_size)
	var source := ground.tile_set.get_source(0) as TileSetAtlasSource
	var atlas := source.texture as CanvasTexture

	var shader_material := ShaderMaterial.new()
	shader_material.shader = SHADER
	shader_material.set_shader_parameter("origin", origin)
	shader_material.set_shader_parameter("terrain_map", ImageTexture.create_from_image(terrain_image(ground, config)))
	shader_material.set_shader_parameter("cells", used.size)
	shader_material.set_shader_parameter("atlas", atlas.diffuse_texture)
	shader_material.set_shader_parameter("atlas_normal", atlas.normal_texture)
	shader_material.set_shader_parameter("atlas_size", atlas.diffuse_texture.get_size())
	var params := shader_parameters(config)
	for key: String in params:
		shader_material.set_shader_parameter(key, params[key])

	var canvas := CanvasTexture.new()
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for mode in Pass.size():
		var viewport := SubViewport.new()
		viewport.size = size
		viewport.transparent_bg = true
		viewport.disable_3d = true
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		var rect := _FullRect.new()
		rect.size = Vector2(size)
		var pass_material := shader_material.duplicate() as ShaderMaterial
		pass_material.set_shader_parameter("mode", mode)
		rect.material = pass_material
		viewport.add_child(rect)
		add_child(viewport)
		_viewports.append(viewport)
	canvas.diffuse_texture = _viewports[Pass.COLOR].get_texture()
	canvas.normal_texture = _viewports[Pass.NORMAL].get_texture()

	texture = canvas
	centered = false
	position = origin
	z_index = ground.z_index
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## Image des couleurs (après le premier rendu), pour les aperçus (tools/preview_ground.gd).
func color_image() -> Image:
	return _viewports[Pass.COLOR].get_texture().get_image()


## Les shaders d'eau, de reflets et de flaques lisent le masque peint (au pixel près) au lieu
## de celui des cases. `outdoor` : pas de flaques à l'intérieur. À appeler après
## GroundDressing.publish_surface_mask (qui le remet à zéro).
func publish_surface(outdoor: bool) -> void:
	var surface := _viewports[Pass.SURFACE].get_child(0) as CanvasItem
	if not outdoor:
		var no_puddles := PackedFloat32Array()
		no_puddles.resize(MAX_TERRAINS)
		(surface.material as ShaderMaterial).set_shader_parameter("t_puddles", no_puddles)
	RenderingServer.global_shader_parameter_set(&"surface_paint", _viewports[Pass.SURFACE].get_texture())
	RenderingServer.global_shader_parameter_set(&"surface_paint_on", 1.0)


## La carte s'en va (combat, autre carte) : sa texture va disparaître, on revient au masque
## des cases.
func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"surface_paint_on", 0.0)


## Rectangle plein, dessiné une fois dans un SubViewport (tout le travail est dans le shader).
## Pas Atmosphere.ShaderRect : les outils (tools/*.gd) chargent GroundDressing sans autoloads.
class _FullRect:
	extends Node2D

	var size: Vector2

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)

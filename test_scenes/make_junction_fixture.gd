extends SceneTree
## Generates the junction fixtures: where 1-wide paths meet filled areas
## (Match Corners and Sides). Run with Godot 4.5 in three steps:
##   godot --headless --path . --script res://test_scenes/make_junction_fixture.gd -- png
##   godot --headless --path . --import
##   godot --headless --path . --script res://test_scenes/make_junction_fixture.gd -- resources
## "Field" has every path piece and every area piece, but none of the 18
## pieces where a path joins an area (some corners filled, not all).
## "Field OK" has all 47. See test_scenes/README.md.

const Terrain := preload("res://test_scenes/make_terrain_fixture.gd")

const TILE: int = Terrain.TILE
const SUB: int = Terrain.SUB
const COLUMNS: int = 12
const PNG_PATH: String = "res://test_scenes/junction_tiles.png"
const TILE_SET_PATH: String = "res://test_scenes/junction_tileset.tres"
const SCENE_PATH: String = "res://test_scenes/junction_tilemap.tscn"

const FIELD_COLOR: Color = Color(0.8, 0.68, 0.3)
const FIELD_OK_COLOR: Color = Color(0.3, 0.6, 0.78)
## Rows of the painted map; Field OK is drawn this many rows below Field.
const LAYER_ROWS: int = 14


func _init() -> void:
	var mode: String = OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else ""
	match mode:
		"png":
			_save_png()
		"resources":
			_save_resources()
		_:
			printerr("Pass -- png or -- resources")
	quit()


## A path-to-area junction: some of the corners its sides allow are filled,
## but not all of them and not none. The inner corner (4 sides, 3 corners)
## is an area piece, not a junction. 18 of the 47 combinations.
static func is_junction(mask: int) -> bool:
	if not Terrain.is_valid47(mask):
		return false
	var possible: int = 0
	var filled_count: int = 0
	for corner: int in [1, 3, 5, 7]:
		if mask & (1 << (corner - 1)) and mask & (1 << ((corner + 1) % 8)):
			possible |= 1 << corner
			if mask & (1 << corner):
				filled_count += 1
	var filled: int = mask & possible
	if filled == 0 or filled == possible:
		return false
	var all_corners: int = Terrain.NE | Terrain.SE | Terrain.SW | Terrain.NW
	return not (possible == all_corners and filled_count == 3)


## [terrain_set, mask] per tile. Field first, then Field OK on a new row.
func _specs() -> Array[Vector2i]:
	var specs: Array[Vector2i] = []
	for mask: int in 256:
		if Terrain.is_valid47(mask) and not is_junction(mask):
			specs.append(Vector2i(0, mask))
	for mask: int in 256:
		if Terrain.is_valid47(mask):
			specs.append(Vector2i(1, mask))
	return specs


func _coords(specs: Array[Vector2i]) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var field_rows: int = 0
	var index: int = 0
	for spec: Vector2i in specs:
		if spec.x == 0:
			result.append(Vector2i(index % COLUMNS, index / COLUMNS))
			field_rows = index / COLUMNS + 1
		else:
			var i: int = index - _count(specs, 0)
			result.append(Vector2i(i % COLUMNS, field_rows + i / COLUMNS))
		index += 1
	return result


func _count(specs: Array[Vector2i], terrain_set: int) -> int:
	var count: int = 0
	for spec: Vector2i in specs:
		if spec.x == terrain_set:
			count += 1
	return count


func _save_png() -> void:
	var specs: Array[Vector2i] = _specs()
	var coords: Array[Vector2i] = _coords(specs)
	var rows: int = 0
	for c: Vector2i in coords:
		rows = maxi(rows, c.y + 1)
	var image: Image = Image.create_empty(COLUMNS * TILE, rows * TILE, false, Image.FORMAT_RGBA8)
	for i: int in specs.size():
		var color: Color = FIELD_COLOR if specs[i].x == 0 else FIELD_OK_COLOR
		var origin: Vector2i = coords[i] * TILE
		image.fill_rect(Rect2i(origin, Vector2i(TILE, TILE)), Terrain.BACKGROUND)
		image.fill_rect(Rect2i(origin + Vector2i(SUB, SUB), Vector2i(SUB, SUB)), color)
		for bit: int in 8:
			if specs[i].y & (1 << bit):
				image.fill_rect(Rect2i(origin + Terrain.OFFSETS[bit] * SUB, Vector2i(SUB, SUB)), color)
	print(image.save_png(ProjectSettings.globalize_path(PNG_PATH)))


func _save_resources() -> void:
	var specs: Array[Vector2i] = _specs()
	var coords: Array[Vector2i] = _coords(specs)
	var tile_set: TileSet = TileSet.new()
	tile_set.tile_size = Vector2i(TILE, TILE)
	tile_set.add_physics_layer()  # Every tile gets a collision, so only terrain defects show.
	for pair: Array in [["Field", FIELD_COLOR], ["Field OK", FIELD_OK_COLOR]]:
		var terrain_set: int = tile_set.get_terrain_sets_count()
		tile_set.add_terrain_set()
		tile_set.set_terrain_set_mode(terrain_set, TileSet.TERRAIN_MODE_MATCH_CORNERS_AND_SIDES)
		tile_set.add_terrain(terrain_set)
		tile_set.set_terrain_name(terrain_set, 0, pair[0])
		tile_set.set_terrain_color(terrain_set, 0, pair[1])

	var atlas: TileSetAtlasSource = TileSetAtlasSource.new()
	atlas.texture = load(PNG_PATH) as Texture2D
	atlas.texture_region_size = Vector2i(TILE, TILE)
	tile_set.add_source(atlas, 0)
	var half: float = TILE / 2.0
	for i: int in specs.size():
		atlas.create_tile(coords[i])
		var data: TileData = atlas.get_tile_data(coords[i], 0)
		data.add_collision_polygon(0)
		data.set_collision_polygon_points(0, 0, PackedVector2Array([Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)]))
		data.terrain_set = specs[i].x
		data.terrain = 0
		for bit: int in 8:
			if specs[i].y & (1 << bit):
				data.set_terrain_peering_bit(Terrain.NEIGHBORS[bit], 0)
	print(ResourceSaver.save(tile_set, TILE_SET_PATH))
	tile_set = load(TILE_SET_PATH) as TileSet  # Reference the saved file from the scene.

	var root_node: Node2D = Node2D.new()
	root_node.name = "JunctionTileMap"
	root.add_child(root_node)
	for pair: Array in [["Field", 0], ["FieldOK", 1]]:
		var layer: TileMapLayer = TileMapLayer.new()
		layer.name = pair[0]
		layer.tile_set = tile_set
		layer.position = Vector2(0, pair[1] * LAYER_ROWS * TILE)
		root_node.add_child(layer)
		layer.owner = root_node
		_paint(layer, pair[1])

	root.remove_child(root_node)
	var packed: PackedScene = PackedScene.new()
	packed.pack(root_node)
	print(ResourceSaver.save(packed, SCENE_PATH))
	root_node.free()


## Shapes where paths join areas (see README.md).
func _paint(layer: TileMapLayer, terrain_set: int) -> void:
	# A: a path leaves the side of a block.
	layer.set_cells_terrain_connect(_rect(1, 1, 4, 3) + _rect(5, 2, 3, 1), terrain_set, 0)
	# B: a path leaves the bottom of a block.
	layer.set_cells_terrain_connect(_rect(10, 1, 3, 3) + _rect(11, 4, 1, 3), terrain_set, 0)
	# C: two paths leave the corner of a small block.
	layer.set_cells_terrain_connect(_rect(16, 1, 2, 2) + _rect(18, 2, 3, 1) + _rect(17, 3, 1, 3), terrain_set, 0)
	# D: a block sits on a straight path.
	layer.set_cells_terrain_connect(_rect(1, 8, 7, 1) + _rect(3, 6, 2, 2), terrain_set, 0)
	# E: a crossing with two opposite quarters filled.
	layer.set_cells_terrain_connect(_rect(10, 9, 2, 2) + _rect(11, 10, 2, 2) + _rect(13, 10, 1, 1) + _rect(11, 12, 1, 1) + _rect(11, 8, 1, 1) + _rect(9, 10, 1, 1), terrain_set, 0)


func _rect(x: int, y: int, w: int, h: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for dy: int in h:
		for dx: int in w:
			cells.append(Vector2i(x + dx, y + dy))
	return cells

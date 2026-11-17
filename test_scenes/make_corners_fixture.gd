extends SceneTree
## Generates the Match Corners fixtures. Run with Godot 4.5 in three steps:
##   godot --headless --path . --script res://test_scenes/make_corners_fixture.gd -- png
##   godot --headless --path . --import
##   godot --headless --path . --script res://test_scenes/make_corners_fixture.gd -- resources
## "Corner" lacks two of the 16 combinations; "Corner OK" has all 16.
## See test_scenes/README.md.

const Terrain := preload("res://test_scenes/make_terrain_fixture.gd")

const TILE: int = Terrain.TILE
const COLUMNS: int = 8
const PNG_PATH: String = "res://test_scenes/corners_tiles.png"
const TILE_SET_PATH: String = "res://test_scenes/corners_tileset.tres"
const SCENE_PATH: String = "res://test_scenes/corners_tilemap.tscn"

const CORNER_COLOR: Color = Color(0.78, 0.45, 0.6)
const CORNER_OK_COLOR: Color = Color(0.3, 0.6, 0.78)
## Rows of the painted map; Corner OK is drawn this many rows below Corner.
const LAYER_ROWS: int = 10

const CORNER_BITS: Array[int] = [1, 3, 5, 7]  # NE, SE, SW, NW
## Quadrant of the tile each corner bit fills, in half tiles.
const QUADRANTS: Dictionary[int, Vector2i] = {1: Vector2i(1, 0), 3: Vector2i(1, 1), 5: Vector2i(0, 1), 7: Vector2i(0, 0)}
## Defects: the outer corner open to the NE alone, and the diagonal NE + SW.
const CORNER_MISSING: Array[int] = [Terrain.NE, Terrain.NE | Terrain.SW]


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


## The 16 corner combinations.
static func corner_masks() -> Array[int]:
	var masks: Array[int] = []
	for i: int in 16:
		var mask: int = 0
		for j: int in 4:
			if i & (1 << j):
				mask |= 1 << CORNER_BITS[j]
		masks.append(mask)
	return masks


## [terrain_set, mask] per tile. Corner on rows 0-1, Corner OK on rows 2-3.
func _specs() -> Array[Vector2i]:
	var specs: Array[Vector2i] = []
	for mask: int in corner_masks():
		if not mask in CORNER_MISSING:
			specs.append(Vector2i(0, mask))
	for mask: int in corner_masks():
		specs.append(Vector2i(1, mask))
	return specs


func _coords(specs: Array[Vector2i]) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var index: Array[int] = [0, 0]
	for spec: Vector2i in specs:
		var i: int = index[spec.x]
		result.append(Vector2i(i % COLUMNS, spec.x * 2 + i / COLUMNS))
		index[spec.x] += 1
	return result


func _save_png() -> void:
	var specs: Array[Vector2i] = _specs()
	var coords: Array[Vector2i] = _coords(specs)
	var image: Image = Image.create_empty(COLUMNS * TILE, 4 * TILE, false, Image.FORMAT_RGBA8)
	var half: int = TILE / 2
	for i: int in specs.size():
		var color: Color = CORNER_COLOR if specs[i].x == 0 else CORNER_OK_COLOR
		var origin: Vector2i = coords[i] * TILE
		image.fill_rect(Rect2i(origin, Vector2i(TILE, TILE)), Terrain.BACKGROUND)
		for bit: int in CORNER_BITS:
			if specs[i].y & (1 << bit):
				image.fill_rect(Rect2i(origin + QUADRANTS[bit] * half, Vector2i(half, half)), color)
	print(image.save_png(ProjectSettings.globalize_path(PNG_PATH)))


func _save_resources() -> void:
	var specs: Array[Vector2i] = _specs()
	var coords: Array[Vector2i] = _coords(specs)
	var tile_set: TileSet = TileSet.new()
	tile_set.tile_size = Vector2i(TILE, TILE)
	tile_set.add_physics_layer()  # Every tile gets a collision, so only terrain defects show.
	for pair: Array in [["Corner", CORNER_COLOR], ["Corner OK", CORNER_OK_COLOR]]:
		var terrain_set: int = tile_set.get_terrain_sets_count()
		tile_set.add_terrain_set()
		tile_set.set_terrain_set_mode(terrain_set, TileSet.TERRAIN_MODE_MATCH_CORNERS)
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
		for bit: int in CORNER_BITS:
			if specs[i].y & (1 << bit):
				data.set_terrain_peering_bit(Terrain.NEIGHBORS[bit], 0)
	print(ResourceSaver.save(tile_set, TILE_SET_PATH))
	tile_set = load(TILE_SET_PATH) as TileSet  # Reference the saved file from the scene.

	var root_node: Node2D = Node2D.new()
	root_node.name = "CornersTileMap"
	root.add_child(root_node)
	for pair: Array in [["Corner", 0], ["CornerOK", 1]]:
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


## A rectangle, an L and two blocks touching at a corner (see README.md).
func _paint(layer: TileMapLayer, terrain_set: int) -> void:
	layer.set_cells_terrain_connect(_rect(1, 1, 5, 3), terrain_set, 0)
	layer.set_cells_terrain_connect(_rect(8, 1, 2, 5) + _rect(10, 4, 3, 2), terrain_set, 0)
	layer.set_cells_terrain_connect(_rect(15, 1, 2, 2) + _rect(17, 3, 2, 2), terrain_set, 0)


func _rect(x: int, y: int, w: int, h: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for dy: int in h:
		for dx: int in w:
			cells.append(Vector2i(x + dx, y + dy))
	return cells

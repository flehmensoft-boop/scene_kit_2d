extends SceneTree
## Generates the terrain fixtures. Run with Godot 4.5 in three steps:
##   godot --headless --path . --script res://test_scenes/make_terrain_fixture.gd -- png
##   godot --headless --path . --import
##   godot --headless --path . --script res://test_scenes/make_terrain_fixture.gd -- resources
## The defects are listed in test_scenes/README.md.

const TILE: int = 24
const SUB: int = 8  # Each tile is drawn as 3x3 sub-cells: center + 8 neighbors.
const COLUMNS: int = 12  # Row 0 holds all path tiles.
const PNG_PATH: String = "res://test_scenes/terrain_tiles.png"
const TILE_SET_PATH: String = "res://test_scenes/terrain_tileset.tres"
const SCENE_PATH: String = "res://test_scenes/terrain_tilemap.tscn"

const BACKGROUND: Color = Color(0.16, 0.16, 0.18)
const PATH_COLOR: Color = Color(0.72, 0.52, 0.3)
const GRASS_COLOR: Color = Color(0.35, 0.68, 0.3)
const GRASS_OK_COLOR: Color = Color(0.3, 0.6, 0.78)

# Neighbor order N, NE, E, SE, S, SW, W, NW = mask bits 0..7.
const N: int = 1
const NE: int = 2
const E: int = 4
const SE: int = 8
const S: int = 16
const SW: int = 32
const W: int = 64
const NW: int = 128
const NEIGHBORS: Array[int] = [
	TileSet.CELL_NEIGHBOR_TOP_SIDE, TileSet.CELL_NEIGHBOR_TOP_RIGHT_CORNER,
	TileSet.CELL_NEIGHBOR_RIGHT_SIDE, TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_CORNER,
	TileSet.CELL_NEIGHBOR_BOTTOM_SIDE, TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_CORNER,
	TileSet.CELL_NEIGHBOR_LEFT_SIDE, TileSet.CELL_NEIGHBOR_TOP_LEFT_CORNER,
]
# Sub-cell offset of each neighbor in the 3x3 drawing.
const OFFSETS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(2, 0), Vector2i(2, 1), Vector2i(2, 2),
	Vector2i(1, 2), Vector2i(0, 2), Vector2i(0, 1), Vector2i(0, 0),
]

# Defects (see README.md).
const PATH_MISSING: Array[int] = [0, N, E, S, W]  # Ends and the isolated piece.
const GRASS_MISSING: Array[int] = [N | NE | E | W | NW, N | E | SE | S | SW | W | NW]  # Bottom edge, inner corner open to NE.
const GRASS_NO_CENTER: int = S | SW | W  # Top-right outer corner: terrain not assigned.
const GRASS_UNUSED: int = N | NE  # Corner without its right side: never placed.


class TileSpec:
	extends RefCounted
	var terrain_set: int
	var mask: int
	var color: Color
	var has_center: bool = true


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


func _specs() -> Array[TileSpec]:
	var specs: Array[TileSpec] = []
	for mask: int in [0, N, E, S, W, N | E, E | S, S | W, W | N, N | S, E | W, N | E | S, E | S | W, S | W | N, W | N | E, N | E | S | W]:
		if mask in PATH_MISSING:
			continue
		specs.append(_spec(0, mask, PATH_COLOR))
	for mask: int in 256:
		if not is_valid47(mask) or mask in GRASS_MISSING:
			continue
		var spec: TileSpec = _spec(1, mask, GRASS_COLOR)
		spec.has_center = mask != GRASS_NO_CENTER
		specs.append(spec)
	specs.append(_spec(1, GRASS_UNUSED, GRASS_COLOR))
	# Grass OK: all 47 combinations, no defects. The reference to compare with.
	for mask: int in 256:
		if is_valid47(mask):
			specs.append(_spec(2, mask, GRASS_OK_COLOR))
	return specs


func _spec(terrain_set: int, mask: int, color: Color) -> TileSpec:
	var spec: TileSpec = TileSpec.new()
	spec.terrain_set = terrain_set
	spec.mask = mask
	spec.color = color
	return spec


## Each terrain set starts on a new row: Path on row 0, Grass on row 1,
## Grass OK after Grass.
func _coords(specs: Array[TileSpec]) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var row: int = -1
	var index: int = 0
	var current_set: int = -1
	for spec: TileSpec in specs:
		if spec.terrain_set != current_set:
			current_set = spec.terrain_set
			row += 1 if index == 0 else ceili(float(index) / COLUMNS)
			index = 0
		result.append(Vector2i(index % COLUMNS, row + index / COLUMNS))
		index += 1
	return result


## A corner bit counts in Match Corners and Sides only together with both
## neighboring sides; Godot never places a tile that breaks this.
static func is_valid47(mask: int) -> bool:
	for corner: int in [1, 3, 5, 7]:
		if mask & (1 << corner) and not (mask & (1 << (corner - 1)) and mask & (1 << ((corner + 1) % 8))):
			return false
	return true


func _save_png() -> void:
	var specs: Array[TileSpec] = _specs()
	var coords: Array[Vector2i] = _coords(specs)
	var rows: int = 0
	for c: Vector2i in coords:
		rows = maxi(rows, c.y + 1)
	var image: Image = Image.create_empty(COLUMNS * TILE, rows * TILE, false, Image.FORMAT_RGBA8)
	for i: int in specs.size():
		var origin: Vector2i = coords[i] * TILE
		image.fill_rect(Rect2i(origin, Vector2i(TILE, TILE)), BACKGROUND)
		image.fill_rect(Rect2i(origin + Vector2i(SUB, SUB), Vector2i(SUB, SUB)), specs[i].color)
		for bit: int in 8:
			if specs[i].mask & (1 << bit):
				image.fill_rect(Rect2i(origin + OFFSETS[bit] * SUB, Vector2i(SUB, SUB)), specs[i].color)
	print(image.save_png(ProjectSettings.globalize_path(PNG_PATH)))


func _save_resources() -> void:
	var specs: Array[TileSpec] = _specs()
	var coords: Array[Vector2i] = _coords(specs)
	var tile_set: TileSet = TileSet.new()
	tile_set.tile_size = Vector2i(TILE, TILE)
	tile_set.add_physics_layer()  # Every tile gets a collision, so only terrain defects show.
	tile_set.add_terrain_set()
	tile_set.set_terrain_set_mode(0, TileSet.TERRAIN_MODE_MATCH_SIDES)
	tile_set.add_terrain(0)
	tile_set.set_terrain_name(0, 0, "Path")
	tile_set.set_terrain_color(0, 0, PATH_COLOR)
	tile_set.add_terrain_set()
	tile_set.set_terrain_set_mode(1, TileSet.TERRAIN_MODE_MATCH_CORNERS_AND_SIDES)
	tile_set.add_terrain(1)
	tile_set.set_terrain_name(1, 0, "Grass")
	tile_set.set_terrain_color(1, 0, GRASS_COLOR)
	tile_set.add_terrain_set()
	tile_set.set_terrain_set_mode(2, TileSet.TERRAIN_MODE_MATCH_CORNERS_AND_SIDES)
	tile_set.add_terrain(2)
	tile_set.set_terrain_name(2, 0, "Grass OK")
	tile_set.set_terrain_color(2, 0, GRASS_OK_COLOR)

	var atlas: TileSetAtlasSource = TileSetAtlasSource.new()
	atlas.texture = load(PNG_PATH) as Texture2D
	atlas.texture_region_size = Vector2i(TILE, TILE)
	tile_set.add_source(atlas, 0)
	for i: int in specs.size():
		atlas.create_tile(coords[i])
		var data: TileData = atlas.get_tile_data(coords[i], 0)
		data.add_collision_polygon(0)
		data.set_collision_polygon_points(0, 0, PackedVector2Array([Vector2(-TILE / 2, -TILE / 2), Vector2(TILE / 2, -TILE / 2), Vector2(TILE / 2, TILE / 2), Vector2(-TILE / 2, TILE / 2)]))
		data.terrain_set = specs[i].terrain_set
		data.terrain = 0 if specs[i].has_center else -1
		for bit: int in 8:
			if specs[i].mask & (1 << bit):
				data.set_terrain_peering_bit(NEIGHBORS[bit], 0)
	print(ResourceSaver.save(tile_set, TILE_SET_PATH))
	tile_set = load(TILE_SET_PATH) as TileSet  # Reference the saved file from the scene.

	var root_node: Node2D = Node2D.new()
	root_node.name = "TerrainTileMap"
	var path_layer: TileMapLayer = _add_layer(root_node, "Path", tile_set)
	var grass_layer: TileMapLayer = _add_layer(root_node, "Grass", tile_set)
	grass_layer.position = Vector2(0, 8 * TILE)
	var grass_ok_layer: TileMapLayer = _add_layer(root_node, "GrassOK", tile_set)
	grass_ok_layer.position = Vector2(0, 16 * TILE)
	root.add_child(root_node)

	# Path: a straight line, an L, a T and a single cell.
	path_layer.set_cells_terrain_connect(_rect(1, 1, 6, 1), 0, 0)
	path_layer.set_cells_terrain_connect(_rect(9, 1, 1, 4) + _rect(10, 4, 3, 1), 0, 0)
	path_layer.set_cells_terrain_connect(_rect(15, 1, 5, 1) + _rect(17, 2, 1, 3), 0, 0)
	path_layer.set_cells_terrain_connect(_rect(22, 2, 1, 1), 0, 0)
	# Grass and Grass OK: the same rectangle, L-shape and 4x4 block.
	for pair: Array in [[grass_layer, 1], [grass_ok_layer, 2]]:
		var layer: TileMapLayer = pair[0]
		var terrain_set: int = pair[1]
		layer.set_cells_terrain_connect(_rect(1, 1, 6, 4), terrain_set, 0)
		layer.set_cells_terrain_connect(_rect(9, 1, 3, 5) + _rect(12, 3, 4, 3), terrain_set, 0)
		layer.set_cells_terrain_connect(_rect(18, 1, 4, 4), terrain_set, 0)

	root.remove_child(root_node)
	var packed: PackedScene = PackedScene.new()
	packed.pack(root_node)
	print(ResourceSaver.save(packed, SCENE_PATH))
	root_node.free()


func _add_layer(parent: Node2D, layer_name: String, tile_set: TileSet) -> TileMapLayer:
	var layer: TileMapLayer = TileMapLayer.new()
	layer.name = layer_name
	layer.tile_set = tile_set
	parent.add_child(layer)
	layer.owner = parent
	return layer


func _rect(x: int, y: int, w: int, h: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for dy: int in h:
		for dx: int in w:
			cells.append(Vector2i(x + dx, y + dy))
	return cells

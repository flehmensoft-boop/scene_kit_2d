extends SceneTree
## Builds the demo scene from demo/ground_tiles.png and demo/props.png.
##   godot --headless --path . --script res://demo/make_demo.gd
## The ground TileSet lacks two of the 16 Match Corners tiles, and two of the
## four props have no collision, on purpose.

const TILE: int = 64
const GROUND_PNG: String = "res://demo/ground_tiles.png"
const PROPS_PNG: String = "res://demo/props.png"
const GROUND_PATH: String = "res://demo/ground_tileset.tres"
const PROPS_PATH: String = "res://demo/props_tileset.tres"
const SCENE_PATH: String = "res://demo/demo_field.tscn"

const SIZE: Vector2i = Vector2i(20, 11)
## Tile (x, y) has corners m = x + y * 4: 1 = NW, 2 = NE, 4 = SW, 8 = SE.
const MISSING: Array[int] = [2, 4]  # Grass at NE only, grass at SW only.
const CORNER_PEERING: Dictionary[int, TileSet.CellNeighbor] = {
	1: TileSet.CELL_NEIGHBOR_TOP_LEFT_CORNER,
	2: TileSet.CELL_NEIGHBOR_TOP_RIGHT_CORNER,
	4: TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_CORNER,
	8: TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_CORNER,
}
## Props: atlas x, collision.
const PROPS: Array[Array] = [["rock", true], ["bush", false], ["stump", false], ["crate", true]]
const PROP_CELLS: Dictionary[Vector2i, int] = {
	Vector2i(2, 8): 0, Vector2i(17, 3): 0,
	Vector2i(8, 2): 1, Vector2i(9, 9): 1, Vector2i(17, 9): 1,
	Vector2i(2, 2): 2, Vector2i(15, 8): 2,
	Vector2i(15, 2): 3, Vector2i(16, 2): 3,
}


func _init() -> void:
	var ground: TileSet = _ground_tile_set()
	print(ResourceSaver.save(ground, GROUND_PATH))
	var props: TileSet = _props_tile_set()
	print(ResourceSaver.save(props, PROPS_PATH))
	ground = load(GROUND_PATH) as TileSet
	props = load(PROPS_PATH) as TileSet

	var field: Node2D = Node2D.new()
	field.name = "Field"
	field.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # Pixel art: no blur when zoomed in.
	root.add_child(field)
	var ground_layer: TileMapLayer = TileMapLayer.new()
	ground_layer.name = "Ground"
	ground_layer.tile_set = ground
	field.add_child(ground_layer)
	ground_layer.owner = field
	_paint_ground(ground_layer)
	var props_layer: TileMapLayer = TileMapLayer.new()
	props_layer.name = "Props"
	props_layer.tile_set = props
	field.add_child(props_layer)
	props_layer.owner = field
	for cell: Vector2i in PROP_CELLS:
		props_layer.set_cell(cell, 0, Vector2i(PROP_CELLS[cell], 0))

	root.remove_child(field)
	var packed: PackedScene = PackedScene.new()
	packed.pack(field)
	print(ResourceSaver.save(packed, SCENE_PATH))
	field.free()
	quit()


func _ground_tile_set() -> TileSet:
	var tile_set: TileSet = TileSet.new()
	tile_set.tile_size = Vector2i(TILE, TILE)
	tile_set.add_terrain_set()
	tile_set.set_terrain_set_mode(0, TileSet.TERRAIN_MODE_MATCH_CORNERS)
	tile_set.add_terrain(0)
	tile_set.set_terrain_name(0, 0, "Grass")
	tile_set.set_terrain_color(0, 0, Color(0.45, 0.75, 0.3))
	var atlas: TileSetAtlasSource = TileSetAtlasSource.new()
	atlas.texture = load(GROUND_PNG) as Texture2D
	atlas.texture_region_size = Vector2i(TILE, TILE)
	tile_set.add_source(atlas, 0)
	for m: int in 16:
		if m in MISSING:
			continue
		var coords: Vector2i = Vector2i(m % 4, m / 4)
		atlas.create_tile(coords)
		var data: TileData = atlas.get_tile_data(coords, 0)
		data.terrain_set = 0
		data.terrain = 0
		for bit: int in CORNER_PEERING:
			if m & bit:
				data.set_terrain_peering_bit(CORNER_PEERING[bit], 0)
	return tile_set


func _props_tile_set() -> TileSet:
	var tile_set: TileSet = TileSet.new()
	tile_set.tile_size = Vector2i(TILE, TILE)
	tile_set.add_physics_layer()
	var atlas: TileSetAtlasSource = TileSetAtlasSource.new()
	atlas.texture = load(PROPS_PNG) as Texture2D
	atlas.texture_region_size = Vector2i(TILE, TILE)
	tile_set.add_source(atlas, 0)
	var r: float = TILE / 2.0 - 8.0
	for i: int in PROPS.size():
		atlas.create_tile(Vector2i(i, 0))
		if PROPS[i][1]:
			var data: TileData = atlas.get_tile_data(Vector2i(i, 0), 0)
			data.add_collision_polygon(0)
			data.set_collision_polygon_points(0, 0, PackedVector2Array([Vector2(-r, -r), Vector2(r, -r), Vector2(r, r), Vector2(-r, r)]))
	return tile_set


## Grass everywhere except the dirt: a road across, a road down, a dead end
## from the top, a short bar and a single bare cell.
func _paint_ground(layer: TileMapLayer) -> void:
	var dirt: Dictionary[Vector2i, bool] = {}
	for x: int in SIZE.x:
		dirt[Vector2i(x, 5)] = true
	for y: int in SIZE.y:
		dirt[Vector2i(12, y)] = true
	for y: int in 4:
		dirt[Vector2i(5, y)] = true
	for x: int in range(15, 18):
		dirt[Vector2i(x, 8)] = true
	dirt[Vector2i(7, 8)] = true
	var grass: Array[Vector2i] = []
	for y: int in SIZE.y:
		for x: int in SIZE.x:
			if not dirt.has(Vector2i(x, y)):
				grass.append(Vector2i(x, y))
	layer.set_cells_terrain_connect(grass, 0, 0)
	for y: int in SIZE.y:
		for x: int in SIZE.x:
			if layer.get_cell_source_id(Vector2i(x, y)) < 0:
				layer.set_cell(Vector2i(x, y), 0, Vector2i(0, 0))  # Bare dirt.

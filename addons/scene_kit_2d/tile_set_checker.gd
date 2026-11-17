@tool
extends RefCounted
## Static checks for TileSet configuration problems.
##
## Pure logic: no editor, UI or display text, so it can run from headless
## tests. The dock turns a Finding into text (see i18n.gd).

const RULE_NO_PHYSICS_LAYER: String = "no_physics_layer"
const RULE_NO_COLLISION: String = "no_collision"
const RULE_TERRAIN_NOT_ASSIGNED: String = "terrain_not_assigned"
const RULE_TERRAIN_UNUSED_COMBINATION: String = "terrain_unused_combination"
const RULE_TERRAIN_MISSING_COMBINATION: String = "terrain_missing_combination"
## A tile whose terrain set or terrain does not exist. The editor never stores
## such values, but a hand-edited or merged .tres file can, and Godot loads them
## as they are. (A connection to a terrain that does not exist is dropped on
## load, so it cannot be found.)
const RULE_TERRAIN_SET_OUT_OF_RANGE: String = "terrain_set_out_of_range"
const RULE_TERRAIN_OUT_OF_RANGE: String = "terrain_out_of_range"
## A tile set up on a larger image: it reaches outside the texture, usually
## because the image was made smaller. Godot cannot draw it. Such a finding has
## alternative -1 (every alternative of the tile).
const RULE_TILE_OUTSIDE_TEXTURE: String = "tile_outside_texture"
## Cells of a TileMapLayer that use a tile the TileSet does not have (removed,
## or its source deleted). They show nothing and Godot prints no error.
const RULE_CELL_MISSING_TILE: String = "cell_missing_tile"

## Neighbors of a square tile. A terrain "mask" has bit i set when the tile
## connects to NEIGHBORS[i] (N, NE, E, SE, S, SW, W, NW).
const NEIGHBORS: Array[int] = [
	TileSet.CELL_NEIGHBOR_TOP_SIDE, TileSet.CELL_NEIGHBOR_TOP_RIGHT_CORNER,
	TileSet.CELL_NEIGHBOR_RIGHT_SIDE, TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_CORNER,
	TileSet.CELL_NEIGHBOR_BOTTOM_SIDE, TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_CORNER,
	TileSet.CELL_NEIGHBOR_LEFT_SIDE, TileSet.CELL_NEIGHBOR_TOP_LEFT_CORNER,
]
const SIDE_BITS: int = 0b01010101
const CORNER_BITS: int = 0b10101010


class Finding:
	extends RefCounted

	var rule: String = ""
	var source_id: int = -1
	var atlas_coords: Vector2i = Vector2i(-1, -1)
	## -1 = every alternative of the tile.
	var alternative: int = 0
	## Set for findings about cells of one layer (RULE_CELL_MISSING_TILE).
	var layer: TileMapLayer
	var physics_layer: int = -1
	var terrain_set: int = -1
	var terrain: int = -1
	## Connections of the tile (unused combination) or of the tile that is
	## needed (missing combination). See NEIGHBORS.
	var terrain_mask: int = 0


## A tile in a TileSet.
class TileRef:
	extends RefCounted

	var source_id: int = -1
	var atlas_coords: Vector2i = Vector2i(-1, -1)
	var alternative: int = 0


## Reports a TileSet without physics layers, or every tile (including
## alternative tiles) that has no collision polygon on a physics layer.
static func check_collision(tile_set: TileSet) -> Array[Finding]:
	var findings: Array[Finding] = []
	var layer_count: int = tile_set.get_physics_layers_count()
	if layer_count == 0:
		var finding: Finding = Finding.new()
		finding.rule = RULE_NO_PHYSICS_LAYER
		findings.append(finding)
		return findings

	for source_index: int in tile_set.get_source_count():
		var source_id: int = tile_set.get_source_id(source_index)
		var atlas: TileSetAtlasSource = tile_set.get_source(source_id) as TileSetAtlasSource
		if atlas == null:
			continue  # Scene collection sources have no TileData.
		for tile_index: int in atlas.get_tiles_count():
			var coords: Vector2i = atlas.get_tile_id(tile_index)
			for alt_index: int in atlas.get_alternative_tiles_count(coords):
				var alternative: int = atlas.get_alternative_tile_id(coords, alt_index)
				var data: TileData = atlas.get_tile_data(coords, alternative)
				for layer: int in layer_count:
					if data.get_collision_polygons_count(layer) > 0:
						continue
					var finding: Finding = Finding.new()
					finding.rule = RULE_NO_COLLISION
					finding.source_id = source_id
					finding.atlas_coords = coords
					finding.alternative = alternative
					finding.physics_layer = layer
					findings.append(finding)
	return findings


## True if check_terrain skips this TileSet's terrains: it has terrain sets,
## but its tiles are not square (isometric, half-offset or hexagon).
static func is_terrain_check_skipped(tile_set: TileSet) -> bool:
	return tile_set.tile_shape != TileSet.TILE_SHAPE_SQUARE and tile_set.get_terrain_sets_count() > 0


## Terrain checks for square tiles (other tile shapes are skipped):
## - a tile in a terrain set without a terrain: never placed by painting
## - Match Corners and Sides: a corner connection without both sides next to
##   it. Godot only uses 47 combinations, so the tile is never placed
## - per terrain, combinations that no tile provides. Only connections to the
##   same terrain or to nothing count; tiles that connect to other terrains
##   (transitions) are ignored, as which ones are needed depends on the game
static func check_terrain(tile_set: TileSet) -> Array[Finding]:
	var findings: Array[Finding] = []
	if tile_set.tile_shape != TileSet.TILE_SHAPE_SQUARE:
		return findings
	# Key: "terrain_set:terrain:mask" for every combination some tile provides.
	var present: Dictionary[String, bool] = {}
	# Key: "terrain_set:terrain" for terrains that have at least one tile.
	var used_terrains: Dictionary[String, bool] = {}
	for source_index: int in tile_set.get_source_count():
		var source_id: int = tile_set.get_source_id(source_index)
		var atlas: TileSetAtlasSource = tile_set.get_source(source_id) as TileSetAtlasSource
		if atlas == null:
			continue
		for tile_index: int in atlas.get_tiles_count():
			var coords: Vector2i = atlas.get_tile_id(tile_index)
			for alt_index: int in atlas.get_alternative_tiles_count(coords):
				var alternative: int = atlas.get_alternative_tile_id(coords, alt_index)
				var data: TileData = atlas.get_tile_data(coords, alternative)
				var terrain_set: int = data.terrain_set
				if terrain_set == -1:
					continue
				if terrain_set < -1 or terrain_set >= tile_set.get_terrain_sets_count():
					findings.append(_make_finding(RULE_TERRAIN_SET_OUT_OF_RANGE, source_id, coords, alternative, terrain_set, data.terrain, 0))
					continue
				var terrain_count: int = tile_set.get_terrains_count(terrain_set)
				if data.terrain < -1 or data.terrain >= terrain_count:
					findings.append(_make_finding(RULE_TERRAIN_OUT_OF_RANGE, source_id, coords, alternative, terrain_set, data.terrain, 0))
					continue
				if data.terrain == -1:
					findings.append(_make_finding(RULE_TERRAIN_NOT_ASSIGNED, source_id, coords, alternative, terrain_set, -1, 0))
					continue
				var mode: TileSet.TerrainMode = tile_set.get_terrain_set_mode(terrain_set)
				used_terrains["%d:%d" % [terrain_set, data.terrain]] = true
				var mask: int = tile_mask(data, mode)
				if mask < 0:
					continue  # Transition tile.
				if mode == TileSet.TERRAIN_MODE_MATCH_CORNERS_AND_SIDES and not is_used_combination(mask):
					findings.append(_make_finding(RULE_TERRAIN_UNUSED_COMBINATION, source_id, coords, alternative, terrain_set, data.terrain, mask))
					continue
				present["%d:%d:%d" % [terrain_set, data.terrain, mask]] = true

	for terrain_set: int in tile_set.get_terrain_sets_count():
		var required: Array[int] = required_combinations(tile_set.get_terrain_set_mode(terrain_set))
		for terrain: int in tile_set.get_terrains_count(terrain_set):
			if not used_terrains.has("%d:%d" % [terrain_set, terrain]):
				continue  # A terrain without tiles is not set up yet.
			for mask: int in required:
				if not present.has("%d:%d:%d" % [terrain_set, terrain, mask]):
					findings.append(_make_finding(RULE_TERRAIN_MISSING_COMBINATION, -1, Vector2i(-1, -1), 0, terrain_set, terrain, mask))
	return findings


## Reports every tile that reaches outside its atlas texture.
static func check_texture(tile_set: TileSet) -> Array[Finding]:
	var findings: Array[Finding] = []
	for source_index: int in tile_set.get_source_count():
		var source_id: int = tile_set.get_source_id(source_index)
		var atlas: TileSetAtlasSource = tile_set.get_source(source_id) as TileSetAtlasSource
		if atlas == null:
			continue
		for coords: Vector2i in tiles_outside_texture(atlas):
			findings.append(_make_finding(RULE_TILE_OUTSIDE_TEXTURE, source_id, coords, -1, -1, -1, 0))
	return findings


## Tiles of atlas that reach outside its texture, sorted by row.
##
## When the image shrinks while the editor is open, these are ordinary tiles
## that stick out. When a TileSet is loaded with a smaller image, Godot fails to
## create them ("Cannot create tile"), but keeps their data and saves it again:
## get_tiles_count() leaves them out, has_tile() is true, and they appear in
## the property list. Both cases are found here.
static func tiles_outside_texture(atlas: TileSetAtlasSource) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if atlas.texture == null or not atlas.has_tiles_outside_texture():
		return result
	var texture_rect: Rect2i = Rect2i(Vector2i.ZERO, Vector2i(atlas.texture.get_size()))
	var regex: RegEx = RegEx.create_from_string("^(-?\\d+):(-?\\d+)/0$")
	for property: Dictionary in atlas.get_property_list():
		var found: RegExMatch = regex.search(property["name"])
		if found == null:
			continue
		var coords: Vector2i = Vector2i(int(found.get_string(1)), int(found.get_string(2)))
		if atlas.get_tile_at_coords(coords) != coords or not texture_rect.encloses(tile_region(atlas, coords)):
			result.append(coords)
	result.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	return result


## Where the tile is (or would be) on the texture. Unlike
## get_tile_texture_region(), also works for a tile Godot failed to create.
static func tile_region(atlas: TileSetAtlasSource, coords: Vector2i) -> Rect2i:
	var tile_size: Vector2i = atlas.get_tile_size_in_atlas(coords) if atlas.get_tile_at_coords(coords) == coords else Vector2i.ONE
	var step: Vector2i = atlas.texture_region_size + atlas.separation
	return Rect2i(atlas.margins + coords * step, tile_size * step - atlas.separation)


## Reports the cells of layer that use a tile, source or alternative the
## TileSet does not have, one finding per tile.
static func check_cells(layer: TileMapLayer) -> Array[Finding]:
	var findings: Array[Finding] = []
	var tile_set: TileSet = layer.tile_set
	if tile_set == null:
		return findings
	var reported: Dictionary[String, bool] = {}
	for cell: Vector2i in layer.get_used_cells():
		var source_id: int = layer.get_cell_source_id(cell)
		var coords: Vector2i = layer.get_cell_atlas_coords(cell)
		var alternative: int = layer.get_cell_alternative_tile(cell)
		var key: String = "%d:%d,%d:%d" % [source_id, coords.x, coords.y, alternative]
		if reported.has(key) or _has_cell_tile(tile_set, source_id, coords, alternative):
			continue
		reported[key] = true
		var finding: Finding = _make_finding(RULE_CELL_MISSING_TILE, source_id, coords, alternative, -1, -1, 0)
		finding.layer = layer
		findings.append(finding)
	return findings


static func _has_cell_tile(tile_set: TileSet, source_id: int, coords: Vector2i, alternative: int) -> bool:
	if not tile_set.has_source(source_id):
		return false
	var source: TileSetSource = tile_set.get_source(source_id)
	var collection: TileSetScenesCollectionSource = source as TileSetScenesCollectionSource
	if collection != null:
		return collection.has_scene_tile_id(alternative)
	# A tile outside the texture still answers has_tile(); check_texture()
	# reports it.
	return source.has_tile(coords) and source.has_alternative_tile(coords, alternative)


## Connections of the tile to its own terrain, or -1 when it connects to
## another terrain. Only the bits that count in the mode are read.
static func tile_mask(data: TileData, mode: TileSet.TerrainMode) -> int:
	var mask: int = 0
	var bits: int = valid_bits(mode)
	for bit: int in NEIGHBORS.size():
		if not (bits & (1 << bit)):
			continue
		var peering: int = data.get_terrain_peering_bit(NEIGHBORS[bit])
		if peering == data.terrain:
			mask |= 1 << bit
		elif peering >= 0:
			return -1
	return mask


static func valid_bits(mode: TileSet.TerrainMode) -> int:
	match mode:
		TileSet.TERRAIN_MODE_MATCH_SIDES:
			return SIDE_BITS
		TileSet.TERRAIN_MODE_MATCH_CORNERS:
			return CORNER_BITS
	return SIDE_BITS | CORNER_BITS


## In Match Corners and Sides, Godot places a tile only if each corner it
## connects to has both neighboring sides connected too (47 combinations).
static func is_used_combination(mask: int) -> bool:
	for corner: int in [1, 3, 5, 7]:
		if mask & (1 << corner) and not (mask & (1 << (corner - 1)) and mask & (1 << ((corner + 1) % 8))):
			return false
	return true


## Every combination a terrain needs for painting to work in any shape:
## 16 for Match Sides and Match Corners, 47 for Match Corners and Sides.
static func required_combinations(mode: TileSet.TerrainMode) -> Array[int]:
	var result: Array[int] = []
	var bits: int = valid_bits(mode)
	for mask: int in 256:
		if mask & ~bits:
			continue
		if mode == TileSet.TERRAIN_MODE_MATCH_CORNERS_AND_SIDES and not is_used_combination(mask):
			continue
		result.append(mask)
	return result


## One tile per terrain combination, for drawing examples. Key:
## "terrain_set:terrain:mask". Alternative 0 is preferred; transition tiles
## and tiles Godot never places are left out.
static func terrain_tiles(tile_set: TileSet) -> Dictionary[String, TileRef]:
	var tiles: Dictionary[String, TileRef] = {}
	for source_index: int in tile_set.get_source_count():
		var source_id: int = tile_set.get_source_id(source_index)
		var atlas: TileSetAtlasSource = tile_set.get_source(source_id) as TileSetAtlasSource
		if atlas == null:
			continue
		for tile_index: int in atlas.get_tiles_count():
			var coords: Vector2i = atlas.get_tile_id(tile_index)
			for alt_index: int in atlas.get_alternative_tiles_count(coords):
				var alternative: int = atlas.get_alternative_tile_id(coords, alt_index)
				var data: TileData = atlas.get_tile_data(coords, alternative)
				if data.terrain_set < 0 or data.terrain_set >= tile_set.get_terrain_sets_count() or data.terrain < 0:
					continue
				var mode: TileSet.TerrainMode = tile_set.get_terrain_set_mode(data.terrain_set)
				var mask: int = tile_mask(data, mode)
				if mask < 0 or (mode == TileSet.TERRAIN_MODE_MATCH_CORNERS_AND_SIDES and not is_used_combination(mask)):
					continue
				var key: String = "%d:%d:%d" % [data.terrain_set, data.terrain, mask]
				if tiles.has(key) and (tiles[key].alternative == 0 or alternative != 0):
					continue
				var tile: TileRef = TileRef.new()
				tile.source_id = source_id
				tile.atlas_coords = coords
				tile.alternative = alternative
				tiles[key] = tile
	return tiles


## Names a combination by its shape, for describing it. Returns
## {"kind": String, "dirs": Array[int]} where dirs are NEIGHBORS bits:
## - isolated, cross, inner: no dirs
## - dead_end: the side it connects to
## - straight: 0 (top and bottom) or 2 (left and right)
## - turn: the two sides
## - t_junction, edge: the side it does not connect to (= the edge it is on)
## - outer_corner: the corner of the painted area it is on
## - inner_corner: the corner it does not connect to
## - other: none of the above (dirs empty; list the connections instead)
static func classify_shape(mask: int, mode: TileSet.TerrainMode) -> Dictionary:
	var sides: Array[int] = []
	var corners: Array[int] = []
	for bit: int in NEIGHBORS.size():
		if mask & (1 << bit):
			if bit % 2 == 0:
				sides.append(bit)
			else:
				corners.append(bit)
	if mode == TileSet.TERRAIN_MODE_MATCH_CORNERS and mask != 0:
		return _shape("other", [])  # Corners alone do not form paths or areas.
	var missing_sides: Array[int] = []
	var missing_corners: Array[int] = []
	for bit: int in [0, 2, 4, 6]:
		if not bit in sides:
			missing_sides.append(bit)
	for bit: int in [1, 3, 5, 7]:
		if not bit in corners:
			missing_corners.append(bit)
	match sides.size():
		0:
			if corners.is_empty():
				return _shape("isolated", [])
		1:
			if corners.is_empty():
				return _shape("dead_end", [sides[0]])
		2:
			if sides[1] - sides[0] == 4:
				if corners.is_empty():
					return _shape("straight", [sides[0]])
			elif corners.is_empty():
				return _shape("turn", [sides[0], sides[1]])
			elif corners.size() == 1 and is_used_combination(mask):
				return _shape("outer_corner", [(corners[0] + 4) % 8])
		3:
			if corners.is_empty():
				return _shape("t_junction", [missing_sides[0]])
			if corners.size() == 2 and is_used_combination(mask):
				return _shape("edge", [missing_sides[0]])
		4:
			match corners.size():
				0:
					return _shape("cross", [])
				3:
					return _shape("inner_corner", [missing_corners[0]])
				4:
					return _shape("inner", [])
	return _shape("other", [])


static func _shape(kind: String, dirs: Array[int]) -> Dictionary:
	return {"kind": kind, "dirs": dirs}


static func _make_finding(rule: String, source_id: int, coords: Vector2i, alternative: int, terrain_set: int, terrain: int, mask: int) -> Finding:
	var finding: Finding = Finding.new()
	finding.rule = rule
	finding.source_id = source_id
	finding.atlas_coords = coords
	finding.alternative = alternative
	finding.terrain_set = terrain_set
	finding.terrain = terrain
	finding.terrain_mask = mask
	return finding

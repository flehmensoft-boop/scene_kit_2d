extends SceneTree
## Headless test for map_overlay.gd. Exit code 0 = pass.
## godot --headless --path . --script res://tests/test_map_overlay.gd

const TileSetChecker := preload("res://addons/scene_kit_2d/tile_set_checker.gd")
const MapOverlay := preload("res://addons/scene_kit_2d/map_overlay.gd")

var _failures: int = 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_broken_tilemap()
	_test_outside_texture()
	_test_cell_shape()
	if _failures == 0:
		print("PASS: test_map_overlay")
	else:
		printerr("FAIL: %d assertion(s) failed" % _failures)
	quit(1 if _failures > 0 else 0)


func _test_broken_tilemap() -> void:
	var scene: Node = (load("res://test_scenes/broken_tilemap.tscn") as PackedScene).instantiate()
	root.add_child(scene)  # TileMapLayer reports changes only inside the tree.
	var layer: TileMapLayer = scene.get_node("Ground") as TileMapLayer
	var tile_set: TileSet = layer.tile_set
	var findings: Array[TileSetChecker.Finding] = TileSetChecker.check_collision(tile_set)
	findings.append_array(TileSetChecker.check_terrain(tile_set))

	var overlay: MapOverlay = MapOverlay.new()
	var emitted: Array[int] = [0]
	overlay.changed.connect(func() -> void: emitted[0] += 1)
	for finding: TileSetChecker.Finding in findings:
		overlay.add_finding(layer, finding)

	# README: (8, 1), (12, 1..2), (15, 1) use tiles without collision;
	# (5, 0) uses (2, 1), which has no terrain.
	var no_collision: int = 0
	for finding: TileSetChecker.Finding in findings:
		var count: int = overlay.count_cells(tile_set, finding)
		match finding.rule:
			TileSetChecker.RULE_NO_COLLISION:
				no_collision += count
			TileSetChecker.RULE_TERRAIN_NOT_ASSIGNED:
				_expect(count == 1, "one cell uses the tile without terrain, got %d" % count)
			TileSetChecker.RULE_TERRAIN_MISSING_COMBINATION:
				_expect(count == 0, "a missing combination has no cells")
	_expect(no_collision == 4, "four cells use tiles without collision, got %d" % no_collision)

	# Painting over a marked cell updates the count and asks for a redraw.
	var target: TileSetChecker.Finding = _first(findings, TileSetChecker.RULE_TERRAIN_NOT_ASSIGNED)
	emitted[0] = 0
	layer.set_cell(Vector2i(30, 0), target.source_id, target.atlas_coords, target.alternative)
	await process_frame
	_expect(emitted[0] > 0, "redraw requested after an edit")
	_expect(overlay.count_cells(tile_set, target) == 2, "count follows the edit, got %d" % overlay.count_cells(tile_set, target))

	overlay.highlight(tile_set, target)
	overlay.clear()
	_expect(overlay.count_cells(tile_set, target) == 0, "nothing after clear")
	scene.free()


## The marks follow the cell shape: neighboring cells share edges, not areas.
func _test_cell_shape() -> void:
	var tile_set: TileSet = TileSet.new()
	tile_set.tile_size = Vector2i(64, 32)
	var square: PackedVector2Array = MapOverlay.cell_shape(tile_set)
	_expect(square == PackedVector2Array([Vector2(-32, -16), Vector2(32, -16), Vector2(32, 16), Vector2(-32, 16)]), "square cell, got %s" % square)

	tile_set.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	var diamond: PackedVector2Array = MapOverlay.cell_shape(tile_set)
	_expect(diamond == PackedVector2Array([Vector2(0, -16), Vector2(32, 0), Vector2(0, 16), Vector2(-32, 0)]), "isometric cell, got %s" % diamond)
	# Two neighbors on an isometric layer touch along one edge.
	var layer: TileMapLayer = TileMapLayer.new()
	layer.tile_set = tile_set
	var offset: Vector2 = layer.map_to_local(layer.get_neighbor_cell(Vector2i.ZERO, TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_SIDE)) - layer.map_to_local(Vector2i.ZERO)
	var shared: int = 0
	for corner: Vector2 in diamond:
		if diamond.has(corner + offset):
			shared += 1
	_expect(shared == 2, "isometric neighbors share 2 corners, got %d" % shared)
	layer.free()

	tile_set.tile_shape = TileSet.TILE_SHAPE_HEXAGON
	tile_set.tile_size = Vector2i(32, 32)
	var hexagon: PackedVector2Array = MapOverlay.cell_shape(tile_set)
	_expect(hexagon.size() == 6 and hexagon[0] == Vector2(0, -16), "pointy-top hexagon, got %s" % hexagon)
	tile_set.tile_offset_axis = TileSet.TILE_OFFSET_AXIS_VERTICAL
	hexagon = MapOverlay.cell_shape(tile_set)
	_expect(hexagon.size() == 6 and hexagon[0] == Vector2(-16, 0), "flat-top hexagon, got %s" % hexagon)


func _test_outside_texture() -> void:
	# 28 cells use the 12 tiles outside the image, and later the removed tiles.
	var outside: Node = (load("res://test_scenes/outside_texture_tilemap.tscn") as PackedScene).instantiate()
	var layer: TileMapLayer = outside.get_node("Ground") as TileMapLayer
	var overlay: MapOverlay = MapOverlay.new()
	var count: int = 0
	for finding: TileSetChecker.Finding in TileSetChecker.check_texture(layer.tile_set):
		overlay.add_finding(layer, finding)
		count += overlay.count_cells(layer.tile_set, finding)
	_expect(count == 28, "28 cells use tiles outside the image, got %d" % count)

	var removed: Node = (load("res://test_scenes/removed_tiles_tilemap.tscn") as PackedScene).instantiate()
	var removed_layer: TileMapLayer = removed.get_node("Ground") as TileMapLayer
	# A second layer with the same TileSet: findings of one layer count only there.
	var other: TileMapLayer = removed_layer.duplicate() as TileMapLayer
	other.clear()
	other.set_cell(Vector2i(0, 0), 0, Vector2i(3, 3), 0)
	removed.add_child(other)
	overlay.clear()
	count = 0
	var findings: Array[TileSetChecker.Finding] = TileSetChecker.check_cells(removed_layer)
	for finding: TileSetChecker.Finding in findings:
		overlay.add_finding(removed_layer, finding)
	for finding: TileSetChecker.Finding in TileSetChecker.check_cells(other):
		overlay.add_finding(other, finding)
	for finding: TileSetChecker.Finding in findings:
		count += overlay.count_cells(removed_layer.tile_set, finding)
	_expect(count == 28, "28 cells use removed tiles on the first layer, got %d" % count)
	outside.free()
	removed.free()


func _first(findings: Array[TileSetChecker.Finding], rule: String) -> TileSetChecker.Finding:
	for finding: TileSetChecker.Finding in findings:
		if finding.rule == rule:
			return finding
	return null


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("  failed: " + label)

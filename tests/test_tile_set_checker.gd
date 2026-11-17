extends SceneTree
## Headless test for tile_set_checker.gd. Exit code 0 = pass.
## godot --headless --path . --script res://tests/test_tile_set_checker.gd

const TileSetChecker := preload("res://addons/scene_kit_2d/tile_set_checker.gd")

var _failures: int = 0


func _init() -> void:
	_test_fixture_missing_collision()
	_test_no_physics_layer()
	_test_terrain_ground()
	_test_terrain_fixture()
	_test_required_counts()
	_test_terrain_tiles()
	_test_junction_fixture()
	_test_corners_fixture()
	_test_shapes()
	_test_out_of_range()
	_test_terrain_shape_skipped()
	_test_outside_texture()
	_test_missing_cells()
	if _failures == 0:
		print("PASS: test_tile_set_checker")
	else:
		printerr("FAIL: %d assertion(s) failed" % _failures)
	quit(1 if _failures > 0 else 0)


func _test_fixture_missing_collision() -> void:
	var tile_set: TileSet = load("res://test_scenes/ground_tileset.tres") as TileSet
	var findings: Array[TileSetChecker.Finding] = TileSetChecker.check_collision(tile_set)
	var found: Array[Vector2i] = []
	for finding: TileSetChecker.Finding in findings:
		_expect(finding.rule == TileSetChecker.RULE_NO_COLLISION, "rule is no_collision")
		_expect(finding.physics_layer == 0, "physics layer is 0")
		found.append(finding.atlas_coords)
	found.sort()
	var expected: Array[Vector2i] = [Vector2i(1, 1), Vector2i(2, 2)]
	_expect(found == expected,"fixture reports (1,1) and (2,2), got %s" % [found])


func _test_no_physics_layer() -> void:
	var tile_set: TileSet = TileSet.new()
	var findings: Array[TileSetChecker.Finding] = TileSetChecker.check_collision(tile_set)
	_expect(findings.size() == 1, "one finding for a TileSet without physics layers")
	if findings.size() == 1:
		_expect(findings[0].rule == TileSetChecker.RULE_NO_PHYSICS_LAYER, "rule is no_physics_layer")


func _test_terrain_ground() -> void:
	# Match Sides. (2, 1) has no terrain; R+B+L+T and B+L are missing.
	var tile_set: TileSet = load("res://test_scenes/ground_tileset.tres") as TileSet
	var found: Array[String] = _describe(TileSetChecker.check_terrain(tile_set))
	var expected: Array[String] = [
		"missing 0/0 T+R+B+L",
		"missing 0/0 B+L",
		"not_assigned 0 (2, 1)",
	]
	expected.sort()
	_expect(found == expected, "ground terrain findings, got %s" % [found])


func _test_terrain_fixture() -> void:
	var tile_set: TileSet = load("res://test_scenes/terrain_tileset.tres") as TileSet
	var found: Array[String] = _describe(TileSetChecker.check_terrain(tile_set))
	var expected: Array[String] = [
		# Path (Match Sides): the single cell and the four ends.
		"missing 0/0 -", "missing 0/0 T", "missing 0/0 R", "missing 0/0 B", "missing 0/0 L",
		# Grass: bottom edge, inner corner open to the top right.
		"missing 1/0 T+TR+R+L+TL", "missing 1/0 T+R+BR+B+BL+L+TL",
		# Grass: the top-right corner tile has no terrain, so it is missing too.
		"missing 1/0 B+BL+L",
		"not_assigned 1 (2, 3)",
		"unused 1/0 (9, 4) T+TR",
	]
	expected.sort()
	_expect(found == expected, "terrain fixture findings, got %s" % [found])


func _test_required_counts() -> void:
	_expect(TileSetChecker.required_combinations(TileSet.TERRAIN_MODE_MATCH_SIDES).size() == 16, "16 for Match Sides")
	_expect(TileSetChecker.required_combinations(TileSet.TERRAIN_MODE_MATCH_CORNERS).size() == 16, "16 for Match Corners")
	_expect(TileSetChecker.required_combinations(TileSet.TERRAIN_MODE_MATCH_CORNERS_AND_SIDES).size() == 47, "47 for Match Corners and Sides")


func _test_terrain_tiles() -> void:
	var tile_set: TileSet = load("res://test_scenes/terrain_tileset.tres") as TileSet
	var tiles: Dictionary[String, TileSetChecker.TileRef] = TileSetChecker.terrain_tiles(tile_set)
	var counts: Dictionary[String, int] = {}
	for key: String in tiles:
		var prefix: String = key.get_slice(":", 0) + ":" + key.get_slice(":", 1)
		counts[prefix] = counts.get(prefix, 0) + 1
	# Path 11 of 16, Grass 44 of 47 (unused and no-terrain tiles left out), Grass OK 47.
	_expect(counts.get("0:0", 0) == 11, "path tiles, got %s" % [counts])
	_expect(counts.get("1:0", 0) == 44, "grass tiles, got %s" % [counts])
	_expect(counts.get("2:0", 0) == 47, "grass ok tiles, got %s" % [counts])


func _test_junction_fixture() -> void:
	# Field lacks the 18 junction pieces; Field OK has all 47.
	var tile_set: TileSet = load("res://test_scenes/junction_tileset.tres") as TileSet
	var findings: Array[TileSetChecker.Finding] = TileSetChecker.check_terrain(tile_set)
	var field: int = 0
	for finding: TileSetChecker.Finding in findings:
		_expect(finding.rule == TileSetChecker.RULE_TERRAIN_MISSING_COMBINATION and finding.terrain_set == 0, "junction finding %s set %d" % [finding.rule, finding.terrain_set])
		field += 1
	_expect(field == 18, "18 junction pieces missing, got %d" % field)


func _test_corners_fixture() -> void:
	# Corner (Match Corners) lacks NE alone and the diagonal NE + SW; Corner OK has all 16.
	var tile_set: TileSet = load("res://test_scenes/corners_tileset.tres") as TileSet
	var found: Array[String] = _describe(TileSetChecker.check_terrain(tile_set))
	var expected: Array[String] = ["missing 0/0 TR", "missing 0/0 TR+BL"]
	expected.sort()
	_expect(found == expected, "corners fixture findings, got %s" % [found])
	var tiles: Dictionary[String, TileSetChecker.TileRef] = TileSetChecker.terrain_tiles(tile_set)
	var counts: Dictionary[String, int] = {}
	for key: String in tiles:
		var prefix: String = key.get_slice(":", 0)
		counts[prefix] = counts.get(prefix, 0) + 1
	_expect(counts.get("0", 0) == 14 and counts.get("1", 0) == 16, "corners tiles, got %s" % [counts])


func _test_shapes() -> void:
	var sides: TileSet.TerrainMode = TileSet.TERRAIN_MODE_MATCH_SIDES
	var both: TileSet.TerrainMode = TileSet.TERRAIN_MODE_MATCH_CORNERS_AND_SIDES
	# Bits: T=1 TR=2 R=4 BR=8 B=16 BL=32 L=64 TL=128.
	_expect_shape(0, sides, "isolated", [])
	_expect_shape(1, sides, "dead_end", [0])
	_expect_shape(64, both, "dead_end", [6])
	_expect_shape(1 | 16, sides, "straight", [0])
	_expect_shape(4 | 64, sides, "straight", [2])
	_expect_shape(1 | 4, sides, "turn", [0, 2])
	_expect_shape(1 | 4 | 16, sides, "t_junction", [6])
	_expect_shape(1 | 4 | 16 | 64, sides, "cross", [])
	_expect_shape(16 | 32 | 64, both, "outer_corner", [1])  # Top-right corner of an area.
	_expect_shape(1 | 2 | 4 | 64 | 128, both, "edge", [4])  # Bottom edge.
	_expect_shape(255 & ~2, both, "inner_corner", [1])
	_expect_shape(255, both, "inner", [])
	_expect_shape(1 | 4 | 16 | 64 | 2, both, "other", [])  # Cross with one corner.
	_expect_shape(2, TileSet.TERRAIN_MODE_MATCH_CORNERS, "other", [])
	# Every combination gets a shape result without errors.
	for mask: int in TileSetChecker.required_combinations(both):
		_expect(TileSetChecker.classify_shape(mask, both).has("kind"), "shape of %d" % mask)


func _test_terrain_shape_skipped() -> void:
	# Terrains on non-square tiles are not checked, and the dock says so.
	var tile_set: TileSet = (load("res://test_scenes/ground_tileset.tres") as TileSet).duplicate(true) as TileSet
	_expect(not TileSetChecker.is_terrain_check_skipped(tile_set), "square terrains are checked")
	tile_set.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	_expect(TileSetChecker.is_terrain_check_skipped(tile_set), "isometric terrains are skipped")
	_expect(TileSetChecker.check_terrain(tile_set).is_empty(), "no terrain findings when skipped")
	tile_set.remove_terrain_set(0)
	_expect(not TileSetChecker.is_terrain_check_skipped(tile_set), "nothing skipped without terrain sets")


func _test_out_of_range() -> void:
	# ground_tileset.tres with (0, 0) in terrain set 3 and (1, 0) on terrain 2;
	# only terrain set 0 with terrain 0 exists. Their shapes count as missing.
	var tile_set: TileSet = load("res://test_scenes/out_of_range_tileset.tres") as TileSet
	var found: Array[String] = _describe(TileSetChecker.check_terrain(tile_set))
	var expected: Array[String] = [
		"set_out_of_range 3 (0, 0)",
		"terrain_out_of_range 0/2 (1, 0)",
		"missing 0/0 -",  # (0, 0) connects to nothing.
		"missing 0/0 R",  # (1, 0)
		"missing 0/0 T+R+B+L",
		"missing 0/0 B+L",
		"not_assigned 0 (2, 1)",
	]
	expected.sort()
	_expect(found == expected, "out-of-range findings, got %s" % [found])


func _test_outside_texture() -> void:
	# ground_tileset.tres on the top-left 2x2 tiles of its image: the other 12
	# tiles are outside. Godot fails to create them on load (expected errors).
	var tile_set: TileSet = load("res://test_scenes/outside_texture_tileset.tres") as TileSet
	var findings: Array[TileSetChecker.Finding] = TileSetChecker.check_texture(tile_set)
	var found: Array[Vector2i] = []
	for finding: TileSetChecker.Finding in findings:
		_expect(finding.rule == TileSetChecker.RULE_TILE_OUTSIDE_TEXTURE and finding.source_id == 0 and finding.alternative == -1, "outside finding %s" % finding.rule)
		found.append(finding.atlas_coords)
	var expected: Array[Vector2i] = []
	for y: int in 4:
		for x: int in 4:
			if x >= 2 or y >= 2:
				expected.append(Vector2i(x, y))
	_expect(found == expected, "12 tiles outside, by row, got %s" % [found])
	var atlas: TileSetAtlasSource = tile_set.get_source(0) as TileSetAtlasSource
	_expect(TileSetChecker.tile_region(atlas, Vector2i(3, 3)) == Rect2i(48, 48, 16, 16), "region of a tile Godot failed to create, got %s" % TileSetChecker.tile_region(atlas, Vector2i(3, 3)))

	# The same tiles while the editor is open: they exist and stick out.
	var shrunk: TileSet = (load("res://test_scenes/ground_tileset.tres") as TileSet).duplicate(true) as TileSet
	var shrunk_atlas: TileSetAtlasSource = shrunk.get_source(0) as TileSetAtlasSource
	shrunk_atlas.texture = atlas.texture
	_expect(shrunk_atlas.get_tiles_count() == 16, "tiles stay when the image shrinks")
	_expect(TileSetChecker.check_texture(shrunk).size() == 12, "12 tiles stick out, got %d" % TileSetChecker.check_texture(shrunk).size())

	_expect(TileSetChecker.check_texture(load("res://test_scenes/ground_tileset.tres") as TileSet).is_empty(), "none in the ground fixture")
	_expect(TileSetChecker.check_texture(load("res://test_scenes/removed_tiles_tileset.tres") as TileSet).is_empty(), "none after removing them")


func _test_missing_cells() -> void:
	# After Remove Tiles Outside the Texture, the cells that used the 12 tiles stay.
	var scene: Node = (load("res://test_scenes/removed_tiles_tilemap.tscn") as PackedScene).instantiate()
	var layer: TileMapLayer = scene.get_node("Ground") as TileMapLayer
	var findings: Array[TileSetChecker.Finding] = TileSetChecker.check_cells(layer)
	var found: Array[Vector2i] = []
	for finding: TileSetChecker.Finding in findings:
		_expect(finding.rule == TileSetChecker.RULE_CELL_MISSING_TILE and finding.layer == layer and finding.alternative == 0, "missing cell finding %s" % finding.rule)
		found.append(finding.atlas_coords)
	found.sort()
	var expected: Array[Vector2i] = [
		Vector2i(0, 2), Vector2i(0, 3), Vector2i(1, 2), Vector2i(1, 3), Vector2i(2, 0), Vector2i(2, 1),
		Vector2i(2, 2), Vector2i(2, 3), Vector2i(3, 0), Vector2i(3, 1), Vector2i(3, 2), Vector2i(3, 3),
	]
	expected.sort()
	_expect(found == expected, "12 removed tiles used on the map, got %s" % [found])
	scene.free()

	# A source that does not exist, and no findings on the fixtures that are fine.
	scene = (load("res://test_scenes/broken_tilemap.tscn") as PackedScene).instantiate()
	layer = scene.get_node("Ground") as TileMapLayer
	_expect(TileSetChecker.check_cells(layer).is_empty(), "no missing cells in the ground fixture")
	layer.set_cell(Vector2i(40, 0), 7, Vector2i(0, 0), 0)
	findings = TileSetChecker.check_cells(layer)
	_expect(findings.size() == 1 and findings[0].source_id == 7, "missing source found, got %d" % findings.size())
	scene.free()
	scene = (load("res://test_scenes/outside_texture_tilemap.tscn") as PackedScene).instantiate()
	_expect(TileSetChecker.check_cells(scene.get_node("Ground") as TileMapLayer).is_empty(), "tiles outside the image are not missing cells")
	scene.free()


func _expect_shape(mask: int, mode: TileSet.TerrainMode, kind: String, dirs: Array) -> void:
	var shape: Dictionary = TileSetChecker.classify_shape(mask, mode)
	# str() compares a typed and an untyped array by their elements.
	_expect(shape["kind"] == kind and str(shape["dirs"]) == str(dirs), "shape of %d: want %s %s, got %s" % [mask, kind, dirs, shape])


## Short, sorted descriptions so a whole result compares in one assertion.
func _describe(findings: Array[TileSetChecker.Finding]) -> Array[String]:
	var result: Array[String] = []
	for finding: TileSetChecker.Finding in findings:
		match finding.rule:
			TileSetChecker.RULE_TERRAIN_NOT_ASSIGNED:
				result.append("not_assigned %d %s" % [finding.terrain_set, finding.atlas_coords])
			TileSetChecker.RULE_TERRAIN_UNUSED_COMBINATION:
				result.append("unused %d/%d %s %s" % [finding.terrain_set, finding.terrain, finding.atlas_coords, _mask_name(finding.terrain_mask)])
			TileSetChecker.RULE_TERRAIN_SET_OUT_OF_RANGE:
				result.append("set_out_of_range %d %s" % [finding.terrain_set, finding.atlas_coords])
			TileSetChecker.RULE_TERRAIN_OUT_OF_RANGE:
				result.append("terrain_out_of_range %d/%d %s" % [finding.terrain_set, finding.terrain, finding.atlas_coords])
			TileSetChecker.RULE_TERRAIN_MISSING_COMBINATION:
				result.append("missing %d/%d %s" % [finding.terrain_set, finding.terrain, _mask_name(finding.terrain_mask)])
			_:
				result.append(finding.rule)
	result.sort()
	return result


## Mask bits in NEIGHBORS order; "-" = connects to nothing.
func _mask_name(mask: int) -> String:
	var names: PackedStringArray = ["T", "TR", "R", "BR", "B", "BL", "L", "TL"]
	var parts: PackedStringArray = []
	for bit: int in 8:
		if mask & (1 << bit):
			parts.append(names[bit])
	return "+".join(parts) if not parts.is_empty() else "-"


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("  failed: " + label)

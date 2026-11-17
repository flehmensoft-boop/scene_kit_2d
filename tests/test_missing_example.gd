extends SceneTree
## Headless test for missing_example.gd (the painted cells around a missing
## tile). Exit code 0 = pass.
## godot --headless --path . --script res://tests/test_missing_example.gd

const TileSetChecker := preload("res://addons/scene_kit_2d/tile_set_checker.gd")
const MissingExample := preload("res://addons/scene_kit_2d/missing_example.gd")

var _failures: int = 0


func _init() -> void:
	_test_center_matches_mask()
	_test_dead_end()
	_test_outer_corner()
	_test_size()
	_test_corners()
	if _failures == 0:
		print("PASS: test_missing_example")
	else:
		printerr("FAIL: %d assertion(s) failed" % _failures)
	quit(1 if _failures > 0 else 0)


## The cells around the X must make terrain painting want exactly the
## missing tile, and every neighbor must be a combination Godot uses.
func _test_center_matches_mask() -> void:
	for mode: TileSet.TerrainMode in [TileSet.TERRAIN_MODE_MATCH_SIDES, TileSet.TERRAIN_MODE_MATCH_CORNERS_AND_SIDES]:
		var required: Array[int] = TileSetChecker.required_combinations(mode)
		for mask: int in required:
			var center: int = MissingExample.cell_mask(mask, Vector2i.ZERO, mode)
			_expect(center == mask, "mode %d mask %d: center is %d" % [mode, mask, center])
			for y: int in range(-MissingExample.RADIUS, MissingExample.RADIUS + 1):
				for x: int in range(-MissingExample.RADIUS, MissingExample.RADIUS + 1):
					if not MissingExample.is_painted(mask, Vector2i(x, y)):
						continue
					var cell: int = MissingExample.cell_mask(mask, Vector2i(x, y), mode)
					_expect(cell in required, "mode %d mask %d: cell (%d, %d) is %d" % [mode, mask, x, y, cell])


func _test_dead_end() -> void:
	# Dead end to the top: a path comes from the top and stops at the X.
	var mode: TileSet.TerrainMode = TileSet.TERRAIN_MODE_MATCH_SIDES
	_expect(MissingExample.is_painted(1, Vector2i(0, -2)), "path continues upward")
	_expect(not MissingExample.is_painted(1, Vector2i(0, 1)), "nothing below")
	_expect(not MissingExample.is_painted(1, Vector2i(1, -1)), "nothing beside the path")
	_expect(MissingExample.cell_mask(1, Vector2i(0, -1), mode) == (1 | 16), "the tile above is straight")


func _test_outer_corner() -> void:
	# Bottom + bottom left + left: the X is the top-right corner of an area.
	var mode: TileSet.TerrainMode = TileSet.TERRAIN_MODE_MATCH_CORNERS_AND_SIDES
	var mask: int = 16 | 32 | 64
	_expect(MissingExample.is_painted(mask, Vector2i(-2, 2)), "area extends to the bottom left")
	_expect(not MissingExample.is_painted(mask, Vector2i(1, 0)), "nothing to the right")
	# The cell left of the X is on the top edge: R, BR, B, BL, L.
	_expect(MissingExample.cell_mask(mask, Vector2i(-1, 0), mode) == (4 | 8 | 16 | 32 | 64), "top edge left of the X")


func _test_size() -> void:
	var tile_set: TileSet = load("res://test_scenes/terrain_tileset.tres") as TileSet
	var example: MissingExample = MissingExample.new()
	example.setup(tile_set, 0, 0, 1, TileSetChecker.terrain_tiles(tile_set))
	# 24 px tiles: scale 1, 5 x 5 cells.
	_expect(example.custom_minimum_size == Vector2(120, 120), "size, got %s" % example.custom_minimum_size)
	_expect(example.get_cell_rect(Vector2i.ZERO) == Rect2(48, 48, 24, 24), "center cell rect")
	example.free()


func _test_corners() -> void:
	# Match Corners draws the tile's shape large; same size as the other modes.
	var tile_set: TileSet = load("res://test_scenes/corners_tileset.tres") as TileSet
	var example: MissingExample = MissingExample.new()
	example.setup(tile_set, 0, 0, 2, TileSetChecker.terrain_tiles(tile_set))
	_expect(example.custom_minimum_size == Vector2(120, 120), "corners size, got %s" % example.custom_minimum_size)
	_expect(example.get_cell_rect(Vector2i.ZERO) == Rect2(48, 48, 24, 24), "corners center cell rect")
	example.free()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("  failed: " + message)

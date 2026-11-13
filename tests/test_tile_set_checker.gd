extends SceneTree
## Headless test for tile_set_checker.gd. Exit code 0 = pass.
## godot --headless --path . --script res://tests/test_tile_set_checker.gd

const TileSetChecker := preload("res://addons/scene_kit_2d/tile_set_checker.gd")

var _failures: int = 0


func _init() -> void:
	_test_fixture_missing_collision()
	_test_no_physics_layer()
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


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("  failed: " + label)

extends SceneTree
## Headless test for atlas_preview.gd hit-testing and tooltips. Exit code 0 = pass.
## godot --headless --path . --script res://tests/test_atlas_preview.gd

const AtlasPreview := preload("res://addons/scene_kit_2d/atlas_preview.gd")

var _failures: int = 0


func _init() -> void:
	var tile_set: TileSet = load("res://test_scenes/ground_tileset.tres") as TileSet
	var atlas: TileSetAtlasSource = tile_set.get_source(tile_set.get_source_id(0)) as TileSetAtlasSource

	var marks: Dictionary[Vector2i, String] = {Vector2i(1, 1): "no collision"}
	var preview: AtlasPreview = AtlasPreview.new()
	preview.size = Vector2(200, 0)  # 64 px texture -> integer scale 3
	preview.setup(atlas, marks)

	_expect(is_equal_approx(preview.custom_minimum_size.y, 192.0), "height follows scale 3, got %s" % preview.custom_minimum_size.y)
	_expect(preview.get_tile_rect(Vector2i(1, 1)) == Rect2(48, 48, 48, 48), "tile (1,1) rect, got %s" % preview.get_tile_rect(Vector2i(1, 1)))
	_expect(preview._tile_at(Vector2(50, 50)) == Vector2i(1, 1), "hit (1,1)")
	_expect(preview._tile_at(Vector2(190, 10)) == Vector2i(3, 0), "hit (3,0)")
	_expect(preview._tile_at(Vector2(195, 10)) == AtlasPreview.NO_TILE, "outside texture is no tile")
	_expect(preview._get_tooltip(Vector2(50, 50)).contains("no collision"), "tooltip of marked tile")
	_expect(preview._get_tooltip(Vector2(10, 10)) == "(0, 0)", "tooltip of plain tile")

	# Scaled down (64 px texture in 32 px): tiles are 8 px, marks stay 12 px.
	preview.size = Vector2(32, 0)
	var mark: Rect2 = preview.get_mark_rect(Vector2i(1, 1))
	_expect(preview.get_tile_rect(Vector2i(1, 1)).size == Vector2(8, 8), "tile shrinks to 8 px")
	_expect(mark.size == Vector2(12, 12), "mark keeps minimum size, got %s" % mark.size)
	_expect(mark.get_center() == preview.get_tile_rect(Vector2i(1, 1)).get_center(), "mark is centered on the tile")
	preview.free()

	if _failures == 0:
		print("PASS: test_atlas_preview")
	else:
		printerr("FAIL: %d assertion(s) failed" % _failures)
	quit(1 if _failures > 0 else 0)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("  failed: " + label)

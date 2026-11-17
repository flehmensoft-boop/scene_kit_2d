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
	preview.setup(atlas, marks)
	preview.fit_width = 200.0  # 64 px texture -> integer scale 3

	_expect(preview.custom_minimum_size.is_equal_approx(Vector2(192, 192)), "size follows scale 3, got %s" % preview.custom_minimum_size)
	_expect(preview.get_tile_rect(Vector2i(1, 1)) == Rect2(48, 48, 48, 48), "tile (1,1) rect, got %s" % preview.get_tile_rect(Vector2i(1, 1)))
	_expect(preview.get_tile_at(Vector2(50, 50)) == Vector2i(1, 1), "hit (1,1)")
	_expect(preview.get_tile_at(Vector2(190, 10)) == Vector2i(3, 0), "hit (3,0)")
	_expect(preview.get_tile_at(Vector2(195, 10)) == AtlasPreview.NO_TILE, "outside texture is no tile")
	_expect(preview._get_tooltip(Vector2(50, 50)).contains("no collision"), "tooltip of marked tile")
	_expect(preview._get_tooltip(Vector2(10, 10)) == "(0, 0)", "tooltip of plain tile")

	# Large tiles: fitting stops at MAX_FIT_TILE_SIZE (and never below scale 1).
	var large: TileSetAtlasSource = atlas.duplicate() as TileSetAtlasSource
	large.texture_region_size = Vector2i(48, 48)
	var large_preview: AtlasPreview = AtlasPreview.new()
	large_preview.setup(large, {} as Dictionary[Vector2i, String])
	large_preview.fit_width = 1000.0
	_expect(is_equal_approx(large_preview.get_scale_factor(), 2.0), "48 px tiles fit at most 2x, got %s" % large_preview.get_scale_factor())
	large.texture_region_size = Vector2i(64, 32)
	large_preview.fit_width = 1000.0
	_expect(is_equal_approx(large_preview.get_scale_factor(), 2.0), "64 px wide tiles fit at most 2x, got %s" % large_preview.get_scale_factor())
	large_preview.free()

	# Scaled down (64 px texture in 32 px): tiles are 8 px, marks stay 12 px.
	preview.fit_width = 32.0
	var mark: Rect2 = preview.get_mark_rect(Vector2i(1, 1))
	_expect(preview.get_tile_rect(Vector2i(1, 1)).size == Vector2(8, 8), "tile shrinks to 8 px")
	_expect(mark.size == Vector2(12, 12), "mark keeps minimum size, got %s" % mark.size)
	_expect(mark.get_center() == preview.get_tile_rect(Vector2i(1, 1)).get_center(), "mark is centered on the tile")

	# Ctrl + wheel zoom: steps from the fit scale, then ignores fit_width.
	preview.fit_width = 200.0
	var ratio: float = preview.zoom_step(1)
	_expect(is_equal_approx(preview.get_scale_factor(), 4.0), "zoom in 3 -> 4, got %s" % preview.get_scale_factor())
	_expect(is_equal_approx(ratio, 4.0 / 3.0), "zoom ratio 4/3, got %s" % ratio)
	_expect(preview.custom_minimum_size.is_equal_approx(Vector2(256, 256)), "size follows zoom, got %s" % preview.custom_minimum_size)
	preview.fit_width = 32.0
	_expect(is_equal_approx(preview.get_scale_factor(), 4.0), "zoom survives a resize")
	preview.zoom_step(-1)
	preview.zoom_step(-1)
	_expect(is_equal_approx(preview.get_scale_factor(), 2.0), "zoom out 4 -> 3 -> 2, got %s" % preview.get_scale_factor())
	for i: int in 20:
		preview.zoom_step(1)
	_expect(is_equal_approx(preview.zoom_step(1), 1.0), "ratio is 1 at the max level")

	# Click on release; a left + right drag pans and does not click.
	preview.fit_width = 200.0
	preview._user_scale = 0.0
	var clicks: Array[Vector2i] = []
	var pans: Array[Vector2] = []
	preview.tile_clicked.connect(func(c: Vector2i) -> void: clicks.append(c))
	preview.panned.connect(func(r: Vector2) -> void: pans.append(r))
	preview._gui_input(_button(MOUSE_BUTTON_LEFT, true, MOUSE_BUTTON_MASK_LEFT))
	_expect(clicks.is_empty(), "no click on press")
	preview._gui_input(_button(MOUSE_BUTTON_LEFT, false, 0))
	_expect(clicks.size() == 1 and clicks[0] == Vector2i(1, 1), "click on release, got %s" % [clicks])
	clicks.clear()
	preview._gui_input(_button(MOUSE_BUTTON_LEFT, true, MOUSE_BUTTON_MASK_LEFT))
	preview._gui_input(_button(MOUSE_BUTTON_RIGHT, true, MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT))
	preview._gui_input(_motion(Vector2(5, -3), MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT))
	preview._gui_input(_button(MOUSE_BUTTON_RIGHT, false, MOUSE_BUTTON_MASK_LEFT))
	preview._gui_input(_button(MOUSE_BUTTON_LEFT, false, 0))
	_expect(pans.size() == 1 and pans[0] == Vector2(5, -3), "left + right drag pans, got %s" % [pans])
	_expect(clicks.is_empty(), "no click after a pan")
	preview._gui_input(_motion(Vector2(1, 1), MOUSE_BUTTON_MASK_LEFT))
	_expect(pans.size() == 1, "left drag alone does not pan")
	preview._gui_input(_motion(Vector2(2, 2), MOUSE_BUTTON_MASK_MIDDLE))
	_expect(pans.size() == 2, "middle drag pans")
	preview.free()
	_test_outside_texture()

	if _failures == 0:
		print("PASS: test_atlas_preview")
	else:
		printerr("FAIL: %d assertion(s) failed" % _failures)
	quit(1 if _failures > 0 else 0)


func _test_outside_texture() -> void:
	# 32 px image whose 16 px tiles reach to 64 px: the preview covers them.
	var tile_set: TileSet = load("res://test_scenes/outside_texture_tileset.tres") as TileSet
	var atlas: TileSetAtlasSource = tile_set.get_source(0) as TileSetAtlasSource
	var marks: Dictionary[Vector2i, String] = {Vector2i(3, 3): "outside", Vector2i(2, 0): "outside"}
	var preview: AtlasPreview = AtlasPreview.new()
	preview.setup(atlas, marks)
	preview.fit_width = 130.0  # 64 px content -> integer scale 2
	_expect(preview.custom_minimum_size.is_equal_approx(Vector2(128, 128)), "size covers the tiles outside, got %s" % preview.custom_minimum_size)
	_expect(preview.get_tile_rect(Vector2i(3, 3)) == Rect2(96, 96, 32, 32), "rect of a tile outside, got %s" % preview.get_tile_rect(Vector2i(3, 3)))
	_expect(preview.get_tile_at(Vector2(100, 100)) == Vector2i(3, 3), "hit a tile outside")
	_expect(preview.get_tile_at(Vector2(100, 70)) == AtlasPreview.NO_TILE, "unmarked area outside is no tile")
	preview.free()


func _button(index: MouseButton, pressed: bool, mask: int) -> InputEventMouseButton:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = index
	event.pressed = pressed
	event.button_mask = mask
	event.position = Vector2(50, 50)  # Tile (1, 1) at scale 3.
	return event


func _motion(relative: Vector2, mask: int) -> InputEventMouseMotion:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.relative = relative
	event.button_mask = mask
	event.position = Vector2(50, 50)
	return event


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("  failed: " + label)

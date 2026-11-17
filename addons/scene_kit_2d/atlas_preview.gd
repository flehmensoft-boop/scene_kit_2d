@tool
extends Control
## Draws a TileSetAtlasSource texture and marks tiles that have findings.
## Fits the given width until the user zooms with Ctrl + mouse wheel.
## Marked tiles outside the texture are drawn as frames on the empty area
## beyond it.

signal tile_clicked(coords: Vector2i)
## Emitted after a zoom. Content under local_position (old scale) should be
## kept under the mouse by scrolling by local_position * (ratio - 1).
signal zoomed(local_position: Vector2, ratio: float)
## Emitted while dragging to pan (left + right, middle, or Space + left).
## The view should scroll by -relative.
signal panned(relative: Vector2)

const TileSetChecker := preload("res://addons/scene_kit_2d/tile_set_checker.gd")

const NO_TILE: Vector2i = Vector2i(-1, -1)
const MAX_FIT_SCALE: float = 8.0
## Fitting never draws a tile larger than this (a single large tile would
## otherwise fill the dock).
const MAX_FIT_TILE_SIZE: float = 128.0
const ZOOM_LEVELS: Array[float] = [0.125, 0.25, 1.0 / 3.0, 0.5, 2.0 / 3.0, 1.0, 1.5, 2.0, 3.0, 4.0, 6.0, 8.0, 12.0, 16.0, 24.0, 32.0]
const MIN_MARK_SIZE: float = 12.0
const MIN_GRID_SIZE: float = 6.0
const GRID_COLOR: Color = Color(1.0, 1.0, 1.0, 0.25)
const MARK_COLOR: Color = Color(1.0, 0.2, 0.2)
const MARK_FILL: Color = Color(1.0, 0.2, 0.2, 0.3)
const HIGHLIGHT_COLOR: Color = Color(1.0, 0.85, 0.1)
## Edge of the texture, drawn when marks reach beyond it.
const TEXTURE_EDGE_COLOR: Color = Color(1.0, 1.0, 1.0, 0.6)

var atlas: TileSetAtlasSource
## Tooltip text per marked tile. Its keys are the tiles drawn as marked.
var marks: Dictionary[Vector2i, String] = {}
## Shown at the end of every tooltip (how to zoom and pan).
var hint: String = ""
## Width to fit the texture into while the user has not zoomed.
var fit_width: float = 0.0:
	set(value):
		fit_width = value
		_update_min_size()
		queue_redraw()

var _user_scale: float = 0.0  # 0 = fit to fit_width
var _highlighted: Vector2i = NO_TILE
var _blink_visible: bool = true
var _blink_tween: Tween
var _dragged: bool = false  # A pan happened since the buttons went down.


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = " "  # Non-empty so that _get_tooltip() is asked.


func setup(source: TileSetAtlasSource, tile_marks: Dictionary[Vector2i, String]) -> void:
	atlas = source
	marks = tile_marks
	_update_min_size()
	queue_redraw()


## Blinks a frame around the tile, then keeps it framed.
func highlight(coords: Vector2i) -> void:
	_highlighted = coords
	_blink_visible = true
	if _blink_tween != null:
		_blink_tween.kill()
	_blink_tween = create_tween().set_loops(6)
	_blink_tween.tween_callback(_toggle_blink).set_delay(0.15)
	queue_redraw()


func clear_highlight() -> void:
	_highlighted = NO_TILE
	if _blink_tween != null:
		_blink_tween.kill()
	queue_redraw()


## Zooms one step in (direction > 0) or out (direction < 0). Returns the
## ratio new_scale / old_scale (1.0 when already at the limit).
func zoom_step(direction: int) -> float:
	var old_scale: float = get_scale_factor()
	var new_scale: float = old_scale
	if direction > 0:
		for level: float in ZOOM_LEVELS:
			if level > old_scale + 0.001:
				new_scale = level
				break
	else:
		for index: int in range(ZOOM_LEVELS.size() - 1, -1, -1):
			if ZOOM_LEVELS[index] < old_scale - 0.001:
				new_scale = ZOOM_LEVELS[index]
				break
	_user_scale = new_scale
	_update_min_size()
	queue_redraw()
	return new_scale / old_scale


func get_scale_factor() -> float:
	if _user_scale > 0.0:
		return _user_scale
	if atlas == null or atlas.texture == null or fit_width <= 0.0:
		return 1.0
	var tile_size: Vector2i = atlas.texture_region_size
	var max_scale: float = maxf(1.0, MAX_FIT_TILE_SIZE / maxi(tile_size.x, tile_size.y))
	var scale_factor: float = minf(fit_width / _content_size().x, minf(MAX_FIT_SCALE, max_scale))
	if scale_factor >= 1.0:
		scale_factor = floorf(scale_factor)  # Integer scale keeps pixel art sharp.
	return scale_factor


## Rect of the tile in this control's coordinates.
func get_tile_rect(coords: Vector2i) -> Rect2:
	var scale_factor: float = get_scale_factor()
	var region: Rect2 = Rect2(_tile_region(coords))
	return Rect2(region.position * scale_factor, region.size * scale_factor)


## Tile rect enlarged around its center to at least MIN_MARK_SIZE, so marks
## stay visible when a large atlas is scaled down.
func get_mark_rect(coords: Vector2i) -> Rect2:
	var rect: Rect2 = get_tile_rect(coords)
	var mark_size: Vector2 = rect.size.max(Vector2(MIN_MARK_SIZE, MIN_MARK_SIZE))
	return Rect2(rect.get_center() - mark_size / 2.0, mark_size)


func get_tile_at(local_position: Vector2) -> Vector2i:
	if atlas == null:
		return NO_TILE
	for tile_index: int in atlas.get_tiles_count():
		var coords: Vector2i = atlas.get_tile_id(tile_index)
		if get_tile_rect(coords).has_point(local_position):
			return coords
	for coords: Vector2i in marks:  # Tiles Godot failed to create.
		if get_tile_rect(coords).has_point(local_position):
			return coords
	return NO_TILE


func _draw() -> void:
	if atlas == null or atlas.texture == null:
		return
	var texture_size: Vector2 = atlas.texture.get_size()
	var texture_rect: Rect2 = Rect2(Vector2.ZERO, texture_size * get_scale_factor())
	draw_texture_rect(atlas.texture, texture_rect, false)
	if not _content_size().is_equal_approx(texture_size):
		draw_rect(texture_rect, TEXTURE_EDGE_COLOR, false, 1.0)
		for coords: Vector2i in marks:
			draw_rect(get_tile_rect(coords), GRID_COLOR, false, 1.0)

	# A grid of tiny tiles is noise; draw it only when tiles are big enough.
	if atlas.get_tiles_count() > 0 and get_tile_rect(atlas.get_tile_id(0)).size.x >= MIN_GRID_SIZE:
		for tile_index: int in atlas.get_tiles_count():
			draw_rect(get_tile_rect(atlas.get_tile_id(tile_index)), GRID_COLOR, false, 1.0)

	for coords: Vector2i in marks:
		if not atlas.has_tile(coords):
			continue
		var rect: Rect2 = get_mark_rect(coords)
		draw_rect(rect, MARK_FILL, true)
		draw_line(rect.position, rect.end, MARK_COLOR, 2.0)
		draw_line(Vector2(rect.end.x, rect.position.y), Vector2(rect.position.x, rect.end.y), MARK_COLOR, 2.0)
		draw_rect(rect, MARK_COLOR, false, 2.0)

	if _highlighted != NO_TILE and _blink_visible and atlas.has_tile(_highlighted):
		draw_rect(get_mark_rect(_highlighted).grow(2.0), HIGHLIGHT_COLOR, false, 3.0)


func _get_tooltip(at_position: Vector2) -> String:
	var coords: Vector2i = get_tile_at(at_position)
	var lines: PackedStringArray = []
	if coords != NO_TILE:
		lines.append("(%d, %d)" % [coords.x, coords.y])
		if marks.has(coords):
			lines.append(marks[coords])
	if not hint.is_empty():
		lines.append(hint)
	return "\n".join(lines)


func _gui_input(event: InputEvent) -> void:
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null:
		if _is_pan_drag(motion.button_mask):
			_dragged = true
			mouse_default_cursor_shape = Control.CURSOR_DRAG
			panned.emit(motion.relative)
			accept_event()
		return

	var button: InputEventMouseButton = event as InputEventMouseButton
	if button == null:
		return
	var wheel: bool = button.button_index == MOUSE_BUTTON_WHEEL_UP or button.button_index == MOUSE_BUTTON_WHEEL_DOWN
	if wheel:
		if button.pressed and button.is_command_or_control_pressed():
			var ratio: float = zoom_step(1 if button.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
			if not is_equal_approx(ratio, 1.0):
				zoomed.emit(button.position, ratio)
			accept_event()  # Keep the ScrollContainer from scrolling too.
		return

	if button.pressed:
		return
	# A click is decided on release, so that the left button of a
	# left + right pan does not select a tile.
	var released_all: bool = button.button_mask == 0
	if button.button_index == MOUSE_BUTTON_LEFT and released_all and not _dragged:
		var coords: Vector2i = get_tile_at(button.position)
		if coords != NO_TILE:
			tile_clicked.emit(coords)
			accept_event()
	if released_all:
		_dragged = false
		mouse_default_cursor_shape = Control.CURSOR_ARROW


func _is_pan_drag(mask: int) -> bool:
	if mask & MOUSE_BUTTON_MASK_MIDDLE:
		return true
	if mask & MOUSE_BUTTON_MASK_LEFT:
		return bool(mask & MOUSE_BUTTON_MASK_RIGHT) or Input.is_key_pressed(KEY_SPACE)
	return false


func _update_min_size() -> void:
	if atlas == null or atlas.texture == null:
		return
	var new_size: Vector2 = _content_size() * get_scale_factor()
	if not custom_minimum_size.is_equal_approx(new_size):
		custom_minimum_size = new_size


## Texture region of the tile, also for a tile Godot failed to create
## (get_tile_texture_region() returns an empty rect for it).
func _tile_region(coords: Vector2i) -> Rect2i:
	var region: Rect2i = atlas.get_tile_texture_region(coords) if atlas.get_tile_at_coords(coords) == coords else Rect2i()
	if region.has_area():
		return region
	return TileSetChecker.tile_region(atlas, coords)


## Texture size, enlarged to cover marked tiles outside the texture.
func _content_size() -> Vector2:
	var rect: Rect2 = Rect2(Vector2.ZERO, atlas.texture.get_size())
	for coords: Vector2i in marks:
		rect = rect.merge(Rect2(_tile_region(coords)))
	return rect.size


func _toggle_blink() -> void:
	_blink_visible = not _blink_visible
	queue_redraw()

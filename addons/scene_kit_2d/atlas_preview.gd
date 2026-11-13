@tool
extends Control
## Draws a TileSetAtlasSource texture and marks tiles that have findings.

signal tile_clicked(coords: Vector2i)

const NO_TILE: Vector2i = Vector2i(-1, -1)
const MAX_SCALE: float = 8.0
const MIN_MARK_SIZE: float = 12.0
const MIN_GRID_SIZE: float = 6.0
const GRID_COLOR: Color = Color(1.0, 1.0, 1.0, 0.25)
const MARK_COLOR: Color = Color(1.0, 0.2, 0.2)
const MARK_FILL: Color = Color(1.0, 0.2, 0.2, 0.3)
const HIGHLIGHT_COLOR: Color = Color(1.0, 0.85, 0.1)

var atlas: TileSetAtlasSource
## Tooltip text per marked tile. Its keys are the tiles drawn as marked.
var marks: Dictionary[Vector2i, String] = {}

var _highlighted: Vector2i = NO_TILE
var _blink_visible: bool = true
var _blink_tween: Tween


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = " "  # Non-empty so that _get_tooltip() is asked.


func setup(source: TileSetAtlasSource, tile_marks: Dictionary[Vector2i, String]) -> void:
	atlas = source
	marks = tile_marks
	_update_min_height()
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


## Rect of the tile in this control's coordinates.
func get_tile_rect(coords: Vector2i) -> Rect2:
	var scale_factor: float = _get_scale()
	var region: Rect2 = Rect2(atlas.get_tile_texture_region(coords))
	return Rect2(region.position * scale_factor, region.size * scale_factor)


## Tile rect enlarged around its center to at least MIN_MARK_SIZE, so marks
## stay visible when a large atlas is scaled down.
func get_mark_rect(coords: Vector2i) -> Rect2:
	var rect: Rect2 = get_tile_rect(coords)
	var mark_size: Vector2 = rect.size.max(Vector2(MIN_MARK_SIZE, MIN_MARK_SIZE))
	return Rect2(rect.get_center() - mark_size / 2.0, mark_size)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_update_min_height()


func _draw() -> void:
	if atlas == null or atlas.texture == null:
		return
	var texture_size: Vector2 = atlas.texture.get_size()
	draw_texture_rect(atlas.texture, Rect2(Vector2.ZERO, texture_size * _get_scale()), false)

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
	var coords: Vector2i = _tile_at(at_position)
	if coords == NO_TILE:
		return ""
	if marks.has(coords):
		return "(%d, %d)\n%s" % [coords.x, coords.y, marks[coords]]
	return "(%d, %d)" % [coords.x, coords.y]


func _gui_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	var coords: Vector2i = _tile_at(button.position)
	if coords != NO_TILE:
		tile_clicked.emit(coords)
		accept_event()


func _tile_at(local_position: Vector2) -> Vector2i:
	if atlas == null:
		return NO_TILE
	for tile_index: int in atlas.get_tiles_count():
		var coords: Vector2i = atlas.get_tile_id(tile_index)
		if get_tile_rect(coords).has_point(local_position):
			return coords
	return NO_TILE


## Fits the texture to the width; integer scale when enlarging (pixel art).
func _get_scale() -> float:
	if atlas == null or atlas.texture == null or size.x <= 0.0:
		return 1.0
	var scale_factor: float = minf(size.x / atlas.texture.get_width(), MAX_SCALE)
	if scale_factor >= 1.0:
		scale_factor = floorf(scale_factor)
	return scale_factor


func _update_min_height() -> void:
	if atlas == null or atlas.texture == null:
		return
	var height: float = atlas.texture.get_height() * _get_scale()
	if not is_equal_approx(custom_minimum_size.y, height):
		custom_minimum_size.y = height


func _toggle_blink() -> void:
	_blink_visible = not _blink_visible
	queue_redraw()

@tool
extends Control
## Shows a missing terrain tile in place: a small map painted with the
## terrain's own tiles, with a red X where the missing tile would go.
##
## The painted area is the missing tile's connections stretched outward, so
## a dead end to the top shows a path coming from the top and stopping.
## Each surrounding cell uses the tile that matches its own connections;
## when that tile is missing too, a plain shape in the terrain color is drawn.

signal clicked

const TileSetChecker := preload("res://addons/scene_kit_2d/tile_set_checker.gd")

## Cells shown on each side of the missing tile.
const RADIUS: int = 2
## Cells are scaled toward this size (integer factors for small tiles).
const TARGET_CELL: float = 32.0
const BACKGROUND: Color = Color(0.16, 0.16, 0.18)
const GRID_COLOR: Color = Color(1.0, 1.0, 1.0, 0.1)
const DIM_COLOR: Color = Color(0.16, 0.16, 0.18, 0.55)
const MARK_COLOR: Color = Color(1.0, 0.2, 0.2)
const MARK_FILL: Color = Color(1.0, 0.2, 0.2, 0.3)
const HIGHLIGHT_COLOR: Color = Color(1.0, 0.85, 0.1)
## Cell offset of each TileSetChecker.NEIGHBORS entry.
const OFFSETS: Array[Vector2i] = [
	Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1),
	Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1),
]

var tile_set: TileSet
var terrain_set: int = -1
var terrain: int = -1
var mask: int = 0

## See TileSetChecker.terrain_tiles().
var _tiles: Dictionary[String, TileSetChecker.TileRef] = {}
var _cell: Vector2 = Vector2(TARGET_CELL, TARGET_CELL)
var _highlighted: bool = false
var _blink_visible: bool = true
var _blink_tween: Tween


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP


func setup(source_tile_set: TileSet, set_index: int, terrain_index: int, terrain_mask: int, tiles: Dictionary[String, TileSetChecker.TileRef]) -> void:
	tile_set = source_tile_set
	terrain_set = set_index
	terrain = terrain_index
	mask = terrain_mask
	_tiles = tiles
	var tile_size: Vector2 = Vector2(tile_set.tile_size)
	var longest: float = maxf(tile_size.x, tile_size.y)
	var factor: float = maxf(1.0, floorf(TARGET_CELL / longest)) if longest <= TARGET_CELL else TARGET_CELL / longest
	_cell = (tile_size * factor).max(Vector2.ONE)
	custom_minimum_size = _cell * (RADIUS * 2 + 1)
	queue_redraw()


## Blinks a frame around the example, then keeps it framed.
func highlight() -> void:
	_highlighted = true
	_blink_visible = true
	if _blink_tween != null:
		_blink_tween.kill()
	_blink_tween = create_tween().set_loops(6)
	_blink_tween.tween_callback(_toggle_blink).set_delay(0.15)
	queue_redraw()


func clear_highlight() -> void:
	_highlighted = false
	if _blink_tween != null:
		_blink_tween.kill()
	queue_redraw()


## Whether the cell at offset p from the missing tile is painted: the
## connections of the missing tile, stretched outward.
static func is_painted(terrain_mask: int, p: Vector2i) -> bool:
	var direction: Vector2i = p.clamp(Vector2i(-1, -1), Vector2i(1, 1))
	if direction == Vector2i.ZERO:
		return true
	return (terrain_mask & (1 << OFFSETS.find(direction))) != 0


## Connections of the painted cell at offset p, as terrain painting would
## choose them.
static func cell_mask(terrain_mask: int, p: Vector2i, mode: TileSet.TerrainMode) -> int:
	var bits: int = TileSetChecker.valid_bits(mode)
	var result: int = 0
	for bit: int in OFFSETS.size():
		if (bits & (1 << bit)) and is_painted(terrain_mask, p + OFFSETS[bit]):
			result |= 1 << bit
	if mode == TileSet.TERRAIN_MODE_MATCH_CORNERS_AND_SIDES:
		for corner: int in [1, 3, 5, 7]:
			if not TileSetChecker.is_used_combination(result & ((1 << corner) | TileSetChecker.SIDE_BITS)):
				result &= ~(1 << corner)
	return result


func get_cell_rect(p: Vector2i) -> Rect2:
	return Rect2(Vector2(p + Vector2i(RADIUS, RADIUS)) * _cell, _cell)


func _gui_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT and not button.pressed:
		clicked.emit()
		accept_event()


func _draw() -> void:
	if tile_set == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND)
	var color: Color = tile_set.get_terrain_color(terrain_set, terrain)
	var mode: TileSet.TerrainMode = tile_set.get_terrain_set_mode(terrain_set)
	var center: Rect2 = get_cell_rect(Vector2i.ZERO)
	if mode == TileSet.TERRAIN_MODE_MATCH_CORNERS:
		# Corners match at shared vertices, which a cell map does not show
		# well; draw the tile's shape large instead.
		_draw_shape(Rect2(Vector2.ZERO, size), mask, color)
		_draw_mark(center)
	else:
		for y: int in range(-RADIUS, RADIUS + 1):
			for x: int in range(-RADIUS, RADIUS + 1):
				var p: Vector2i = Vector2i(x, y)
				if p == Vector2i.ZERO or not is_painted(mask, p):
					continue
				_draw_tile(get_cell_rect(p), cell_mask(mask, p, mode), color)
		# Dim the outer ring so the eye goes to the center.
		var inner: Rect2 = get_cell_rect(Vector2i(-1, -1)).merge(get_cell_rect(Vector2i(1, 1)))
		draw_rect(Rect2(0.0, 0.0, size.x, inner.position.y), DIM_COLOR)
		draw_rect(Rect2(0.0, inner.end.y, size.x, size.y - inner.end.y), DIM_COLOR)
		draw_rect(Rect2(0.0, inner.position.y, inner.position.x, inner.size.y), DIM_COLOR)
		draw_rect(Rect2(inner.end.x, inner.position.y, size.x - inner.end.x, inner.size.y), DIM_COLOR)
		for i: int in range(1, RADIUS * 2 + 1):
			draw_line(Vector2(i * _cell.x, 0.0), Vector2(i * _cell.x, size.y), GRID_COLOR)
			draw_line(Vector2(0.0, i * _cell.y), Vector2(size.x, i * _cell.y), GRID_COLOR)
		# The shape the missing tile needs, faint under the X.
		_draw_shape(center, mask, Color(color, 0.45))
		_draw_mark(center)
	if _highlighted and _blink_visible:
		draw_rect(Rect2(Vector2.ZERO, size).grow(-1.5), HIGHLIGHT_COLOR, false, 3.0)


func _draw_tile(rect: Rect2, cell: int, color: Color) -> void:
	var tile: TileSetChecker.TileRef = _tiles.get("%d:%d:%d" % [terrain_set, terrain, cell])
	if tile != null:
		var atlas: TileSetAtlasSource = tile_set.get_source(tile.source_id) as TileSetAtlasSource
		if atlas != null and atlas.texture != null:
			draw_texture_rect_region(atlas.texture, rect, Rect2(atlas.get_tile_texture_region(tile.atlas_coords)))
			return
	_draw_shape(rect, cell, Color(color, 0.7))  # This tile is missing too.


## The center and each connected neighbor as a 3x3 pattern.
func _draw_shape(rect: Rect2, cell: int, color: Color) -> void:
	var third: Vector2 = rect.size / 3.0
	draw_rect(Rect2(rect.position + third, third), color)
	for bit: int in OFFSETS.size():
		if cell & (1 << bit):
			draw_rect(Rect2(rect.position + third * Vector2(OFFSETS[bit] + Vector2i.ONE), third), color)


func _draw_mark(rect: Rect2) -> void:
	var mark: Rect2 = rect.grow(-1.0)
	draw_rect(mark, MARK_FILL, true)
	draw_line(mark.position, mark.end, MARK_COLOR, 2.0)
	draw_line(Vector2(mark.end.x, mark.position.y), Vector2(mark.position.x, mark.end.y), MARK_COLOR, 2.0)
	draw_rect(mark, MARK_COLOR, false, 2.0)


func _toggle_blink() -> void:
	_blink_visible = not _blink_visible
	queue_redraw()

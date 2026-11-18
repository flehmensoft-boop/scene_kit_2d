@tool
extends RefCounted
## Marks on the 2D editor viewport: a frame on every cell where a tile with a
## finding is placed, and a brighter frame on the cells of the selected finding.
##
## The cells are looked up again when a layer changes, so the marks follow
## edits to the map until the next check.

const TileSetChecker := preload("res://addons/scene_kit_2d/tile_set_checker.gd")

const MARK_COLOR: Color = Color(1.0, 0.25, 0.2, 0.9)
const MARK_FILL: Color = Color(1.0, 0.25, 0.2, 0.18)
const HIGHLIGHT_COLOR: Color = Color(1.0, 0.85, 0.1)
const HIGHLIGHT_FILL: Color = Color(1.0, 0.85, 0.1, 0.3)
const MARK_WIDTH: float = 2.0
const HIGHLIGHT_WIDTH: float = 3.0

## Emitted when the marks need to be drawn again.
signal changed

var visible: bool = true:
	set(value):
		visible = value
		changed.emit()

## Tiles to mark on each layer. Key of the inner dictionary: tile_key().
var _tiles: Dictionary[TileMapLayer, Dictionary] = {}
## Cells per layer and tile_key(). Rebuilt when the layer changes.
var _cells: Dictionary[TileMapLayer, Dictionary] = {}
var _highlight_tile_set: TileSet
## Set when the selected finding is about one layer only.
var _highlight_layer: TileMapLayer
var _highlight_key: String = ""


static func tile_key(source_id: int, atlas_coords: Vector2i, alternative: int) -> String:
	return "%d:%d,%d:%d" % [source_id, atlas_coords.x, atlas_coords.y, alternative]


## Removes every mark.
func clear() -> void:
	for layer: TileMapLayer in _tiles:
		if is_instance_valid(layer) and layer.changed.is_connected(_on_layer_changed):
			layer.changed.disconnect(_on_layer_changed)
	_tiles.clear()
	_cells.clear()
	_highlight_tile_set = null
	_highlight_layer = null
	_highlight_key = ""
	changed.emit()


## Marks the cells of layer that use the tile of finding. Findings without a
## tile (such as a missing combination) are ignored. An alternative of -1
## marks every alternative of the tile.
func add_finding(layer: TileMapLayer, finding: TileSetChecker.Finding) -> void:
	if finding.source_id < 0:
		return
	if not _tiles.has(layer):
		_tiles[layer] = {}
		layer.changed.connect(_on_layer_changed.bind(layer))
	var key: String = tile_key(finding.source_id, finding.atlas_coords, finding.alternative)
	_tiles[layer][key] = [finding.source_id, finding.atlas_coords, finding.alternative]
	_cells.erase(layer)


## Number of cells that use the tile of finding, on every marked layer with
## this TileSet (or only on finding.layer, when set).
func count_cells(tile_set: TileSet, finding: TileSetChecker.Finding) -> int:
	if finding.source_id < 0:
		return 0
	var key: String = tile_key(finding.source_id, finding.atlas_coords, finding.alternative)
	var count: int = 0
	for layer: TileMapLayer in _tiles:
		if finding.layer != null and layer != finding.layer:
			continue
		if is_instance_valid(layer) and layer.tile_set == tile_set:
			count += _layer_cells(layer).get(key, []).size()
	return count


## Draws the selected finding's cells in a brighter color. null clears it.
func highlight(tile_set: TileSet, finding: TileSetChecker.Finding) -> void:
	if finding == null or finding.source_id < 0:
		_highlight_tile_set = null
		_highlight_layer = null
		_highlight_key = ""
	else:
		_highlight_tile_set = tile_set
		_highlight_layer = finding.layer
		_highlight_key = tile_key(finding.source_id, finding.atlas_coords, finding.alternative)
	changed.emit()


## Called from EditorPlugin._forward_canvas_force_draw_over_viewport().
func draw(overlay: Control) -> void:
	if not visible:
		return
	var highlighted: Array[PackedVector2Array] = []
	for layer: TileMapLayer in _tiles:
		if not is_instance_valid(layer) or not layer.is_inside_tree() or not layer.is_visible_in_tree():
			continue  # Freed, in a scene tab that is not open, or hidden.
		if layer.tile_set == null:
			continue
		var cells: Dictionary = _layer_cells(layer)
		# The same transform as the built-in TileMap editor uses.
		var xform: Transform2D = layer.get_viewport().global_canvas_transform * layer.get_global_transform_with_canvas()
		var shape: PackedVector2Array = cell_shape(layer.tile_set)
		for key: String in cells:
			var is_highlighted: bool = layer.tile_set == _highlight_tile_set and key == _highlight_key and (_highlight_layer == null or _highlight_layer == layer)
			for cell: Vector2i in cells[key]:
				var center: Vector2 = layer.map_to_local(cell)
				var points: PackedVector2Array = []
				for corner: Vector2 in shape:
					points.append(xform * (center + corner))
				if is_highlighted:
					highlighted.append(points)
				else:
					_draw_frame(overlay, points, MARK_FILL, MARK_COLOR, MARK_WIDTH)
	# On top, so neighboring frames do not cover them.
	for points: PackedVector2Array in highlighted:
		_draw_frame(overlay, points, HIGHLIGHT_FILL, HIGHLIGHT_COLOR, HIGHLIGHT_WIDTH)


## Outline of one cell around its center, in the layer's coordinates. The
## same shape as the built-in TileMap editor draws (a diamond for isometric,
## a hexagon for hexagon tiles).
static func cell_shape(tile_set: TileSet) -> PackedVector2Array:
	var unit: PackedVector2Array
	match tile_set.tile_shape:
		TileSet.TILE_SHAPE_ISOMETRIC:
			unit = [Vector2(0.0, -0.5), Vector2(0.5, 0.0), Vector2(0.0, 0.5), Vector2(-0.5, 0.0)]
		TileSet.TILE_SHAPE_HEXAGON:
			unit = [Vector2(0.0, -0.5), Vector2(0.5, -0.25), Vector2(0.5, 0.25), Vector2(0.0, 0.5), Vector2(-0.5, 0.25), Vector2(-0.5, -0.25)]
			if tile_set.tile_offset_axis == TileSet.TILE_OFFSET_AXIS_VERTICAL:
				for i: int in unit.size():
					unit[i] = Vector2(unit[i].y, unit[i].x)
		_:  # Square and half-offset square.
			unit = [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]
	var size: Vector2 = Vector2(tile_set.tile_size)
	for i: int in unit.size():
		unit[i] *= size
	return unit


## Cells per tile_key() on layer, looked up once until the layer changes.
func _layer_cells(layer: TileMapLayer) -> Dictionary:
	if _cells.has(layer):
		return _cells[layer]
	var result: Dictionary = {}
	for key: String in _tiles.get(layer, {}):
		var tile: Array = _tiles[layer][key]
		result[key] = layer.get_used_cells_by_id(tile[0], tile[1], tile[2])
	_cells[layer] = result
	return result


func _draw_frame(overlay: Control, points: PackedVector2Array, fill: Color, color: Color, width: float) -> void:
	overlay.draw_colored_polygon(points, fill)
	var outline: PackedVector2Array = points.duplicate()
	outline.append(points[0])
	overlay.draw_polyline(outline, color, width)


func _on_layer_changed(layer: TileMapLayer) -> void:
	_cells.erase(layer)
	changed.emit()

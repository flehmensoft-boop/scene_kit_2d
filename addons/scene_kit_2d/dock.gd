@tool
extends VBoxContainer
## Dock that runs the TileSet checks on the TileMapLayers of the edited scene.
## Shows each atlas with the problem tiles marked, plus a list of findings.

const TileSetChecker := preload("res://addons/scene_kit_2d/tile_set_checker.gd")
const AtlasPreview := preload("res://addons/scene_kit_2d/atlas_preview.gd")


## One row of the result list and what it refers to.
class Entry:
	extends RefCounted

	var layer: TileMapLayer
	var tile_set: TileSet
	var finding: TileSetChecker.Finding


var _check_button: Button
var _summary: Label
var _preview_scroll: ScrollContainer
var _preview_box: VBoxContainer
var _results: Tree
## Key: _preview_key(tile_set, source_id)
var _previews: Dictionary[String, AtlasPreview] = {}
var _items: Dictionary[String, TreeItem] = {}


func _init() -> void:
	name = "Scene Kit 2D"

	_check_button = Button.new()
	_check_button.text = "Check TileSets in scene"
	_check_button.pressed.connect(_on_check_pressed)
	add_child(_check_button)

	_summary = Label.new()
	_summary.text = "Not checked yet."
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_summary)

	var split: VSplitContainer = VSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(split)

	_preview_scroll = ScrollContainer.new()
	_preview_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_preview_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_scroll.custom_minimum_size.y = 120.0
	split.add_child(_preview_scroll)

	_preview_box = VBoxContainer.new()
	_preview_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_scroll.add_child(_preview_box)

	_results = Tree.new()
	_results.hide_root = true
	_results.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_results.custom_minimum_size.y = 80.0
	_results.item_selected.connect(_on_item_selected)
	_results.item_activated.connect(_on_item_activated)
	split.add_child(_results)


func _on_check_pressed() -> void:
	_clear_results()
	var root: Node = EditorInterface.get_edited_scene_root()
	if root == null:
		_summary.text = "No scene is open."
		return

	# One TileSet can be shared by several layers; check it once and
	# remember the first layer that uses it, to select on double-click.
	var layers_by_tile_set: Dictionary[TileSet, TileMapLayer] = {}
	for layer: TileMapLayer in _find_tile_map_layers(root):
		if layer.tile_set != null and not layers_by_tile_set.has(layer.tile_set):
			layers_by_tile_set[layer.tile_set] = layer

	if layers_by_tile_set.is_empty():
		_summary.text = "No TileMapLayer with a TileSet in this scene."
		return

	var tree_root: TreeItem = _results.create_item()
	var total: int = 0
	for tile_set: TileSet in layers_by_tile_set:
		var layer: TileMapLayer = layers_by_tile_set[tile_set]
		var findings: Array[TileSetChecker.Finding] = TileSetChecker.check_collision(tile_set)
		total += findings.size()

		var set_item: TreeItem = _results.create_item(tree_root)
		set_item.set_text(0, "%s  (%d)" % [_describe_tile_set(tile_set), findings.size()])
		set_item.set_metadata(0, _make_entry(layer, tile_set, null))

		# Group tile findings by atlas source for the previews.
		var marks_by_source: Dictionary[int, Dictionary] = {}
		for finding: TileSetChecker.Finding in findings:
			var item: TreeItem = _results.create_item(set_item)
			item.set_text(0, _describe_finding(finding))
			item.set_tooltip_text(0, finding.message)
			item.set_metadata(0, _make_entry(layer, tile_set, finding))
			if finding.source_id < 0:
				continue
			_items[_item_key(tile_set, finding.source_id, finding.atlas_coords)] = item
			if not marks_by_source.has(finding.source_id):
				marks_by_source[finding.source_id] = {}
			var marks: Dictionary = marks_by_source[finding.source_id]
			var line: String = _describe_finding(finding)
			marks[finding.atlas_coords] = line if not marks.has(finding.atlas_coords) else "%s\n%s" % [marks[finding.atlas_coords], line]

		for source_id: int in marks_by_source:
			_add_preview(tile_set, source_id, marks_by_source[source_id])

	_summary.text = "%d finding(s) in %d TileSet(s). Select a row to locate the tile; double-click to open the TileSet." % [total, layers_by_tile_set.size()]


func _add_preview(tile_set: TileSet, source_id: int, marks: Dictionary) -> void:
	var atlas: TileSetAtlasSource = tile_set.get_source(source_id) as TileSetAtlasSource
	if atlas == null or atlas.texture == null:
		return
	var title: Label = Label.new()
	var texture_name: String = atlas.texture.resource_path.get_file() if not atlas.texture.resource_path.is_empty() else "texture"
	title.text = "%s  -  Source %d (%s)" % [_describe_tile_set(tile_set), source_id, texture_name]
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_preview_box.add_child(title)

	var typed_marks: Dictionary[Vector2i, String] = {}
	for coords: Vector2i in marks:
		typed_marks[coords] = marks[coords]
	var preview: AtlasPreview = AtlasPreview.new()
	preview.setup(atlas, typed_marks)
	preview.tile_clicked.connect(_on_preview_tile_clicked.bind(tile_set, source_id))
	_preview_box.add_child(preview)
	_previews[_preview_key(tile_set, source_id)] = preview


func _on_item_selected() -> void:
	var entry: Entry = _selected_entry()
	for preview: AtlasPreview in _previews.values():
		preview.clear_highlight()
	if entry == null or entry.finding == null or entry.finding.source_id < 0:
		return
	var preview: AtlasPreview = _previews.get(_preview_key(entry.tile_set, entry.finding.source_id))
	if preview == null:
		return
	preview.highlight(entry.finding.atlas_coords)
	_preview_scroll.ensure_control_visible(preview)


## Selects the layer so the TileMap panel opens, then opens the TileSet in it.
func _on_item_activated() -> void:
	var entry: Entry = _selected_entry()
	if entry == null or not is_instance_valid(entry.layer):
		return
	var selection: EditorSelection = EditorInterface.get_selection()
	selection.clear()
	selection.add_node(entry.layer)
	EditorInterface.edit_resource(entry.tile_set)


func _on_preview_tile_clicked(coords: Vector2i, tile_set: TileSet, source_id: int) -> void:
	var item: TreeItem = _items.get(_item_key(tile_set, source_id, coords))
	if item == null:
		return
	item.select(0)
	_results.scroll_to_item(item)
	_on_item_selected()  # Do not rely on select() emitting item_selected.


func _clear_results() -> void:
	_results.clear()
	_previews.clear()
	_items.clear()
	for child: Node in _preview_box.get_children():
		_preview_box.remove_child(child)
		child.queue_free()


func _selected_entry() -> Entry:
	var item: TreeItem = _results.get_selected()
	if item == null:
		return null
	return item.get_metadata(0) as Entry


func _make_entry(layer: TileMapLayer, tile_set: TileSet, finding: TileSetChecker.Finding) -> Entry:
	var entry: Entry = Entry.new()
	entry.layer = layer
	entry.tile_set = tile_set
	entry.finding = finding
	return entry


func _preview_key(tile_set: TileSet, source_id: int) -> String:
	return "%d:%d" % [tile_set.get_instance_id(), source_id]


func _item_key(tile_set: TileSet, source_id: int, coords: Vector2i) -> String:
	# First finding per tile wins, so a click on the tile selects that row.
	return "%d:%d:%d,%d" % [tile_set.get_instance_id(), source_id, coords.x, coords.y]


func _find_tile_map_layers(root: Node) -> Array[TileMapLayer]:
	var layers: Array[TileMapLayer] = []
	if root is TileMapLayer:
		layers.append(root as TileMapLayer)
	for node: Node in root.find_children("*", "TileMapLayer", true, false):
		layers.append(node as TileMapLayer)
	return layers


func _describe_tile_set(tile_set: TileSet) -> String:
	if tile_set.resource_path.is_empty():
		return "TileSet (embedded)"
	return tile_set.resource_path.get_file()


func _describe_finding(finding: TileSetChecker.Finding) -> String:
	if finding.rule == TileSetChecker.RULE_NO_COLLISION:
		var alt: String = "" if finding.alternative == 0 else " alt %d" % finding.alternative
		return "Source %d  (%d, %d)%s: no collision (physics layer %d)" % [
			finding.source_id, finding.atlas_coords.x, finding.atlas_coords.y, alt, finding.physics_layer]
	return finding.message

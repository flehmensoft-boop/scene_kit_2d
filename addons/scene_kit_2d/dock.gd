@tool
extends VBoxContainer
## Dock that runs the TileSet checks on the TileMapLayers of the edited scene.
## Shows each atlas with the problem tiles marked, plus a list of findings
## with a thumbnail of each tile.

const TileSetChecker := preload("res://addons/scene_kit_2d/tile_set_checker.gd")
const AtlasPreview := preload("res://addons/scene_kit_2d/atlas_preview.gd")
const I18n := preload("res://addons/scene_kit_2d/i18n.gd")

const THUMBNAIL_SIZE: int = 32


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
## Key: _item_key(tile_set, source_id, coords)
var _items: Dictionary[String, TreeItem] = {}
## Atlas images for thumbnails, per texture. Cleared on every check.
var _images: Dictionary[Texture2D, Image] = {}


func _init() -> void:
	name = "Scene Kit 2D"
	I18n.set_language(_editor_language())

	_check_button = Button.new()
	_check_button.text = I18n.text("check_button")
	_check_button.pressed.connect(_on_check_pressed)
	add_child(_check_button)

	_summary = Label.new()
	_summary.text = I18n.text("not_checked")
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_summary)

	var split: VSplitContainer = VSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(split)

	_preview_scroll = ScrollContainer.new()
	_preview_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_preview_scroll.resized.connect(_update_fit_width)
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
		_summary.text = I18n.text("no_scene")
		return

	# One TileSet can be shared by several layers; check it once and
	# remember the first layer that uses it, to select on double-click.
	var layers_by_tile_set: Dictionary[TileSet, TileMapLayer] = {}
	for layer: TileMapLayer in _find_tile_map_layers(root):
		if layer.tile_set != null and not layers_by_tile_set.has(layer.tile_set):
			layers_by_tile_set[layer.tile_set] = layer

	if layers_by_tile_set.is_empty():
		_summary.text = I18n.text("no_layers")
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
			item.set_tooltip_text(0, _describe_hint(finding))
			item.set_metadata(0, _make_entry(layer, tile_set, finding))
			if finding.source_id < 0:
				continue
			var thumbnail: Texture2D = _make_thumbnail(tile_set, finding)
			if thumbnail != null:
				item.set_icon(0, thumbnail)
			var key: String = _item_key(tile_set, finding.source_id, finding.atlas_coords)
			if not _items.has(key):
				_items[key] = item  # First finding per tile wins for clicks.
			if not marks_by_source.has(finding.source_id):
				marks_by_source[finding.source_id] = {}
			var marks: Dictionary = marks_by_source[finding.source_id]
			var line: String = _describe_finding(finding)
			marks[finding.atlas_coords] = line if not marks.has(finding.atlas_coords) else "%s\n%s" % [marks[finding.atlas_coords], line]

		for source_id: int in marks_by_source:
			_add_preview(tile_set, source_id, marks_by_source[source_id])

	if total == 0:
		_summary.text = I18n.text("summary_none", {"sets": layers_by_tile_set.size()})
	else:
		_summary.text = I18n.text("summary", {"total": total, "sets": layers_by_tile_set.size()})
	if not _previews.is_empty():
		_summary.text += "
" + I18n.text("zoom_hint")


func _add_preview(tile_set: TileSet, source_id: int, marks: Dictionary) -> void:
	var atlas: TileSetAtlasSource = tile_set.get_source(source_id) as TileSetAtlasSource
	if atlas == null or atlas.texture == null:
		return
	var title: Label = Label.new()
	var texture_name: String = atlas.texture.resource_path.get_file() if not atlas.texture.resource_path.is_empty() else "texture"
	title.text = I18n.text("preview_title", {"tile_set": _describe_tile_set(tile_set), "source": source_id, "texture": texture_name})
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_preview_box.add_child(title)

	var typed_marks: Dictionary[Vector2i, String] = {}
	for coords: Vector2i in marks:
		typed_marks[coords] = marks[coords]
	var preview: AtlasPreview = AtlasPreview.new()
	preview.setup(atlas, typed_marks)
	preview.fit_width = _fit_width()
	preview.tile_clicked.connect(_on_preview_tile_clicked.bind(tile_set, source_id))
	preview.zoomed.connect(_on_preview_zoomed)
	preview.panned.connect(_on_preview_panned)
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
	_scroll_preview_to(preview, preview.get_mark_rect(entry.finding.atlas_coords))


## Selects the layer so the TileMap panel opens. Switching the bottom panel to
## the TileSet tab has no public API, so the summary text tells the user.
func _on_item_activated() -> void:
	var entry: Entry = _selected_entry()
	if entry == null or not is_instance_valid(entry.layer):
		return
	var selection: EditorSelection = EditorInterface.get_selection()
	selection.clear()
	selection.add_node(entry.layer)


func _on_preview_tile_clicked(coords: Vector2i, tile_set: TileSet, source_id: int) -> void:
	var item: TreeItem = _items.get(_item_key(tile_set, source_id, coords))
	if item == null:
		return
	item.select(0)
	_results.scroll_to_item(item)
	_on_item_selected()  # Do not rely on select() emitting item_selected.


## Keeps the point under the mouse in place while zooming.
func _on_preview_zoomed(local_position: Vector2, ratio: float) -> void:
	var target: Vector2 = Vector2(_preview_scroll.scroll_horizontal, _preview_scroll.scroll_vertical) + local_position * (ratio - 1.0)
	# The scroll range follows the new size only after the container re-sorts.
	await get_tree().process_frame
	await get_tree().process_frame
	_preview_scroll.scroll_horizontal = int(target.x)
	_preview_scroll.scroll_vertical = int(target.y)


func _on_preview_panned(relative: Vector2) -> void:
	_preview_scroll.scroll_horizontal -= int(relative.x)
	_preview_scroll.scroll_vertical -= int(relative.y)


## Centers the tile in the preview area.
func _scroll_preview_to(preview: AtlasPreview, rect: Rect2) -> void:
	var center: Vector2 = preview.position + rect.get_center()
	_preview_scroll.scroll_horizontal = int(center.x - _preview_scroll.size.x / 2.0)
	_preview_scroll.scroll_vertical = int(center.y - _preview_scroll.size.y / 2.0)


func _update_fit_width() -> void:
	var width: float = _fit_width()
	for preview: AtlasPreview in _previews.values():
		preview.fit_width = width


## Preview area width minus room for the vertical scroll bar.
func _fit_width() -> float:
	var bar: float = _preview_scroll.get_v_scroll_bar().get_combined_minimum_size().x
	return maxf(_preview_scroll.size.x - bar - 4.0, 16.0)


## Cuts the tile out of the atlas and scales it to fit THUMBNAIL_SIZE
## (integer scale with nearest filtering, to keep pixel art sharp).
func _make_thumbnail(tile_set: TileSet, finding: TileSetChecker.Finding) -> Texture2D:
	var atlas: TileSetAtlasSource = tile_set.get_source(finding.source_id) as TileSetAtlasSource
	if atlas == null or atlas.texture == null:
		return null
	var image: Image = _get_image(atlas.texture)
	if image == null:
		return null
	var region: Rect2i = atlas.get_tile_texture_region(finding.atlas_coords)
	region = region.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if region.size.x <= 0 or region.size.y <= 0:
		return null
	var tile_image: Image = image.get_region(region)
	var longest: int = maxi(region.size.x, region.size.y)
	var target: Vector2i
	if longest <= THUMBNAIL_SIZE:
		var factor: int = maxi(1, floori(float(THUMBNAIL_SIZE) / longest))
		target = region.size * factor
	else:
		target = Vector2i((Vector2(region.size) * THUMBNAIL_SIZE / longest).round()).max(Vector2i.ONE)
	tile_image.resize(target.x, target.y, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(tile_image)


func _get_image(texture: Texture2D) -> Image:
	if _images.has(texture):
		return _images[texture]
	var image: Image = texture.get_image()
	if image != null and image.is_compressed():
		image = image.duplicate() as Image
		if image.decompress() != OK:
			image = null
	_images[texture] = image
	return image


func _clear_results() -> void:
	_results.clear()
	_previews.clear()
	_items.clear()
	_images.clear()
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
	return "%d:%d:%d,%d" % [tile_set.get_instance_id(), source_id, coords.x, coords.y]


func _find_tile_map_layers(root: Node) -> Array[TileMapLayer]:
	var layers: Array[TileMapLayer] = []
	if root is TileMapLayer:
		layers.append(root as TileMapLayer)
	for node: Node in root.find_children("*", "TileMapLayer", true, false):
		layers.append(node as TileMapLayer)
	return layers


func _editor_language() -> String:
	var settings: EditorSettings = EditorInterface.get_editor_settings()
	if settings == null or not settings.has_setting("interface/editor/editor_language"):
		return "en"
	return str(settings.get_setting("interface/editor/editor_language"))


func _describe_tile_set(tile_set: TileSet) -> String:
	if tile_set.resource_path.is_empty():
		return I18n.text("embedded_tile_set")
	return tile_set.resource_path.get_file()


func _describe_finding(finding: TileSetChecker.Finding) -> String:
	match finding.rule:
		TileSetChecker.RULE_NO_COLLISION:
			var alternative: String = "" if finding.alternative == 0 else I18n.text("alternative", {"alternative": finding.alternative})
			return I18n.text("no_collision", {
				"source": finding.source_id,
				"x": finding.atlas_coords.x,
				"y": finding.atlas_coords.y,
				"alternative": alternative,
				"layer": finding.physics_layer,
			})
		TileSetChecker.RULE_NO_PHYSICS_LAYER:
			return I18n.text("no_physics_layer")
	return finding.rule


func _describe_hint(finding: TileSetChecker.Finding) -> String:
	match finding.rule:
		TileSetChecker.RULE_NO_COLLISION:
			return I18n.text("no_collision_hint", {"layer": finding.physics_layer})
		TileSetChecker.RULE_NO_PHYSICS_LAYER:
			return I18n.text("no_physics_layer_hint")
	return ""

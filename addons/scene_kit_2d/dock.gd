@tool
extends VBoxContainer
## Dock that runs the TileSet checks on the TileMapLayers of the edited scene.
## Shows each atlas with the problem tiles marked, plus a list of findings
## with a thumbnail of each tile.

const TileSetChecker := preload("res://addons/scene_kit_2d/tile_set_checker.gd")
const AtlasPreview := preload("res://addons/scene_kit_2d/atlas_preview.gd")
const MissingExample := preload("res://addons/scene_kit_2d/missing_example.gd")
const I18n := preload("res://addons/scene_kit_2d/i18n.gd")
const MapOverlay := preload("res://addons/scene_kit_2d/map_overlay.gd")

const THUMBNAIL_SIZE: int = 32
## Missing-combination icons: 3x3 cells of this size (center + neighbors).
const PICTOGRAM_CELL: int = 8
const PICTOGRAM_BACKGROUND: Color = Color(0.16, 0.16, 0.18)
## Rows that are not problems (checks skipped).
const NOTE_COLOR: Color = Color(0.6, 0.6, 0.6)
## Offset of each TileSetChecker.NEIGHBORS entry in the 3x3 icon.
const PICTOGRAM_OFFSETS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(2, 0), Vector2i(2, 1), Vector2i(2, 2),
	Vector2i(1, 2), Vector2i(0, 2), Vector2i(0, 1), Vector2i(0, 0),
]
## Groups with more missing combinations than this start collapsed.
const MAX_EXPANDED_MISSING: int = 16
## Findings of the same kind are folded into one row when there are at least
## this many (missing terrain combinations are grouped by terrain instead).
const MIN_RULE_GROUP: int = 2


## One row of the result list and what it refers to.
class Entry:
	extends RefCounted

	var layer: TileMapLayer
	var tile_set: TileSet
	var finding: TileSetChecker.Finding


## Marks on the 2D viewport. The plugin draws it and redraws on its changed signal.
var map_overlay: MapOverlay = MapOverlay.new()

var _check_button: Button
var _show_on_map: CheckBox
var _summary: Label
var _preview_scroll: ScrollContainer
var _preview_box: VBoxContainer
var _results: Tree
## Key: _preview_key(tile_set, source_id)
var _previews: Dictionary[String, AtlasPreview] = {}
## Key: _item_key(tile_set, source_id, coords)
var _items: Dictionary[String, TreeItem] = {}
## Key: _example_key(tile_set, finding)
var _examples: Dictionary[String, MissingExample] = {}
var _example_items: Dictionary[String, TreeItem] = {}
## Atlas images for thumbnails, per texture. Cleared on every check.
var _images: Dictionary[Texture2D, Image] = {}


func _init() -> void:
	name = "Scene Kit 2D"
	I18n.set_language(_editor_language())

	_check_button = Button.new()
	_check_button.text = I18n.text("check_button")
	_check_button.pressed.connect(_on_check_pressed)
	add_child(_check_button)

	_show_on_map = CheckBox.new()
	_show_on_map.text = I18n.text("show_on_map")
	_show_on_map.tooltip_text = I18n.text("show_on_map_hint")
	_show_on_map.button_pressed = true
	_show_on_map.toggled.connect(func(on: bool) -> void: map_overlay.visible = on)
	add_child(_show_on_map)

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
	check_scene(EditorInterface.get_edited_scene_root())


## Checks the TileSets of the TileMapLayers under root and shows the results.
func check_scene(root: Node) -> void:
	_clear_results()
	if root == null:
		_summary.text = I18n.text("no_scene")
		return

	# One TileSet can be shared by several layers; check it once and
	# remember the first layer that uses it, to select on double-click.
	var layers_by_tile_set: Dictionary[TileSet, TileMapLayer] = {}
	var all_layers: Dictionary[TileSet, Array] = {}
	for layer: TileMapLayer in _find_tile_map_layers(root):
		if layer.tile_set == null:
			continue
		if not layers_by_tile_set.has(layer.tile_set):
			layers_by_tile_set[layer.tile_set] = layer
			all_layers[layer.tile_set] = []
		all_layers[layer.tile_set].append(layer)

	if layers_by_tile_set.is_empty():
		_summary.text = I18n.text("no_layers")
		return

	var tree_root: TreeItem = _results.create_item()
	var total: int = 0
	for tile_set: TileSet in layers_by_tile_set:
		var layer: TileMapLayer = layers_by_tile_set[tile_set]
		var findings: Array[TileSetChecker.Finding] = TileSetChecker.check_texture(tile_set)
		findings.append_array(TileSetChecker.check_collision(tile_set))
		findings.append_array(TileSetChecker.check_terrain(tile_set))
		for marked: TileMapLayer in all_layers[tile_set]:
			for finding: TileSetChecker.Finding in findings:
				map_overlay.add_finding(marked, finding)
		# Cell checks are per layer, and marked on that layer only.
		for marked: TileMapLayer in all_layers[tile_set]:
			for finding: TileSetChecker.Finding in TileSetChecker.check_cells(marked):
				map_overlay.add_finding(marked, finding)
				findings.append(finding)
		total += findings.size()

		var set_item: TreeItem = _results.create_item(tree_root)
		set_item.set_text(0, "%s  (%d)" % [_describe_tile_set(tile_set), findings.size()])
		set_item.set_metadata(0, _make_entry(layer, tile_set, null))
		if TileSetChecker.is_terrain_check_skipped(tile_set):
			# Not a problem, but without it "no problems" would read as checked.
			var note: TreeItem = _results.create_item(set_item)
			note.set_text(0, I18n.text("terrain_shape_skipped"))
			note.set_tooltip_text(0, I18n.text("terrain_shape_skipped_hint"))
			note.set_custom_color(0, NOTE_COLOR)
			note.set_metadata(0, _make_entry(layer, tile_set, null))

		# Group tile findings by atlas source for the previews, and missing
		# terrain combinations by terrain.
		var marks_by_source: Dictionary[int, Dictionary] = {}
		var missing_groups: Dictionary[String, TreeItem] = {}
		var missing_counts: Dictionary[String, int] = {}
		var missing_findings: Dictionary[String, Array] = {}
		var rule_counts: Dictionary[String, int] = {}
		for finding: TileSetChecker.Finding in findings:
			var rule_key: String = _rule_group_key(finding)
			rule_counts[rule_key] = rule_counts.get(rule_key, 0) + 1
		var rule_groups: Dictionary[String, TreeItem] = {}
		var rule_placed: Dictionary[String, int] = {}
		for finding: TileSetChecker.Finding in findings:
			var parent: TreeItem = set_item
			var rule_key: String = _rule_group_key(finding)
			var placed: int = map_overlay.count_cells(tile_set, finding)
			if finding.rule != TileSetChecker.RULE_TERRAIN_MISSING_COMBINATION and rule_counts[rule_key] >= MIN_RULE_GROUP:
				if not rule_groups.has(rule_key):
					var rule_group: TreeItem = _results.create_item(set_item)
					rule_group.set_tooltip_text(0, _describe_hint(tile_set, finding))
					rule_group.set_metadata(0, _make_entry(layer, tile_set, null))
					rule_group.collapsed = true
					rule_groups[rule_key] = rule_group
					rule_placed[rule_key] = 0
					_set_rule_group_text(rule_group, finding, rule_counts[rule_key], 0)
				parent = rule_groups[rule_key]
				rule_placed[rule_key] += placed
				_set_rule_group_text(parent, finding, rule_counts[rule_key], rule_placed[rule_key])
			elif finding.rule == TileSetChecker.RULE_TERRAIN_MISSING_COMBINATION:
				var group_key: String = "%d:%d" % [finding.terrain_set, finding.terrain]
				if not missing_groups.has(group_key):
					var group: TreeItem = _results.create_item(set_item)
					group.set_tooltip_text(0, I18n.text("terrain_missing_group_hint"))
					group.set_metadata(0, _make_entry(layer, tile_set, null))
					missing_groups[group_key] = group
					missing_counts[group_key] = 0
					missing_findings[group_key] = []
				parent = missing_groups[group_key]
				missing_counts[group_key] += 1
				missing_findings[group_key].append(finding)
			var item: TreeItem = _results.create_item(parent)
			var text: String = _describe_finding(tile_set, finding)
			if placed > 0:
				text += I18n.text("placed_on_map", {"count": placed})
			item.set_text(0, text)
			item.set_tooltip_text(0, _describe_hint(tile_set, finding))
			item.set_metadata(0, _make_entry(finding.layer if finding.layer != null else layer, tile_set, finding))
			if finding.rule == TileSetChecker.RULE_TERRAIN_MISSING_COMBINATION:
				item.set_icon(0, _make_pictogram(tile_set.get_terrain_color(finding.terrain_set, finding.terrain), finding.terrain_mask))
				_example_items[_example_key(tile_set, finding)] = item
			if finding.source_id < 0 or finding.rule == TileSetChecker.RULE_CELL_MISSING_TILE:
				continue  # No tile in the TileSet to show.
			var thumbnail: Texture2D = _make_thumbnail(tile_set, finding)
			if thumbnail != null:
				item.set_icon(0, thumbnail)
			var key: String = _item_key(tile_set, finding.source_id, finding.atlas_coords)
			if not _items.has(key):
				_items[key] = item  # First finding per tile wins for clicks.
			if not marks_by_source.has(finding.source_id):
				marks_by_source[finding.source_id] = {}
			var marks: Dictionary = marks_by_source[finding.source_id]
			var line: String = _describe_finding(tile_set, finding)
			marks[finding.atlas_coords] = line if not marks.has(finding.atlas_coords) else "%s\n%s" % [marks[finding.atlas_coords], line]

		for group_key: String in missing_groups:
			var parts: PackedStringArray = group_key.split(":")
			var terrain_set: int = int(parts[0])
			var required: int = TileSetChecker.required_combinations(tile_set.get_terrain_set_mode(terrain_set)).size()
			var missing: int = missing_counts[group_key]
			var group: TreeItem = missing_groups[group_key]
			group.set_text(0, I18n.text("terrain_missing_group", {
				"terrain": _describe_terrain(tile_set, terrain_set, int(parts[1])),
				"missing": missing,
				"present": required - missing,
				"required": required,
			}))
			group.collapsed = missing > MAX_EXPANDED_MISSING

		for source_id: int in marks_by_source:
			_add_preview(tile_set, source_id, marks_by_source[source_id])
		if not missing_findings.is_empty():
			var tiles: Dictionary[String, TileSetChecker.TileRef] = TileSetChecker.terrain_tiles(tile_set)
			for group_key: String in missing_findings:
				_add_examples(tile_set, missing_findings[group_key], tiles)

	if total == 0:
		_summary.text = I18n.text("summary_none", {"sets": layers_by_tile_set.size()})
	else:
		_summary.text = I18n.text("summary", {"total": total, "sets": layers_by_tile_set.size()})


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
	preview.hint = I18n.text("zoom_hint")
	preview.fit_width = _fit_width()
	preview.tile_clicked.connect(_on_preview_tile_clicked.bind(tile_set, source_id))
	preview.zoomed.connect(_on_preview_zoomed)
	preview.panned.connect(_on_preview_panned)
	_preview_box.add_child(preview)
	_previews[_preview_key(tile_set, source_id)] = preview


## Cards that show each missing tile in place, under a title per terrain.
func _add_examples(tile_set: TileSet, findings: Array, tiles: Dictionary[String, TileSetChecker.TileRef]) -> void:
	var first: TileSetChecker.Finding = findings[0]
	var title: Label = Label.new()
	title.text = I18n.text("examples_title", {"terrain": _describe_terrain(tile_set, first.terrain_set, first.terrain)})
	title.tooltip_text = I18n.text("examples_hint")
	title.mouse_filter = Control.MOUSE_FILTER_PASS
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_box.add_child(title)

	var flow: HFlowContainer = HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_box.add_child(flow)
	for finding: TileSetChecker.Finding in findings:
		var key: String = _example_key(tile_set, finding)
		var card: VBoxContainer = VBoxContainer.new()
		var example: MissingExample = MissingExample.new()
		example.setup(tile_set, finding.terrain_set, finding.terrain, finding.terrain_mask, tiles)
		example.tooltip_text = _describe_hint(tile_set, finding)
		example.clicked.connect(_on_example_clicked.bind(key))
		card.add_child(example)
		var caption: Label = Label.new()
		var shape: String = _describe_shape(tile_set, finding)
		caption.text = shape.left(1).to_upper() + shape.substr(1)
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		caption.custom_minimum_size.x = example.custom_minimum_size.x
		card.add_child(caption)
		flow.add_child(card)
		_examples[key] = example


func _on_item_selected() -> void:
	var entry: Entry = _selected_entry()
	for preview: AtlasPreview in _previews.values():
		preview.clear_highlight()
	for example: MissingExample in _examples.values():
		example.clear_highlight()
	map_overlay.highlight(null, null)
	if entry == null or entry.finding == null:
		return
	map_overlay.highlight(entry.tile_set, entry.finding)
	if entry.finding.rule == TileSetChecker.RULE_TERRAIN_MISSING_COMBINATION:
		var example: MissingExample = _examples.get(_example_key(entry.tile_set, entry.finding))
		if example != null:
			example.highlight()
			_scroll_preview_to(example, Rect2(Vector2.ZERO, example.size))
		return
	if entry.finding.source_id < 0 or entry.finding.rule == TileSetChecker.RULE_CELL_MISSING_TILE:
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
	_select_item(_items.get(_item_key(tile_set, source_id, coords)))


func _on_example_clicked(key: String) -> void:
	_select_item(_example_items.get(key))


func _select_item(item: TreeItem) -> void:
	if item == null:
		return
	item.uncollapse_tree()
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


## Centers rect (in control's coordinates) in the preview area.
func _scroll_preview_to(control: Control, rect: Rect2) -> void:
	var offset: Vector2 = control.get_global_rect().position - _preview_box.get_global_rect().position
	var center: Vector2 = offset + rect.get_center()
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
	if finding.rule == TileSetChecker.RULE_TILE_OUTSIDE_TEXTURE:
		# Nothing to cut out, and a tile Godot could not create on load has no
		# animation frame, so asking for its region prints an error.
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


## Icon of a tile that connects as in mask: the center and each connected
## neighbor are filled with the terrain color.
func _make_pictogram(color: Color, mask: int) -> Texture2D:
	var image: Image = Image.create_empty(PICTOGRAM_CELL * 3, PICTOGRAM_CELL * 3, false, Image.FORMAT_RGBA8)
	image.fill(PICTOGRAM_BACKGROUND)
	var cell: Vector2i = Vector2i(PICTOGRAM_CELL, PICTOGRAM_CELL)
	image.fill_rect(Rect2i(cell, cell), color)
	for bit: int in PICTOGRAM_OFFSETS.size():
		if mask & (1 << bit):
			image.fill_rect(Rect2i(PICTOGRAM_OFFSETS[bit] * PICTOGRAM_CELL, cell), color)
	return ImageTexture.create_from_image(image)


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
	map_overlay.clear()
	_previews.clear()
	_items.clear()
	_examples.clear()
	_example_items.clear()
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


func _example_key(tile_set: TileSet, finding: TileSetChecker.Finding) -> String:
	return "%d:%d:%d:%d" % [tile_set.get_instance_id(), finding.terrain_set, finding.terrain, finding.terrain_mask]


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
	if not Engine.is_editor_hint():
		return "en"  # Run from a script (no editor settings).
	var settings: EditorSettings = EditorInterface.get_editor_settings()
	if settings == null or not settings.has_setting("interface/editor/editor_language"):
		return "en"
	var language: String = str(settings.get_setting("interface/editor/editor_language"))
	if language == "auto" or language.is_empty():
		return OS.get_locale()  # Godot 4.6+ default: follow the OS, as the editor does.
	return language


func _describe_tile_set(tile_set: TileSet) -> String:
	if tile_set.resource_path.is_empty():
		return I18n.text("embedded_tile_set")
	if tile_set.resource_path.contains("::"):
		# Saved inside a scene: "res://a/main.tscn::TileSet_x" -> "main.tscn (embedded)".
		return I18n.text("embedded_in", {"file": tile_set.resource_path.get_slice("::", 0).get_file()})
	return tile_set.resource_path.get_file()


## Findings with the same key share a group row: the rule, and for collision
## the physics layer.
func _rule_group_key(finding: TileSetChecker.Finding) -> String:
	if finding.rule == TileSetChecker.RULE_NO_COLLISION:
		return "%s:%d" % [finding.rule, finding.physics_layer]
	return finding.rule


func _set_rule_group_text(group: TreeItem, finding: TileSetChecker.Finding, count: int, placed: int) -> void:
	var text: String = I18n.text("rule_group", {
		"title": I18n.text("group_" + finding.rule, {"layer": finding.physics_layer}),
		"count": count,
	})
	if placed > 0:
		text += I18n.text("placed_on_map", {"count": placed})
	group.set_text(0, text)


func _describe_terrain(tile_set: TileSet, terrain_set: int, terrain: int) -> String:
	var terrain_name: String = tile_set.get_terrain_name(terrain_set, terrain) if terrain >= 0 else ""
	return I18n.text("terrain_name", {"terrain_set": terrain_set, "name": terrain_name})


## "top, right, left" style list of the neighbors in mask.
func _describe_connections(mask: int) -> String:
	var parts: PackedStringArray = []
	for bit: int in TileSetChecker.NEIGHBORS.size():
		if mask & (1 << bit):
			parts.append(I18n.text("dir_%d" % bit))
	if parts.is_empty():
		return I18n.text("connections_none")
	return I18n.text("list_separator").join(parts)


## The missing tile named by its shape ("dead end to the top"), or by its
## connections when the shape has no name.
func _describe_shape(tile_set: TileSet, finding: TileSetChecker.Finding) -> String:
	var shape: Dictionary = TileSetChecker.classify_shape(finding.terrain_mask, tile_set.get_terrain_set_mode(finding.terrain_set))
	var kind: String = shape["kind"]
	var dirs: Array[int] = shape["dirs"]
	if kind == "other":
		return I18n.text("shape_other", {"connections": _describe_connections(finding.terrain_mask)})
	if kind == "straight":
		return I18n.text("shape_straight_v" if dirs[0] == 0 else "shape_straight_h")
	var values: Dictionary = {}
	for i: int in dirs.size():
		values["dir" if i == 0 else "dir%d" % (i + 1)] = I18n.text("dir_%d" % dirs[i])
	return I18n.text("shape_" + kind, values)


func _describe_finding(tile_set: TileSet, finding: TileSetChecker.Finding) -> String:
	# Placeholders shared by the tile findings.
	var values: Dictionary = {
		"source": finding.source_id,
		"x": finding.atlas_coords.x,
		"y": finding.atlas_coords.y,
		"alternative": "" if finding.alternative <= 0 else I18n.text("alternative", {"alternative": finding.alternative}),
		"layer": finding.physics_layer,
		"terrain_set": finding.terrain_set,
	}
	match finding.rule:
		TileSetChecker.RULE_NO_COLLISION:
			return I18n.text("no_collision", values)
		TileSetChecker.RULE_NO_PHYSICS_LAYER:
			return I18n.text("no_physics_layer")
		TileSetChecker.RULE_TERRAIN_NOT_ASSIGNED:
			return I18n.text("terrain_not_assigned", values)
		TileSetChecker.RULE_TERRAIN_UNUSED_COMBINATION:
			values["terrain"] = _describe_terrain(tile_set, finding.terrain_set, finding.terrain)
			return I18n.text("terrain_unused", values)
		TileSetChecker.RULE_TERRAIN_SET_OUT_OF_RANGE:
			return I18n.text("terrain_set_out_of_range", values)
		TileSetChecker.RULE_TERRAIN_OUT_OF_RANGE:
			values["terrain"] = finding.terrain
			return I18n.text("terrain_out_of_range", values)
		TileSetChecker.RULE_TILE_OUTSIDE_TEXTURE:
			var texture_size: Vector2i = Vector2i((tile_set.get_source(finding.source_id) as TileSetAtlasSource).texture.get_size())
			values["width"] = texture_size.x
			values["height"] = texture_size.y
			return I18n.text("tile_outside_texture", values)
		TileSetChecker.RULE_CELL_MISSING_TILE:
			values["layer_name"] = finding.layer.name
			return I18n.text("cell_missing_tile", values)
		TileSetChecker.RULE_TERRAIN_MISSING_COMBINATION:
			var mode: TileSet.TerrainMode = tile_set.get_terrain_set_mode(finding.terrain_set)
			if TileSetChecker.classify_shape(finding.terrain_mask, mode)["kind"] == "other":
				# Too complex to name: list the connections and point at the example.
				return I18n.text("terrain_missing_other", {"connections": _describe_connections(finding.terrain_mask)})
			return I18n.text("terrain_missing", {"shape": _describe_shape(tile_set, finding)})
	return finding.rule


func _describe_hint(tile_set: TileSet, finding: TileSetChecker.Finding) -> String:
	match finding.rule:
		TileSetChecker.RULE_NO_COLLISION:
			return I18n.text("no_collision_hint", {"layer": finding.physics_layer})
		TileSetChecker.RULE_NO_PHYSICS_LAYER:
			return I18n.text("no_physics_layer_hint")
		TileSetChecker.RULE_TERRAIN_NOT_ASSIGNED:
			return I18n.text("terrain_not_assigned_hint", {"terrain_set": finding.terrain_set})
		TileSetChecker.RULE_TERRAIN_UNUSED_COMBINATION:
			return I18n.text("terrain_unused_hint", {"connections": _describe_connections(finding.terrain_mask)})
		TileSetChecker.RULE_TERRAIN_MISSING_COMBINATION:
			return I18n.text("terrain_missing_hint", {"connections": _describe_connections(finding.terrain_mask)})
		TileSetChecker.RULE_TERRAIN_SET_OUT_OF_RANGE:
			return I18n.text("terrain_set_out_of_range_hint", {"count": tile_set.get_terrain_sets_count()}) + "\n" + I18n.text("out_of_range_cause")
		TileSetChecker.RULE_TERRAIN_OUT_OF_RANGE:
			return I18n.text("terrain_out_of_range_hint", {"terrain_set": finding.terrain_set, "count": tile_set.get_terrains_count(finding.terrain_set)}) + "\n" + I18n.text("out_of_range_cause")
		TileSetChecker.RULE_TILE_OUTSIDE_TEXTURE:
			return I18n.text("tile_outside_texture_hint")
		TileSetChecker.RULE_CELL_MISSING_TILE:
			return I18n.text("cell_missing_tile_hint")
	return ""

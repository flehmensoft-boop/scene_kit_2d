@tool
extends VBoxContainer
## Dock that runs the TileSet checks on the TileMapLayers of the edited scene.

const TileSetChecker := preload("res://addons/scene_kit_2d/tile_set_checker.gd")

var _check_button: Button
var _summary: Label
var _results: Tree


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

	_results = Tree.new()
	_results.hide_root = true
	_results.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_results.item_activated.connect(_on_item_activated)
	add_child(_results)


func _on_check_pressed() -> void:
	_results.clear()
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
		set_item.set_metadata(0, layer)
		for finding: TileSetChecker.Finding in findings:
			var item: TreeItem = _results.create_item(set_item)
			item.set_text(0, _describe_finding(finding))
			item.set_tooltip_text(0, finding.message)
			item.set_metadata(0, layer)

	_summary.text = "%d finding(s) in %d TileSet(s). Double-click to select the layer." % [total, layers_by_tile_set.size()]


func _on_item_activated() -> void:
	var item: TreeItem = _results.get_selected()
	if item == null:
		return
	var layer: TileMapLayer = item.get_metadata(0) as TileMapLayer
	if layer == null or not is_instance_valid(layer):
		return
	var selection: EditorSelection = EditorInterface.get_selection()
	selection.clear()
	selection.add_node(layer)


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

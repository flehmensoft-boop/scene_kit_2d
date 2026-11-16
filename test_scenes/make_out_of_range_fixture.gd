extends SceneTree
## Generates out_of_range_tileset.tres: a copy of ground_tileset.tres whose
## text is edited so two tiles refer to terrains that do not exist, as a
## hand edit or a Git merge can leave it. The editor and the TileData setters
## refuse these values, so the file is written as text. Also writes
## out_of_range_tilemap.tscn, a copy of broken_tilemap.tscn that uses it.
## Run with Godot 4.5:
##   godot --headless --path . --script res://test_scenes/make_out_of_range_fixture.gd
## Loading the result prints errors; that is expected.

const TILE_SET_SOURCE: String = "res://test_scenes/ground_tileset.tres"
const TILE_SET_PATH: String = "res://test_scenes/out_of_range_tileset.tres"
const SCENE_SOURCE: String = "res://test_scenes/broken_tilemap.tscn"
const SCENE_PATH: String = "res://test_scenes/out_of_range_tilemap.tscn"

## [original line, edited line]
const EDITS: Array[Array] = [
	["0:0/0/terrain_set = 0", "0:0/0/terrain_set = 3"],  # Only terrain set 0 exists.
	["1:0/0/terrain = 0", "1:0/0/terrain = 2"],  # Only terrain 0 exists.
]


func _init() -> void:
	var tile_set_text: String = _without_own_uid(FileAccess.get_file_as_string(TILE_SET_SOURCE))
	for edit: Array in EDITS:
		if tile_set_text.count(edit[0]) != 1:
			printerr("Not found once: " + edit[0])
			quit(1)
			return
		tile_set_text = tile_set_text.replace(edit[0], edit[1])
	_write(TILE_SET_PATH, tile_set_text)

	# Point the scene at the copy. Without the uid attribute, the path is used.
	var scene_text: String = _without_own_uid(FileAccess.get_file_as_string(SCENE_SOURCE))
	var uid: String = ResourceUID.id_to_text(ResourceLoader.get_resource_uid(TILE_SET_SOURCE))
	scene_text = scene_text.replace(" uid=\"%s\" path=\"%s\"" % [uid, TILE_SET_SOURCE], " path=\"%s\"" % TILE_SET_PATH)
	if not scene_text.contains(TILE_SET_PATH):
		printerr("TileSet reference not found in " + SCENE_SOURCE)
		quit(1)
		return
	scene_text = scene_text.replace("[node name=\"BrokenTileMap\"", "[node name=\"OutOfRangeTileMap\"")
	_write(SCENE_PATH, scene_text)
	quit()


## Drops the file's own UID (on the first line) so the copy does not share it.
func _without_own_uid(text: String) -> String:
	var header_end: int = text.find("\n")
	var regex: RegEx = RegEx.create_from_string(" uid=\"uid://[a-z0-9]+\"\\]")
	return regex.sub(text.left(header_end), "]") + text.substr(header_end)


func _write(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	print("Wrote " + path)

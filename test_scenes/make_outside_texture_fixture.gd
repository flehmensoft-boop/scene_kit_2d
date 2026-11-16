extends SceneTree
## Generates fixtures for an atlas image that was made smaller after its tiles
## were set up:
## - outside_texture_tiles.png: the top-left 2x2 tiles of ground_tiles.png
## - outside_texture_tileset.tres: ground_tileset.tres using that image, so 12
##   of its 16 tiles are outside the image
## - outside_texture_tilemap.tscn: broken_tilemap.tscn using that TileSet
## - removed_tiles_tileset.tres / removed_tiles_tilemap.tscn: the same after
##   "Remove Tiles Outside the Texture": the 12 tiles are gone, and the cells
##   that used them stay on the map
## Run with Godot 4.5, then import:
##   godot --headless --path . --script res://test_scenes/make_outside_texture_fixture.gd
##   godot --headless --path . --import
## Loading outside_texture_tileset.tres prints errors; that is expected.

const IMAGE_SOURCE: String = "res://test_scenes/ground_tiles.png"
const IMAGE_PATH: String = "res://test_scenes/outside_texture_tiles.png"
const TILE_SET_SOURCE: String = "res://test_scenes/ground_tileset.tres"
const SCENE_SOURCE: String = "res://test_scenes/broken_tilemap.tscn"
## Tiles kept: x and y below this. ground_tiles.png has 16px tiles, no margins.
const KEPT_TILES: int = 2
const TILE_PIXELS: int = 16

## [TileSet path, scene path, node name, keep the tiles outside the image]
const OUTPUTS: Array[Array] = [
	["res://test_scenes/outside_texture_tileset.tres", "res://test_scenes/outside_texture_tilemap.tscn", "OutsideTextureTileMap", true],
	["res://test_scenes/removed_tiles_tileset.tres", "res://test_scenes/removed_tiles_tilemap.tscn", "RemovedTilesTileMap", false],
]


func _init() -> void:
	var image: Image = Image.load_from_file(ProjectSettings.globalize_path(IMAGE_SOURCE))
	image.crop(KEPT_TILES * TILE_PIXELS, KEPT_TILES * TILE_PIXELS)
	image.save_png(ProjectSettings.globalize_path(IMAGE_PATH))
	print("Wrote " + IMAGE_PATH)

	var image_uid: String = ResourceUID.id_to_text(ResourceLoader.get_resource_uid(IMAGE_SOURCE))
	var tile_set_uid: String = ResourceUID.id_to_text(ResourceLoader.get_resource_uid(TILE_SET_SOURCE))
	for output: Array in OUTPUTS:
		# Without the uid attribute, the path is used.
		var tile_set_text: String = _without_own_uid(FileAccess.get_file_as_string(TILE_SET_SOURCE))
		tile_set_text = _replace_once(tile_set_text, " uid=\"%s\" path=\"%s\"" % [image_uid, IMAGE_SOURCE], " path=\"%s\"" % IMAGE_PATH)
		if not output[3]:
			tile_set_text = _without_outside_tiles(tile_set_text)
		_write(output[0], tile_set_text)

		var scene_text: String = _without_own_uid(FileAccess.get_file_as_string(SCENE_SOURCE))
		scene_text = _replace_once(scene_text, " uid=\"%s\" path=\"%s\"" % [tile_set_uid, TILE_SET_SOURCE], " path=\"%s\"" % output[0])
		scene_text = _replace_once(scene_text, "[node name=\"BrokenTileMap\"", "[node name=\"%s\"" % output[2])
		_write(output[1], scene_text)
	quit()


## Drops the lines of tiles at x or y >= KEPT_TILES ("3:0/0 = 0", "3:0/0/...").
func _without_outside_tiles(text: String) -> String:
	var regex: RegEx = RegEx.create_from_string("^(\\d+):(\\d+)/")
	var lines: PackedStringArray = []
	for line: String in text.split("\n"):
		var found: RegExMatch = regex.search(line)
		if found != null and (int(found.get_string(1)) >= KEPT_TILES or int(found.get_string(2)) >= KEPT_TILES):
			continue
		lines.append(line)
	return "\n".join(lines)


func _replace_once(text: String, what: String, forwhat: String) -> String:
	if text.count(what) != 1:
		printerr("Not found once: " + what)
		quit(1)
	return text.replace(what, forwhat)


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

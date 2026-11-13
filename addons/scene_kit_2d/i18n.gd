@tool
extends RefCounted
## UI strings in English and Japanese. English is the fallback.
##
## Placeholders use String.format() names: "{total}". Keep the same keys and
## placeholders in every language (tests/test_i18n.gd checks this).

const STRINGS: Dictionary[String, Dictionary] = {
	"en": {
		"check_button": "Check TileSets in scene",
		"not_checked": "Not checked yet.",
		"no_scene": "No scene is open.",
		"no_layers": "No TileMapLayer with a TileSet in this scene.",
		"summary": "{total} finding(s) in {sets} TileSet(s). Select a row to locate the tile. Double-click selects the TileMapLayer; then open the TileSet tab in the bottom panel.",
		"summary_none": "No problems found in {sets} TileSet(s).",
		"embedded_tile_set": "TileSet (embedded)",
		"preview_title": "{tile_set}  -  Source {source} ({texture})",
		"zoom_hint": "On the image: Ctrl + mouse wheel zooms; drag with left + right buttons (or middle button, or Space + left) to pan.",
		"alternative": " alt {alternative}",
		"no_collision": "Source {source}  ({x}, {y}){alternative}: no collision (physics layer {layer})",
		"no_collision_hint": "This tile has no collision polygon on physics layer {layer}, so bodies pass through it. Ignore this if the tile is decoration.",
		"no_physics_layer": "No physics layer. Tiles cannot have collision until one is added.",
		"no_physics_layer_hint": "Open the TileSet in the inspector and add one under Physics Layers.",
	},
	"ja": {
		"check_button": "シーン内の TileSet を検査",
		"not_checked": "まだ検査していません。",
		"no_scene": "シーンが開かれていません。",
		"no_layers": "このシーンには TileSet を持つ TileMapLayer がありません。",
		"summary": "{sets} 個の TileSet で {total} 件見つかりました。行を選ぶと図の中のタイルを示します。ダブルクリックで TileMapLayer を選ぶので、下のパネルの「TileSet」タブで確認してください。",
		"summary_none": "{sets} 個の TileSet に問題は見つかりませんでした。",
		"embedded_tile_set": "TileSet（埋め込み）",
		"preview_title": "{tile_set}  -  ソース {source}（{texture}）",
		"zoom_hint": "画像の上で Ctrl + ホイールで拡大・縮小、左右同時押し（または中ボタン、Space + 左）のドラッグで表示位置を動かせます。",
		"alternative": " 代替 {alternative}",
		"no_collision": "ソース {source}  ({x}, {y}){alternative}：衝突なし（物理レイヤー {layer}）",
		"no_collision_hint": "このタイルは物理レイヤー {layer} に衝突ポリゴンがないため、キャラクターがすり抜けます。装飾用のタイルなら問題ありません。",
		"no_physics_layer": "物理レイヤーがありません。追加するまでタイルに衝突を付けられません。",
		"no_physics_layer_hint": "インスペクターで TileSet を開き、「物理レイヤー（Physics Layers）」で追加してください。",
	},
}

static var _language: String = "en"


## Accepts an editor language code such as "ja" or "ja_JP".
static func set_language(code: String) -> void:
	var base: String = code.get_slice("_", 0).to_lower()
	_language = base if STRINGS.has(base) else "en"


static func get_language() -> String:
	return _language


static func text(key: String, values: Dictionary = {}) -> String:
	var table: Dictionary = STRINGS[_language]
	var template: String = table.get(key, STRINGS["en"].get(key, key))
	return template.format(values)

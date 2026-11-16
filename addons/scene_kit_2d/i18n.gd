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
		"show_on_map": "Mark problem tiles on the map",
		"show_on_map_hint": "In the 2D view, cells that use a tile with a problem get a red frame. The cells of the selected row get a yellow frame.",
		"placed_on_map": "  [{count} on the map]",
		"no_scene": "No scene is open.",
		"no_layers": "No TileMapLayer with a TileSet in this scene.",
		"summary": "{total} problem(s) found in {sets} TileSet(s).\nDouble-click a row, then check the TileSet tab in the bottom panel.",
		"summary_none": "No problems found in {sets} TileSet(s).",
		"embedded_tile_set": "TileSet (embedded)",
		"preview_title": "{tile_set}  -  Source {source} ({texture})",
		"zoom_hint": "Ctrl + mouse wheel: zoom. Drag with left + right buttons (or middle button, or Space + left): pan.",
		"alternative": " alt {alternative}",
		"no_collision": "Source {source}  ({x}, {y}){alternative}: no collision (physics layer {layer})",
		"no_collision_hint": "This tile has no collision polygon on physics layer {layer}, so bodies pass through it. Ignore this if the tile is decoration.",
		"no_physics_layer": "No physics layer. Tiles cannot have collision until one is added.",
		"no_physics_layer_hint": "Open the TileSet in the inspector and add one under Physics Layers.",
		"terrain_name": "Terrain set {terrain_set} \"{name}\"",
		"terrain_not_assigned": "Source {source}  ({x}, {y}){alternative}: no terrain (terrain set {terrain_set}); the terrain tool cannot use it",
		"terrain_not_assigned_hint": "The tile is in terrain set {terrain_set} but its terrain (grass, dirt, ...) is empty, so the terrain tool cannot use it, and its shape counts as missing. Where it was placed by hand it stays, but painting that cell with the terrain tool replaces it. Set Terrain on the tile.",
		"terrain_unused": "Source {source}  ({x}, {y}){alternative}: connections the terrain tool cannot use ({terrain})",
		"terrain_unused_hint": "It connects to: {connections}. When matching corners and sides, a corner counts only if both sides next to it connect too, so the terrain tool cannot use this tile. Fix its connections, or place it by hand.",
		"terrain_set_out_of_range": "Source {source}  ({x}, {y}){alternative}: terrain set {terrain_set} does not exist",
		"terrain_set_out_of_range_hint": "This TileSet has {count} terrain set(s), numbered from 0. Set the tile's terrain set again in the inspector.",
		"terrain_out_of_range": "Source {source}  ({x}, {y}){alternative}: terrain {terrain} does not exist (terrain set {terrain_set})",
		"terrain_out_of_range_hint": "Terrain set {terrain_set} has {count} terrain(s), numbered from 0. Set the tile's terrain again in the inspector.",
		"out_of_range_cause": "The editor never stores such a value. It happens when the TileSet file (.tres) is edited by hand or changed by a Git merge. The terrain tool cannot use this tile.",
		"terrain_missing_group": "{terrain}: {missing} tile(s) missing ({present} / {required} combinations)",
		"terrain_missing_group_hint": "Terrain painting needs one tile for each way of connecting. Where one is missing, Godot places a wrong tile, which can break the neighbors too, or leaves the cell empty.",
		"terrain_missing": "Missing: {shape}",
		"terrain_missing_other": "Missing: tile that connects to {connections} (see the example above for its shape)",
		"terrain_missing_hint": "Connects to: {connections}. In the example, the red X is where this tile goes. Draw a tile of that shape and set its terrain connections the same way.",
		"examples_title": "{terrain}: where the missing tiles go (red X)",
		"examples_hint": "Each example is painted with this terrain's own tiles. A plain shape around the X means that tile is missing too.",
		"shape_isolated": "single tile (connects to nothing)",
		"shape_dead_end": "dead end (connects only to the {dir})",
		"shape_straight_v": "straight (top and bottom)",
		"shape_straight_h": "straight (left and right)",
		"shape_turn": "turn ({dir} and {dir2})",
		"shape_t_junction": "T-junction (all sides but the {dir})",
		"shape_cross": "crossing (all four sides)",
		"shape_outer_corner": "{dir} corner of an area",
		"shape_edge": "{dir} edge of an area",
		"shape_inner_corner": "inner corner (all but the {dir})",
		"shape_inner": "inside of an area (all eight neighbors)",
		"shape_other": "tile that connects to {connections}",
		"connections_none": "nothing",
		"list_separator": ", ",
		"dir_0": "top",
		"dir_1": "top right",
		"dir_2": "right",
		"dir_3": "bottom right",
		"dir_4": "bottom",
		"dir_5": "bottom left",
		"dir_6": "left",
		"dir_7": "top left",
	},
	"ja": {
		"check_button": "シーン内の TileSet を検査",
		"not_checked": "まだ検査していません。",
		"show_on_map": "問題のタイルにマップ上で印を付ける",
		"show_on_map_hint": "2D ビューで、問題のあるタイルを置いたセルを赤枠で示します。選んだ行のタイルのセルは黄色の枠になります。",
		"placed_on_map": "（マップに {count} か所）",
		"no_scene": "シーンが開かれていません。",
		"no_layers": "このシーンには TileSet を持つ TileMapLayer がありません。",
		"summary": "{sets} 個の TileSet で問題が {total} 件見つかりました。\n行をダブルクリックし、下のパネルの「TileSet」タブで確認してください。",
		"summary_none": "{sets} 個の TileSet に問題は見つかりませんでした。",
		"embedded_tile_set": "TileSet（埋め込み）",
		"preview_title": "{tile_set}  -  ソース {source}（{texture}）",
		"zoom_hint": "Ctrl + ホイール：拡大・縮小。左右同時押し（または中ボタン、Space + 左）のドラッグ：表示位置の移動。",
		"alternative": " 代替 {alternative}",
		"no_collision": "ソース {source}  ({x}, {y}){alternative}：衝突なし（物理レイヤー {layer}）",
		"no_collision_hint": "このタイルは物理レイヤー {layer} に衝突ポリゴンがないため、キャラクターがすり抜けます。装飾用のタイルなら問題ありません。",
		"no_physics_layer": "物理レイヤーがありません。追加するまでタイルに衝突を付けられません。",
		"no_physics_layer_hint": "インスペクターで TileSet を開き、「物理レイヤー（Physics Layers）」で追加してください。",
		"terrain_name": "Terrain Set {terrain_set}「{name}」",
		"terrain_not_assigned": "ソース {source}  ({x}, {y}){alternative}：Terrain 未設定（Terrain Set {terrain_set}）、Terrain ツールでは使えない",
		"terrain_not_assigned_hint": "Terrain Set {terrain_set} に入っていますが、Terrain（草・土などの種類）が空なので、Terrain ツールで塗るときにこのタイルは使えません。この形のタイルは足りない扱いになります。手で置いたものはそのまま残りますが、そのセルを Terrain ツールで塗ると別のタイルに置き換わります。タイルの「Terrain（日本語のエディタでは「地形」）」を設定してください。",
		"terrain_unused": "ソース {source}  ({x}, {y}){alternative}：Terrain ツールでは使えないつながり方（{terrain}）",
		"terrain_unused_hint": "つながり：{connections}。角と辺で合わせるモードでは、角は両隣の辺もつながっているときだけ有効なので、Terrain ツールではこのタイルを使えません。つながりを直すか、手で置いてください。",
		"terrain_set_out_of_range": "ソース {source}  ({x}, {y}){alternative}：存在しない Terrain Set {terrain_set} を指している",
		"terrain_set_out_of_range_hint": "この TileSet の Terrain Set は {count} 個で、番号は 0 からです。インスペクターでタイルの Terrain Set を設定し直してください。",
		"terrain_out_of_range": "ソース {source}  ({x}, {y}){alternative}：存在しない Terrain {terrain} を指している（Terrain Set {terrain_set}）",
		"terrain_out_of_range_hint": "Terrain Set {terrain_set} の Terrain は {count} 個で、番号は 0 からです。インスペクターでタイルの Terrain を設定し直してください。",
		"out_of_range_cause": "エディタではこの値は保存されません。TileSet のファイル（.tres）を手で編集したときや、Git のマージで書き換わったときに起きます。Terrain ツールではこのタイルを使えません。",
		"terrain_missing_group": "{terrain}：タイルが {missing} 枚足りません（{present} / {required} 通り）",
		"terrain_missing_group_hint": "Terrain で塗るには、つながり方ごとに1枚ずつタイルが要ります。足りないと、別のタイルが置かれて隣まで崩れたり、セルが空のままになったりします。",
		"terrain_missing": "不足：{shape}",
		"terrain_missing_other": "不足：{connections}とつながるタイル（形は上の完成例を参照）",
		"terrain_missing_hint": "つながり：{connections}。完成例の赤いバツの位置に置くタイルです。その形のタイルを描き、同じつながり方を設定してください。",
		"examples_title": "{terrain}：足りないタイルの置き場所（赤いバツ）",
		"examples_hint": "完成例は、この Terrain の今あるタイルで描いています。バツの周りが単色の図形になっているところは、そのタイルも足りません。",
		"shape_isolated": "どこにもつながらない1マスだけのタイル",
		"shape_dead_end": "{dir}とだけつながる行き止まりタイル",
		"shape_straight_v": "上下につながるまっすぐなタイル",
		"shape_straight_h": "左右につながるまっすぐなタイル",
		"shape_turn": "{dir}と{dir2}につながる曲がり角タイル",
		"shape_t_junction": "{dir}以外の3方向につながるT字タイル",
		"shape_cross": "上下左右につながる十字タイル",
		"shape_outer_corner": "塗った範囲の{dir}の角になるタイル",
		"shape_edge": "塗った範囲の{dir}の辺になるタイル",
		"shape_inner_corner": "{dir}だけつながらない内角タイル",
		"shape_inner": "周り8方向すべてとつながる内側タイル",
		"shape_other": "{connections}とつながるタイル",
		"connections_none": "なし",
		"list_separator": "・",
		"dir_0": "上",
		"dir_1": "右上",
		"dir_2": "右",
		"dir_3": "右下",
		"dir_4": "下",
		"dir_5": "左下",
		"dir_6": "左",
		"dir_7": "左上",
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

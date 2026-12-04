# Scene Kit 2D

Godot 4 向けエディタプラグイン（2D制作支援）。最初の機能は TileSet 検証（Terrain の接続条件の欠け、衝突ポリゴン未設定の検出）。

このリポジトリは公開される。技術情報以外はファイルにもコミットメッセージにも書かない。

## 対象バージョン

- Godot **4.5 以上**。動作確認は 4.5 と 4.6.1 で行う
- `TileMapLayer` を前提にする。非推奨の `TileMap`（layer 引数つきの API）は使わない
- テスト素材（`project.godot`、`test_scenes/`）は **4.5 のエディタで編集・保存する**。新しいエディタで保存すると `config/features` やファイル形式が上がり、4.5 で開けなくなるおそれがある

## コーディング規約

- GDScript のみ（C#、GDExtension は使わない）
- Godot 3 の API・構文は使わない（`yield`、`export var`、`onready var`、`tool`、`connect("signal", obj, "method")`、`KinematicBody2D` など）。4 の `await`、`@export`、`@onready`、`@tool`、`signal.connect(callable)` を使う
- 静的型付けを使う。変数・引数・戻り値・ループ変数に型を書く（`var x: int`、`func f(a: Vector2i) -> void`、`for c: Vector2i in cells`）。コレクションは `Array[T]`、`Dictionary[K, V]` を使う
- エディタで動くスクリプトには `@tool` を付ける
- インデントはタブ（Godot の既定）

## ディレクトリ構成

```
addons/scene_kit_2d/   プラグイン本体（配布するのはこのフォルダだけ）
  plugin.cfg
  plugin.gd            EditorPlugin（ドックの登録と、2D ビューへの印の描画の中継）
  dock.gd              右上のドック。編集中シーンの TileMapLayer の TileSet を検査し、縮小図と一覧で表示
  atlas_preview.gd     アトラスの縮小図。問題のあるタイルに赤枠・斜線、選択中のタイルを黄枠で点滅。Ctrl + ホイールで拡大縮小、左右同時押し・中ボタン・Space + 左のドラッグで移動
  missing_example.gd   足りない Terrain タイルの完成例。周りを同じ Terrain の実物のタイルで塗り、置き場所に赤バツ
  map_overlay.gd       2D ビュー上の印。問題のあるタイルを置いたセルに赤枠、選択中の行のセルに黄枠（plugin.gd が描画を中継）
  tile_set_checker.gd  検査ロジック（TileSet の画像外タイル・衝突・Terrain と、TileSet にないタイルを使うマップのセル。エディタ・UI・表示文言に依存しない。テストから直接呼ぶ）
  i18n.gd              UI 文言（英語・日本語）。エディタの表示言語で切り替え、未対応の言語は英語
tests/                 ヘッドレスで動くテスト（SceneTree を継承、終了コード 0 で成功）
test_scenes/           検証用の素材（わざと不具合を含む。README.md に正解一覧）
demo/                  見本シーン（手描きの素材、わざと不具合を含む）
screenshots/           README 用の画像（.gdignore で Godot に取り込ませない）
project.godot          動作確認用のプロジェクト
```

- 配布 zip（`git archive`、GitHub のリリースの zip）は `addons/` だけになるよう `.gitattributes` の export-ignore で絞っている。`addons/scene_kit_2d/` には LICENSE と短い README のコピーを置く

- `*.uid` と `*.import` はコミットする。`.godot/` はコミットしない
- 改行は LF（`.gitattributes` で統一）

## プラグインの有効化と動作確認

1. Godot 4.5 でリポジトリ直下の `project.godot` を開く
2. プロジェクト → プロジェクト設定 → プラグイン で「Scene Kit 2D」が有効になっていることを確認する（`project.godot` の `[editor_plugins]` で有効化済み）
3. `test_scenes/broken_tilemap.tscn` を開き、`test_scenes/README.md` の想定どおりに検出されるか確認する

コマンドラインでの確認（Windows の例。Godot のパスは環境に合わせる）：

```powershell
# エディタを起動せずにインポートだけ行う
Godot_v4.5-stable_win64_console.exe --headless --path . --import
# プラグインを有効にした状態でエディタを起動して終了し、エラーが出ないか見る
Godot_v4.5-stable_win64_console.exe --headless --editor --path . --quit
# テスト（4.5 と 4.6.1 の両方で PASS を確認する）
Godot_v4.5-stable_win64_console.exe --headless --path . --script res://tests/test_tile_set_checker.gd
```

- 画面に出す文言はすべて `i18n.gd` に置き、英語と日本語の両方を書く（キーとプレースホルダーの一致は `tests/test_i18n.gd` が確認する）
- 検査ロジックは `tile_set_checker.gd` に置き、ドックからもテストからも同じ関数を呼ぶ。新しい検出ルールを足すときは、テストと `test_scenes/README.md` の正解一覧も更新する

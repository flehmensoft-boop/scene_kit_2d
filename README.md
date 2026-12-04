# Scene Kit 2D

[日本語](README.ja.md)

**Check your 2D maps and TileSets together, inside the Godot editor.**

Scene Kit 2D is an editor plugin for Godot 4. Open a scene, press one button, and it lists the problems in the TileSets that the scene uses and marks them on the map.

![The Scene Kit 2D dock next to the 2D view. Cells with a problem tile have a red frame; cells of the selected row have a yellow one.](screenshots/overview_en.png)

## Features

- **Works in the editor, on your scene.** It checks the TileSet of every `TileMapLayer` in the open scene. Nothing to export or import, and it does not change your files.
- **Marks problems on the map.** Cells that use a problem tile get a red frame in the 2D view. Cells of the selected row get a yellow one.
- **Shows missing terrain tiles as a picture.** Wherever it can, the example is painted with your own tiles, with a red X where the missing tile goes.
- **English and Japanese UI.** It follows the editor language. Other languages fall back to English.

### What it checks

| Check | Problem |
| --- | --- |
| Collision | A tile has no collision polygon on a physics layer, or the TileSet has no physics layer. |
| Missing terrain tiles | A terrain lacks some of the combinations it needs (16 for Match Sides and Match Corners, 47 for Match Corners and Sides). |
| Terrain not assigned | A tile is in a terrain set but has no terrain, so the terrain tool cannot use it. |
| Unused connections | In Match Corners and Sides, a tile connects to a corner without both sides next to it, so the terrain tool cannot use it. |
| Nonexistent terrain | A tile points at a terrain set or terrain that does not exist, for example after a Git merge. |
| Tiles outside the image | The atlas image became smaller than the tiles set up on it. |
| Cells with no tile | Cells on the map use a tile that is no longer in the TileSet. Godot shows nothing there and prints no error. |

### Limits

- Made for `TileMapLayer`. The deprecated `TileMap` node is also checked, through the layers Godot keeps inside it, but it has been tested less.
- Terrain checks support square tiles. They are skipped for isometric, half-offset and hexagon TileSets; the other checks still run.
- Tiles that connect two different terrains (transitions) are not counted, because which ones are needed depends on the game.
- A tile without collision is not always a mistake. Ignore the row if the tile is decoration.

## Requirements

Godot **4.5 or later**. Tested on 4.5 and 4.6.1.

## Installation

1. Copy the `addons/scene_kit_2d` folder into your project, so that you have `res://addons/scene_kit_2d/plugin.cfg`.
2. Open **Project > Project Settings > Plugins** and enable **Scene Kit 2D**.
3. The **Scene Kit 2D** tab appears in the dock at the top right, next to the Inspector.

## Usage

1. Open a scene that has `TileMapLayer` nodes.
2. In the Scene Kit 2D dock, press **Check TileSets in scene**.
3. Select a row to highlight the tile in the dock and its cells on the map. Hover over a row for the cause and how to fix it.
4. Double-click a row and check the tile in the **TileSet** tab of the bottom panel.
5. Fix it, then press the button again.

Turn the marks on the map off with **Mark problem tiles on the map**. In the atlas picture, Ctrl + mouse wheel zooms, and dragging with the middle button (or left + right, or Space + left) pans.

To try it, open this repository with Godot 4.5 and check `demo/demo_field.tscn`. Its defects are intentional; see [demo/README.md](demo/README.md).

## See also

[Terrain Doctor](https://goblin-mol.itch.io/terrain-doctor) by goblin-mol is a good companion when you want to test-paint a terrain or check transitions between terrains outside the editor.

## About AI

Scene Kit 2D is developed with the help of AI (Claude Code). The demo images are drawn by hand.

## License

[MIT](LICENSE)

# Demo

A small field to try Scene Kit 2D on. Open `demo_field.tscn` and press **Check TileSets in scene** in the Scene Kit 2D dock. The scene contains **intentional defects**.

## Files

| File | Content |
| --- | --- |
| `ground_tiles.png` | 4x4 atlas of 64px ground tiles (grass and dirt). |
| `props.png` | 4 props of 64px: rock, bush, stump, crate. |
| `ground_tileset.tres` | TileSet: terrain set 0 "Grass" (Match Corners), no physics layer. |
| `props_tileset.tres` | TileSet: 1 physics layer. |
| `demo_field.tscn` | `Node2D` "Field" with `TileMapLayer` "Ground" and "Props" (20 x 11 cells). |
| `make_demo.gd` | Builds the two TileSets and the scene from the two images. |

To rebuild after editing the images (Godot 4.5):

```
godot --headless --path . --import
godot --headless --path . --script res://demo/make_demo.gd
```

### Ground tiles

Tile `(x, y)` has grass at its corners `m = x + y * 4` (1 = top left, 2 = top right, 4 = bottom left, 8 = bottom right); the other corners are dirt. Tiles `(2, 0)` and `(0, 1)` (grass at the top right only, grass at the bottom left only) are left out of the TileSet on purpose.

### Props

| Atlas coords | Prop | Collision |
| --- | --- | --- |
| (0, 0) | Rock | 48 x 48 square |
| (1, 0) | Bush | none (defect) |
| (2, 0) | Stump | none (defect) |
| (3, 0) | Crate | 48 x 48 square |

## Expected findings

| TileSet | Finding |
| --- | --- |
| `ground_tileset.tres` | No physics layer. |
| `ground_tileset.tres` | Terrain set 0 "Grass": combinations covered 14 / 16. Missing: grass at the top right only, grass at the bottom left only. |
| `props_tileset.tres` | No collision on (1, 0) and (2, 0), used by 5 cells. |

## What the map shows

- The left edge of every grass area is cut into notches: Godot falls back to other tiles where the two missing tiles are needed.
- Bushes and stumps get a red frame on the map; rocks and crates do not.

## License

The images were drawn by hand for this project and are under the same MIT license as the plugin (see `LICENSE`).

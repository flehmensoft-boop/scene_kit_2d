# Test scenes

Fixtures for the TileSet validator. They contain **intentional defects**; do not "fix" them.

## Files

| File | Content |
| --- | --- |
| `ground_tiles.png` | 4x4 atlas of 16px single-color tiles. Dark border = side that does not connect. |
| `ground_tileset.tres` | TileSet: 1 terrain set (Match Sides), terrain "Ground", 1 physics layer. |
| `broken_tilemap.tscn` | `Node2D` with one `TileMapLayer` ("Ground") using the TileSet above. |

Atlas coords `(x, y)` encode a side bitmask `m = x + y * 4` (1 = right, 2 = bottom, 4 = left, 8 = top).

## Expected findings — TileSet

| Atlas coords | Defect |
| --- | --- |
| (3, 3) | Top peering bit missing. Same bits as (3, 1) (duplicate); combination R+B+L+T is not covered. |
| (2, 1) | `terrain_set` = 0 but `terrain` is not assigned (-1); combination B+L is not covered. |
| (1, 1) | No collision polygon. |
| (2, 2) | No collision polygon. |

Terrain combinations covered: 14 / 16 (missing: R+B+L+T, B+L).

## Expected findings — TileMapLayer "Ground"

| Cell | Defect |
| --- | --- |
| (5, 2) | Tile claims a right neighbor, but the cell to the right is empty. |
| (15, 1) | Isolated cell whose tile claims left and right neighbors. |
| Block interior (1..4, 1..2) | Uses tile (3, 3), whose top bit is missing. |
| (5, 0) | Uses tile (2, 1), which has no terrain assigned. |
| (8, 1), (12, 1..2), (15, 1) | Use tiles without collision. |

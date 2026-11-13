@tool
extends RefCounted
## Static checks for TileSet configuration problems.
##
## Pure logic: no editor or UI dependency, so it can run from headless tests.

const RULE_NO_PHYSICS_LAYER: String = "no_physics_layer"
const RULE_NO_COLLISION: String = "no_collision"


class Finding:
	extends RefCounted

	var rule: String = ""
	var source_id: int = -1
	var atlas_coords: Vector2i = Vector2i(-1, -1)
	var alternative: int = 0
	var physics_layer: int = -1
	var message: String = ""


## Reports a TileSet without physics layers, or every tile (including
## alternative tiles) that has no collision polygon on a physics layer.
static func check_collision(tile_set: TileSet) -> Array[Finding]:
	var findings: Array[Finding] = []
	var layer_count: int = tile_set.get_physics_layers_count()
	if layer_count == 0:
		var finding: Finding = Finding.new()
		finding.rule = RULE_NO_PHYSICS_LAYER
		finding.message = "No physics layer. Tiles cannot have collision until one is added (TileSet inspector > Physics Layers)."
		findings.append(finding)
		return findings

	for source_index: int in tile_set.get_source_count():
		var source_id: int = tile_set.get_source_id(source_index)
		var atlas: TileSetAtlasSource = tile_set.get_source(source_id) as TileSetAtlasSource
		if atlas == null:
			continue  # Scene collection sources have no TileData.
		for tile_index: int in atlas.get_tiles_count():
			var coords: Vector2i = atlas.get_tile_id(tile_index)
			for alt_index: int in atlas.get_alternative_tiles_count(coords):
				var alternative: int = atlas.get_alternative_tile_id(coords, alt_index)
				var data: TileData = atlas.get_tile_data(coords, alternative)
				for layer: int in layer_count:
					if data.get_collision_polygons_count(layer) > 0:
						continue
					var finding: Finding = Finding.new()
					finding.rule = RULE_NO_COLLISION
					finding.source_id = source_id
					finding.atlas_coords = coords
					finding.alternative = alternative
					finding.physics_layer = layer
					finding.message = "No collision polygon on physics layer %d." % layer
					findings.append(finding)
	return findings

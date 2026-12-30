extends Node2D
class_name MapBuilder
## Loads editable map scenes from res://maps/outpost/outpost.tscn and
## res://maps/rift_yard/rift_yard.tscn instead of painting tiles in code.
## Reads fixed WeaponSpawns pads, dedicated MedkitSpawns pads, PvPSpawns,
## and offline-only Props/Pickups while keeping exact map dimensions.

const TILE_SIZE := 16

const OUTPOST_SCENE := preload("res://maps/outpost/outpost.tscn")
const RIFT_YARD_SCENE := preload("res://maps/rift_yard/rift_yard.tscn")

static var MAP_COLS: int = 38
static var MAP_ROWS: int = 26
static var WORLD_WIDTH: float = 38.0 * 16.0
static var WORLD_HEIGHT: float = 26.0 * 16.0

static var HOME_TILE: Vector2i = Vector2i(17, 6)
static var PLAYER_SPAWN_TILE: Vector2i = Vector2i(17, 14)

var ground_layer: TileMapLayer = null
var decal_layer: TileMapLayer = null
var wall_layer: TileMapLayer = null
var prop_layer: TileMapLayer = null
var overhead_layer: TileMapLayer = null

var _active_map: Node2D = null
var _pvp_spawns: Array[Vector2i] = []
var _medkit_spawns: Array[Vector2i] = []

func build_map(map_id: String = "outpost") -> Dictionary:
	# Clear any previously mounted map or editor preview scene inside MapBuilder
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	_active_map = null
	ground_layer = null
	decal_layer = null
	wall_layer = null
	prop_layer = null
	overhead_layer = null

	var scene: PackedScene = RIFT_YARD_SCENE if map_id == "rift_yard" else OUTPOST_SCENE
	var map_node: Node2D = scene.instantiate() as Node2D
	_active_map = map_node

	ground_layer = map_node.get_node_or_null("GroundLayer") as TileMapLayer
	decal_layer = map_node.get_node_or_null("DecalLayer") as TileMapLayer
	wall_layer = map_node.get_node_or_null("WallLayer") as TileMapLayer
	prop_layer = map_node.get_node_or_null("PropLayer") as TileMapLayer
	overhead_layer = map_node.get_node_or_null("OverheadLayer") as TileMapLayer

	var default_cols: int = 72 if map_id == "rift_yard" else 38
	var default_rows: int = 48 if map_id == "rift_yard" else 26
	MAP_COLS = int(map_node.get_meta("map_cols", default_cols))
	MAP_ROWS = int(map_node.get_meta("map_rows", default_rows))
	WORLD_WIDTH = float(MAP_COLS * TILE_SIZE)
	WORLD_HEIGHT = float(MAP_ROWS * TILE_SIZE)

	# Read editor-placed spawn & dedicated medkit pad markers
	HOME_TILE = Vector2i(36, 24) if map_id == "rift_yard" else Vector2i(17, 6)
	PLAYER_SPAWN_TILE = Vector2i(36, 24) if map_id == "rift_yard" else Vector2i(17, 14)
	_pvp_spawns = []
	_medkit_spawns = []

	var markers: Node = map_node.get_node_or_null("Markers")
	if markers != null:
		var home_m: Node2D = markers.get_node_or_null("HomeTile") as Node2D
		if home_m != null:
			HOME_TILE = _local_to_tile(home_m.position)
		var spawn_m: Node2D = markers.get_node_or_null("PlayerSpawn") as Node2D
		if spawn_m != null:
			PLAYER_SPAWN_TILE = _local_to_tile(spawn_m.position)
		var pvp_grp: Node = markers.get_node_or_null("PvPSpawns")
		if pvp_grp != null:
			for ch in pvp_grp.get_children():
				if ch is Node2D:
					_pvp_spawns.append(_local_to_tile((ch as Node2D).position))
		var med_grp: Node = markers.get_node_or_null("MedkitSpawns")
		if med_grp != null:
			for ch in med_grp.get_children():
				if ch is Node2D:
					_medkit_spawns.append(_local_to_tile((ch as Node2D).position))

	# Strip editor-only CopyPastePalette before add_child so its _ready() never runs
	var palette_node: Node = map_node.get_node_or_null("CopyPastePalette")
	if palette_node != null:
		map_node.remove_child(palette_node)
		palette_node.queue_free()

	# Extract editor-placed template Props, Hazards, WeaponSpawns & ItemPickups into the layout dict,
	# then remove them BEFORE add_child() so their _ready() never runs or duplicates live entities.
	var layout := {
		"barrels_red": [],
		"barrels_blue": [],
		"hazards": [],
		"weapon_pads": [],
		"pickups": [],
	}

	var props_node: Node = map_node.get_node_or_null("Props")
	if props_node != null:
		for ch in props_node.get_children():
			if not (ch is Node2D):
				continue
			var tile: Vector2i = _local_to_tile((ch as Node2D).position)
			var kind: String = str(ch.get("prop_kind"))
			match kind:
				"barrel_red":
					layout["barrels_red"].append(tile)
				"barrel_blue":
					layout["barrels_blue"].append(tile)
		map_node.remove_child(props_node)
		props_node.queue_free()

	var hazards_node: Node = map_node.get_node_or_null("Hazards")
	if hazards_node != null:
		for ch in hazards_node.get_children():
			if not (ch is Node2D):
				continue
			layout["hazards"].append({
				"kind": "blade",
				"tile": _local_to_tile((ch as Node2D).position),
			})
		map_node.remove_child(hazards_node)
		hazards_node.queue_free()

	var weapons_node: Node = map_node.get_node_or_null("WeaponSpawns")
	if weapons_node != null:
		for ch in weapons_node.get_children():
			if not (ch is Node2D):
				continue
			layout["weapon_pads"].append(_local_to_tile((ch as Node2D).position))
		map_node.remove_child(weapons_node)
		weapons_node.queue_free()

	var pickups_node: Node = map_node.get_node_or_null("ItemPickups")
	if pickups_node != null:
		for ch in pickups_node.get_children():
			if not (ch is Node2D):
				continue
			var itype: String = str(ch.get("item_type"))
			if itype == "medkit" or itype == "coin":
				layout["pickups"].append({
					"type": itype,
					"tile": _local_to_tile((ch as Node2D).position),
					"amount": int(ch.get("amount")),
				})
		map_node.remove_child(pickups_node)
		pickups_node.queue_free()

	add_child(map_node)
	return layout

func _local_to_tile(pos: Vector2) -> Vector2i:
	return Vector2i(int(floor(pos.x / float(TILE_SIZE))), int(floor(pos.y / float(TILE_SIZE))))

func tile_to_world(tile: Vector2i) -> Vector2:
	return Vector2((tile.x + 0.5) * TILE_SIZE, (tile.y + 0.5) * TILE_SIZE)

func get_pvp_spawn_tiles() -> Array[Vector2i]:
	if not _pvp_spawns.is_empty():
		return _pvp_spawns
	if MAP_COLS == 72:
		return [
			Vector2i(10, 10), Vector2i(61, 37), Vector2i(61, 10), Vector2i(10, 37),
			Vector2i(36, 8), Vector2i(36, 39), Vector2i(8, 24), Vector2i(63, 24),
			Vector2i(22, 16), Vector2i(49, 31), Vector2i(49, 16), Vector2i(22, 31),
		]
	return [
		Vector2i(6, 4), Vector2i(30, 13), Vector2i(17, 14), Vector2i(21, 21),
		Vector2i(18, 5), Vector2i(11, 20), Vector2i(3, 13), Vector2i(34, 21),
		Vector2i(22, 12), Vector2i(14, 22), Vector2i(29, 16), Vector2i(9, 13),
	]

func get_medkit_spawn_tiles() -> Array[Vector2i]:
	if not _medkit_spawns.is_empty():
		return _medkit_spawns
	if MAP_COLS == 72:
		return [
			Vector2i(18, 12), Vector2i(54, 12),
			Vector2i(18, 36), Vector2i(54, 36),
		]
	return [
		Vector2i(15, 12), Vector2i(28, 12),
		Vector2i(7, 5), Vector2i(18, 21),
	]

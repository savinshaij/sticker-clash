extends Area2D
class_name ItemPickup
## World item pickup with strict offline / multiplayer separation:
##   medkit -> Tiles (6, 12) / tile_0222.png heals HP in BOTH single-player and multiplayer PvP
##   coin   -> Tiles (10, 12) currency for OFFLINE single-player only

@export_enum("medkit", "coin")
var item_type: String = "medkit"
@export var amount: int = 30
@export var magnet_radius: float = 42.0
@export var magnet_speed: float = 128.0

signal picked_up(item_type: String, label_text: String, color: Color, world_pos: Vector2)
signal claimed_pad(pad_index: int)

const TILES_TEX := AssetCatalog.TILES_TEX

const TILE_ATLAS := {
	"coin": Rect2(10 * 16, 12 * 16, 16, 16),
	"medkit": Rect2(6 * 16, 12 * 16, 16, 16),
}

var pickup_uid: int = 0
var pad_index: int = -1
var _time: float = 0.0
var _collected: bool = false
var _cooldown: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D

func _ready() -> void:
	collision_layer = 8 # Layer 4: Pickups
	collision_mask = 2  # Layer 2: Player
	set_deferred("monitoring", true)
	set_deferred("monitorable", true)
	_time = randf() * TAU
	_apply_sprite()
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	add_to_group("pickups")

func setup(p_type: String, p_amount: int = 30, p_pad_index: int = -1) -> void:
	item_type = p_type if (p_type == "medkit" or p_type == "coin") else "medkit"
	amount = p_amount
	pad_index = p_pad_index
	if is_inside_tree():
		_apply_sprite()

func _apply_sprite() -> void:
	var atlas := AtlasTexture.new()
	atlas.atlas = TILES_TEX
	atlas.region = TILE_ATLAS.get(item_type, TILE_ATLAS["medkit"])
	atlas.filter_clip = true
	sprite.texture = atlas
	sprite.scale = Vector2.ONE

func _physics_process(delta: float) -> void:
	if _collected:
		return
	_time += delta * 4.2
	_cooldown = maxf(0.0, _cooldown - delta)
	sprite.position.y = sin(_time) * 2.2

	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if player != null and is_instance_valid(player) and _can_collect():
		var d: float = global_position.distance_to(player.global_position)
		if d < magnet_radius and d > 0.1:
			var dir: Vector2 = (player.global_position - global_position).normalized()
			global_position += dir * magnet_speed * delta
		if d < 14.0:
			_collect(player)

func _can_collect() -> bool:
	if item_type == "coin" and GameState.is_pvp_mode:
		return false
	if item_type == "medkit" and GameState.hp >= GameState.max_hp:
		return false
	return true

func _on_body_entered(body: Node2D) -> void:
	if _collected or not is_instance_valid(body):
		return
	if body.is_in_group("player"):
		_collect(body)

func _on_area_entered(area: Area2D) -> void:
	if _collected or not is_instance_valid(area):
		return
	var owner_node: Node = area.get_parent()
	if owner_node != null and owner_node.is_in_group("player"):
		_collect(owner_node)

func _collect(_player: Node) -> void:
	if _collected:
		return
	if not _can_collect():
		if item_type == "medkit" and _cooldown <= 0.0:
			_cooldown = 1.0
			emit_signal("picked_up", item_type, "Full HP", Color("#f5e1c8"), global_position)
		return

	_collected = true
	remove_from_group("pickups")
	visible = false
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	if pad_index >= 0:
		emit_signal("claimed_pad", pad_index)
	if pickup_uid > 0 and GameState.is_pvp_mode and NetworkManager.is_multiplayer:
		NetworkManager.send_item_pickup_claimed(pickup_uid)
	match item_type:
		"coin":
			if not GameState.is_pvp_mode:
				GameState.coins += amount
				GameState.add_score(amount * 2)
				AudioManager.play_variant("coin", -5.0)
				emit_signal("picked_up", item_type, "+%dG" % amount, Color("#ffd982"), global_position)
		"medkit":
			var healed: int = mini(amount, GameState.max_hp - GameState.hp)
			GameState.hp = mini(GameState.max_hp, GameState.hp + amount)
			if GameState.is_pvp_mode and NetworkManager.is_multiplayer and healed > 0:
				NetworkManager.send_heal(healed)
			GameState.emit_signal("hud_updated")
			AudioManager.play_sfx("coin-c", -4.0)
			emit_signal("picked_up", item_type, "+%d HP" % healed, Color("#6dd1b8"), global_position)

	queue_free()

func force_remove() -> void:
	if _collected:
		return
	_collected = true
	remove_from_group("pickups")
	visible = false
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	queue_free()

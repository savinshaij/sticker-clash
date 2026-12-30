extends Area2D
class_name DesertHazard
## Spinning Blade hazard reusing the portal graphic (Tiles 16, 6) with continuous
## rotation, contact damage, and knockback. Host-authoritative in multiplayer PvP.

@export_enum("blade")
var hazard_kind: String = "blade"

@export var damage: int = 18
@export var tick_interval: float = 0.55
@export var knockback_strength: float = 165.0

var _time: float = 0.0
var _last_hit_ms: Dictionary = {} # target key -> last hit Time.get_ticks_msec()

@onready var sprite: Sprite2D = $Sprite2D
@onready var aura: Polygon2D = $Aura

func _ready() -> void:
	collision_layer = 64 # Layer 7: Hazards
	collision_mask = 2 | 4 # Affects Player (2) and Enemies (4)
	set_deferred("monitoring", true)
	set_deferred("monitorable", true)
	_time = randf() * TAU
	_apply_visual()
	add_to_group("hazards")

func _apply_visual() -> void:
	var atlas := AtlasTexture.new()
	atlas.atlas = AssetCatalog.TILES_TEX
	atlas.region = Rect2(16 * 16, 6 * 16, 16, 16)
	atlas.filter_clip = true
	sprite.texture = atlas
	sprite.scale = Vector2(1.35, 1.35)
	aura.color = Color(0.92, 0.36, 0.32, 0.28)

func compute_knockback_from(target_pos: Vector2, strength: float) -> Vector2:
	var diff: Vector2 = target_pos - global_position
	var nrm: Vector2 = diff.normalized() if diff.length_squared() > 0.01 else Vector2.RIGHT.rotated(_time)
	return nrm * strength

func _physics_process(delta: float) -> void:
	_time += delta
	# Continuous blade spin (reuses portal spin animation at menacing speed)
	sprite.rotation += delta * 6.5
	var pulse: float = 0.94 + sin(_time * 6.0) * 0.1
	aura.scale = Vector2(pulse, pulse)
	aura.color = Color(0.95, 0.36, 0.32, 0.24 + sin(_time * 6.0) * 0.08)

	if GameState.phase != "PLAYING":
		return

	if not NetworkManager.is_authority():
		return

	var now_ms: int = Time.get_ticks_msec()
	var cd_ms: int = maxi(150, int(round(tick_interval * 1000.0)))
	var bodies: Array[Node2D] = get_overlapping_bodies()
	for b in bodies:
		if not is_instance_valid(b):
			continue
		if b is Player:
			var pl: Player = b as Player
			if pl.is_dead():
				continue
			var key: String = "p_%d" % pl.peer_id
			var prev_ms: int = int(_last_hit_ms.get(key, -100000))
			if now_ms - prev_ms < cd_ms:
				continue
			_last_hit_ms[key] = now_ms
			var push: Vector2 = compute_knockback_from(pl.global_position, knockback_strength)
			if GameState.is_pvp_mode:
				NetworkManager.host_apply_damage(pl.peer_id, damage, push, 0, "Blade")
			elif not pl.is_remote:
				pl.take_damage(damage, push, "Blade")
		elif not GameState.is_pvp_mode and b.is_in_group("enemies") and b.has_method("take_damage"):
			var ekey: String = "e_%d" % b.get_instance_id()
			var eprev: int = int(_last_hit_ms.get(ekey, -100000))
			if now_ms - eprev < cd_ms:
				continue
			_last_hit_ms[ekey] = now_ms
			var dmg_e: int = maxi(6, int(round(float(damage) * 0.85)))
			var push_e: Vector2 = compute_knockback_from(b.global_position, knockback_strength * 0.72)
			b.take_damage(dmg_e, push_e)

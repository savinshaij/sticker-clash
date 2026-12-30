extends Area2D
class_name WeaponPickup
## Standard-weapon world pickup / dropped gun (zero MK2 upgrades).
## Tracks self-contained mag + reserve ammo, fixed map pad index, and
## authoritative despawn timers for dropped guns:
##   - Empty dropped gun   -> 25s (< 1 min)
##   - Dropped gun w/ ammo -> 45s

signal claimed(pickup_id: int, weapon_id: String, mag: int, reserve: int, by_peer: int)
signal despawned(pickup_id: int)

const DESPAWN_EMPTY_SEC := 25.0
const DESPAWN_WITH_AMMO_SEC := 45.0
const BLINK_WINDOW_SEC := 5.0

@export var weapon_id: String = "rifle"
@export var mag_ammo: int = -1
@export var reserve_ammo: int = -1

var pickup_id: int = 0
var is_map_spawn: bool = false
var pad_index: int = -1
var despawn_timer: float = -1.0 # -1 = permanent map pad spawn

var _claimed: bool = false
var _time: float = 0.0
var _vel: Vector2 = Vector2.ZERO
var _z: float = 0.0
var _vz: float = 0.0
var _pickup_lock_timer: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var glow: Polygon2D = $Glow

func _ready() -> void:
	collision_layer = 8 # Layer 4: Pickups
	collision_mask = 2  # Layer 2: Player
	set_deferred("monitoring", true)
	set_deferred("monitorable", true)
	_time = randf() * TAU
	var w: Dictionary = AssetCatalog.get_weapon_data(weapon_id)
	if mag_ammo < 0:
		mag_ammo = int(w["mag"])
	if reserve_ammo < 0:
		reserve_ammo = int(w["reserve"])
	_apply_visual()
	add_to_group("weapon_pickups")

func setup(
	p_id: int,
	p_weapon_id: String,
	p_mag: int = -1,
	p_reserve: int = -1,
	toss_vel: Vector2 = Vector2.ZERO,
	p_is_map_spawn: bool = false,
	p_pad_index: int = -1
) -> void:
	pickup_id = p_id
	weapon_id = p_weapon_id if AssetCatalog.WEAPONS.has(p_weapon_id) else "pistol"
	is_map_spawn = p_is_map_spawn
	pad_index = p_pad_index
	var w: Dictionary = AssetCatalog.get_weapon_data(weapon_id)
	var is_melee: bool = bool(w["melee"])
	mag_ammo = p_mag if p_mag >= 0 else int(w["mag"])
	reserve_ammo = p_reserve if p_reserve >= 0 else int(w["reserve"])
	if is_map_spawn:
		despawn_timer = -1.0
	else:
		var is_empty: bool = (not is_melee) and mag_ammo <= 0 and reserve_ammo <= 0
		despawn_timer = DESPAWN_EMPTY_SEC if is_empty else DESPAWN_WITH_AMMO_SEC
	if toss_vel.length_squared() > 0.1:
		_vel = toss_vel
		_z = 5.0
		_vz = 68.0
		_pickup_lock_timer = 0.55
	if is_inside_tree():
		_apply_visual()

func is_empty_ammo() -> bool:
	var w: Dictionary = AssetCatalog.get_weapon_data(weapon_id)
	if bool(w["melee"]):
		return false
	return mag_ammo <= 0 and reserve_ammo <= 0

func _apply_visual() -> void:
	if sprite == null:
		return
	sprite.texture = AssetCatalog.get_weapon_tex(weapon_id)
	sprite.scale = Vector2(0.95, 0.95)
	var empty: bool = is_empty_ammo()
	sprite.modulate = Color(0.68, 0.58, 0.58, 0.92) if empty else Color.WHITE
	if glow != null:
		if empty:
			glow.color = Color(0.85, 0.35, 0.32, 0.18)
		elif weapon_id == "launcher" or weapon_id == "sniper" or weapon_id == "mg":
			glow.color = Color(1.0, 0.85, 0.51, 0.34)
		else:
			glow.color = Color(0.76, 0.58, 1.0, 0.24)

func _physics_process(delta: float) -> void:
	if _claimed:
		return
	_time += delta * 3.8
	if _pickup_lock_timer > 0.0:
		_pickup_lock_timer -= delta
	if _vel.length_squared() > 1.0 or _z > 0.0:
		global_position += _vel * delta
		_vel = _vel.lerp(Vector2.ZERO, minf(1.0, delta * 5.0))
		_vz -= 220.0 * delta
		_z = maxf(0.0, _z + _vz * delta)
		if _z <= 0.0:
			_vz = 0.0
	sprite.position.y = -_z + sin(_time) * 2.0
	if glow != null:
		var pulse: float = 0.88 + sin(_time * 1.4) * 0.14
		glow.scale = Vector2(pulse, pulse * 0.6)

	if despawn_timer > 0.0:
		despawn_timer -= delta
		if despawn_timer <= BLINK_WINDOW_SEC:
			var blink_on: bool = int(despawn_timer * 6.0) % 2 == 0
			sprite.modulate.a = 0.92 if blink_on else 0.28
		if despawn_timer <= 0.0:
			# In multiplayer PvP, only the Host broadcasts authoritative despawn
			if (not GameState.is_pvp_mode) or NetworkManager.is_authority():
				_claimed = true
				remove_from_group("weapon_pickups")
				visible = false
				set_deferred("monitoring", false)
				set_deferred("monitorable", false)
				emit_signal("despawned", pickup_id)
				queue_free()
			else:
				despawn_timer = 0.0

func can_be_picked_up() -> bool:
	return (not _claimed) and _pickup_lock_timer <= 0.0

func get_prompt_text() -> String:
	var w: Dictionary = AssetCatalog.get_weapon_data(weapon_id)
	var key_lbl: String = SettingsManager.get_binding_label("interact")
	if bool(w["melee"]):
		return "[%s] %s" % [key_lbl, str(w["name"])]
	if is_empty_ammo():
		return "[%s] %s (EMPTY)" % [key_lbl, str(w["name"])]
	return "[%s] %s (%d/%d)" % [key_lbl, str(w["name"]), mag_ammo, reserve_ammo]

func try_claim(by_peer: int = 1) -> bool:
	if _claimed or _pickup_lock_timer > 0.0:
		return false
	_claimed = true
	remove_from_group("weapon_pickups")
	visible = false
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	emit_signal("claimed", pickup_id, weapon_id, mag_ammo, reserve_ammo, by_peer)
	queue_free()
	return true

func force_remove() -> void:
	if _claimed:
		return
	_claimed = true
	remove_from_group("weapon_pickups")
	visible = false
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	queue_free()

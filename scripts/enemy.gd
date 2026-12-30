extends CharacterBody2D
class_name DesertEnemy
## Desert enemy with contact damage, melee slams, ranged orbs, boss radial salvos,
## weapon drop chance, and subtle reddish tint for clear identification across all maps.

signal defeated(kind: String, pos: Vector2)
signal spawned_projectile(proj: Projectile)

@export_enum("grub", "moth", "hopper", "brute", "boss")
var enemy_kind: String = "grub"

const PROJ_SCENE := preload("res://scenes/projectile.tscn")

const STATS := {
	"grub": {"row": 0, "hp": 34, "speed": 44.0, "dmg": 10, "score": 25, "ranged": false, "boss": false, "label": "Grub"},
	"moth": {"row": 1, "hp": 48, "speed": 40.0, "dmg": 12, "score": 40, "ranged": true, "boss": false, "label": "Moth"},
	"hopper": {"row": 2, "hp": 58, "speed": 56.0, "dmg": 14, "score": 50, "ranged": false, "boss": false, "label": "Hopper"},
	"brute": {"row": 3, "hp": 150, "speed": 31.0, "dmg": 22, "score": 110, "ranged": false, "boss": false, "label": "Brute"},
	"boss": {"row": 3, "hp": 600, "speed": 40.0, "dmg": 26, "score": 500, "ranged": true, "boss": true, "label": "Ironfang"},
}

var hp: int = 34
var max_hp: int = 34
var badge_letter_idx: int = 0
var _is_dead: bool = false
var _walk_phase: float = 0.0
var _flash: float = 0.0
var _fire_timer: float = 1.4
var _jump_timer: float = 1.4
var _contact_cd: float = 0.0
var _time: float = 0.0

const ENEMY_TINT := Color(1.0, 0.70, 0.65, 1.0) # Subtle muted reddish tint (not oversaturated)

var _hp_bar_bg: ColorRect = null
var _hp_bar_fill: ColorRect = null

@onready var sprite: Sprite2D = $Sprite2D
@onready var col_shape: CollisionShape2D = $CollisionShape2D

func _ready() -> void:
	_time = randf() * TAU
	var s: Dictionary = STATS.get(enemy_kind, STATS["grub"])
	var scale_mult: float = (1.0 + (GameState.wave - 1) * 0.12) if not bool(s["boss"]) else 1.0
	max_hp = int(round(float(s["hp"]) * scale_mult))
	hp = max_hp

	var atlas := AtlasTexture.new()
	atlas.atlas = AssetCatalog.PLAYERS_TEX if bool(s["boss"]) else AssetCatalog.ENEMIES_TEX
	atlas.region = Rect2(0, int(s["row"]) * 24, 24, 24)
	sprite.texture = atlas
	if bool(s["boss"]):
		sprite.scale = Vector2(1.42, 1.42)
	elif enemy_kind == "brute":
		sprite.scale = Vector2(1.18, 1.18)

	sprite.modulate = ENEMY_TINT
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	# Compact enemy health bar shown once damaged
	_hp_bar_bg = ColorRect.new()
	_hp_bar_bg.color = Color("#382b3e")
	_hp_bar_bg.size = Vector2(20, 3)
	_hp_bar_bg.position = Vector2(-10, 10 if bool(s["boss"]) else 9)
	_hp_bar_bg.visible = false
	_hp_bar_fill = ColorRect.new()
	_hp_bar_fill.color = Color("#d45d42")
	_hp_bar_fill.size = Vector2(18, 1)
	_hp_bar_fill.position = Vector2(1, 1)
	_hp_bar_bg.add_child(_hp_bar_fill)
	add_child(_hp_bar_bg)

	add_to_group("enemies")

func _physics_process(delta: float) -> void:
	if _is_dead:
		return
	_time += delta
	_flash = maxf(0.0, _flash - delta * 5.0)
	_contact_cd = maxf(0.0, _contact_cd - delta)
	sprite.modulate = Color(2.0, 1.7, 1.65) if _flash > 0.2 else ENEMY_TINT

	if GameState.phase != "PLAYING":
		velocity = Vector2.ZERO
		return

	var player: Node2D = _find_nearest_player()
	if player == null:
		return

	var s: Dictionary = STATS.get(enemy_kind, STATS["grub"])
	var to_p: Vector2 = player.global_position - global_position
	var d: float = to_p.length()
	var dir: Vector2 = to_p.normalized() if d > 0.1 else Vector2.RIGHT
	var spd: float = float(s["speed"])

	if enemy_kind == "hopper":
		_jump_timer -= delta
		if _jump_timer < 0.34:
			spd *= 1.95
		if _jump_timer <= 0.0:
			_jump_timer = 1.65

	var p_col_node: Node = player.get_node_or_null("CollisionShape2D")
	var e_col_pos: Vector2 = col_shape.global_position if col_shape != null else global_position
	var p_col_pos: Vector2 = (p_col_node as Node2D).global_position if p_col_node is Node2D else player.global_position
	var to_col: Vector2 = p_col_pos - e_col_pos
	var col_d: float = to_col.length()
	var col_dir: Vector2 = to_col.normalized() if col_d > 0.1 else dir

	if enemy_kind == "moth" and d < 92.0:
		velocity = velocity.lerp(Vector2(-dir.y, dir.x) * spd, delta * 5.0)
		sprite.position.y = sin(_time * 6.0) * 3.0
	elif _contact_cd > 0.0 and col_d < 19.0:
		# Brief backoff right after biting/bumping so enemies don't stay glued to the player
		velocity = velocity.lerp(-col_dir * spd * 0.65, delta * 10.0)
	else:
		velocity = velocity.lerp(dir * spd, delta * 8.0)

	move_and_slide()

	# Re-check actual post-slide contact & distance (collider radii sum = 7.0 + 6.5 = 13.5px)
	var touched_player: bool = false
	for ci in range(get_slide_collision_count()):
		var sc: KinematicCollision2D = get_slide_collision(ci)
		if sc != null and sc.get_collider() == player:
			touched_player = true
			break
	e_col_pos = col_shape.global_position if col_shape != null else global_position
	p_col_pos = (p_col_node as Node2D).global_position if p_col_node is Node2D else player.global_position
	col_d = e_col_pos.distance_to(p_col_pos)
	col_dir = (p_col_pos - e_col_pos).normalized() if col_d > 0.1 else dir

	sprite.flip_h = dir.x < 0.0
	_walk_phase += delta * 7.0
	var atlas: AtlasTexture = sprite.texture as AtlasTexture
	if atlas != null:
		var fc: int = 2 if (enemy_kind == "hopper" and _jump_timer < 0.34) else int(_walk_phase) % 2
		atlas.region = Rect2(fc * 24, int(s["row"]) * 24, 24, 24)

	# Contact & brute melee slam damage (radius exceeds physical collider separation!)
	var hit_r: float = 26.0 if bool(s["boss"]) else (21.0 if enemy_kind == "brute" else 18.0)
	if (touched_player or col_d < hit_r) and _contact_cd <= 0.0 and player.has_method("take_damage"):
		_contact_cd = 0.65
		var src_lbl: String = "%s Slam" % str(s["label"]) if enemy_kind == "brute" or bool(s["boss"]) else "%s Bite" % str(s["label"])
		var knock_mag: float = 140.0 if enemy_kind == "brute" or bool(s["boss"]) else 95.0
		player.take_damage(int(s["dmg"]), col_dir * knock_mag, src_lbl)
		# Separate the enemy back cleanly so grub/hopper never stick on the player
		velocity = -col_dir * (95.0 if enemy_kind == "hopper" else 75.0)
	elif touched_player and _contact_cd > 0.0:
		velocity = -col_dir * 65.0

	# Ranged attacks (Moth orb + Boss radial barrage & explosive rocket)
	if bool(s["ranged"]) and NetworkManager.is_authority():
		_fire_timer -= delta
		if _fire_timer <= 0.0 and d < 245.0:
			_fire_timer = 1.45 if bool(s["boss"]) else 2.15
			var base_ang: float = dir.angle()
			if bool(s["boss"]):
				if randf() < 0.35:
					# Boss fires an explosive homing-free rocket!
					_spawn_orb(base_ang, 145.0, 26, Color("#ffae66"), "rocket", 46.0)
					AudioManager.play_sfx("shoot-f", -3.0)
				else:
					for i in range(6):
						var a: float = base_ang + (float(i) - 2.5) * PI / 6.0
						_spawn_orb(a, 118.0, 16, Color("#d45d42"), "boss_orb", 0.0)
					AudioManager.play_sfx("shoot-e", -4.0)
			else:
				_spawn_orb(base_ang, 98.0, 12, Color("#c293ff"), "enemy_orb", 0.0)

func _find_nearest_player() -> Node2D:
	var best: Node2D = null
	var best_d: float = 99999.0
	for p_node in get_tree().get_nodes_in_group("all_players"):
		if not is_instance_valid(p_node) or not (p_node is Node2D):
			continue
		if p_node.has_method("is_dead") and p_node.is_dead():
			continue
		var p2: Node2D = p_node as Node2D
		var d: float = global_position.distance_to(p2.global_position)
		if d < best_d:
			best_d = d
			best = p2
	return best

func _spawn_orb(angle: float, spd: float, dmg: int, color: Color, p_type: String, blast: float) -> void:
	var orb: Projectile = PROJ_SCENE.instantiate() as Projectile
	orb.position = global_position + Vector2.RIGHT.rotated(angle) * 10.0
	orb.direction = Vector2.RIGHT.rotated(angle)
	orb.speed = spd
	orb.damage = dmg
	orb.from_player = false
	orb.max_range = 240.0
	orb.color = color
	orb.proj_type = p_type
	orb.blast_radius = blast
	orb.knockback = 100.0 if p_type == "rocket" else 60.0
	emit_signal("spawned_projectile", orb)
	get_tree().current_scene.call_deferred("add_child", orb)

func take_damage(amount: int, knockback: Vector2 = Vector2.ZERO) -> void:
	if _is_dead:
		return
	hp -= amount
	_flash = 1.0
	velocity += knockback
	if _hp_bar_bg != null:
		_hp_bar_bg.visible = hp > 0 and hp < max_hp
		_hp_bar_fill.size.x = 18.0 * clampf(float(hp) / maxf(1.0, float(max_hp)), 0.0, 1.0)
	AudioManager.play_variant("hurt", -7.0)
	if hp <= 0:
		_is_dead = true
		remove_from_group("enemies")
		set_deferred("collision_layer", 0)
		if col_shape != null:
			col_shape.set_deferred("disabled", true)
		visible = false
		var s: Dictionary = STATS.get(enemy_kind, STATS["grub"])
		GameState.add_score(int(s["score"]))
		GameState.register_kill()
		emit_signal("defeated", enemy_kind, global_position)
		queue_free()

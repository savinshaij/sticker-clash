extends Area2D
class_name Projectile
## Multi-type projectile supporting bullets, heavy rounds, pellets, piercing sniper beams,
## explosive rockets, shrapnel, enemy orbs, and authoritative PvP human-vs-human hits.

signal exploded(pos: Vector2, radius: float, damage: int, from_player: bool, owner_peer: int)
signal hit_target(is_player_shot: bool)
signal hit_pvp_player(target_peer: int, damage: int, knockback: Vector2, owner_peer: int, source: String)

var direction: Vector2 = Vector2.RIGHT
var speed: float = 260.0
var damage: int = 20
var from_player: bool = true
var owner_peer: int = 1
var pierce: int = 1
var max_range: float = 220.0
var color: Color = Color("#ffd982")
var proj_type: String = "bullet" # bullet | heavy | pellet | sniper | rocket | shrapnel | enemy_orb | boss_orb
var blast_radius: float = 0.0
var knockback: float = 65.0
var weapon_name: String = "Weapon"
var is_visual_only: bool = false

var _traveled: float = 0.0
var _hit_ids: Array[int] = []
var _consumed: bool = false
var _trail_timer: float = 0.0

@onready var outline: Polygon2D = $Outline
@onready var visual: Polygon2D = $Visual
@onready var sprite: Sprite2D = $Sprite2D

func _ready() -> void:
	collision_layer = 32 # Layer 6: Projectiles
	if GameState.is_pvp_mode:
		collision_mask = 1 | 2 # World + all players (PvP!)
	else:
		collision_mask = (1 | 4) if from_player else (1 | 2)
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	rotation = direction.angle()
	_apply_style()
	add_to_group("projectiles")

func _apply_style() -> void:
	visual.color = color
	sprite.visible = false
	outline.visible = true
	visual.visible = true
	match proj_type:
		"rocket":
			sprite.texture = AssetCatalog.get_ui_icon(AssetCatalog.UI_ROCKET_ICON)
			sprite.visible = true
			sprite.rotation = PI * 0.5
			sprite.scale = Vector2(0.85, 0.85)
			outline.visible = false
			visual.visible = false
		"sniper":
			outline.scale = Vector2(2.4, 0.55)
			visual.scale = Vector2(2.6, 0.5)
		"heavy":
			outline.scale = Vector2(1.3, 1.1)
			visual.scale = Vector2(1.3, 1.1)
		"pellet":
			outline.scale = Vector2(0.75, 0.75)
			visual.scale = Vector2(0.72, 0.72)
		"shrapnel":
			outline.scale = Vector2(0.95, 0.65)
			visual.scale = Vector2(0.9, 0.6)
		"boss_orb":
			outline.scale = Vector2(1.35, 1.35)
			visual.scale = Vector2(1.3, 1.3)
		_:
			outline.scale = Vector2(1.1, 0.85)
			visual.scale = Vector2(1.05, 0.82)

func _physics_process(delta: float) -> void:
	if _consumed:
		return
	var step: Vector2 = direction * speed * delta
	global_position += step
	_traveled += step.length()
	if proj_type == "rocket":
		_trail_timer -= delta
		if _trail_timer <= 0.0:
			_trail_timer = 0.035
			_spawn_smoke_puff()
	if _traveled >= max_range:
		if blast_radius > 0.0 and not is_visual_only:
			emit_signal("exploded", global_position, blast_radius, damage, from_player, owner_peer)
		_consume()

func _spawn_smoke_puff() -> void:
	var puff := Polygon2D.new()
	puff.color = Color(0.95, 0.88, 0.76, 0.6)
	puff.polygon = PackedVector2Array([-2.5, 0, 0, -2.5, 2.5, 0, 0, 2.5])
	puff.position = global_position - direction * 6.0
	var parent_n: Node = get_parent()
	if parent_n != null:
		parent_n.call_deferred("add_child", puff)
		call_deferred("_fade_puff", puff)

func _fade_puff(puff: Polygon2D) -> void:
	if not is_instance_valid(puff) or not puff.is_inside_tree():
		return
	var tw: Tween = puff.create_tween()
	tw.tween_property(puff, "modulate:a", 0.0, 0.28)
	tw.parallel().tween_property(puff, "scale", Vector2(2.2, 2.2), 0.28)
	tw.tween_callback(puff.queue_free)

func _consume() -> void:
	if _consumed:
		return
	_consumed = true
	remove_from_group("projectiles")
	visible = false
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	queue_free()

func _on_body_entered(body: Node2D) -> void:
	if _consumed or not is_instance_valid(body):
		return
	if body is TileMapLayer:
		if blast_radius > 0.0 and not is_visual_only:
			emit_signal("exploded", global_position, blast_radius, damage, from_player, owner_peer)
		_consume()
		return
	var bid: int = body.get_instance_id()
	if bid in _hit_ids:
		return

	# Strict PvP human-vs-human hit handling!
	if GameState.is_pvp_mode and body is Player:
		var pl: Player = body as Player
		if pl.is_dead():
			return
		if pl.peer_id == owner_peer and proj_type != "shrapnel":
			return
		_hit_ids.append(bid)
		if is_visual_only:
			_consume()
			return
		emit_signal("hit_target", owner_peer == NetworkManager.get_local_peer_id())
		if blast_radius > 0.0:
			emit_signal("exploded", global_position, blast_radius, damage, true, owner_peer)
			_consume()
			return
		emit_signal("hit_pvp_player", pl.peer_id, damage, direction * knockback, owner_peer, weapon_name)
		pierce -= 1
		if pierce <= 0:
			_consume()
		return

	if from_player and body.is_in_group("enemies") and body.has_method("take_damage"):
		_hit_ids.append(bid)
		emit_signal("hit_target", true)
		if blast_radius > 0.0:
			emit_signal("exploded", global_position, blast_radius, damage, true, owner_peer)
			_consume()
			return
		body.take_damage(damage, direction * knockback)
		pierce -= 1
		if pierce <= 0:
			_consume()
	elif from_player and body.is_in_group("props") and body.has_method("take_damage"):
		if not is_visual_only:
			emit_signal("hit_target", owner_peer == NetworkManager.get_local_peer_id())
			if blast_radius > 0.0:
				emit_signal("exploded", global_position, blast_radius, damage, true, owner_peer)
				_consume()
				return
			body.take_damage(damage)
		_consume()
	elif not from_player and body.is_in_group("player") and body.has_method("take_damage"):
		if is_visual_only:
			_consume()
			return
		if blast_radius > 0.0:
			emit_signal("exploded", global_position, blast_radius, damage, false, owner_peer)
		else:
			var src: String = "Boss Blast" if proj_type == "boss_orb" else ("Shrapnel" if proj_type == "shrapnel" else "Enemy Fire")
			body.take_damage(damage, direction * knockback, src)
		_consume()
	elif not from_player and body.is_in_group("enemies") and proj_type == "shrapnel" and body.has_method("take_damage"):
		_hit_ids.append(bid)
		body.take_damage(damage, direction * knockback)
		_consume()

func _on_area_entered(area: Area2D) -> void:
	if _consumed or not is_instance_valid(area) or is_visual_only:
		return
	if from_player and area.is_in_group("props") and area.has_method("take_damage"):
		emit_signal("hit_target", owner_peer == NetworkManager.get_local_peer_id())
		if blast_radius > 0.0:
			emit_signal("exploded", global_position, blast_radius, damage, true, owner_peer)
		else:
			area.take_damage(damage)
		_consume()

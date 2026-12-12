extends CharacterBody2D
## Pien敵: 巡回、正面索敵攻撃、HP0時の消滅演出を管理する。

signal stomped
signal hp_changed(current_hp: int, maximum_hp: int)

const SPEED := 65.0
const GRAVITY := 1500.0
const MAX_FALL_SPEED := 800.0
const MAX_HP := 100
const STOMP_AP := 50
const HITSTUN_TIME := 0.3
const HITSTUN_KNOCKBACK := 540.0
const HITSTUN_LAUNCH := -360.0
const HITSTUN_ALPHA := 0.45
const DETECTION_DISTANCE := 180.0
const DETECTION_VERTICAL_DISTANCE := 96.0
const NORMAL_ANIMATION_FRAMES := 30
const ATTACK_PREPARE_FRAMES := 20
const ATTACK_GROW_FRAMES := 8
const ATTACK_ACTIVE_START := 28
const ATTACK_ACTIVE_END := 30
const ATTACK_RECOVERY_END := 36
const ATTACK_COOLDOWN_FRAMES := 180
const DEATH_FRAMES := 90
const ENEMY_ATTACK_AP := 25
const CLIFF_PROBE_FORWARD := 42.0
const CLIFF_PROBE_DEPTH := 92.0
const STOMP_TOLERANCE := 48.0
# 衝突形状が取得できない場合のフォールバック(シーン各カプセルの半高さ)。
const PLAYER_HALF_HEIGHT_FALLBACK := 120.5
const ENEMY_HALF_HEIGHT_FALLBACK := 56.0
const NORMAL_SCALE := Vector2(0.375, 0.4375)
const PANTI_SCALE := Vector2(0.4937, 0.4375)

const ATTACK_MOTION := preload("res://data/motions/enemy_attack.tres")

var attack_motion: MotionData = ATTACK_MOTION

@onready var normal_sprite: Sprite2D = $Visual/NormalSprite
@onready var attack_sprite: Sprite2D = $Visual/AttackSprite
@onready var panti_sprite: Sprite2D = $Visual/PantiSprite
@onready var death_sprite: Sprite2D = $Visual/DeathSprite
@onready var hurt: Area2D = $Hurt
@onready var attack_area: Area2D = $AttackArea
@onready var hp_bar: ProgressBar = $HPBar

var dir := -1
var dead := false
var hp := MAX_HP
var hit_stop_frames := 0
var hit_reaction_frames := 0
var hit_reaction_airborne := false
var attack_frame := -1
var attack_cooldown_frame := 0
var death_frame := -1
var _hitbox_debug_draw: Node2D
var _attack_hit_targets: Array[Node] = []


func _ready() -> void:
	_apply_motion_data()
	add_to_group("enemy")
	hurt.add_to_group("enemy_hurt")
	hurt.body_entered.connect(_on_hurt_body_entered)
	hurt.area_entered.connect(_on_hurt_area_entered)
	hp_changed.connect(_on_hp_changed)
	_hp_bar_setup()
	_hitbox_debug_draw = preload("res://scripts/hitbox_debug.gd").new()
	_hitbox_debug_draw.name = "HitboxDebug"
	add_child(_hitbox_debug_draw)
	attack_area.monitoring = false
	attack_sprite.visible = false
	panti_sprite.visible = false
	death_sprite.visible = false
	_apply_facing()
	hp_changed.emit(hp, MAX_HP)


func _apply_motion_data() -> void:
	if attack_motion == null:
		return
	var attack_shape := attack_area.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if attack_shape != null and attack_shape.shape is RectangleShape2D and attack_motion.hitbox_size != Vector2.ZERO:
		(attack_shape.shape as RectangleShape2D).size = attack_motion.hitbox_size


func _physics_process(dt: float) -> void:
	if hit_stop_frames > 0:
		hit_stop_frames -= 1
		return
	if hit_reaction_frames > 0 or hit_reaction_airborne:
		if hit_reaction_frames > 0:
			hit_reaction_frames -= 1
		attack_frame = -1
		attack_area.set_deferred("monitoring", false)
		velocity.x = move_toward(velocity.x, 0.0, HITSTUN_KNOCKBACK * 5.0 * dt)
		velocity.y = minf(velocity.y + GRAVITY * dt, MAX_FALL_SPEED)
		move_and_slide()
		_update_hit_reaction_visual()
		if hit_reaction_frames <= 0 and is_on_floor():
			hit_reaction_airborne = false
			attack_cooldown_frame = 0
		return
	if death_frame >= 0:
		_update_death()
		return
	if attack_frame >= 0:
		_update_attack()
		return
	if attack_cooldown_frame > 0:
		attack_cooldown_frame -= 1

	if attack_cooldown_frame <= 0 and _player_in_front():
		_start_attack()
		return

	velocity.x = dir * SPEED
	velocity.y = minf(velocity.y + GRAVITY * dt, MAX_FALL_SPEED)
	move_and_slide()
	modulate.a = 1.0
	_update_normal_visual()

	if is_on_wall():
		dir = -dir
		velocity.x = 0.0

	# 崖の縁で転向する(少し先の地面をレイキャストで探る)。
	if _is_cliff_ahead():
		dir = -dir


func _update_normal_visual() -> void:
	var cycle_frame := Engine.get_physics_frames() % (NORMAL_ANIMATION_FRAMES * 2)
	normal_sprite.scale = Vector2(NORMAL_SCALE.x, NORMAL_SCALE.y * (0.88 if cycle_frame < NORMAL_ANIMATION_FRAMES else 1.0))
	normal_sprite.visible = true
	attack_sprite.visible = false
	panti_sprite.visible = false
	death_sprite.visible = false
	_apply_facing()


func _is_cliff_ahead() -> bool:
	# 進行方向の少し先から下向きにレイキャストし、地面がなければ崖と判定する。
	# mask はワールド(レイヤー1)のみに絞り、自身を exclude して形状・位置変更時の
	# 自己衝突や他レイヤーへの誤ヒットを防ぐ(体内から始まるレイの暗黙挙動に依存しない)。
	var from := global_position + Vector2(dir * CLIFF_PROBE_FORWARD, 0.0)
	var to := from + Vector2(0.0, CLIFF_PROBE_DEPTH)
	var query := PhysicsRayQueryParameters2D.create(from, to)
	query.collide_with_bodies = true
	query.collide_with_areas = false
	query.collision_mask = 1
	query.exclude = [self]
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _player_in_front() -> bool:
	for player in get_tree().get_nodes_in_group("player"):
		if not is_instance_valid(player) or not player.visible:
			continue
		var delta: Vector2 = player.global_position - global_position
		if delta.x * float(dir) >= 0.0 and absf(delta.x) <= DETECTION_DISTANCE and absf(delta.y) <= DETECTION_VERTICAL_DISTANCE:
			return true
	return false


func _start_attack() -> void:
	attack_frame = 0
	_attack_hit_targets.clear()
	velocity = Vector2.ZERO
	normal_sprite.visible = true
	attack_sprite.visible = true
	panti_sprite.visible = false
	death_sprite.visible = false
	attack_area.monitoring = false
	attack_sprite.scale = NORMAL_SCALE
	normal_sprite.scale = NORMAL_SCALE
	panti_sprite.scale = Vector2.ZERO
	_update_attack_direction()
	_apply_facing()


func _update_attack() -> void:
	velocity = Vector2.ZERO
	normal_sprite.visible = true
	var prepare_frames := attack_motion.prepare_frames if attack_motion != null else ATTACK_PREPARE_FRAMES
	var recovery_end_frame := attack_motion.recovery_end_frame if attack_motion != null else ATTACK_RECOVERY_END
	var active_start_frame := attack_motion.active_start_frame if attack_motion != null else ATTACK_ACTIVE_START
	var active_end_frame := attack_motion.active_end_frame if attack_motion != null else ATTACK_ACTIVE_END
	var grow_frames := attack_motion.grow_frames if attack_motion != null else ATTACK_GROW_FRAMES
	attack_sprite.visible = attack_frame < prepare_frames
	panti_sprite.visible = attack_frame >= prepare_frames and attack_frame <= recovery_end_frame
	death_sprite.visible = false
	attack_area.monitoring = attack_frame >= active_start_frame and attack_frame <= active_end_frame
	attack_sprite.scale = NORMAL_SCALE

	if panti_sprite.visible:
		var grow_frame := clampi(attack_frame - prepare_frames + 1, 1, grow_frames)
		var grow := float(grow_frame) / float(maxi(grow_frames, 1))
		panti_sprite.scale = PANTI_SCALE * grow
		_update_attack_direction()
		_apply_facing()
	if attack_area.monitoring:
		_resolve_attack_overlaps()

	attack_frame += 1
	if attack_frame > recovery_end_frame:
		attack_frame = -1
		attack_cooldown_frame = attack_motion.cooldown_frames if attack_motion != null else ATTACK_COOLDOWN_FRAMES
		attack_area.set_deferred("monitoring", false)
		panti_sprite.visible = false
		attack_sprite.visible = false
		_update_normal_visual()


func _update_attack_direction() -> void:
	# dirと同じ側を敵の正面として、パンチ画像と攻撃判定を同じ位置へ置く。
	var hitbox_position := attack_motion.hitbox_position if attack_motion != null else Vector2(92.0, 0.0)
	panti_sprite.position = Vector2(hitbox_position.x * float(dir), hitbox_position.y)
	attack_area.position = Vector2(hitbox_position.x * float(dir), hitbox_position.y)


func _resolve_attack_overlaps() -> void:
	var attack_shape_node := attack_area.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if attack_shape_node == null or attack_shape_node.shape == null:
		return
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = attack_shape_node.shape
	query.transform = attack_shape_node.global_transform
	query.collision_mask = attack_area.collision_mask
	query.collide_with_areas = true
	query.collide_with_bodies = false
	for result in get_world_2d().direct_space_state.intersect_shape(query, 16):
		_handle_attack_area(result.get("collider") as Area2D)
	for area in attack_area.get_overlapping_areas():
		_handle_attack_area(area)


func _handle_attack_area(area: Area2D) -> void:
	if area == null or not area.is_in_group("player_hurt"):
		return
	var target := area.get_parent()
	if target == null or target in _attack_hit_targets or not target.has_method("take_damage"):
		return
	_attack_hit_targets.append(target)
	var hit_stop := attack_motion.hit_stop_frames if attack_motion != null else 8
	target.take_damage(attack_motion.damage if attack_motion != null else ENEMY_ATTACK_AP, hit_stop, attack_motion.hit_reaction_frames if attack_motion != null else 12, self)
	apply_hit_stop(hit_stop)
	Sfx.play("hit")


func is_attack_active() -> bool:
	if attack_motion != null:
		return attack_motion.is_attack_frame(attack_frame)
	return attack_frame >= ATTACK_ACTIVE_START and attack_frame <= ATTACK_ACTIVE_END


func _update_hit_reaction_visual() -> void:
	modulate.a = HITSTUN_ALPHA
	normal_sprite.visible = true
	attack_sprite.visible = false
	panti_sprite.visible = false
	death_sprite.visible = false
	_apply_facing()


func _on_hurt_body_entered(body: Node2D) -> void:
	if dead or attack_frame >= 0 or not body.is_in_group("player"):
		return
	# 踏みつけ判定: プレイヤーの底面が敵の頭上付近にある場合だけ成立させる。
	# 寸法は実際の衝突形状から算出し、シーンデータとの乖離を防ぐ。
	var player_bottom := _shape_bottom_y(body, PLAYER_HALF_HEIGHT_FALLBACK)
	var enemy_top := _shape_top_y(self, ENEMY_HALF_HEIGHT_FALLBACK)
	if body.velocity.y > -50.0 and player_bottom < enemy_top + STOMP_TOLERANCE:
		_get_stomped(body)


func _shape_bottom_y(node: Node2D, fallback: float) -> float:
	# ノードの衝突形状の下端の Y 座標を返す。形状が取得できない場合は fallback を使う。
	var shape_node := node.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node != null and shape_node.shape != null:
		return node.global_position.y + shape_node.position.y + _shape_half_height(shape_node.shape, fallback)
	return node.global_position.y + fallback


func _shape_top_y(node: Node2D, fallback: float) -> float:
	# ノードの衝突形状の上端の Y 座標を返す。形状が取得できない場合は fallback を使う。
	var shape_node := node.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node != null and shape_node.shape != null:
		return node.global_position.y + shape_node.position.y - _shape_half_height(shape_node.shape, fallback)
	return node.global_position.y - fallback


func _shape_half_height(shape: Shape2D, fallback: float) -> float:
	# 形状の種類に応じた半高さを返す(中心配置の形状を前提にする)。
	if shape is CapsuleShape2D:
		return (shape as CapsuleShape2D).height * 0.5
	if shape is RectangleShape2D:
		return (shape as RectangleShape2D).size.y * 0.5
	return fallback


func _on_hurt_area_entered(area: Area2D) -> void:
	if dead or hit_reaction_frames > 0 or hit_reaction_airborne or not area.is_in_group("player_attack"):
		return
	var attacker := area.get_parent()
	if not attacker.is_in_group("player") or not attacker.has_method("consume_attack_hit"):
		return
	if not attacker.consume_attack_hit(self):
		return
	var attack_damage: int = attacker.attack_motion.damage if attacker.get("attack_motion") != null else attacker.ATTACK_AP
	receive_attack_damage(attack_damage, attacker)
	Sfx.play("hit")


func receive_attack_damage(ap: int, attacker: Node2D) -> void:
	if dead or hit_reaction_frames > 0 or hit_reaction_airborne:
		return
	var attacker_delta_x := attacker.global_position.x - global_position.x
	if not is_zero_approx(attacker_delta_x):
		dir = 1 if attacker_delta_x > 0.0 else -1
	else:
		dir = int(attacker.get("facing"))
	_apply_facing()
	var hit_stop: int = attacker.attack_motion.hit_stop_frames if attacker.get("attack_motion") != null else 8
	var hurt_frames: int = attacker.attack_motion.hit_reaction_frames if attacker.get("attack_motion") != null else 12
	apply_hit_stop(hit_stop)
	if attacker.has_method("apply_hit_stop"):
		attacker.apply_hit_stop(hit_stop)
	attack_frame = -1
	attack_cooldown_frame = attack_motion.cooldown_frames if attack_motion != null else ATTACK_COOLDOWN_FRAMES
	attack_area.set_deferred("monitoring", false)
	take_damage(ap)
	if dead:
		return
	var knockback_dir := signf(global_position.x - attacker.global_position.x)
	if is_zero_approx(knockback_dir):
		knockback_dir = -float(int(attacker.get("facing")))
	velocity.x = knockback_dir * HITSTUN_KNOCKBACK
	velocity.y = HITSTUN_LAUNCH
	hit_reaction_frames = maxi(hit_reaction_frames, hurt_frames)
	hit_reaction_airborne = true
	modulate.a = HITSTUN_ALPHA


func _get_stomped(body: Node2D) -> void:
	take_damage(STOMP_AP)
	if body.has_method("bounce"):
		body.bounce()
	if not dead:
		return
	velocity = Vector2.ZERO
	hurt.set_deferred("monitoring", false)
	attack_area.set_deferred("monitoring", false)
	Sfx.play("stomp")
	emit_signal("stomped")


func take_damage(ap: int) -> void:
	if dead:
		return
	hp = maxi(hp - maxi(ap, 0), 0)
	hp_changed.emit(hp, MAX_HP)
	if hp <= 0:
		_begin_death()


func apply_hit_stop(frames: int) -> void:
	hit_stop_frames = maxi(hit_stop_frames, frames)


func _begin_death() -> void:
	dead = true
	death_frame = 0
	attack_frame = -1
	attack_cooldown_frame = 0
	hit_reaction_airborne = false
	attack_area.set_deferred("monitoring", false)
	normal_sprite.visible = false
	attack_sprite.visible = false
	panti_sprite.visible = false
	death_sprite.visible = true
	death_sprite.modulate.a = 0.5
	velocity = Vector2.ZERO


func _update_death() -> void:
	velocity = Vector2.ZERO
	hurt.set_deferred("monitoring", false)
	attack_area.set_deferred("monitoring", false)
	normal_sprite.visible = false
	attack_sprite.visible = false
	panti_sprite.visible = false
	death_sprite.visible = true
	death_sprite.modulate.a = 0.5
	death_frame += 1
	if death_frame >= DEATH_FRAMES:
		hide()
		set_physics_process(false)


func _apply_facing() -> void:
	attack_sprite.flip_h = dir > 0
	# パンチ画像(panti.png)は元方向で親指が右寄り。右向きの敵は親指を左寄り(前方へ向いて握る)にしたいため、
	# 親指が右寄り=元方向の dir<0、親指が左寄り=反転の dir>0。 dir と同じ方向の flip_h を使う。
	panti_sprite.flip_h = dir > 0
	normal_sprite.flip_h = dir > 0
	death_sprite.flip_h = dir > 0


func set_hitbox_debug_enabled(value: bool) -> void:
	if _hitbox_debug_draw != null:
		_hitbox_debug_draw.set_enabled(value)


func _hp_bar_setup() -> void:
	hp_bar.max_value = MAX_HP
	hp_bar.value = hp
	hp_bar.show_percentage = false
	hp_bar.add_theme_stylebox_override("background", _make_bar_style(Color(0.12, 0.08, 0.08, 0.9)))
	hp_bar.add_theme_stylebox_override("fill", _make_bar_style(_hp_color()))


func _on_hp_changed(current_hp: int, _maximum_hp: int) -> void:
	hp_bar.value = current_hp
	hp_bar.add_theme_stylebox_override("fill", _make_bar_style(_hp_color()))


func _hp_color() -> Color:
	return Color(0.9, 0.16, 0.12).lerp(Color(0.2, 0.82, 0.25), float(hp) / float(MAX_HP))


func _make_bar_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = 3
	style.corner_radius_top_right = 3
	style.corner_radius_bottom_left = 3
	style.corner_radius_bottom_right = 3
	return style
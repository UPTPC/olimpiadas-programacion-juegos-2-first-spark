extends CharacterBody2D
class_name EsqueletoHierroBase

## Esqueleto de Hierro (Versión Base Geométrica — Piso 1: Estado Sólido)
## - Visual 100% procedural con nodos Polygon2D (humanoide gris metálico + escudo y espada rectangulares laterales).
## - Guerrero equilibrado: avanza en guardia reduciendo el daño frontal mientras no ataca y ejecuta una estocada rápida.
## - 100% compatible con K-Setsúna, Destello Negro, Reflejo del Vacío y Mirada del Prisma.

signal enemy_defeated(enemy: Node2D)

enum State {
	PATRULLA,
	GUARDIA_AVANCE,
	TELEGRAFIADO,
	ESTOCADA,
	RECUPERACION
}

const ORBE_SCENE_PATH: String = "res://scenes/orbe_curacion.tscn"
const BASE_KNOCKBACK_FORCE: float = 85.0
const NO_SOURCE_POS: Vector2 = Vector2(INF, INF)

@export var entity_rank: String = "Especial"
@export var max_health: float = 68.0
@export var attack_damage: float = 6.0
@export var patrol_speed: float = 55.0
@export var move_speed: float = 128.0
@export var thrust_speed: float = 395.0
@export var detection_range: float = 330.0
@export var attack_range: float = 82.0
@export var guard_damage_multiplier: float = 0.35
@export var telegraph_duration: float = 0.38
@export var thrust_duration: float = 0.18
@export var recover_duration: float = 0.56

var current_health: float = 68.0
var elevation_level: int = 0
var current_state: State = State.PATRULLA
var state_timer: float = 0.0
var attack_cooldown_timer: float = 0.0
var hit_flash_timer: float = 0.0
var guard_flash_timer: float = 0.0
var has_hit_on_thrust: bool = false
var damage_inflicted_to_player: float = 0.0

var spawn_origin: Vector2 = Vector2.ZERO
var patrol_target: Vector2 = Vector2.ZERO
var patrol_wait_timer: float = 0.0
var facing_direction: Vector2 = Vector2.DOWN
var facing_dir: Vector2 = Vector2.DOWN
var thrust_dir: Vector2 = Vector2.DOWN
var knockback_velocity: Vector2 = Vector2.ZERO

var feedback_text: String = ""
var feedback_color: Color = Color.WHITE
var feedback_timer: float = 0.0

@onready var body_visual: Node2D = $BodyVisual
@onready var weapon_rig: Node2D = $WeaponRig
@onready var iron_shield: Polygon2D = $WeaponRig/IronShield
@onready var shield_rim: Polygon2D = $WeaponRig/IronShield/ShieldRim
@onready var iron_sword: Polygon2D = $WeaponRig/IronSword
@onready var thrust_telegraph: Polygon2D = $WeaponRig/ThrustTelegraph
@onready var thrust_hitbox: Area2D = $WeaponRig/ThrustHitbox


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("iron_skeletons")
	add_to_group("rank_especial")
	current_health = max_health
	spawn_origin = global_position
	if thrust_telegraph != null:
		thrust_telegraph.visible = false
	_pick_new_patrol_point()


func _physics_process(delta: float) -> void:
	if current_health <= 0.0:
		return

	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
	if guard_flash_timer > 0.0:
		guard_flash_timer = maxf(0.0, guard_flash_timer - delta)
	if feedback_timer > 0.0:
		feedback_timer = maxf(0.0, feedback_timer - delta)
	if attack_cooldown_timer > 0.0:
		attack_cooldown_timer = maxf(0.0, attack_cooldown_timer - delta)

	var target_player: Node2D = _find_active_player()

	match current_state:
		State.PATRULLA:
			_process_patrol(delta, target_player)
		State.GUARDIA_AVANCE:
			_process_guard_advance(delta, target_player)
		State.TELEGRAFIADO:
			_process_telegraph(delta)
		State.ESTOCADA:
			_process_thrust(delta, target_player)
		State.RECUPERACION:
			_process_recovery(delta)

	if knockback_velocity.length_squared() > 1.0:
		velocity += knockback_velocity
		knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, 920.0 * delta)

	move_and_slide()
	_update_visual_pose()
	queue_redraw()


func _find_active_player() -> Node2D:
	var p_node: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if p_node == null or not is_instance_valid(p_node):
		return null
	if p_node.get("is_dead") == true:
		return null
	var p_elev = p_node.get("current_elevation")
	if p_elev != null and int(p_elev) != elevation_level:
		return null
	return p_node


func is_guard_active() -> bool:
	return current_state == State.PATRULLA or current_state == State.GUARDIA_AVANCE


func _set_facing(dir: Vector2) -> void:
	if dir.length_squared() > 0.001:
		facing_direction = dir.normalized()
		facing_dir = facing_direction
		if weapon_rig != null:
			weapon_rig.rotation = facing_direction.angle()


func _pick_new_patrol_point() -> void:
	var ang: float = randf() * TAU
	var rad: float = randf_range(40.0, 105.0)
	patrol_target = spawn_origin + Vector2.from_angle(ang) * rad
	patrol_wait_timer = randf_range(0.6, 1.3)


func _process_patrol(delta: float, target_player: Node2D) -> void:
	if target_player != null and global_position.distance_to(target_player.global_position) <= detection_range:
		current_state = State.GUARDIA_AVANCE
		return

	var to_pt: Vector2 = patrol_target - global_position
	if to_pt.length() <= 10.0:
		velocity = velocity.move_toward(Vector2.ZERO, 550.0 * delta)
		patrol_wait_timer -= delta
		if patrol_wait_timer <= 0.0:
			_pick_new_patrol_point()
	else:
		var dir: Vector2 = to_pt.normalized()
		_set_facing(dir)
		velocity = velocity.move_toward(dir * patrol_speed, 480.0 * delta)


func _process_guard_advance(delta: float, target_player: Node2D) -> void:
	if target_player == null:
		current_state = State.PATRULLA
		return

	var to_player: Vector2 = target_player.global_position - global_position
	var dist: float = to_player.length()
	if dist > detection_range * 1.45:
		current_state = State.PATRULLA
		return

	if dist > 1.0:
		_set_facing(to_player)

	if dist <= attack_range and attack_cooldown_timer <= 0.0:
		_begin_thrust_telegraph(to_player)
		return

	var dir: Vector2 = to_player.normalized() if dist > 1.0 else facing_direction
	velocity = velocity.move_toward(dir * move_speed, 620.0 * delta)


func _begin_thrust_telegraph(to_player: Vector2) -> void:
	current_state = State.TELEGRAFIADO
	state_timer = telegraph_duration
	has_hit_on_thrust = false
	thrust_dir = to_player.normalized() if to_player.length_squared() > 0.01 else facing_direction
	_set_facing(thrust_dir)
	velocity = Vector2.ZERO
	if thrust_telegraph != null:
		thrust_telegraph.visible = true


func _process_telegraph(delta: float) -> void:
	state_timer -= delta
	velocity = velocity.move_toward(Vector2.ZERO, 960.0 * delta)

	var prog: float = clampf(1.0 - (state_timer / maxf(0.05, telegraph_duration)), 0.0, 1.0)
	if thrust_telegraph != null:
		thrust_telegraph.visible = true
		thrust_telegraph.color = Color(1.0, lerpf(0.75, 0.22, prog), 0.24, lerpf(0.24, 0.66, prog))

	if state_timer <= 0.0:
		if thrust_telegraph != null:
			thrust_telegraph.visible = false
		current_state = State.ESTOCADA
		state_timer = thrust_duration
		has_hit_on_thrust = false
		if thrust_hitbox != null:
			thrust_hitbox.monitoring = true


func _process_thrust(delta: float, target_player: Node2D) -> void:
	state_timer -= delta
	velocity = thrust_dir * thrust_speed

	if not has_hit_on_thrust:
		_check_thrust_hit(target_player)

	if state_timer <= 0.0:
		if thrust_hitbox != null:
			thrust_hitbox.monitoring = false
		current_state = State.RECUPERACION
		state_timer = recover_duration
		attack_cooldown_timer = 0.72


func _check_thrust_hit(target_player: Node2D) -> void:
	var hit_target: Node2D = null
	if thrust_hitbox != null and thrust_hitbox.monitoring:
		for body in thrust_hitbox.get_overlapping_bodies():
			if body is Node2D and body.is_in_group("player"):
				hit_target = body as Node2D
				break

	if hit_target == null and target_player != null:
		var tip_pos: Vector2 = global_position + thrust_dir * 38.0
		if target_player.global_position.distance_to(tip_pos) <= 32.0:
			hit_target = target_player

	if hit_target != null and hit_target.has_method("take_damage"):
		has_hit_on_thrust = true
		var inflicted: float = float(hit_target.call("take_damage", attack_damage, global_position))
		if inflicted > 0.0:
			damage_inflicted_to_player += inflicted


func _process_recovery(delta: float) -> void:
	state_timer -= delta
	velocity = velocity.move_toward(Vector2.ZERO, 920.0 * delta)
	if state_timer <= 0.0:
		current_state = State.GUARDIA_AVANCE


func _is_frontal_hit(source_pos: Vector2) -> bool:
	if not source_pos.is_finite():
		return false
	var diff: Vector2 = source_pos - global_position
	if diff.length_squared() < 0.0001:
		return false
	return diff.normalized().dot(facing_direction.normalized()) >= 0.15


func apply_repulsion(source_pos: Vector2, force_mult: float = 1.5) -> void:
	var push_dir: Vector2 = (global_position - source_pos).normalized()
	if push_dir.length_squared() < 0.01:
		push_dir = -facing_direction
	var mult: float = 0.55 if is_guard_active() else 1.0
	knockback_velocity = push_dir * (BASE_KNOCKBACK_FORCE * force_mult * mult)


func apply_true_percent_damage(hp_percent: float, source_pos: Vector2 = NO_SOURCE_POS) -> void:
	if current_health <= 0.0:
		return
	var dmg: float = max_health * clampf(hp_percent, 0.05, 1.0)
	current_health = maxf(0.0, current_health - dmg)
	hit_flash_timer = 0.15
	if source_pos.is_finite():
		var push_dir: Vector2 = (global_position - source_pos).normalized()
		knockback_velocity = push_dir * BASE_KNOCKBACK_FORCE
	if current_health <= 0.001:
		_handle_death()


func take_damage(amount: float, source_pos: Vector2 = NO_SOURCE_POS, bypass_guard: bool = false, knockback_mult: float = 1.0) -> void:
	if current_health <= 0.0:
		return

	var guarded_front: bool = (not bypass_guard) and (knockback_mult > 0.0) and is_guard_active() and _is_frontal_hit(source_pos)
	var final_damage: float = amount
	var kb_scale: float = knockback_mult

	if guarded_front:
		final_damage = amount * guard_damage_multiplier
		kb_scale *= 0.35
		guard_flash_timer = 0.20
		feedback_text = "¡GUARDIA!"
		feedback_color = Color(0.55, 0.86, 1.0, 0.96)
		feedback_timer = 0.48
	else:
		hit_flash_timer = 0.14
		if current_state == State.RECUPERACION:
			feedback_text = "¡EXPUESTO!"
			feedback_color = Color(1.0, 0.45, 0.35, 0.96)
			feedback_timer = 0.45

	current_health = maxf(0.0, current_health - final_damage)

	if source_pos.is_finite() and kb_scale > 0.0:
		var push_dir: Vector2 = (global_position - source_pos).normalized()
		if push_dir.length_squared() < 0.01:
			push_dir = -facing_direction
		knockback_velocity = push_dir * (BASE_KNOCKBACK_FORCE * kb_scale)

	if current_health <= 0.001:
		_handle_death()


func _handle_death() -> void:
	current_health = 0.0
	if thrust_telegraph != null:
		thrust_telegraph.visible = false
	if thrust_hitbox != null:
		thrust_hitbox.set_deferred("monitoring", false)

	var p_node: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if p_node != null and p_node.has_method("gain_mananita"):
		p_node.call("gain_mananita", 8.5)

	if damage_inflicted_to_player > 0.001 and get_parent() != null and ResourceLoader.exists(ORBE_SCENE_PATH):
		var orb_scene: PackedScene = load(ORBE_SCENE_PATH) as PackedScene
		if orb_scene != null:
			var orb: Node2D = orb_scene.instantiate() as Node2D
			if orb != null:
				orb.global_position = global_position
				if orb.has_method("setup_from_enemy_damage"):
					orb.call("setup_from_enemy_damage", damage_inflicted_to_player)
				get_parent().call_deferred("add_child", orb)

	enemy_defeated.emit(self)
	queue_free()


func _update_visual_pose() -> void:
	if body_visual != null:
		if hit_flash_timer > 0.0:
			body_visual.modulate = Color(1.85, 1.5, 1.5, 1.0)
		elif current_state == State.TELEGRAFIADO:
			body_visual.modulate = Color(1.25, 0.85, 0.72, 1.0)
		elif current_state == State.RECUPERACION:
			body_visual.modulate = Color(0.82, 0.84, 0.90, 1.0)
		else:
			body_visual.modulate = Color.WHITE

	if iron_shield != null and iron_sword != null:
		if is_guard_active():
			# Escudo al frente cubriendo el torso; espada retraída al costado
			iron_shield.position = Vector2(15.0, 5.0)
			iron_sword.position = Vector2(4.0, -10.0)
			if shield_rim != null:
				shield_rim.color = Color(0.55, 0.92, 1.0, 1.0) if guard_flash_timer > 0.0 else Color(0.32, 0.74, 0.96, 0.85)
		elif current_state == State.TELEGRAFIADO:
			# Abre la guardia y retrae la espada para preparar la estocada
			iron_shield.position = Vector2(6.0, 14.0)
			iron_sword.position = Vector2(-8.0, -4.0)
			if shield_rim != null:
				shield_rim.color = Color(0.42, 0.46, 0.54, 0.65)
		elif current_state == State.ESTOCADA:
			# Estocada extendida hacia delante
			iron_shield.position = Vector2(4.0, 15.0)
			iron_sword.position = Vector2(20.0, -2.0)
		else:
			# Recuperación: guardia abierta temporalmente
			iron_shield.position = Vector2(5.0, 15.0)
			iron_sword.position = Vector2(12.0, 2.0)
			if shield_rim != null:
				shield_rim.color = Color(0.42, 0.46, 0.54, 0.55)


func _draw() -> void:
	# Arco indicador de guardia frontal activa
	if is_guard_active():
		var f_ang: float = facing_direction.angle()
		var arc_col: Color = Color(0.48, 0.92, 1.0, 0.85) if guard_flash_timer > 0.0 else Color(0.35, 0.76, 0.96, 0.34)
		draw_arc(Vector2(0.0, -18.0), 23.0, f_ang - 0.85, f_ang + 0.85, 14, arc_col, 2.2)

	# Barra de vida flotante
	var bar_w: float = 36.0
	var bar_h: float = 4.0
	var bar_pos: Vector2 = Vector2(-bar_w * 0.5, -62.0)
	var ratio: float = clampf(current_health / maxf(1.0, max_health), 0.0, 1.0)
	var fill_col: Color = Color(0.42, 0.82, 0.98, 1.0) if is_guard_active() else Color(0.92, 0.28, 0.42, 1.0)
	draw_rect(Rect2(bar_pos - Vector2(1.0, 1.0), Vector2(bar_w + 2.0, bar_h + 2.0)), Color(0.05, 0.05, 0.08, 0.88))
	draw_rect(Rect2(bar_pos, Vector2(bar_w * ratio, bar_h)), fill_col)

	if feedback_timer > 0.0 and not feedback_text.is_empty():
		var font: Font = ThemeDB.fallback_font
		if font != null:
			draw_string(font, Vector2(-46.0, -69.0), feedback_text, HORIZONTAL_ALIGNMENT_CENTER, 92.0, 10, feedback_color)

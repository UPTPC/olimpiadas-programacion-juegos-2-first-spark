extends CharacterBody2D
class_name GolemSolidoBase

## Gólem Sólido (Versión Base Geométrica — Piso 1: Estado Sólido)
## - Visual 100% procedural con nodos Polygon2D (gris basalto oscuro + grietas y núcleo ámbar).
## - Tanque lento de cuerpo a cuerpo con alta vida, resistencia al knockback y golpe pesado frontal con telegrafiado.
## - 100% compatible con K-Setsúna, Destello Negro, Reflejo del Vacío y Mirada del Prisma.

signal enemy_defeated(enemy: Node2D)

enum State {
	PATRULLA,
	PERSECUCION,
	TELEGRAFIADO,
	GOLPE_PESADO,
	RECUPERACION
}

const ORBE_SCENE_PATH: String = "res://scenes/orbe_curacion.tscn"
const LLAVE_SCENE_PATH: String = "res://scenes/llave_sala.tscn"
const BASE_KNOCKBACK_FORCE: float = 85.0
const NO_SOURCE_POS: Vector2 = Vector2(INF, INF)

@export var entity_rank: String = "Especial"
@export var max_health: float = 95.0
@export var attack_damage: float = 8.0
@export var patrol_speed: float = 42.0
@export var move_speed: float = 86.0
@export var detection_range: float = 360.0
@export var attack_trigger_range: float = 76.0
@export var slam_radius: float = 72.0
@export var slam_forward_offset: float = 46.0
@export var telegraph_duration: float = 0.68
@export var attack_duration: float = 0.20
@export var recover_duration: float = 0.65
@export var knockback_resistance: float = 0.72
@export var drops_room_key: bool = false

var current_health: float = 95.0
var elevation_level: int = 0
var current_state: State = State.PATRULLA
var state_timer: float = 0.0
var attack_cooldown_timer: float = 0.0
var hit_flash_timer: float = 0.0
var slam_flash_timer: float = 0.0
var has_dealt_slam_damage: bool = false
var damage_inflicted_to_player: float = 0.0

var spawn_origin: Vector2 = Vector2.ZERO
var patrol_target: Vector2 = Vector2.ZERO
var patrol_wait_timer: float = 0.0
var facing_direction: Vector2 = Vector2.DOWN
var facing_dir: Vector2 = Vector2.DOWN
var locked_slam_dir: Vector2 = Vector2.DOWN
var knockback_velocity: Vector2 = Vector2.ZERO

var feedback_text: String = ""
var feedback_color: Color = Color.WHITE
var feedback_timer: float = 0.0

@onready var body_visual: Node2D = $BodyVisual
@onready var basalt_body: Polygon2D = $BodyVisual/BasaltBody
@onready var amber_cracks: Polygon2D = $BodyVisual/AmberCracks
@onready var amber_core: Polygon2D = $BodyVisual/AmberCore
@onready var visor_poly: Polygon2D = $BodyVisual/Visor
@onready var attack_pivot: Node2D = $AttackPivot
@onready var telegraph_poly: Polygon2D = $AttackPivot/TelegraphZone
@onready var attack_hitbox: Area2D = $AttackPivot/AttackHitbox


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("elite_enemies")
	add_to_group("rank_especial")
	current_health = max_health
	spawn_origin = global_position
	if telegraph_poly != null:
		telegraph_poly.visible = false
	_pick_new_patrol_point()


func _physics_process(delta: float) -> void:
	if current_health <= 0.0:
		return

	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
	if slam_flash_timer > 0.0:
		slam_flash_timer = maxf(0.0, slam_flash_timer - delta)
		queue_redraw()
	if feedback_timer > 0.0:
		feedback_timer = maxf(0.0, feedback_timer - delta)
		queue_redraw()
	if attack_cooldown_timer > 0.0:
		attack_cooldown_timer = maxf(0.0, attack_cooldown_timer - delta)

	var target_player: Node2D = _find_active_player()

	match current_state:
		State.PATRULLA:
			_process_patrol(delta, target_player)
		State.PERSECUCION:
			_process_chase(delta, target_player)
		State.TELEGRAFIADO:
			_process_telegraph(delta)
		State.GOLPE_PESADO:
			_process_heavy_slam(delta, target_player)
		State.RECUPERACION:
			_process_recovery(delta)

	if knockback_velocity.length_squared() > 1.0:
		velocity += knockback_velocity
		knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, 820.0 * delta)

	move_and_slide()
	_update_visual_feedback()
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


func _set_facing(dir: Vector2) -> void:
	if dir.length_squared() > 0.001:
		facing_direction = dir.normalized()
		facing_dir = facing_direction
		if attack_pivot != null:
			attack_pivot.rotation = facing_direction.angle()


func _pick_new_patrol_point() -> void:
	var ang: float = randf() * TAU
	var rad: float = randf_range(36.0, 96.0)
	patrol_target = spawn_origin + Vector2.from_angle(ang) * rad
	patrol_wait_timer = randf_range(0.7, 1.5)


func _process_patrol(delta: float, target_player: Node2D) -> void:
	if target_player != null and global_position.distance_to(target_player.global_position) <= detection_range:
		current_state = State.PERSECUCION
		return

	var to_pt: Vector2 = patrol_target - global_position
	if to_pt.length() <= 10.0:
		velocity = velocity.move_toward(Vector2.ZERO, 480.0 * delta)
		patrol_wait_timer -= delta
		if patrol_wait_timer <= 0.0:
			_pick_new_patrol_point()
	else:
		var move_dir: Vector2 = to_pt.normalized()
		_set_facing(move_dir)
		velocity = velocity.move_toward(move_dir * patrol_speed, 420.0 * delta)


func _process_chase(delta: float, target_player: Node2D) -> void:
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

	if dist <= attack_trigger_range and attack_cooldown_timer <= 0.0:
		_begin_telegraph(to_player)
		return

	var dir: Vector2 = to_player.normalized() if dist > 1.0 else facing_direction
	velocity = velocity.move_toward(dir * move_speed, 520.0 * delta)


func _begin_telegraph(to_player: Vector2) -> void:
	current_state = State.TELEGRAFIADO
	state_timer = telegraph_duration
	has_dealt_slam_damage = false
	locked_slam_dir = to_player.normalized() if to_player.length_squared() > 0.01 else facing_direction
	_set_facing(locked_slam_dir)
	velocity = Vector2.ZERO
	if telegraph_poly != null:
		telegraph_poly.visible = true
		telegraph_poly.scale = Vector2(0.35, 0.35)


func _process_telegraph(delta: float) -> void:
	state_timer -= delta
	velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)

	var progress: float = clampf(1.0 - (state_timer / maxf(0.05, telegraph_duration)), 0.0, 1.0)
	if body_visual != null:
		var shake_x: float = sin(progress * 42.0) * 2.4 * progress
		body_visual.position = Vector2(shake_x, -4.0 * progress)
	if telegraph_poly != null:
		telegraph_poly.visible = true
		var s: float = lerpf(0.38, 1.0, progress)
		telegraph_poly.scale = Vector2(s, s)
		telegraph_poly.color = Color(1.0, lerpf(0.68, 0.22, progress), 0.14, lerpf(0.22, 0.54, progress))

	if state_timer <= 0.0:
		if body_visual != null:
			body_visual.position = Vector2.ZERO
		if telegraph_poly != null:
			telegraph_poly.visible = false
		current_state = State.GOLPE_PESADO
		state_timer = attack_duration
		has_dealt_slam_damage = false
		if attack_hitbox != null:
			attack_hitbox.monitoring = true


func _process_heavy_slam(delta: float, target_player: Node2D) -> void:
	state_timer -= delta
	velocity = velocity.move_toward(locked_slam_dir * 38.0, 700.0 * delta)

	if not has_dealt_slam_damage:
		has_dealt_slam_damage = true
		slam_flash_timer = 0.24
		_execute_frontal_slam_hit(target_player)

	if state_timer <= 0.0:
		if attack_hitbox != null:
			attack_hitbox.monitoring = false
		current_state = State.RECUPERACION
		state_timer = recover_duration
		attack_cooldown_timer = 0.85


func _execute_frontal_slam_hit(target_player: Node2D) -> void:
	var slam_center: Vector2 = global_position + locked_slam_dir * slam_forward_offset
	var hit_player: Node2D = null

	if attack_hitbox != null and attack_hitbox.monitoring:
		for body in attack_hitbox.get_overlapping_bodies():
			if body is Node2D and body.is_in_group("player"):
				hit_player = body as Node2D
				break

	if hit_player == null and target_player != null:
		if target_player.global_position.distance_to(slam_center) <= slam_radius:
			hit_player = target_player

	if hit_player != null and hit_player.has_method("take_damage"):
		var inflicted: float = float(hit_player.call("take_damage", attack_damage, slam_center))
		if inflicted > 0.0:
			damage_inflicted_to_player += inflicted


func _process_recovery(delta: float) -> void:
	state_timer -= delta
	velocity = velocity.move_toward(Vector2.ZERO, 760.0 * delta)
	if state_timer <= 0.0:
		current_state = State.PERSECUCION


func apply_repulsion(source_pos: Vector2, force_mult: float = 1.5) -> void:
	var push_dir: Vector2 = (global_position - source_pos).normalized()
	if push_dir.length_squared() < 0.01:
		push_dir = -facing_direction
	var resist_factor: float = clampf(1.0 - knockback_resistance, 0.15, 1.0)
	knockback_velocity = push_dir * (BASE_KNOCKBACK_FORCE * force_mult * resist_factor)


func apply_true_percent_damage(hp_percent: float, source_pos: Vector2 = NO_SOURCE_POS) -> void:
	if current_health <= 0.0:
		return
	var dmg: float = max_health * clampf(hp_percent, 0.05, 1.0)
	take_damage(dmg, source_pos, true, 0.6)


func take_damage(amount: float, source_pos: Vector2 = NO_SOURCE_POS, hit_weak_point: bool = false, knockback_mult: float = 1.0) -> void:
	if current_health <= 0.0:
		return

	var final_damage: float = amount * (1.25 if hit_weak_point else 1.0)
	current_health = maxf(0.0, current_health - final_damage)
	hit_flash_timer = 0.14

	if hit_weak_point:
		feedback_text = "¡CRÍTICO!"
		feedback_color = Color(1.0, 0.78, 0.24, 0.96)
		feedback_timer = 0.50

	if source_pos.is_finite() and knockback_mult > 0.0:
		var push_dir: Vector2 = (global_position - source_pos).normalized()
		if push_dir.length_squared() < 0.01:
			push_dir = -facing_direction
		var resist_factor: float = clampf(1.0 - knockback_resistance, 0.15, 1.0)
		knockback_velocity = push_dir * (BASE_KNOCKBACK_FORCE * knockback_mult * resist_factor)

	if current_health <= 0.001:
		_handle_death()


func _handle_death() -> void:
	current_health = 0.0
	if telegraph_poly != null:
		telegraph_poly.visible = false
	if attack_hitbox != null:
		attack_hitbox.set_deferred("monitoring", false)

	var p_node: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if p_node != null and p_node.has_method("gain_mananita"):
		p_node.call("gain_mananita", 10.0)

	_spawn_drops()
	enemy_defeated.emit(self)
	queue_free()


func _spawn_drops() -> void:
	if get_parent() == null:
		return

	if damage_inflicted_to_player > 0.001 and ResourceLoader.exists(ORBE_SCENE_PATH):
		var orb_scene: PackedScene = load(ORBE_SCENE_PATH) as PackedScene
		if orb_scene != null:
			var orb: Node2D = orb_scene.instantiate() as Node2D
			if orb != null:
				orb.global_position = global_position
				if orb.has_method("setup_from_enemy_damage"):
					orb.call("setup_from_enemy_damage", damage_inflicted_to_player)
				get_parent().call_deferred("add_child", orb)

	if drops_room_key and ResourceLoader.exists(LLAVE_SCENE_PATH):
		var key_scene: PackedScene = load(LLAVE_SCENE_PATH) as PackedScene
		if key_scene != null:
			var key_inst: Node2D = key_scene.instantiate() as Node2D
			if key_inst != null:
				key_inst.global_position = global_position + Vector2(0.0, -8.0)
				get_parent().call_deferred("add_child", key_inst)


func _update_visual_feedback() -> void:
	if body_visual == null:
		return

	if hit_flash_timer > 0.0:
		body_visual.modulate = Color(1.85, 1.55, 1.25, 1.0)
	elif current_state == State.TELEGRAFIADO:
		var prog: float = clampf(1.0 - (state_timer / maxf(0.05, telegraph_duration)), 0.0, 1.0)
		body_visual.modulate = Color(1.0 + 0.45 * prog, 0.92 - 0.25 * prog, 0.72 - 0.30 * prog, 1.0)
		if amber_core != null:
			amber_core.color = Color(1.0, 0.35 + 0.45 * (1.0 - prog), 0.12, 1.0)
		if amber_cracks != null:
			amber_cracks.color = Color(1.0, 0.48, 0.12, 1.0)
	elif current_state == State.RECUPERACION:
		body_visual.modulate = Color(0.84, 0.86, 0.92, 1.0)
	else:
		body_visual.modulate = Color.WHITE
		if amber_core != null:
			amber_core.color = Color(1.0, 0.72, 0.18, 1.0)
		if amber_cracks != null:
			amber_cracks.color = Color(0.94, 0.58, 0.14, 0.92)

	if visor_poly != null:
		visor_poly.position = Vector2(facing_direction.x * 5.0, -52.0 + facing_direction.y * 2.5)


func _draw() -> void:
	if slam_flash_timer > 0.0:
		var alpha_s: float = clampf(slam_flash_timer / 0.24, 0.0, 1.0)
		var local_center: Vector2 = locked_slam_dir * slam_forward_offset
		draw_circle(local_center, slam_radius * (1.05 - 0.20 * alpha_s), Color(1.0, 0.52, 0.16, 0.30 * alpha_s))
		draw_arc(local_center, slam_radius, 0.0, TAU, 28, Color(1.0, 0.76, 0.24, 0.88 * alpha_s), 3.0)

	# Barra de vida flotante
	var bar_w: float = 44.0
	var bar_h: float = 5.0
	var bar_pos: Vector2 = Vector2(-bar_w * 0.5, -78.0)
	var ratio: float = clampf(current_health / maxf(1.0, max_health), 0.0, 1.0)
	draw_rect(Rect2(bar_pos - Vector2(1.0, 1.0), Vector2(bar_w + 2.0, bar_h + 2.0)), Color(0.05, 0.05, 0.08, 0.88))
	draw_rect(Rect2(bar_pos, Vector2(bar_w * ratio, bar_h)), Color(0.95, 0.62, 0.18, 1.0))

	if feedback_timer > 0.0 and not feedback_text.is_empty():
		var font: Font = ThemeDB.fallback_font
		if font != null:
			draw_string(font, Vector2(-46.0, -86.0), feedback_text, HORIZONTAL_ALIGNMENT_CENTER, 92.0, 11, feedback_color)

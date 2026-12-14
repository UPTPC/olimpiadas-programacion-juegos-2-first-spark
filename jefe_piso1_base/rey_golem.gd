extends CharacterBody2D
class_name ReyGolemBase

## Jefe del Piso 1: Rey Gólem (Versión Base Geométrica — Estado Sólido)
## - Escala imponente (~2.2x respecto al Gólem Sólido) construida 100% con nodos Polygon2D.
## - Basalto oscuro (#2B2B30) con bordes gruesos, hombreras macizas (#4A4A52), grietas internas (#FF8C00),
##   corona mineral de 5 picos (#FFB703) y dos puños independientes que se adelantan/agrandan al telegrafiar.
## - Fase 2 (< 50% HP): grietas en rojo/naranja intenso, +25% velocidad de ataque y zona temporal de escombros/temblor.

signal boss_defeated(boss: Node2D)
signal enemy_defeated(enemy: Node2D)

enum State {
	MARCHA_PESADA,
	TELEGRAFO_SISMICO,
	IMPACTO_SISMICO,
	TELEGRAFO_ROCAS,
	DISPARO_ROCAS,
	RECUPERACION
}

const ORBE_SCENE_PATH: String = "res://scenes/orbe_curacion.tscn"
const BASE_KNOCKBACK_FORCE: float = 85.0
const NO_SOURCE_POS: Vector2 = Vector2(INF, INF)

const COLOR_CRACK_PHASE1: Color = Color("#FF8C00")
const COLOR_CRACK_PHASE2: Color = Color("#FF3300")
const COLOR_CROWN_GOLD: Color = Color("#FFB703")
const PHASE2_SPEED_MULT: float = 1.25

@export var entity_rank: String = "Épico"
@export_range(350.0, 400.0, 5.0) var max_health: float = 380.0
@export var move_speed: float = 76.0
@export var seismic_damage: float = 10.0
@export var seismic_radius: float = 168.0
@export var seismic_push_force: float = 340.0
@export var seismic_telegraph_base: float = 0.80
@export var rock_projectile_damage: float = 7.0
@export var rock_projectile_speed: float = 390.0
@export var rock_fan_angle_deg: float = 22.0
@export var rock_telegraph_base: float = 0.62
@export var action_cooldown_base: float = 1.15
@export var melee_trigger_range: float = 158.0
@export var detection_range: float = 640.0

var current_health: float = 380.0
var arena_center: Vector2 = Vector2.ZERO
var elevation_level: int = 0
var is_phase_2: bool = false

var current_state: State = State.MARCHA_PESADA
var state_timer: float = 0.0
var action_cd_timer: float = 0.75
var pulse_clock: float = 0.0
var hit_flash_timer: float = 0.0
var shockwave_flash_timer: float = 0.0
var phase2_banner_timer: float = 0.0
var consecutive_melee_count: int = 0
var has_executed_attack_step: bool = false
var damage_inflicted_to_player: float = 0.0

var facing_direction: Vector2 = Vector2.DOWN
var facing_dir: Vector2 = Vector2.DOWN
var locked_attack_dir: Vector2 = Vector2.DOWN
var last_seismic_center: Vector2 = Vector2.ZERO
var heavy_push_velocity: Vector2 = Vector2.ZERO

var left_fist_rest_pos: Vector2 = Vector2(-74.0, -52.0)
var right_fist_rest_pos: Vector2 = Vector2(74.0, -52.0)

var feedback_text: String = ""
var feedback_color: Color = Color.WHITE
var feedback_timer: float = 0.0

@onready var body_visual: Node2D = $BodyVisual
@onready var cracks_left: Polygon2D = $BodyVisual/CracksLeft
@onready var cracks_right: Polygon2D = $BodyVisual/CracksRight
@onready var core_diamond: Polygon2D = $BodyVisual/AmberCore
@onready var visor_poly: Polygon2D = $BodyVisual/RoyalVisor
@onready var crown_peaks: Polygon2D = $BodyVisual/MineralCrownPeaks
@onready var left_fist_rig: Node2D = $BodyVisual/LeftFistRig
@onready var right_fist_rig: Node2D = $BodyVisual/RightFistRig
@onready var left_fist_vein: Polygon2D = $BodyVisual/LeftFistRig/LeftFistVein
@onready var right_fist_vein: Polygon2D = $BodyVisual/RightFistRig/RightFistVein
@onready var ground_warning_ring: Polygon2D = $GroundTelegraph/SeismicWarningFill


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("boss")
	add_to_group("rank_epico")
	current_health = max_health
	if arena_center == Vector2.ZERO:
		arena_center = global_position
	if left_fist_rig != null:
		left_fist_rest_pos = left_fist_rig.position
	if right_fist_rig != null:
		right_fist_rest_pos = right_fist_rig.position
	if ground_warning_ring != null:
		ground_warning_ring.visible = false


func _get_attack_speed_mult() -> float:
	return PHASE2_SPEED_MULT if is_phase_2 else 1.0


func _physics_process(delta: float) -> void:
	if current_health <= 0.0:
		return

	pulse_clock += delta * (7.5 if is_phase_2 else 3.8)
	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
	if shockwave_flash_timer > 0.0:
		shockwave_flash_timer = maxf(0.0, shockwave_flash_timer - delta)
	if phase2_banner_timer > 0.0:
		phase2_banner_timer = maxf(0.0, phase2_banner_timer - delta)
	if feedback_timer > 0.0:
		feedback_timer = maxf(0.0, feedback_timer - delta)
	if action_cd_timer > 0.0:
		action_cd_timer = maxf(0.0, action_cd_timer - delta)

	var target_player: Node2D = _find_active_player()

	match current_state:
		State.MARCHA_PESADA:
			_process_heavy_march(delta, target_player)
		State.TELEGRAFO_SISMICO:
			_process_seismic_telegraph(delta)
		State.IMPACTO_SISMICO:
			_process_seismic_impact(delta, target_player)
		State.TELEGRAFO_ROCAS:
			_process_rock_telegraph(delta, target_player)
		State.DISPARO_ROCAS:
			_process_rock_barrage(delta)
		State.RECUPERACION:
			_process_recovery(delta)

	if heavy_push_velocity.length_squared() > 1.0:
		velocity += heavy_push_velocity
		heavy_push_velocity = heavy_push_velocity.move_toward(Vector2.ZERO, 1100.0 * delta)

	move_and_slide()
	_update_visual_state(delta)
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


func _process_heavy_march(delta: float, target_player: Node2D) -> void:
	if target_player == null:
		velocity = velocity.move_toward(Vector2.ZERO, 500.0 * delta)
		return

	var to_player: Vector2 = target_player.global_position - global_position
	var dist: float = to_player.length()
	if dist > detection_range:
		velocity = velocity.move_toward(Vector2.ZERO, 500.0 * delta)
		return

	if dist > 1.0:
		_set_facing(to_player)

	if action_cd_timer <= 0.0:
		if dist <= melee_trigger_range and consecutive_melee_count < 2:
			_start_seismic_telegraph(to_player)
			return
		else:
			_start_rock_telegraph(to_player)
			return

	var march_speed: float = move_speed * (1.12 if is_phase_2 else 1.0)
	var move_dir: Vector2 = to_player.normalized() if dist > 1.0 else facing_direction
	velocity = velocity.move_toward(move_dir * march_speed, 440.0 * delta)


func _start_seismic_telegraph(to_player: Vector2) -> void:
	current_state = State.TELEGRAFO_SISMICO
	state_timer = seismic_telegraph_base / _get_attack_speed_mult()
	has_executed_attack_step = false
	consecutive_melee_count += 1
	locked_attack_dir = to_player.normalized() if to_player.length_squared() > 0.01 else facing_direction
	_set_facing(locked_attack_dir)
	last_seismic_center = global_position + locked_attack_dir * 32.0
	velocity = Vector2.ZERO
	if ground_warning_ring != null:
		ground_warning_ring.visible = true
		ground_warning_ring.position = locked_attack_dir * 32.0
		ground_warning_ring.scale = Vector2(0.25, 0.25)


func _process_seismic_telegraph(delta: float) -> void:
	state_timer -= delta
	velocity = velocity.move_toward(Vector2.ZERO, 950.0 * delta)
	last_seismic_center = global_position + locked_attack_dir * 32.0

	var total_t: float = maxf(0.05, seismic_telegraph_base / _get_attack_speed_mult())
	var prog: float = clampf(1.0 - (state_timer / total_t), 0.0, 1.0)

	# Los puños se alzan, se adelantan hacia la dirección del golpe y se agrandan (telegrafiado claro)
	var windup_offset: Vector2 = locked_attack_dir * (24.0 * prog) + Vector2(0.0, -22.0 * sin(prog * PI * 0.85))
	var fist_scale: float = lerpf(1.0, 1.38, prog)
	if left_fist_rig != null:
		left_fist_rig.position = left_fist_rest_pos + windup_offset
		left_fist_rig.scale = Vector2(fist_scale, fist_scale)
	if right_fist_rig != null:
		right_fist_rig.position = right_fist_rest_pos + windup_offset
		right_fist_rig.scale = Vector2(fist_scale, fist_scale)

	if ground_warning_ring != null:
		ground_warning_ring.visible = true
		ground_warning_ring.position = locked_attack_dir * 32.0
		var ring_s: float = lerpf(0.28, 1.0, prog)
		ground_warning_ring.scale = Vector2(ring_s, ring_s)
		var warn_col: Color = COLOR_CRACK_PHASE2 if is_phase_2 else COLOR_CRACK_PHASE1
		ground_warning_ring.color = Color(warn_col.r, warn_col.g, warn_col.b, lerpf(0.14, 0.38, prog))

	if state_timer <= 0.0:
		if ground_warning_ring != null:
			ground_warning_ring.visible = false
		current_state = State.IMPACTO_SISMICO
		state_timer = 0.24 / _get_attack_speed_mult()
		has_executed_attack_step = false


func _process_seismic_impact(delta: float, target_player: Node2D) -> void:
	state_timer -= delta
	velocity = Vector2.ZERO

	if not has_executed_attack_step:
		has_executed_attack_step = true
		shockwave_flash_timer = 0.30
		# Estampida visual de ambos puños contra el suelo
		var slam_drop: Vector2 = locked_attack_dir * 34.0 + Vector2(0.0, 26.0)
		if left_fist_rig != null:
			left_fist_rig.position = left_fist_rest_pos + slam_drop
			left_fist_rig.scale = Vector2(1.42, 1.42)
		if right_fist_rig != null:
			right_fist_rig.position = right_fist_rest_pos + slam_drop
			right_fist_rig.scale = Vector2(1.42, 1.42)
		_apply_seismic_area_hit(target_player)
		if is_phase_2:
			_spawn_phase2_tremor_debris_zone(last_seismic_center)

	if state_timer <= 0.0:
		current_state = State.RECUPERACION
		state_timer = 0.58 / _get_attack_speed_mult()
		action_cd_timer = action_cooldown_base / _get_attack_speed_mult()


func _apply_seismic_area_hit(target_player: Node2D) -> void:
	last_seismic_center = global_position + locked_attack_dir * 32.0
	if target_player == null:
		return

	var dist: float = target_player.global_position.distance_to(last_seismic_center)
	if dist <= seismic_radius:
		if target_player.has_method("take_damage"):
			var inflicted: float = float(target_player.call("take_damage", seismic_damage, last_seismic_center))
			if inflicted > 0.0:
				damage_inflicted_to_player += inflicted
		# Empuje sísmico radial adicional sobre el jugador
		var push_dir: Vector2 = (target_player.global_position - last_seismic_center).normalized()
		if push_dir.length_squared() < 0.01:
			push_dir = locked_attack_dir
		if target_player.get("knockback_velocity") != null:
			target_player.set("knockback_velocity", push_dir * seismic_push_force)
		if target_player.has_method("add_camera_shake"):
			target_player.call("add_camera_shake", 5.5 if is_phase_2 else 4.2)


func _start_rock_telegraph(to_player: Vector2) -> void:
	current_state = State.TELEGRAFO_ROCAS
	state_timer = rock_telegraph_base / _get_attack_speed_mult()
	has_executed_attack_step = false
	consecutive_melee_count = 0
	locked_attack_dir = to_player.normalized() if to_player.length_squared() > 0.01 else facing_direction
	_set_facing(locked_attack_dir)
	velocity = Vector2.ZERO


func _process_rock_telegraph(delta: float, target_player: Node2D) -> void:
	state_timer -= delta
	velocity = velocity.move_toward(Vector2.ZERO, 950.0 * delta)

	var total_t: float = maxf(0.05, rock_telegraph_base / _get_attack_speed_mult())
	var prog: float = clampf(1.0 - (state_timer / total_t), 0.0, 1.0)

	if prog < 0.65 and target_player != null:
		var to_p: Vector2 = target_player.global_position - global_position
		if to_p.length_squared() > 1.0:
			locked_attack_dir = locked_attack_dir.lerp(to_p.normalized(), clampf(8.0 * delta, 0.0, 1.0)).normalized()
			_set_facing(locked_attack_dir)

	# Ambos puños se adelantan y agrandan preparando el lanzamiento en abanico
	var forward_push: Vector2 = locked_attack_dir * (30.0 * prog)
	var f_scale: float = lerpf(1.0, 1.28, prog)
	if left_fist_rig != null:
		left_fist_rig.position = left_fist_rest_pos + forward_push
		left_fist_rig.scale = Vector2(f_scale, f_scale)
	if right_fist_rig != null:
		right_fist_rig.position = right_fist_rest_pos + forward_push
		right_fist_rig.scale = Vector2(f_scale, f_scale)

	if state_timer <= 0.0:
		current_state = State.DISPARO_ROCAS
		state_timer = 0.20 / _get_attack_speed_mult()
		has_executed_attack_step = false


func _process_rock_barrage(delta: float) -> void:
	state_timer -= delta
	velocity = Vector2.ZERO

	if not has_executed_attack_step:
		has_executed_attack_step = true
		_fire_rock_fan_projectiles()

	if state_timer <= 0.0:
		current_state = State.RECUPERACION
		state_timer = 0.48 / _get_attack_speed_mult()
		action_cd_timer = action_cooldown_base / _get_attack_speed_mult()


func _fire_rock_fan_projectiles() -> void:
	if get_parent() == null:
		return

	var base_angle: float = locked_attack_dir.angle()
	var spread_rad: float = deg_to_rad(rock_fan_angle_deg)
	var angles: Array[float] = [base_angle - spread_rad, base_angle, base_angle + spread_rad]
	var proj_spd: float = rock_projectile_speed * (1.18 if is_phase_2 else 1.0)
	var vein_col: Color = COLOR_CRACK_PHASE2 if is_phase_2 else COLOR_CRACK_PHASE1
	var launch_origin: Vector2 = global_position + Vector2(0.0, -38.0) + locked_attack_dir * 46.0

	for ang: float in angles:
		var dir_vec: Vector2 = Vector2.from_angle(ang)
		var shard: RockShardProjectile = RockShardProjectile.new()
		get_parent().add_child(shard)
		shard.setup_shard(launch_origin, dir_vec, rock_projectile_damage, proj_spd, elevation_level, vein_col)
		shard.shard_hit_player.connect(_on_sub_attack_damaged_player)


func _spawn_phase2_tremor_debris_zone(center_world: Vector2) -> void:
	if get_parent() == null:
		return
	var zone: TremorDebrisZone = TremorDebrisZone.new()
	get_parent().add_child(zone)
	zone.setup_zone(center_world, seismic_radius * 0.82, 3.0, 3.1, elevation_level)
	zone.tremor_damaged_player.connect(_on_sub_attack_damaged_player)


func _on_sub_attack_damaged_player(inflicted: float) -> void:
	if inflicted > 0.0:
		damage_inflicted_to_player += inflicted


func _process_recovery(delta: float) -> void:
	state_timer -= delta
	velocity = velocity.move_toward(Vector2.ZERO, 760.0 * delta)

	if left_fist_rig != null:
		left_fist_rig.position = left_fist_rig.position.lerp(left_fist_rest_pos, clampf(10.0 * delta, 0.0, 1.0))
		left_fist_rig.scale = left_fist_rig.scale.lerp(Vector2.ONE, clampf(10.0 * delta, 0.0, 1.0))
	if right_fist_rig != null:
		right_fist_rig.position = right_fist_rig.position.lerp(right_fist_rest_pos, clampf(10.0 * delta, 0.0, 1.0))
		right_fist_rig.scale = right_fist_rig.scale.lerp(Vector2.ONE, clampf(10.0 * delta, 0.0, 1.0))

	if state_timer <= 0.0:
		if left_fist_rig != null:
			left_fist_rig.position = left_fist_rest_pos
			left_fist_rig.scale = Vector2.ONE
		if right_fist_rig != null:
			right_fist_rig.position = right_fist_rest_pos
			right_fist_rig.scale = Vector2.ONE
		current_state = State.MARCHA_PESADA


func _check_phase_2_transition() -> void:
	if is_phase_2 or current_health <= 0.0:
		return
	if current_health <= max_health * 0.50:
		is_phase_2 = true
		phase2_banner_timer = 1.6
		feedback_text = "¡FASE 2 — FURIA SÍSMICA (+25% VEL)!"
		feedback_color = Color("#FF4500")
		feedback_timer = 1.5
		var p_node: Node2D = _find_active_player()
		if p_node != null and p_node.has_method("add_camera_shake"):
			p_node.call("add_camera_shake", 6.0)


func apply_repulsion(source_pos: Vector2, force_mult: float = 1.5) -> void:
	# Inmune a retroceso leve; solo habilidades pesadas (force_mult > 1.6) lo desplazan mínimamente
	if force_mult <= 1.6:
		return
	var push_dir: Vector2 = (global_position - source_pos).normalized()
	if push_dir.length_squared() < 0.01:
		push_dir = -facing_direction
	heavy_push_velocity = push_dir * (BASE_KNOCKBACK_FORCE * force_mult * 0.18)


func apply_true_percent_damage(hp_percent: float, source_pos: Vector2 = NO_SOURCE_POS) -> void:
	if current_health <= 0.0:
		return
	var dmg: float = max_health * clampf(hp_percent, 0.05, 1.0)
	take_damage(dmg, source_pos, true, 0.0)


func take_damage(amount: float, source_pos: Vector2 = NO_SOURCE_POS, _hit_weak_point: bool = false, knockback_mult: float = 1.0) -> void:
	if current_health <= 0.0:
		return

	current_health = maxf(0.0, current_health - amount)
	hit_flash_timer = 0.12
	_check_phase_2_transition()

	# Inmune a retroceso leve (knockback_mult <= 1.5 se ignora por completo)
	if source_pos.is_finite() and knockback_mult > 1.5:
		var push_dir: Vector2 = (global_position - source_pos).normalized()
		if push_dir.length_squared() < 0.01:
			push_dir = -facing_direction
		heavy_push_velocity = push_dir * (BASE_KNOCKBACK_FORCE * knockback_mult * 0.16)

	if current_health <= 0.001:
		_handle_death()


func _handle_death() -> void:
	current_health = 0.0
	if ground_warning_ring != null:
		ground_warning_ring.visible = false

	var p_node: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if p_node != null and p_node.has_method("gain_mananita"):
		p_node.call("gain_mananita", 20.0)

	if damage_inflicted_to_player > 0.001 and get_parent() != null and ResourceLoader.exists(ORBE_SCENE_PATH):
		var orb_scene: PackedScene = load(ORBE_SCENE_PATH) as PackedScene
		if orb_scene != null:
			var orb: Node2D = orb_scene.instantiate() as Node2D
			if orb != null:
				orb.global_position = global_position
				if orb.has_method("setup_from_enemy_damage"):
					orb.call("setup_from_enemy_damage", damage_inflicted_to_player)
				get_parent().call_deferred("add_child", orb)

	boss_defeated.emit(self)
	enemy_defeated.emit(self)
	queue_free()


func _update_visual_state(delta: float) -> void:
	if body_visual == null:
		return

	# Retorno suave de los puños cuando camina en marcha pesada
	if current_state == State.MARCHA_PESADA:
		var sway: float = sin(pulse_clock * 0.85) * 4.0
		if left_fist_rig != null:
			left_fist_rig.position = left_fist_rig.position.lerp(left_fist_rest_pos + Vector2(0.0, sway), clampf(8.0 * delta, 0.0, 1.0))
			left_fist_rig.scale = left_fist_rig.scale.lerp(Vector2.ONE, clampf(8.0 * delta, 0.0, 1.0))
		if right_fist_rig != null:
			right_fist_rig.position = right_fist_rig.position.lerp(right_fist_rest_pos + Vector2(0.0, -sway), clampf(8.0 * delta, 0.0, 1.0))
			right_fist_rig.scale = right_fist_rig.scale.lerp(Vector2.ONE, clampf(8.0 * delta, 0.0, 1.0))

	var is_attacking_now: bool = (
		current_state == State.TELEGRAFO_SISMICO
		or current_state == State.IMPACTO_SISMICO
		or current_state == State.TELEGRAFO_ROCAS
		or current_state == State.DISPARO_ROCAS
	)
	var pulse_wave: float = 0.5 + 0.5 * sin(pulse_clock * (2.2 if is_attacking_now else 1.0))
	var base_crack: Color = COLOR_CRACK_PHASE2 if is_phase_2 else COLOR_CRACK_PHASE1
	var glow_boost: float = lerpf(0.82, 1.32, pulse_wave) if (is_phase_2 or is_attacking_now) else lerpf(0.88, 1.08, pulse_wave)
	var active_crack_col: Color = Color(
		clampf(base_crack.r * glow_boost, 0.0, 1.5),
		clampf(base_crack.g * glow_boost, 0.0, 1.3),
		clampf(base_crack.b * glow_boost, 0.0, 1.0),
		1.0
	)

	if cracks_left != null:
		cracks_left.color = active_crack_col
	if cracks_right != null:
		cracks_right.color = active_crack_col
	if core_diamond != null:
		core_diamond.color = active_crack_col
	if visor_poly != null:
		visor_poly.color = active_crack_col
		visor_poly.position = Vector2(facing_direction.x * 8.0, -108.0 + facing_direction.y * 4.0)
	if left_fist_vein != null:
		left_fist_vein.color = active_crack_col
	if right_fist_vein != null:
		right_fist_vein.color = active_crack_col
	if crown_peaks != null:
		crown_peaks.color = COLOR_CROWN_GOLD.lerp(Color(1.0, 0.42, 0.12, 1.0), 0.35 * pulse_wave) if is_phase_2 else COLOR_CROWN_GOLD

	if hit_flash_timer > 0.0:
		body_visual.modulate = Color(1.75, 1.5, 1.35, 1.0)
	else:
		body_visual.modulate = Color.WHITE


func _draw() -> void:
	var ring_col: Color = COLOR_CRACK_PHASE2 if is_phase_2 else COLOR_CRACK_PHASE1

	# Anillo exterior del telegrafiado sísmico en el suelo
	if current_state == State.TELEGRAFO_SISMICO:
		var total_t: float = maxf(0.05, seismic_telegraph_base / _get_attack_speed_mult())
		var prog: float = clampf(1.0 - (state_timer / total_t), 0.0, 1.0)
		var local_c: Vector2 = locked_attack_dir * 32.0
		draw_arc(local_c, seismic_radius, 0.0, TAU, 40, Color(ring_col.r, ring_col.g, ring_col.b, 0.78), 3.0)
		draw_arc(local_c, seismic_radius * prog, 0.0, TAU, 36, Color(1.0, 0.85, 0.35, 0.90), 2.5)

	# Guías geométricas en abanico para el lanzamiento de 3 fragmentos de roca
	if current_state == State.TELEGRAFO_ROCAS:
		var base_ang: float = locked_attack_dir.angle()
		var sp_rad: float = deg_to_rad(rock_fan_angle_deg)
		var start_local: Vector2 = Vector2(0.0, -38.0) + locked_attack_dir * 38.0
		for ang_offset: float in [-sp_rad, 0.0, sp_rad]:
			var ray_dir: Vector2 = Vector2.from_angle(base_ang + ang_offset)
			draw_line(start_local, start_local + ray_dir * 230.0, Color(ring_col.r, ring_col.g, ring_col.b, 0.55), 2.4)

	# Onda de impacto sísmico recién ejecutado
	if shockwave_flash_timer > 0.0:
		var a_sw: float = clampf(shockwave_flash_timer / 0.30, 0.0, 1.0)
		var local_imp: Vector2 = locked_attack_dir * 32.0
		draw_circle(local_imp, seismic_radius * (1.05 - 0.15 * a_sw), Color(ring_col.r, ring_col.g, ring_col.b, 0.26 * a_sw))
		draw_arc(local_imp, seismic_radius, 0.0, TAU, 40, Color(1.0, 0.82, 0.30, 0.92 * a_sw), 4.0)

	# Barra de vida de Jefe sobre la corona mineral
	var bar_w: float = 112.0
	var bar_h: float = 8.0
	var bar_pos: Vector2 = Vector2(-bar_w * 0.5, -182.0)
	var ratio: float = clampf(current_health / maxf(1.0, max_health), 0.0, 1.0)
	draw_rect(Rect2(bar_pos - Vector2(2.0, 2.0), Vector2(bar_w + 4.0, bar_h + 4.0)), Color(0.06, 0.06, 0.09, 0.92))
	var hp_col: Color = Color("#FF3B00") if is_phase_2 else Color("#FFB703")
	draw_rect(Rect2(bar_pos, Vector2(bar_w * ratio, bar_h)), hp_col)
	# Marca divisoria del 50% (umbral Fase 2)
	draw_line(bar_pos + Vector2(bar_w * 0.5, 0.0), bar_pos + Vector2(bar_w * 0.5, bar_h), Color(1.0, 1.0, 1.0, 0.55), 1.5)

	var font: Font = ThemeDB.fallback_font
	if font != null:
		var title_txt: String = "REY GÓLEM [FASE 2]" if is_phase_2 else "REY GÓLEM"
		draw_string(font, Vector2(-80.0, -190.0), title_txt, HORIZONTAL_ALIGNMENT_CENTER, 160.0, 11, Color("#FFB703") if not is_phase_2 else Color("#FF5722"))
		if feedback_timer > 0.0 and not feedback_text.is_empty():
			draw_string(font, Vector2(-110.0, -204.0), feedback_text, HORIZONTAL_ALIGNMENT_CENTER, 220.0, 12, feedback_color)


# ==============================================================================
# CLASES GEOMÉTRICAS INTERNAS (100% AUTOCONTENIDAS EN rey_golem.gd)
# ==============================================================================

class RockShardProjectile extends Area2D:
	signal shard_hit_player(inflicted_damage: float)

	var travel_dir: Vector2 = Vector2.RIGHT
	var proj_speed: float = 390.0
	var proj_damage: float = 7.0
	var lifetime: float = 3.0
	var spin_speed: float = 5.2
	var elevation_level: int = 0
	var vein_color: Color = Color("#FF8C00")
	var visual_holder: Node2D = null
	var is_destroyed: bool = false

	func setup_shard(origin: Vector2, dir: Vector2, dmg: float, spd: float, elev: int, crack_col: Color) -> void:
		global_position = origin
		travel_dir = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
		proj_damage = dmg
		proj_speed = spd
		elevation_level = elev
		vein_color = crack_col
		if visual_holder != null:
			for child in visual_holder.get_children():
				if child.name == "MineralVein" and child is Polygon2D:
					(child as Polygon2D).color = vein_color

	func _ready() -> void:
		add_to_group("enemy_projectiles")
		add_to_group("cuttable_projectiles")
		var layer_bit: int = 1 if elevation_level == 0 else 2
		collision_layer = layer_bit
		collision_mask = layer_bit
		z_index = 5 if elevation_level == 0 else 25
		monitoring = true
		monitorable = true

		var col: CollisionShape2D = CollisionShape2D.new()
		var shape: CircleShape2D = CircleShape2D.new()
		shape.radius = 13.0
		col.shape = shape
		add_child(col)

		visual_holder = Node2D.new()
		add_child(visual_holder)

		var border_poly: Polygon2D = Polygon2D.new()
		border_poly.color = Color("#4A4A52")
		border_poly.polygon = PackedVector2Array([
			Vector2(17.0, 0.0), Vector2(7.0, -13.0), Vector2(-11.0, -11.0),
			Vector2(-16.0, 0.0), Vector2(-9.0, 12.0), Vector2(8.0, 12.0)
		])
		visual_holder.add_child(border_poly)

		var core_rock: Polygon2D = Polygon2D.new()
		core_rock.color = Color("#2B2B30")
		core_rock.polygon = PackedVector2Array([
			Vector2(12.0, 0.0), Vector2(5.0, -9.0), Vector2(-8.0, -8.0),
			Vector2(-12.0, 0.0), Vector2(-6.0, 8.0), Vector2(6.0, 8.0)
		])
		visual_holder.add_child(core_rock)

		var vein: Polygon2D = Polygon2D.new()
		vein.name = "MineralVein"
		vein.color = vein_color
		vein.polygon = PackedVector2Array([
			Vector2(8.0, 0.0), Vector2(0.0, -4.5), Vector2(-7.0, 0.0), Vector2(0.0, 4.5)
		])
		visual_holder.add_child(vein)

		body_entered.connect(_on_body_entered)

	func _physics_process(delta: float) -> void:
		if is_destroyed:
			return
		global_position += travel_dir * proj_speed * delta
		if visual_holder != null:
			visual_holder.rotation += spin_speed * delta
		lifetime -= delta
		if lifetime <= 0.0:
			queue_free()

	func _on_body_entered(body: Node2D) -> void:
		if is_destroyed or body == null:
			return
		if body.is_in_group("enemies"):
			return
		if body.is_in_group("player"):
			var inflicted: float = 0.0
			if body.has_method("take_damage"):
				inflicted = float(body.call("take_damage", proj_damage, global_position))
			shard_hit_player.emit(inflicted)
			is_destroyed = true
			queue_free()
			return
		if body is StaticBody2D:
			is_destroyed = true
			queue_free()

	func cut_by_player_attack() -> void:
		if is_destroyed:
			return
		is_destroyed = true
		queue_free()


class TremorDebrisZone extends Area2D:
	signal tremor_damaged_player(inflicted_damage: float)

	var zone_radius: float = 135.0
	var tick_damage: float = 3.0
	var remaining_time: float = 3.1
	var total_duration: float = 3.1
	var tick_timer: float = 0.35
	var pulse_t: float = 0.0
	var elevation_level: int = 0
	var debris_nodes: Array[Polygon2D] = []

	func setup_zone(center_pos: Vector2, rad: float, dmg_per_tick: float, duration: float, elev: int) -> void:
		global_position = center_pos
		zone_radius = rad
		tick_damage = dmg_per_tick
		remaining_time = duration
		total_duration = maxf(0.2, duration)
		elevation_level = elev

	func _ready() -> void:
		var layer_bit: int = 1 if elevation_level == 0 else 2
		collision_layer = 0
		collision_mask = layer_bit
		z_index = -3 if elevation_level == 0 else 17
		monitoring = true
		monitorable = false

		var col: CollisionShape2D = CollisionShape2D.new()
		var shape: CircleShape2D = CircleShape2D.new()
		shape.radius = zone_radius
		col.shape = shape
		add_child(col)

		# Fragmentos geométricos de escombros de basalto distribuidos en el cráter
		for i in range(8):
			var ang: float = (TAU / 8.0) * float(i) + 0.25
			var dist_r: float = zone_radius * (0.42 if (i % 2 == 0) else 0.72)
			var chunk: Polygon2D = Polygon2D.new()
			chunk.position = Vector2.from_angle(ang) * dist_r
			chunk.color = Color("#2B2B30") if (i % 2 == 0) else Color("#4A4A52")
			chunk.polygon = PackedVector2Array([
				Vector2(-10.0, 4.0), Vector2(-6.0, -9.0),
				Vector2(7.0, -7.0), Vector2(11.0, 3.0), Vector2(0.0, 7.0)
			])
			add_child(chunk)
			debris_nodes.append(chunk)

	func _physics_process(delta: float) -> void:
		remaining_time -= delta
		if remaining_time <= 0.0:
			queue_free()
			return

		pulse_t += delta * 18.0
		for idx in range(debris_nodes.size()):
			var d_poly: Polygon2D = debris_nodes[idx]
			if is_instance_valid(d_poly):
				d_poly.rotation = sin(pulse_t + float(idx)) * 0.14

		tick_timer -= delta
		if tick_timer <= 0.0:
			tick_timer = 0.70
			for body in get_overlapping_bodies():
				if body is Node2D and body.is_in_group("player"):
					if body.has_method("take_damage"):
						var inf: float = float(body.call("take_damage", tick_damage, global_position))
						if inf > 0.0:
							tremor_damaged_player.emit(inf)
					if body.has_method("add_camera_shake"):
						body.call("add_camera_shake", 2.2)

		queue_redraw()

	func _draw() -> void:
		var life_ratio: float = clampf(remaining_time / total_duration, 0.0, 1.0)
		var pulse_a: float = (0.20 + 0.10 * sin(pulse_t)) * life_ratio
		draw_circle(Vector2.ZERO, zone_radius, Color(1.0, 0.24, 0.05, pulse_a))
		draw_arc(Vector2.ZERO, zone_radius, 0.0, TAU, 36, Color(1.0, 0.35, 0.08, 0.75 * life_ratio), 2.6)
		draw_arc(Vector2.ZERO, zone_radius * 0.56, 0.0, TAU, 28, Color(1.0, 0.55, 0.12, 0.55 * life_ratio), 1.8)

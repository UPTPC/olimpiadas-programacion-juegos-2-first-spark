extends CharacterBody2D
class_name AvispaAire_MobsP3

## Avispa de Aire (Piso 3 / Sala 3+)
## - Vida máxima: 80 HP | Daño por golpe: 4.0 exacto (sin fuego ni charco en el suelo).
## - Ventana de recepción de golpes: solo puede recibir 1 ataque cada 2.0 segundos (filtra golpes adicionales).
## - Embestida estilo Destello Negro (+250% distancia = x3.5 -> 539.0 px): impulso rectilíneo, rápido y preciso
##   en una sola dirección atravesando a Rym de lado a lado sin quedar bloqueada por su cuerpo.
## - Cadencia entre pasos/ataques: +0.5s extra añadidos entre pasos/ataques.
## - Patrón de 10 pasos alternos (5 embestidas + 5 reposicionamientos bordeando sin daño) con ÁNGULOS ALEATORIOS:
##   cada reposicionamiento elige un ángulo orbital aleatorio alrededor de Rym (sin repetir lado consecutivo) y la
##   embestida siguiente atraviesa a Rym desde esa posición. Referencia del orden anterior (ya no fijo):
##   * Paso 1: Embestida horizontal cruzando hacia el lado opuesto.
##   * Paso 2: Reposicionamiento bordeando hacia abajo (sin daño).
##   * Paso 3: Embestida vertical de abajo hacia arriba cruzando al jugador.
##   * Paso 4: Reposicionamiento bordeando por la izquierda (sin daño).
##   * Paso 5: Embestida horizontal de izquierda a derecha cruzando al jugador.
##   * Paso 6: Reposicionamiento bordeando hacia abajo-derecha (sin daño).
##   * Paso 7: Embestida diagonal desde abajo-derecha hacia arriba-izquierda.
##   * Paso 8: Reposicionamiento bordeando hacia arriba-derecha (sin daño).
##   * Paso 9: Embestida diagonal desde arriba-derecha hacia abajo-izquierda.
##   * Paso 10: Reposicionamiento final hacia abajo-derecha cerrando el ciclo de 10 pasos.

signal mob_defeated(mob: CharacterBody2D)

enum State {
	PATRULLA,
	ALINEACION_INICIAL,
	REPOSICION_BORDE,
	PAUSA_CADENCIA,
	TELEGRAFIADO,
	EMBESTIDA,
	RECUPERACION
}

const ORBE_SCENE: PackedScene = preload("res://mobs_piso_3/orbe_curacion.tscn")
const KNOCKBACK_FORCE: float = 90.0
const HIT_RECEIVE_COOLDOWN: float = 2.0        # Solo 1 ataque recibido cada 2.0 segundos
const TOTAL_SEQUENCE_STEPS: int = 10           # 10 pasos: 5 embestidas + 5 reposicionamientos sin daño
const BASE_LUNGE_DISTANCE: float = 154.0       # Recorrido anterior (550 px/s * 0.28s)
const LUNGE_DISTANCE_MULTIPLIER: float = 3.5   # +250% de recorrido (1.0 + 2.50 = 3.5x -> 539.0 px)
const EXTRA_CADENCE_DELAY: float = 0.50        # +0.5s extra entre pasos/ataques
const DIAG_INV: float = 0.70710678
const ORBIT_MIN_ANGLE_DIFF: float = 1.2   # ~69°: evita repetir ángulo/lado consecutivo

@export var entity_rank: String = "Normal"
@export var elevation_level: int = 0
@export var max_health: float = 80.0
@export var attack_damage: float = 4.0
@export var hit_cooldown_duration: float = HIT_RECEIVE_COOLDOWN
@export var glide_speed: float = 340.0
@export var lunge_speed: float = 1320.0        # Impulso rápido estilo Destello Negro
@export var lunge_distance: float = BASE_LUNGE_DISTANCE * LUNGE_DISTANCE_MULTIPLIER # 539.0 px (+250%)
@export var detection_range: float = 440.0
@export var lose_interest_range: float = 680.0
@export var flank_radius: float = 245.0        # Mitad del cruce (~245 px) para atravesar al jugador de lado a lado
@export var telegraph_duration: float = 0.36
@export var step_cadence_pause: float = EXTRA_CADENCE_DELAY # +0.5s extra entre ataques/pasos
@export var recover_duration: float = 0.65 + EXTRA_CADENCE_DELAY

var current_health: float = 80.0
var damage_inflicted_to_player: float = 0.0
var damage_cooldown_timer: float = 0.0
var current_state: State = State.PATRULLA
var state_timer: float = 0.0
var sequence_step: int = 0 # 0..9 -> Paso 1..Paso 10

var facing_direction: Vector2 = Vector2.DOWN
var facing_dir: Vector2 = Vector2.DOWN
var attack_dir: Vector2 = Vector2.RIGHT
var lunge_origin: Vector2 = Vector2.ZERO
var lunge_target: Vector2 = Vector2.ZERO
var lunge_traveled: float = 0.0
var border_target_offset: Vector2 = Vector2.ZERO
var last_orbit_angle: float = 0.0
var has_last_orbit_angle: bool = false
var spawn_position: Vector2 = Vector2.ZERO
var patrol_target: Vector2 = Vector2.ZERO
var has_hit_this_lunge: bool = false
var dash_pass_through_bodies: Array[PhysicsBody2D] = []
var air_dash_trail: Array[Dictionary] = [] # Estela limpia de aire estilo Destello Negro (sin fuego ni charcos)

var anim_time: float = 0.0
var hit_flash_timer: float = 0.0
var immune_shimmer_timer: float = 0.0
var knockback_velocity: Vector2 = Vector2.ZERO
var feedback_text: String = ""
var feedback_timer: float = 0.0

@onready var body_visual: Node2D = $BodyVisual
@onready var wing_left: Polygon2D = get_node_or_null("BodyVisual/WingLeft") as Polygon2D
@onready var wing_right: Polygon2D = get_node_or_null("BodyVisual/WingRight") as Polygon2D


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("avispa_aire")
	add_to_group("rank_normal")
	current_health = max_health
	spawn_position = global_position
	_pick_patrol_target()
	queue_redraw()


func _exit_tree() -> void:
	_clear_lunge_pass_through()


func configure_wasp(elev: int = 0, hp_mult: float = 1.0) -> void:
	elevation_level = clampi(elev, 0, 1)
	max_health = round(80.0 * hp_mult)
	current_health = max_health


func _pick_patrol_target() -> void:
	var ang: float = randf() * TAU
	patrol_target = spawn_position + Vector2.from_angle(ang) * randf_range(75.0, 180.0)


func _set_facing(dir: Vector2) -> void:
	if dir.length_squared() > 0.001:
		facing_direction = dir.normalized()
		facing_dir = facing_direction


func _begin_lunge_pass_through(player: Node2D) -> void:
	_clear_lunge_pass_through()
	if player != null and is_instance_valid(player) and player is PhysicsBody2D:
		var pb: PhysicsBody2D = player as PhysicsBody2D
		add_collision_exception_with(pb)
		dash_pass_through_bodies.append(pb)


func _clear_lunge_pass_through() -> void:
	for pb in dash_pass_through_bodies:
		if pb != null and is_instance_valid(pb):
			remove_collision_exception_with(pb)
	dash_pass_through_bodies.clear()


func _physics_process(delta: float) -> void:
	anim_time += delta
	if damage_cooldown_timer > 0.0:
		damage_cooldown_timer = maxf(0.0, damage_cooldown_timer - delta)
	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
	if immune_shimmer_timer > 0.0:
		immune_shimmer_timer = maxf(0.0, immune_shimmer_timer - delta)
	if feedback_timer > 0.0:
		feedback_timer = maxf(0.0, feedback_timer - delta)

	for i in range(air_dash_trail.size() - 1, -1, -1):
		var rem_t: float = float(air_dash_trail[i]["t"]) - delta
		if rem_t <= 0.0:
			air_dash_trail.remove_at(i)
		else:
			air_dash_trail[i]["t"] = rem_t

	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	var valid_p: bool = (
		player != null
		and is_instance_valid(player)
		and player.get("is_dead") != true
		and int(player.get("current_elevation")) == elevation_level
	)
	var target: Node2D = player if valid_p else null

	if current_state == State.EMBESTIDA:
		_process_embestida_destello(delta, target)
		_update_visuals()
		queue_redraw()
		return

	match current_state:
		State.PATRULLA:
			_process_patrulla(delta, target)
		State.ALINEACION_INICIAL:
			_process_alineacion_inicial(delta, target)
		State.REPOSICION_BORDE:
			_process_reposicion_borde(delta, target)
		State.PAUSA_CADENCIA:
			_process_pausa_cadencia(delta, target)
		State.TELEGRAFIADO:
			_process_telegrafiado(delta, target)
		State.RECUPERACION:
			_process_recuperacion(delta, target)

	if knockback_velocity.length_squared() > 0.5:
		velocity += knockback_velocity
		knockback_velocity = knockback_velocity.lerp(Vector2.ZERO, 14.0 * delta)
	else:
		knockback_velocity = Vector2.ZERO

	velocity = velocity.limit_length(820.0)
	move_and_slide()
	_update_visuals()
	queue_redraw()


func _process_patrulla(delta: float, player: Node2D) -> void:
	if player != null and global_position.distance_to(player.global_position) <= detection_range:
		sequence_step = 0
		border_target_offset = _pick_random_orbit_offset()
		if global_position.distance_to(player.global_position + border_target_offset) > 36.0:
			current_state = State.ALINEACION_INICIAL
			state_timer = 0.72
		else:
			_begin_current_step(player)
		return

	var to_t: Vector2 = patrol_target - global_position
	if to_t.length() < 24.0 or is_on_wall():
		_pick_patrol_target()
		return
	_set_facing(to_t.normalized())
	velocity = velocity.move_toward(facing_direction * (glide_speed * 0.60), 780.0 * delta)


func _process_alineacion_inicial(delta: float, player: Node2D) -> void:
	if player == null or global_position.distance_to(player.global_position) > lose_interest_range:
		current_state = State.PATRULLA
		return
	state_timer -= delta
	var goal: Vector2 = player.global_position + border_target_offset
	var to_goal: Vector2 = goal - global_position
	if to_goal.length() <= 26.0 or state_timer <= 0.0 or is_on_wall():
		_begin_current_step(player)
		return
	_steer_border_around_player(delta, player, goal)


## Inicia el paso actual (0..9 -> Paso 1..Paso 10):
## - Pasos pares de índice (0, 2, 4, 6, 8) = Pasos 1, 3, 5, 7, 9 -> Embestidas rectilíneas cruzando a Rym.
## - Pasos impares de índice (1, 3, 5, 7, 9) = Pasos 2, 4, 6, 8, 10 -> Reposicionamientos bordeando sin daño.
func _begin_current_step(player: Node2D) -> void:
	_clear_lunge_pass_through()
	if player == null or global_position.distance_to(player.global_position) > lose_interest_range:
		current_state = State.PATRULLA
		return

	if sequence_step >= TOTAL_SEQUENCE_STEPS:
		sequence_step = 0
		current_state = State.RECUPERACION
		state_timer = recover_duration
		return

	# Trayectoria aleatoria: pasos pares = embestida rectilínea desde la posición orbital actual atravesando a Rym;
	# pasos impares = reposicionamiento a un ángulo orbital aleatorio (nunca repite el mismo lado consecutivo).
	if sequence_step % 2 == 0:
		var to_p: Vector2 = player.global_position - global_position
		var lunge_dir_now: Vector2 = to_p.normalized() if to_p.length_squared() > 1.0 else facing_direction
		_prepare_rectilinear_lunge(lunge_dir_now)
	else:
		_prepare_border_reposition(_pick_random_orbit_offset())


## Elige un ángulo orbital aleatorio alrededor de Rym, evitando repetir el mismo ángulo/lado del reposicionamiento anterior.
func _pick_random_orbit_offset() -> Vector2:
	var ang: float = randf() * TAU
	for _i in range(16):
		var cand: float = randf() * TAU
		ang = cand
		if not has_last_orbit_angle or absf(angle_difference(cand, last_orbit_angle)) >= ORBIT_MIN_ANGLE_DIFF:
			break
	last_orbit_angle = ang
	has_last_orbit_angle = true
	return Vector2.from_angle(ang) * flank_radius

func _prepare_rectilinear_lunge(fixed_dir: Vector2) -> void:
	attack_dir = fixed_dir.normalized()
	_set_facing(attack_dir)
	velocity = Vector2.ZERO
	current_state = State.TELEGRAFIADO
	state_timer = telegraph_duration


func _prepare_border_reposition(target_offset_from_player: Vector2) -> void:
	border_target_offset = target_offset_from_player
	current_state = State.REPOSICION_BORDE
	state_timer = 0.82


## Navegación perimetral bordeando alrededor de Rym sin cruzar por su centro ni causar daño de contacto
func _steer_border_around_player(delta: float, player: Node2D, goal: Vector2) -> void:
	var p_pos: Vector2 = player.global_position
	var rel_cur: Vector2 = global_position - p_pos
	var rel_goal: Vector2 = goal - p_pos
	var desired_dir: Vector2 = (goal - global_position).normalized()

	if rel_cur.length() > 12.0 and rel_goal.length() > 12.0:
		var ang_diff: float = wrapf(rel_goal.angle() - rel_cur.angle(), -PI, PI)
		if absf(ang_diff) > 0.22:
			var rot_sign: float = 1.0 if ang_diff >= 0.0 else -1.0
			var step_ang: float = rel_cur.angle() + rot_sign * minf(absf(ang_diff), 0.72)
			var arc_waypoint: Vector2 = p_pos + Vector2.from_angle(step_ang) * flank_radius
			var to_arc: Vector2 = arc_waypoint - global_position
			if to_arc.length_squared() > 4.0:
				desired_dir = to_arc.normalized()

	_set_facing(desired_dir)
	velocity = velocity.move_toward(desired_dir * glide_speed, 1480.0 * delta)


func _process_reposicion_borde(delta: float, player: Node2D) -> void:
	if player == null or global_position.distance_to(player.global_position) > lose_interest_range:
		current_state = State.PATRULLA
		return
	state_timer -= delta
	var goal: Vector2 = player.global_position + border_target_offset
	if global_position.distance_to(goal) <= 28.0 or state_timer <= 0.0 or is_on_wall():
		velocity = Vector2.ZERO
		_advance_step_with_cadence(player)
		return
	_steer_border_around_player(delta, player, goal)


func _advance_step_with_cadence(player: Node2D) -> void:
	sequence_step += 1
	if sequence_step >= TOTAL_SEQUENCE_STEPS:
		sequence_step = 0
		current_state = State.RECUPERACION
		state_timer = recover_duration
		return
	# +0.5s extra de cadencia entre pasos y ataques
	current_state = State.PAUSA_CADENCIA
	state_timer = step_cadence_pause
	if player != null and is_instance_valid(player):
		var look_d: Vector2 = (player.global_position - global_position).normalized()
		if look_d.length_squared() > 0.01:
			_set_facing(look_d)


func _process_pausa_cadencia(delta: float, player: Node2D) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, 1300.0 * delta)
	state_timer -= delta
	if state_timer <= 0.0:
		_begin_current_step(player)


func _process_telegrafiado(delta: float, player: Node2D) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, 1400.0 * delta)
	state_timer -= delta
	if state_timer <= 0.0:
		has_hit_this_lunge = false
		lunge_origin = global_position
		lunge_target = lunge_origin + attack_dir * lunge_distance
		lunge_traveled = 0.0
		_begin_lunge_pass_through(player)
		current_state = State.EMBESTIDA
		state_timer = (lunge_distance / maxf(200.0, lunge_speed)) + 0.08


## Embestida estilo Destello Negro: rectilínea, veloz, atraviesa limpiamente a Rym sin fuego ni charco
func _process_embestida_destello(delta: float, player: Node2D) -> void:
	state_timer -= delta
	var prev_pos: Vector2 = global_position
	var remaining_dist: float = maxf(0.0, lunge_distance - lunge_traveled)
	var step_dist: float = minf(remaining_dist, lunge_speed * delta)

	var hit_wall: bool = false
	if step_dist > 0.01:
		var col: KinematicCollision2D = move_and_collide(attack_dir * step_dist)
		if col != null:
			var collider_obj: Object = col.get_collider()
			if collider_obj is StaticBody2D:
				hit_wall = true

	var moved_vec: Vector2 = global_position - prev_pos
	lunge_traveled += moved_vec.length()

	if moved_vec.length_squared() > 4.0:
		air_dash_trail.append({
			"from": prev_pos + Vector2(0.0, -24.0),
			"to": global_position + Vector2(0.0, -24.0),
			"t": 0.24,
			"max_t": 0.24
		})

	# Detección de impacto sobre el segmento recorrido (daño exacto 4.0, una sola vez por embestida)
	if not has_hit_this_lunge and player != null and is_instance_valid(player):
		var closest_pt: Vector2 = Geometry2D.get_closest_point_to_segment(player.global_position, prev_pos, global_position)
		if closest_pt.distance_to(player.global_position) <= 30.0:
			if player.has_method("take_damage"):
				var inflicted: float = float(player.call("take_damage", attack_damage, prev_pos))
				if inflicted > 0.0:
					has_hit_this_lunge = true
					damage_inflicted_to_player += inflicted

	if lunge_traveled >= lunge_distance - 1.0 or hit_wall or state_timer <= 0.0:
		velocity = Vector2.ZERO
		_clear_lunge_pass_through()
		_advance_step_with_cadence(player)


func _process_recuperacion(delta: float, player: Node2D) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, 960.0 * delta)
	state_timer -= delta
	if state_timer <= 0.0:
		if player != null and global_position.distance_to(player.global_position) <= lose_interest_range:
			sequence_step = 0
			_begin_current_step(player)
		else:
			current_state = State.PATRULLA


func is_weak_point_hit_by_area(_attack_area: Area2D) -> bool:
	return false


func apply_repulsion(source_pos: Vector2, force_mult: float = 1.4) -> void:
	var push_dir: Vector2 = (global_position - source_pos).normalized()
	if push_dir.length_squared() < 0.01:
		push_dir = -facing_direction
	knockback_velocity = push_dir * (KNOCKBACK_FORCE * force_mult)


func apply_true_percent_damage(hp_percent: float, source_pos: Vector2 = Vector2.ZERO) -> void:
	if current_health <= 0.0:
		return
	take_damage(max_health * hp_percent, source_pos, false, 1.0)


func take_damage(amount: float, source_pos: Vector2 = Vector2.ZERO, _hit_weak_point: bool = false, knockback_mult: float = 1.0) -> void:
	if current_health <= 0.0:
		return
	# Regla oficial: solo recibe 1 ataque cada 2.0 segundos
	if damage_cooldown_timer > 0.0:
		immune_shimmer_timer = 0.22
		feedback_text = "INTANGIBLE (%.1fs)" % damage_cooldown_timer
		feedback_timer = 0.45
		return

	damage_cooldown_timer = hit_cooldown_duration
	current_health = maxf(0.0, current_health - maxf(1.0, amount))
	hit_flash_timer = 0.14
	feedback_text = "-%d" % int(round(maxf(1.0, amount)))
	feedback_timer = 0.45

	if source_pos != Vector2.ZERO and knockback_mult > 0.01 and current_state != State.EMBESTIDA:
		var push_dir: Vector2 = (global_position - source_pos).normalized()
		if push_dir.length_squared() > 0.01:
			knockback_velocity = push_dir * (KNOCKBACK_FORCE * knockback_mult)

	if current_health <= 0.001:
		_handle_death()


func _handle_death() -> void:
	_clear_lunge_pass_through()
	current_health = 0.0
	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if player != null and player.has_method("gain_mananita"):
		player.call("gain_mananita", 7.5)
	if damage_inflicted_to_player > 0.001 and ORBE_SCENE != null and get_parent() != null:
		var orb: OrbeCuracion_MobsP3 = ORBE_SCENE.instantiate() as OrbeCuracion_MobsP3
		if orb != null:
			orb.position = position + Vector2(0.0, -6.0)
			orb.setup_from_enemy_damage(damage_inflicted_to_player)
			get_parent().call_deferred("add_child", orb)
	mob_defeated.emit(self)
	queue_free()


func _update_visuals() -> void:
	if body_visual == null:
		return
	var hover_y: float = sin(anim_time * 12.0) * 4.0
	body_visual.position = Vector2(0.0, hover_y)
	body_visual.rotation = clampf(facing_direction.x * 0.24, -0.26, 0.26)
	var flap: float = sin(anim_time * 42.0) * 0.45
	if wing_left != null:
		wing_left.rotation = flap
	if wing_right != null:
		wing_right.rotation = -flap

	# Apariencia translúcida de aire (con destello frío limpio durante EMBESTIDA tipo Destello Negro)
	if hit_flash_timer > 0.0:
		body_visual.modulate = Color(1.9, 1.9, 2.0, 0.95)
	elif current_state == State.EMBESTIDA:
		body_visual.modulate = Color(0.62, 0.96, 1.35, 0.92)
	elif immune_shimmer_timer > 0.0:
		body_visual.modulate = Color(0.65, 0.98, 1.0, 0.34)
	elif damage_cooldown_timer > 0.0:
		var pulse_cd: float = 0.44 + 0.14 * sin(anim_time * 18.0)
		body_visual.modulate = Color(0.74, 0.96, 1.0, pulse_cd)
	else:
		body_visual.modulate = Color(0.86, 0.98, 1.0, 0.72)


func _draw() -> void:
	# Estela rectilínea de corte de aire estilo Destello Negro (sin fuego ni residuos en el suelo)
	for seg: Dictionary in air_dash_trail:
		var a_seg: float = clampf(float(seg["t"]) / maxf(0.01, float(seg["max_t"])), 0.0, 1.0)
		var p_from: Vector2 = to_local(seg["from"] as Vector2)
		var p_to: Vector2 = to_local(seg["to"] as Vector2)
		draw_line(p_from, p_to, Color(0.32, 0.88, 1.0, 0.42 * a_seg), 8.0 * a_seg)
		draw_line(p_from, p_to, Color(0.88, 0.99, 1.0, 0.85 * a_seg), 2.4)

	if current_state == State.TELEGRAFIADO:
		var prog: float = clampf(1.0 - (state_timer / maxf(0.01, telegraph_duration)), 0.0, 1.0)
		var line_end: Vector2 = Vector2(0.0, -24.0) + attack_dir * lunge_distance
		draw_line(Vector2(0.0, -24.0), line_end, Color(0.38, 0.90, 1.0, 0.22 + 0.42 * prog), 3.0)
		draw_line(Vector2(0.0, -24.0), Vector2(0.0, -24.0) + attack_dir * (lunge_distance * prog), Color(0.86, 0.99, 1.0, 0.82), 1.8)
	elif current_state == State.EMBESTIDA:
		draw_line(Vector2(0.0, -24.0), Vector2(0.0, -24.0) - attack_dir * 68.0, Color(0.72, 0.98, 1.0, 0.82), 3.4)

	# Barra de vida + indicador compacto de cooldown de golpe (2.0s)
	var bar_w: float = 46.0
	var bar_h: float = 5.0
	var bar_pos: Vector2 = Vector2(-bar_w * 0.5, -60.0)
	var hp_ratio: float = clampf(current_health / maxf(1.0, max_health), 0.0, 1.0)
	draw_rect(Rect2(bar_pos - Vector2(1.0, 1.0), Vector2(bar_w + 2.0, bar_h + 2.0)), Color(0.04, 0.06, 0.10, 0.88))
	draw_rect(Rect2(bar_pos, Vector2(bar_w * hp_ratio, bar_h)), Color(0.52, 0.96, 1.0, 0.95))

	if damage_cooldown_timer > 0.0:
		var cd_ratio: float = clampf(damage_cooldown_timer / maxf(0.01, hit_cooldown_duration), 0.0, 1.0)
		draw_rect(Rect2(Vector2(bar_pos.x, bar_pos.y + 7.0), Vector2(bar_w * cd_ratio, 2.5)), Color(0.95, 0.98, 1.0, 0.85))

	if feedback_timer > 0.0:
		var font: Font = ThemeDB.fallback_font
		if font:
			draw_string(font, Vector2(-60.0, -68.0), feedback_text, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 10, Color(0.78, 0.98, 1.0, 0.95))

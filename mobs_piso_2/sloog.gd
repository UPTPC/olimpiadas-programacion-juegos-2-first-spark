extends CharacterBody2D
class_name Sloog_MobsP2

## Sloog_MobsP2 — Enemigo de Rango Especial (Piso 2 — Estado Líquido, disponible desde Sala 5)
## - Masa amorfa negra de petróleo denso.
## - Alterna momentos en los que recibe daño (fase densa/sólida) y momentos en los que es inmune (fase líquida),
##   exigiendo además que Rym se acerque más de lo habitual (<= max_damage_proximity) para dañarlo.
## - Ataque exclusivamente cuerpo a cuerpo de alcance medio-alto (114 px trigger / 132 px impacto),
##   con exactamente 1.0 segundo entre ataques.
## - Al morir tarda 0.5s en explotar (10.0 de daño) y deja un charco amorfo amplio de petróleo denso
##   que inflige 7.0 de daño y ralentiza a Rym y a todos los mobs con 4.0s de duración.

signal sloog_defeated(mob: Sloog_MobsP2)
signal sloog_exploded(pos: Vector2, damage: float)
signal oil_puddle_spawned(puddle: Area2D)
signal vulnerability_changed(is_vulnerable: bool)

enum State {
	PATRULLA,
	ACECHO,
	MELEE_TELEGRAPH,
	MELEE_STRIKE,
	EXPLOSION_FUSE
}

const OIL_PUDDLE_SCRIPT: GDScript = preload("res://mobs_piso_2/oil_puddle.gd")
const ORBE_SCENE: PackedScene = preload("res://mobs_piso_2/orbe_curacion.tscn")
const KNOCKBACK_FORCE: float = 65.0
const DEATH_EXPLOSION_DELAY: float = 0.5
const DEATH_EXPLOSION_DAMAGE: float = 10.0
const DEATH_EXPLOSION_RADIUS: float = 138.0
const OIL_PUDDLE_RADIUS: float = 124.0
const OIL_PUDDLE_LIFETIME: float = 12.0

@export var entity_rank: String = "Especial"
@export var elevation_level: int = 0
@export var max_health: float = 100.0
@export var patrol_speed: float = 46.0
@export var move_speed: float = 92.0
@export var detection_range: float = 320.0
@export var melee_trigger_range: float = 114.0 # Alcance medio-alto cuerpo a cuerpo
@export var melee_hit_radius: float = 132.0    # Barrido amplio de pseudópodo de petróleo
@export var melee_damage: float = 6.0
@export var attack_interval: float = 1.0       # 1.0s exacto entre ataques
@export var melee_telegraph_duration: float = 0.36
@export var melee_strike_duration: float = 0.22
@export var vulnerable_phase_duration: float = 2.6
@export var immune_phase_duration: float = 1.8
@export var max_damage_proximity: float = 64.0 # Exige que Rym se acerque más para dañarlo

var current_health: float = 100.0
var damage_inflicted_to_player: float = 0.0
var current_state: State = State.PATRULLA
var state_timer: float = 0.0
var is_vulnerable_phase: bool = true
var has_dealt_melee_damage: bool = false
var is_dying: bool = false

var spawn_position: Vector2 = Vector2.ZERO
var patrol_target: Vector2 = Vector2.ZERO
var patrol_wait_timer: float = 0.7
var facing_direction: Vector2 = Vector2.DOWN
var facing_dir: Vector2 = Vector2.DOWN
var attack_dir: Vector2 = Vector2.DOWN
var hit_flash_timer: float = 0.0
var anim_time: float = 0.0
var feedback_text: String = ""
var feedback_color: Color = Color.WHITE
var feedback_timer: float = 0.0
var knockback_velocity: Vector2 = Vector2.ZERO
var avoid_side_sign: float = 1.0
var avoid_commit_timer: float = 0.0

var vulnerability_timer: Timer = null
var attack_cooldown_timer: Timer = null

@onready var body_visual: Node2D = $BodyVisual


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("sloogs")
	add_to_group("rank_especial")
	current_health = max_health
	spawn_position = global_position
	_pick_patrol_target()

	vulnerability_timer = Timer.new()
	vulnerability_timer.name = "VulnerabilityPhaseTimer"
	vulnerability_timer.one_shot = true
	vulnerability_timer.timeout.connect(_on_vulnerability_timer_timeout)
	add_child(vulnerability_timer)
	is_vulnerable_phase = true
	vulnerability_timer.start(vulnerable_phase_duration)

	attack_cooldown_timer = Timer.new()
	attack_cooldown_timer.name = "AttackCooldownTimer"
	attack_cooldown_timer.one_shot = true
	attack_cooldown_timer.wait_time = attack_interval
	add_child(attack_cooldown_timer)


func configure_sloog(elev: int = 0, hp_mult: float = 1.0) -> void:
	elevation_level = clampi(elev, 0, 1)
	max_health = round(100.0 * hp_mult)
	current_health = max_health


func _on_vulnerability_timer_timeout() -> void:
	if is_dying:
		return
	is_vulnerable_phase = not is_vulnerable_phase
	vulnerability_changed.emit(is_vulnerable_phase)
	if vulnerability_timer != null:
		vulnerability_timer.start(vulnerable_phase_duration if is_vulnerable_phase else immune_phase_duration)


func _pick_patrol_target() -> void:
	var ang: float = randf() * TAU
	patrol_target = spawn_position + Vector2.from_angle(ang) * randf_range(38.0, 90.0)


func _set_facing(dir: Vector2) -> void:
	if dir.length_squared() > 0.001:
		facing_direction = dir.normalized()
		facing_dir = facing_direction


func _show_feedback(txt: String, col: Color) -> void:
	feedback_text = txt
	feedback_color = col
	feedback_timer = 0.70


func _ray_hits_obstacle(dir: Vector2, probe_dist: float) -> bool:
	if not is_inside_tree() or get_world_2d() == null:
		return false
	var space_state: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
		global_position,
		global_position + dir.normalized() * probe_dist
	)
	q.exclude = [get_rid()]
	q.collision_mask = collision_mask
	q.collide_with_bodies = true
	q.collide_with_areas = false
	var hit: Dictionary = space_state.intersect_ray(q)
	return (not hit.is_empty()) and (hit.get("collider") is StaticBody2D)


func _steer_around_obstacles(desired_dir: Vector2, probe_dist: float, delta: float) -> Vector2:
	if desired_dir.length_squared() < 0.001:
		return Vector2.ZERO
	var base_dir: Vector2 = desired_dir.normalized()
	if avoid_commit_timer > 0.0:
		avoid_commit_timer = maxf(0.0, avoid_commit_timer - delta)

	var perp: Vector2 = Vector2(-base_dir.y, base_dir.x)
	var blocked: bool = (
		_ray_hits_obstacle(base_dir, probe_dist)
		or _ray_hits_obstacle((base_dir + perp * 0.24).normalized(), probe_dist * 0.85)
		or _ray_hits_obstacle((base_dir - perp * 0.24).normalized(), probe_dist * 0.85)
		or is_on_wall()
	)
	if not blocked:
		return base_dir

	var angles_deg: Array[float] = [32.0, 60.0, 90.0, 120.0, 148.0]
	var signs: Array[float] = [avoid_side_sign, -avoid_side_sign]
	for deg: float in angles_deg:
		for s: float in signs:
			var cand: Vector2 = base_dir.rotated(deg_to_rad(deg * s))
			if not _ray_hits_obstacle(cand, probe_dist):
				if avoid_commit_timer <= 0.0 or s == avoid_side_sign:
					avoid_side_sign = s
					avoid_commit_timer = 0.60
				return cand

	if is_on_wall():
		var wn: Vector2 = get_wall_normal()
		if wn.length_squared() > 0.01:
			return (Vector2(-wn.y, wn.x) * avoid_side_sign * 0.85 + wn * 0.15).normalized()
	return base_dir.rotated(deg_to_rad(90.0 * avoid_side_sign))


func _physics_process(delta: float) -> void:
	anim_time += delta
	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
	if feedback_timer > 0.0:
		feedback_timer = maxf(0.0, feedback_timer - delta)

	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	var valid_target: bool = (
		player != null
		and is_instance_valid(player)
		and player.get("is_dead") != true
		and int(player.get("current_elevation")) == elevation_level
	)
	var target: Node2D = player if valid_target else null

	match current_state:
		State.PATRULLA:
			_process_patrulla(delta, target)
		State.ACECHO:
			_process_acecho(delta, target)
		State.MELEE_TELEGRAPH:
			_process_melee_telegraph(delta, target)
		State.MELEE_STRIKE:
			_process_melee_strike(delta, target)
		State.EXPLOSION_FUSE:
			_process_explosion_fuse(delta, target)

	if not is_dying:
		if knockback_velocity.length_squared() > 0.5:
			velocity += knockback_velocity
			knockback_velocity = knockback_velocity.lerp(Vector2.ZERO, 12.0 * delta)
		else:
			knockback_velocity = Vector2.ZERO
		velocity = velocity.limit_length(460.0)
		move_and_slide()
	else:
		velocity = Vector2.ZERO

	_update_visuals()
	queue_redraw()


func _process_patrulla(delta: float, player: Node2D) -> void:
	if player != null and global_position.distance_to(player.global_position) <= detection_range:
		current_state = State.ACECHO
		return

	if patrol_wait_timer > 0.0:
		patrol_wait_timer -= delta
		velocity = velocity.move_toward(Vector2.ZERO, 420.0 * delta)
		if patrol_wait_timer <= 0.0:
			_pick_patrol_target()
		return

	var to_t: Vector2 = patrol_target - global_position
	if to_t.length() <= 14.0:
		velocity = velocity.move_toward(Vector2.ZERO, 420.0 * delta)
		patrol_wait_timer = randf_range(1.0, 2.0)
	else:
		var steer: Vector2 = _steer_around_obstacles(to_t.normalized(), 74.0, delta)
		_set_facing(steer)
		velocity = velocity.move_toward(steer * patrol_speed, 420.0 * delta)


func _process_acecho(delta: float, player: Node2D) -> void:
	if player == null:
		current_state = State.PATRULLA
		return

	var to_p: Vector2 = player.global_position - global_position
	var dist: float = to_p.length()
	if dist > detection_range * 1.40:
		current_state = State.PATRULLA
		return

	var dir_p: Vector2 = to_p.normalized() if dist > 1.0 else facing_direction
	_set_facing(dir_p)

	# Ataque exclusivamente cuerpo a cuerpo de alcance medio-alto con 1.0s entre ataques
	var attack_ready: bool = (attack_cooldown_timer == null or attack_cooldown_timer.is_stopped())
	if dist <= melee_trigger_range and attack_ready:
		attack_dir = dir_p
		current_state = State.MELEE_TELEGRAPH
		state_timer = melee_telegraph_duration
		velocity = Vector2.ZERO
		return

	var steer: Vector2 = _steer_around_obstacles(dir_p, 80.0, delta)
	velocity = velocity.move_toward(steer * move_speed, 460.0 * delta)


func _process_melee_telegraph(delta: float, player: Node2D) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, 680.0 * delta)
	state_timer -= delta
	if player != null and state_timer > 0.10:
		var diff: Vector2 = player.global_position - global_position
		if diff.length_squared() > 1.0:
			attack_dir = diff.normalized()
			_set_facing(attack_dir)
	if state_timer <= 0.0:
		has_dealt_melee_damage = false
		current_state = State.MELEE_STRIKE
		state_timer = melee_strike_duration
		velocity = attack_dir * 165.0


func _process_melee_strike(delta: float, player: Node2D) -> void:
	state_timer -= delta
	velocity = velocity.move_toward(Vector2.ZERO, 760.0 * delta)
	if not has_dealt_melee_damage and player != null:
		var to_p: Vector2 = player.global_position - global_position
		var dist: float = to_p.length()
		if dist <= melee_hit_radius:
			var forward_dot: float = to_p.normalized().dot(attack_dir) if dist > 0.1 else 1.0
			if forward_dot >= 0.0 and player.has_method("take_damage"):
				var inflicted: float = float(player.call("take_damage", melee_damage, global_position))
				if inflicted > 0.0:
					has_dealt_melee_damage = true
					damage_inflicted_to_player += inflicted
	if state_timer <= 0.0:
		if attack_cooldown_timer != null:
			attack_cooldown_timer.start(attack_interval) # 1.0s exacto entre ataques
		current_state = State.ACECHO


func _process_explosion_fuse(delta: float, player: Node2D) -> void:
	state_timer -= delta
	if state_timer <= 0.0:
		_detonate_and_die(player)


func _detonate_and_die(player: Node2D) -> void:
	if player != null and is_instance_valid(player) and player.get("is_dead") != true:
		if global_position.distance_to(player.global_position) <= DEATH_EXPLOSION_RADIUS:
			if player.has_method("take_damage"):
				var inflicted: float = float(player.call("take_damage", DEATH_EXPLOSION_DAMAGE, global_position))
				damage_inflicted_to_player += inflicted
				if player.has_method("add_camera_shake"):
					player.call("add_camera_shake", 6.0)

	if player != null and is_instance_valid(player) and player.has_method("gain_mananita"):
		player.call("gain_mananita", 7.5)

	_spawn_oil_puddle()
	_spawn_healing_orb()
	sloog_exploded.emit(global_position, DEATH_EXPLOSION_DAMAGE)
	sloog_defeated.emit(self)
	queue_free()


func _spawn_oil_puddle() -> void:
	if get_parent() == null or OIL_PUDDLE_SCRIPT == null:
		return
	var puddle: Area2D = Area2D.new()
	puddle.set_script(OIL_PUDDLE_SCRIPT)
	puddle.position = position
	puddle.call("setup_oil_puddle", elevation_level, OIL_PUDDLE_LIFETIME, OIL_PUDDLE_RADIUS)
	get_parent().call_deferred("add_child", puddle)
	oil_puddle_spawned.emit(puddle)


func apply_repulsion(source_pos: Vector2, force_mult: float = 1.2) -> void:
	if is_dying:
		return
	var push_dir: Vector2 = (global_position - source_pos).normalized()
	if push_dir.length_squared() < 0.01:
		push_dir = -facing_direction
	knockback_velocity = push_dir * (KNOCKBACK_FORCE * force_mult)


func apply_true_percent_damage(hp_percent: float, source_pos: Vector2 = Vector2.ZERO) -> void:
	if is_dying or current_health <= 0.0:
		return
	take_damage(max_health * hp_percent, source_pos, true, 0.8)


func take_damage(amount: float, source_pos: Vector2 = Vector2.ZERO, _hit_weak_point: bool = false, knockback_mult: float = 1.0) -> void:
	if is_dying or current_health <= 0.0:
		return

	# 1. Vulnerabilidad condicionada: en fase líquida absorbe/ignora el daño
	if not is_vulnerable_phase:
		_show_feedback("INMUNE (LÍQUIDO)", Color(0.58, 0.48, 0.78))
		return

	# 2. Exige cercanía real de Rym para atravesar la masa densa de petróleo
	if source_pos != Vector2.ZERO and global_position.distance_to(source_pos) > max_damage_proximity:
		_show_feedback("¡ACÉRCATE MÁS!", Color(0.95, 0.72, 0.28))
		return

	current_health = maxf(0.0, current_health - amount)
	hit_flash_timer = 0.14
	if source_pos != Vector2.ZERO and knockback_mult > 0.01:
		var push_dir: Vector2 = (global_position - source_pos).normalized()
		if push_dir.length_squared() > 0.01:
			knockback_velocity = push_dir * (KNOCKBACK_FORCE * knockback_mult)

	if current_state == State.PATRULLA:
		current_state = State.ACECHO

	if current_health <= 0.001:
		current_health = 0.0
		is_dying = true
		current_state = State.EXPLOSION_FUSE
		state_timer = DEATH_EXPLOSION_DELAY # Explota en exactamente 0.5s
		_show_feedback("¡EXPLOSIÓN! (0.5s)", Color(1.0, 0.36, 0.18))


func _spawn_healing_orb() -> void:
	var max_heal: float = (damage_inflicted_to_player * 0.5) * 0.70
	if max_heal <= 0.001 or ORBE_SCENE == null or get_parent() == null:
		return
	var orb: OrbeCuracion_MobsP2 = ORBE_SCENE.instantiate() as OrbeCuracion_MobsP2
	if orb:
		orb.position = position + Vector2(0.0, -6.0)
		orb.setup_from_enemy_damage(damage_inflicted_to_player * 0.70)
		get_parent().call_deferred("add_child", orb)


func _update_visuals() -> void:
	if body_visual == null:
		return
	if is_dying:
		var fuse_prog: float = clampf(1.0 - (state_timer / DEATH_EXPLOSION_DELAY), 0.0, 1.0)
		var swell: float = lerpf(1.0, 1.38, fuse_prog)
		body_visual.scale = Vector2(swell, swell)
		body_visual.modulate = Color(1.6, 0.65, 0.45, 1.0) if sin(anim_time * 48.0) > 0.0 else Color(0.5, 0.3, 0.35, 1.0)
		return

	if hit_flash_timer > 0.0:
		body_visual.modulate = Color(1.85, 1.55, 1.9, 1.0)
	else:
		body_visual.modulate = Color.WHITE

	if is_vulnerable_phase:
		var sq: float = sin(anim_time * 3.8) * 0.06
		body_visual.scale = Vector2(1.0 + sq, 1.0 - sq)
		body_visual.position.y = 0.0
	else:
		# Fase líquida inmune: se aplana como masa oleosa brillante
		var sq_l: float = sin(anim_time * 6.0) * 0.09
		body_visual.scale = Vector2(1.24 + sq_l, 0.66 - sq_l * 0.5)
		body_visual.position.y = 6.0


func _draw() -> void:
	# Masa amorfa dinámica de petróleo denso con pseudópodos ondulantes
	var segs: int = 24
	var base_rx: float = 28.0 if is_vulnerable_phase else 34.0
	var base_ry: float = 24.0 if is_vulnerable_phase else 18.0
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(segs):
		var a: float = (TAU / float(segs)) * float(i)
		var wob: float = 1.0 + 0.16 * sin(a * 3.0 + anim_time * 3.2) + 0.11 * cos(a * 5.0 - anim_time * 2.4)
		pts.append(Vector2(cos(a) * base_rx * wob, -14.0 + sin(a) * base_ry * wob))
	draw_colored_polygon(pts, Color(0.03, 0.03, 0.05, 0.96))

	# Brillo tornasolado de petróleo crudo
	var sheen_pts: PackedVector2Array = PackedVector2Array()
	for pt: Vector2 in pts:
		sheen_pts.append((pt - Vector2(0.0, -14.0)) * 0.58 + Vector2(-4.0, -18.0))
	var sheen_col: Color = Color(0.28, 0.20, 0.42, 0.52) if not is_vulnerable_phase else Color(0.32, 0.18, 0.14, 0.45)
	draw_colored_polygon(sheen_pts, sheen_col)

	# Indicador claro de fase vulnerable vs fase líquida inmune
	if is_dying:
		var fuse_prog: float = clampf(1.0 - (state_timer / DEATH_EXPLOSION_DELAY), 0.0, 1.0)
		draw_circle(Vector2.ZERO, DEATH_EXPLOSION_RADIUS * fuse_prog, Color(1.0, 0.30, 0.12, 0.22))
		draw_arc(Vector2.ZERO, DEATH_EXPLOSION_RADIUS, 0.0, TAU, 36, Color(1.0, 0.42, 0.16, 0.94), 3.5)
	elif is_vulnerable_phase:
		# Anillo de proximidad sutil + núcleo denso vulnerable
		draw_arc(Vector2(0.0, -14.0), 22.0, 0.0, TAU, 20, Color(0.96, 0.48, 0.22, 0.62), 2.0)
		draw_circle(Vector2(-7.0, -18.0), 3.0, Color(1.0, 0.52, 0.18, 0.95))
		draw_circle(Vector2(7.0, -18.0), 3.0, Color(1.0, 0.52, 0.18, 0.95))
	else:
		draw_arc(Vector2(0.0, -6.0), 34.0, 0.0, TAU, 24, Color(0.45, 0.34, 0.68, 0.75), 2.2)

	# Telegrafía y golpe cuerpo a cuerpo de alcance medio-alto
	if current_state == State.MELEE_TELEGRAPH:
		var prog: float = clampf(1.0 - (state_timer / maxf(0.05, melee_telegraph_duration)), 0.0, 1.0)
		var ba: float = attack_dir.angle()
		draw_arc(Vector2(0.0, -12.0), melee_hit_radius, ba - 0.85, ba + 0.85, 22, Color(0.88, 0.32, 0.18, 0.38 + 0.48 * prog), 3.0)
	elif current_state == State.MELEE_STRIKE:
		var ba: float = attack_dir.angle()
		draw_arc(Vector2(0.0, -12.0), melee_hit_radius, ba - 0.95, ba + 0.95, 24, Color(0.06, 0.04, 0.08, 0.95), 11.0)
		draw_arc(Vector2(0.0, -12.0), melee_hit_radius, ba - 0.95, ba + 0.95, 24, Color(0.75, 0.36, 0.95, 0.85), 3.0)

	# Barra de vida (rango Especial)
	var bar_w: float = 54.0
	var bar_h: float = 5.0
	var bar_y: float = -52.0
	var ratio: float = clampf(current_health / maxf(1.0, max_health), 0.0, 1.0)
	draw_rect(Rect2(Vector2(-bar_w * 0.5 - 1.0, bar_y - 1.0), Vector2(bar_w + 2.0, bar_h + 2.0)), Color(0.04, 0.04, 0.06, 0.92))
	var fill_c: Color = Color(0.95, 0.50, 0.20) if is_vulnerable_phase else Color(0.45, 0.36, 0.62)
	draw_rect(Rect2(Vector2(-bar_w * 0.5, bar_y), Vector2(bar_w * ratio, bar_h)), fill_c)

	if feedback_timer > 0.0 and not feedback_text.is_empty():
		var font: Font = ThemeDB.fallback_font
		if font:
			draw_string(font, Vector2(-72.0, -60.0), feedback_text, HORIZONTAL_ALIGNMENT_CENTER, 144.0, 10, feedback_color)

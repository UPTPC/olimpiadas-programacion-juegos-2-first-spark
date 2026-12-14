extends CharacterBody2D
class_name BlueLiquidMob_MobsP2

## Mob Lanzador de Líquido Azul (Piso 2 — Estado Líquido)
## - Centinela / Médium acuático flotante con núcleo cian, cañón frontal de presión y lanza líquida cuerpo a cuerpo.
## - Ráfaga a distancia cada ~0.78s (+15% velocidad de ataque respecto a 0.9s) de proyectiles cortables/disipables.
## - En rango cercano (ligeramente mayor al de los Gólems del Piso 1: 92 px trigger / 108 px impacto),
##   despliega su lanza/hoja líquida cuerpo a cuerpo con ritmo proporcionalmente +15% más rápido.
## - Velocidad reducida en patrulla, velocidad normal en acecho y rodeo de obstáculos/lagunas no pisables.

signal mob_defeated(mob: BlueLiquidMob_MobsP2)

enum State {
	PATRULLA,
	ACECHO_RANGO,
	RAFAGA,
	MELEE_TELEGRAPH,
	MELEE_STRIKE,
	MELEE_RECOVER
}

const BLUE_PROJ_SCRIPT: GDScript = preload("res://mobs_piso_2/blue_liquid_projectile.gd")
const ORBE_SCENE: PackedScene = preload("res://mobs_piso_2/orbe_curacion.tscn")
const KNOCKBACK_FORCE: float = 95.0

@export var entity_rank: String = "Normal"
@export var elevation_level: int = 0
@export var max_health: float = 68.0
@export var patrol_speed: float = 62.0
@export var move_speed: float = 132.0
@export var detection_range: float = 360.0
@export var preferred_ranged_dist: float = 210.0
@export var attack_speed_multiplier: float = 1.15 # +15% velocidad de ataque
@export var burst_interval: float = 0.78          # ~0.9s / 1.15 (~-13% intervalo entre ráfagas)
@export var burst_sub_interval: float = 0.078     # ~0.09s / 1.15 entre proyectiles de la ráfaga
@export var burst_projectile_count: int = 4 # Ráfaga normal: 4 proyectiles (antes 3)
@export var burst_projectile_count_floor8: int = 7 # Variante para piso +8: 7 proyectiles
@export var projectile_damage: float = 3.0
@export var projectile_speed: float = 330.0
@export var melee_trigger_range: float = 92.0 # Ligeramente mayor que Gólems del Piso 1 (72 px)
@export var melee_hit_radius: float = 108.0   # Ligeramente mayor que Gólems del Piso 1 (92 px)
@export var melee_damage: float = 5.0
@export var melee_telegraph_duration: float = 0.365 # 0.42s / 1.15
@export var melee_strike_duration: float = 0.19     # 0.22s / 1.15
@export var melee_recover_duration: float = 0.39    # 0.45s / 1.15

var current_health: float = 68.0
var damage_inflicted_to_player: float = 0.0
var current_state: State = State.PATRULLA
var state_timer: float = 0.0
var burst_cooldown_timer: float = 0.78
var burst_shots_left: int = 0
var burst_sub_timer: float = 0.0
var cannon_recoil: float = 0.0
var spawn_position: Vector2 = Vector2.ZERO
var patrol_target: Vector2 = Vector2.ZERO
var patrol_wait_timer: float = 0.6

var facing_direction: Vector2 = Vector2.DOWN
var facing_dir: Vector2 = Vector2.DOWN
var attack_dir: Vector2 = Vector2.DOWN
var has_dealt_melee_damage: bool = false
var hit_flash_timer: float = 0.0
var anim_time: float = 0.0
var knockback_velocity: Vector2 = Vector2.ZERO
var avoid_side_sign: float = 1.0
var avoid_commit_timer: float = 0.0

@onready var body_visual: Node2D = $BodyVisual
@onready var left_fin: Polygon2D = get_node_or_null("BodyVisual/LeftFin") as Polygon2D
@onready var right_fin: Polygon2D = get_node_or_null("BodyVisual/RightFin") as Polygon2D
@onready var pressure_core: Polygon2D = get_node_or_null("BodyVisual/PressureCore") as Polygon2D
@onready var weapon_pivot: Node2D = get_node_or_null("BodyVisual/WeaponPivot") as Node2D
@onready var cannon_nozzle: Polygon2D = get_node_or_null("BodyVisual/WeaponPivot/CannonNozzle") as Polygon2D
@onready var liquid_blade: Polygon2D = get_node_or_null("BodyVisual/WeaponPivot/LiquidBlade") as Polygon2D


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("blue_liquid_mobs")
	add_to_group("rank_normal")
	current_health = max_health
	spawn_position = global_position
	burst_projectile_count = _resolve_burst_count()
	burst_cooldown_timer = randf_range(0.45, burst_interval)
	_pick_patrol_target()


## Ráfaga normal de 4 proyectiles; en pisos +8 (piso 8 o superior) usa la variante de 7 proyectiles.
func _resolve_burst_count() -> int:
	if GameState.current_floor >= 8:
		return maxi(burst_projectile_count, burst_projectile_count_floor8)
	return maxi(4, burst_projectile_count)


func configure_mob(elev: int = 0, hp_mult: float = 1.0) -> void:
	elevation_level = clampi(elev, 0, 1)
	max_health = round(68.0 * hp_mult)
	current_health = max_health
	burst_projectile_count = _resolve_burst_count()


func _pick_patrol_target() -> void:
	var ang: float = randf() * TAU
	patrol_target = spawn_position + Vector2.from_angle(ang) * randf_range(40.0, 96.0)


func _set_facing(dir: Vector2) -> void:
	if dir.length_squared() > 0.001:
		facing_direction = dir.normalized()
		facing_dir = facing_direction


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
		or _ray_hits_obstacle((base_dir + perp * 0.22).normalized(), probe_dist * 0.85)
		or _ray_hits_obstacle((base_dir - perp * 0.22).normalized(), probe_dist * 0.85)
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
					avoid_commit_timer = 0.55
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
	if cannon_recoil > 0.0:
		cannon_recoil = maxf(0.0, cannon_recoil - delta * 28.0)
	if burst_cooldown_timer > 0.0:
		burst_cooldown_timer = maxf(0.0, burst_cooldown_timer - delta)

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
		State.ACECHO_RANGO:
			_process_acecho_rango(delta, target)
		State.RAFAGA:
			_process_rafaga(delta, target)
		State.MELEE_TELEGRAPH:
			_process_melee_telegraph(delta, target)
		State.MELEE_STRIKE:
			_process_melee_strike(delta, target)
		State.MELEE_RECOVER:
			_process_melee_recover(delta)

	if knockback_velocity.length_squared() > 0.5:
		velocity += knockback_velocity
		knockback_velocity = knockback_velocity.lerp(Vector2.ZERO, 13.0 * delta)
	else:
		knockback_velocity = Vector2.ZERO

	velocity = velocity.limit_length(560.0)
	move_and_slide()
	_update_visuals()
	queue_redraw()


func _process_patrulla(delta: float, player: Node2D) -> void:
	if player != null and global_position.distance_to(player.global_position) <= detection_range:
		current_state = State.ACECHO_RANGO
		return

	if patrol_wait_timer > 0.0:
		patrol_wait_timer -= delta
		velocity = velocity.move_toward(Vector2.ZERO, 520.0 * delta)
		if patrol_wait_timer <= 0.0:
			_pick_patrol_target()
		return

	var to_t: Vector2 = patrol_target - global_position
	if to_t.length() <= 12.0:
		velocity = velocity.move_toward(Vector2.ZERO, 520.0 * delta)
		patrol_wait_timer = randf_range(0.9, 1.7)
	else:
		var steer: Vector2 = _steer_around_obstacles(to_t.normalized(), 68.0, delta)
		_set_facing(steer)
		velocity = velocity.move_toward(steer * patrol_speed, 520.0 * delta)


func _process_acecho_rango(delta: float, player: Node2D) -> void:
	if player == null:
		current_state = State.PATRULLA
		return

	var to_p: Vector2 = player.global_position - global_position
	var dist: float = to_p.length()
	if dist > detection_range * 1.35:
		current_state = State.PATRULLA
		return

	var dir_p: Vector2 = to_p.normalized() if dist > 1.0 else facing_direction
	_set_facing(dir_p)

	# Cambio inmediato a cuerpo a cuerpo cuando Rym entra en el rango cercano (> gólem Piso 1)
	if dist <= melee_trigger_range:
		attack_dir = dir_p
		current_state = State.MELEE_TELEGRAPH
		state_timer = melee_telegraph_duration
		velocity = Vector2.ZERO
		return

	# Ráfaga periódica cada 0.9s mientras Rym está en alcance medio/largo
	if burst_cooldown_timer <= 0.0 and dist <= detection_range * 1.15:
		attack_dir = dir_p
		burst_shots_left = burst_projectile_count
		burst_sub_timer = 0.0
		current_state = State.RAFAGA
		velocity = Vector2.ZERO
		return

	# Movimiento de acercamiento / rodeo de obstáculos hacia distancia óptima de combate
	if dist > preferred_ranged_dist:
		var steer: Vector2 = _steer_around_obstacles(dir_p, 74.0, delta)
		velocity = velocity.move_toward(steer * move_speed, 680.0 * delta)
	else:
		var strafe_dir: Vector2 = Vector2(-dir_p.y, dir_p.x) * avoid_side_sign
		var steer_strafe: Vector2 = _steer_around_obstacles(strafe_dir, 64.0, delta)
		velocity = velocity.move_toward(steer_strafe * (move_speed * 0.52), 520.0 * delta)


func _process_rafaga(delta: float, player: Node2D) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, 760.0 * delta)
	if player != null:
		var to_p: Vector2 = player.global_position - global_position
		var dist: float = to_p.length()
		if dist <= melee_trigger_range:
			attack_dir = to_p.normalized() if dist > 1.0 else facing_direction
			current_state = State.MELEE_TELEGRAPH
			state_timer = melee_telegraph_duration
			return
		if dist > 1.0:
			attack_dir = to_p.normalized()
			_set_facing(attack_dir)

	burst_sub_timer -= delta
	if burst_shots_left > 0 and burst_sub_timer <= 0.0:
		var idx: int = burst_projectile_count - burst_shots_left
		var spread_deg: float = (float(idx) - float(burst_projectile_count - 1) * 0.5) * 8.0
		_spawn_blue_projectile(attack_dir.rotated(deg_to_rad(spread_deg)))
		cannon_recoil = 5.5
		burst_shots_left -= 1
		burst_sub_timer = burst_sub_interval

	if burst_shots_left <= 0 and burst_sub_timer <= 0.0:
		burst_cooldown_timer = burst_interval # Ráfaga cada ~0.78s (+15% velocidad de ataque)
		current_state = State.ACECHO_RANGO


func _spawn_blue_projectile(dir: Vector2) -> void:
	if get_parent() == null or BLUE_PROJ_SCRIPT == null:
		return
	var proj: Area2D = Area2D.new()
	proj.set_script(BLUE_PROJ_SCRIPT)
	proj.position = position + Vector2(0.0, -24.0) + dir.normalized() * 32.0
	proj.call("setup_projectile", dir, projectile_damage, projectile_speed, elevation_level, self)
	get_parent().add_child(proj)


func _process_melee_telegraph(delta: float, player: Node2D) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, 820.0 * delta)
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
		velocity = attack_dir * 220.0


func _process_melee_strike(delta: float, player: Node2D) -> void:
	state_timer -= delta
	velocity = velocity.move_toward(Vector2.ZERO, 920.0 * delta)
	if not has_dealt_melee_damage and player != null:
		var to_p: Vector2 = player.global_position - global_position
		var dist: float = to_p.length()
		if dist <= melee_hit_radius:
			var forward_dot: float = to_p.normalized().dot(attack_dir) if dist > 0.1 else 1.0
			if forward_dot >= 0.05 and player.has_method("take_damage"):
				var inflicted: float = float(player.call("take_damage", melee_damage, global_position))
				if inflicted > 0.0:
					has_dealt_melee_damage = true
					damage_inflicted_to_player += inflicted
	if state_timer <= 0.0:
		current_state = State.MELEE_RECOVER
		state_timer = melee_recover_duration


func _process_melee_recover(delta: float) -> void:
	state_timer -= delta
	velocity = velocity.move_toward(Vector2.ZERO, 820.0 * delta)
	if state_timer <= 0.0:
		burst_cooldown_timer = maxf(burst_cooldown_timer, burst_interval * 0.65)
		current_state = State.ACECHO_RANGO


func apply_repulsion(source_pos: Vector2, force_mult: float = 1.5) -> void:
	var push_dir: Vector2 = (global_position - source_pos).normalized()
	if push_dir.length_squared() < 0.01:
		push_dir = -facing_direction
	knockback_velocity = push_dir * (KNOCKBACK_FORCE * force_mult)


func apply_true_percent_damage(hp_percent: float, source_pos: Vector2 = Vector2.ZERO) -> void:
	if current_health <= 0.0:
		return
	take_damage(max_health * hp_percent, source_pos, true, 1.0)


func take_damage(amount: float, source_pos: Vector2 = Vector2.ZERO, _hit_weak_point: bool = false, knockback_mult: float = 1.0) -> void:
	if current_health <= 0.0:
		return
	current_health = maxf(0.0, current_health - amount)
	hit_flash_timer = 0.12
	if source_pos != Vector2.ZERO and knockback_mult > 0.01:
		var push_dir: Vector2 = (global_position - source_pos).normalized()
		if push_dir.length_squared() > 0.01:
			knockback_velocity = push_dir * (KNOCKBACK_FORCE * knockback_mult)
	if current_state == State.PATRULLA:
		current_state = State.ACECHO_RANGO
	if current_health <= 0.001:
		_handle_death()


func _handle_death() -> void:
	current_health = 0.0
	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if player and player.has_method("gain_mananita"):
		player.call("gain_mananita", 7.5)
	_spawn_healing_orb()
	mob_defeated.emit(self)
	queue_free()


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
	if hit_flash_timer > 0.0:
		body_visual.modulate = Color(1.9, 1.9, 2.0, 1.0)
	elif current_state == State.MELEE_TELEGRAPH:
		body_visual.modulate = Color(0.82, 1.28, 1.72, 1.0)
	else:
		body_visual.modulate = Color.WHITE

	# Levitación fluida de centinela acuático (sin deformación gelatinosa tipo slime)
	var float_y: float = -4.0 + sin(anim_time * 4.2) * 3.2
	body_visual.position = Vector2(0.0, float_y)
	body_visual.scale = Vector2.ONE

	if left_fin:
		left_fin.position.y = sin(anim_time * 4.2 - 0.8) * 2.4
	if right_fin:
		right_fin.position.y = sin(anim_time * 4.2 + 0.8) * 2.4
	if pressure_core:
		var cp: float = 0.88 + 0.20 * sin(anim_time * 6.5)
		pressure_core.scale = Vector2(cp, cp)

	if weapon_pivot:
		var aim_v: Vector2 = attack_dir if (current_state == State.RAFAGA or current_state == State.MELEE_TELEGRAPH or current_state == State.MELEE_STRIKE) else facing_direction
		var base_rot: float = aim_v.angle()
		if current_state == State.MELEE_TELEGRAPH:
			var t_prog: float = clampf(1.0 - (state_timer / maxf(0.05, melee_telegraph_duration)), 0.0, 1.0)
			weapon_pivot.rotation = base_rot - lerpf(0.55, 1.05, t_prog)
		elif current_state == State.MELEE_STRIKE:
			var s_prog: float = clampf(1.0 - (state_timer / maxf(0.05, melee_strike_duration)), 0.0, 1.0)
			weapon_pivot.rotation = base_rot + lerpf(-1.05, 1.05, s_prog)
		else:
			weapon_pivot.rotation = base_rot
		weapon_pivot.position = Vector2(-aim_v.normalized().x * cannon_recoil, -24.0 - aim_v.normalized().y * cannon_recoil)

	if cannon_nozzle:
		cannon_nozzle.color = Color(0.85, 1.0, 1.0, 1.0) if current_state == State.RAFAGA else Color(0.45, 0.95, 1.0, 0.96)

	if liquid_blade:
		var show_blade: bool = (
			current_state == State.MELEE_TELEGRAPH
			or current_state == State.MELEE_STRIKE
			or current_state == State.MELEE_RECOVER
		)
		liquid_blade.visible = show_blade
		if show_blade:
			if current_state == State.MELEE_TELEGRAPH:
				var b_prog: float = clampf(1.0 - (state_timer / maxf(0.05, melee_telegraph_duration)), 0.0, 1.0)
				liquid_blade.scale = Vector2(lerpf(0.45, 0.95, b_prog), lerpf(0.65, 1.0, b_prog))
				liquid_blade.color = Color(0.32, 0.84, 1.0, 0.78)
			elif current_state == State.MELEE_STRIKE:
				liquid_blade.scale = Vector2(1.12, 1.15)
				liquid_blade.color = Color(0.76, 0.98, 1.0, 0.98)
			else:
				var r_prog: float = clampf(state_timer / maxf(0.05, melee_recover_duration), 0.0, 1.0)
				liquid_blade.scale = Vector2(lerpf(0.25, 0.85, r_prog), lerpf(0.4, 0.85, r_prog))
				liquid_blade.color = Color(0.28, 0.76, 1.0, 0.55 * r_prog)


func _draw() -> void:
	# Aro de levitación hidrostática bajo el centinela
	var ring_a: float = 0.28 + 0.16 * sin(anim_time * 5.0)
	draw_arc(Vector2(0.0, -2.0), 17.0, 0.0, TAU, 20, Color(0.24, 0.82, 1.0, ring_a), 1.6)

	if current_state == State.RAFAGA:
		var muzzle: Vector2 = Vector2(0.0, -24.0) + attack_dir.normalized() * 32.0
		draw_circle(muzzle, 5.5 + 2.0 * sin(anim_time * 32.0), Color(0.68, 0.98, 1.0, 0.72))
	elif current_state == State.MELEE_TELEGRAPH:
		var prog: float = clampf(1.0 - (state_timer / maxf(0.05, melee_telegraph_duration)), 0.0, 1.0)
		var base_a: float = attack_dir.angle()
		draw_arc(Vector2(0.0, -18.0), melee_hit_radius, base_a - 0.95, base_a + 0.95, 20, Color(0.24, 0.76, 1.0, 0.42 + 0.45 * prog), 2.8)
	elif current_state == State.MELEE_STRIKE:
		var base_a: float = attack_dir.angle()
		draw_arc(Vector2(0.0, -18.0), melee_hit_radius, base_a - 1.05, base_a + 1.05, 22, Color(0.68, 0.98, 1.0, 0.96), 7.0)

	var bar_w: float = 42.0
	var bar_h: float = 4.0
	var bar_y: float = -66.0
	var ratio: float = clampf(current_health / maxf(1.0, max_health), 0.0, 1.0)
	draw_rect(Rect2(Vector2(-bar_w * 0.5 - 1.0, bar_y - 1.0), Vector2(bar_w + 2.0, bar_h + 2.0)), Color(0.04, 0.05, 0.10, 0.9))
	draw_rect(Rect2(Vector2(-bar_w * 0.5, bar_y), Vector2(bar_w * ratio, bar_h)), Color(0.22, 0.78, 1.0, 1.0))

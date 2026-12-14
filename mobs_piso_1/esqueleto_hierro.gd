extends CharacterBody2D
class_name EsqueletoHierro_MobsP1

## Esqueleto de Hierro - Duelista del Piso 1 (Fase 8)
## - Aparición a partir de distance >= 5 (80% probabilidad, 1-2 por sala)
## - 1% de probabilidad de nacer como Esqueleto de Hierro Corrupto (x3 en vida, velocidad y daño, escala 1.25x, aura carmesí/violeta)
## - Stats Base: 90 HP, velocidad 195 px/s, daño de espada 10.0 HP (5 corazones en escala de 40 HP)
## - Mecánica de Duelo:
##   1. Guardia Activa (por defecto): Bloquea el 100% del daño (0 daño ante ataques normales y Mirada del Prisma),
##      suelta chispas metálicas azules, empuja a Rym 40 px hacia atrás y aplica leve screen shake.
##   2. Ataque de Espada Corta: Alcance 20% más corto que K-Setsúna (~49.5 px).
##   3. Ventana Vulnerable (2.5s exactos): Tras atacar, baja la guardia durante 2.5s. Recibe 100% del daño normal
##      y 45% de su vida máxima ante Mirada del Prisma (25% si es la variante Corrupta x3).

signal enemy_defeated(enemy: EsqueletoHierro_MobsP1)

enum State {
	PATRULLA,
	GUARDIA_PERSECUCION,
	PREPARANDO_TAJO,
	ATAQUE_TAJO,
	VULNERABLE
}

const ORBE_SCENE: PackedScene = preload("res://mobs_piso_1/orbe_curacion.tscn")
const KNOCKBACK_FORCE: float = 85.0
const KSETSUNA_BASE_REACH: float = 62.0
const SWORD_REACH: float = KSETSUNA_BASE_REACH * 0.80 # 20% más corto que K-Setsúna (~49.6 px)
const BASE_WINDUP_DURATION: float = 0.22
const BASE_SLASH_DURATION: float = 0.16
const WINDUP_DURATION: float = BASE_WINDUP_DURATION * 0.60 # +40% más rápido (0.132s)
const SLASH_DURATION: float = BASE_SLASH_DURATION * 0.60   # +40% más rápido (0.096s)
const VULNERABLE_WINDOW_DURATION: float = 2.5

@export var entity_rank: String = "Especial"
@export var max_health: float = 90.0
@export var patrol_speed: float = 95.0
@export var move_speed: float = 195.0
@export var attack_damage: float = 10.0
@export var detection_range: float = 380.0

var current_health: float = 90.0
var is_corrupted_x3: bool = false
var is_guard_up: bool = true
var damage_inflicted_to_player: float = 0.0

var current_state: State = State.PATRULLA
var state_timer: float = 0.0
var spawn_position: Vector2 = Vector2.ZERO
var patrol_target: Vector2 = Vector2.ZERO
var patrol_wait_timer: float = 0.6
var facing_direction: Vector2 = Vector2.DOWN
var facing_dir: Vector2 = Vector2.DOWN
var slash_dir: Vector2 = Vector2.DOWN
var has_dealt_slash_damage: bool = false

var hit_flash_timer: float = 0.0
var blue_sparks_timer: float = 0.0
var spark_points: Array[Vector2] = []
var feedback_text: String = ""
var feedback_color: Color = Color.WHITE
var feedback_timer: float = 0.0
var knockback_velocity: Vector2 = Vector2.ZERO
var avoid_side_sign: float = 1.0
var avoid_commit_timer: float = 0.0

@onready var body_visual: Node2D = $BodyVisual
@onready var corrupted_aura: Polygon2D = $BodyVisual/CorruptedAura
@onready var steel_ribs: Polygon2D = $BodyVisual/SteelRibs
@onready var skull_poly: Polygon2D = $BodyVisual/Skull
@onready var ice_eyes: Polygon2D = $BodyVisual/IceEyes
@onready var sword_pivot: Node2D = $SwordPivot
@onready var great_sword: Polygon2D = $SwordPivot/GreatSword


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("iron_skeletons")
	add_to_group("rank_especial")
	_roll_corrupted_mutation()
	current_health = max_health
	spawn_position = global_position
	_pick_patrol_target()
	_enter_state(State.PATRULLA)


func _pick_patrol_target() -> void:
	var ang: float = randf() * TAU
	patrol_target = spawn_position + Vector2.from_angle(ang) * randf_range(38.0, 92.0)


func _roll_corrupted_mutation() -> void:
	# 1% de probabilidad de nacer como Esqueleto de Hierro Corrupto (x3 en todas sus estadísticas)
	if randf() < 0.01:
		is_corrupted_x3 = true
		scale = Vector2(1.25, 1.25)
		max_health *= 3.0
		patrol_speed *= 3.0
		move_speed *= 3.0
		attack_damage *= 3.0
		if corrupted_aura:
			corrupted_aura.visible = true
	else:
		is_corrupted_x3 = false
		if corrupted_aura:
			corrupted_aura.visible = false


func _physics_process(delta: float) -> void:
	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
	if blue_sparks_timer > 0.0:
		blue_sparks_timer = maxf(0.0, blue_sparks_timer - delta)
	if feedback_timer > 0.0:
		feedback_timer = maxf(0.0, feedback_timer - delta)

	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D

	match current_state:
		State.PATRULLA:
			_process_patrulla(delta, player)
		State.GUARDIA_PERSECUCION:
			_process_guardia_persecucion(delta, player)
		State.PREPARANDO_TAJO:
			_process_preparando_tajo(delta, player)
		State.ATAQUE_TAJO:
			_process_ataque_tajo(delta, player)
		State.VULNERABLE:
			_process_vulnerable(delta)

	if knockback_velocity.length_squared() > 0.5:
		velocity += knockback_velocity
		knockback_velocity = knockback_velocity.lerp(Vector2.ZERO, 14.0 * delta)
	else:
		knockback_velocity = Vector2.ZERO

	velocity = velocity.limit_length(950.0)
	move_and_slide()
	_update_visual_posture()
	queue_redraw()


func _enter_state(new_state: State) -> void:
	current_state = new_state
	body_visual.position = Vector2.ZERO

	match current_state:
		State.PATRULLA:
			is_guard_up = true
			patrol_wait_timer = randf_range(0.6, 1.3)
		State.GUARDIA_PERSECUCION:
			is_guard_up = true
		State.PREPARANDO_TAJO:
			is_guard_up = true
			state_timer = WINDUP_DURATION
			velocity = Vector2.ZERO
		State.ATAQUE_TAJO:
			is_guard_up = true
			state_timer = SLASH_DURATION
			has_dealt_slash_damage = false
			velocity = slash_dir * 240.0
		State.VULNERABLE:
			# Inmediatamente después de lanzar su ataque, baja su guardia durante 2.5 segundos exactos
			is_guard_up = false
			state_timer = VULNERABLE_WINDOW_DURATION
			velocity = Vector2.ZERO
			_show_feedback("¡GUARDIA BAJA! (2.5s)", Color("#FACC15"))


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


func _process_patrulla(delta: float, player: Node2D) -> void:
	if player != null and is_instance_valid(player) and player.get("is_dead") != true:
		if global_position.distance_to(player.global_position) <= detection_range:
			_enter_state(State.GUARDIA_PERSECUCION)
			return

	if patrol_wait_timer > 0.0:
		patrol_wait_timer -= delta
		velocity = Vector2.ZERO
		if patrol_wait_timer <= 0.0:
			_pick_patrol_target()
		return

	var to_t: Vector2 = patrol_target - global_position
	if to_t.length() <= 10.0:
		velocity = Vector2.ZERO
		patrol_wait_timer = randf_range(0.9, 1.8)
	else:
		var dir: Vector2 = _steer_around_obstacles(to_t.normalized(), 68.0, delta)
		_set_facing(dir)
		velocity = velocity.move_toward(dir * patrol_speed, 680.0 * delta)


func _process_guardia_persecucion(delta: float, player: Node2D) -> void:
	if player == null or not is_instance_valid(player) or player.get("is_dead") == true:
		_enter_state(State.PATRULLA)
		return

	var to_player: Vector2 = player.global_position - global_position
	var dist: float = to_player.length()
	if dist > detection_range * 1.15:
		_enter_state(State.PATRULLA)
		return

	_set_facing(to_player)

	# Cuando Rym entra en el alcance de espada corta (20% más corto que K-Setsúna), prepara su tajo
	if dist <= SWORD_REACH:
		slash_dir = facing_direction
		_enter_state(State.PREPARANDO_TAJO)
		return

	var steer_dir: Vector2 = _steer_around_obstacles(to_player.normalized(), 74.0, delta)
	velocity = velocity.move_toward(steer_dir * move_speed, 760.0 * delta)


func _process_preparando_tajo(delta: float, player: Node2D) -> void:
	velocity = Vector2.ZERO
	state_timer -= delta
	if player != null and is_instance_valid(player) and player.get("is_dead") != true:
		var diff: Vector2 = player.global_position - global_position
		if diff.length_squared() > 1.0:
			slash_dir = diff.normalized()
			_set_facing(slash_dir)

	body_visual.position = Vector2(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5))
	if state_timer <= 0.0:
		_enter_state(State.ATAQUE_TAJO)


func _process_ataque_tajo(delta: float, player: Node2D) -> void:
	state_timer -= delta
	velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)

	if not has_dealt_slash_damage and player != null and is_instance_valid(player) and player.get("is_dead") != true:
		var to_p: Vector2 = player.global_position - global_position
		var dist: float = to_p.length()
		if dist <= SWORD_REACH + 4.0:
			var forward_dot: float = to_p.normalized().dot(slash_dir) if dist > 0.1 else 1.0
			if forward_dot >= 0.15 and player.has_method("take_damage"):
				has_dealt_slash_damage = true
				var inflicted: float = float(player.call("take_damage", attack_damage, global_position))
				damage_inflicted_to_player += inflicted

	if state_timer <= 0.0:
		_enter_state(State.VULNERABLE)


func _process_vulnerable(delta: float) -> void:
	velocity = Vector2.ZERO
	state_timer -= delta
	if state_timer <= 0.0:
		_enter_state(State.GUARDIA_PERSECUCION)


func _trigger_guard_block_effect() -> void:
	blue_sparks_timer = 0.28
	spark_points.clear()
	for _i in range(7):
		var ang: float = facing_direction.angle() + randf_range(-1.1, 1.1)
		spark_points.append(Vector2.from_angle(ang) * randf_range(16.0, 32.0))

	_show_feedback("¡GUARDIA DE ACERO! (0)", Color("#38BDF8"))

	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if player and is_instance_valid(player):
		# Empuja ligeramente hacia atrás a Rym (40 px) y aplica leve screen shake
		var push_dir: Vector2 = (player.global_position - global_position).normalized()
		if push_dir.length_squared() < 0.01:
			push_dir = facing_direction
		if player is CharacterBody2D:
			(player as CharacterBody2D).move_and_collide(push_dir * 40.0)
		if player.has_method("add_camera_shake"):
			player.call("add_camera_shake", 2.8)


func apply_repulsion(source_pos: Vector2, force_mult: float = 1.5) -> void:
	var push_dir: Vector2 = (global_position - source_pos).normalized()
	if push_dir.length_squared() < 0.01:
		push_dir = -facing_direction
	knockback_velocity = push_dir * (KNOCKBACK_FORCE * force_mult)


## Mirada del Prisma (R):
## - Con la guardia arriba: bloquea el 100% del daño (0 daño recibido)
## - Con la guardia baja (Ventana Vulnerable): sufre 45% de su vida máxima (25% si es la variante Corrupta x3)
func apply_true_percent_damage(_default_hp_percent: float, source_pos: Vector2 = Vector2.ZERO) -> void:
	if current_health <= 0.0:
		return

	if is_guard_up:
		_trigger_guard_block_effect()
		return

	var prism_pct: float = 0.25 if is_corrupted_x3 else 0.45
	var dmg: float = max_health * prism_pct
	current_health = maxf(0.0, current_health - dmg)
	hit_flash_timer = 0.18
	_show_feedback("¡MIRADA DEL PRISMA! (-%d%%)" % int(round(prism_pct * 100.0)), Color(0.88, 0.35, 1.0))

	if source_pos != Vector2.ZERO:
		var push_dir: Vector2 = (global_position - source_pos).normalized()
		knockback_velocity = push_dir * KNOCKBACK_FORCE

	if current_health <= 0.001:
		_handle_death()


func take_damage(amount: float, source_pos: Vector2 = Vector2.ZERO, _hit_weak_point: bool = false, knockback_mult: float = 1.0) -> void:
	if current_health <= 0.0:
		return

	# Modo Guardia Activa: bloquea el 100% del daño
	if is_guard_up:
		if current_state == State.PATRULLA:
			_enter_state(State.GUARDIA_PERSECUCION)
		_trigger_guard_block_effect()
		return

	# En Ventana Vulnerable (2.5s): recibe el 100% del daño normal
	current_health = maxf(0.0, current_health - amount)
	hit_flash_timer = 0.15

	if source_pos != Vector2.ZERO:
		var push_dir: Vector2 = (global_position - source_pos).normalized()
		if push_dir.length_squared() < 0.01:
			push_dir = facing_direction
		knockback_velocity = push_dir * (KNOCKBACK_FORCE * knockback_mult)

	if current_health <= 0.001:
		_handle_death()


func _handle_death() -> void:
	current_health = 0.0
	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if player and player.has_method("gain_mananita"):
		# +7.5% de Mananita por enemigo derrotado (Fase 8: recorte del 25% sobre 10%)
		player.call("gain_mananita", 7.5)
	_spawn_healing_orb()
	enemy_defeated.emit(self)
	queue_free()


func _spawn_healing_orb() -> void:
	var max_heal: float = (damage_inflicted_to_player * 0.5) * 0.70
	if max_heal <= 0.001 or ORBE_SCENE == null or get_parent() == null:
		return
	var orb: OrbeCuracion_MobsP1 = ORBE_SCENE.instantiate() as OrbeCuracion_MobsP1
	if orb:
		orb.global_position = global_position
		orb.setup_from_enemy_damage(damage_inflicted_to_player)
		get_parent().call_deferred("add_child", orb)


func _show_feedback(txt: String, col: Color) -> void:
	feedback_text = txt
	feedback_color = col
	feedback_timer = 0.65


func _update_visual_posture() -> void:
	if hit_flash_timer > 0.0:
		body_visual.modulate = Color(1.9, 1.8, 2.0, 1.0)
	else:
		body_visual.modulate = Color.WHITE

	if ice_eyes:
		ice_eyes.position = Vector2(facing_direction.x * 4.5, -42.0 + facing_direction.y * 2.0)

	if sword_pivot:
		if current_state == State.VULNERABLE:
			# Guardia baja: espada caída hacia un costado
			sword_pivot.rotation = facing_direction.angle() + 1.15
			sword_pivot.position = Vector2(0.0, -16.0)
		elif current_state == State.ATAQUE_TAJO:
			sword_pivot.rotation = slash_dir.angle() - 0.65
			sword_pivot.position = slash_dir * 12.0 + Vector2(0.0, -24.0)
		else:
			# Guardia alta frente al torso
			sword_pivot.rotation = facing_direction.angle() - 0.35
			sword_pivot.position = facing_direction * 6.0 + Vector2(0.0, -26.0)


func _draw() -> void:
	# Chispas metálicas azules al bloquear un golpe con la guardia arriba
	if blue_sparks_timer > 0.0:
		var sp_alpha: float = clampf(blue_sparks_timer / 0.28, 0.0, 1.0)
		var shield_origin: Vector2 = facing_direction * 14.0 + Vector2(0.0, -24.0)
		draw_arc(shield_origin, 18.0, facing_direction.angle() - 1.1, facing_direction.angle() + 1.1, 14, Color(0.22, 0.74, 0.98, sp_alpha), 3.0)
		for sp: Vector2 in spark_points:
			draw_line(shield_origin, shield_origin + sp, Color(0.55, 0.90, 1.0, sp_alpha), 2.2)

	# Arco de corte de espada corta (49.6 px) durante ATAQUE_TAJO
	if current_state == State.ATAQUE_TAJO:
		var base_a: float = slash_dir.angle()
		draw_arc(Vector2(0.0, -22.0), SWORD_REACH, base_a - 0.85, base_a + 0.85, 16, Color(0.85, 0.92, 1.0, 0.90), 4.0)

	# Barra de Vida y Barra de Postura/Guardia encima (32x50 px)
	var bar_w: float = 46.0
	var hp_h: float = 5.0
	var guard_h: float = 4.0
	var hp_pos: Vector2 = Vector2(-bar_w * 0.5, -62.0)
	var guard_pos: Vector2 = Vector2(-bar_w * 0.5, -69.0)

	# Fondo y relleno de Vida
	var hp_ratio: float = clampf(current_health / maxf(1.0, max_health), 0.0, 1.0)
	draw_rect(Rect2(hp_pos - Vector2(1, 1), Vector2(bar_w + 2, hp_h + 2)), Color(0.05, 0.05, 0.08, 0.92))
	var hp_col: Color = Color(0.95, 0.20, 0.45) if is_corrupted_x3 else Color(0.88, 0.28, 0.32)
	draw_rect(Rect2(hp_pos, Vector2(bar_w * hp_ratio, hp_h)), hp_col)

	# Fondo y relleno de Guardia / Postura
	draw_rect(Rect2(guard_pos - Vector2(1, 1), Vector2(bar_w + 2, guard_h + 2)), Color(0.05, 0.05, 0.08, 0.92))
	if is_guard_up:
		draw_rect(Rect2(guard_pos, Vector2(bar_w, guard_h)), Color("#38BDF8"))
	else:
		var rec_ratio: float = clampf(1.0 - (state_timer / VULNERABLE_WINDOW_DURATION), 0.0, 1.0)
		draw_rect(Rect2(guard_pos, Vector2(bar_w * rec_ratio, guard_h)), Color("#FACC15"))

	var font: Font = ThemeDB.fallback_font
	if font:
		var title_tag: String = "ESQUELETO CORRUPTO x3" if is_corrupted_x3 else ("GUARDIA ACTIVA" if is_guard_up else "VULNERABLE")
		var tag_col: Color = Color(1.0, 0.35, 0.55, 0.95) if is_corrupted_x3 else (Color("#CBD5E1") if is_guard_up else Color("#FACC15"))
		draw_string(
			font,
			Vector2(-65.0, -73.0),
			title_tag,
			HORIZONTAL_ALIGNMENT_CENTER,
			130.0,
			10,
			tag_col
		)
		if feedback_timer > 0.0:
			draw_string(
				font,
				Vector2(-85.0, -86.0),
				feedback_text,
				HORIZONTAL_ALIGNMENT_CENTER,
				170.0,
				10,
				feedback_color
			)

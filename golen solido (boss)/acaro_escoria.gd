extends CharacterBody2D
class_name AcaroEscoria_JefeP1

## Ácaro de Escoria - Enemigo Básico de Enjambre (Fase 8.1: Velocidad +10%, IA de Intercepción Predictiva y Límite de Velocidad)
## - Vida base 22 HP. Daño por tramo de sala (tope 3.0 HP): Salas 1-3 = 1.0; Salas 4-8 = randi_range(1,2); Sala 9+ = randi_range(1,3).
## - Radio de detección 275 px. IA nueva: si Rym está lejos (> 70 px, alcance medio de K-Setsúna) decide entre correr o
##   enterrarse (viaje subterráneo sin colisión, con rastro de tierra) y emerger saltando; si está cerca (<= 70 px) no se entierra.
## - Velocidad base aumentada un +10% (181.5 px/s)
## - Evasión (8%): Al entrar en el área de corte básico de K-Setsúna, tiene 8% de probabilidad de dar un salto evasivo hacia atrás o a un lado, esquivando el golpe.
## - IA de Intercepción Predictiva y Rodeo (Caza en Manada):
##   * Grupo Perseguidor (~50% de la manada): Persigue directamente player.global_position.
##   * Grupo Interceptor / Flanqueador (~50% de la manada): Calcula predicted_pos = player.global_position + player.velocity * 0.55
##     y suma un desplazamiento perpendicular (flank_side * 95.0) para adelantarse a la trayectoria de Rym y encerrarlo en pinza.
## - Al morir otorga +7.5% de Mananita (recorte del 25%) y orbe con curación ajustada (-30%).

signal enemy_defeated(enemy: AcaroEscoria_JefeP1)

enum State {
	PATRULLA,
	ENJAMBRE,
	PREPARACION,
	EMBESTIDA,
	RECUPERACION,
	ENTERRADO
}

const ORBE_SCENE: PackedScene = preload("res://jefe_piso_1/orbe_curacion.tscn")
const KNOCKBACK_FORCE: float = 85.0
const MAX_AGGRO_RADIUS: float = 275.0
const SWORD_MID_RANGE: float = 70.0
const BURROW_CHANCE: float = 0.45
const BURROW_EVAL_INTERVAL: float = 0.9
const BURROW_SPEED: float = 380.0
const BURROW_MAX_TIME: float = 1.6
const BURROW_EMERGE_DISTANCE: float = 62.0
const BURROW_TRAIL_LIFE: float = 0.55
const PACK_ALERT_RADIUS: float = 180.0
const EVASION_CHANCE: float = 0.08
const INTERCEPT_PREDICTION_TIME: float = 0.22
const INTERCEPT_MAX_LEAD_PX: float = 42.0
const INTERCEPT_PERP_OFFSET: float = 46.0
const LOS_MEMORY_DURATION: float = 2.2
const ESCORIA_8DIR_BASE_DIR: String = "res://assets/sprites/piso 1/acaro_escoria"
const ESCORIA_8DIR_NAMES: Array[String] = [
	"east", "south_east", "south", "south_west",
	"west", "north_west", "north", "north_east"
]

@export_group("Animaciones 8 Direcciones (Escoria)")
@export var use_escoria_8dir_sprites: bool = true
@export var escoria_8dir_scale: Vector2 = Vector2(0.16, 0.16)
@export var escoria_8dir_offset: Vector2 = Vector2(0.0, -14.0)
@export var escoria_walk_fps: float = 10.0
@export var escoria_idle_fps: float = 8.0

static var pack_role_counter: int = 0

@export var entity_rank: String = "Normal"
@export var max_health: float = 22.0
@export var attack_damage: float = 1.0
@export var damage_min: int = 0
@export var damage_max: int = 0
@export var backstab_multiplier: float = 1.8
@export var patrol_speed: float = 58.0
@export var move_speed: float = 181.5
@export var lunge_speed: float = 313.5
@export var detection_range: float = 275.0
@export var attack_range: float = 52.0

var current_health: float = 22.0
var damage_inflicted_to_player: float = 0.0
var current_state: State = State.PATRULLA
var state_timer: float = 0.0
var spawn_position: Vector2 = Vector2.ZERO
var patrol_target: Vector2 = Vector2.ZERO
var patrol_wait_timer: float = 0.0

var facing_direction: Vector2 = Vector2.DOWN
var facing_dir: Vector2 = Vector2.DOWN
var lunge_dir: Vector2 = Vector2.DOWN
var has_hit_on_lunge: bool = false
var hit_flash_timer: float = 0.0
var last_hit_was_backstab: bool = false
var feedback_text: String = ""
var feedback_color: Color = Color.WHITE
var feedback_timer: float = 0.0
var pack_aggro_timer: float = 0.0
var evade_timer: float = 0.0
var evade_velocity: Vector2 = Vector2.ZERO
var knockback_velocity: Vector2 = Vector2.ZERO
var smoothed_player_vel: Vector2 = Vector2.ZERO
var los_grace_timer: float = 0.0
var avoid_side_sign: float = 1.0
var avoid_commit_timer: float = 0.0
var burrow_eval_timer: float = 0.0
var burrow_timer: float = 0.0
var is_burrowed: bool = false
var burrow_saved_layer: int = 0
var burrow_saved_mask: int = 0
var burrow_trail: Array[Dictionary] = []
var burrow_trail_spawn_timer: float = 0.0
var emerge_jump_timer: float = 0.0
var base_assigned_damage: float = 1.0
var burrow_ignored_bodies: Array[PhysicsBody2D] = []

# Rol en la manada: ~50% Grupo Perseguidor (false), ~50% Grupo Interceptor / Flanqueador (true)
var is_flanker: bool = false
var flank_side_sign: float = 1.0
var escoria_8dir_sprite: AnimatedSprite2D = null

@onready var body_visual: Node2D = $BodyVisual
@onready var carapace: Polygon2D = $BodyVisual/Carapace
@onready var dorsal_spot: Polygon2D = $BodyVisual/DorsalSpot
@onready var mandibles: Polygon2D = $BodyVisual/Mandibles


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("basic_enemies")
	add_to_group("swarm_mites")
	add_to_group("rank_normal")
	current_health = max_health
	detection_range = minf(detection_range, MAX_AGGRO_RADIUS)
	spawn_position = global_position

	var role_idx: int = pack_role_counter
	pack_role_counter += 1
	is_flanker = (role_idx % 2 == 1)
	flank_side_sign = 1.0 if (int(floor(float(role_idx) / 2.0)) % 2 == 0) else -1.0

	_pick_new_patrol_target()
	_setup_escoria_8dir_sprite()


func _setup_escoria_8dir_sprite() -> void:
	if not use_escoria_8dir_sprites or body_visual == null:
		return
	var frames: SpriteFrames = SpriteFrames.new()
	var loaded_any: bool = false
	var categories: Array[Dictionary] = [
		{"prefix": "walk", "loop": true, "fps": escoria_walk_fps, "fallback_frames": 8},
		{"prefix": "idle", "loop": true, "fps": escoria_idle_fps, "fallback_frames": 8}
	]

	for cat: Dictionary in categories:
		var prefix: String = str(cat["prefix"])
		var is_loop: bool = bool(cat["loop"])
		var fps_val: float = float(cat["fps"])
		var fallback_n: int = int(cat["fallback_frames"])
		for dir_name: String in ESCORIA_8DIR_NAMES:
			var sheet_path: String = "%s/%s_%s.png" % [ESCORIA_8DIR_BASE_DIR, prefix, dir_name]
			if not ResourceLoader.exists(sheet_path):
				continue
			var tex: Texture2D = load(sheet_path) as Texture2D
			if tex == null:
				continue
			var tex_sz: Vector2 = tex.get_size()
			var frame_count: int = fallback_n
			if tex_sz.y > 1.0:
				frame_count = maxi(1, int(round(tex_sz.x / tex_sz.y)))
			var fw: float = tex_sz.x / float(frame_count)
			var fh: float = tex_sz.y
			var anim_name: StringName = StringName("%s_%s" % [prefix, dir_name])
			frames.add_animation(anim_name)
			frames.set_animation_speed(anim_name, fps_val)
			frames.set_animation_loop(anim_name, is_loop)
			for i in range(frame_count):
				var atlas: AtlasTexture = AtlasTexture.new()
				atlas.atlas = tex
				atlas.region = Rect2(float(i) * fw, 0.0, fw, fh)
				frames.add_frame(anim_name, atlas)
			loaded_any = true

	if not loaded_any:
		return

	escoria_8dir_sprite = AnimatedSprite2D.new()
	escoria_8dir_sprite.name = "Escoria8DirSprite"
	escoria_8dir_sprite.sprite_frames = frames
	escoria_8dir_sprite.centered = true
	escoria_8dir_sprite.position = escoria_8dir_offset
	escoria_8dir_sprite.scale = escoria_8dir_scale
	escoria_8dir_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body_visual.add_child(escoria_8dir_sprite)
	if frames.has_animation(&"idle_south"):
		escoria_8dir_sprite.play(&"idle_south")

	for child in body_visual.get_children():
		if child != escoria_8dir_sprite and child is CanvasItem:
			(child as CanvasItem).visible = false


func _dir_to_8dir_name(dir: Vector2) -> String:
	if dir.length_squared() < 0.0001:
		return "south"
	var sector: int = posmod(int(round(dir.angle() / (PI * 0.25))), 8)
	return ESCORIA_8DIR_NAMES[sector]


func _exit_tree() -> void:
	_clear_burrow_exceptions()


func _pick_new_patrol_target() -> void:
	var angle: float = randf() * TAU
	var dist: float = randf_range(24.0, 65.0)
	patrol_target = spawn_position + Vector2.from_angle(angle) * dist


func _physics_process(delta: float) -> void:
	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
	if feedback_timer > 0.0:
		feedback_timer = maxf(0.0, feedback_timer - delta)
	if pack_aggro_timer > 0.0:
		pack_aggro_timer = maxf(0.0, pack_aggro_timer - delta)

	_update_burrow_trail(delta)
	if evade_timer > 0.0:
		evade_timer = maxf(0.0, evade_timer - delta)
		velocity = evade_velocity.limit_length(950.0)
		evade_velocity = evade_velocity.lerp(Vector2.ZERO, 12.0 * delta)
		move_and_slide()
		_update_orientation_25d()
		queue_redraw()
		return

	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D

	match current_state:
		State.PATRULLA:
			_process_patrulla(delta, player)
		State.ENJAMBRE:
			_process_enjambre(delta, player)
		State.PREPARACION:
			_process_preparacion(delta, player)
		State.EMBESTIDA:
			_process_embestida(delta, player)
		State.RECUPERACION:
			_process_recuperacion(delta)
		State.ENTERRADO:
			_process_enterrado(delta, player)

	if knockback_velocity.length_squared() > 0.5:
		velocity += knockback_velocity
		knockback_velocity = knockback_velocity.lerp(Vector2.ZERO, 14.0 * delta)
	else:
		knockback_velocity = Vector2.ZERO

	velocity = velocity.limit_length(950.0)
	move_and_slide()
	_update_orientation_25d()
	queue_redraw()


func _set_facing(dir: Vector2) -> void:
	if dir.length_squared() > 0.001:
		facing_direction = dir.normalized()
		facing_dir = facing_direction


func _can_see_player(player: Node2D) -> bool:
	if player == null or player.get("is_dead") == true:
		return false

	var limit_radius: float = minf(detection_range, MAX_AGGRO_RADIUS)
	if spawn_position.distance_to(player.global_position) > limit_radius:
		return false
	if global_position.distance_to(player.global_position) > limit_radius:
		return false

	var space_state: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
		global_position + Vector2(0.0, -8.0),
		player.global_position + Vector2(0.0, -8.0)
	)
	query.exclude = [get_rid()]
	var result: Dictionary = space_state.intersect_ray(query)
	if not result.is_empty():
		var collider: Object = result.get("collider")
		if collider is StaticBody2D:
			return false

	return true


func _process_patrulla(delta: float, player: Node2D) -> void:
	if _can_see_player(player):
		current_state = State.ENJAMBRE
		_alert_nearby_pack()
		return

	if patrol_wait_timer > 0.0:
		patrol_wait_timer -= delta
		velocity = Vector2.ZERO
		if patrol_wait_timer <= 0.0:
			_pick_new_patrol_target()
		return

	var to_target: Vector2 = patrol_target - global_position
	if to_target.length() <= 8.0:
		velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
		patrol_wait_timer = randf_range(0.8, 1.5)
	else:
		var dir: Vector2 = _steer_around_obstacles(to_target.normalized(), 64.0, delta)
		_set_facing(dir)
		velocity = velocity.move_toward(dir * patrol_speed, 620.0 * delta)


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
		or _ray_hits_obstacle((base_dir + perp * 0.20).normalized(), probe_dist * 0.85)
		or _ray_hits_obstacle((base_dir - perp * 0.20).normalized(), probe_dist * 0.85)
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


func _alert_nearby_pack() -> void:
	for node in get_tree().get_nodes_in_group("swarm_mites"):
		if is_instance_valid(node) and node != self and node is AcaroEscoria_JefeP1:
			var other: AcaroEscoria_JefeP1 = node as AcaroEscoria_JefeP1
			if global_position.distance_to(other.global_position) <= PACK_ALERT_RADIUS:
				other.receive_pack_alert()


func receive_pack_alert() -> void:
	pack_aggro_timer = 4.0
	if current_state == State.PATRULLA:
		current_state = State.ENJAMBRE


func _count_active_chasing_mites() -> int:
	var count: int = 0
	for node in get_tree().get_nodes_in_group("swarm_mites"):
		if is_instance_valid(node) and node is AcaroEscoria_JefeP1:
			var m: AcaroEscoria_JefeP1 = node as AcaroEscoria_JefeP1
			if m.current_state != State.PATRULLA:
				count += 1
	return count


func _process_enjambre(delta: float, player: Node2D) -> void:
	if player == null or player.get("is_dead") == true:
		current_state = State.PATRULLA
		patrol_target = spawn_position
		smoothed_player_vel = Vector2.ZERO
		return

	if _can_see_player(player):
		los_grace_timer = LOS_MEMORY_DURATION
	else:
		los_grace_timer = maxf(0.0, los_grace_timer - delta)

	if pack_aggro_timer <= 0.0 and los_grace_timer <= 0.0:
		current_state = State.PATRULLA
		patrol_target = spawn_position
		smoothed_player_vel = Vector2.ZERO
		return

	var to_player: Vector2 = player.global_position - global_position
	var dist: float = to_player.length()
	if dist <= attack_range:
		current_state = State.PREPARACION
		state_timer = 0.28
		lunge_dir = to_player.normalized() if dist > 0.1 else facing_direction
		_set_facing(lunge_dir)
		velocity = Vector2.ZERO
		return

	var direct_to_player_dir: Vector2 = to_player.normalized()
	var target_world_pos: Vector2 = player.global_position

	# Lejos (> 70.0 px, fuera del alcance medio de K-Setsúna): decide probabilísticamente entre correr o enterrarse.
	# Cerca (<= 70.0 px): NO se entierra y combate cuerpo a cuerpo; si Rym vuelve a alejarse, reevalúa.
	if dist <= SWORD_MID_RANGE:
		burrow_eval_timer = 0.0
	else:
		burrow_eval_timer = maxf(0.0, burrow_eval_timer - delta)
		if dist > attack_range and burrow_eval_timer <= 0.0:
			burrow_eval_timer = BURROW_EVAL_INTERVAL
			if randf() < BURROW_CHANCE:
				_start_burrow(player)
				return

	# Predicción suave + flanqueo estable basado SIEMPRE en direct_to_player_dir
	# (evita giros bruscos de 90-180° o tirones repentinos hacia arriba cuando Rym cambia de dirección o se detiene)
	var raw_player_vel: Vector2 = Vector2.ZERO
	if player is CharacterBody2D:
		raw_player_vel = (player as CharacterBody2D).velocity
	smoothed_player_vel = smoothed_player_vel.lerp(raw_player_vel, minf(1.0, 5.5 * delta))

	if is_flanker and dist > attack_range * 1.45 and _count_active_chasing_mites() >= 2:
		var lead_vec: Vector2 = (smoothed_player_vel * INTERCEPT_PREDICTION_TIME).limit_length(INTERCEPT_MAX_LEAD_PX)
		var predicted_pos: Vector2 = player.global_position + lead_vec
		var stable_flank: Vector2 = Vector2(-direct_to_player_dir.y, direct_to_player_dir.x) * flank_side_sign
		var pincer_scale: float = clampf((dist - attack_range * 1.2) / 150.0, 0.0, 1.0)
		target_world_pos = predicted_pos + (stable_flank * INTERCEPT_PERP_OFFSET * pincer_scale)

	var desired_dir: Vector2 = (target_world_pos - global_position).normalized()
	if desired_dir.length_squared() < 0.01:
		desired_dir = direct_to_player_dir

	var separation: Vector2 = _compute_swarm_separation()
	var combined_dir: Vector2 = (desired_dir + separation * 0.45).normalized()
	if combined_dir.length_squared() < 0.01:
		combined_dir = direct_to_player_dir

	var steer_dir: Vector2 = _steer_around_obstacles(combined_dir, 68.0, delta)
	_set_facing(direct_to_player_dir)
	velocity = velocity.move_toward(steer_dir * move_speed, 760.0 * delta)


func _clear_burrow_exceptions() -> void:
	for pb: PhysicsBody2D in burrow_ignored_bodies:
		if pb != null and is_instance_valid(pb):
			remove_collision_exception_with(pb)
	burrow_ignored_bodies.clear()


func _start_burrow(player: Node2D = null) -> void:
	current_state = State.ENTERRADO
	is_burrowed = true
	burrow_timer = BURROW_MAX_TIME
	burrow_trail_spawn_timer = 0.0
	burrow_saved_layer = collision_layer
	burrow_saved_mask = collision_mask
	collision_layer = 0
	_clear_burrow_exceptions()
	if player != null and is_instance_valid(player) and player is PhysicsBody2D:
		var p_body: PhysicsBody2D = player as PhysicsBody2D
		add_collision_exception_with(p_body)
		burrow_ignored_bodies.append(p_body)
	if body_visual:
		body_visual.visible = false
	feedback_text = "¡SE ENTIERRA!"
	feedback_color = Color(0.72, 0.5, 0.28)
	feedback_timer = 0.5


func _process_enterrado(delta: float, player: Node2D) -> void:
	burrow_timer -= delta
	if player == null or not is_instance_valid(player) or player.get("is_dead") == true:
		_emerge_from_burrow(Vector2.ZERO, false)
		current_state = State.PATRULLA
		patrol_target = spawn_position
		return
	var to_p: Vector2 = player.global_position - global_position
	var d: float = to_p.length()
	if d <= BURROW_EMERGE_DISTANCE or burrow_timer <= 0.0:
		_emerge_from_burrow(to_p, true)
		return
	var steer_u: Vector2 = _steer_around_obstacles(to_p.normalized(), 56.0, delta)
	_set_facing(to_p.normalized())
	velocity = steer_u * BURROW_SPEED
	burrow_trail_spawn_timer -= delta
	if burrow_trail_spawn_timer <= 0.0:
		burrow_trail_spawn_timer = 0.03
		burrow_trail.append({"pos": global_position + Vector2(randf_range(-6.0, 6.0), randf_range(-3.0, 5.0)), "life": BURROW_TRAIL_LIFE, "size": randf_range(2.5, 5.5)})


func _emerge_from_burrow(to_p: Vector2, jump: bool) -> void:
	is_burrowed = false
	_clear_burrow_exceptions()
	collision_layer = burrow_saved_layer
	collision_mask = burrow_saved_mask
	if body_visual:
		body_visual.visible = true
		body_visual.position = Vector2.ZERO
	velocity = Vector2.ZERO
	if jump:
		lunge_dir = to_p.normalized() if to_p.length_squared() > 0.01 else facing_direction
		_set_facing(lunge_dir)
		current_state = State.EMBESTIDA
		state_timer = 0.22
		emerge_jump_timer = 0.22
		has_hit_on_lunge = false
		feedback_text = "¡SALTO!"
		feedback_color = Color(0.95, 0.68, 0.34)
		feedback_timer = 0.42
		for _i in range(8):
			burrow_trail.append({"pos": global_position + Vector2(randf_range(-10.0, 10.0), randf_range(-6.0, 6.0)), "life": BURROW_TRAIL_LIFE, "size": randf_range(3.0, 6.0)})
	else:
		current_state = State.ENJAMBRE


func _update_burrow_trail(delta: float) -> void:
	if emerge_jump_timer > 0.0:
		emerge_jump_timer = maxf(0.0, emerge_jump_timer - delta)
		if body_visual and current_state == State.EMBESTIDA:
			var t_j: float = clampf(1.0 - (emerge_jump_timer / 0.22), 0.0, 1.0)
			body_visual.position = Vector2(0.0, -sin(t_j * PI) * 18.0)
		elif body_visual and current_state != State.PREPARACION:
			body_visual.position = Vector2.ZERO
	for i in range(burrow_trail.size() - 1, -1, -1):
		var e: Dictionary = burrow_trail[i]
		var life: float = float(e["life"]) - delta
		if life <= 0.0:
			burrow_trail.remove_at(i)
		else:
			e["life"] = life


func _roll_attack_damage() -> float:
	var hi: int = maxi(damage_min, damage_max)
	if hi <= 0:
		return attack_damage
	var lo: int = maxi(1, mini(damage_min, damage_max))
	var mult: float = attack_damage / maxf(1.0, base_assigned_damage)
	return float(clampi(randi_range(lo, hi), 1, 3)) * mult


func _compute_swarm_separation() -> Vector2:
	var push: Vector2 = Vector2.ZERO
	for node in get_tree().get_nodes_in_group("swarm_mites"):
		if is_instance_valid(node) and node != self and node is Node2D:
			var diff: Vector2 = global_position - node.global_position
			var d: float = diff.length()
			if d > 0.1 and d < 42.0:
				push += diff.normalized() * ((42.0 - d) / 42.0)
	return push


func _process_preparacion(delta: float, _player: Node2D) -> void:
	velocity = Vector2.ZERO
	state_timer -= delta
	body_visual.position = Vector2(randf_range(-2.0, 2.0), randf_range(-2.0, 2.0))
	if state_timer <= 0.0:
		body_visual.position = Vector2.ZERO
		current_state = State.EMBESTIDA
		state_timer = 0.16
		has_hit_on_lunge = false


func _process_embestida(delta: float, player: Node2D) -> void:
	state_timer -= delta
	velocity = lunge_dir * lunge_speed

	if not has_hit_on_lunge and player and player.get("is_dead") != true:
		if global_position.distance_to(player.global_position) <= 26.0:
			if player.has_method("take_damage"):
				has_hit_on_lunge = true
				var inflicted: float = float(player.call("take_damage", _roll_attack_damage(), global_position))
				damage_inflicted_to_player += inflicted

	if state_timer <= 0.0:
		current_state = State.RECUPERACION
		state_timer = 0.45


func _process_recuperacion(delta: float) -> void:
	state_timer -= delta
	velocity = velocity.move_toward(Vector2.ZERO, 950.0 * delta)
	if state_timer <= 0.0:
		current_state = State.ENJAMBRE


func is_attack_from_behind(source_pos: Vector2) -> bool:
	if source_pos == Vector2.ZERO:
		return false
	var to_attacker: Vector2 = (source_pos - global_position).normalized()
	var back_dir: Vector2 = -facing_direction.normalized()
	return to_attacker.dot(back_dir) >= 0.28


## Evasión (8%): al entrar en el área de corte básico de K-Setsúna, 8% de probabilidad de dar un salto evasivo
func try_evade_basic_slash(source_pos: Vector2) -> bool:
	if current_health <= 0.0 or evade_timer > 0.0 or is_burrowed:
		return false
	if randf() < EVASION_CHANCE:
		var away_dir: Vector2 = (global_position - source_pos).normalized()
		if away_dir.length_squared() < 0.01:
			away_dir = -facing_direction
		var side_dir: Vector2 = Vector2(-away_dir.y, away_dir.x) * (1.0 if randf() < 0.5 else -1.0)
		var jump_dir: Vector2 = (away_dir * 0.75 + side_dir * 0.65).normalized()
		evade_velocity = jump_dir * 320.0
		evade_timer = 0.16
		feedback_text = "¡ESQUIVA!"
		feedback_color = Color("#38BDF8")
		feedback_timer = 0.60
		return true
	return false


func apply_repulsion(source_pos: Vector2, force_mult: float = 1.5) -> void:
	if is_burrowed:
		return
	var push_dir: Vector2 = (global_position - source_pos).normalized()
	if push_dir.length_squared() < 0.01:
		push_dir = -facing_direction
	knockback_velocity = push_dir * (KNOCKBACK_FORCE * force_mult)
	if current_state == State.PREPARACION or current_state == State.EMBESTIDA:
		body_visual.position = Vector2.ZERO
		current_state = State.RECUPERACION
		state_timer = 0.50


func apply_true_percent_damage(hp_percent: float, source_pos: Vector2 = Vector2.ZERO) -> void:
	if current_health <= 0.0 or is_burrowed:
		return
	var dmg: float = max_health * hp_percent
	current_health = maxf(0.0, current_health - dmg)
	hit_flash_timer = 0.16
	if source_pos != Vector2.ZERO:
		var push_dir: Vector2 = (global_position - source_pos).normalized()
		knockback_velocity = push_dir * KNOCKBACK_FORCE
	if current_health <= 0.001:
		_handle_death()


func take_damage(amount: float, source_pos: Vector2 = Vector2.ZERO, force_backstab: bool = false, knockback_mult: float = 1.0) -> void:
	if current_health <= 0.0 or is_burrowed:
		return

	var backstab: bool = force_backstab or is_attack_from_behind(source_pos)
	last_hit_was_backstab = backstab
	if backstab:
		feedback_text = "¡ESPALDA!"
		feedback_color = Color(0.85, 0.35, 1.0, 0.95)
		feedback_timer = 0.55

	var final_damage: float = amount * backstab_multiplier if backstab else amount
	current_health = maxf(0.0, current_health - final_damage)
	hit_flash_timer = 0.14
	receive_pack_alert()
	_alert_nearby_pack()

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
		player.call("gain_mananita", 7.5)
	_spawn_healing_orb()
	enemy_defeated.emit(self)
	queue_free()


func _spawn_healing_orb() -> void:
	var max_heal: float = (damage_inflicted_to_player * 0.5) * 0.70
	if max_heal <= 0.001 or ORBE_SCENE == null or get_parent() == null:
		return
	var orb: OrbeCuracion_JefeP1 = ORBE_SCENE.instantiate() as OrbeCuracion_JefeP1
	if orb:
		orb.global_position = global_position
		orb.setup_from_enemy_damage(damage_inflicted_to_player)
		get_parent().call_deferred("add_child", orb)


func _update_orientation_25d() -> void:
	if hit_flash_timer > 0.0:
		body_visual.modulate = Color(1.9, 1.5, 1.9, 1.0)
	elif evade_timer > 0.0:
		body_visual.modulate = Color(0.55, 0.95, 1.0, 0.85)
	else:
		body_visual.modulate = Color.WHITE

	if escoria_8dir_sprite != null and escoria_8dir_sprite.sprite_frames != null:
		var dir_name: String = _dir_to_8dir_name(facing_direction)
		var is_moving: bool = velocity.length_squared() > 16.0 or current_state == State.EMBESTIDA
		var prefix: String = "walk" if is_moving else "idle"
		var target_anim: StringName = StringName("%s_%s" % [prefix, dir_name])
		if escoria_8dir_sprite.sprite_frames.has_animation(target_anim):
			if escoria_8dir_sprite.animation != target_anim or not escoria_8dir_sprite.is_playing():
				escoria_8dir_sprite.play(target_anim)
			escoria_8dir_sprite.speed_scale = 1.35 if current_state == State.EMBESTIDA else 1.0
		return

	var norm_dir: Vector2 = facing_direction.normalized()
	if mandibles:
		mandibles.position = norm_dir * 10.0 + Vector2(0.0, -10.0)
		mandibles.rotation = norm_dir.angle()
	if dorsal_spot:
		dorsal_spot.position = -norm_dir * 7.0 + Vector2(0.0, -14.0)


func _draw() -> void:
	for trail_pt: Dictionary in burrow_trail:
		var k: float = clampf(float(trail_pt["life"]) / BURROW_TRAIL_LIFE, 0.0, 1.0)
		draw_circle(to_local(trail_pt["pos"] as Vector2), float(trail_pt["size"]) * (0.6 + 0.4 * k), Color(0.36, 0.26, 0.17, 0.85 * k))
	if is_burrowed:
		draw_circle(Vector2(0.0, 2.0), 9.0, Color(0.30, 0.21, 0.14, 0.9))
		draw_arc(Vector2(0.0, 2.0), 13.0, 0.0, TAU, 16, Color(0.52, 0.40, 0.26, 0.7), 2.0)
		return
	if current_state == State.PREPARACION:
		draw_line(Vector2(0, -8), lunge_dir * 42.0, Color(1.0, 0.25, 0.35, 0.75), 2.0)

	var bar_w: float = 30.0
	var bar_h: float = 4.0
	var bar_pos: Vector2 = Vector2(-bar_w * 0.5, -34.0)
	var ratio: float = clampf(current_health / maxf(1.0, max_health), 0.0, 1.0)
	draw_rect(Rect2(bar_pos - Vector2(1, 1), Vector2(bar_w + 2, bar_h + 2)), Color(0.05, 0.05, 0.08, 0.85))
	draw_rect(Rect2(bar_pos, Vector2(bar_w * ratio, bar_h)), Color(0.92, 0.25, 0.42))

	if feedback_timer > 0.0 and not feedback_text.is_empty():
		var font: Font = ThemeDB.fallback_font
		if font:
			draw_string(
				font,
				Vector2(-42.0, -40.0),
				feedback_text,
				HORIZONTAL_ALIGNMENT_CENTER,
				84.0,
				10,
				feedback_color
			)

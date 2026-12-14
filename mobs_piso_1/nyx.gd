extends CharacterBody2D
class_name Nyx_MobsP1

## Nyx_MobsP1 — Mob Ágil del Piso 1 (Clasificación: Raro, 50 HP)
## - Silueta rápida estilo XLR8 en tono esmeralda, con navegación y rodeo de obstáculos del Piso 1.
## - Aura verde tipo linterna (PointLight2D con textura radial suave + halo emisivo) que sigue a Nyx_MobsP1.
## - Dispara cada 3.0s desde sus brazos 2 cristales en forma de flecha de esmeralda con alcance amplio
##   igual al rango de ataque de Charky * 1.2 (700.0 * 1.2 = 840.0 px).
## - Al llegar cerca del jugador, cada flecha se divide en 8 fragmentos en una zona expansiva hasta
##   el 75% del radio de la onda expansiva del Rey Gólem (236.25 px).
## - Si Rym se acerca a distancia media (comparable al rango normal de los Gólems base), Nyx_MobsP1 huye
##   alejándose del jugador y su intervalo entre ataques se vuelve más lento (5.0s).

signal nyx_defeated(mob: Nyx_MobsP1)
signal crystal_volley_fired(arrows: Array)
signal flee_state_changed(is_fleeing: bool)

enum State {
	PATRULLA,
	ACECHO,
	HUIDA,
	TELEGRAPH_SHOT
}

const NYX_ARROW_SCRIPT: GDScript = preload("res://mobs_piso_1/nyx_crystal_arrow.gd")
const ORBE_SCENE: PackedScene = preload("res://mobs_piso_1/orbe_curacion.tscn")
const CHARKY_BASE_RANGE: float = 700.0
const GOLEM_MEDIUM_RANGE: float = 190.0
const KNOCKBACK_FORCE: float = 105.0

@export var entity_rank: String = "Raro"
@export var elevation_level: int = 0
@export var max_health: float = 50.0
@export var patrol_speed: float = 95.0
@export var move_speed: float = 192.0
@export var flee_speed: float = 242.0
@export var attack_range: float = CHARKY_BASE_RANGE * 1.2 * 0.75 # 630.0 px (-25% sobre 840.0 px)
@export var flee_trigger_range: float = GOLEM_MEDIUM_RANGE # Distancia media tipo Gólem base
@export var attack_interval_normal: float = 3.5 # +0.5s sobre 3.0s base
@export var attack_interval_close: float = 5.5  # +0.5s sobre 5.0s en huida/distancia media
@export var telegraph_duration: float = 0.36
@export var arrow_speed: float = 460.0
@export var arrow_damage: float = 5.0
@export var fragment_damage: float = 4.0

var current_health: float = 50.0
var damage_inflicted_to_player: float = 0.0
var current_state: State = State.PATRULLA
var is_fleeing: bool = false
var shot_cooldown: float = 1.4
var telegraph_timer: float = 0.0

var spawn_position: Vector2 = Vector2.ZERO
var patrol_target: Vector2 = Vector2.ZERO
var patrol_wait_timer: float = 0.5
var facing_direction: Vector2 = Vector2.DOWN
var facing_dir: Vector2 = Vector2.DOWN
var aim_dir: Vector2 = Vector2.RIGHT
var hit_flash_timer: float = 0.0
var anim_time: float = 0.0
var knockback_velocity: Vector2 = Vector2.ZERO
var avoid_side_sign: float = 1.0
var avoid_commit_timer: float = 0.0
var speed_trail: Array[Dictionary] = []

const NYX_8DIR_BASE_DIR: String = "res://assets/sprites/piso 1/nyx"
const NYX_8DIR_NAMES: Array[String] = [
	"east", "south_east", "south", "south_west",
	"west", "north_west", "north", "north_east"
]

@export_group("Animaciones 8 Direcciones (Nyx)")
@export var use_nyx_8dir_sprites: bool = true
@export var nyx_8dir_scale: Vector2 = Vector2(1.05, 1.05)
@export var nyx_8dir_offset: Vector2 = Vector2(0.0, -22.0)
@export var nyx_walk_fps: float = 10.0
@export var nyx_idle_fps: float = 8.0

@onready var body_visual: Node2D = $BodyVisual
var nyx_8dir_sprite: AnimatedSprite2D = null
@onready var lantern_light: PointLight2D = get_node_or_null("LanternLight") as PointLight2D


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("nyx_mobs")
	add_to_group("rank_raro")
	current_health = max_health
	spawn_position = global_position
	_pick_patrol_target()
	_setup_lantern_aura_light()
	_setup_nyx_8dir_sprite()


func _setup_nyx_8dir_sprite() -> void:
	if not use_nyx_8dir_sprites or body_visual == null:
		return
	var frames: SpriteFrames = SpriteFrames.new()
	var loaded_any: bool = false
	var categories: Array[Dictionary] = [
		{"prefix": "walk", "loop": true, "fps": nyx_walk_fps, "fallback_frames": 8},
		{"prefix": "idle", "loop": true, "fps": nyx_idle_fps, "fallback_frames": 8}
	]

	for cat: Dictionary in categories:
		var prefix: String = str(cat["prefix"])
		var is_loop: bool = bool(cat["loop"])
		var fps_val: float = float(cat["fps"])
		var fallback_n: int = int(cat["fallback_frames"])
		for dir_name: String in NYX_8DIR_NAMES:
			var sheet_path: String = "%s/%s_%s.png" % [NYX_8DIR_BASE_DIR, prefix, dir_name]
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

	nyx_8dir_sprite = AnimatedSprite2D.new()
	nyx_8dir_sprite.name = "Nyx8DirSprite"
	nyx_8dir_sprite.sprite_frames = frames
	nyx_8dir_sprite.centered = true
	nyx_8dir_sprite.position = nyx_8dir_offset
	nyx_8dir_sprite.scale = nyx_8dir_scale
	nyx_8dir_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body_visual.add_child(nyx_8dir_sprite)
	if frames.has_animation(&"idle_south"):
		nyx_8dir_sprite.play(&"idle_south")

	for child in body_visual.get_children():
		if child != nyx_8dir_sprite and child is CanvasItem:
			(child as CanvasItem).visible = false


func _dir_to_8dir_name(dir: Vector2) -> String:
	if dir.length_squared() < 0.0001:
		return "south"
	var sector: int = posmod(int(round(dir.angle() / (PI * 0.25))), 8)
	return NYX_8DIR_NAMES[sector]


func configure_nyx(elev: int = 0, hp_mult: float = 1.0) -> void:
	elevation_level = clampi(elev, 0, 1)
	max_health = round(50.0 * hp_mult)
	current_health = max_health


func _setup_lantern_aura_light() -> void:
	if lantern_light == null:
		lantern_light = PointLight2D.new()
		lantern_light.name = "LanternLight"
		add_child(lantern_light)
	lantern_light.position = Vector2(0.0, -14.0)
	lantern_light.color = Color(0.18, 1.0, 0.58, 1.0)
	lantern_light.energy = 1.55
	lantern_light.texture_scale = 2.6
	lantern_light.blend_mode = PointLight2D.BLEND_MODE_ADD
	lantern_light.range_z_min = -100
	lantern_light.range_z_max = 100

	var grad_tex: GradientTexture2D = GradientTexture2D.new()
	grad_tex.width = 160
	grad_tex.height = 160
	grad_tex.fill = GradientTexture2D.FILL_RADIAL
	grad_tex.fill_from = Vector2(0.5, 0.5)
	grad_tex.fill_to = Vector2(0.5, 0.0)
	var grad: Gradient = Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.65, 1.0, 0.82, 1.0),
		Color(0.14, 0.96, 0.52, 0.58),
		Color(0.06, 0.64, 0.34, 0.16),
		Color(0.0, 0.0, 0.0, 0.0)
	])
	grad.offsets = PackedFloat32Array([0.0, 0.32, 0.68, 1.0])
	grad_tex.gradient = grad
	lantern_light.texture = grad_tex


func _pick_patrol_target() -> void:
	var ang: float = randf() * TAU
	patrol_target = spawn_position + Vector2.from_angle(ang) * randf_range(55.0, 130.0)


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
		or _ray_hits_obstacle((base_dir + perp * 0.26).normalized(), probe_dist * 0.85)
		or _ray_hits_obstacle((base_dir - perp * 0.26).normalized(), probe_dist * 0.85)
		or is_on_wall()
	)
	if not blocked:
		return base_dir

	var angles_deg: Array[float] = [32.0, 62.0, 90.0, 120.0, 148.0]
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


func _get_active_attack_interval() -> float:
	return attack_interval_close if is_fleeing else attack_interval_normal


func _physics_process(delta: float) -> void:
	anim_time += delta
	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
	if shot_cooldown > 0.0:
		shot_cooldown = maxf(0.0, shot_cooldown - delta)

	if lantern_light != null and is_instance_valid(lantern_light):
		lantern_light.energy = 1.45 + 0.22 * sin(anim_time * 4.2)

	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	var valid_target: bool = (
		player != null
		and is_instance_valid(player)
		and player.get("is_dead") != true
		and int(player.get("current_elevation")) == elevation_level
	)
	var target: Node2D = player if valid_target else null

	# Evaluar si Rym está a distancia media/cercana (rango comparable al de Gólems base)
	var should_flee: bool = false
	if target != null:
		var dist_p: float = global_position.distance_to(target.global_position)
		should_flee = dist_p <= flee_trigger_range
	if should_flee != is_fleeing:
		is_fleeing = should_flee
		flee_state_changed.emit(is_fleeing)
		if is_fleeing and shot_cooldown < attack_interval_close * 0.65:
			# Al pasar a modo huida, su cadencia se ralentiza hacia 5.0s
			shot_cooldown = minf(attack_interval_close, shot_cooldown + (attack_interval_close - attack_interval_normal))

	match current_state:
		State.PATRULLA:
			_process_patrulla(delta, target)
		State.ACECHO:
			_process_acecho(delta, target)
		State.HUIDA:
			_process_huida(delta, target)
		State.TELEGRAPH_SHOT:
			_process_telegraph_shot(delta, target)

	if knockback_velocity.length_squared() > 0.5:
		velocity += knockback_velocity
		knockback_velocity = knockback_velocity.lerp(Vector2.ZERO, 12.0 * delta)
	else:
		knockback_velocity = Vector2.ZERO

	velocity = velocity.limit_length(520.0)
	move_and_slide()
	_update_speed_trail(delta)
	_update_visuals()
	queue_redraw()


func _process_patrulla(delta: float, player: Node2D) -> void:
	if player != null and global_position.distance_to(player.global_position) <= attack_range:
		current_state = State.HUIDA if is_fleeing else State.ACECHO
		return

	if patrol_wait_timer > 0.0:
		patrol_wait_timer -= delta
		velocity = velocity.move_toward(Vector2.ZERO, 620.0 * delta)
		if patrol_wait_timer <= 0.0:
			_pick_patrol_target()
		return

	var to_t: Vector2 = patrol_target - global_position
	if to_t.length() <= 16.0:
		velocity = velocity.move_toward(Vector2.ZERO, 620.0 * delta)
		patrol_wait_timer = randf_range(0.55, 1.15)
	else:
		var steer: Vector2 = _steer_around_obstacles(to_t.normalized(), 68.0, delta)
		_set_facing(steer)
		velocity = velocity.move_toward(steer * patrol_speed, 700.0 * delta)


func _process_acecho(delta: float, player: Node2D) -> void:
	if player == null:
		current_state = State.PATRULLA
		return

	var to_p: Vector2 = player.global_position - global_position
	var dist: float = to_p.length()
	if dist > attack_range * 1.15:
		current_state = State.PATRULLA
		return
	if is_fleeing:
		current_state = State.HUIDA
		return

	var dir_to_p: Vector2 = to_p.normalized() if dist > 0.001 else Vector2.DOWN
	_set_facing(dir_to_p)

	if dist <= attack_range and shot_cooldown <= 0.0:
		_begin_telegraph_shot(dir_to_p)
		return

	# Movimiento ágil: orbitar rápido a distancia media-larga manteniendo visibilidad y evitando obstáculos
	var desired: Vector2 = Vector2.ZERO
	if dist > attack_range * 0.80:
		desired = dir_to_p
	else:
		var strafe_dir: Vector2 = Vector2(-dir_to_p.y, dir_to_p.x) * avoid_side_sign
		desired = (strafe_dir * 0.88 + dir_to_p * 0.12).normalized()

	var steer: Vector2 = _steer_around_obstacles(desired, 72.0, delta)
	velocity = velocity.move_toward(steer * move_speed, 860.0 * delta)


func _process_huida(delta: float, player: Node2D) -> void:
	if player == null:
		current_state = State.PATRULLA
		return

	var to_p: Vector2 = player.global_position - global_position
	var dist: float = to_p.length()
	if not is_fleeing and dist > flee_trigger_range * 1.18:
		current_state = State.ACECHO
		return

	var away_dir: Vector2 = (-to_p).normalized() if dist > 0.001 else Vector2.UP
	var steer_away: Vector2 = _steer_around_obstacles(away_dir, 82.0, delta)
	_set_facing(steer_away)
	velocity = velocity.move_toward(steer_away * flee_speed, 980.0 * delta)

	# Aún puede disparar mientras se aleja, pero más lento (cada 5.0s)
	if dist <= attack_range and shot_cooldown <= 0.0:
		_begin_telegraph_shot(to_p.normalized() if dist > 0.001 else Vector2.DOWN)


func _begin_telegraph_shot(dir_to_p: Vector2) -> void:
	aim_dir = dir_to_p.normalized() if dir_to_p.length_squared() > 0.001 else facing_direction
	_set_facing(aim_dir)
	telegraph_timer = telegraph_duration
	current_state = State.TELEGRAPH_SHOT


func _process_telegraph_shot(delta: float, player: Node2D) -> void:
	telegraph_timer -= delta
	if player != null:
		var to_p: Vector2 = player.global_position - global_position
		if to_p.length_squared() > 0.001:
			aim_dir = to_p.normalized()
			_set_facing(aim_dir)
		if is_fleeing:
			# Retrocede ligeramente mientras carga los dos cristales en los brazos
			var back_steer: Vector2 = _steer_around_obstacles(-aim_dir, 72.0, delta)
			velocity = velocity.move_toward(back_steer * (flee_speed * 0.55), 760.0 * delta)
		else:
			velocity = velocity.move_toward(Vector2.ZERO, 760.0 * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, 760.0 * delta)

	if telegraph_timer <= 0.0:
		_fire_dual_crystal_arrows(player)
		shot_cooldown = _get_active_attack_interval()
		current_state = State.HUIDA if is_fleeing else State.ACECHO


func _fire_dual_crystal_arrows(player: Node2D) -> void:
	if get_parent() == null or NYX_ARROW_SCRIPT == null:
		return
	var target_pos: Vector2 = player.global_position if player != null else (global_position + aim_dir * 320.0)
	var dir_main: Vector2 = (target_pos - global_position).normalized()
	if dir_main.length_squared() < 0.001:
		dir_main = aim_dir
	var side_vec: Vector2 = Vector2(-dir_main.y, dir_main.x)

	var fired_list: Array = []
	# Lanza 2 cristales en forma de flecha de esmeralda desde ambos brazos
	for arm_sign: float in [-1.0, 1.0]:
		var arrow: Area2D = Area2D.new()
		arrow.set_script(NYX_ARROW_SCRIPT)
		var spawn_origin: Vector2 = global_position + Vector2(0.0, -14.0) + side_vec * (18.0 * arm_sign) + dir_main * 10.0
		var slight_spread: Vector2 = dir_main.rotated(deg_to_rad(5.5 * arm_sign))
		var target_arm: Vector2 = target_pos + side_vec * (26.0 * arm_sign)
		arrow.global_position = spawn_origin
		arrow.call(
			"setup_arrow",
			slight_spread,
			target_arm,
			arrow_damage,
			fragment_damage,
			arrow_speed,
			attack_range,
			elevation_level,
			self
		)
		get_parent().add_child(arrow)
		fired_list.append(arrow)

	if not fired_list.is_empty():
		crystal_volley_fired.emit(fired_list)


func _update_speed_trail(delta: float) -> void:
	for i in range(speed_trail.size() - 1, -1, -1):
		var t: float = float(speed_trail[i]["t"]) - delta
		if t <= 0.0:
			speed_trail.remove_at(i)
		else:
			speed_trail[i]["t"] = t
	if velocity.length() >= 135.0 and speed_trail.size() < 6:
		speed_trail.append({
			"pos": global_position,
			"t": 0.16
		})


func _update_visuals() -> void:
	if body_visual == null:
		return
	if hit_flash_timer > 0.0:
		body_visual.modulate = Color(1.9, 2.0, 1.9, 1.0)
	elif current_state == State.TELEGRAPH_SHOT:
		body_visual.modulate = Color(0.85, 1.35, 1.05, 1.0)
	else:
		body_visual.modulate = Color.WHITE

	if nyx_8dir_sprite != null and nyx_8dir_sprite.sprite_frames != null:
		var dir_name: String = _dir_to_8dir_name(facing_direction)
		var is_moving: bool = velocity.length_squared() > 16.0
		var prefix: String = "walk" if is_moving else "idle"
		var target_anim: StringName = StringName("%s_%s" % [prefix, dir_name])
		if nyx_8dir_sprite.sprite_frames.has_animation(target_anim):
			if nyx_8dir_sprite.animation != target_anim or not nyx_8dir_sprite.is_playing():
				nyx_8dir_sprite.play(target_anim)


func take_damage(amount: float, attacker_pos: Vector2, _is_ultimate: bool = false, _is_parry_reflect: bool = false) -> Dictionary:
	if current_health <= 0.0:
		return {"applied": 0.0, "is_weak": false}

	var dmg: float = maxf(0.0, amount)
	current_health = maxf(0.0, current_health - dmg)
	hit_flash_timer = 0.15

	var push_dir: Vector2 = (global_position - attacker_pos).normalized()
	if push_dir.length_squared() > 0.001:
		knockback_velocity = push_dir * KNOCKBACK_FORCE

	if current_health <= 0.001:
		_handle_death()
	return {"applied": dmg, "is_weak": false}


func apply_black_flash_push(push_dir: Vector2, force: float = 280.0) -> void:
	if push_dir.length_squared() > 0.001:
		knockback_velocity = push_dir.normalized() * force


func _handle_death() -> void:
	current_health = 0.0
	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if player != null and player.has_method("gain_mananita"):
		player.call("gain_mananita", 10.0)
	_spawn_healing_orb()
	nyx_defeated.emit(self)
	queue_free()


func _spawn_healing_orb() -> void:
	var max_heal: float = (damage_inflicted_to_player * 0.5) * 0.70
	if max_heal <= 0.001 or ORBE_SCENE == null or get_parent() == null:
		return
	var orb: Node2D = ORBE_SCENE.instantiate() as Node2D
	if orb:
		orb.position = position
		orb.set("heal_amount", max_heal)
		orb.set("elevation_level", elevation_level)
		get_parent().call_deferred("add_child", orb)


func _draw() -> void:
	# 1. Aura verde tipo linterna (halo suave emisivo que rodea y sigue siempre a Nyx_MobsP1)
	var lantern_pulse: float = 0.88 + 0.12 * sin(anim_time * 4.2)
	draw_circle(Vector2(0.0, -14.0), 86.0 * lantern_pulse, Color(0.06, 0.72, 0.36, 0.10))
	draw_circle(Vector2(0.0, -14.0), 54.0 * lantern_pulse, Color(0.12, 0.94, 0.52, 0.16))
	draw_circle(Vector2(0.0, -14.0), 30.0 * lantern_pulse, Color(0.32, 1.0, 0.68, 0.20))

	# 2. Estela de velocidad estilo XLR8
	for entry: Dictionary in speed_trail:
		var rel: Vector2 = (entry["pos"] as Vector2) - global_position
		var a: float = clampf(float(entry["t"]) / 0.16, 0.0, 1.0) * 0.36
		draw_circle(rel + Vector2(0.0, -14.0), 10.0, Color(0.14, 0.95, 0.54, a))

	var flip_x: float = -1.0 if facing_direction.x < -0.1 else 1.0
	var lean: float = (4.5 if is_fleeing else 2.5) * flip_x
	var bob: float = sin(anim_time * (14.0 if velocity.length() > 40.0 else 5.0)) * 2.2

	# Sombra
	draw_circle(Vector2(0.0, 4.0), 15.0, Color(0.02, 0.08, 0.05, 0.48))

	if nyx_8dir_sprite != null:
		return

	# Cola veloz equilibradora estilo XLR8 con franjas esmeralda
	var tail_pts: PackedVector2Array = PackedVector2Array([
		Vector2(-4.0 * flip_x, -6.0 + bob),
		Vector2(-18.0 * flip_x, -2.0 + bob * 0.6),
		Vector2(-29.0 * flip_x, -8.0 - bob * 0.5),
		Vector2(-20.0 * flip_x, 2.0 + bob * 0.5),
		Vector2(-3.0 * flip_x, -1.0 + bob)
	])
	draw_colored_polygon(tail_pts, Color(0.06, 0.16, 0.12, 0.98))
	draw_line(Vector2(-11.0 * flip_x, -4.0 + bob), Vector2(-24.0 * flip_x, -6.0), Color(0.18, 0.96, 0.56, 0.92), 2.2)

	# Piernas veloces con esferas de impulso esmeralda en los pies
	var stride: float = sin(anim_time * 18.0) * (7.0 if velocity.length() > 35.0 else 1.0)
	draw_line(Vector2(-3.0, -5.0), Vector2(-6.0 + stride, 5.0), Color(0.08, 0.22, 0.16, 1.0), 3.4)
	draw_line(Vector2(3.0, -5.0), Vector2(6.0 - stride, 5.0), Color(0.08, 0.22, 0.16, 1.0), 3.4)
	draw_circle(Vector2(-6.0 + stride, 6.0), 3.2, Color(0.24, 1.0, 0.62, 0.95))
	draw_circle(Vector2(6.0 - stride, 6.0), 3.2, Color(0.24, 1.0, 0.62, 0.95))

	# Torso esbelto aerodinámico
	var torso: PackedVector2Array = PackedVector2Array([
		Vector2(-8.0 + lean, -22.0 + bob),
		Vector2(8.0 + lean, -22.0 + bob),
		Vector2(5.5, -5.0 + bob),
		Vector2(-5.5, -5.0 + bob)
	])
	draw_colored_polygon(torso, Color(0.07, 0.20, 0.15, 1.0))
	draw_line(Vector2(lean, -21.0 + bob), Vector2(0.0, -7.0 + bob), Color(0.22, 1.0, 0.62, 0.95), 2.8)

	# Casco aerodinámico puntiagudo hacia atrás estilo XLR8 + visor brillante esmeralda
	var head_center: Vector2 = Vector2(lean * 1.15, -28.0 + bob)
	var helmet: PackedVector2Array = PackedVector2Array([
		head_center + Vector2(10.0 * flip_x, -1.0),
		head_center + Vector2(4.0 * flip_x, -9.0),
		head_center + Vector2(-14.0 * flip_x, -12.0),
		head_center + Vector2(-8.0 * flip_x, -1.0),
		head_center + Vector2(3.0 * flip_x, 5.0)
	])
	draw_colored_polygon(helmet, Color(0.08, 0.26, 0.19, 1.0))
	draw_polyline(helmet + PackedVector2Array([helmet[0]]), Color(0.22, 0.98, 0.60, 0.9), 1.4)
	draw_line(head_center + Vector2(1.0 * flip_x, -3.5), head_center + Vector2(8.5 * flip_x, -1.5), Color(0.56, 1.0, 0.78, 1.0), 3.0)

	# Brazos afilados + cristales de flecha esmeralda cargando durante el disparo
	var side_aim: Vector2 = Vector2(-aim_dir.y, aim_dir.x)
	var arm_l: Vector2 = Vector2(lean, -16.0 + bob) + side_aim * -14.0 + aim_dir * 7.0
	var arm_r: Vector2 = Vector2(lean, -16.0 + bob) + side_aim * 14.0 + aim_dir * 7.0
	draw_line(Vector2(lean - 5.0, -18.0 + bob), arm_l, Color(0.10, 0.34, 0.24, 1.0), 3.2)
	draw_line(Vector2(lean + 5.0, -18.0 + bob), arm_r, Color(0.10, 0.34, 0.24, 1.0), 3.2)
	var charge_r: float = 5.5 if current_state == State.TELEGRAPH_SHOT else 3.0
	draw_circle(arm_l, charge_r, Color(0.24, 1.0, 0.62, 0.95))
	draw_circle(arm_r, charge_r, Color(0.24, 1.0, 0.62, 0.95))
	if current_state == State.TELEGRAPH_SHOT:
		draw_line(arm_l, arm_l + aim_dir * 16.0, Color(0.55, 1.0, 0.80, 0.95), 2.4)
		draw_line(arm_r, arm_r + aim_dir * 16.0, Color(0.55, 1.0, 0.80, 0.95), 2.4)

	# Barra de vida y etiqueta compacta de rango Raro
	var hp_ratio: float = clampf(current_health / maxf(1.0, max_health), 0.0, 1.0)
	draw_rect(Rect2(Vector2(-20.0, -47.0), Vector2(40.0, 4.5)), Color(0.05, 0.10, 0.08, 0.88))
	draw_rect(Rect2(Vector2(-20.0, -47.0), Vector2(40.0 * hp_ratio, 4.5)), Color(0.18, 0.96, 0.56, 0.98))

	var font: Font = ThemeDB.fallback_font
	if font:
		var status_tag: String = "NYX [RARO] · HUYE" if is_fleeing else "NYX [RARO]"
		draw_string(font, Vector2(-64.0, -52.0), status_tag, HORIZONTAL_ALIGNMENT_CENTER, 128.0, 9, Color(0.42, 1.0, 0.70, 0.96))

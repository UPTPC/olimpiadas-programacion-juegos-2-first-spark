extends CharacterBody2D
class_name GolemSolido_MobsP1

## Golem de Estado Sólido - Enemigo de Élite (Fase 5)
## - Daño por golpe: 3.0 (escala base 20 HP de Rym)
## - Registra damage_inflicted_to_player; solo suelta orbe si golpeó a Rym (max_heal = damage_inflicted_to_player * 0.5)
## - Ataque Dirigido: durante TELEGRAFIADO sigue continuamente a player.global_position y al pasar a ATAQUE lanza embestida corta y golpe pesado en esa dirección
## - Recibe 60% de su vida máxima con Mirada del Prisma (2/3 del daño a básicos, ignorando blindaje frontal)

signal golem_defeated(golem: GolemSolido_MobsP1)

enum State {
	PATRULLA,
	PERSECUCION,
	TELEGRAFIADO,
	ATAQUE,
	VULNERABLE,
	RECOMPOSICION
}

const LLAVE_SCENE: PackedScene = preload("res://mobs_piso_1/llave_sala.tscn")
const ORBE_SCENE: PackedScene = preload("res://mobs_piso_1/orbe_curacion.tscn")
const KNOCKBACK_FORCE: float = 85.0
# [PRUEBA TEMPORAL] Spritesheet extraído de assets/raw_gifs/WhatsApp Video 2026-12-03 at 4.02.39 PM.mp4 (video_1.mp4)
const TEMP_VIDEO1_SHEET_PATH: String = "res://mobs_piso_1/sprites/golem_video1_temp_sheet.png"
const TEMP_VIDEO1_FRAMES: int = 8
# Animaciones oficiales en 8 direcciones extraídas sin fondo negro desde assets/raw_gifs/golen animatio/
const GOLEM_8DIR_BASE_DIR: String = "res://mobs_piso_1/sprites/golem_normal"
const GOLEM_8DIR_NAMES: Array[String] = [
	"east", "south_east", "south", "south_west",
	"west", "north_west", "north", "north_east"
]
const ATTACK_STRIKE_OUTWARD_OFFSET: float = 54.0 # Proyección hacia afuera del área/hitbox de ataque en la dirección del golpe
const ATTACK_STRIKE_NORTH_EXTRA_Y: float = -8.0 # Compensación vertical superior en 3/4 al golpear hacia norte / NE / NO
# Alineación de hitboxes a la altura real del cristal dorsal (+10% adicional hacia afuera en la espalda)
const CRYSTAL_BASE_HEIGHT_Y: float = -46.0
const CRYSTAL_BACK_OFFSET_X: float = 37.27 # 33.88 * 1.10 (+10% adicional hacia afuera)
const CRYSTAL_BACK_OFFSET_Y: float = 18.63 # 16.94 * 1.10 (+10% adicional hacia afuera)
const BODY_HITBOX_BASE_HEIGHT_Y: float = -44.0

@export_group("Animaciones 8 Direcciones (Golem Normal)")
@export var use_golem_8dir_sprites: bool = true
@export var golem_8dir_scale: Vector2 = Vector2(0.66, 0.66)
@export var golem_8dir_offset: Vector2 = Vector2(0.0, -34.0)
@export var golem_walk_fps: float = 9.0
@export var golem_idle_fps: float = 7.0
@export var golem_attack_fps: float = 14.0

@export_group("PRUEBA TEMPORAL — video_1.mp4 (Respaldo)")
@export var use_temp_video1_sprite: bool = false
@export var temp_video1_scale: Vector2 = Vector2(0.58, 0.58)
@export var temp_video1_offset: Vector2 = Vector2(0.0, -34.0)
@export var temp_video1_fps: float = 6.0

@export_group("Estadísticas y Fórmulas de Daño")
@export var entity_rank: String = "Especial"
@export var max_health: float = 200.0
@export var attack_damage: float = 8.0
@export var body_armor_hp_percent: float = 0.01
@export var immune_hit_mana_reward: float = 3.0
@export var weak_point_damage_multiplier: float = 2.60
@export var weak_point_hp_percent: float = 0.28
@export var vulnerable_bonus_multiplier: float = 1.45
@export var weak_point_max_hit_hp_cap: float = 0.44
@export var drops_room_key: bool = false

@export_group("Movimiento y Detección")
@export var patrol_speed: float = 56.0
@export var chase_speed: float = 114.0
@export var attack_lunge_speed: float = 340.0
@export var turn_speed: float = 3.0
@export var patrol_radius: float = 95.0
@export var detection_range: float = 290.0
@export var lose_interest_range: float = 460.0
@export var attack_trigger_range: float = 86.0 # Rango de disparo acorde a la hitbox proyectada hacia afuera
@export var attack_hit_radius: float = 92.0
@export var attack_strike_forward_offset: float = ATTACK_STRIKE_OUTWARD_OFFSET

@export_group("Tiempos de Estados")
@export var patrol_wait_time: float = 1.1
@export var telegraph_duration: float = 0.69
@export var attack_duration: float = 0.30
@export var vulnerable_duration: float = 2.3
@export var recompose_duration: float = 0.52

var current_health: float = 200.0
var damage_inflicted_to_player: float = 0.0
var current_state: State = State.PATRULLA
var state_timer: float = 0.0
var crystal_hit_consumed_this_window: bool = false
var last_immune_mana_frame: int = -1

var facing_direction: Vector2 = Vector2.DOWN
var facing_dir: Vector2 = Vector2.DOWN
var spawn_position: Vector2 = Vector2.ZERO
var patrol_points: Array[Vector2] = []
var patrol_index: int = 0
var patrol_waiting: bool = false
var patrol_wait_timer: float = 0.0

var attack_dir: Vector2 = Vector2.DOWN
var has_dealt_attack_damage: bool = false
var hit_flash_timer: float = 0.0
var feedback_text: String = ""
var feedback_color: Color = Color.WHITE
var feedback_timer: float = 0.0
var knockback_velocity: Vector2 = Vector2.ZERO
var avoid_side_sign: float = 1.0
var avoid_commit_timer: float = 0.0
var temp_video1_sprite: AnimatedSprite2D = null
var golem_8dir_sprite: AnimatedSprite2D = null
var golem_8dir_attack_frame_counts: Dictionary = {}

@onready var body_visual: Node2D = $BodyVisual
@onready var armor_shell: Polygon2D = $BodyVisual/ArmorShell
@onready var core_poly: Polygon2D = $BodyVisual/Core
@onready var left_shoulder: Polygon2D = $BodyVisual/LeftShoulder
@onready var right_shoulder: Polygon2D = $BodyVisual/RightShoulder
@onready var dorsal_crystal: Polygon2D = $BodyVisual/DorsalCrystal
@onready var front_visor: Polygon2D = $BodyVisual/FrontVisor
@onready var body_hitbox: Area2D = get_node_or_null("BodyHitbox") as Area2D
@onready var weak_point_hitbox: Area2D = $WeakPointHitbox
@onready var attack_hitbox: Area2D = $AttackHitbox


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("elite_enemies")
	add_to_group("rank_especial")
	add_to_group("uses_area_hurtbox_only") # Recepción de daño solo en BodyHitbox/WeakPointHitbox (sin hitbox de combate en pies)
	current_health = max_health
	spawn_position = global_position
	_build_patrol_points()
	if not attack_hitbox.body_entered.is_connected(_on_attack_hitbox_body_entered):
		attack_hitbox.body_entered.connect(_on_attack_hitbox_body_entered)
	attack_hitbox.monitoring = false
	var atk_col: CollisionShape2D = attack_hitbox.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if atk_col != null and atk_col.shape is CircleShape2D:
		var synced_circle: CircleShape2D = (atk_col.shape as CircleShape2D).duplicate() as CircleShape2D
		synced_circle.radius = _get_attack_hit_radius()
		atk_col.shape = synced_circle
	_setup_golem_8dir_sprite()
	if golem_8dir_sprite == null:
		_setup_temp_video1_sprite()
	_update_weak_point_transform()
	_enter_state(State.PATRULLA)


## Carga el set completo de 24 animaciones en 8 direcciones (walk / idle / attack) extraídas sin fondo negro
## desde `assets/raw_gifs/golen animatio/` únicamente para el Golem normal (sin alterar al Rey Gólem).
func _setup_golem_8dir_sprite() -> void:
	if not use_golem_8dir_sprites or body_visual == null:
		return
	var frames: SpriteFrames = SpriteFrames.new()
	var loaded_any: bool = false
	var categories: Array[Dictionary] = [
		{"prefix": "walk", "loop": true, "fps": golem_walk_fps, "fallback_frames": 8},
		{"prefix": "idle", "loop": true, "fps": golem_idle_fps, "fallback_frames": 8},
		{"prefix": "attack", "loop": false, "fps": golem_attack_fps, "fallback_frames": 9}
	]

	for cat: Dictionary in categories:
		var prefix: String = str(cat["prefix"])
		var is_loop: bool = bool(cat["loop"])
		var fps_val: float = float(cat["fps"])
		var fallback_n: int = int(cat["fallback_frames"])
		for dir_name: String in GOLEM_8DIR_NAMES:
			var sheet_path: String = "%s/%s_%s.png" % [GOLEM_8DIR_BASE_DIR, prefix, dir_name]
			var tex: Texture2D = _load_temp_texture(sheet_path)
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
			if prefix == "attack":
				golem_8dir_attack_frame_counts[dir_name] = frame_count
			loaded_any = true

	if not loaded_any:
		return

	golem_8dir_sprite = AnimatedSprite2D.new()
	golem_8dir_sprite.name = "Golem8DirSprite"
	golem_8dir_sprite.sprite_frames = frames
	golem_8dir_sprite.centered = true
	golem_8dir_sprite.position = golem_8dir_offset
	golem_8dir_sprite.scale = golem_8dir_scale
	golem_8dir_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body_visual.add_child(golem_8dir_sprite)
	if frames.has_animation(&"idle_south"):
		golem_8dir_sprite.play(&"idle_south")

	# Ocultar polígonos base mientras las animaciones 8-dir estén activas (el arte 8-dir ya incluye su cristal dorsal)
	for child in body_visual.get_children():
		if child != golem_8dir_sprite and child is CanvasItem:
			(child as CanvasItem).visible = false


func _dir_to_8dir_name(dir: Vector2) -> String:
	if dir.length_squared() < 0.0001:
		return "south"
	var sector: int = posmod(int(round(dir.angle() / (PI * 0.25))), 8)
	return GOLEM_8DIR_NAMES[sector]


## [PRUEBA TEMPORAL] Carga el spritesheet de video_1.mp4 sobre BodyVisual (solo respaldo si use_golem_8dir_sprites = false).
func _setup_temp_video1_sprite() -> void:
	if not use_temp_video1_sprite or body_visual == null:
		return
	var tex: Texture2D = _load_temp_texture(TEMP_VIDEO1_SHEET_PATH)
	if tex == null:
		return
	var frames: SpriteFrames = SpriteFrames.new()
	frames.add_animation(&"loop")
	frames.set_animation_speed(&"loop", temp_video1_fps)
	frames.set_animation_loop(&"loop", true)
	var fw: float = tex.get_size().x / float(maxi(1, TEMP_VIDEO1_FRAMES))
	var fh: float = tex.get_size().y
	for i in range(TEMP_VIDEO1_FRAMES):
		var atlas: AtlasTexture = AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(float(i) * fw, 0.0, fw, fh)
		frames.add_frame(&"loop", atlas)

	temp_video1_sprite = AnimatedSprite2D.new()
	temp_video1_sprite.name = "TempVideo1Sprite"
	temp_video1_sprite.sprite_frames = frames
	temp_video1_sprite.centered = true
	temp_video1_sprite.position = temp_video1_offset
	temp_video1_sprite.scale = temp_video1_scale
	temp_video1_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body_visual.add_child(temp_video1_sprite)
	temp_video1_sprite.play(&"loop")

	for child in body_visual.get_children():
		if child != temp_video1_sprite and child != golem_8dir_sprite and child != dorsal_crystal and child is CanvasItem:
			(child as CanvasItem).visible = false


func _get_attack_hit_radius() -> float:
	return attack_hit_radius * 0.72


func _get_strike_forward_offset() -> float:
	return maxf(24.0, attack_strike_forward_offset)


func _get_strike_offset_vec(dir: Vector2) -> Vector2:
	var norm_d: Vector2 = dir.normalized() if dir.length_squared() > 0.0001 else Vector2.DOWN
	var north_comp: float = maxf(0.0, -norm_d.y) * ATTACK_STRIKE_NORTH_EXTRA_Y
	return norm_d * _get_strike_forward_offset() + Vector2(0.0, north_comp)


func _load_temp_texture(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		return load(res_path) as Texture2D
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _build_patrol_points() -> void:
	patrol_points = [
		spawn_position + Vector2(-patrol_radius, -patrol_radius * 0.35),
		spawn_position + Vector2(patrol_radius, -patrol_radius * 0.35),
		spawn_position + Vector2(patrol_radius * 0.6, patrol_radius * 0.55),
		spawn_position + Vector2(-patrol_radius * 0.6, patrol_radius * 0.55)
	]


func _physics_process(delta: float) -> void:
	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
	if feedback_timer > 0.0:
		feedback_timer = maxf(0.0, feedback_timer - delta)

	var player: Node2D = _get_player()

	match current_state:
		State.PATRULLA:
			_process_patrulla(delta, player)
		State.PERSECUCION:
			_process_persecucion(delta, player)
		State.TELEGRAFIADO:
			_process_telegrafiado(delta, player)
		State.ATAQUE:
			_process_ataque(delta, player)
		State.VULNERABLE:
			_process_vulnerable(delta, player)
		State.RECOMPOSICION:
			_process_recomposicion(delta, player)

	if knockback_velocity.length_squared() > 0.5:
		velocity += knockback_velocity
		knockback_velocity = knockback_velocity.lerp(Vector2.ZERO, 14.0 * delta)
	else:
		knockback_velocity = Vector2.ZERO

	velocity = velocity.limit_length(950.0)
	move_and_slide()
	_update_weak_point_transform()
	_update_visuals()
	queue_redraw()


func _enter_state(new_state: State) -> void:
	current_state = new_state
	body_visual.position = Vector2.ZERO
	left_shoulder.position = Vector2.ZERO
	right_shoulder.position = Vector2.ZERO
	attack_hitbox.monitoring = false

	match current_state:
		State.PATRULLA:
			patrol_waiting = false
			patrol_wait_timer = 0.0
		State.PERSECUCION:
			pass
		State.TELEGRAFIADO:
			state_timer = telegraph_duration
			velocity = Vector2.ZERO
			var player: Node2D = _get_player()
			if player:
				var diff: Vector2 = player.global_position - global_position
				if diff.length_squared() > 1.0:
					attack_dir = diff.normalized()
					_set_facing(attack_dir)
		State.ATAQUE:
			state_timer = attack_duration
			has_dealt_attack_damage = false
			_update_weak_point_transform()
			attack_hitbox.monitoring = true
			# Embestida corta y golpe pesado directamente hacia donde estaba Rym al terminar la carga
			velocity = attack_dir * attack_lunge_speed
		State.VULNERABLE:
			state_timer = vulnerable_duration
			velocity = Vector2.ZERO
			crystal_hit_consumed_this_window = false
			left_shoulder.position = Vector2(-7.0, 4.0)
			right_shoulder.position = Vector2(7.0, 4.0)
			body_visual.position = Vector2(0.0, 4.0)
		State.RECOMPOSICION:
			state_timer = recompose_duration
			velocity = Vector2.ZERO
			crystal_hit_consumed_this_window = true
			left_shoulder.position = Vector2.ZERO
			right_shoulder.position = Vector2.ZERO
			body_visual.position = Vector2(0.0, 2.0)


func _set_facing(dir: Vector2) -> void:
	if dir.length_squared() > 0.001:
		facing_direction = dir.normalized()
		facing_dir = facing_direction


func _rotate_facing_toward(target_dir: Vector2, delta: float) -> void:
	if target_dir.length_squared() < 0.001:
		return
	var current_angle: float = facing_direction.angle()
	var target_angle: float = target_dir.angle()
	var new_angle: float = rotate_toward(current_angle, target_angle, turn_speed * delta)
	_set_facing(Vector2.from_angle(new_angle))


func _update_weak_point_transform() -> void:
	var active_dir: Vector2 = attack_dir if (current_state == State.TELEGRAFIADO or current_state == State.ATAQUE) else facing_direction
	if active_dir.length_squared() < 0.0001:
		active_dir = Vector2.DOWN
	else:
		active_dir = active_dir.normalized()
	var back_vec: Vector2 = -active_dir

	var state_y_offset: float = 0.0
	match current_state:
		State.TELEGRAFIADO:
			state_y_offset = -2.0
		State.ATAQUE:
			state_y_offset = 6.0
		State.VULNERABLE:
			state_y_offset = 2.0
		_:
			state_y_offset = 0.0

	var visual_offset: Vector2 = body_visual.position if body_visual != null else Vector2.ZERO
	if weak_point_hitbox:
		weak_point_hitbox.position = visual_offset + Vector2(
			back_vec.x * CRYSTAL_BACK_OFFSET_X,
			CRYSTAL_BASE_HEIGHT_Y + back_vec.y * CRYSTAL_BACK_OFFSET_Y + state_y_offset
		)
		weak_point_hitbox.rotation = back_vec.angle()
	if body_hitbox:
		body_hitbox.position = visual_offset + Vector2(0.0, BODY_HITBOX_BASE_HEIGHT_Y + state_y_offset)
	if attack_hitbox:
		attack_hitbox.position = _get_strike_offset_vec(active_dir)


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


func _process_patrulla(delta: float, player: Node2D) -> void:
	if _can_detect_player(player):
		_enter_state(State.PERSECUCION)
		return

	if patrol_points.is_empty():
		velocity = Vector2.ZERO
		return

	if patrol_waiting:
		velocity = Vector2.ZERO
		patrol_wait_timer -= delta
		if patrol_wait_timer <= 0.0:
			patrol_waiting = false
			patrol_index = (patrol_index + 1) % patrol_points.size()
	else:
		var target_pt: Vector2 = patrol_points[patrol_index]
		var to_target: Vector2 = target_pt - global_position
		if to_target.length() <= 10.0:
			patrol_waiting = true
			patrol_wait_timer = patrol_wait_time
			velocity = Vector2.ZERO
		else:
			var dir: Vector2 = _steer_around_obstacles(to_target.normalized(), 76.0, delta)
			_rotate_facing_toward(dir, delta)
			velocity = velocity.move_toward(dir * patrol_speed, 520.0 * delta)


func _process_persecucion(delta: float, player: Node2D) -> void:
	if player == null or player.get("is_dead") == true:
		_enter_state(State.PATRULLA)
		return

	var dist: float = global_position.distance_to(player.global_position)
	if dist > lose_interest_range:
		_enter_state(State.PATRULLA)
		return

	if dist <= attack_trigger_range:
		_enter_state(State.TELEGRAFIADO)
		return

	var desired_dir: Vector2 = (player.global_position - global_position).normalized()
	var steer_dir: Vector2 = _steer_around_obstacles(desired_dir, 82.0, delta)
	_rotate_facing_toward(desired_dir, delta)
	attack_dir = facing_direction
	velocity = velocity.move_toward(steer_dir * chase_speed, 560.0 * delta)


## Fase TELEGRAFIADO: actualiza continuamente su facing_direction apuntando hacia player.global_position
func _process_telegrafiado(delta: float, player: Node2D) -> void:
	velocity = Vector2.ZERO
	state_timer -= delta

	if player != null and player.get("is_dead") != true:
		var diff: Vector2 = player.global_position - global_position
		if diff.length_squared() > 1.0:
			attack_dir = diff.normalized()
			_set_facing(attack_dir)

	var shake: float = 3.0 * (1.0 - (state_timer / telegraph_duration))
	body_visual.position = Vector2(
		randf_range(-shake, shake),
		randf_range(-shake, shake)
	)

	if state_timer <= 0.0:
		_enter_state(State.ATAQUE)


## Fase ATAQUE: embestida corta y golpe pesado en la dirección fijada al terminar el telegrafiado
func _process_ataque(delta: float, player: Node2D) -> void:
	state_timer -= delta
	velocity = velocity.move_toward(Vector2.ZERO, 1050.0 * delta)

	if not has_dealt_attack_damage and player != null and player.get("is_dead") != true:
		var strike_center: Vector2 = global_position + _get_strike_offset_vec(attack_dir)
		var hit_player: bool = false
		for body in attack_hitbox.get_overlapping_bodies():
			if body == player:
				hit_player = true
				break
		if not hit_player and strike_center.distance_to(player.global_position) <= _get_attack_hit_radius():
			hit_player = true

		if hit_player and player.has_method("take_damage"):
			has_dealt_attack_damage = true
			var inflicted: float = float(player.call("take_damage", attack_damage, global_position))
			damage_inflicted_to_player += inflicted

	if state_timer <= 0.0:
		_enter_state(State.VULNERABLE)


func _process_vulnerable(delta: float, player: Node2D) -> void:
	velocity = Vector2.ZERO
	state_timer -= delta
	if state_timer <= 0.0:
		if _can_detect_player(player):
			_enter_state(State.PERSECUCION)
		else:
			_enter_state(State.PATRULLA)


## Fase RECOMPOSICION (anti-spam): tras recibir 1 impacto válido al cristal, cierra inmediatamente la vulnerabilidad,
## se reincorpora y gira de nuevo hacia Rym antes de reanudar la persecución.
func _process_recomposicion(delta: float, player: Node2D) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)
	state_timer -= delta
	var t_rec: float = clampf(1.0 - (state_timer / maxf(0.01, recompose_duration)), 0.0, 1.0)
	body_visual.position = Vector2(0.0, lerpf(2.0, 0.0, t_rec))
	if player != null and player.get("is_dead") != true:
		var diff_p: Vector2 = player.global_position - global_position
		if diff_p.length_squared() > 1.0:
			_rotate_facing_toward(diff_p.normalized(), delta * 1.65)
	if state_timer <= 0.0:
		if _can_detect_player(player):
			_enter_state(State.PERSECUCION)
		else:
			_enter_state(State.PATRULLA)


func is_crystal_vulnerable() -> bool:
	return (
		current_state == State.VULNERABLE
		and (not crystal_hit_consumed_this_window)
		and velocity.length() <= 18.0
	)


## Mientras el golem está protegido/inmune (fuera de su ventana de quietud tras atacar),
## bloquea el ataque básico (Filo de K-Setsúna) para que no atraviese; Destello Negro sí puede atravesar.
func is_blocking_basic_attack() -> bool:
	return not is_crystal_vulnerable()


func _on_attack_hitbox_body_entered(body: Node2D) -> void:
	if current_state == State.ATAQUE and not has_dealt_attack_damage:
		if body.is_in_group("player") and body.has_method("take_damage"):
			has_dealt_attack_damage = true
			var inflicted: float = float(body.call("take_damage", attack_damage, global_position))
			damage_inflicted_to_player += inflicted


func is_weak_point_hit_by_area(attack_area: Area2D) -> bool:
	if weak_point_hitbox == null or attack_area == null:
		return false
	return weak_point_hitbox.overlaps_area(attack_area)


func apply_repulsion(source_pos: Vector2, force_mult: float = 1.5) -> void:
	var push_dir: Vector2 = (global_position - source_pos).normalized()
	if push_dir.length_squared() < 0.01:
		push_dir = -facing_direction
	knockback_velocity = push_dir * (KNOCKBACK_FORCE * force_mult)


func apply_true_percent_damage(hp_percent: float, source_pos: Vector2 = Vector2.ZERO) -> void:
	if current_health <= 0.0:
		return
	var dmg: float = max_health * hp_percent
	current_health = maxf(0.0, current_health - dmg)
	hit_flash_timer = 0.16
	feedback_text = "¡MIRADA DEL PRISMA! (-%d%%)" % int(round(hp_percent * 100.0))
	feedback_color = Color(0.85, 0.35, 1.0, 1.0)
	feedback_timer = 0.75

	if source_pos != Vector2.ZERO:
		var push_dir: Vector2 = (global_position - source_pos).normalized()
		knockback_velocity = push_dir * KNOCKBACK_FORCE

	if current_health <= 0.001:
		_handle_death()


func take_damage(raw_amount: float, source_pos: Vector2 = Vector2.ZERO, hit_weak_point: bool = false, knockback_mult: float = 1.0) -> void:
	if current_health <= 0.0:
		return

	var final_damage: float = 0.0
	var trigger_recompose: bool = false
	var vulnerable_now: bool = is_crystal_vulnerable()
	if vulnerable_now:
		# Ventana abierta tras atacar y quedar quieto: permite golpear el cristal sin obligar a ir exclusivamente a la espalda
		var scaled_bonus: float = maxf(0.0, raw_amount) * weak_point_damage_multiplier
		var floor_bonus: float = max_health * weak_point_hp_percent
		final_damage = maxf(scaled_bonus, floor_bonus) * vulnerable_bonus_multiplier
		var max_hit_cap: float = max_health * weak_point_max_hit_hp_cap
		final_damage = minf(final_damage, max_hit_cap)
		var pct_shown: int = maxi(1, int(round((final_damage / maxf(1.0, max_health)) * 100.0)))
		feedback_text = "¡CRISTAL VULNERABLE! -%d (-%d%%)" % [int(round(final_damage)), pct_shown]
		feedback_color = Color(0.95, 0.35, 1.0, 1.0)
		crystal_hit_consumed_this_window = true
		trigger_recompose = true
	else:
		# Estado inmune/protegido: recibe exactamente 1% de daño y otorga exactamente 3 de maná a Rym (una sola vez por impacto)
		final_damage = max_health * body_armor_hp_percent
		var curr_frame: int = Engine.get_physics_frames()
		if curr_frame != last_immune_mana_frame:
			last_immune_mana_frame = curr_frame
			var p_ref: Node2D = _get_player()
			if p_ref != null and is_instance_valid(p_ref) and p_ref.has_method("gain_mananita"):
				p_ref.call("gain_mananita", immune_hit_mana_reward)
		if hit_weak_point:
			feedback_text = "¡CRISTAL INMUNE! (-1% | +%d MANÁ)" % int(round(immune_hit_mana_reward))
			feedback_color = Color(0.74, 0.72, 0.92, 0.95)
		else:
			feedback_text = "BLINDAJE (-1% | +%d MANÁ)" % int(round(immune_hit_mana_reward))
			feedback_color = Color(0.72, 0.75, 0.82, 0.9)

	feedback_timer = 0.70
	if final_damage > 0.0:
		current_health = maxf(0.0, current_health - final_damage)
		hit_flash_timer = 0.14

	if source_pos != Vector2.ZERO and final_damage > 0.0:
		var push_dir: Vector2 = (global_position - source_pos).normalized()
		if push_dir.length_squared() < 0.01:
			push_dir = facing_direction
		knockback_velocity = push_dir * (KNOCKBACK_FORCE * knockback_mult)

	if current_health <= 0.001:
		_handle_death()
		return

	if trigger_recompose:
		# Anti-spam: tras un golpe válido al cristal, el golem se recompone y cierra su vulnerabilidad
		_enter_state(State.RECOMPOSICION)
	elif current_state == State.PATRULLA:
		_enter_state(State.PERSECUCION)


func _handle_death() -> void:
	current_health = 0.0
	var player: Node2D = _get_player()
	if player and player.has_method("gain_mananita"):
		# +7.5% de Mananita al derrotar un enemigo (Fase 8: recorte del 25% sobre 10%)
		player.call("gain_mananita", 7.5)
	_spawn_drops()
	golem_defeated.emit(self)
	queue_free()


func _spawn_drops() -> void:
	if get_parent() == null:
		return
	if drops_room_key and LLAVE_SCENE != null:
		var key_inst: LlaveSala_MobsP1 = LLAVE_SCENE.instantiate() as LlaveSala_MobsP1
		if key_inst:
			key_inst.global_position = global_position + Vector2(0.0, -8.0)
			get_parent().call_deferred("add_child", key_inst)

	# Regla Anti-Abuso: Solo suelta orbe si golpeó a Rym (max_heal = damage_inflicted_to_player * 0.5)
	var max_heal: float = damage_inflicted_to_player * 0.5
	if max_heal > 0.001 and ORBE_SCENE != null:
		var orb_inst: OrbeCuracion_MobsP1 = ORBE_SCENE.instantiate() as OrbeCuracion_MobsP1
		if orb_inst:
			orb_inst.global_position = global_position + Vector2(18.0, 8.0)
			orb_inst.setup_from_enemy_damage(damage_inflicted_to_player)
			get_parent().call_deferred("add_child", orb_inst)


func _can_detect_player(player: Node2D) -> bool:
	if player == null or player.get("is_dead") == true:
		return false
	return global_position.distance_to(player.global_position) <= detection_range


func _get_player() -> Node2D:
	return get_tree().get_first_node_in_group("player") as Node2D


func _update_visuals() -> void:
	var has_custom_sprite: bool = (golem_8dir_sprite != null or temp_video1_sprite != null)
	if hit_flash_timer > 0.0:
		body_visual.modulate = Color(1.85, 1.75, 1.95, 1.0)
	elif has_custom_sprite:
		match current_state:
			State.TELEGRAFIADO:
				var pulse_t: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.03)
				body_visual.modulate = Color(1.35, 0.72 + 0.25 * pulse_t, 0.72, 1.0)
			State.ATAQUE:
				body_visual.modulate = Color(1.45, 0.82, 0.72, 1.0)
			State.VULNERABLE:
				body_visual.modulate = Color(0.62, 1.15, 1.32, 1.0)
			State.RECOMPOSICION:
				body_visual.modulate = Color(1.12, 1.08, 1.24, 1.0)
			_:
				body_visual.modulate = Color.WHITE
	else:
		body_visual.modulate = Color.WHITE

	if golem_8dir_sprite != null and golem_8dir_sprite.sprite_frames != null:
		golem_8dir_sprite.flip_h = false
		var sf: SpriteFrames = golem_8dir_sprite.sprite_frames
		if current_state == State.TELEGRAFIADO or current_state == State.ATAQUE:
			var atk_dir_name: String = _dir_to_8dir_name(attack_dir)
			var atk_anim: StringName = StringName("attack_%s" % atk_dir_name)
			if not sf.has_animation(atk_anim):
				atk_anim = &"attack_south"
			if sf.has_animation(atk_anim):
				if golem_8dir_sprite.animation != atk_anim:
					golem_8dir_sprite.animation = atk_anim
				if golem_8dir_sprite.is_playing():
					golem_8dir_sprite.stop()
				var total_f: int = maxi(4, int(golem_8dir_attack_frame_counts.get(atk_dir_name, 9)))
				var windup_f: int = maxi(2, mini(3, total_f - 2))
				if current_state == State.TELEGRAFIADO:
					var tele_prog: float = clampf(1.0 - (state_timer / maxf(0.01, telegraph_duration)), 0.0, 0.999)
					golem_8dir_sprite.frame = clampi(int(floor(tele_prog * float(windup_f))), 0, windup_f - 1)
				else:
					var slam_count: int = maxi(1, total_f - windup_f)
					var atk_prog: float = clampf(1.0 - (state_timer / maxf(0.01, attack_duration)), 0.0, 0.999)
					golem_8dir_sprite.frame = clampi(windup_f + int(floor(atk_prog * float(slam_count))), windup_f, total_f - 1)
		else:
			var face_dir_name: String = _dir_to_8dir_name(facing_direction)
			var moving: bool = (current_state == State.PATRULLA or current_state == State.PERSECUCION) and velocity.length() > 12.0
			var target_anim: StringName = StringName(("walk_%s" if moving else "idle_%s") % face_dir_name)
			if not sf.has_animation(target_anim):
				target_anim = &"walk_south" if moving else &"idle_south"
			if sf.has_animation(target_anim):
				if golem_8dir_sprite.animation != target_anim or not golem_8dir_sprite.is_playing():
					golem_8dir_sprite.play(target_anim)
			match current_state:
				State.PATRULLA:
					golem_8dir_sprite.speed_scale = 0.95 if moving else 0.85
				State.PERSECUCION:
					golem_8dir_sprite.speed_scale = 1.28 if moving else 1.0
				State.VULNERABLE:
					golem_8dir_sprite.speed_scale = 0.42
				_:
					golem_8dir_sprite.speed_scale = 1.0
	elif temp_video1_sprite != null:
		if absf(facing_direction.x) > 0.15:
			temp_video1_sprite.flip_h = facing_direction.x < 0.0
		match current_state:
			State.PATRULLA:
				temp_video1_sprite.speed_scale = 0.70 if velocity.length() < 15.0 else 0.95
			State.PERSECUCION:
				temp_video1_sprite.speed_scale = 1.25
			State.TELEGRAFIADO:
				temp_video1_sprite.speed_scale = 1.60
			State.ATAQUE:
				temp_video1_sprite.speed_scale = 1.90
			State.VULNERABLE:
				temp_video1_sprite.speed_scale = 0.35

	var norm_dir: Vector2 = facing_direction.normalized()
	var back_dir: Vector2 = -norm_dir
	if dorsal_crystal:
		dorsal_crystal.position = Vector2(back_dir.x * CRYSTAL_BACK_OFFSET_X, CRYSTAL_BASE_HEIGHT_Y + back_dir.y * CRYSTAL_BACK_OFFSET_Y)
		dorsal_crystal.rotation = back_dir.angle() + PI * 0.5
		dorsal_crystal.z_index = 2 if back_dir.y >= -0.15 else -1

	if front_visor and not has_custom_sprite:
		front_visor.position = Vector2(norm_dir.x * 13.0, -52.0 + norm_dir.y * 6.0)
		front_visor.visible = norm_dir.y >= -0.25

	match current_state:
		State.PATRULLA:
			armor_shell.color = Color(0.28, 0.30, 0.36, 1.0)
			core_poly.color = Color(0.92, 0.68, 0.20, 1.0)
		State.PERSECUCION:
			armor_shell.color = Color(0.32, 0.28, 0.34, 1.0)
			core_poly.color = Color(1.0, 0.45, 0.15, 1.0)
		State.TELEGRAFIADO:
			var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.03)
			armor_shell.color = Color(0.45, 0.22, 0.25, 1.0)
			core_poly.color = Color(1.0, 0.15 + 0.35 * pulse, 0.15, 1.0)
		State.ATAQUE:
			armor_shell.color = Color(0.65, 0.22, 0.22, 1.0)
			core_poly.color = Color(1.0, 0.9, 0.7, 1.0)
		State.VULNERABLE:
			armor_shell.color = Color(0.20, 0.25, 0.32, 1.0)
			core_poly.color = Color(0.20, 0.95, 1.0, 1.0)
		State.RECOMPOSICION:
			armor_shell.color = Color(0.36, 0.38, 0.48, 1.0)
			core_poly.color = Color(0.84, 0.78, 0.96, 1.0)


func _get_state_label() -> String:
	match current_state:
		State.PATRULLA:
			return "PATRULLA"
		State.PERSECUCION:
			return "PERSECUCIÓN"
		State.TELEGRAFIADO:
			return "¡APUNTANDO!"
		State.ATAQUE:
			return "¡EMBESTIDA!"
		State.VULNERABLE:
			return "VULNERABLE"
		State.RECOMPOSICION:
			return "RECOMPONIENDO"
	return ""


func _draw() -> void:
	# Indicador de Ataque Dirigido durante TELEGRAFIADO (proyectado hacia afuera en la dirección del golpe)
	if current_state == State.TELEGRAFIADO:
		var progress: float = clampf(1.0 - (state_timer / telegraph_duration), 0.0, 1.0)
		var strike_offset: Vector2 = _get_strike_offset_vec(attack_dir)
		var hit_r: float = _get_attack_hit_radius()
		draw_line(Vector2.ZERO, strike_offset + attack_dir * hit_r, Color(1.0, 0.25, 0.2, 0.75), 3.0)
		draw_circle(strike_offset, hit_r, Color(0.95, 0.18, 0.18, 0.18))
		draw_circle(strike_offset, hit_r * progress, Color(1.0, 0.25, 0.15, 0.34))
		draw_arc(strike_offset, hit_r, 0.0, TAU, 32, Color(1.0, 0.25, 0.2, 0.88), 2.5)

	# Onda de impacto dirigida durante ATAQUE
	elif current_state == State.ATAQUE:
		var progress: float = clampf(1.0 - (state_timer / attack_duration), 0.0, 1.0)
		var strike_offset: Vector2 = _get_strike_offset_vec(attack_dir)
		var hit_r: float = _get_attack_hit_radius()
		var wave_r: float = lerpf(18.0, hit_r, progress)
		draw_circle(strike_offset, wave_r, Color(1.0, 0.4, 0.2, 0.38 * (1.0 - progress)))
		draw_arc(strike_offset, wave_r, 0.0, TAU, 32, Color(1.0, 0.75, 0.3, 0.9), 4.2)

	elif current_state == State.VULNERABLE:
		draw_arc(Vector2.ZERO, 32.0, 0.0, TAU, 24, Color(0.2, 0.95, 1.0, 0.65), 2.2)

	var bar_w: float = 65.0
	var bar_h: float = 7.0
	var bar_pos: Vector2 = Vector2(-bar_w * 0.5, -82.0)
	var hp_ratio: float = clampf(current_health / maxf(1.0, max_health), 0.0, 1.0)

	draw_rect(Rect2(bar_pos - Vector2(1, 1), Vector2(bar_w + 2, bar_h + 2)), Color(0.06, 0.06, 0.09, 0.92))
	var fill_col: Color = Color(0.2, 0.95, 1.0) if current_state == State.VULNERABLE else Color(0.92, 0.32, 0.24)
	draw_rect(Rect2(bar_pos, Vector2(bar_w * hp_ratio, bar_h)), fill_col)
	for seg in range(1, 5):
		var sx: float = bar_pos.x + (bar_w * 0.20 * float(seg))
		draw_line(Vector2(sx, bar_pos.y), Vector2(sx, bar_pos.y + bar_h), Color(0.05, 0.05, 0.08, 0.85), 1.0)

	var font: Font = ThemeDB.fallback_font
	if font:
		draw_string(
			font,
			Vector2(-52.0, -88.0),
			_get_state_label(),
			HORIZONTAL_ALIGNMENT_CENTER,
			104.0,
			11,
			Color(0.95, 0.95, 1.0, 0.9)
		)
		if feedback_timer > 0.0:
			draw_string(
				font,
				Vector2(-85.0, -102.0),
				feedback_text,
				HORIZONTAL_ALIGNMENT_CENTER,
				170.0,
				11,
				feedback_color
			)

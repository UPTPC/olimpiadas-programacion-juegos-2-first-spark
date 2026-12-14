extends CharacterBody2D
class_name GuardianPiso1_JefeP1

## Guardián del Piso 1 — Rey Gólem / El Coloso de Basalto (Estado Sólido)
## - BASE: 500 HP, 154 px/s, embestida 670 px/s, ACTION_COOLDOWN_BASE 0.68 s, Telúrica CD 3.2 s, 1–2 muros sueltos.
## - SHADOW x3 (is_serafin_shadow_x3): 900 x 3 = 2700 HP, +25% velocidad de ataques y onda expansiva,
##   mayor spam de acercamiento/embestida y encierro en cuadro perfecto de 4 paredes.
## - Kit de 4 habilidades:
##   1. Golpe Sísmico Frontal (+25% velocidad de ejecución -> onda corta frontal de 6.0 daño).
##   2. Embestida de Hierro (+25% velocidad = 837.5 px/s y menor tiempo muerto; si falla o choca borde, 1.2s VULNERABLE).
##   3. Encierro en Cuadro Perfecto de 4 Paredes alrededor de Rym (temporal y rompible con Destello Negro Evolucionado).
##   4. Réplica Telúrica (+25% velocidad de telegrafía y propagación de onda expansiva circular).
## - Compatible con Shadow / Espejo x3 de El Serafín (Plasma Rojo saturado + stats y frecuencia x3).

signal boss_defeated(boss: GuardianPiso1_JefeP1)

enum State {
	ACECHO,
	SEISMIC_TELEGRAPH,
	SEISMIC_STRIKE,
	CHARGE_TELEGRAPH,
	CHARGE_DASH,
	WALL_CAST,
	TELLURIC_TELEGRAPH,
	TELLURIC_DETONATE,
	VULNERABLE
}

const LLAVE_SCENE: PackedScene = preload("res://jefe_piso_1/llave_sala.tscn")
const ORBE_SCENE: PackedScene = preload("res://jefe_piso_1/orbe_curacion.tscn")
const ACARO_ESCORIA_SCENE: PackedScene = preload("res://jefe_piso_1/acaro_escoria.tscn")
const SHADOW_FX_SCRIPT: GDScript = preload("res://jefe_piso_1/serafin_shadow_fx.gd")
const TEMP_VIDEO1_SHEET_PATH: String = "res://jefe_piso_1/sprites/golem_video1_temp_sheet.png"
const TEMP_VIDEO1_FRAMES: int = 8

# Multiplicador global de velocidad de ejecución (+25%: duraciones / 1.25, velocidades * 1.25)
const SHADOW_ATTACK_SPEED_MULT: float = 1.25   # +25% SOLO en modo Shadow x3
const SHADOW_BASE_HP: float = 900.0             # Base buffeada exclusiva del Shadow (x3 = 2700 HP)
const SHADOW_FAR_CHARGE_RANGE: float = 195.0
const SHADOW_ACTION_COOLDOWN_BASE: float = 0.38

const SEISMIC_TELEGRAPH_TIME: float = 0.55
const SEISMIC_STRIKE_TIME: float = 0.22
const SEISMIC_RANGE: float = 220.0
const SEISMIC_DAMAGE: float = 6.0

const CHARGE_TELEGRAPH_TIME: float = 0.64
const CHARGE_DASH_TIME: float = 0.62
const CHARGE_SPEED: float = 670.0
const CHARGE_BASE_DISTANCE: float = CHARGE_SPEED * CHARGE_DASH_TIME
const CHARGE_MIN_DISTANCE: float = 220.0
const CHARGE_MAX_DISTANCE: float = CHARGE_BASE_DISTANCE * 1.50        # ~623.1 px
const CHARGE_DAMAGE: float = 8.0
const CHARGE_HIT_RADIUS: float = 54.0
const CHARGE_PROXIMITY_TRIGGER_RANGE: float = 215.0
const FAR_CHARGE_TRIGGER_RANGE: float = 260.0
const VULNERABLE_TIME: float = 1.20

# Encierro en cuadro cerrado perfecto de 4 paredes alrededor de Rym
const WALL_CAST_TIME: float = 0.42
const BOX_INNER_HALF_SIZE: float = 98.0                               # Espacio interior limpio para no solapar a Rym
const WALL_THICKNESS: float = 26.0
const WALL_LENGTH: float = (BOX_INNER_HALF_SIZE * 2.0) + WALL_THICKNESS # 222.0 px: cierra las 4 esquinas en cuadro perfecto
const WALL_LIFETIME_MIN: float = 6.2
const WALL_LIFETIME_MAX: float = 7.2
const WALL_BOX_COOLDOWN_BASE: float = 9.0
const MAX_ACTIVE_WALLS: int = 12
const ARENA_WALL_CLAMP_RADIUS: float = 640.0

# Réplica Telúrica / Onda Expansiva (+25% velocidad de aviso y propagación de onda)
const TELLURIC_TELEGRAPH_TIME: float = 0.82
const TELLURIC_DETONATE_TIME: float = 0.25
const TELLURIC_RADIUS: float = 315.0
const TELLURIC_CLOSE_RANGE: float = 260.0
const TELLURIC_CLOSE_DELAY: float = 0.68
const TELLURIC_POST_COOLDOWN: float = 3.2
const TELLURIC_DAMAGE: float = 8.0

const ACTION_COOLDOWN_BASE: float = 0.68
const MAX_ACTIVE_ESCORIAS: int = 4
const ESCORIA_SPAWN_CHANCE: float = 0.80
const ESCORIA_SPAWN_OFFSET_MIN: float = 68.0
const ESCORIA_SPAWN_OFFSET_MAX: float = 104.0

@export var entity_rank: String = "Épico"
@export var max_health: float = 500.0
@export var move_speed: float = 154.0

@export_group("PRUEBA TEMPORAL — video_1.mp4")
@export var use_temp_video1_sprite: bool = true
@export var temp_video1_scale: Vector2 = Vector2(0.92, 0.92)
@export var temp_video1_offset: Vector2 = Vector2(0.0, -56.0)
@export var temp_video1_fps: float = 7.5

var current_health: float = 500.0
var arena_center: Vector2 = Vector2.ZERO
var damage_inflicted_to_player: float = 0.0
var current_state: State = State.ACECHO
var state_timer: float = 0.0
var action_cooldown: float = 0.42
var wall_box_cooldown: float = 2.2
var attack_cycle_index: int = 0

var facing_direction: Vector2 = Vector2.DOWN
var facing_dir: Vector2 = Vector2.DOWN
var attack_dir: Vector2 = Vector2.DOWN
var has_hit_this_attack: bool = false
var charge_hit_player: bool = false
var hit_flash_timer: float = 0.0
var feedback_text: String = ""
var feedback_color: Color = Color.WHITE
var feedback_timer: float = 0.0
var knockback_velocity: Vector2 = Vector2.ZERO
var pulse_time: float = 0.0
var active_charge_duration: float = CHARGE_DASH_TIME
var telluric_close_delay_timer: float = 0.0
var telluric_cooldown: float = 0.95
var avoid_side_sign: float = 1.0
var avoid_commit_timer: float = 0.0
var detour_wall_key: String = ""
var detour_end_sign: float = 1.0
var summoned_walls: Array[Dictionary] = []
var grid_edges: Dictionary = {}
var summoned_escorias: Array[Node2D] = []
var temp_video1_sprite: AnimatedSprite2D = null

var serafin_boost_mult: float = 1.0
var boss_damage_scale: float = 1.0
var is_serafin_shadow: bool = false
var is_serafin_shadow_x3: bool = false
var atk_mult: float = 1.0
var far_charge_range: float = FAR_CHARGE_TRIGGER_RANGE
var action_cd_base: float = ACTION_COOLDOWN_BASE
var drops_floor_key_on_death: bool = true
var custom_boss_title: String = "REY GÓLEM — EL COLOSO DE BASALTO"
var shadow_plasma_color: Color = Color(1.0, 0.14, 0.24, 1.0)

@onready var body_visual: Node2D = $BodyVisual
@onready var core_poly: Polygon2D = $BodyVisual/BasaltCore
@onready var crown_poly: Polygon2D = $BodyVisual/BasaltCrest


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("boss")
	add_to_group("rank_epico")
	current_health = max_health
	if arena_center == Vector2.ZERO:
		arena_center = global_position
	_setup_temp_video1_sprite()
	if is_serafin_shadow:
		_apply_shadow_shader_now()
	_enter_state(State.ACECHO)


func _exit_tree() -> void:
	_clear_all_summoned_walls()
	_clear_all_summoned_escorias()


## Escalado x3 (vida, daño y frecuencia de habilidades x3 sobre el Rey Gólem actualizado de 900 HP)
func apply_serafin_x3_boost(mult: float = 3.0) -> void:
	if is_serafin_shadow_x3:
		return
	is_serafin_shadow_x3 = true
	serafin_boost_mult = maxf(1.0, mult)
	boss_damage_scale = serafin_boost_mult
	# Rey Gólem Shadow: base buffeada 900 HP x3 = 2700 HP, +25% velocidad de ataques/onda, más spam y encierro de 4 paredes
	max_health = round(SHADOW_BASE_HP * serafin_boost_mult)
	current_health = max_health
	atk_mult = SHADOW_ATTACK_SPEED_MULT
	far_charge_range = SHADOW_FAR_CHARGE_RANGE
	action_cd_base = SHADOW_ACTION_COOLDOWN_BASE
	move_speed = 154.0 * SHADOW_ATTACK_SPEED_MULT * 1.15
	action_cooldown = maxf(0.14, action_cooldown / serafin_boost_mult)
	wall_box_cooldown = maxf(0.85, wall_box_cooldown / serafin_boost_mult)
	telluric_cooldown = maxf(0.45, telluric_cooldown / serafin_boost_mult)
	set_meta("serafin_boosted_x3", true)


## Configura a este jefe como Rey Gólem Shadow (Plasma Rojo saturado + x3 stats/habilidades, sin soltar llave de piso)
func configure_serafin_shadow(mult: float = 3.0) -> void:
	is_serafin_shadow = true
	drops_floor_key_on_death = false
	custom_boss_title = "REY GÓLEM SHADOW [PLASMA ROJO ×3]"
	shadow_plasma_color = SerafinShadowFX_JefeP1.PLASMA_RED_TINT
	add_to_group("serafin_shadows")
	if serafin_boost_mult <= 1.01:
		apply_serafin_x3_boost(mult)
	if is_inside_tree():
		_apply_shadow_shader_now()


func _apply_shadow_shader_now() -> void:
	if body_visual != null and SHADOW_FX_SCRIPT != null:
		SerafinShadowFX_JefeP1.apply_to_visual_rig(body_visual, SerafinShadowFX_JefeP1.PLASMA_RED_TINT, SerafinShadowFX_JefeP1.PLASMA_RED_CORE)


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
		if child != temp_video1_sprite and child is CanvasItem:
			(child as CanvasItem).visible = false


func _load_temp_texture(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		return load(res_path) as Texture2D
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _charge_speed() -> float:
	return CHARGE_SPEED * atk_mult


func _telluric_detonate_time() -> float:
	return TELLURIC_DETONATE_TIME / atk_mult


func _get_freq_div() -> float:
	return maxf(1.0, serafin_boost_mult)


func _physics_process(delta: float) -> void:
	pulse_time += delta * 3.6
	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
	if feedback_timer > 0.0:
		feedback_timer = maxf(0.0, feedback_timer - delta)
	if wall_box_cooldown > 0.0:
		wall_box_cooldown = maxf(0.0, wall_box_cooldown - delta)
	_update_summoned_walls(delta)
	_prune_summoned_escorias()

	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D

	match current_state:
		State.ACECHO:
			_process_acecho(delta, player)
		State.SEISMIC_TELEGRAPH:
			_process_seismic_telegraph(delta, player)
		State.SEISMIC_STRIKE:
			_process_seismic_strike(delta, player)
		State.CHARGE_TELEGRAPH:
			_process_charge_telegraph(delta, player)
		State.CHARGE_DASH:
			_process_charge_dash(delta, player)
		State.WALL_CAST:
			_process_wall_cast(delta, player)
		State.TELLURIC_TELEGRAPH:
			_process_telluric_telegraph(delta)
		State.TELLURIC_DETONATE:
			_process_telluric_detonate(delta, player)
		State.VULNERABLE:
			_process_vulnerable(delta)

	if knockback_velocity.length_squared() > 0.5:
		velocity += knockback_velocity
		knockback_velocity = knockback_velocity.lerp(Vector2.ZERO, 14.0 * delta)
	else:
		knockback_velocity = Vector2.ZERO

	velocity = velocity.limit_length(1120.0)
	move_and_slide()

	if current_state == State.CHARGE_DASH and not charge_hit_player and get_slide_collision_count() > 0:
		_show_feedback("¡IMPACTO! VULNERABLE (1.2s)", Color("#38BDF8"))
		_enter_state(State.VULNERABLE)

	_update_visuals()
	queue_redraw()


func _enter_state(new_state: State) -> void:
	current_state = new_state
	if body_visual:
		body_visual.position = Vector2.ZERO
	has_hit_this_attack = false
	var f_div: float = _get_freq_div()
	var tele_scale: float = clampf(1.0 / sqrt(f_div), 0.58, 1.0)

	match current_state:
		State.ACECHO:
			action_cooldown = maxf(0.13, action_cd_base / f_div)
		State.SEISMIC_TELEGRAPH:
			state_timer = SEISMIC_TELEGRAPH_TIME * tele_scale / atk_mult
			velocity = Vector2.ZERO
			_show_feedback("GOLPE SÍSMICO", Color(1.0, 0.65, 0.22))
		State.SEISMIC_STRIKE:
			state_timer = SEISMIC_STRIKE_TIME / atk_mult
			velocity = Vector2.ZERO
		State.CHARGE_TELEGRAPH:
			state_timer = CHARGE_TELEGRAPH_TIME * tele_scale / atk_mult
			velocity = Vector2.ZERO
			charge_hit_player = false
			var p_ref: Node2D = get_tree().get_first_node_in_group("player") as Node2D
			_configure_adaptive_charge(p_ref)
			_show_feedback("EMBESTIDA DE HIERRO", Color(1.0, 0.32, 0.25))
		State.CHARGE_DASH:
			state_timer = active_charge_duration
			charge_hit_player = false
			velocity = attack_dir * _charge_speed()
		State.WALL_CAST:
			state_timer = WALL_CAST_TIME * tele_scale / atk_mult
			velocity = Vector2.ZERO
			if is_serafin_shadow_x3:
				_show_feedback("¡PRISIÓN DE BASALTO (4 MUROS)!", Color(0.88, 0.56, 1.0))
			else:
				_show_feedback("¡MUROS DE BASALTO!", Color(0.88, 0.56, 1.0))
		State.TELLURIC_TELEGRAPH:
			state_timer = TELLURIC_TELEGRAPH_TIME * tele_scale / atk_mult
			telluric_close_delay_timer = 0.0
			telluric_cooldown = maxf(0.82, TELLURIC_POST_COOLDOWN / f_div) if is_serafin_shadow_x3 else TELLURIC_POST_COOLDOWN
			velocity = Vector2.ZERO
			if is_serafin_shadow_x3:
				_show_feedback("¡RÉPLICA TELÚRICA RÁPIDA! (USA DASH)", Color(1.0, 0.28, 0.18))
			else:
				_show_feedback("¡RÉPLICA TELÚRICA! (USA DASH)", Color(1.0, 0.28, 0.18))
		State.TELLURIC_DETONATE:
			state_timer = _telluric_detonate_time()
			velocity = Vector2.ZERO
		State.VULNERABLE:
			state_timer = VULNERABLE_TIME / clampf(f_div, 1.0, 1.5)
			velocity = Vector2.ZERO
			if body_visual:
				body_visual.position = Vector2(0.0, 5.0)


func _set_facing(dir: Vector2) -> void:
	if dir.length_squared() > 0.001:
		facing_direction = dir.normalized()
		facing_dir = facing_direction


func _show_feedback(text: String = "", color: Color = Color.WHITE, duration: float = 1.0) -> void:
	feedback_text = text
	feedback_color = color
	feedback_timer = duration
	queue_redraw()


func _configure_adaptive_charge(player: Node2D) -> void:
	if player == null or not is_instance_valid(player):
		active_charge_duration = CHARGE_DASH_TIME
		return
	var dist_to_p: float = global_position.distance_to(player.global_position)
	var target_dist: float = clampf(dist_to_p + 64.0, CHARGE_MIN_DISTANCE, CHARGE_MAX_DISTANCE)
	active_charge_duration = target_dist / _charge_speed()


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
	var blocked_front: bool = (
		_ray_hits_obstacle(base_dir, probe_dist)
		or _ray_hits_obstacle((base_dir + perp * 0.22).normalized(), probe_dist * 0.85)
		or _ray_hits_obstacle((base_dir - perp * 0.22).normalized(), probe_dist * 0.85)
		or is_on_wall()
	)
	if not blocked_front:
		return base_dir

	var angles_deg: Array[float] = [32.0, 60.0, 90.0, 120.0, 148.0]
	var signs: Array[float] = [avoid_side_sign, -avoid_side_sign]
	for deg: float in angles_deg:
		for s: float in signs:
			var cand_dir: Vector2 = base_dir.rotated(deg_to_rad(deg * s))
			if not _ray_hits_obstacle(cand_dir, probe_dist):
				if avoid_commit_timer <= 0.0 or s == avoid_side_sign:
					avoid_side_sign = s
					avoid_commit_timer = 0.55
				return cand_dir

	if is_on_wall():
		var wn: Vector2 = get_wall_normal()
		if wn.length_squared() > 0.01:
			var tangent: Vector2 = Vector2(-wn.y, wn.x) * avoid_side_sign
			return (tangent * 0.85 + wn * 0.15).normalized()
	return base_dir.rotated(deg_to_rad(90.0 * avoid_side_sign))


func _has_clear_line_to_player(player: Node2D) -> bool:
	if player == null or not is_instance_valid(player) or not is_inside_tree() or get_world_2d() == null:
		return true
	var to_p: Vector2 = player.global_position - global_position
	var dist_p: float = to_p.length()
	if dist_p <= 36.0:
		return true
	var dir_p: Vector2 = to_p / dist_p
	var perp: Vector2 = Vector2(-dir_p.y, dir_p.x)
	var space_state: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	for off: float in [0.0, 24.0, -24.0]:
		var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
			global_position + perp * off,
			player.global_position + perp * off
		)
		q.exclude = [get_rid()]
		q.collision_mask = collision_mask
		q.collide_with_bodies = true
		q.collide_with_areas = false
		var hit: Dictionary = space_state.intersect_ray(q)
		if not hit.is_empty() and hit.get("collider") is StaticBody2D:
			return false
	return true


func _process_acecho(delta: float, player: Node2D) -> void:
	if player == null or not is_instance_valid(player) or player.get("is_dead") == true:
		velocity = Vector2.ZERO
		telluric_close_delay_timer = 0.0
		return

	if telluric_cooldown > 0.0:
		telluric_cooldown = maxf(0.0, telluric_cooldown - delta)

	var to_player: Vector2 = player.global_position - global_position
	var dist: float = to_player.length()
	var has_los: bool = _has_clear_line_to_player(player)
	if dist > 4.0:
		var steer_dir: Vector2 = _steer_around_obstacles(to_player.normalized(), 110.0, delta)
		_set_facing(to_player.normalized() if has_los else steer_dir)
		var chase_spd: float = move_speed * (1.22 if dist > 200.0 else 1.08)
		velocity = velocity.move_toward(steer_dir * chase_spd, 1080.0 * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, 820.0 * delta)

	if dist <= TELLURIC_CLOSE_RANGE and telluric_cooldown <= 0.0:
		telluric_close_delay_timer += delta
		if telluric_close_delay_timer >= TELLURIC_CLOSE_DELAY / _get_freq_div() and action_cooldown <= 0.12:
			_enter_state(State.TELLURIC_TELEGRAPH)
			return
	else:
		telluric_close_delay_timer = maxf(0.0, telluric_close_delay_timer - delta * 1.4)

	action_cooldown -= delta
	if action_cooldown <= 0.0:
		_choose_next_attack(player, dist, has_los)


func _choose_next_attack(player: Node2D, dist: float, has_los: bool = true) -> void:
	var to_p: Vector2 = (player.global_position - global_position).normalized()
	if to_p.length_squared() > 0.01:
		attack_dir = to_p
		_set_facing(attack_dir)

	# Si Rym está encerrado tras muros y dentro de alcance telúrico, castiga con Réplica Telúrica que atraviesa muros
	if not has_los:
		if dist <= TELLURIC_RADIUS * 1.05 and telluric_cooldown <= 0.0:
			_enter_state(State.TELLURIC_TELEGRAPH)
		elif dist <= SEISMIC_RANGE:
			_enter_state(State.SEISMIC_TELEGRAPH)
		else:
			action_cooldown = maxf(0.12, 0.20 / _get_freq_div())
		return

	# Shadow x3: mayor frecuencia de acercamiento / spam de embestida hacia Rym
	if is_serafin_shadow_x3:
		if dist >= far_charge_range:
			if (attack_cycle_index % 4 == 2) and wall_box_cooldown <= 0.0:
				attack_cycle_index += 1
				_enter_state(State.WALL_CAST)
			else:
				attack_cycle_index += 1
				_enter_state(State.CHARGE_TELEGRAPH)
			return

		var pick_shadow: int = attack_cycle_index % 5
		attack_cycle_index += 1
		if pick_shadow == 0 or pick_shadow == 2:
			_enter_state(State.CHARGE_TELEGRAPH)
		elif pick_shadow == 1:
			if dist <= SEISMIC_RANGE + 24.0:
				_enter_state(State.SEISMIC_TELEGRAPH)
			else:
				_enter_state(State.CHARGE_TELEGRAPH)
		elif pick_shadow == 3:
			if wall_box_cooldown <= 0.0:
				_enter_state(State.WALL_CAST)
			elif dist <= SEISMIC_RANGE:
				_enter_state(State.SEISMIC_TELEGRAPH)
			else:
				_enter_state(State.CHARGE_TELEGRAPH)
		else:
			if dist <= TELLURIC_CLOSE_RANGE and telluric_cooldown <= 0.0:
				_enter_state(State.TELLURIC_TELEGRAPH)
			elif dist <= SEISMIC_RANGE:
				_enter_state(State.SEISMIC_TELEGRAPH)
			else:
				_enter_state(State.CHARGE_TELEGRAPH)
		return

	# Comportamiento base original (is_serafin_shadow_x3 == false)
	if dist >= FAR_CHARGE_TRIGGER_RANGE:
		if (attack_cycle_index % 3 == 2) and wall_box_cooldown <= 0.0:
			attack_cycle_index += 1
			_enter_state(State.WALL_CAST)
		else:
			attack_cycle_index += 1
			_enter_state(State.CHARGE_TELEGRAPH)
		return

	var pick: int = attack_cycle_index % 4
	attack_cycle_index += 1

	if pick == 0:
		if dist <= SEISMIC_RANGE + 20.0:
			_enter_state(State.SEISMIC_TELEGRAPH)
		else:
			_enter_state(State.CHARGE_TELEGRAPH)
	elif pick == 1:
		if dist <= CHARGE_PROXIMITY_TRIGGER_RANGE or dist > SEISMIC_RANGE:
			_enter_state(State.CHARGE_TELEGRAPH)
		else:
			_enter_state(State.SEISMIC_TELEGRAPH)
	elif pick == 2:
		if wall_box_cooldown <= 0.0:
			_enter_state(State.WALL_CAST)
		elif dist <= SEISMIC_RANGE:
			_enter_state(State.SEISMIC_TELEGRAPH)
		else:
			_enter_state(State.CHARGE_TELEGRAPH)
	else:
		if dist <= TELLURIC_CLOSE_RANGE and telluric_cooldown <= 0.0:
			_enter_state(State.TELLURIC_TELEGRAPH)
		elif dist <= SEISMIC_RANGE:
			_enter_state(State.SEISMIC_TELEGRAPH)
		else:
			_enter_state(State.CHARGE_TELEGRAPH)


func _process_seismic_telegraph(delta: float, player: Node2D) -> void:
	velocity = Vector2.ZERO
	state_timer -= delta
	if player != null and is_instance_valid(player) and player.get("is_dead") != true and state_timer > 0.10:
		var diff: Vector2 = player.global_position - global_position
		if diff.length_squared() > 4.0:
			attack_dir = diff.normalized()
			_set_facing(attack_dir)
	if body_visual:
		body_visual.position = Vector2(randf_range(-2.5, 2.5), randf_range(-2.5, 2.5))
	if state_timer <= 0.0:
		_enter_state(State.SEISMIC_STRIKE)


func _process_seismic_strike(delta: float, player: Node2D) -> void:
	velocity = Vector2.ZERO
	state_timer -= delta
	if not has_hit_this_attack and player != null and is_instance_valid(player) and player.get("is_dead") != true:
		var to_p: Vector2 = player.global_position - global_position
		var d: float = to_p.length()
		if d <= SEISMIC_RANGE:
			var forward_dot: float = to_p.normalized().dot(attack_dir) if d > 0.1 else 1.0
			if forward_dot >= 0.45:
				if _try_damage_player_and_spawn_escoria(player, SEISMIC_DAMAGE, 3.8):
					has_hit_this_attack = true
	if state_timer <= 0.0:
		_enter_state(State.ACECHO)


func _process_charge_telegraph(delta: float, player: Node2D) -> void:
	velocity = Vector2.ZERO
	state_timer -= delta
	if player != null and is_instance_valid(player) and player.get("is_dead") != true and state_timer > 0.10:
		var diff: Vector2 = player.global_position - global_position
		if diff.length_squared() > 4.0:
			attack_dir = diff.normalized()
			_set_facing(attack_dir)
		_configure_adaptive_charge(player)
	if body_visual:
		body_visual.position = Vector2(randf_range(-3.0, 3.0), randf_range(-2.0, 2.0))
	if state_timer <= 0.0:
		_enter_state(State.CHARGE_DASH)


func _process_charge_dash(delta: float, player: Node2D) -> void:
	state_timer -= delta
	velocity = attack_dir * _charge_speed()

	if not charge_hit_player and player != null and is_instance_valid(player) and player.get("is_dead") != true:
		if global_position.distance_to(player.global_position) <= CHARGE_HIT_RADIUS:
			if _try_damage_player_and_spawn_escoria(player, CHARGE_DAMAGE, 4.8):
				charge_hit_player = true

	if state_timer <= 0.0:
		if not charge_hit_player:
			_show_feedback("¡EMBESTIDA FALLIDA! VULNERABLE (1.2s)", Color("#38BDF8"))
			_enter_state(State.VULNERABLE)
		else:
			_enter_state(State.ACECHO)


func _process_wall_cast(delta: float, player: Node2D) -> void:
	velocity = Vector2.ZERO
	state_timer -= delta
	if body_visual:
		body_visual.position = Vector2(0.0, sin(state_timer * 42.0) * 3.0)
	if state_timer <= 0.0:
		if is_serafin_shadow_x3:
			_spawn_square_enclosure_around_player(player)
		else:
			_spawn_loose_walls_near_player(player)
		wall_box_cooldown = maxf(3.2, WALL_BOX_COOLDOWN_BASE / clampf(_get_freq_div(), 1.0, 2.4))
		_enter_state(State.ACECHO)


## Comportamiento base: 1–2 muros sueltos (nunca cierran a Rym), temporales y rompibles con Destello Negro Evolucionado.
func _spawn_loose_walls_near_player(player: Node2D) -> void:
	if get_parent() == null:
		return
	while summoned_walls.size() >= 10:
		var old_entry: Dictionary = summoned_walls.pop_front()
		var old_node = old_entry.get("node")
		var old_ek: String = str(old_entry.get("edge_key", ""))
		if is_instance_valid(old_node):
			(old_node as Node).queue_free()
		if not old_ek.is_empty():
			grid_edges.erase(old_ek)
	var center_ref: Vector2 = player.global_position if (player != null and is_instance_valid(player)) else arena_center
	var count: int = randi_range(1, 2)
	var base_ang: float = randf() * TAU
	for i in range(count):
		var ang: float = base_ang + float(i) * PI * 0.9
		var wpos: Vector2 = center_ref + Vector2.from_angle(ang) * randf_range(120.0, 160.0)
		var rel_w: Vector2 = wpos - arena_center
		if rel_w.length() > ARENA_WALL_CLAMP_RADIUS:
			wpos = arena_center + rel_w.normalized() * ARENA_WALL_CLAMP_RADIUS
		if wpos.distance_to(global_position) < 70.0:
			continue
		var horiz: bool = randf() < 0.5
		var key: String = "LOOSE_%d_%d" % [Time.get_ticks_msec(), i]
		var wall_node: StaticBody2D = _create_destructible_basalt_wall(wpos, horiz, 168.0)
		get_parent().add_child(wall_node)
		grid_edges[key] = wall_node
		summoned_walls.append({
			"node": wall_node,
			"edge_key": key,
			"is_horiz": horiz,
			"timer": randf_range(10.0, 15.0)
		})


## Shadow x3: levanta 4 paredes alrededor de Rym formando un cuadro cerrado perfecto temporal (rompible con Destello Negro Evo).
func _spawn_square_enclosure_around_player(player: Node2D) -> void:
	if get_parent() == null:
		return
	# Reemplazar limpiamente cualquier cuadro previo de este jefe para evitar apilar cajas infinitas
	_clear_all_summoned_walls()

	var center_box: Vector2 = player.global_position if (player != null and is_instance_valid(player)) else arena_center
	var rel_c: Vector2 = center_box - arena_center
	var max_box_center_r: float = maxf(120.0, ARENA_WALL_CLAMP_RADIUS - (BOX_INNER_HALF_SIZE + WALL_THICKNESS + 24.0))
	if rel_c.length() > max_box_center_r:
		center_box = arena_center + rel_c.normalized() * max_box_center_r

	# Si el propio Rey Gólem quedó demasiado pegado a una de las 4 aristas del cuadro, empujarlo levemente fuera
	var boss_rel: Vector2 = global_position - center_box
	var min_boss_clear: float = BOX_INNER_HALF_SIZE + WALL_THICKNESS + 44.0
	if absf(boss_rel.x) < min_boss_clear and absf(boss_rel.y) < min_boss_clear:
		var push_out: Vector2 = boss_rel.normalized() if boss_rel.length_squared() > 4.0 else Vector2.UP
		global_position = center_box + push_out * min_boss_clear

	var wall_offset: float = BOX_INNER_HALF_SIZE + WALL_THICKNESS * 0.5
	var box_lifetime: float = randf_range(WALL_LIFETIME_MIN, WALL_LIFETIME_MAX)
	var four_sides: Array[Dictionary] = [
		{"key": "BOX_N", "pos": center_box + Vector2(0.0, -wall_offset), "horiz": true},
		{"key": "BOX_S", "pos": center_box + Vector2(0.0, wall_offset), "horiz": true},
		{"key": "BOX_W", "pos": center_box + Vector2(-wall_offset, 0.0), "horiz": false},
		{"key": "BOX_E", "pos": center_box + Vector2(wall_offset, 0.0), "horiz": false}
	]

	for side: Dictionary in four_sides:
		var s_pos: Vector2 = side["pos"] as Vector2
		var s_horiz: bool = bool(side["horiz"])
		var s_key: String = str(side["key"])
		var wall_node: StaticBody2D = _create_destructible_basalt_wall(s_pos, s_horiz)
		get_parent().add_child(wall_node)
		grid_edges[s_key] = wall_node
		summoned_walls.append({
			"node": wall_node,
			"edge_key": s_key,
			"is_horiz": s_horiz,
			"timer": box_lifetime
		})


func _create_destructible_basalt_wall(pos: Vector2, is_horizontal: bool, custom_len: float = WALL_LENGTH) -> StaticBody2D:
	var w_body: StaticBody2D = StaticBody2D.new()
	w_body.position = pos
	w_body.z_index = 2
	# Rompible siempre con Destello Negro Evolucionado (y con expiración automática para no bloquear jamás la partida)
	w_body.add_to_group("destructible_solid_blocks")

	var w_size: Vector2 = Vector2(custom_len, WALL_THICKNESS) if is_horizontal else Vector2(WALL_THICKNESS, custom_len)
	var hw: float = w_size.x * 0.5
	var hh: float = w_size.y * 0.5

	var base_front_col: Color = Color(0.46, 0.08, 0.14, 0.96) if is_serafin_shadow else Color(0.28, 0.25, 0.34, 1.0)
	var base_top_col: Color = Color(0.92, 0.16, 0.28, 0.98) if is_serafin_shadow else Color(0.45, 0.39, 0.52, 1.0)
	var crack_col: Color = Color(1.0, 0.62, 0.68, 0.92) if is_serafin_shadow else Color(1.0, 0.52, 0.22, 0.78)

	var front: Polygon2D = Polygon2D.new()
	front.color = base_front_col
	front.polygon = PackedVector2Array([
		Vector2(-hw, hh), Vector2(hw, hh), Vector2(hw, -hh - 36.0), Vector2(-hw, -hh - 36.0)
	])
	w_body.add_child(front)

	var top: Polygon2D = Polygon2D.new()
	top.color = base_top_col
	top.polygon = PackedVector2Array([
		Vector2(-hw, -hh - 36.0), Vector2(hw, -hh - 36.0), Vector2(hw, -hh - 50.0), Vector2(-hw, -hh - 50.0)
	])
	w_body.add_child(top)

	var crack: Polygon2D = Polygon2D.new()
	crack.color = crack_col
	crack.polygon = PackedVector2Array([
		Vector2(-hw * 0.35, -8.0), Vector2(0.0, -24.0), Vector2(hw * 0.35, -12.0), Vector2(0.0, -18.0)
	])
	w_body.add_child(crack)

	var col: CollisionShape2D = CollisionShape2D.new()
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = w_size
	col.shape = shape
	w_body.add_child(col)

	return w_body


func _update_summoned_walls(delta: float) -> void:
	for i in range(summoned_walls.size() - 1, -1, -1):
		var entry: Dictionary = summoned_walls[i]
		var w_node = entry.get("node")
		var ek: String = str(entry.get("edge_key", ""))
		if not is_instance_valid(w_node):
			if not ek.is_empty():
				grid_edges.erase(ek)
			summoned_walls.remove_at(i)
			continue
		var t_rem: float = float(entry.get("timer", WALL_LIFETIME_MIN)) - delta
		if t_rem <= 0.0:
			(w_node as Node).queue_free()
			if not ek.is_empty():
				grid_edges.erase(ek)
			summoned_walls.remove_at(i)
		else:
			entry["timer"] = t_rem


func _clear_all_summoned_walls() -> void:
	for entry: Dictionary in summoned_walls:
		var w_node = entry.get("node")
		if is_instance_valid(w_node):
			(w_node as Node).queue_free()
	summoned_walls.clear()
	grid_edges.clear()


func _process_telluric_telegraph(delta: float) -> void:
	velocity = Vector2.ZERO
	state_timer -= delta
	if body_visual:
		body_visual.position = Vector2(randf_range(-3.0, 3.0), randf_range(-3.0, 3.0))
	if state_timer <= 0.0:
		_enter_state(State.TELLURIC_DETONATE)


func _process_telluric_detonate(delta: float, player: Node2D) -> void:
	velocity = Vector2.ZERO
	state_timer -= delta
	var prog: float = clampf(1.0 - (state_timer / maxf(0.01, _telluric_detonate_time())), 0.0, 1.0)
	var current_wave_r: float = lerpf(64.0, TELLURIC_RADIUS, prog)
	if not has_hit_this_attack and player != null and is_instance_valid(player) and player.get("is_dead") != true:
		if global_position.distance_to(player.global_position) <= maxf(current_wave_r, TELLURIC_RADIUS * 0.72):
			if _try_damage_player_and_spawn_escoria(player, TELLURIC_DAMAGE, 5.8):
				has_hit_this_attack = true
	if state_timer <= 0.0:
		_enter_state(State.ACECHO)


func _try_damage_player_and_spawn_escoria(player: Node2D, dmg: float, shake: float = 0.0) -> bool:
	if player == null or not is_instance_valid(player) or not player.has_method("take_damage"):
		return false
	var scaled_dmg: float = dmg * boss_damage_scale
	var inflicted: float = float(player.call("take_damage", scaled_dmg, global_position))
	if inflicted <= 0.0:
		return false
	damage_inflicted_to_player += inflicted
	if shake > 0.0 and player.has_method("add_camera_shake"):
		player.call("add_camera_shake", shake)
	if randf() < ESCORIA_SPAWN_CHANCE:
		_spawn_escoria_on_hit(player)
	return true


func _spawn_escoria_on_hit(player: Node2D) -> void:
	_prune_summoned_escorias()
	if ACARO_ESCORIA_SCENE == null or get_parent() == null:
		return
	if summoned_escorias.size() >= MAX_ACTIVE_ESCORIAS:
		return

	var escoria: AcaroEscoria_JefeP1 = ACARO_ESCORIA_SCENE.instantiate() as AcaroEscoria_JefeP1
	if escoria == null:
		return

	var dir_to_player: Vector2 = (player.global_position - global_position).normalized()
	if dir_to_player.length_squared() < 0.01:
		dir_to_player = Vector2.DOWN
	var perp: Vector2 = Vector2(-dir_to_player.y, dir_to_player.x)
	var side: float = 1.0 if (randf() >= 0.5) else -1.0
	var spawn_dist: float = randf_range(ESCORIA_SPAWN_OFFSET_MIN, ESCORIA_SPAWN_OFFSET_MAX)
	var spawn_pos: Vector2 = player.global_position + (perp * side * 0.75 - dir_to_player * 0.65).normalized() * spawn_dist

	var rel_arena: Vector2 = spawn_pos - arena_center
	if rel_arena.length() > ARENA_WALL_CLAMP_RADIUS:
		spawn_pos = arena_center + rel_arena.normalized() * ARENA_WALL_CLAMP_RADIUS

	escoria.position = spawn_pos
	escoria.attack_damage = 2.0 * boss_damage_scale
	get_parent().add_child(escoria)
	escoria.receive_pack_alert()
	summoned_escorias.append(escoria)
	_show_feedback("¡IMPACTO! +1 ESCORIA", Color(0.95, 0.32, 0.85), 1.0)


func _prune_summoned_escorias() -> void:
	for i in range(summoned_escorias.size() - 1, -1, -1):
		var esc: Node2D = summoned_escorias[i]
		if not is_instance_valid(esc) or esc.is_queued_for_deletion():
			summoned_escorias.remove_at(i)


func _clear_all_summoned_escorias() -> void:
	for esc: Node2D in summoned_escorias:
		if is_instance_valid(esc):
			esc.queue_free()
	summoned_escorias.clear()


func _process_vulnerable(delta: float) -> void:
	velocity = Vector2.ZERO
	state_timer -= delta
	if state_timer <= 0.0:
		_enter_state(State.ACECHO)


func is_weak_point_hit_by_area(_attack_area: Area2D) -> bool:
	return false


func apply_repulsion(source_pos: Vector2, force_mult: float = 1.5) -> void:
	var push_dir: Vector2 = (global_position - source_pos).normalized()
	if push_dir.length_squared() < 0.01:
		push_dir = -facing_direction
	knockback_velocity = push_dir * (55.0 * force_mult)


func apply_true_percent_damage(hp_percent: float, source_pos: Vector2 = Vector2.ZERO) -> void:
	if current_health <= 0.0:
		return
	var dmg: float = max_health * hp_percent
	take_damage(dmg, source_pos, true, 1.0)


func take_damage(amount: float, source_pos: Vector2 = Vector2.ZERO, _hit_weak_point: bool = false, knockback_mult: float = 1.0) -> void:
	if current_health <= 0.0:
		return
	current_health = maxf(0.0, current_health - amount)
	hit_flash_timer = 0.09

	if source_pos != Vector2.ZERO and knockback_mult > 0.01 and current_state != State.CHARGE_DASH:
		var push_dir: Vector2 = (global_position - source_pos).normalized()
		if push_dir.length_squared() > 0.01:
			knockback_velocity = push_dir * (45.0 * knockback_mult)

	if current_health <= 0.001:
		_handle_death()


func _handle_death() -> void:
	current_health = 0.0
	_clear_all_summoned_walls()
	_clear_all_summoned_escorias()

	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if player and player.has_method("gain_mananita"):
		player.call("gain_mananita", 15.0 if is_serafin_shadow else 7.5)

	if drops_floor_key_on_death and LLAVE_SCENE != null and get_parent() != null:
		var key_inst: LlaveSala_JefeP1 = LLAVE_SCENE.instantiate() as LlaveSala_JefeP1
		if key_inst:
			var drop_pos: Vector2 = arena_center if arena_center != Vector2.ZERO else global_position
			if player != null and is_instance_valid(player) and drop_pos.distance_to(player.global_position) < 135.0:
				var away_dir: Vector2 = (drop_pos - player.global_position).normalized()
				if away_dir.length_squared() < 0.01:
					away_dir = (arena_center - global_position).normalized()
				if away_dir.length_squared() < 0.01:
					away_dir = Vector2.UP
				drop_pos = player.global_position + away_dir * 155.0
			key_inst.global_position = drop_pos
			key_inst.pickup_delay = 0.5
			get_parent().call_deferred("add_child", key_inst)

	boss_defeated.emit(self)
	queue_free()


func _update_visuals() -> void:
	if body_visual:
		if hit_flash_timer > 0.0:
			body_visual.modulate = Color(2.0, 1.85, 1.95, 1.0)
		elif is_serafin_shadow:
			var p_sh: float = 0.5 + 0.5 * sin(pulse_time * 2.2)
			body_visual.modulate = Color(1.18 + 0.22 * p_sh, 0.92, 0.96, 1.0)
		elif temp_video1_sprite != null:
			if current_state == State.VULNERABLE:
				body_visual.modulate = Color(0.62, 1.15, 1.35, 1.0)
			elif current_state == State.TELLURIC_TELEGRAPH or current_state == State.CHARGE_TELEGRAPH or current_state == State.SEISMIC_TELEGRAPH:
				var pt: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.03)
				body_visual.modulate = Color(1.38, 0.78 + 0.22 * pt, 0.68, 1.0)
			elif current_state == State.CHARGE_DASH or current_state == State.SEISMIC_STRIKE or current_state == State.TELLURIC_DETONATE:
				body_visual.modulate = Color(1.42, 0.90, 0.72, 1.0)
			else:
				body_visual.modulate = Color.WHITE
		else:
			body_visual.modulate = Color.WHITE

	if temp_video1_sprite != null:
		if absf(facing_direction.x) > 0.15:
			temp_video1_sprite.flip_h = facing_direction.x < 0.0
		match current_state:
			State.ACECHO:
				temp_video1_sprite.speed_scale = 1.0 if velocity.length() < 15.0 else 1.44
			State.CHARGE_DASH, State.SEISMIC_STRIKE, State.TELLURIC_DETONATE:
				temp_video1_sprite.speed_scale = 2.30
			State.SEISMIC_TELEGRAPH, State.CHARGE_TELEGRAPH, State.TELLURIC_TELEGRAPH, State.WALL_CAST:
				temp_video1_sprite.speed_scale = 1.80
			State.VULNERABLE:
				temp_video1_sprite.speed_scale = 0.40

	if crown_poly:
		crown_poly.position.y = sin(pulse_time) * 1.8

	if core_poly:
		if current_state == State.VULNERABLE:
			core_poly.color = Color(0.22, 0.95, 1.0, 1.0)
		elif current_state == State.TELLURIC_TELEGRAPH or current_state == State.CHARGE_TELEGRAPH or current_state == State.SEISMIC_TELEGRAPH:
			var p: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.03)
			core_poly.color = Color(1.0, 0.25 + 0.45 * p, 0.14, 1.0)
		else:
			core_poly.color = Color(1.0, 0.62, 0.18, 1.0)


func _draw() -> void:
	if is_serafin_shadow:
		var pulse_r: float = 54.0 + 6.0 * sin(pulse_time * 1.8)
		draw_circle(Vector2(0.0, -36.0), pulse_r, Color(1.0, 0.08, 0.18, 0.18))
		draw_arc(Vector2(0.0, -36.0), pulse_r, 0.0, TAU, 36, Color(1.0, 0.20, 0.30, 0.78), 2.6)

	var accent_col: Color = Color(1.0, 0.16, 0.28, 0.92) if is_serafin_shadow else Color(1.0, 0.55, 0.18, 0.85)
	if current_state == State.SEISMIC_TELEGRAPH:
		var prog: float = clampf(1.0 - (state_timer / maxf(0.05, SEISMIC_TELEGRAPH_TIME)), 0.0, 1.0)
		var base_a: float = attack_dir.angle()
		draw_arc(Vector2.ZERO, SEISMIC_RANGE, base_a - 0.65, base_a + 0.65, 20, accent_col, 3.0)
		draw_arc(Vector2.ZERO, SEISMIC_RANGE * prog, base_a - 0.65, base_a + 0.65, 20, Color(1.0, 0.30, 0.16, 0.92), 4.5)
		draw_line(Vector2.ZERO, Vector2.from_angle(base_a - 0.65) * SEISMIC_RANGE, accent_col, 2.0)
		draw_line(Vector2.ZERO, Vector2.from_angle(base_a + 0.65) * SEISMIC_RANGE, accent_col, 2.0)
	elif current_state == State.SEISMIC_STRIKE:
		var base_a: float = attack_dir.angle()
		draw_arc(Vector2.ZERO, SEISMIC_RANGE, base_a - 0.65, base_a + 0.65, 22, Color(1.0, 0.78, 0.35, 0.95), 8.0)

	elif current_state == State.CHARGE_TELEGRAPH:
		var prog: float = clampf(1.0 - (state_timer / maxf(0.05, CHARGE_TELEGRAPH_TIME)), 0.0, 1.0)
		var line_len: float = _charge_speed() * active_charge_duration
		var line_end: Vector2 = attack_dir * line_len
		var perp: Vector2 = Vector2(-attack_dir.y, attack_dir.x) * (CHARGE_HIT_RADIUS * 0.45)
		draw_line(Vector2.ZERO, line_end, Color(1.0, 0.20, 0.16, 0.30 + 0.55 * prog), CHARGE_HIT_RADIUS * 0.85)
		draw_line(perp, line_end + perp, accent_col, 2.5)
		draw_line(-perp, line_end - perp, accent_col, 2.5)
		draw_line(Vector2.ZERO, line_end * prog, Color(1.0, 0.80, 0.28, 0.95), 6.0)

	elif current_state == State.TELLURIC_TELEGRAPH:
		var prog: float = clampf(1.0 - (state_timer / maxf(0.05, TELLURIC_TELEGRAPH_TIME)), 0.0, 1.0)
		draw_circle(Vector2.ZERO, TELLURIC_RADIUS, Color(0.98, 0.20, 0.12, 0.14))
		draw_circle(Vector2.ZERO, TELLURIC_RADIUS * prog, Color(1.0, 0.40, 0.14, 0.28))
		draw_arc(Vector2.ZERO, TELLURIC_RADIUS * 0.55, 0.0, TAU, 48, accent_col, 2.0)
		draw_arc(Vector2.ZERO, TELLURIC_RADIUS, 0.0, TAU, 64, Color(1.0, 0.26, 0.14, 0.96), 4.5)
	elif current_state == State.TELLURIC_DETONATE:
		var prog: float = clampf(1.0 - (state_timer / maxf(0.05, _telluric_detonate_time())), 0.0, 1.0)
		var ring_r: float = lerpf(56.0, TELLURIC_RADIUS, prog)
		draw_circle(Vector2.ZERO, ring_r, Color(1.0, 0.46, 0.16, 0.36 * (1.0 - prog)))
		draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 64, Color(1.0, 0.84, 0.32, 0.96), 8.5)

	elif current_state == State.VULNERABLE:
		draw_arc(Vector2.ZERO, 44.0, 0.0, TAU, 28, Color(0.22, 0.95, 1.0, 0.85), 3.0)

	var bar_w: float = 156.0
	var bar_h: float = 10.0
	var bar_pos: Vector2 = Vector2(-bar_w * 0.5, -118.0)
	var hp_ratio: float = clampf(current_health / maxf(1.0, max_health), 0.0, 1.0)
	draw_rect(Rect2(bar_pos - Vector2(2, 2), Vector2(bar_w + 4, bar_h + 4)), Color(0.05, 0.04, 0.08, 0.95))
	var fill_col: Color = (
		Color(0.22, 0.95, 1.0) if current_state == State.VULNERABLE
		else (Color(1.0, 0.14, 0.26) if is_serafin_shadow else Color(0.95, 0.34, 0.22))
	)
	draw_rect(Rect2(bar_pos, Vector2(bar_w * hp_ratio, bar_h)), fill_col)

	var font: Font = ThemeDB.fallback_font
	if font:
		var lbl_col: Color = Color(1.0, 0.46, 0.56, 1.0) if is_serafin_shadow else Color(1.0, 0.92, 0.55, 1.0)
		draw_string(
			font,
			Vector2(-150.0, -125.0),
			"%s // %d / %d HP" % [custom_boss_title, int(ceil(current_health)), int(round(max_health))],
			HORIZONTAL_ALIGNMENT_CENTER,
			300.0,
			11,
			lbl_col
		)
		if feedback_timer > 0.0 and not feedback_text.is_empty():
			draw_string(
				font,
				Vector2(-130.0, -142.0),
				feedback_text,
				HORIZONTAL_ALIGNMENT_CENTER,
				260.0,
				11,
				feedback_color
			)

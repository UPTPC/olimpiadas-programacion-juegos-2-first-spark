extends CharacterBody2D
class_name JefePiso3Aire_JefeP3

## Jefa del Piso 3 — Céfira, Heraldo del Viento (Temática: Aire / Viento, Rango: Épico)
## - Proporción: figura delgada, ágil y 1.5x más alta que Rym (~87 px frente a ~58 px de Rym).
## - Estructura modular de nodos/animación (VisualRig/SpriteSlot + AnimationHook + ProceduralFallback)
##   lista para integrar sprites y animaciones definitivas sin reescribir la lógica de combate.
## - Nubes de efecto aleatorias en posiciones válidas de la arena con 3 efectos independientes de los slimes:
##   1. Hielo (3.0s acumulado -> 2.0s congelado)
##   2. Oscurecimiento / Ceguera progresiva (leve desde 1.0s hasta 6.0s -> 3.0s ceguera total)
##   3. Cansancio (-3% estamina máxima/s + 2.0s residual al salir)
## - Habilidad Especial: Torbellino que aplica atracción moderada sobre Rym y atrae proyectiles activos y nubes cercanas.

signal boss_defeated(boss: CharacterBody2D)
signal effect_cloud_spawned(cloud: Area2D, effect_kind: int)
signal whirlwind_summoned(whirlwind: Area2D)
signal modular_animation_requested(anim_key: StringName)

enum State {
	ORBIT_GLIDE,
	WIND_DASH,
	CAST_CLOUDS,
	WIND_BLADES,
	CAST_WHIRLWIND,
	RECOVER
}

const AIR_CLOUD_SCRIPT: GDScript = preload("res://jefe_piso_3/air_effect_cloud.gd")
const AIR_WHIRLWIND_SCRIPT: GDScript = preload("res://jefe_piso_3/air_boss_whirlwind.gd")
const AIR_PROJECTILE_SCRIPT: GDScript = preload("res://jefe_piso_3/air_wind_projectile.gd")
const SHADOW_FX_SCRIPT: GDScript = preload("res://jefe_piso_3/serafin_shadow_fx.gd")

const RYM_REFERENCE_HEIGHT_PX: float = 58.0
const HEIGHT_SCALE_VS_RYM: float = 1.5
const TARGET_VISUAL_HEIGHT_PX: float = RYM_REFERENCE_HEIGHT_PX * HEIGHT_SCALE_VS_RYM # 87.0 px

const MAX_ACTIVE_CLOUDS: int = 6
const CLOUD_MIN_SPACING: float = 158.0
const KNOCKBACK_FORCE: float = 78.0
const ARROWS_PER_VOLLEY_BASE: int = 3     # Base: 3 flechas por ráfaga
const ARROWS_PER_VOLLEY_SHADOW: int = 5   # Shadow x3: 5 flechas en abanico
const SHADOW_SPEED_MULT: float = 1.20     # Shadow x3: +20% velocidad (360 / 777.6 px/s)
const SHADOW_WHIRLWIND_RADIUS: float = 364.5  # Shadow x3: +35% sobre 270.0 px

@export_group("Identidad y Estadísticas (Jefa Piso 3 — Aire / Viento)")
@export var entity_rank: String = "Épico"
@export var boss_name: String = "CÉFIRA — HERALDO DEL VIENTO"
@export var max_health: float = 900.0 # Base 900 HP (Shadow x3: 1200 x 3 = 3600 HP)
@export var wind_blade_damage: float = 6.0
@export var toxic_arrow_damage: float = 5.5
@export var contact_gust_damage: float = 5.0
@export var elevation_level: int = 0

@export_group("Agilidad y Movimiento (Base 300 / 648 px/s; Shadow x3 +20% = 360 / 777.6)")
@export var glide_speed: float = 300.0
@export var evade_dash_speed: float = 648.0
@export var preferred_orbit_distance: float = 240.0
@export var arena_center: Vector2 = Vector2.ZERO
@export var arena_half_size: Vector2 = Vector2(540.0, 410.0)

@export_group("Nubes (1 efecto base; 2 fusionados en Shadow x3) y Torbellino")
@export var cloud_radius: float = 96.0
@export var cloud_duration: float = 14.0
@export var clouds_per_cast: int = 2
@export var cloud_cast_cooldown: float = 5.0
@export var cloud_spawn_min_dist_from_player: float = 128.0
@export var cloud_spawn_max_dist_from_player: float = 335.0
@export var whirlwind_radius: float = 270.0
@export var whirlwind_duration: float = 5.5
@export var whirlwind_cooldown: float = 8.4
@export var wind_blades_cooldown: float = 3.0
@export var arrow_partial_homing_turn_rate: float = 1.45
@export var arrow_partial_homing_duration: float = 1.35
@export var whirlwind_arrow_attempt_chance: float = 0.58

@export_group("Animación Modular (Listo para Sprites Definitivos)")
@export var custom_sprite_frames: SpriteFrames = null
@export var sprite_scale_override: Vector2 = Vector2.ONE
@export var sprite_offset_override: Vector2 = Vector2(0.0, -44.0)

var current_health: float = 900.0
var serafin_boost_mult: float = 1.0
var is_serafin_shadow: bool = false
var is_serafin_shadow_x3: bool = false
var arrows_per_volley: int = ARROWS_PER_VOLLEY_BASE
var damage_inflicted_to_player: float = 0.0
var current_state: State = State.ORBIT_GLIDE
var state_timer: float = 0.0
var is_dying: bool = false

var facing_direction: Vector2 = Vector2.DOWN
var facing_dir: Vector2 = Vector2.DOWN
var strafe_sign: float = 1.0
var strafe_flip_timer: float = 2.4
var dash_direction: Vector2 = Vector2.RIGHT

var cloud_cd_timer: float = 1.6
var whirlwind_cd_timer: float = 4.6
var blades_cd_timer: float = 2.2
var dash_cd_timer: float = 2.8

var last_cloud_effect_kind: int = -1
var prev_cloud_effect_kind: int = -1
var active_clouds: Array[Node2D] = []
var active_whirlwinds: Array[Node2D] = []
var next_arrow_is_toxic: bool = false
var volley_arrows_remaining: int = 0
var volley_shot_timer: float = 0.0
var whirlwind_pressure_check_timer: float = 1.6
var clouds_spawned_in_cast: bool = false
var whirlwind_spawned_in_cast: bool = false
var pending_whirlwind_pos: Vector2 = Vector2.ZERO

var anim_time: float = 0.0
var hit_flash_timer: float = 0.0
var knockback_velocity: Vector2 = Vector2.ZERO
var current_anim_key: StringName = &"idle"
var using_external_sprites: bool = false

@onready var visual_rig: Node2D = $VisualRig
@onready var sprite_slot: AnimatedSprite2D = $VisualRig/SpriteSlot
@onready var procedural_fallback: Node2D = $VisualRig/ProceduralFallback
@onready var wind_aura: Polygon2D = get_node_or_null("VisualRig/ProceduralFallback/WindAura") as Polygon2D
@onready var wind_scarf_left: Polygon2D = get_node_or_null("VisualRig/ProceduralFallback/WindScarfLeft") as Polygon2D
@onready var wind_scarf_right: Polygon2D = get_node_or_null("VisualRig/ProceduralFallback/WindScarfRight") as Polygon2D
@onready var attack_origin: Marker2D = $AttackOrigin
@onready var animation_hook: AnimationPlayer = get_node_or_null("AnimationHook") as AnimationPlayer


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("boss")
	add_to_group("rank_epico")
	add_to_group("jefe_piso3_aire")
	current_health = max_health
	if arena_center == Vector2.ZERO:
		arena_center = global_position
	_configure_modular_visuals()
	if is_serafin_shadow:
		_apply_shadow_shader_now()
	_enter_state(State.ORBIT_GLIDE)
	queue_redraw()


## Escalado x3 EXCLUSIVO Shadow: base buffeada 1200 HP x3 = 3600 HP, daños x3, +20% velocidad,
## 5 flechas, torbellino +35% y nubes fusionadas de 2 efectos.
func apply_serafin_x3_boost(mult: float = 3.0) -> void:
	if is_serafin_shadow_x3:
		return
	is_serafin_shadow_x3 = true
	serafin_boost_mult = maxf(1.0, mult)
	max_health = round(1200.0 * serafin_boost_mult)
	arrows_per_volley = ARROWS_PER_VOLLEY_SHADOW
	whirlwind_radius = SHADOW_WHIRLWIND_RADIUS
	evade_dash_speed = 648.0 * SHADOW_SPEED_MULT
	current_health = max_health
	wind_blade_damage *= serafin_boost_mult
	toxic_arrow_damage *= serafin_boost_mult
	contact_gust_damage *= serafin_boost_mult
	glide_speed = 300.0 * SHADOW_SPEED_MULT
	wind_blades_cooldown = maxf(0.85, wind_blades_cooldown / serafin_boost_mult)
	cloud_cast_cooldown = maxf(1.50, cloud_cast_cooldown / serafin_boost_mult)
	whirlwind_cooldown = maxf(2.60, whirlwind_cooldown / serafin_boost_mult)
	blades_cd_timer = minf(blades_cd_timer, wind_blades_cooldown)
	cloud_cd_timer = minf(cloud_cd_timer, cloud_cast_cooldown)
	whirlwind_cd_timer = minf(whirlwind_cd_timer, whirlwind_cooldown)
	set_meta("serafin_boosted_x3", true)


## Configura a esta jefa como Céfira Shadow (Plasma Violeta / Magenta saturado + stats/habilidades x3)
func configure_serafin_shadow(mult: float = 3.0) -> void:
	is_serafin_shadow = true
	boss_name = "CÉFIRA SHADOW [PLASMA VIOLETA ×3]"
	add_to_group("serafin_shadows")
	if serafin_boost_mult <= 1.01:
		apply_serafin_x3_boost(mult)
	if is_inside_tree():
		_apply_shadow_shader_now()


func _apply_shadow_shader_now() -> void:
	if visual_rig != null and SHADOW_FX_SCRIPT != null:
		SerafinShadowFX_JefeP3.apply_to_visual_rig(visual_rig, SerafinShadowFX_JefeP3.PLASMA_VIOLET_TINT, SerafinShadowFX_JefeP3.PLASMA_VIOLET_CORE)


## Configura el puente modular de visuales/animación:
## Si el equipo asigna un SpriteFrames con animaciones a SpriteSlot o custom_sprite_frames,
## se activa automáticamente y oculta el ProceduralFallback sin tocar la lógica de combate.
func _configure_modular_visuals() -> void:
	using_external_sprites = false
	if sprite_slot != null:
		if custom_sprite_frames != null:
			sprite_slot.sprite_frames = custom_sprite_frames
		sprite_slot.scale = sprite_scale_override
		sprite_slot.position = sprite_offset_override
		if sprite_slot.sprite_frames != null and sprite_slot.sprite_frames.get_animation_names().size() > 0:
			using_external_sprites = true
			sprite_slot.visible = true
		else:
			sprite_slot.visible = false
	if procedural_fallback != null:
		procedural_fallback.visible = not using_external_sprites


## API modular para asignar un set de animaciones definitivo en caliente
func set_modular_sprite_frames(frames: SpriteFrames, custom_scale: Vector2 = Vector2.ONE, custom_offset: Vector2 = Vector2(0.0, -44.0)) -> void:
	custom_sprite_frames = frames
	sprite_scale_override = custom_scale
	sprite_offset_override = custom_offset
	_configure_modular_visuals()
	play_modular_animation(current_anim_key)


func play_modular_animation(anim_key: StringName) -> void:
	current_anim_key = anim_key
	modular_animation_requested.emit(anim_key)

	if using_external_sprites and sprite_slot != null and sprite_slot.sprite_frames != null:
		var sf: SpriteFrames = sprite_slot.sprite_frames
		var dir_suffix: String = _get_dir_suffix(facing_direction)
		var dir_anim: StringName = StringName("%s_%s" % [String(anim_key), dir_suffix])
		var chosen: StringName = &""
		if sf.has_animation(dir_anim):
			chosen = dir_anim
		elif sf.has_animation(anim_key):
			chosen = anim_key
		elif sf.has_animation(&"idle"):
			chosen = &"idle"
		elif sf.get_animation_names().size() > 0:
			chosen = StringName(sf.get_animation_names()[0])
		if chosen != &"" and (sprite_slot.animation != chosen or not sprite_slot.is_playing()):
			sprite_slot.play(chosen)

	if animation_hook != null and animation_hook.has_animation(anim_key):
		if animation_hook.current_animation != String(anim_key):
			animation_hook.play(anim_key)


func _get_dir_suffix(dir: Vector2) -> String:
	if absf(dir.x) >= absf(dir.y):
		return "east" if dir.x >= 0.0 else "west"
	return "south" if dir.y >= 0.0 else "north"


func _physics_process(delta: float) -> void:
	if is_dying:
		return

	anim_time += delta
	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
	cloud_cd_timer = maxf(0.0, cloud_cd_timer - delta)
	whirlwind_cd_timer = maxf(0.0, whirlwind_cd_timer - delta)
	blades_cd_timer = maxf(0.0, blades_cd_timer - delta)
	dash_cd_timer = maxf(0.0, dash_cd_timer - delta)
	strafe_flip_timer -= delta
	if strafe_flip_timer <= 0.0:
		strafe_sign = -strafe_sign
		strafe_flip_timer = randf_range(2.0, 3.6)

	_prune_tracked_summons()
	var player: Node2D = _get_player()

	match current_state:
		State.ORBIT_GLIDE:
			_process_orbit_glide(delta, player)
		State.WIND_DASH:
			_process_wind_dash(delta, player)
		State.CAST_CLOUDS:
			_process_cast_clouds(delta, player)
		State.WIND_BLADES:
			_process_wind_blades(delta, player)
		State.CAST_WHIRLWIND:
			_process_cast_whirlwind(delta, player)
		State.RECOVER:
			_process_recover(delta, player)

	if knockback_velocity.length_squared() > 0.5:
		velocity += knockback_velocity
		knockback_velocity = knockback_velocity.lerp(Vector2.ZERO, 12.0 * delta)
	else:
		knockback_velocity = Vector2.ZERO

	velocity = velocity.limit_length(1180.8)
	move_and_slide()
	_clamp_within_arena()
	_update_visual_rig(delta)
	queue_redraw()


func _enter_state(new_state: State) -> void:
	current_state = new_state
	var cd_div: float = maxf(1.0, serafin_boost_mult)
	match current_state:
		State.ORBIT_GLIDE:
			state_timer = randf_range(0.85, 1.40) / clampf(cd_div, 1.0, 2.2)
			play_modular_animation(&"glide")
		State.WIND_DASH:
			state_timer = 0.28
			dash_cd_timer = randf_range(2.2, 3.4) / clampf(cd_div, 1.0, 2.5)
			play_modular_animation(&"dash")
		State.CAST_CLOUDS:
			state_timer = 0.72 / clampf(sqrt(cd_div), 1.0, 1.6)
			clouds_spawned_in_cast = false
			play_modular_animation(&"cast_clouds")
		State.WIND_BLADES:
			state_timer = 0.78 if is_serafin_shadow_x3 else 0.54
			volley_arrows_remaining = arrows_per_volley
			volley_shot_timer = 0.11
			blades_cd_timer = wind_blades_cooldown
			play_modular_animation(&"cast_wind_blades")
		State.CAST_WHIRLWIND:
			state_timer = 0.85 / clampf(sqrt(cd_div), 1.0, 1.6)
			whirlwind_spawned_in_cast = false
			pending_whirlwind_pos = _choose_whirlwind_position(_get_player())
			play_modular_animation(&"cast_whirlwind")
		State.RECOVER:
			state_timer = 0.35 / clampf(cd_div, 1.0, 2.0)
			play_modular_animation(&"idle")


func _process_orbit_glide(delta: float, player: Node2D) -> void:
	if player == null or player.get("is_dead") == true:
		velocity = velocity.move_toward(Vector2.ZERO, 520.0 * delta)
		return

	var to_player: Vector2 = player.global_position - global_position
	var dist: float = to_player.length()
	var dir_to_p: Vector2 = to_player.normalized() if dist > 0.01 else Vector2.DOWN
	_set_facing(dir_to_p)

	# Movimiento ágil orbital: mantiene distancia media y rodea rápidamente a Rym
	var radial_weight: float = 0.0
	if dist > preferred_orbit_distance + 55.0:
		radial_weight = 0.65
	elif dist < preferred_orbit_distance - 70.0:
		radial_weight = -0.82
	var tangent: Vector2 = Vector2(-dir_to_p.y, dir_to_p.x) * strafe_sign
	var desired_dir: Vector2 = (dir_to_p * radial_weight + tangent * 0.92).normalized()
	velocity = velocity.move_toward(desired_dir * glide_speed, 1325.0 * delta)

	# Mientras hay un Torbellino activo, intenta con probabilidad (no fija) lanzar flechas intercaladas
	if not active_whirlwinds.is_empty():
		whirlwind_pressure_check_timer -= delta
		if whirlwind_pressure_check_timer <= 0.0:
			whirlwind_pressure_check_timer = randf_range(1.55, 2.25)
			if blades_cd_timer <= 0.55 and randf() < whirlwind_arrow_attempt_chance:
				_enter_state(State.WIND_BLADES)
				return

	# Evasión ágil si Rym se acerca demasiado
	if dist < 118.0 and dash_cd_timer <= 0.0:
		var escape_dir: Vector2 = (-dir_to_p * 0.75 + tangent * 0.65).normalized()
		dash_direction = escape_dir
		_enter_state(State.WIND_DASH)
		return

	state_timer -= delta
	if state_timer <= 0.0:
		_choose_next_combat_action(player)


func _choose_next_combat_action(player: Node2D) -> void:
	if player == null or player.get("is_dead") == true:
		_enter_state(State.ORBIT_GLIDE)
		return

	# Prioridad táctica:
	# 1) Mantener nubes de efecto aleatorias activas en la arena
	if cloud_cd_timer <= 0.0 and active_clouds.size() < MAX_ACTIVE_CLOUDS:
		_enter_state(State.CAST_CLOUDS)
		return
	# 2) Invocar el Torbellino para atraer a Rym, proyectiles y nubes cercanas
	if whirlwind_cd_timer <= 0.0 and active_whirlwinds.is_empty():
		_enter_state(State.CAST_WHIRLWIND)
		return
	# 3) Ráfaga de proyectiles cortantes de viento (interactúan con el Torbellino)
	if blades_cd_timer <= 0.0:
		_enter_state(State.WIND_BLADES)
		return
	# 4) Reposicionamiento ágil aéreo
	if dash_cd_timer <= 0.0:
		var to_p: Vector2 = (player.global_position - global_position).normalized()
		var flank: Vector2 = Vector2(-to_p.y, to_p.x) * strafe_sign
		dash_direction = (flank * 0.85 - to_p * 0.25).normalized()
		_enter_state(State.WIND_DASH)
		return
	_enter_state(State.ORBIT_GLIDE)


func _process_wind_dash(delta: float, player: Node2D) -> void:
	state_timer -= delta
	velocity = dash_direction * evade_dash_speed
	if player != null and is_instance_valid(player):
		_set_facing((player.global_position - global_position).normalized())
	if state_timer <= 0.0:
		_enter_state(State.ORBIT_GLIDE)


func _process_cast_clouds(delta: float, player: Node2D) -> void:
	state_timer -= delta
	velocity = velocity.move_toward(Vector2.ZERO, 980.0 * delta)
	if player != null and is_instance_valid(player):
		_set_facing((player.global_position - global_position).normalized())

	if not clouds_spawned_in_cast and state_timer <= 0.32:
		clouds_spawned_in_cast = true
		cloud_cd_timer = cloud_cast_cooldown
		_spawn_random_effect_clouds(clouds_per_cast)

	if state_timer <= 0.0:
		_enter_state(State.RECOVER)


func _process_wind_blades(delta: float, player: Node2D) -> void:
	state_timer -= delta
	velocity = velocity.move_toward(Vector2.ZERO, 960.0 * delta)
	var aim_dir: Vector2 = facing_direction
	if player != null and is_instance_valid(player) and player.get("is_dead") != true:
		aim_dir = (player.global_position - global_position).normalized()
		_set_facing(aim_dir)

	if volley_arrows_remaining > 0:
		volley_shot_timer -= delta
		if volley_shot_timer <= 0.0:
			var shot_index: int = arrows_per_volley - volley_arrows_remaining
			var spread_offsets: Array[float] = [-0.16, 0.0, 0.16]
			if arrows_per_volley >= 5:
				spread_offsets = [-0.26, -0.13, 0.0, 0.13, 0.26]
			var ang_off: float = spread_offsets[clampi(shot_index, 0, spread_offsets.size() - 1)]
			_fire_interleaved_arrow(aim_dir.rotated(ang_off).normalized())
			volley_arrows_remaining -= 1
			volley_shot_timer = 0.10 if is_serafin_shadow_x3 else 0.12

	if state_timer <= 0.0 and volley_arrows_remaining <= 0:
		_enter_state(State.ORBIT_GLIDE)


func _process_cast_whirlwind(delta: float, player: Node2D) -> void:
	state_timer -= delta
	velocity = velocity.move_toward(Vector2.ZERO, 960.0 * delta)
	if player != null and is_instance_valid(player):
		_set_facing((pending_whirlwind_pos - global_position).normalized())

	if not whirlwind_spawned_in_cast and state_timer <= 0.32:
		whirlwind_spawned_in_cast = true
		whirlwind_cd_timer = whirlwind_cooldown
		whirlwind_pressure_check_timer = randf_range(1.45, 2.15)
		_summon_whirlwind_at(pending_whirlwind_pos)

	if state_timer <= 0.0:
		# Intento probabilístico (no garantizado) de lanzar flechas intercaladas al activar el torbellino
		if randf() < whirlwind_arrow_attempt_chance:
			_enter_state(State.WIND_BLADES)
		else:
			_enter_state(State.RECOVER)


func _process_recover(delta: float, player: Node2D) -> void:
	state_timer -= delta
	velocity = velocity.move_toward(Vector2.ZERO, 760.0 * delta)
	if player != null and is_instance_valid(player):
		_set_facing((player.global_position - global_position).normalized())
	if state_timer <= 0.0:
		_enter_state(State.ORBIT_GLIDE)


## Genera nubes: 1 efecto en base; en Shadow x3 nacen fusionadas con 2 efectos simultáneos
## en posiciones válidas y despejadas dentro de la arena.
func _spawn_random_effect_clouds(count: int) -> void:
	if get_parent() == null or AIR_CLOUD_SCRIPT == null:
		return
	var spawned_positions: Array[Vector2] = []
	for _i in range(maxi(1, count)):
		while active_clouds.size() >= MAX_ACTIVE_CLOUDS:
			var oldest: Node2D = active_clouds.pop_front() as Node2D
			if oldest != null and is_instance_valid(oldest):
				oldest.queue_free()

		var pos: Vector2 = _pick_valid_random_cloud_position(spawned_positions)
		var dual_effects: Array[int] = []
		if is_serafin_shadow_x3:
			dual_effects = _pick_fused_dual_cloud_effects()
		else:
			dual_effects = [_pick_random_cloud_effect_kind()]
		var primary_kind: int = dual_effects[0]
		var cloud: Area2D = Area2D.new()
		cloud.name = "AirEffectCloud_%d_%d" % [dual_effects[0], dual_effects[dual_effects.size() - 1]]
		cloud.set_script(AIR_CLOUD_SCRIPT)
		cloud.global_position = pos
		get_parent().add_child(cloud)
		cloud.call("setup_cloud", primary_kind, cloud_radius, cloud_duration, elevation_level, arena_center, arena_half_size, dual_effects)
		active_clouds.append(cloud)
		spawned_positions.append(pos)
		effect_cloud_spawned.emit(cloud, primary_kind)


func _pick_fused_dual_cloud_effects() -> Array[int]:
	var first_eff: int = _pick_random_cloud_effect_kind()
	var second_candidates: Array[int] = []
	# Priorizar combinación variada entre efectos de Aire (0..2) y/o Slimes (3..5) sin duplicar el primero
	for k: int in [0, 1, 2, 3, 4, 5]:
		if k != first_eff and k != prev_cloud_effect_kind:
			second_candidates.append(k)
	if second_candidates.is_empty():
		for k_any: int in [0, 1, 2, 3, 4, 5]:
			if k_any != first_eff:
				second_candidates.append(k_any)
	var second_eff: int = second_candidates[randi() % second_candidates.size()]
	var pair: Array[int] = [first_eff, second_eff]
	pair.sort()
	return pair


func _pick_random_cloud_effect_kind() -> int:
	# Contempla los 3 efectos nuevos del Piso 3 (0=Hielo, 1=Oscuridad, 2=Cansancio)
	# y los 3 efectos anteriores de los slimes (3=Drenaje Maná, 4=Ácido/Veneno, 5=Baba Viscosa)
	var use_new_pool: bool = randf() < 0.62
	var pool: Array[int] = [0, 1, 2]
	if not use_new_pool:
		pool = [3, 4, 5]
	var filtered: Array[int] = []
	for k: int in pool:
		if k != last_cloud_effect_kind and k != prev_cloud_effect_kind:
			filtered.append(k)
	if filtered.is_empty():
		for k_all: int in [0, 1, 2, 3, 4, 5]:
			if k_all != last_cloud_effect_kind:
				filtered.append(k_all)
	var chosen: int = filtered[randi() % filtered.size()]
	prev_cloud_effect_kind = last_cloud_effect_kind
	last_cloud_effect_kind = chosen
	return chosen


func _pick_valid_random_cloud_position(extra_avoid: Array[Vector2]) -> Vector2:
	var margin_x: float = maxf(110.0, cloud_radius + 26.0)
	var margin_y: float = maxf(105.0, cloud_radius + 24.0)
	var min_x: float = arena_center.x - maxf(120.0, arena_half_size.x - margin_x)
	var max_x: float = arena_center.x + maxf(120.0, arena_half_size.x - margin_x)
	var min_y: float = arena_center.y - maxf(100.0, arena_half_size.y - margin_y)
	var max_y: float = arena_center.y + maxf(100.0, arena_half_size.y - margin_y)

	var player: Node2D = _get_player()
	var focus_center: Vector2 = arena_center
	if player != null and is_instance_valid(player) and player.get("is_dead") != true:
		focus_center = player.global_position.lerp(arena_center, 0.22)

	var best_pos: Vector2 = Vector2(clampf(focus_center.x + 150.0, min_x, max_x), clampf(focus_center.y, min_y, max_y))
	var best_score: float = -1.0

	for _attempt in range(36):
		var ring_ang: float = randf() * TAU
		var ring_dist: float = randf_range(cloud_spawn_min_dist_from_player, cloud_spawn_max_dist_from_player)
		var cand: Vector2 = focus_center + Vector2.from_angle(ring_ang) * ring_dist
		cand.x = clampf(cand.x, min_x, max_x)
		cand.y = clampf(cand.y, min_y, max_y)

		if _point_hits_solid_obstacle(cand, cloud_radius * 0.45):
			continue
		if player != null and is_instance_valid(player) and cand.distance_to(player.global_position) < cloud_spawn_min_dist_from_player * 0.90:
			continue

		var min_dist: float = 9999.0
		for existing in active_clouds:
			if existing != null and is_instance_valid(existing):
				min_dist = minf(min_dist, cand.distance_to(existing.global_position))
		for other_p: Vector2 in extra_avoid:
			min_dist = minf(min_dist, cand.distance_to(other_p))

		if min_dist >= CLOUD_MIN_SPACING:
			return cand
		if min_dist > best_score:
			best_score = min_dist
			best_pos = cand

	return best_pos


func _choose_whirlwind_position(player: Node2D) -> Vector2:
	var target: Vector2 = arena_center
	if player != null and is_instance_valid(player) and player.get("is_dead") != true:
		# Coloca el torbellino cerca de Rym con un ligero desplazamiento para permitir maniobrar y arrastrar nubes cercanas
		var offset: Vector2 = (arena_center - player.global_position).normalized() * 68.0
		if offset.length_squared() < 1.0:
			offset = Vector2(72.0, 0.0)
		target = player.global_position + offset
	var arena_margin: float = 115.0
	target.x = clampf(target.x, arena_center.x - maxf(90.0, arena_half_size.x - arena_margin), arena_center.x + maxf(90.0, arena_half_size.x - arena_margin))
	target.y = clampf(target.y, arena_center.y - maxf(90.0, arena_half_size.y - arena_margin), arena_center.y + maxf(90.0, arena_half_size.y - arena_margin))
	if _point_hits_solid_obstacle(target, 34.0):
		return arena_center
	return target


func _summon_whirlwind_at(pos: Vector2) -> void:
	if get_parent() == null or AIR_WHIRLWIND_SCRIPT == null:
		return
	var vortex: Area2D = Area2D.new()
	vortex.name = "AirBossWhirlwind_JefeP3"
	vortex.set_script(AIR_WHIRLWIND_SCRIPT)
	vortex.global_position = pos
	get_parent().add_child(vortex)
	vortex.call("setup_whirlwind", whirlwind_radius, whirlwind_duration, elevation_level, self)
	active_whirlwinds.append(vortex)
	whirlwind_summoned.emit(vortex)


func _fire_interleaved_arrow(proj_dir: Vector2) -> void:
	if get_parent() == null or AIR_PROJECTILE_SCRIPT == null:
		return
	var origin: Vector2 = attack_origin.global_position if attack_origin != null else (global_position + Vector2(0.0, -50.0))
	var kind: int = 1 if next_arrow_is_toxic else 0
	next_arrow_is_toxic = not next_arrow_is_toxic
	var dmg: float = toxic_arrow_damage if kind == 1 else wind_blade_damage
	var spd: float = 405.0 if kind == 1 else 430.0
	var proj: Area2D = Area2D.new()
	proj.name = "AirToxicArrow" if kind == 1 else "AirWhiteArrow"
	proj.set_script(AIR_PROJECTILE_SCRIPT)
	proj.global_position = origin + proj_dir * 20.0
	get_parent().add_child(proj)
	proj.call(
		"setup_projectile",
		proj_dir,
		dmg,
		spd,
		elevation_level,
		self,
		kind,
		arrow_partial_homing_turn_rate,
		arrow_partial_homing_duration
	)


func _point_hits_solid_obstacle(world_pos: Vector2, probe_radius: float) -> bool:
	if not is_inside_tree() or get_world_2d() == null:
		return false
	var space_state: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var shape: CircleShape2D = CircleShape2D.new()
	shape.radius = probe_radius
	var q: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	q.shape = shape
	q.transform = Transform2D(0.0, world_pos)
	q.collision_mask = 1 if elevation_level == 0 else 2
	q.collide_with_bodies = true
	q.collide_with_areas = false
	var hits: Array[Dictionary] = space_state.intersect_shape(q, 4)
	for h: Dictionary in hits:
		var col = h.get("collider")
		if col is StaticBody2D or col is TileMapLayer or col is TileMap:
			return true
	return false


func _clamp_within_arena() -> void:
	var pad: float = 44.0
	global_position.x = clampf(global_position.x, arena_center.x - arena_half_size.x + pad, arena_center.x + arena_half_size.x - pad)
	global_position.y = clampf(global_position.y, arena_center.y - arena_half_size.y + pad, arena_center.y + arena_half_size.y - pad)


func _prune_tracked_summons() -> void:
	for i in range(active_clouds.size() - 1, -1, -1):
		if active_clouds[i] == null or not is_instance_valid(active_clouds[i]):
			active_clouds.remove_at(i)
	for j in range(active_whirlwinds.size() - 1, -1, -1):
		if active_whirlwinds[j] == null or not is_instance_valid(active_whirlwinds[j]):
			active_whirlwinds.remove_at(j)


func _set_facing(dir: Vector2) -> void:
	if dir.length_squared() > 0.001:
		facing_direction = dir.normalized()
		facing_dir = facing_direction


func _get_player() -> Node2D:
	return get_tree().get_first_node_in_group("player") as Node2D


# --- Compatibilidad completa con combate y habilidades de Rym ---
func is_weak_point_hit_by_area(_attack_area: Area2D) -> bool:
	return false


func apply_repulsion(source_pos: Vector2, force_mult: float = 1.0) -> void:
	var push_dir: Vector2 = (global_position - source_pos).normalized()
	if push_dir.length_squared() < 0.01:
		push_dir = -facing_direction
	# Los jefes reciben el 50% de fuerza de empuje
	knockback_velocity = push_dir * (KNOCKBACK_FORCE * force_mult * 0.50)


func apply_true_percent_damage(hp_percent: float, source_pos: Vector2 = Vector2.ZERO) -> void:
	if is_dying or current_health <= 0.0:
		return
	var dmg: float = max_health * clampf(hp_percent, 0.0, 0.30)
	take_damage(dmg, source_pos, false, 0.6)


func take_damage(raw_amount: float, source_pos: Vector2 = Vector2.ZERO, _hit_weak_point: bool = false, knockback_mult: float = 1.0) -> void:
	if is_dying or current_health <= 0.0:
		return
	var dmg: float = maxf(1.0, raw_amount)
	current_health = maxf(0.0, current_health - dmg)
	hit_flash_timer = 0.14
	if source_pos != Vector2.ZERO and knockback_mult > 0.0:
		var push_dir: Vector2 = (global_position - source_pos).normalized()
		knockback_velocity = push_dir * (KNOCKBACK_FORCE * knockback_mult * 0.50)
	if current_health <= 0.001:
		_handle_death()


func _handle_death() -> void:
	if is_dying:
		return
	is_dying = true
	current_health = 0.0
	play_modular_animation(&"death")
	# Limpiar nubes y torbellinos activos para liberar cualquier estado residual sobre Rym
	for cl in active_clouds:
		if cl != null and is_instance_valid(cl):
			cl.queue_free()
	active_clouds.clear()
	for wh in active_whirlwinds:
		if wh != null and is_instance_valid(wh):
			wh.queue_free()
	active_whirlwinds.clear()

	var player: Node2D = _get_player()
	if player != null and player.has_method("gain_mananita"):
		player.call("gain_mananita", 20.0)
	boss_defeated.emit(self)
	queue_free()


func _update_visual_rig(_delta: float) -> void:
	if visual_rig == null:
		return
	# Levitación grácil y ligera inclinación hacia la dirección de desplazamiento
	var hover_y: float = sin(anim_time * 4.2) * 4.5
	visual_rig.position = Vector2(0.0, hover_y)
	var target_lean: float = clampf(velocity.x / 520.0, -0.18, 0.18)
	visual_rig.rotation = lerpf(visual_rig.rotation, target_lean, 0.22)

	if hit_flash_timer > 0.0:
		visual_rig.modulate = Color(1.9, 1.85, 2.0, 1.0)
	elif current_state == State.CAST_WHIRLWIND:
		visual_rig.modulate = Color(0.78, 1.25, 1.35, 1.0)
	elif current_state == State.CAST_CLOUDS:
		visual_rig.modulate = Color(0.86, 0.96, 1.30, 1.0)
	elif current_state == State.WIND_DASH:
		visual_rig.modulate = Color(0.82, 1.15, 1.25, 0.80)
	else:
		visual_rig.modulate = Color.WHITE

	if using_external_sprites and sprite_slot != null:
		if absf(facing_direction.x) > 0.15:
			sprite_slot.flip_h = facing_direction.x < 0.0

	# Animación fluida de cintas de viento en el fallback procedural
	if procedural_fallback != null and procedural_fallback.visible:
		var sway: float = sin(anim_time * 6.5) * 0.24
		if wind_scarf_left != null:
			wind_scarf_left.rotation = sway - target_lean * 1.4
		if wind_scarf_right != null:
			wind_scarf_right.rotation = -sway - target_lean * 1.4
		if wind_aura != null:
			var a_scale: float = 1.0 + 0.06 * sin(anim_time * 5.0)
			wind_aura.scale = Vector2(a_scale, 1.0 + 0.03 * cos(anim_time * 4.0))


func _draw() -> void:
	# Telegrafiado visual claro del punto donde aparecerá el Torbellino
	if current_state == State.CAST_WHIRLWIND and not whirlwind_spawned_in_cast:
		var local_wh: Vector2 = to_local(pending_whirlwind_pos)
		var prog: float = clampf(1.0 - (state_timer / 0.90), 0.0, 1.0)
		draw_circle(local_wh, whirlwind_radius * 0.28 * (0.4 + 0.6 * prog), Color(0.45, 0.92, 1.0, 0.16))
		draw_arc(local_wh, whirlwind_radius, 0.0, TAU, 44, Color(0.55, 0.96, 1.0, 0.42 * prog), 2.0)
		draw_arc(local_wh, 26.0 + 36.0 * (1.0 - prog), anim_time * 6.0, anim_time * 6.0 + PI * 1.5, 24, Color(0.86, 1.0, 1.0, 0.85), 2.6)

	# Estela de ráfaga durante WIND_DASH
	if current_state == State.WIND_DASH:
		var trail_dir: Vector2 = -dash_direction.normalized()
		for t_i in range(3):
			var off_y: float = -24.0 - float(t_i) * 22.0
			draw_line(Vector2(0.0, off_y), Vector2(0.0, off_y) + trail_dir * 42.0, Color(0.68, 0.96, 1.0, 0.55 - float(t_i) * 0.12), 2.2)

	if is_serafin_shadow:
		var pulse_v: float = 52.0 + 5.0 * sin(anim_time * 4.5)
		draw_circle(Vector2(0.0, -44.0), pulse_v, Color(0.80, 0.12, 1.0, 0.20))
		draw_arc(Vector2(0.0, -44.0), pulse_v, 0.0, TAU, 36, Color(0.95, 0.34, 1.0, 0.84), 2.5)

	# Barra de vida y rótulo de la Jefa del Piso 3 por encima de su silueta 1.5x (y = -104)
	var bar_w: float = 112.0
	var bar_h: float = 8.0
	var bar_pos: Vector2 = Vector2(-bar_w * 0.5, -104.0)
	var hp_ratio: float = clampf(current_health / maxf(1.0, max_health), 0.0, 1.0)
	draw_rect(Rect2(bar_pos - Vector2(1.0, 1.0), Vector2(bar_w + 2.0, bar_h + 2.0)), Color(0.04, 0.07, 0.10, 0.92))
	var bar_fill_c: Color = Color(0.86, 0.22, 1.0, 0.98) if is_serafin_shadow else Color(0.42, 0.94, 0.96, 0.96)
	draw_rect(Rect2(bar_pos, Vector2(bar_w * hp_ratio, bar_h)), bar_fill_c)

	var font: Font = ThemeDB.fallback_font
	if font:
		var lbl_c: Color = Color(0.96, 0.62, 1.0, 0.98) if is_serafin_shadow else Color(0.84, 0.98, 1.0, 0.96)
		draw_string(
			font,
			Vector2(-132.0, -110.0),
			"%s  (%d/%d)" % [boss_name, int(ceil(current_health)), int(round(max_health))],
			HORIZONTAL_ALIGNMENT_CENTER,
			264.0,
			10,
			lbl_c
		)

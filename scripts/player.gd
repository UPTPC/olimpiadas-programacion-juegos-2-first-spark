extends CharacterBody2D
class_name Player

## Rym - Portador de K-Setsúna y el Sello del Prisma (Fase 8 Completa)
## - Escala de Salud de 40.0 HP (20 Corazones: 1.0 HP = medio corazón, 2.0 HP = 1 corazón)
## - Ganancia de Mananita: +3.75% por golpe conectado (-25%), +7.5% por enemigo derrotado (-25%)
## - Habilidad Regreso del Abismo (Tecla G): Modal estilo Solo Leveling, canalización rúnica de 2.0s cancelable por daño,
##   teletransporte a Sala Chill (50% Mananita + 50% Estamina) o a Sala 0 (100% Mananita + 100% Estamina + 10.0 HP)

signal health_changed(current_hp: float, max_hp: float)
signal stamina_changed(current_stamina: float, max_stamina: float)
signal mananita_changed(current_mananita: float, max_mananita: float)
signal skill_cooldowns_changed(cd1_ratio: float, cd2_ratio: float, cd3_ratio: float)
signal key_status_changed(has_key: bool)
signal abyss_return_modal_requested
signal abyss_return_completed(target_coords: Vector2i)
signal player_died
signal player_wall_slam_stunned(source_boss: Node, stun_duration: float)

const KNOCKBACK_FORCE: float = 85.0
const VOID_REFLECT_PUSH_SCRIPT: GDScript = preload("res://scripts/void_reflect_push_effect.gd")
const PRISM_GAZE_EYES_FX_SCRIPT: GDScript = preload("res://scripts/prism_gaze_eyes_fx.gd")
const TULPA_FREE_PARALYZE_DURATION: float = 1.0
const TULPA_WALL_SLAM_STUN_DURATION: float = 3.0
const STAMINA_LOCK_DURATION: float = 0.75
const BLACK_FLASH_MAX_DIST: float = 220.0
const BLACK_FLASH_TRAIL_DURATION: float = 1.6
const ABYSS_RECALL_DURATION: float = 2.0
const ATTACK_BASE_FPS: float = 42.0 # Al 200% de Vel. Ataque -> 84 FPS (~0.36s para los 30 frames)

# Constantes de Estados Alterados (Charcos de Slimes del Piso 2)
const SLIME_MANA_DRAIN_RATE: float = 10.0         # 10 maná/s dentro y al salir (15 maná totales en 1.5s)
const SLIME_MANA_EXIT_DURATION: float = 1.5       # Duración residual al salir del charco de maná
const SLIME_DASH_SUPPRESS_DURATION: float = 5.0   # Bloqueo temporal de 1 dash (pausado encima)
const SLIME_POISON_DURATION: float = 2.0          # Veneno de 2.0s (pausado encima, baja al salir)
const SLIME_POISON_TICK_INTERVAL: float = 1.0     # Medio corazón (1.0 HP) cada 1.0s
const SLIME_POISON_TICK_DAMAGE: float = 1.0       # 1.0 HP = medio corazón en la escala de 40/60 HP
const SLIME_ACID_PUDDLE_TICK_INTERVAL: float = 0.75
const SLIME_SLOW_DURATION: float = 3.0            # Ralentización de 3.0s al salir (pausada encima)
const SLIME_SLOW_SPEED_MULT: float = 0.48         # Reducción de velocidad sobre/tras la baba viscosa
const OIL_SLOW_DURATION: float = 4.0              # Petróleo denso de Sloog: tarda 4.0s en quitarse
const OIL_SLOW_SPEED_MULT: float = 0.50           # Reducción de velocidad sobre/tras petróleo denso

# Constantes de Estados Alterados — Jefa del Piso 3 (Aire / Viento, independientes de los slimes)
const AIR_ICE_BUILDUP_DURATION: float = 3.0       # Acumulación en Hielo para congelarse (3.0s)
const AIR_ICE_FREEZE_DURATION: float = 2.0        # Duración de congelación completa (2.0s)
const AIR_ICE_SLOW_START_MULT: float = 0.86       # Ralentización inicial desde el segundo 0.0s (-14% vel.)
const AIR_ICE_SLOW_MAX_MULT: float = 0.34         # Ralentización máxima gradual antes de congelar (-66% vel. a los 3.0s)
const AIR_ICE_DECAY_RATE: float = 0.65            # Disipación progresiva de escarcha al salir
const AIR_ICE_POST_FREEZE_GRACE: float = 0.35     # Breve gracia tras descongelarse
const AIR_DARKNESS_START_DELAY: float = 1.0       # Oscurecimiento leve comienza a partir del 1.0s
const AIR_DARKNESS_MAX_ACCUM: float = 6.0         # Escala hasta 6.0s; al alcanzarlo -> Ceguera total
const AIR_BLIND_DURATION: float = 3.0             # Duración de ceguera total (3.0s)
const AIR_DARKNESS_DECAY_RATE: float = 1.25       # Aclarado progresivo al salir antes de los 6.0s
const AIR_FATIGUE_DRAIN_PERCENT_PER_SEC: float = 0.03 # Quita 3% de estamina máxima por segundo (4.5/s en 150)
const AIR_FATIGUE_RESIDUAL_DURATION: float = 2.0  # Duración residual de Cansancio al salir de la nube (2.0s)

enum AnimState {
	IDLE,
	WALK,
	IDLE_DIAGONAL,
	WALK_DIAGONAL,
	ATTACK,
	DEATH
}

const IDLE_SHEETS: Dictionary = {
	"east": "res://assets/sprites/player/idle_e.png",
	"ne": "res://assets/sprites/player/idle_ne.png",
	"nw": "res://assets/sprites/player/idle_nw.png",
	"north": "res://assets/sprites/player/idle_n.png",
	"se": "res://assets/sprites/player/idle_se.png",
	"sw": "res://assets/sprites/player/idle_sw.png",
	"south": "res://assets/sprites/player/idle_s.png",
	"west": "res://assets/sprites/player/idle_w.png"
}

const WALK_SHEETS: Dictionary = {
	"east": "res://assets/sprites/player/walk_e.png",
	"ne": "res://assets/sprites/player/walk_ne.png",
	"nw": "res://assets/sprites/player/walk_nw.png",
	"north": "res://assets/sprites/player/walk_n.png",
	"se": "res://assets/sprites/player/walk_se.png",
	"sw": "res://assets/sprites/player/walk_sw.png",
	"south": "res://assets/sprites/player/walk_s.png",
	"west": "res://assets/sprites/player/walk_w.png"
}

const ATTACK_SHEETS: Dictionary = {
	"east": "res://assets/sprites/player/attack_e.png",
	"ne": "res://assets/sprites/player/attack_ne.png",
	"nw": "res://assets/sprites/player/attack_nw.png",
	"north": "res://assets/sprites/player/attack_n.png",
	"se": "res://assets/sprites/player/attack_se.png",
	"sw": "res://assets/sprites/player/attack_sw.png",
	"south": "res://assets/sprites/player/attack_s.png",
	"west": "res://assets/sprites/player/attack_w.png"
}

const DEATH_SHEETS: Dictionary = {
	"east": "res://assets/sprites/player/death_e.png",
	"ne": "res://assets/sprites/player/death_ne.png",
	"nw": "res://assets/sprites/player/death_nw.png",
	"north": "res://assets/sprites/player/death_n.png",
	"se": "res://assets/sprites/player/death_se.png",
	"sw": "res://assets/sprites/player/death_sw.png",
	"south": "res://assets/sprites/player/death_s.png",
	"west": "res://assets/sprites/player/death_w.png"
}

@export_group("Movimiento")
@export var move_speed: float = 240.0
@export var acceleration: float = 1900.0
@export var friction: float = 2200.0

@export_group("Estamina y Dash (+50% Distancia = 712 px/s)")
@export var max_stamina: float = 100.0
@export var stamina_base_exp_rate: float = 0.07
@export var max_dashes: int = 2
@export var max_dash_charges: int = 2
@export var dash_recharge_cooldown: float = 2.5
@export var dash_speed: float = 712.0
@export var dash_duration: float = 0.15
@export var dash_stamina_cost: float = 1.0

@export_group("Mananita y Corte de K-Setsúna (Daño Real Numérico + Vel. Ataque 2.0x)")
@export var max_mananita: float = 100.0
@export var mana_gain_on_basic_hit: float = 3.75
@export var attack_damage: float = 12.0
@export var attack_speed_multiplier: float = 2.0
@export var attack_stamina_cost: float = 5.0
@export var attack_duration: float = 0.085
@export var attack_cooldown: float = 0.13
@export var attack_lunge_speed: float = 95.0

@export_group("Habilidades Oficiales K-Setsúna")
@export var black_flash_damage: float = 22.0
@export var skill1_damage_per_tick: float = 22.0
@export var skill1_stamina_cost: float = 20.0
@export var skill1_mana_cost: float = 20.0
@export var skill1_cooldown: float = 3.2

@export var skill2_damage: float = 44.0
@export var skill2_stamina_cost: float = 60.0
@export var skill2_mana_cost: float = 40.0
@export var skill2_cooldown: float = 5.0
@export var skill2_radius: float = 195.0
@export var skill2_repulsion_multiplier: float = 3.5
@export var skill2_shockwave_push_force: float = 675.0

@export var skill3_stamina_cost: float = 80.0
@export var skill3_mana_cost: float = 100.0
@export var skill3_cooldown: float = 10.0
@export var skill3_radius: float = 241.5 # +15% sobre 210.0
@export var ulti_zoom_scale: Vector2 = Vector2(1.32, 1.32)

@export_group("Vida (Escala Base 40 HP = 20 Corazones)")
@export var max_health: float = 40.0
@export var void_reflect_charges: int = 4
@export var next_room_scene: String = "res://scenes/dungeon_floor.tscn"

var current_health: float = 40.0
var current_stamina: float = 100.0
var current_mananita: float = 0.0
var has_room_key: bool = false
var modal_movement_locked: bool = false

var facing_dir: Vector2 = Vector2.DOWN
var attack_dir: Vector2 = Vector2.DOWN

# Estamina
var stamina_lock_timer: float = 0.0
var stamina_regen_elapsed: float = 0.0

# Dash
var dash_charges: int = 2
var dash_cooldown_timer: float = 0.0
var is_dashing: bool = false
var dash_timer: float = 0.0
var dash_dir: Vector2 = Vector2.DOWN
var ghost_trail: Array[Dictionary] = []

# Destello Negro
var is_black_flashing: bool = false
var black_flash_evolved: bool = false
var black_flash_dir: Vector2 = Vector2.RIGHT
var black_flash_target: Vector2 = Vector2.ZERO
var black_flash_speed: float = 1350.0
var black_flash_trail: Dictionary = {}
var black_flash_hit_ids: Array[int] = []
var black_flash_ignored_bodies: Array[PhysicsBody2D] = []

# Regreso del Abismo (Tecla G - Canalización de 2.0s)
var is_channeling_recall: bool = false
var recall_timer: float = 0.0
var recall_spin_angle: float = 0.0

# Ataque Básico K-Setsúna y Estado de Animación Explícito
var is_attacking: bool = false
var attack_anim_locked: bool = false
var active_attack_anim_name: StringName = &""
var attack_timer: float = 0.0
var attack_cooldown_timer: float = 0.0
var hit_targets: Array[int] = []

var anim_state: AnimState = AnimState.IDLE
var current_direction_key: String = "south"
var is_diagonal_facing: bool = false
var desired_anim_name: StringName = &"idle_south"

# Cooldowns de Habilidades
var skill1_cd_timer: float = 0.0
var skill2_cd_timer: float = 0.0
var skill3_cd_timer: float = 0.0

var skill2_wave_timer: float = 0.0
var ulti_active_timer: float = 0.0
var ulti_slashes: Array[Dictionary] = []
var is_casting_prism_gaze: bool = false
var prism_eyes_fx: CanvasLayer = null

# Daño, Invulnerabilidad, Elevación y Cámara
var invuln_timer: float = 0.0
var knockback_velocity: Vector2 = Vector2.ZERO
var stun_timer: float = 0.0
var is_wall_slammed: bool = false
var wall_slam_flash_timer: float = 0.0
var tulpa_knockback_tracking: bool = false
var tulpa_knockback_source: Node = null
var tulpa_knockback_elapsed: float = 0.0
var current_elevation: int = 0
var is_dead: bool = false
var gamepad_aim_reticle: Polygon2D = null
var death_anim_finished: bool = false
var active_death_anim_name: StringName = &""
var shake_strength: float = 0.0
var external_camera_controller: Node = null
var popup_text: String = ""
var popup_color: Color = Color.WHITE
var popup_timer: float = 0.0

# Estados alterados por Charcos de Slimes (Piso 2 — Estado Líquido)
var in_mana_puddle_count: int = 0
var mana_drain_residual_timer: float = 0.0
var dash_suppress_timer: float = 0.0
var dash_suppressed_active: bool = false

var in_acid_puddle_count: int = 0
var acid_puddle_tick_timer: float = 0.0
var poison_timer: float = 0.0
var poison_tick_accum: float = 0.0

var in_slow_puddle_count: int = 0
var slow_timer: float = 0.0

var in_oil_puddle_count: int = 0
var oil_slow_timer: float = 0.0

# Estados alterados independientes — Jefa del Piso 3 (Aire / Viento)
var in_air_ice_cloud_count: int = 0
var air_ice_accum: float = 0.0
var air_frozen_timer: float = 0.0
var air_ice_grace_timer: float = 0.0

var in_air_darkness_cloud_count: int = 0
var air_darkness_accum: float = 0.0
var air_blind_timer: float = 0.0

var in_air_fatigue_cloud_count: int = 0
var air_fatigue_residual_timer: float = 0.0

# Fuerza externa de atracción (Torbellino de la Jefa del Piso 3)
var external_pull_velocity: Vector2 = Vector2.ZERO
var air_blind_layer: CanvasLayer = null
var air_blind_overlay: Control = null

@onready var body_visual: Node2D = $BodyVisual
@onready var prism_aura: Polygon2D = $BodyVisual/PrismAura
@onready var anim: AnimatedSprite2D = $BodyVisual/AnimSprite
@onready var pending_placeholder: Node2D = $BodyVisual/PendingAnimPlaceholder
@onready var placeholder_body: Polygon2D = $BodyVisual/PendingAnimPlaceholder/PlaceholderBody
@onready var placeholder_accent: Polygon2D = $BodyVisual/PendingAnimPlaceholder/PlaceholderAccent
@onready var placeholder_label: Label = $BodyVisual/PendingAnimPlaceholder/PlaceholderLabel
@onready var cloak_back: Polygon2D = $BodyVisual/CloakBack
@onready var torso_poly: Polygon2D = $BodyVisual/Torso
@onready var scarf_poly: Polygon2D = $BodyVisual/Scarf
@onready var head_poly: Polygon2D = $BodyVisual/Head
@onready var left_eye: Polygon2D = $BodyVisual/LeftEye
@onready var right_eye: Polygon2D = $BodyVisual/RightEye
@onready var ksexuna_pivot: Node2D = $KsexunaPivot
@onready var ksexuna_hitbox: Area2D = $KsexunaPivot/KsexunaHitbox
@onready var blade_visual: Polygon2D = $KsexunaPivot/KsexunaHitbox/BladeVisual
@onready var camera: Camera2D = $Camera2D


func _ready() -> void:
	add_to_group("player")
	_setup_input_actions()
	_setup_animated_sprite()
	set_elevation_level(0)
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	wall_min_slide_angle = deg_to_rad(15.0)
	dash_charges = max_dash_charges
	blade_visual.visible = false
	ksexuna_hitbox.monitoring = false
	ksexuna_hitbox.monitorable = false
	if not ksexuna_hitbox.body_entered.is_connected(_on_ksexuna_body_entered):
		ksexuna_hitbox.body_entered.connect(_on_ksexuna_body_entered)
	if not ksexuna_hitbox.area_entered.is_connected(_on_ksexuna_area_entered):
		ksexuna_hitbox.area_entered.connect(_on_ksexuna_area_entered)

	_load_from_game_state()

	health_changed.emit(current_health, max_health)
	stamina_changed.emit(current_stamina, max_stamina)
	mananita_changed.emit(current_mananita, max_mananita)
	skill_cooldowns_changed.emit(1.0, 1.0, 1.0)
	key_status_changed.emit(has_room_key)
	_setup_air_blindness_overlay()

	if GameState.pending_3d_death:
		GameState.pending_3d_death = false
		current_health = 0.0
		health_changed.emit(0.0, max_health)
		call_deferred("_die")


func _load_from_game_state() -> void:
	max_health = GameState.player_max_hp
	current_health = clampf(GameState.player_hp, 0.0 if GameState.pending_3d_death else 1.0, max_health)
	current_mananita = clampf(GameState.player_mananita, 0.0, max_mananita)
	max_stamina = GameState.player_max_stamina
	current_stamina = clampf(GameState.player_stamina, 0.0, max_stamina)
	move_speed = GameState.player_move_speed
	max_dashes = GameState.player_max_dashes
	max_dash_charges = max_dashes
	dash_charges = max_dash_charges
	attack_speed_multiplier = GameState.player_attack_speed_multiplier
	attack_duration = 0.22 / maxf(0.1, attack_speed_multiplier)
	attack_cooldown = 0.26 / maxf(0.1, attack_speed_multiplier)
	_sync_attack_anim_speed()
	attack_damage = GameState.player_basic_damage
	black_flash_damage = GameState.player_black_flash_damage
	skill1_damage_per_tick = black_flash_damage
	black_flash_evolved = GameState.black_flash_evolved
	void_reflect_charges = GameState.void_reflect_charges


func _sync_to_game_state() -> void:
	GameState.save_player_state(self)


func _setup_input_actions() -> void:
	# Delega al gestor persistente de GameState (user://keybinds.cfg) para no sobrescribir reasignaciones del jugador
	GameState.ensure_keybinds_initialized()


func _action_has_key(action_name: String, keycode: int) -> bool:
	for ev: InputEvent in InputMap.action_get_events(action_name):
		if ev is InputEventKey and (ev.physical_keycode == keycode or ev.keycode == keycode):
			return true
	return false


func _action_has_mouse_button(action_name: String, btn: MouseButton) -> bool:
	for ev: InputEvent in InputMap.action_get_events(action_name):
		if ev is InputEventMouseButton and ev.button_index == btn:
			return true
	return false


func _input(event: InputEvent) -> void:
	if modal_movement_locked:
		return

	if event is InputEventMouseButton:
		var hovered: Control = get_viewport().gui_get_hovered_control()
		if hovered != null and (hovered is Button):
			return

	if is_dead:
		if death_anim_finished and (event.is_action_pressed("skill_prism_gaze") or event.is_action_pressed("respawn_checkpoint")):
			GameState.reset_run()
			get_tree().reload_current_scene()
		return

	if event.is_action_pressed("respawn_checkpoint"):
		GameState.reset_run()
		get_tree().reload_current_scene()
		return

	if is_channeling_recall or stun_timer > 0.0 or air_frozen_timer > 0.0:
		return

	if event.is_action_pressed("skill_abyss_return"):
		_try_request_abyss_return()
		return

	if event.is_action_pressed("dash") and not is_dashing and not is_black_flashing:
		_try_start_dash()

	if event.is_action_pressed("attack_basic") and attack_cooldown_timer <= 0.0 and not is_attacking and not is_black_flashing:
		var use_mouse: bool = event is InputEventMouseButton
		_try_start_attack(use_mouse)

	if event.is_action_pressed("skill_black_flash") and skill1_cd_timer <= 0.0 and not is_black_flashing:
		_try_cast_destello_negro()

	if event.is_action_pressed("skill_void_reflect") and skill2_cd_timer <= 0.0:
		_try_cast_reflejo_del_vacio()

	if event.is_action_pressed("skill_prism_gaze") and skill3_cd_timer <= 0.0:
		_try_cast_mirada_del_prisma()


func _physics_process(delta: float) -> void:
	_update_timers_and_resources(delta)
	_update_camera_effects(delta)
	_update_gamepad_aim_reticle()

	if is_dead:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)
		move_and_slide()
		queue_redraw()
		return

	if modal_movement_locked:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)
		move_and_slide()
		if not is_attacking and not attack_anim_locked:
			_play_idle_for_current_direction()
		elif anim and anim.visible and anim.is_playing():
			anim.pause()
		queue_redraw()
		return

	# Estado de parálisis / stun (1.0s tras empuje en espacio libre o 3.0s al estrellarse contra pared/pilar)
	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - delta)
		if wall_slam_flash_timer > 0.0:
			wall_slam_flash_timer = maxf(0.0, wall_slam_flash_timer - delta)
		if tulpa_knockback_tracking:
			tulpa_knockback_elapsed += delta
		if knockback_velocity.length_squared() > 0.5:
			velocity = knockback_velocity
			knockback_velocity = knockback_velocity.lerp(Vector2.ZERO, 9.5 * delta)
		else:
			knockback_velocity = Vector2.ZERO
			velocity = Vector2.ZERO
			tulpa_knockback_tracking = false

		var prev_stun_pos: Vector2 = global_position
		move_and_slide()

		# Detección de impacto contra pared, límite de sala o pilar durante el retroceso de Tulpa
		if tulpa_knockback_tracking:
			var hit_solid_wall: bool = false
			for c_idx in range(get_slide_collision_count()):
				var col_info: KinematicCollision2D = get_slide_collision(c_idx)
				if col_info != null and (col_info.get_collider() is StaticBody2D):
					hit_solid_wall = true
					break
			if hit_solid_wall:
				tulpa_knockback_tracking = false
				is_wall_slammed = true
				wall_slam_flash_timer = 0.55
				knockback_velocity = Vector2.ZERO
				velocity = Vector2.ZERO
				stun_timer = TULPA_WALL_SLAM_STUN_DURATION
				add_camera_shake(8.5)
				_show_popup("¡IMPACTO CONTRA PARED! STUN 3.0s", Color(1.0, 0.28, 0.34))
				if tulpa_knockback_source != null and is_instance_valid(tulpa_knockback_source) and tulpa_knockback_source.has_method("on_player_wall_slammed"):
					tulpa_knockback_source.call("on_player_wall_slammed", self, TULPA_WALL_SLAM_STUN_DURATION)
				player_wall_slam_stunned.emit(tulpa_knockback_source, TULPA_WALL_SLAM_STUN_DURATION)
			elif tulpa_knockback_elapsed >= 0.48 or knockback_velocity.length() <= 28.0:
				tulpa_knockback_tracking = false

		if stun_timer <= 0.0:
			is_wall_slammed = false
			tulpa_knockback_tracking = false
			tulpa_knockback_source = null
			_show_popup("¡RECUPERADO!", Color(0.45, 0.96, 1.0))

		_update_directional_sprite(delta, Vector2.ZERO, global_position - prev_stun_pos)
		_update_visual_feedback()
		queue_redraw()
		return

	# Estado de Congelación (Efecto de Hielo de la Jefa del Piso 3: 3.0s acumulado -> 2.0s congelado)
	if air_frozen_timer > 0.0:
		velocity = external_pull_velocity * 0.25
		external_pull_velocity = Vector2.ZERO
		move_and_slide()
		if anim and anim.visible and anim.is_playing():
			anim.pause()
		_update_visual_feedback()
		queue_redraw()
		return

	# Canalización inmovilizada de 2.0 segundos de Regreso del Abismo
	if is_channeling_recall:
		velocity = Vector2.ZERO
		recall_spin_angle += delta * 5.0
		recall_timer -= delta
		if recall_timer <= 0.0:
			_complete_abyss_return_teleport()
		move_and_slide()
		_play_idle_for_current_direction()
		_update_visual_feedback()
		queue_redraw()
		return

	if is_black_flashing:
		var prev_bf_pos: Vector2 = global_position
		var to_target: Vector2 = black_flash_target - global_position
		var step_dist: float = black_flash_speed * delta
		_spawn_ghost_point()
		if to_target.length() <= step_dist:
			var col_end: KinematicCollision2D = move_and_collide(to_target)
			if col_end != null and black_flash_evolved:
				var c_obj: Object = col_end.get_collider()
				if c_obj is Node and (c_obj as Node).is_in_group("destructible_solid_blocks"):
					_shatter_solid_block(c_obj as Node)
					move_and_collide(to_target)
			is_black_flashing = false
			_clear_black_flash_pass_through()
			velocity = Vector2.ZERO
		else:
			var col: KinematicCollision2D = move_and_collide(to_target.normalized() * step_dist)
			if col != null:
				var c_obj: Object = col.get_collider()
				if black_flash_evolved and c_obj is Node and (c_obj as Node).is_in_group("destructible_solid_blocks"):
					_shatter_solid_block(c_obj as Node)
				else:
					is_black_flashing = false
					_clear_black_flash_pass_through()
					velocity = Vector2.ZERO
		if black_flash_evolved:
			_break_destructible_blocks_along_segment(prev_bf_pos, global_position)
		if not black_flash_trail.is_empty():
			black_flash_trail["to"] = global_position
		_apply_black_flash_hits_along_segment(prev_bf_pos, global_position)
		_update_visual_feedback()
		queue_redraw()
		return

	var input_vec: Vector2 = _get_8dir_input()
	if input_vec.length_squared() > 0.001 and not is_dashing:
		facing_dir = input_vec
		_update_eyes_direction()

	if is_dashing:
		velocity = dash_dir * dash_speed
		_spawn_ghost_point()
	else:
		var slow_mult: float = 1.0
		if in_slow_puddle_count > 0 or slow_timer > 0.0:
			slow_mult = minf(slow_mult, SLIME_SLOW_SPEED_MULT)
		if in_oil_puddle_count > 0 or oil_slow_timer > 0.0:
			slow_mult = minf(slow_mult, OIL_SLOW_SPEED_MULT)
		slow_mult = minf(slow_mult, get_air_ice_speed_multiplier())
		var eff_speed: float = move_speed * slow_mult
		var target_vel: Vector2 = input_vec * eff_speed
		if is_attacking and attack_timer > attack_duration * 0.55:
			target_vel = attack_dir * attack_lunge_speed
		if target_vel.length_squared() > 0.0:
			velocity = velocity.move_toward(target_vel, acceleration * delta)
		else:
			velocity = velocity.move_toward(Vector2.ZERO, friction * delta)

		if knockback_velocity.length_squared() > 0.5:
			velocity += knockback_velocity
			knockback_velocity = knockback_velocity.lerp(Vector2.ZERO, 14.0 * delta)
		else:
			knockback_velocity = Vector2.ZERO

		# Atracción moderada del Torbellino de la Jefa del Piso 3 (permite maniobrar o escapar con Dash)
		if external_pull_velocity.length_squared() > 0.01:
			velocity += external_pull_velocity

	external_pull_velocity = Vector2.ZERO

	var pos_before_move: Vector2 = global_position
	move_and_slide()
	var actual_displacement: Vector2 = global_position - pos_before_move

	# Evitar desviación lateral de 90° al caminar perpendicularmente contra un muro (permitiendo deslizamiento solo en diagonal)
	var is_pure_cardinal: bool = input_vec.length_squared() > 0.01 and ((absf(input_vec.x) < 0.01) != (absf(input_vec.y) < 0.01))
	if is_pure_cardinal and not is_dashing and get_slide_collision_count() > 0:
		var in_dir: Vector2 = input_vec.normalized()
		for c_idx in range(get_slide_collision_count()):
			var col_info: KinematicCollision2D = get_slide_collision(c_idx)
			if col_info != null and absf(col_info.get_normal().dot(in_dir)) > 0.85:
				if absf(input_vec.x) > 0.5:
					velocity.y = 0.0
					global_position.y = pos_before_move.y
				else:
					velocity.x = 0.0
					global_position.x = pos_before_move.x
				actual_displacement = global_position - pos_before_move
				break

	if is_attacking and ksexuna_hitbox.monitoring:
		for area in ksexuna_hitbox.get_overlapping_areas():
			_on_ksexuna_area_entered(area)
		for body in ksexuna_hitbox.get_overlapping_bodies():
			_on_ksexuna_body_entered(body)

	_update_directional_sprite(delta, input_vec, actual_displacement)
	_update_visual_feedback()
	queue_redraw()


## Regreso del Abismo (Tecla G)
func _try_request_abyss_return() -> void:
	if GameState.is_fixed_floor():
		_show_popup("Regreso del Abismo no disponible en la Sala del Trono", Color("#38BDF8"))
		return
	if GameState.is_room_in_lockdown:
		_show_popup("No puedes usar Regreso del Abismo en combate", Color("#EF4444"))
		return
	abyss_return_modal_requested.emit()


func start_abyss_return_channel() -> void:
	if GameState.is_room_in_lockdown:
		_show_popup("No puedes usar Regreso del Abismo en combate", Color("#EF4444"))
		return

	var has_chill_cp: bool = GameState.has_chill_checkpoint_on_floor()
	var req_mana: float = 50.0 if has_chill_cp else 100.0
	var req_stam: float = 50.0 if has_chill_cp else 100.0

	if current_mananita < req_mana:
		_show_popup("MANANITA INSUFICIENTE (%d%% REQUERIDO)" % int(round(req_mana)), Color(0.75, 0.45, 1.0))
		return
	if current_stamina < req_stam:
		_show_popup("ESTAMINA INSUFICIENTE (%d%% REQUERIDO)" % int(round(req_stam)), Color(0.95, 0.75, 0.25))
		return

	_end_attack()
	is_dashing = false
	is_black_flashing = false
	_clear_black_flash_pass_through()
	is_channeling_recall = true
	recall_timer = ABYSS_RECALL_DURATION
	recall_spin_angle = 0.0
	velocity = Vector2.ZERO
	_show_popup("CANALIZANDO REGRESO DEL ABISMO (2.0s)...", Color("#38BDF8"))


func _complete_abyss_return_teleport() -> void:
	is_channeling_recall = false
	var has_chill_cp: bool = GameState.has_chill_checkpoint_on_floor()
	var target_coords: Vector2i = GameState.checkpoint_coords if has_chill_cp else GameState.START_COORDS

	if has_chill_cp:
		# Si existe un Checkpoint activo (Sala Chill): consume 50% Mananita y 50% Estamina
		_consume_mananita(50.0)
		_consume_stamina(50.0)
	else:
		# Si NO existe Checkpoint en el piso: consume 100% Mananita, 100% Estamina y 10.0 HP (5 corazones), dejando mínimo 1.0 HP
		_consume_mananita(100.0)
		_consume_stamina(100.0)
		current_health = maxf(1.0, current_health - 10.0)
		health_changed.emit(current_health, max_health)

	global_position = GameState.macro_to_world_center(target_coords)
	GameState.current_room_coords = target_coords
	GameState.player_world_pos = global_position
	_sync_to_game_state()
	abyss_return_completed.emit(target_coords)
	_show_popup("¡REGRESO DEL ABISMO COMPLETADO!", Color("#38BDF8"))


func _get_8dir_input() -> Vector2:
	var raw: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if raw.length_squared() < 0.01:
		return Vector2.ZERO
	var angle: float = snappedf(raw.angle(), PI / 4.0)
	return Vector2.from_angle(angle).normalized()


## Dirección de apuntado en modo GAMEPAD: stick derecho si supera la deadzone,
## si no, la última dirección de movimiento (last_facing_dir = facing_dir).
func _get_gamepad_aim_dir() -> Vector2:
	var aim_vec: Vector2 = Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down", GameState.GAMEPAD_DEADZONE_AIM)
	if aim_vec.length() > GameState.GAMEPAD_DEADZONE_AIM:
		return aim_vec.normalized()
	return facing_dir if facing_dir.length_squared() > 0.01 else Vector2.DOWN


## Retícula direccional discreta alrededor de Rym (solo con mando activo)
func _update_gamepad_aim_reticle() -> void:
	var use_pad: bool = GameState.active_input_device == GameState.DEVICE_GAMEPAD and not is_dead
	if not use_pad:
		if gamepad_aim_reticle != null and is_instance_valid(gamepad_aim_reticle):
			gamepad_aim_reticle.visible = false
		return
	if gamepad_aim_reticle == null or not is_instance_valid(gamepad_aim_reticle):
		gamepad_aim_reticle = Polygon2D.new()
		gamepad_aim_reticle.name = "GamepadAimReticle"
		gamepad_aim_reticle.z_index = 60
		gamepad_aim_reticle.polygon = PackedVector2Array([Vector2(12.0, 0.0), Vector2(-5.0, -7.0), Vector2(-2.0, 0.0), Vector2(-5.0, 7.0)])
		gamepad_aim_reticle.color = Color(0.55, 0.92, 1.0, 0.75)
		add_child(gamepad_aim_reticle)
	gamepad_aim_reticle.visible = true
	var aim_d: Vector2 = _get_gamepad_aim_dir()
	gamepad_aim_reticle.position = Vector2(0.0, -24.0) + aim_d * 54.0
	gamepad_aim_reticle.rotation = aim_d.angle()


func _consume_stamina(cost: float) -> bool:
	if current_stamina < cost:
		_show_popup("ESTAMINA INSUFICIENTE (%d%%)" % int(round(cost)), Color(0.95, 0.75, 0.25))
		return false
	current_stamina = maxf(0.0, current_stamina - cost)
	stamina_lock_timer = STAMINA_LOCK_DURATION
	stamina_regen_elapsed = 0.0
	stamina_changed.emit(current_stamina, max_stamina)
	_sync_to_game_state()
	return true


func _consume_mananita(cost: float) -> bool:
	if current_mananita < cost:
		_show_popup("MANANITA INSUFICIENTE (%d%%)" % int(round(cost)), Color(0.75, 0.45, 1.0))
		return false
	current_mananita = maxf(0.0, current_mananita - cost)
	mananita_changed.emit(current_mananita, max_mananita)
	_sync_to_game_state()
	return true


func gain_mananita(amount: float) -> void:
	if amount <= 0.0:
		return
	current_mananita = clampf(current_mananita + amount, 0.0, max_mananita)
	mananita_changed.emit(current_mananita, max_mananita)
	_sync_to_game_state()


func _try_start_dash() -> void:
	if dash_charges <= 0:
		_show_popup("DASH EN ENFRIAMIENTO (%.1fs)" % dash_cooldown_timer, Color(0.65, 0.85, 1.0))
		return
	if not _consume_stamina(dash_stamina_cost):
		return

	dash_charges -= 1
	if dash_charges <= 0:
		dash_cooldown_timer = dash_recharge_cooldown

	var input_vec: Vector2 = _get_8dir_input()
	dash_dir = input_vec if input_vec.length_squared() > 0.01 else facing_dir
	if GameState.active_input_device == GameState.DEVICE_GAMEPAD:
		var dash_aim: Vector2 = Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down", GameState.GAMEPAD_DEADZONE_AIM)
		if dash_aim.length() > GameState.GAMEPAD_DEADZONE_AIM:
			dash_dir = dash_aim.normalized()
	facing_dir = dash_dir
	_update_eyes_direction()

	is_dashing = true
	dash_timer = dash_duration


func _try_start_attack(use_mouse: bool) -> void:
	if not _consume_stamina(attack_stamina_cost):
		return
	if GameState.active_input_device == GameState.DEVICE_GAMEPAD:
		attack_dir = _get_gamepad_aim_dir()
	elif use_mouse:
		var to_mouse: Vector2 = get_global_mouse_position() - (global_position + Vector2(0.0, -24.0))
		attack_dir = to_mouse.normalized() if to_mouse.length_squared() > 1.0 else facing_dir
	else:
		attack_dir = facing_dir

	facing_dir = attack_dir
	_update_eyes_direction()

	is_attacking = true
	attack_anim_locked = true
	anim_state = AnimState.ATTACK
	var atk_dir_key: String = _get_8dir_key_from_vector(attack_dir)
	current_direction_key = atk_dir_key
	is_diagonal_facing = atk_dir_key in ["ne", "nw", "se", "sw"]
	active_attack_anim_name = _resolve_attack_anim_name(atk_dir_key, attack_dir)
	desired_anim_name = active_attack_anim_name

	attack_timer = attack_duration
	attack_cooldown_timer = attack_cooldown
	hit_targets.clear()

	ksexuna_pivot.rotation = attack_dir.angle()
	# Si existe animación sprite real de ataque (con corte energético incluido), ocultar el triángulo procedural
	blade_visual.visible = not _has_populated_animation(active_attack_anim_name)
	ksexuna_hitbox.monitoring = true
	_apply_attack_animation(active_attack_anim_name, true)


func _try_cast_destello_negro() -> void:
	if current_mananita < skill1_mana_cost:
		_show_popup("REQUIERE 20% MANANITA", Color(0.75, 0.45, 1.0))
		return
	if current_stamina < skill1_stamina_cost:
		_show_popup("REQUIERE 20% ESTAMINA", Color(0.95, 0.75, 0.25))
		return

	_consume_stamina(skill1_stamina_cost)
	_consume_mananita(skill1_mana_cost)
	skill1_cd_timer = skill1_cooldown

	var to_cursor: Vector2 = get_global_mouse_position() - global_position
	var dir: Vector2 = to_cursor.normalized() if to_cursor.length_squared() > 4.0 else facing_dir
	if GameState.active_input_device == GameState.DEVICE_GAMEPAD:
		dir = _get_gamepad_aim_dir()
	GameState.gamepad_rumble(0.6, 0.85, 0.18)
	facing_dir = dir
	_update_eyes_direction()

	var start_pos: Vector2 = global_position
	var target_pos: Vector2 = start_pos + dir * BLACK_FLASH_MAX_DIST

	var best_enemy: Node2D = null
	var best_proj: float = BLACK_FLASH_MAX_DIST + 1.0
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy) and enemy is Node2D:
			var to_enemy: Vector2 = enemy.global_position - start_pos
			var proj: float = to_enemy.dot(dir)
			if proj > 10.0 and proj <= BLACK_FLASH_MAX_DIST:
				var perp_dist: float = (to_enemy - dir * proj).length()
				if perp_dist <= 48.0 and proj < best_proj:
					best_proj = proj
					best_enemy = enemy

	if best_enemy != null:
		var enemy_facing: Vector2 = best_enemy.get("facing_direction") if best_enemy.get("facing_direction") != null else Vector2.DOWN
		var back_pos: Vector2 = best_enemy.global_position - enemy_facing.normalized() * 40.0
		var dist_to_back: float = start_pos.distance_to(back_pos)
		if dist_to_back <= BLACK_FLASH_MAX_DIST:
			target_pos = back_pos
		else:
			target_pos = start_pos + (back_pos - start_pos).normalized() * BLACK_FLASH_MAX_DIST

	is_black_flashing = true
	_begin_black_flash_pass_through()
	black_flash_dir = dir
	black_flash_target = target_pos
	black_flash_hit_ids.clear()
	invuln_timer = maxf(invuln_timer, 0.25)

	black_flash_trail = {
		"from": start_pos,
		"to": target_pos,
		"dir": dir,
		"timer": BLACK_FLASH_TRAIL_DURATION,
		"tick_timer": 0.0
	}
	if black_flash_evolved:
		_show_popup("¡DESTELLO NEGRO EVOLUCIONADO! (%d)" % int(round(black_flash_damage)), Color(0.35, 0.78, 1.0))
	else:
		_show_popup("¡DESTELLO NEGRO! (%d)" % int(round(black_flash_damage)), Color(0.35, 0.55, 1.0))


func _begin_black_flash_pass_through() -> void:
	_clear_black_flash_pass_through()
	if get_tree() == null:
		return
	# Destello Negro atraviesa enemigos/gólems sin quedar bloqueado por sus cuerpos (sigue chocando contra muros sólidos)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy) and enemy is PhysicsBody2D:
			var pb: PhysicsBody2D = enemy as PhysicsBody2D
			add_collision_exception_with(pb)
			black_flash_ignored_bodies.append(pb)


func _clear_black_flash_pass_through() -> void:
	for pb in black_flash_ignored_bodies:
		if pb != null and is_instance_valid(pb):
			remove_collision_exception_with(pb)
	black_flash_ignored_bodies.clear()


func _shatter_solid_block(block_node: Node) -> void:
	if not is_instance_valid(block_node):
		return
	if GameState.current_floor == 1 and block_node.is_in_group("floor1_boss_barriers"):
		return
	if block_node.has_method("destroy_by_black_flash"):
		block_node.call("destroy_by_black_flash")
	else:
		block_node.queue_free()
	add_camera_shake(3.2)


func _break_destructible_blocks_along_segment(p_start: Vector2, p_end: Vector2) -> void:
	for blk in get_tree().get_nodes_in_group("destructible_solid_blocks"):
		if is_instance_valid(blk) and blk is Node2D:
			var closest: Vector2 = Geometry2D.get_closest_point_to_segment((blk as Node2D).global_position, p_start, p_end)
			if closest.distance_to((blk as Node2D).global_position) <= 58.0:
				_shatter_solid_block(blk)


func _apply_black_flash_hits_along_segment(p_start: Vector2, p_end: Vector2) -> void:
	for proj in get_tree().get_nodes_in_group("cuttable_projectiles"):
		if is_instance_valid(proj) and proj is Node2D and proj.has_method("cut_by_player_attack"):
			var cp: Vector2 = Geometry2D.get_closest_point_to_segment((proj as Node2D).global_position, p_start, p_end)
			if cp.distance_to((proj as Node2D).global_position) <= 44.0:
				proj.call("cut_by_player_attack")
	# Recurso de emergencia: Destello Negro evolucionado atraviesa/parte las olas parciales del Jefe del Piso 2
	if black_flash_evolved:
		for wave in get_tree().get_nodes_in_group("tulpa_passable_waves"):
			if is_instance_valid(wave) and wave is Node2D and wave.has_method("pass_through_with_black_flash"):
				var cw: Vector2 = Geometry2D.get_closest_point_to_segment((wave as Node2D).global_position, p_start, p_end)
				if cw.distance_to((wave as Node2D).global_position) <= 120.0:
					wave.call("pass_through_with_black_flash")
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy) and enemy is Node2D and enemy.has_method("take_damage"):
			var eid: int = enemy.get_instance_id()
			if eid in black_flash_hit_ids:
				continue
			var blade_start: Vector2 = p_start + Vector2(0.0, -34.0)
			var blade_end: Vector2 = p_end + Vector2(0.0, -34.0)
			var area_only_hurtbox: bool = enemy.is_in_group("uses_area_hurtbox_only")
			var body_hit_ok: bool = false
			if not area_only_hurtbox:
				var closest: Vector2 = Geometry2D.get_closest_point_to_segment((enemy as Node2D).global_position, p_start, p_end)
				body_hit_ok = closest.distance_to((enemy as Node2D).global_position) <= 50.0
			var body_hb = enemy.get_node_or_null("BodyHitbox")
			if not body_hit_ok and is_instance_valid(body_hb) and body_hb is Node2D:
				var bh_closest: Vector2 = Geometry2D.get_closest_point_to_segment((body_hb as Node2D).global_position, blade_start, blade_end)
				body_hit_ok = bh_closest.distance_to((body_hb as Node2D).global_position) <= 44.0
			var wp_node_pre = enemy.get_node_or_null("WeakPointHitbox")
			if not body_hit_ok and is_instance_valid(wp_node_pre) and wp_node_pre is Node2D:
				var wp_pre_pos: Vector2 = (wp_node_pre as Node2D).global_position
				var wp_pre_closest: Vector2 = Geometry2D.get_closest_point_to_segment(wp_pre_pos, blade_start, blade_end)
				body_hit_ok = wp_pre_closest.distance_to(wp_pre_pos) <= 36.0
			if body_hit_ok:
				black_flash_hit_ids.append(eid)
				var hit_wp: bool = false
				if enemy.has_method("is_crystal_vulnerable") and bool(enemy.call("is_crystal_vulnerable")):
					hit_wp = true
				else:
					var wp_node = enemy.get_node_or_null("WeakPointHitbox")
					if is_instance_valid(wp_node) and wp_node is Node2D:
						var wp_pos: Vector2 = (wp_node as Node2D).global_position
						var wp_closest_blade: Vector2 = Geometry2D.get_closest_point_to_segment(wp_pos, blade_start, blade_end)
						var wp_closest_ground: Vector2 = Geometry2D.get_closest_point_to_segment(wp_pos, p_start, p_end)
						hit_wp = (wp_closest_blade.distance_to(wp_pos) <= 34.0) or (wp_closest_ground.distance_to(wp_pos) <= 32.0)

				if black_flash_evolved:
					# Empuje direccional hacia donde Rym apunta (nunca atrae al enemigo hacia Rym)
					# Empuje residual reducido un -20% (x0.80): 2.4 -> 1.92
					var evo_push_mult: float = 2.4 * 0.80
					var push_origin: Vector2 = (enemy as Node2D).global_position - black_flash_dir * 48.0
					enemy.call("take_damage", black_flash_damage, push_origin, hit_wp, evo_push_mult)
					if enemy.has_method("apply_repulsion"):
						enemy.call("apply_repulsion", push_origin, evo_push_mult)
				else:
					# Destello Negro base (Piso 1): 22 de daño sin rompemuros ni empuje
					enemy.call("take_damage", black_flash_damage, Vector2.ZERO, hit_wp, 0.0)


func _try_cast_reflejo_del_vacio() -> void:
	if current_mananita < skill2_mana_cost:
		_show_popup("REQUIERE 40% MANANITA", Color(0.75, 0.45, 1.0))
		return
	if current_stamina < skill2_stamina_cost:
		_show_popup("REQUIERE 60% ESTAMINA", Color(0.95, 0.75, 0.25))
		return

	_consume_stamina(skill2_stamina_cost)
	_consume_mananita(skill2_mana_cost)
	skill2_cd_timer = skill2_cooldown
	skill2_wave_timer = 0.42
	invuln_timer = maxf(invuln_timer, 0.35)

	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy) and enemy is Node2D and not enemy.is_queued_for_deletion():
			var e_elev = enemy.get("elevation_level")
			if e_elev != null and int(e_elev) != current_elevation:
				continue
			if enemy.get("is_submerged_hidden") == true or enemy.get("is_dying") == true:
				continue
			var diff_e: Vector2 = (enemy as Node2D).global_position - global_position
			var dist_e: float = diff_e.length()
			if dist_e <= skill2_radius:
				var push_dir_e: Vector2 = diff_e.normalized() if dist_e > 0.01 else facing_dir
				if enemy.has_method("take_damage"):
					enemy.call("take_damage", skill2_damage, global_position, false, 0.0)
				if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
					continue
				var hp_after = enemy.get("current_health")
				if (hp_after != null and float(hp_after) <= 0.0) or enemy.get("is_dying") == true:
					continue
				# Empuje controlado (100% en mobs/gólems, 50% en jefes) + mini-stun de 0.5s al terminar el recorrido
				var is_boss_e: bool = (
					enemy.is_in_group("boss")
					or enemy.is_in_group("final_boss")
					or enemy.is_in_group("rank_epico")
					or enemy.is_in_group("rank_final_boss")
				)
				if enemy is CharacterBody2D and VOID_REFLECT_PUSH_SCRIPT != null:
					var existing_fx: Node = enemy.get_node_or_null("VoidReflectPushEffect")
					var fx: Node2D = existing_fx as Node2D
					if fx == null:
						fx = Node2D.new()
						fx.name = "VoidReflectPushEffect"
						fx.set_script(VOID_REFLECT_PUSH_SCRIPT)
						enemy.add_child(fx)
					var falloff: float = lerpf(1.0, 0.78, clampf(dist_e / maxf(1.0, skill2_radius), 0.0, 1.0))
					fx.call("setup_push", enemy as CharacterBody2D, push_dir_e, is_boss_e, skill2_shockwave_push_force * falloff)
				elif enemy.has_method("apply_repulsion"):
					enemy.call("apply_repulsion", global_position, skill2_repulsion_multiplier * (0.50 if is_boss_e else 1.0))

	add_camera_shake(4.2)
	_show_popup("¡REFLEJO DEL VACÍO — ONDA EXPANSIVA!", Color(0.35, 0.78, 1.0))


func _try_cast_mirada_del_prisma() -> void:
	if is_casting_prism_gaze:
		return
	if current_mananita < skill3_mana_cost:
		_show_popup("REQUIERE 100% MANANITA", Color(0.82, 0.38, 1.0))
		return
	if current_stamina < skill3_stamina_cost:
		_show_popup("REQUIERE 80% ESTAMINA", Color(0.95, 0.75, 0.25))
		return

	_consume_stamina(skill3_stamina_cost)
	_consume_mananita(skill3_mana_cost)
	skill3_cd_timer = skill3_cooldown
	invuln_timer = maxf(invuln_timer, 1.15)
	is_casting_prism_gaze = true

	if prism_eyes_fx != null and is_instance_valid(prism_eyes_fx):
		prism_eyes_fx.queue_free()
		prism_eyes_fx = null

	if PRISM_GAZE_EYES_FX_SCRIPT != null:
		var fx: CanvasLayer = CanvasLayer.new()
		fx.set_script(PRISM_GAZE_EYES_FX_SCRIPT)
		fx.connect("eyes_opened", _execute_mirada_del_prisma_burst)
		fx.connect("fx_finished", _on_prism_eyes_fx_finished)
		add_child(fx)
		prism_eyes_fx = fx
	else:
		_execute_mirada_del_prisma_burst()


func _execute_mirada_del_prisma_burst() -> void:
	is_casting_prism_gaze = false
	if is_dead:
		return

	ulti_active_timer = 0.85
	invuln_timer = maxf(invuln_timer, 0.90)

	ulti_slashes.clear()
	for i in range(12):
		var a1: float = randf() * TAU
		var a2: float = a1 + PI + randf_range(-0.6, 0.6)
		ulti_slashes.append({
			"p1": Vector2.from_angle(a1) * skill3_radius,
			"p2": Vector2.from_angle(a2) * skill3_radius
		})

	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy) and enemy is Node2D and global_position.distance_to(enemy.global_position) <= skill3_radius:
			var hp_pct: float = 0.90
			if enemy.is_in_group("boss"):
				hp_pct = 0.18
			elif enemy.is_in_group("iron_skeletons"):
				hp_pct = 0.45
			elif enemy.is_in_group("elite_enemies"):
				hp_pct = 0.60
			else:
				hp_pct = 0.90

			if enemy.has_method("apply_true_percent_damage"):
				enemy.call("apply_true_percent_damage", hp_pct, global_position)
			elif enemy.has_method("take_damage"):
				var max_e_hp: float = float(enemy.get("max_health"))
				enemy.call("take_damage", max_e_hp * hp_pct, global_position, true)

	add_camera_shake(5.6)
	_show_popup("¡MIRADA DEL PRISMA!", Color(0.88, 0.35, 1.0))


func _on_prism_eyes_fx_finished() -> void:
	is_casting_prism_gaze = false
	prism_eyes_fx = null


func _end_attack() -> void:
	is_attacking = false
	blade_visual.visible = false
	ksexuna_hitbox.monitoring = false
	hit_targets.clear()

	# Si existe un clip de ataque real reproduciéndose en AnimatedSprite2D, esperar a animation_finished;
	# si no hay sprites de ataque asignados todavía, liberar el bloqueo al finalizar attack_duration.
	if anim == null or not _has_populated_animation(active_attack_anim_name) or not anim.is_playing():
		attack_anim_locked = false
		active_attack_anim_name = &""


func _on_anim_finished() -> void:
	if is_dead and anim != null and String(anim.animation).begins_with("death_"):
		if not death_anim_finished:
			death_anim_finished = true
			if anim.sprite_frames != null and anim.sprite_frames.has_animation(anim.animation):
				var last_idx: int = maxi(0, anim.sprite_frames.get_frame_count(anim.animation) - 1)
				anim.stop()
				anim.frame = last_idx
			player_died.emit()
		return

	if attack_anim_locked and not is_attacking and String(anim.animation).begins_with("attack_"):
		attack_anim_locked = false
		active_attack_anim_name = &""
		# Regresar limpiamente al estado normal (walk si hay input activo o idle si está quieto)
		var curr_input: Vector2 = _get_8dir_input()
		if curr_input.length_squared() <= 0.01:
			_play_idle_for_current_direction()


func _on_ksexuna_area_entered(area: Area2D) -> void:
	if not is_attacking or not is_instance_valid(area):
		return
	if area.is_in_group("cuttable_projectiles") and area.has_method("cut_by_player_attack"):
		area.call("cut_by_player_attack")
		return
	if area.is_in_group("golem_weak_point"):
		var golem = area.get_parent()
		if is_instance_valid(golem) and golem.is_in_group("enemies") and not (golem.get_instance_id() in hit_targets):
			hit_targets.append(golem.get_instance_id())
			var blocked_wp: bool = golem.has_method("is_blocking_basic_attack") and bool(golem.call("is_blocking_basic_attack"))
			golem.call("take_damage", attack_damage, global_position, true)
			if blocked_wp:
				# El ataque básico no atraviesa cuando el golem está protegido/inmune
				velocity = Vector2.ZERO
				ksexuna_hitbox.monitoring = false
				add_camera_shake(1.1)
			else:
				gain_mananita(mana_gain_on_basic_hit)
				GameState.gamepad_rumble(0.25, 0.0, 0.08)
				add_camera_shake(2.5)
		return
	if area.is_in_group("golem_body_hitbox"):
		var golem_b = area.get_parent()
		if is_instance_valid(golem_b) and golem_b.is_in_group("enemies") and not (golem_b.get_instance_id() in hit_targets):
			hit_targets.append(golem_b.get_instance_id())
			var blocked_b: bool = golem_b.has_method("is_blocking_basic_attack") and bool(golem_b.call("is_blocking_basic_attack"))
			var hit_weak_b: bool = false
			if not blocked_b and golem_b.has_method("is_crystal_vulnerable") and bool(golem_b.call("is_crystal_vulnerable")):
				hit_weak_b = true
			elif golem_b.has_method("is_weak_point_hit_by_area"):
				hit_weak_b = bool(golem_b.call("is_weak_point_hit_by_area", ksexuna_hitbox))
			golem_b.call("take_damage", attack_damage, global_position, hit_weak_b)
			if blocked_b:
				# El ataque básico no atraviesa al golem protegido/inmune
				velocity = Vector2.ZERO
				ksexuna_hitbox.monitoring = false
				add_camera_shake(1.2)
			else:
				gain_mananita(mana_gain_on_basic_hit)
				GameState.gamepad_rumble(0.25, 0.0, 0.08)
				add_camera_shake(2.5 if hit_weak_b else 1.4)
		return
	if area.is_in_group("boss_hurtbox"):
		var boss_h = area.get_parent()
		if is_instance_valid(boss_h) and boss_h.is_in_group("enemies") and boss_h.has_method("take_damage") and not (boss_h.get_instance_id() in hit_targets):
			hit_targets.append(boss_h.get_instance_id())
			boss_h.call("take_damage", attack_damage, global_position, false)
			gain_mananita(mana_gain_on_basic_hit)
			GameState.gamepad_rumble(0.25, 0.0, 0.08)
			add_camera_shake(2.0)


func _on_ksexuna_body_entered(body: Node2D) -> void:
	if not is_attacking or not is_instance_valid(body):
		return
	if body == self or (body.get_instance_id() in hit_targets):
		return
	if body.is_in_group("uses_area_hurtbox_only"):
		return
	if body.is_in_group("enemies") and body.has_method("take_damage"):
		hit_targets.append(body.get_instance_id())

		# Evasión del 8% de los Ácaros de Escoria al entrar en el área de corte básico de K-Setsúna
		if body.has_method("try_evade_basic_slash"):
			var evaded: bool = bool(body.call("try_evade_basic_slash", global_position))
			if evaded:
				return

		var hit_weak: bool = false
		if body.has_method("is_weak_point_hit_by_area"):
			hit_weak = bool(body.call("is_weak_point_hit_by_area", ksexuna_hitbox))
		body.call("take_damage", attack_damage, global_position, hit_weak)
		gain_mananita(mana_gain_on_basic_hit)
		GameState.gamepad_rumble(0.25, 0.0, 0.08)
		add_camera_shake(2.0)


func take_damage(amount: float, source_pos: Vector2 = Vector2.ZERO) -> float:
	if is_dead or is_dashing or is_black_flashing or invuln_timer > 0.0:
		return 0.0

	# Si Rym recibe daño durante los 2.0s de canalización de Regreso del Abismo, la canalización se cancela
	if is_channeling_recall:
		is_channeling_recall = false
		recall_timer = 0.0
		_show_popup("¡CANALIZACIÓN INTERRUMPIDA!", Color("#EF4444"))

	var previous_hp: float = current_health
	current_health = maxf(0.0, current_health - amount)
	var actual_inflicted: float = previous_hp - current_health

	invuln_timer = 0.65
	health_changed.emit(current_health, max_health)
	_sync_to_game_state()
	add_camera_shake(4.0)
	if amount >= max_health * 0.15:
		GameState.gamepad_rumble(0.6, 0.85, 0.18)
	else:
		GameState.gamepad_rumble(0.35, 0.2, 0.10)

	if source_pos != Vector2.ZERO:
		var push_dir: Vector2 = (global_position - source_pos).normalized()
		if push_dir.length_squared() < 0.01:
			push_dir = -facing_dir
		knockback_velocity = push_dir * KNOCKBACK_FORCE

	if current_health <= 0.001:
		current_health = 0.0
		_die()

	return actual_inflicted


func heal_from_orb(heal_amount: float) -> void:
	if is_dead or heal_amount <= 0.0:
		return
	var previous_hp: float = current_health
	current_health = minf(max_health, current_health + heal_amount)
	var actual_healed: float = current_health - previous_hp
	health_changed.emit(current_health, max_health)
	_sync_to_game_state()
	_show_popup("+%.1f HP" % maxf(heal_amount, actual_healed), Color(0.25, 1.0, 0.65))


func collect_room_key() -> void:
	has_room_key = true
	key_status_changed.emit(true)
	_show_popup("¡LLAVE DEL PISO OBTENIDA!", Color(1.0, 0.88, 0.32))


## Empuje cercano de Tulpa (sin reducir la fuerza del knockback):
## - En espacio libre aplica 1.0s de parálisis base.
## - Si durante el retroceso Rym colisiona contra pared, límite de sala o pilar, eleva el stun a 3.0s y avisa a Tulpa.
func apply_tulpa_push_knockback(push_velocity: Vector2, source_boss: Node = null) -> void:
	if is_dead:
		return
	is_dashing = false
	is_attacking = false
	if ksexuna_hitbox != null:
		ksexuna_hitbox.monitoring = false
	knockback_velocity = push_velocity
	tulpa_knockback_tracking = true
	tulpa_knockback_source = source_boss
	tulpa_knockback_elapsed = 0.0
	is_wall_slammed = false
	stun_timer = maxf(stun_timer, TULPA_FREE_PARALYZE_DURATION)
	_show_popup("¡PARALIZADO (1.0s)!", Color(0.42, 0.90, 1.0))


func _show_popup(txt: String, col: Color) -> void:
	popup_text = txt
	popup_color = col
	popup_timer = 0.95


func _die() -> void:
	if is_dead:
		return
	is_dead = true
	death_anim_finished = false
	anim_state = AnimState.DEATH
	is_channeling_recall = false
	_end_attack()
	attack_anim_locked = false
	active_attack_anim_name = &""
	is_dashing = false
	is_black_flashing = false
	_clear_black_flash_pass_through()
	is_casting_prism_gaze = false
	if prism_eyes_fx != null and is_instance_valid(prism_eyes_fx):
		prism_eyes_fx.queue_free()
		prism_eyes_fx = null
	velocity = Vector2.ZERO
	knockback_velocity = Vector2.ZERO
	external_pull_velocity = Vector2.ZERO
	in_air_ice_cloud_count = 0
	air_ice_accum = 0.0
	air_frozen_timer = 0.0
	air_ice_grace_timer = 0.0
	in_air_darkness_cloud_count = 0
	air_darkness_accum = 0.0
	air_blind_timer = 0.0
	in_air_fatigue_cloud_count = 0
	air_fatigue_residual_timer = 0.0
	if air_blind_overlay != null and is_instance_valid(air_blind_overlay):
		air_blind_overlay.visible = false
		air_blind_overlay.queue_redraw()

	# Prioridad máxima: reproducir animación de muerte (sin bucle) y emitir player_died al terminar el último fotograma
	var death_anim: StringName = StringName("death_" + current_direction_key)
	if not _has_populated_animation(death_anim):
		death_anim = &"death_south"

	if anim != null and _has_populated_animation(death_anim):
		active_death_anim_name = death_anim
		desired_anim_name = death_anim
		_hide_pending_placeholder()
		_set_procedural_body_visible(false)
		body_visual.rotation = 0.0
		body_visual.position = Vector2.ZERO
		body_visual.modulate = Color.WHITE
		anim.visible = true
		anim.scale = Vector2.ONE
		anim.position = Vector2(0.0, -32.0)
		anim.sprite_frames.set_animation_loop(death_anim, false)
		anim.stop()
		anim.animation = death_anim
		anim.frame = 0
		anim.play(death_anim)
	else:
		# Fallback si no existiera ninguna hoja de muerte cargada
		body_visual.rotation = PI * 0.5
		body_visual.position = Vector2(12.0, -8.0)
		body_visual.modulate = Color(0.55, 0.25, 0.3, 0.9)
		death_anim_finished = true
		player_died.emit()


func set_elevation_level(level: int) -> void:
	var target: int = clampi(level, 0, 1)
	current_elevation = target
	if target == 0:
		# Capa 1 (nivel base) + Capa 3 (bit 4: zonas de cámara, rampas y objetos)
		collision_layer = 1 | 4
		collision_mask = 1
		z_index = 2
		if ksexuna_hitbox != null:
			ksexuna_hitbox.collision_mask = 1
	else:
		# Capa 2 (nivel elevado / pasarela) + Capa 3 (bit 4: zonas de cámara, rampas y objetos)
		collision_layer = 2 | 4
		collision_mask = 2
		z_index = 22
		if ksexuna_hitbox != null:
			ksexuna_hitbox.collision_mask = 2


func bind_external_camera_controller(controller: Node) -> void:
	external_camera_controller = controller
	if camera != null:
		camera.enabled = (controller == null)


func add_camera_shake(amount: float) -> void:
	if not GameState.camera_shake_enabled:
		return
	if external_camera_controller != null and is_instance_valid(external_camera_controller) and external_camera_controller.has_method("add_camera_shake"):
		external_camera_controller.call("add_camera_shake", amount)
		return
	shake_strength = maxf(shake_strength, amount)


func _update_camera_effects(delta: float) -> void:
	var prism_zoom_active: bool = (ulti_active_timer > 0.0 or is_casting_prism_gaze)
	if external_camera_controller != null and is_instance_valid(external_camera_controller):
		if external_camera_controller.has_method("set_zoom_multiplier"):
			var mult: Vector2 = ulti_zoom_scale if prism_zoom_active else Vector2.ONE
			external_camera_controller.call("set_zoom_multiplier", mult)
		return

	if shake_strength > 0.1:
		camera.offset = Vector2(
			randf_range(-shake_strength, shake_strength),
			randf_range(-shake_strength, shake_strength)
		)
		shake_strength = lerpf(shake_strength, 0.0, 14.0 * delta)
	else:
		shake_strength = 0.0
		camera.offset = Vector2.ZERO

	var target_zoom: Vector2 = ulti_zoom_scale if prism_zoom_active else Vector2.ONE
	camera.zoom = camera.zoom.lerp(target_zoom, 8.5 * delta)


func get_effective_max_dashes() -> int:
	if dash_suppressed_active or in_mana_puddle_count > 0 or dash_suppress_timer > 0.0:
		return maxi(1, max_dash_charges - 1)
	return max_dash_charges


func enter_slime_puddle(puddle_kind: int) -> void:
	if is_dead:
		return
	match puddle_kind:
		0: # MANA_DRAIN (Slime #1)
			in_mana_puddle_count += 1
			mana_drain_residual_timer = SLIME_MANA_EXIT_DURATION
			dash_suppress_timer = SLIME_DASH_SUPPRESS_DURATION
			if not dash_suppressed_active:
				dash_suppressed_active = true
				dash_charges = mini(dash_charges, get_effective_max_dashes())
				_show_popup("-1 DASH | DRENAJE DE MANÁ", Color(0.68, 0.35, 1.0))
		1: # ACID_POISON (Slime #2)
			var was_outside: bool = (in_acid_puddle_count == 0)
			in_acid_puddle_count += 1
			poison_timer = SLIME_POISON_DURATION
			poison_tick_accum = 0.0
			if was_outside:
				acid_puddle_tick_timer = 0.0
				_show_popup("¡ÁCIDO / VENENO!", Color(0.35, 0.96, 0.38))
		2: # VISCOUS_SLOW (Slime #3)
			var was_outside: bool = (in_slow_puddle_count == 0)
			in_slow_puddle_count += 1
			slow_timer = SLIME_SLOW_DURATION
			if was_outside:
				_show_popup("¡RALENTIZADO!", Color(0.45, 0.88, 1.0))


func exit_slime_puddle(puddle_kind: int) -> void:
	match puddle_kind:
		0:
			in_mana_puddle_count = maxi(0, in_mana_puddle_count - 1)
			if in_mana_puddle_count == 0:
				mana_drain_residual_timer = SLIME_MANA_EXIT_DURATION
		1:
			in_acid_puddle_count = maxi(0, in_acid_puddle_count - 1)
			if in_acid_puddle_count == 0:
				poison_timer = SLIME_POISON_DURATION
				poison_tick_accum = 0.0
		2:
			in_slow_puddle_count = maxi(0, in_slow_puddle_count - 1)
			if in_slow_puddle_count == 0:
				slow_timer = SLIME_SLOW_DURATION


func enter_oil_puddle(duration: float = OIL_SLOW_DURATION) -> void:
	if is_dead:
		return
	var was_outside: bool = (in_oil_puddle_count == 0)
	in_oil_puddle_count += 1
	oil_slow_timer = maxf(oil_slow_timer, duration)
	if was_outside:
		_show_popup("¡PETRÓLEO DENSO!", Color(0.55, 0.45, 0.72))


func exit_oil_puddle(duration: float = OIL_SLOW_DURATION) -> void:
	in_oil_puddle_count = maxi(0, in_oil_puddle_count - 1)
	if in_oil_puddle_count == 0:
		oil_slow_timer = maxf(oil_slow_timer, duration)


# --- API Independiente de Estados Alterados — Jefa del Piso 3 (Aire / Viento) ---
# cloud_kind: 0 = HIELO, 1 = OSCURECIMIENTO/CEGUERA, 2 = CANSANCIO
func enter_air_effect_cloud(cloud_kind: int) -> void:
	if is_dead:
		return
	match cloud_kind:
		0: # HIELO (3.0s acumulados -> 2.0s congelado)
			var was_outside: bool = (in_air_ice_cloud_count == 0)
			in_air_ice_cloud_count += 1
			if was_outside and air_frozen_timer <= 0.0:
				_show_popup("¡ESCARCHA ACUMULÁNDOSE!", Color(0.55, 0.90, 1.0))
		1: # OSCURECIMIENTO / CEGUERA PROGRESIVA (1.0s..6.0s -> 3.0s ceguera total)
			var was_outside: bool = (in_air_darkness_cloud_count == 0)
			in_air_darkness_cloud_count += 1
			if was_outside and air_blind_timer <= 0.0:
				_show_popup("¡NIEBLA DE OSCURIDAD!", Color(0.66, 0.56, 0.96))
		2: # CANSANCIO (-3% estamina máxima/s + 2.0s residual al salir)
			var was_outside: bool = (in_air_fatigue_cloud_count == 0 and air_fatigue_residual_timer <= 0.0)
			in_air_fatigue_cloud_count += 1
			air_fatigue_residual_timer = AIR_FATIGUE_RESIDUAL_DURATION
			if was_outside:
				_show_popup("¡CANSANCIO (-3% EST/s)!", Color(0.96, 0.78, 0.36))


func exit_air_effect_cloud(cloud_kind: int) -> void:
	match cloud_kind:
		0:
			in_air_ice_cloud_count = maxi(0, in_air_ice_cloud_count - 1)
		1:
			in_air_darkness_cloud_count = maxi(0, in_air_darkness_cloud_count - 1)
		2:
			in_air_fatigue_cloud_count = maxi(0, in_air_fatigue_cloud_count - 1)
			if in_air_fatigue_cloud_count == 0:
				air_fatigue_residual_timer = AIR_FATIGUE_RESIDUAL_DURATION


func apply_external_pull_velocity(pull_vel: Vector2) -> void:
	if is_dead or is_dashing or is_black_flashing:
		return
	external_pull_velocity += pull_vel
	if external_pull_velocity.length() > 210.0:
		external_pull_velocity = external_pull_velocity.normalized() * 210.0


func is_air_frozen() -> bool:
	return air_frozen_timer > 0.0


func get_air_ice_speed_multiplier() -> float:
	if air_frozen_timer > 0.0:
		return 0.0
	if in_air_ice_cloud_count > 0:
		var t_in: float = clampf(air_ice_accum / maxf(0.01, AIR_ICE_BUILDUP_DURATION), 0.0, 1.0)
		return lerpf(AIR_ICE_SLOW_START_MULT, AIR_ICE_SLOW_MAX_MULT, t_in)
	if air_ice_accum > 0.001:
		var t_out: float = clampf(air_ice_accum / maxf(0.01, AIR_ICE_BUILDUP_DURATION), 0.0, 1.0)
		return lerpf(1.0, AIR_ICE_SLOW_MAX_MULT, t_out)
	return 1.0


func apply_toxic_arrow_poison(duration: float = 2.0) -> void:
	if is_dead:
		return
	poison_timer = maxf(poison_timer, maxf(1.0, duration))
	_show_popup("¡FLECHA TÓXICA! VENENO", Color(0.36, 0.98, 0.42))


func get_air_darkness_intensity() -> float:
	if air_blind_timer > 0.0:
		return 1.0
	if air_darkness_accum <= AIR_DARKNESS_START_DELAY:
		return 0.0
	var span: float = maxf(0.01, AIR_DARKNESS_MAX_ACCUM - AIR_DARKNESS_START_DELAY)
	var t: float = clampf((air_darkness_accum - AIR_DARKNESS_START_DELAY) / span, 0.0, 1.0)
	return lerpf(0.14, 0.86, t)


func _setup_air_blindness_overlay() -> void:
	if air_blind_layer != null and is_instance_valid(air_blind_layer):
		return
	air_blind_layer = CanvasLayer.new()
	air_blind_layer.name = "AirBlindnessOverlayLayer"
	air_blind_layer.layer = 9
	add_child(air_blind_layer)

	air_blind_overlay = Control.new()
	air_blind_overlay.name = "AirBlindnessOverlay"
	air_blind_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	air_blind_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	air_blind_overlay.visible = false
	air_blind_overlay.draw.connect(_on_air_blindness_overlay_draw)
	air_blind_layer.add_child(air_blind_overlay)


func _on_air_blindness_overlay_draw() -> void:
	if air_blind_overlay == null:
		return
	var intensity: float = get_air_darkness_intensity()
	if intensity <= 0.001:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if air_blind_timer > 0.0:
		# Ceguera total durante 3.0s
		air_blind_overlay.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.01, 0.01, 0.03, 0.992))
		var font_b: Font = ThemeDB.fallback_font
		if font_b:
			air_blind_overlay.draw_string(
				font_b,
				Vector2(vp.x * 0.5 - 190.0, vp.y * 0.14),
				"CEGUERA TOTAL  —  %.1fs" % air_blind_timer,
				HORIZONTAL_ALIGNMENT_CENTER,
				380.0,
				18,
				Color(0.76, 0.68, 0.98, 0.88)
			)
	else:
		# Oscurecimiento progresivo desde 1.0s hasta 6.0s (capa oscura + bordes más densos)
		air_blind_overlay.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.02, 0.05, intensity))
		var edge_a: float = clampf(intensity * 0.55, 0.0, 0.52)
		var border_h: float = vp.y * (0.14 + 0.16 * intensity)
		var border_w: float = vp.x * (0.12 + 0.16 * intensity)
		air_blind_overlay.draw_rect(Rect2(Vector2.ZERO, Vector2(vp.x, border_h)), Color(0.01, 0.01, 0.03, edge_a))
		air_blind_overlay.draw_rect(Rect2(Vector2(0.0, vp.y - border_h), Vector2(vp.x, border_h)), Color(0.01, 0.01, 0.03, edge_a))
		air_blind_overlay.draw_rect(Rect2(Vector2.ZERO, Vector2(border_w, vp.y)), Color(0.01, 0.01, 0.03, edge_a))
		air_blind_overlay.draw_rect(Rect2(Vector2(vp.x - border_w, 0.0), Vector2(border_w, vp.y)), Color(0.01, 0.01, 0.03, edge_a))


func _update_air_boss_status_effects(delta: float) -> void:
	if is_dead:
		return

	# 1. Efecto de Hielo: acumular 3.0s -> congelado 2.0s
	if air_ice_grace_timer > 0.0:
		air_ice_grace_timer = maxf(0.0, air_ice_grace_timer - delta)
	if air_frozen_timer > 0.0:
		air_frozen_timer = maxf(0.0, air_frozen_timer - delta)
		if air_frozen_timer <= 0.0:
			air_ice_accum = 0.0
			air_ice_grace_timer = AIR_ICE_POST_FREEZE_GRACE
			_show_popup("¡DESCONGELADO!", Color(0.65, 0.95, 1.0))
	elif in_air_ice_cloud_count > 0:
		if air_ice_grace_timer <= 0.0:
			air_ice_accum = minf(AIR_ICE_BUILDUP_DURATION, air_ice_accum + delta)
			if air_ice_accum >= AIR_ICE_BUILDUP_DURATION - 0.001:
				air_ice_accum = 0.0
				air_frozen_timer = AIR_ICE_FREEZE_DURATION
				is_dashing = false
				is_attacking = false
				is_black_flashing = false
				_clear_black_flash_pass_through()
				if is_channeling_recall:
					is_channeling_recall = false
					recall_timer = 0.0
				if ksexuna_hitbox != null:
					ksexuna_hitbox.monitoring = false
				velocity = Vector2.ZERO
				add_camera_shake(3.8)
				_show_popup("¡CONGELADO (2.0s)!", Color(0.45, 0.92, 1.0))
	elif air_ice_accum > 0.0:
		air_ice_accum = maxf(0.0, air_ice_accum - AIR_ICE_DECAY_RATE * delta)

	# 2. Efecto de Oscurecimiento / Ceguera progresiva: 1.0s leve -> escala a 6.0s -> 3.0s ceguera total
	if air_blind_timer > 0.0:
		air_blind_timer = maxf(0.0, air_blind_timer - delta)
		if air_blind_timer <= 0.0:
			air_darkness_accum = 0.0
			_show_popup("VISIÓN RECUPERADA", Color(0.84, 0.88, 1.0))
	elif in_air_darkness_cloud_count > 0:
		var prev_dark: float = air_darkness_accum
		air_darkness_accum = minf(AIR_DARKNESS_MAX_ACCUM, air_darkness_accum + delta)
		if prev_dark < AIR_DARKNESS_START_DELAY and air_darkness_accum >= AIR_DARKNESS_START_DELAY:
			_show_popup("¡OSCURIDAD PROGRESIVA!", Color(0.62, 0.54, 0.95))
		if air_darkness_accum >= AIR_DARKNESS_MAX_ACCUM - 0.001:
			air_darkness_accum = 0.0
			air_blind_timer = AIR_BLIND_DURATION
			add_camera_shake(3.0)
			_show_popup("¡CEGUERA TOTAL (3.0s)!", Color(0.74, 0.52, 1.0))
	elif air_darkness_accum > 0.0:
		air_darkness_accum = maxf(0.0, air_darkness_accum - AIR_DARKNESS_DECAY_RATE * delta)

	if air_blind_overlay != null and is_instance_valid(air_blind_overlay):
		var dark_intensity: float = get_air_darkness_intensity()
		var should_show: bool = dark_intensity > 0.001
		air_blind_overlay.visible = should_show
		if should_show:
			air_blind_overlay.queue_redraw()

	# 3. Efecto de Cansancio: -3% de estamina máxima por segundo (4.5/s en 150) + 2.0s de duración residual al salir
	var fatigue_drain_step: float = 0.0
	if in_air_fatigue_cloud_count > 0:
		air_fatigue_residual_timer = AIR_FATIGUE_RESIDUAL_DURATION
		fatigue_drain_step = delta
	elif air_fatigue_residual_timer > 0.0:
		fatigue_drain_step = minf(delta, air_fatigue_residual_timer)
		air_fatigue_residual_timer = maxf(0.0, air_fatigue_residual_timer - delta)
		if air_fatigue_residual_timer <= 0.0:
			_show_popup("CANSANCIO DISIPADO", Color(0.86, 0.94, 0.72))

	if fatigue_drain_step > 0.0 and current_stamina > 0.0:
		var drain_amt: float = (max_stamina * AIR_FATIGUE_DRAIN_PERCENT_PER_SEC) * fatigue_drain_step
		current_stamina = maxf(0.0, current_stamina - drain_amt)
		stamina_regen_elapsed = 0.0
		stamina_changed.emit(current_stamina, max_stamina)
		_sync_to_game_state()


func take_status_damage(amount: float, popup_col: Color, label_txt: String) -> void:
	if is_dead or amount <= 0.0:
		return
	if is_channeling_recall:
		is_channeling_recall = false
		recall_timer = 0.0
		_show_popup("¡CANALIZACIÓN INTERRUMPIDA!", Color("#EF4444"))

	current_health = maxf(0.0, current_health - amount)
	health_changed.emit(current_health, max_health)
	_sync_to_game_state()
	if not label_txt.is_empty():
		_show_popup(label_txt, popup_col)
	if current_health <= 0.001:
		current_health = 0.0
		_die()


func _update_slime_status_effects(delta: float) -> void:
	if is_dead:
		return

	# 1. Slime #1 — Drenaje de Maná (10/s dentro; al salir dura 1.5s drenando 15 de maná) + Supresión de 1 Dash (5.0s)
	var mana_drained: float = 0.0
	if in_mana_puddle_count > 0:
		mana_drain_residual_timer = SLIME_MANA_EXIT_DURATION
		dash_suppress_timer = SLIME_DASH_SUPPRESS_DURATION
		dash_suppressed_active = true
		dash_charges = mini(dash_charges, get_effective_max_dashes())
		mana_drained = SLIME_MANA_DRAIN_RATE * delta
	else:
		if mana_drain_residual_timer > 0.0:
			var drain_step: float = minf(delta, mana_drain_residual_timer)
			mana_drain_residual_timer = maxf(0.0, mana_drain_residual_timer - delta)
			mana_drained = SLIME_MANA_DRAIN_RATE * drain_step
		if dash_suppress_timer > 0.0:
			dash_suppress_timer = maxf(0.0, dash_suppress_timer - delta)
			dash_charges = mini(dash_charges, get_effective_max_dashes())
			if dash_suppress_timer <= 0.0 and dash_suppressed_active:
				dash_suppressed_active = false
				dash_charges = mini(max_dash_charges, dash_charges + 1)
				_show_popup("DASH RESTAURADO", Color(0.45, 0.94, 1.0))

	if mana_drained > 0.0 and current_mananita > 0.0:
		current_mananita = maxf(0.0, current_mananita - mana_drained)
		mananita_changed.emit(current_mananita, max_mananita)
		_sync_to_game_state()

	# 2. Slime #2 — Charco Ácido (daña encima y pausa Veneno en 2.0s; al salir cuenta 2.0s quitando 0.5♥ cada 1.0s)
	if in_acid_puddle_count > 0:
		poison_timer = SLIME_POISON_DURATION
		poison_tick_accum = 0.0
		acid_puddle_tick_timer -= delta
		if acid_puddle_tick_timer <= 0.0:
			acid_puddle_tick_timer = SLIME_ACID_PUDDLE_TICK_INTERVAL
			take_status_damage(SLIME_POISON_TICK_DAMAGE, Color(0.32, 0.96, 0.36), "ÁCIDO (-0.5♥)")
	elif poison_timer > 0.0:
		var p_step: float = minf(delta, poison_timer)
		poison_timer = maxf(0.0, poison_timer - delta)
		poison_tick_accum += p_step
		while poison_tick_accum >= SLIME_POISON_TICK_INTERVAL - 0.001:
			poison_tick_accum = maxf(0.0, poison_tick_accum - SLIME_POISON_TICK_INTERVAL)
			take_status_damage(SLIME_POISON_TICK_DAMAGE, Color(0.36, 0.98, 0.42), "VENENO (-0.5♥)")
			if is_dead:
				return

	# 3. Slime #3 — Charco Viscoso (ralentización pausada encima; al salir cuenta 3.0s antes de restaurar velocidad)
	if in_slow_puddle_count > 0:
		slow_timer = SLIME_SLOW_DURATION
	elif slow_timer > 0.0:
		slow_timer = maxf(0.0, slow_timer - delta)
		if slow_timer <= 0.0:
			_show_popup("VELOCIDAD RESTAURADA", Color(0.55, 0.92, 1.0))

	# 4. Sloog — Charco de Petróleo Denso (ralentización de 4.0s pausada encima; al salir tarda 4.0s en quitarse)
	if in_oil_puddle_count > 0:
		oil_slow_timer = OIL_SLOW_DURATION
	elif oil_slow_timer > 0.0:
		oil_slow_timer = maxf(0.0, oil_slow_timer - delta)
		if oil_slow_timer <= 0.0:
			_show_popup("PETRÓLEO LIMPIADO", Color(0.75, 0.85, 0.98))


func _update_timers_and_resources(delta: float) -> void:
	_update_slime_status_effects(delta)
	_update_air_boss_status_effects(delta)

	if is_dashing:
		dash_timer -= delta
		if dash_timer <= 0.0:
			is_dashing = false
			velocity = Vector2.ZERO

	var eff_max_dash: int = get_effective_max_dashes()
	if dash_charges < eff_max_dash:
		if dash_cooldown_timer > 0.0:
			dash_cooldown_timer = maxf(0.0, dash_cooldown_timer - delta)
			if dash_cooldown_timer <= 0.0:
				dash_charges = eff_max_dash
		elif dash_charges < eff_max_dash and not is_dashing:
			dash_cooldown_timer = dash_recharge_cooldown

	var air_fatigue_active: bool = (in_air_fatigue_cloud_count > 0 or air_fatigue_residual_timer > 0.0)
	if stamina_lock_timer > 0.0:
		stamina_lock_timer = maxf(0.0, stamina_lock_timer - delta)
		stamina_regen_elapsed = 0.0
	elif not air_fatigue_active and current_stamina < max_stamina and not is_dashing and not is_attacking and not is_channeling_recall:
		var exp_step: int = mini(4, int(floor(stamina_regen_elapsed)))
		var current_pct_rate: float = stamina_base_exp_rate * pow(2.0, float(exp_step))
		current_stamina = minf(max_stamina, current_stamina + (max_stamina * current_pct_rate) * delta)
		stamina_regen_elapsed += delta
		if current_stamina >= max_stamina:
			stamina_regen_elapsed = 0.0
		stamina_changed.emit(current_stamina, max_stamina)
		_sync_to_game_state()

	if is_attacking:
		attack_timer -= delta
		if attack_timer <= 0.0:
			_end_attack()

	if attack_cooldown_timer > 0.0:
		attack_cooldown_timer = maxf(0.0, attack_cooldown_timer - delta)

	var cd_updated: bool = false
	if skill1_cd_timer > 0.0:
		skill1_cd_timer = maxf(0.0, skill1_cd_timer - delta)
		cd_updated = true
	if skill2_cd_timer > 0.0:
		skill2_cd_timer = maxf(0.0, skill2_cd_timer - delta)
		cd_updated = true
	if skill3_cd_timer > 0.0:
		skill3_cd_timer = maxf(0.0, skill3_cd_timer - delta)
		cd_updated = true

	if cd_updated:
		var r1: float = 1.0 - (skill1_cd_timer / skill1_cooldown)
		var r2: float = 1.0 - (skill2_cd_timer / skill2_cooldown)
		var r3: float = 1.0 - (skill3_cd_timer / skill3_cooldown)
		skill_cooldowns_changed.emit(clampf(r1, 0.0, 1.0), clampf(r2, 0.0, 1.0), clampf(r3, 0.0, 1.0))

	if not black_flash_trail.is_empty():
		var t_rem: float = float(black_flash_trail["timer"]) - delta
		var tick_t: float = float(black_flash_trail["tick_timer"]) - delta
		if tick_t <= 0.0:
			tick_t = 0.16
			var p_start: Vector2 = black_flash_trail["from"] as Vector2
			var p_end: Vector2 = black_flash_trail["to"] as Vector2
			if black_flash_evolved:
				_break_destructible_blocks_along_segment(p_start, p_end)
			_apply_black_flash_hits_along_segment(p_start, p_end)
		if t_rem <= 0.0:
			black_flash_trail.clear()
		else:
			black_flash_trail["timer"] = t_rem
			black_flash_trail["tick_timer"] = tick_t

	if skill2_wave_timer > 0.0:
		skill2_wave_timer = maxf(0.0, skill2_wave_timer - delta)

	if ulti_active_timer > 0.0:
		ulti_active_timer = maxf(0.0, ulti_active_timer - delta)

	if invuln_timer > 0.0:
		invuln_timer = maxf(0.0, invuln_timer - delta)

	if popup_timer > 0.0:
		popup_timer = maxf(0.0, popup_timer - delta)

	for i in range(ghost_trail.size() - 1, -1, -1):
		var a: float = float(ghost_trail[i]["alpha"]) - delta * 4.5
		if a <= 0.0:
			ghost_trail.remove_at(i)
		else:
			ghost_trail[i]["alpha"] = a


func _spawn_ghost_point() -> void:
	if ghost_trail.is_empty() or (ghost_trail.back()["pos"] as Vector2).distance_to(global_position) > 12.0:
		ghost_trail.append({
			"pos": global_position,
			"alpha": 0.58
		})


func _setup_animated_sprite() -> void:
	if anim == null:
		return
	var frames: SpriteFrames = SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")

	# 1. Cargar las 8 animaciones de IDLE (respiración en bucle en todas las direcciones cardinales y diagonales)
	for dir_key: String in IDLE_SHEETS.keys():
		_add_sheet_clip(frames, StringName("idle_" + dir_key), str(IDLE_SHEETS[dir_key]), 8, 8.0, true)

	# 2. Cargar las 8 animaciones de WALK (caminata en bucle en todas las direcciones cardinales y diagonales)
	for dir_key: String in WALK_SHEETS.keys():
		_add_sheet_clip(frames, StringName("walk_" + dir_key), str(WALK_SHEETS[dir_key]), 8, 11.0, true)

	# 3. Cargar los 8 canales de ATTACK dedicados sin bucle (loop = false) y sincronizados con VEL. ATQ (200%)
	var atk_fps: float = ATTACK_BASE_FPS * maxf(0.1, attack_speed_multiplier)
	for atk_key: String in ATTACK_SHEETS.keys():
		var expected_frames: int = 30 if (atk_key == "east" or atk_key == "west") else 0
		_add_sheet_clip(frames, StringName("attack_" + atk_key), str(ATTACK_SHEETS[atk_key]), expected_frames, atk_fps, false)

	# 4. Cargar canales de DEATH dedicados sin bucle (loop = false) y prioridad máxima
	for death_key: String in DEATH_SHEETS.keys():
		_add_sheet_clip(frames, StringName("death_" + death_key), str(DEATH_SHEETS[death_key]), 0, 8.0, false)

	anim.sprite_frames = frames
	anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	anim.scale = Vector2.ONE
	anim.position = Vector2(0.0, -32.0)
	if not anim.animation_finished.is_connected(_on_anim_finished):
		anim.animation_finished.connect(_on_anim_finished)

	if pending_placeholder:
		pending_placeholder.visible = false

	if _has_populated_animation(&"idle_south"):
		anim.visible = true
		_set_procedural_body_visible(false)
		anim.play(&"idle_south")
	else:
		anim.visible = false
		_set_procedural_body_visible(true)


func _load_texture_if_exists(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var loaded_tex: Texture2D = load(res_path) as Texture2D
		if loaded_tex != null:
			return loaded_tex
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _add_sheet_clip(frames: SpriteFrames, clip_name: StringName, res_path: String, hframes_count: int, fps: float, should_loop: bool) -> void:
	frames.add_animation(clip_name)
	frames.set_animation_speed(clip_name, fps)
	frames.set_animation_loop(clip_name, should_loop)

	var sheet_tex: Texture2D = _load_texture_if_exists(res_path)
	if sheet_tex == null:
		return

	var tex_size: Vector2 = sheet_tex.get_size()
	var resolved_frames: int = hframes_count
	if resolved_frames <= 0:
		resolved_frames = maxi(1, int(round(tex_size.x / maxf(1.0, tex_size.y))))
	var frame_w: float = tex_size.x / float(resolved_frames)
	var frame_h: float = tex_size.y

	for i in range(resolved_frames):
		var atlas: AtlasTexture = AtlasTexture.new()
		atlas.atlas = sheet_tex
		atlas.region = Rect2(float(i) * frame_w, 0.0, frame_w, frame_h)
		frames.add_frame(clip_name, atlas)


func _has_populated_animation(anim_name: StringName) -> bool:
	if anim == null or anim.sprite_frames == null:
		return false
	return anim.sprite_frames.has_animation(anim_name) and anim.sprite_frames.get_frame_count(anim_name) > 0


func _play_idle_for_current_direction() -> void:
	if is_dead or anim == null or anim.sprite_frames == null:
		return
	var dir_key: String = _get_8dir_key_from_vector(facing_dir)
	current_direction_key = dir_key
	is_diagonal_facing = dir_key in ["ne", "nw", "se", "sw"]
	anim_state = AnimState.IDLE_DIAGONAL if is_diagonal_facing else AnimState.IDLE
	var idle_anim: StringName = StringName("idle_" + dir_key)
	desired_anim_name = idle_anim
	if _has_populated_animation(idle_anim):
		_hide_pending_placeholder()
		anim.visible = true
		_set_procedural_body_visible(false)
		anim.scale = Vector2.ONE
		anim.position = Vector2(0.0, -32.0)
		if anim.animation != idle_anim:
			anim.play(idle_anim)
		elif not anim.is_playing():
			anim.play()


func _show_pending_placeholder(anim_name: StringName, is_attack_mode: bool) -> void:
	if anim:
		if anim.is_playing():
			anim.pause()
		anim.visible = false
	_set_procedural_body_visible(false)

	if pending_placeholder:
		pending_placeholder.visible = true
	if placeholder_body:
		placeholder_body.color = Color(0.55, 0.16, 0.34, 0.94) if is_attack_mode else Color(0.20, 0.34, 0.56, 0.92)
	if placeholder_accent:
		placeholder_accent.color = Color(1.0, 0.35, 0.55, 0.98) if is_attack_mode else Color(0.35, 0.88, 1.0, 0.95)
	if placeholder_label:
		placeholder_label.text = "[%s]" % String(anim_name)


func _hide_pending_placeholder() -> void:
	if pending_placeholder:
		pending_placeholder.visible = false


func _sync_attack_anim_speed() -> void:
	if anim == null or anim.sprite_frames == null:
		return
	var atk_fps: float = ATTACK_BASE_FPS * maxf(0.1, attack_speed_multiplier)
	for atk_key: String in ATTACK_SHEETS.keys():
		var clip_name: StringName = StringName("attack_" + atk_key)
		if anim.sprite_frames.has_animation(clip_name):
			anim.sprite_frames.set_animation_speed(clip_name, atk_fps)
			anim.sprite_frames.set_animation_loop(clip_name, false)


func _resolve_attack_anim_name(dir_key: String, _dir_vec: Vector2) -> StringName:
	# Restringir attack_east / attack_west estrictamente a izquierda y derecha (nunca en norte, sur ni diagonales)
	return StringName("attack_" + dir_key)


func _apply_attack_animation(attack_anim: StringName, force_restart: bool = false) -> void:
	if _has_populated_animation(attack_anim):
		_hide_pending_placeholder()
		anim.visible = true
		_set_procedural_body_visible(false)
		anim.scale = Vector2.ONE
		anim.position = Vector2(0.0, -32.0)
		anim.flip_h = false
		if force_restart:
			anim.stop()
			anim.animation = attack_anim
			# Saltar los 4 frames estáticos iniciales de los clips largos (30f) para sincronizar el tajo visual con la hitbox
			var total_f: int = anim.sprite_frames.get_frame_count(attack_anim)
			anim.frame = 4 if total_f >= 20 else 0
			anim.play(attack_anim)
		elif anim.animation != attack_anim:
			anim.play(attack_anim)
	else:
		# Para norte, sur y diagonales sin clip propio todavía: mantener pose direccional limpia sin forzar corte horizontal
		_play_non_horizontal_attack(current_direction_key)


func _play_non_horizontal_attack(dir_key: String) -> void:
	_hide_pending_placeholder()
	var pose_anim: StringName = StringName("idle_" + dir_key)
	if _has_populated_animation(pose_anim):
		anim.visible = true
		_set_procedural_body_visible(false)
		anim.scale = Vector2.ONE
		anim.position = Vector2(0.0, -32.0)
		anim.flip_h = false
		if anim.animation != pose_anim:
			anim.play(pose_anim)
		elif not anim.is_playing():
			anim.play()


func _set_procedural_body_visible(vis: bool) -> void:
	if cloak_back:
		cloak_back.visible = vis
	if torso_poly:
		torso_poly.visible = vis
	if scarf_poly:
		scarf_poly.visible = vis
	if head_poly:
		head_poly.visible = vis
	if left_eye:
		left_eye.visible = vis
	if right_eye:
		right_eye.visible = vis


func _get_cardinal_dir_key(dir: Vector2) -> String:
	if absf(dir.x) >= absf(dir.y):
		return "east" if dir.x >= 0.0 else "west"
	return "north" if dir.y < 0.0 else "south"


func _get_diagonal_dir_key(dir: Vector2) -> String:
	if dir.y < 0.0:
		return "ne" if dir.x > 0.0 else "nw"
	return "se" if dir.x > 0.0 else "sw"


func _get_8dir_key_from_vector(dir: Vector2) -> String:
	if dir.length_squared() < 0.001:
		return current_direction_key
	var snapped_v: Vector2 = Vector2.from_angle(snappedf(dir.angle(), PI / 4.0))
	if absf(snapped_v.x) > 0.25 and absf(snapped_v.y) > 0.25:
		return _get_diagonal_dir_key(snapped_v)
	return _get_cardinal_dir_key(snapped_v)


func _update_directional_sprite(delta: float, input_vec: Vector2, actual_displacement: Vector2) -> void:
	if anim == null or anim.sprite_frames == null:
		return

	# PRIORIDAD 0 (MÁXIMA): Estado de muerte (nunca sobrescrito por attack, walk ni idle)
	if is_dead:
		anim_state = AnimState.DEATH
		return

	# PRIORIDAD 1: Estado de ataque (nunca sobrescrito por idle ni walk hasta terminar el ataque)
	if is_attacking or attack_anim_locked:
		anim_state = AnimState.ATTACK
		if active_attack_anim_name == &"":
			active_attack_anim_name = _resolve_attack_anim_name(_get_8dir_key_from_vector(attack_dir), attack_dir)
		desired_anim_name = active_attack_anim_name
		_apply_attack_animation(active_attack_anim_name, false)
		return

	var has_input: bool = input_vec.length_squared() > 0.01

	# Resolución de dirección real en 8 direcciones (cardinales + diagonales)
	if has_input:
		if absf(input_vec.x) > 0.05 and absf(input_vec.y) > 0.05:
			is_diagonal_facing = true
			current_direction_key = _get_diagonal_dir_key(input_vec)
		else:
			is_diagonal_facing = false
			current_direction_key = _get_cardinal_dir_key(input_vec)
	else:
		var snapped_facing_key: String = _get_8dir_key_from_vector(facing_dir)
		current_direction_key = snapped_facing_key
		is_diagonal_facing = snapped_facing_key in ["ne", "nw", "se", "sw"]

	# Desplazamiento real tras move_and_slide() para detectar bloqueo contra paredes/pilares
	var safe_dt: float = maxf(delta, 0.0001)
	var real_vel: Vector2 = actual_displacement / safe_dt
	var real_speed: float = real_vel.length()
	var real_dir_speed: float = real_vel.dot(input_vec.normalized()) if has_input else 0.0

	var is_blocked_by_wall: bool = (
		has_input
		and get_slide_collision_count() > 0
		and (real_speed < 18.0 or (real_dir_speed < 10.0 and real_speed < 25.0))
	)

	var walk_anim: StringName = StringName("walk_" + current_direction_key)
	var idle_anim: StringName = StringName("idle_" + current_direction_key)

	if has_input and not is_blocked_by_wall:
		anim_state = AnimState.WALK_DIAGONAL if is_diagonal_facing else AnimState.WALK
		desired_anim_name = walk_anim
	else:
		anim_state = AnimState.IDLE_DIAGONAL if is_diagonal_facing else AnimState.IDLE
		desired_anim_name = idle_anim

	if not _has_populated_animation(desired_anim_name):
		_show_pending_placeholder(desired_anim_name, false)
		return

	_hide_pending_placeholder()
	anim.visible = true
	_set_procedural_body_visible(false)
	anim.scale = Vector2.ONE
	anim.position = Vector2(0.0, -32.0)

	# Solo llamar a play() si cambió la animación o si estaba pausada/detenida (nunca reiniciar en cada tick)
	if anim.animation != desired_anim_name:
		anim.play(desired_anim_name)
	elif not anim.is_playing():
		anim.play()


func _update_eyes_direction() -> void:
	var shift: Vector2 = Vector2(facing_dir.x * 4.5, facing_dir.y * 2.2)
	if left_eye:
		left_eye.position = Vector2(-3.0, -42.0) + shift
	if right_eye:
		right_eye.position = Vector2(3.0, -42.0) + shift


func _update_visual_feedback() -> void:
	if is_dead:
		return

	if prism_aura:
		prism_aura.visible = false

	if is_channeling_recall:
		body_visual.modulate = Color(0.55, 0.92, 1.35, 1.0)
	elif air_frozen_timer > 0.0:
		body_visual.modulate = Color(0.56, 0.94, 1.42, 1.0)
	elif stun_timer > 0.0:
		var st_pulse: bool = sin(Time.get_ticks_msec() * 0.03) > 0.0
		if is_wall_slammed:
			body_visual.modulate = Color(1.35, 0.42, 0.48, 1.0) if st_pulse else Color(0.95, 0.65, 0.72, 0.95)
		else:
			body_visual.modulate = Color(0.52, 0.90, 1.25, 1.0) if st_pulse else Color(0.75, 0.95, 1.15, 0.95)
	elif ulti_active_timer > 0.0:
		body_visual.modulate = Color(1.25, 0.85, 1.45, 1.0)
	elif is_dashing or is_black_flashing:
		body_visual.modulate = Color(0.65, 0.85, 1.0, 0.85)
	elif invuln_timer > 0.0:
		var flash: bool = sin(Time.get_ticks_msec() * 0.04) > 0.0
		body_visual.modulate = Color(1.0, 0.35, 0.45, 0.9) if flash else Color(1.0, 1.0, 1.0, 0.55)
	elif in_acid_puddle_count > 0 or poison_timer > 0.0:
		body_visual.modulate = Color(0.68, 1.0, 0.72, 1.0)
	elif in_oil_puddle_count > 0 or oil_slow_timer > 0.0:
		body_visual.modulate = Color(0.45, 0.42, 0.54, 1.0)
	elif in_slow_puddle_count > 0 or slow_timer > 0.0:
		body_visual.modulate = Color(0.68, 0.92, 1.05, 1.0)
	elif in_mana_puddle_count > 0 or mana_drain_residual_timer > 0.0 or dash_suppressed_active:
		body_visual.modulate = Color(0.84, 0.72, 1.05, 1.0)
	elif air_ice_accum > 0.05:
		var ice_t: float = clampf(air_ice_accum / AIR_ICE_BUILDUP_DURATION, 0.0, 1.0)
		body_visual.modulate = Color.WHITE.lerp(Color(0.58, 0.90, 1.25, 1.0), ice_t)
	elif in_air_fatigue_cloud_count > 0 or air_fatigue_residual_timer > 0.0:
		body_visual.modulate = Color(0.95, 0.86, 0.68, 1.0)
	elif in_air_darkness_cloud_count > 0 or air_darkness_accum > 0.05:
		body_visual.modulate = Color(0.72, 0.68, 0.88, 1.0)
	else:
		body_visual.modulate = Color.WHITE


func _draw() -> void:
	# Círculo rúnico de invocación luminoso durante la canalización de 2.0s de Regreso del Abismo (Recall)
	if is_channeling_recall:
		var prog: float = clampf(1.0 - (recall_timer / ABYSS_RECALL_DURATION), 0.0, 1.0)
		var outer_r: float = 38.0 + sin(recall_spin_angle * 2.0) * 3.0
		draw_circle(Vector2.ZERO, outer_r, Color(0.14, 0.55, 0.98, 0.22))
		draw_arc(Vector2.ZERO, outer_r, 0.0, TAU, 36, Color("#38BDF8"), 2.5)
		draw_arc(Vector2.ZERO, outer_r * 0.72, 0.0, TAU * prog, 28, Color(0.75, 0.38, 1.0, 0.95), 3.5)
		for r_i in range(6):
			var a_rune: float = recall_spin_angle + (TAU / 6.0) * float(r_i)
			var p1: Vector2 = Vector2.from_angle(a_rune) * (outer_r * 0.45)
			var p2: Vector2 = Vector2.from_angle(a_rune + 0.5) * outer_r
			draw_line(p1, p2, Color(0.45, 0.92, 1.0, 0.85), 2.0)

	if not black_flash_trail.is_empty():
		var p_from: Vector2 = (black_flash_trail["from"] as Vector2) - global_position + Vector2(0, -18)
		var p_to: Vector2 = (black_flash_trail["to"] as Vector2) - global_position + Vector2(0, -18)
		var alpha_bf: float = clampf(float(black_flash_trail["timer"]) / BLACK_FLASH_TRAIL_DURATION, 0.0, 1.0)
		draw_line(p_from, p_to, Color(0.03, 0.04, 0.10, alpha_bf * 0.96), 14.0)
		draw_line(p_from, p_to, Color(0.10, 0.25, 0.68, alpha_bf * 0.92), 7.0)
		draw_line(p_from, p_to, Color(0.25, 0.55, 1.0, alpha_bf), 2.6)

	if skill2_wave_timer > 0.0:
		var prog2: float = 1.0 - (skill2_wave_timer / 0.42)
		var r2: float = lerpf(24.0, skill2_radius, prog2)
		var r2_inner: float = lerpf(12.0, skill2_radius * 0.74, prog2)
		var alpha2: float = clampf(1.0 - prog2, 0.0, 1.0)
		draw_circle(Vector2(0, -16), r2, Color(0.28, 0.22, 0.88, 0.22 * alpha2))
		draw_arc(Vector2(0, -16), r2, 0.0, PI, 32, Color(1.0, 0.26, 0.46, 0.94 * alpha2), 5.5)
		draw_arc(Vector2(0, -16), r2, PI, TAU, 32, Color(0.22, 0.72, 1.0, 0.94 * alpha2), 5.5)
		draw_arc(Vector2(0, -16), r2_inner, 0.0, TAU, 28, Color(0.68, 0.92, 1.0, 0.62 * alpha2), 2.4)
		for k_ray in range(8):
			var ray_a: float = (TAU / 8.0) * float(k_ray) + prog2 * 0.45
			var ray_d: Vector2 = Vector2.from_angle(ray_a)
			draw_line(
				Vector2(0, -16) + ray_d * (r2_inner * 0.85),
				Vector2(0, -16) + ray_d * r2,
				Color(0.75, 0.94, 1.0, 0.65 * alpha2),
				2.2
			)

	if ulti_active_timer > 0.0:
		var u_alpha: float = clampf(ulti_active_timer / 0.85, 0.0, 1.0)
		draw_circle(Vector2(0, -18), skill3_radius, Color(0.45, 0.12, 0.78, 0.22 * u_alpha))
		draw_arc(Vector2(0, -18), skill3_radius, 0.0, TAU, 48, Color(0.85, 0.32, 1.0, 0.88 * u_alpha), 3.5)
		for idx in range(ulti_slashes.size()):
			var sl: Dictionary = ulti_slashes[idx]
			var col_sl: Color = Color(1.0, 0.22, 0.42, u_alpha) if idx % 2 == 0 else Color(0.22, 0.62, 1.0, u_alpha)
			draw_line(sl["p1"] as Vector2, sl["p2"] as Vector2, col_sl, 2.8)

	if is_dead:
		return

	# Efecto visual claro de Congelación (Hielo de Jefa Piso 3)
	if air_frozen_timer > 0.0:
		var ice_hex: PackedVector2Array = PackedVector2Array([
			Vector2(0.0, -64.0),
			Vector2(20.0, -48.0),
			Vector2(18.0, -8.0),
			Vector2(0.0, 4.0),
			Vector2(-18.0, -8.0),
			Vector2(-20.0, -48.0)
		])
		draw_colored_polygon(ice_hex, Color(0.48, 0.88, 1.0, 0.34))
		var ice_outline: PackedVector2Array = ice_hex.duplicate()
		ice_outline.append(ice_hex[0])
		draw_polyline(ice_outline, Color(0.76, 0.96, 1.0, 0.92), 2.2)
	elif air_ice_accum > 0.05:
		var ice_ratio: float = clampf(air_ice_accum / AIR_ICE_BUILDUP_DURATION, 0.0, 1.0)
		draw_arc(Vector2(0.0, -24.0), 24.0, -PI * 0.5, -PI * 0.5 + TAU * ice_ratio, 24, Color(0.55, 0.92, 1.0, 0.85), 2.8)

	# Efecto visual claro de parálisis (1.0s) o impacto/stun contra pared o pilar (3.0s)
	if stun_timer > 0.0:
		var t_ang: float = Time.get_ticks_msec() * 0.008
		if is_wall_slammed:
			if wall_slam_flash_timer > 0.0:
				var wf: float = clampf(wall_slam_flash_timer / 0.55, 0.0, 1.0)
				draw_arc(Vector2(0.0, -24.0), lerpf(24.0, 62.0, 1.0 - wf), 0.0, TAU, 28, Color(1.0, 0.32, 0.36, wf), 4.0)
			draw_arc(Vector2(0.0, -54.0), 16.0, 0.0, TAU, 20, Color(1.0, 0.78, 0.24, 0.90), 2.2)
			for s_i in range(3):
				var sa: float = t_ang + (TAU / 3.0) * float(s_i)
				var sp: Vector2 = Vector2(cos(sa) * 16.0, -54.0 + sin(sa) * 6.0)
				draw_circle(sp, 3.2, Color(1.0, 0.88, 0.26, 0.98))
		else:
			draw_arc(Vector2(0.0, -22.0), 28.0, 0.0, TAU, 24, Color(0.36, 0.92, 1.0, 0.78), 2.4)

	# Únicamente los pequeños círculos de cargas de dash bajo los pies de Rym (sin anillo morado ni arcos viejos)
	var eff_max_dash: int = get_effective_max_dashes()
	var dash_start_x: float = -6.0 * float(max_dash_charges - 1)
	for c in range(max_dash_charges):
		var c_pos: Vector2 = Vector2(dash_start_x + float(c) * 12.0, 10.0)
		var col_c: Color
		if c >= eff_max_dash:
			col_c = Color(0.68, 0.25, 0.95, 0.72)
		elif c < dash_charges:
			col_c = Color(0.25, 0.95, 1.0, 0.88)
		else:
			col_c = Color(0.20, 0.25, 0.35, 0.60)
		draw_circle(c_pos, 3.0, col_c)

	# Indicadores compactos de estado alterado activo (solo visibles cuando Rym sufre efecto de charco de slime)
	var status_parts: Array[String] = []
	if stun_timer > 0.0:
		if is_wall_slammed:
			status_parts.append("STUN PARED %.1fs" % stun_timer)
		else:
			status_parts.append("PARALIZADO %.1fs" % stun_timer)
	if in_mana_puddle_count > 0:
		status_parts.append("DRENAJE [PAUSA] -1 DASH")
	else:
		if mana_drain_residual_timer > 0.0:
			status_parts.append("DRENAJE %.1fs" % mana_drain_residual_timer)
		if dash_suppressed_active and dash_suppress_timer > 0.0:
			status_parts.append("-1 DASH %.1fs" % dash_suppress_timer)
	if in_acid_puddle_count > 0:
		status_parts.append("VENENO 2.0s [PAUSA]")
	elif poison_timer > 0.0:
		status_parts.append("VENENO %.1fs" % poison_timer)
	if in_slow_puddle_count > 0:
		status_parts.append("LENTO 3.0s [PAUSA]")
	elif slow_timer > 0.0:
		status_parts.append("LENTO %.1fs" % slow_timer)
	if in_oil_puddle_count > 0:
		status_parts.append("PETRÓLEO 4.0s [PAUSA]")
	elif oil_slow_timer > 0.0:
		status_parts.append("PETRÓLEO %.1fs" % oil_slow_timer)
	# Indicadores de los 3 efectos independientes de la Jefa del Piso 3 (Aire / Viento)
	if air_frozen_timer > 0.0:
		status_parts.append("CONGELADO %.1fs" % air_frozen_timer)
	elif in_air_ice_cloud_count > 0 or air_ice_accum > 0.05:
		var ice_slow_pct: int = int(round((1.0 - get_air_ice_speed_multiplier()) * 100.0))
		status_parts.append("HIELO %.1f/%.0fs (-%d%% VEL)" % [air_ice_accum, AIR_ICE_BUILDUP_DURATION, ice_slow_pct])
	if air_blind_timer > 0.0:
		status_parts.append("CEGUERA %.1fs" % air_blind_timer)
	elif air_darkness_accum > 0.05:
		status_parts.append("OSCURIDAD %.1f/%.0fs" % [air_darkness_accum, AIR_DARKNESS_MAX_ACCUM])
	if in_air_fatigue_cloud_count > 0:
		status_parts.append("CANSANCIO -3%%/s [NUBE]")
	elif air_fatigue_residual_timer > 0.0:
		status_parts.append("CANSANCIO %.1fs" % air_fatigue_residual_timer)

	var font: Font = ThemeDB.fallback_font
	if font and not status_parts.is_empty():
		var status_str: String = " | ".join(status_parts)
		draw_string(
			font,
			Vector2(-160.0, -78.0),
			status_str,
			HORIZONTAL_ALIGNMENT_CENTER,
			320.0,
			10,
			Color(0.95, 0.94, 0.72, 0.96)
		)

	if popup_timer > 0.0:
		if font:
			draw_string(
				font,
				Vector2(-120.0, -64.0 - (1.0 - popup_timer) * 14.0),
				popup_text,
				HORIZONTAL_ALIGNMENT_CENTER,
				240.0,
				11,
				popup_color
			)

extends CharacterBody2D
class_name JefePiso2Tulpa_JefeP2

## Jefe del Piso 2 — Tulpa Hidromorfa (Estilo Tulpa de Genshin Impact, Rango: Épico, 700 HP)
## - Vida Máxima: 700 HP (división de Fase 2 al 50% = 350 HP en 2 versiones pequeñas que heredan todas las mecánicas).
## - Velocidad de deslizamiento base: +1.50% (x 1.015) respecto al Rey Gólem (156.31 px/s), sin daño de contacto.
## - Deslizamiento agresivo al ritmo del Rey Gólem (670 px/s) hasta pegarse al jugador -> espera 1.0s -> lanza ataque de ola.
## - Direcciones frontales limpias hacia adelante tomando como referencia la distancia lateral del Rey Gólem (175 px / 415 px)
##   con variación dinámica no repetitiva de tamaños de olas (pequeño, pequeño, grande / pequeño, grande / etc.).
## - Olas hacia atrás en línea recta de longitud 3x muro del Piso 1 (504 px); olas frontales atravesables con Destello Negro evolucionado.
## - Límite estratégico de 6 charcos: solo entra a un charco si está a <= 2x radio del charco (1 radio adicional al lado);
##   al crear el 7.º recicla estratégicamente el charco más pegado/redundante conservando polos opuestos/lejanos.
## - Parálisis de 1.5s si falla su ataque cercano: al terminar los 1.5s, si Rym sigue muy cerca, dispara de inmediato
##   una lanza / flecha fina de agua a presión.

signal boss_defeated(boss: JefePiso2Tulpa_JefeP2)
signal tulpa_phase2_split(clones: Array)
signal tulpa_puddle_created(puddle_pos: Vector2, total_puddles: int)
signal tulpa_puddle_recycled(removed_pos: Vector2, new_pos: Vector2)
signal tulpa_submerged(from_pos: Vector2, to_pos: Vector2)
signal tulpa_water_lance_fired(lance: Area2D)
signal tulpa_wall_slam_triggered(stun_duration: float)
signal tulpa_river_entered(entry_pos: Vector2)
signal tulpa_river_emerged(exit_pos: Vector2)

enum State {
	RODEO,
	WATER_IMPULSE_TELEGRAPH,
	WATER_IMPULSE_DASH,
	POST_SLIDE_WAIT,
	BACKSTEP_SLIDE,
	WALL_SLAM_PAUSE,
	WALL_SLAM_APPROACH,
	PARALIZADO,
	BACK_WAVE_CAST,
	FRONT_WAVE_CAST,
	MIRROR_WAVE_WAIT,
	PUDDLE_SUBMERGE,
	PUDDLE_EMERGE,
	RIVER_APPROACH,
	RIVER_ENTER,
	RIVER_SWIM,
	RIVER_EMERGE,
	REPOSITION_MOVE
}

const TULPA_WAVE_SCRIPT: GDScript = preload("res://jefe_piso_2/tulpa_water_wave.gd")
const TULPA_LANCE_SCRIPT: GDScript = preload("res://jefe_piso_2/tulpa_water_lance.gd")
const LLAVE_SCENE: PackedScene = preload("res://jefe_piso_2/llave_sala.tscn")
const SHADOW_FX_SCRIPT: GDScript = preload("res://jefe_piso_2/serafin_shadow_fx.gd")
const TULPA_SCENE_PATH: String = "res://jefe_piso_2/jefe_piso2_tulpa.tscn"

const REY_GOLEM_BASE_SPEED: float = 154.0
const REY_GOLEM_CHARGE_SPEED: float = 670.0                  # Ritmo agresivo del Rey Gólem
const REY_GOLEM_LATERAL_ATTACK_DIST: float = 175.0           # Distancia lateral de referencia del Rey Gólem
const REY_GOLEM_FRONT_REACH_DIST: float = 415.0              # Alcance frontal proyectado hacia adelante
const PISO1_WALL_LENGTH: float = 168.0
const BACK_WAVE_LENGTH: float = PISO1_WALL_LENGTH * 3.0      # 504.0 px (3x muro del Piso 1)
const FRONT_WAVE_START_DIST: float = PISO1_WALL_LENGTH * 2.0 # 336.0 px (2 muros pegados)

const SMALL_WAVE_WIDTH: float = 108.0
const LARGE_WAVE_WIDTH: float = 216.0
const FRONT_SMALL_WAVE_THICKNESS: float = 24.0
const FRONT_LARGE_WAVE_THICKNESS: float = 34.0
const LONG_WAVE_LENGTH_MULT: float = 2.5                     # 2.5x largo respecto al segundo ataque base (540.0 px)
const LONG_WAVE_THICKNESS_MULT: float = 1.6                  # 1.6x ancho/grosor respecto al segundo ataque base (54.4 px)
const WAVE_SIZE_PATTERNS: Array = [
	[0, 0, 1],    # pequeño, pequeño, grande
	[0, 1],       # pequeño, grande
	[0, 1, 0],    # pequeño, grande, pequeño
	[1, 0, 0]     # grande, pequeño, pequeño
]

const STICK_TO_PLAYER_DIST: float = 42.0                     # Se desliza hasta pegarse al jugador
const POST_SLIDE_WAVE_DELAY: float = 1.0                     # Espera 1.0s pegado y lanza ola
const PARALYZE_DURATION: float = 1.5                         # 1.5s de parálisis al fallar ataque cercano
const PARALYZE_RECOVERY_CLOSE_RANGE: float = 160.0           # Rango cercano para disparar lanza de agua a presión
const MISS_RECOVERY_COOLDOWN: float = 2.5                    # 2.5s de cooldown/recuperación cuando un ataque no golpea al jugador
const LONG_RANGE_PUDDLE_DIST: float = 340.0                  # Distancia desde la que Tulpa usa charcos tácticamente para acercarse/flanquear
const PHASE2_SPLIT_HP_RATIO: float = 0.50                    # División al 50% de vida (350 HP)

const PUDDLE_RADIUS: float = 54.0
const PUDDLE_ENTER_MAX_DIST: float = PUDDLE_RADIUS * 2.0     # Radio del charco + 1 radio adicional al lado (108 px)
const MIN_PUDDLES_FOR_STEALTH: int = 2                       # Red activa desde 2 charcos (puede generar charco a sus pies)
const MAX_TULPA_PUDDLES: int = 6                              # Base: 6 charcos
const MAX_TULPA_PUDDLES_SHADOW: int = 9                       # Shadow x3: +3 extras = 9 charcos
const PUDDLE_GLOBAL_COOLDOWN_MAIN: float = 2.6               # Movilidad táctica constante sin bucles infinitos
const PUDDLE_GLOBAL_COOLDOWN_CLONE: float = 1.6              # Agilidad mantenida en clones pequeños (50% = 350 HP)
const PUDDLE_PER_NODE_COOLDOWN_MS_MAIN: int = 3200           # Cooldown anti-repetición por charco (Tulpa grande)
const PUDDLE_PER_NODE_COOLDOWN_MS_CLONE: int = 1800          # Cooldown anti-repetición por charco (clones)
const RIVER_TO_CENTER_PUDDLE_CHANCE: float = 1.0 / 3.0       # 33.33% (1/3) al salir del río -> charco al centro + ola
const MIRROR_WAVE_DELAY: float = 0.50                        # 0.5s exactos para disparar la segunda réplica espejo de olas
const WALL_SLAM_RECOVERY_PAUSE: float = 0.85                 # Pausa inicial tras estrellar a Rym contra pared/pilar
const WALL_SLAM_PRE_STRIKE_WINDOW: float = 0.36              # Inicia telegrafía justo antes del fin del stun (3.0s)
const WALL_SLAM_FOLLOWUP_TELEGRAPH: float = 0.62             # Deja ~0.26s de ventana justa de reacción tras acabar el stun
const RIVER_SWIM_SPEED_MAIN: float = 460.0                   # Velocidad ágil/rápida y legible al recorrer el río
const RIVER_SWIM_SPEED_CLONE: float = 505.0                  # Clones de Fase 2 ligeramente más ágiles en el río
const RIVER_COOLDOWN_MAIN: float = 4.6                       # Cooldown ajustado para priorizar el ciclo Río -> Charco -> Ataque
const RIVER_COOLDOWN_CLONE: float = 3.8                      # Cooldown en mitades de Fase 2
const RIVER_ENTER_DURATION: float = 0.26                     # Breve inmersión al entrar al río
const RIVER_EMERGE_DURATION: float = 0.28                    # Breve emersión desde el río hacia la arena
const RIVER_DIRECT_ATTACK_CHANCE: float = 0.12               # Muy reducido (12% ocasional) ataque directo al salir del río sin pasar por charco
const CENTER_PUDDLE_ZONE_RADIUS: float = 135.0               # Radio de referencia del charco pre-hecho del centro
const WAVE_CAST_COOLDOWN_MAIN: float = 2.40                  # Intervalo mínimo entre una ola y la siguiente (ritmo legible)
const WAVE_CAST_COOLDOWN_CLONE: float = 2.85                 # Intervalo ligeramente mayor en mitades de Fase 2
const WAVE_POST_ACTION_COOLDOWN: float = 1.65                # Cooldown posterior tras lanzar una ola
const REPOSITION_MOVE_SPEED_MULT: float = 1.48               # Velocidad de reposicionamiento al centro/otro punto tras atacar
const RIVER_BANK_HALF_WIDTH: float = 42.0                    # Mitad del cauce + orilla del riachuelo ((68 + 16) * 0.5)
const RIVER_PUDDLE_MIN_BANK_MARGIN: float = 78.0             # Margen mínimo desde el borde del río hacia el interior (120 px desde eje)
const RIVER_PUDDLE_PREFERRED_BANK_MARGIN: float = 96.0       # Margen moderado ideal hacia el interior de la arena (138 px desde eje)
const RIVER_PUDDLE_CAPTURE_BAND_MAX: float = 230.0           # Franja cercana al río donde prioriza acercar charcos de ola al margen moderado
const RIVER_EMERGE_INWARD_OFFSET: float = 52.0               # Salida hacia el interior del riachuelo (~86 px del charco ideal <= 108 px)

@export var entity_rank: String = "Épico"
@export var elevation_level: int = 0
@export var max_health: float = 700.0
@export var glide_speed: float = REY_GOLEM_BASE_SPEED * 1.015 # +1.50% respecto al Rey Gólem (156.31 px/s)
@export var aggressive_slide_speed: float = REY_GOLEM_CHARGE_SPEED # 670 px/s agresivo igual al Rey Gólem
@export var water_impulse_damage: float = 3.0                 # Daño bajo
@export var water_impulse_knockback: float = 210.0            # Empuje reducido al 50% (antes 420.0)
@export var wave_damage: float = 5.0
@export var wave_knockback: float = 210.0
@export var water_lance_damage: float = 6.0
@export var water_lance_speed: float = 920.0

var current_health: float = 700.0
var arena_center: Vector2 = Vector2.ZERO
var damage_inflicted_to_player: float = 0.0
var is_split_clone: bool = false
var power_scale: float = 1.0
var serafin_boost_mult: float = 1.0
var has_split_phase2: bool = false

var current_state: State = State.RODEO
var state_timer: float = 0.0
var action_cooldown: float = 0.95
var attack_cycle_index: int = 0
var orbit_sign: float = 1.0

var active_wave_pattern_idx: int = 0
var active_wave_step_idx: int = 0

var facing_direction: Vector2 = Vector2.DOWN
var facing_dir: Vector2 = Vector2.DOWN
var attack_dir: Vector2 = Vector2.DOWN
var backstep_target: Vector2 = Vector2.ZERO
var impulse_hit_player: bool = false
var impulse_stuck_to_player: bool = false
var submerge_target_pos: Vector2 = Vector2.ZERO
var is_submerged_hidden: bool = false
var is_river_swimming: bool = false
var puddle_submerge_cooldown: float = 0.0
var river_swim_cooldown: float = 2.4
var wave_cast_cooldown: float = 0.0
var boss_river: Node2D = null
var river_arc_dist: float = 0.0
var river_dir_sign: float = 1.0
var river_move_dir: Vector2 = Vector2.RIGHT
var river_entry_pos: Vector2 = Vector2.ZERO
var river_emerge_pos: Vector2 = Vector2.ZERO
var river_swim_elapsed: float = 0.0
var river_min_swim_time: float = 1.4
var river_max_swim_time: float = 3.4
var river_approach_timer: float = 0.0
var pending_post_puddle_attack: bool = false
var pending_puddle_attack_style: int = 0 # 0=auto, 1=corta distancia, 2=larga distancia, 3=ola desde centro
var pending_reposition_after_attack: bool = false
var pending_mirror_volleys: Array[Dictionary] = [] # Réplicas espejo de olas a 0.5s
var mirror_pending_post_cd: float = 1.65
var is_serafin_shadow: bool = false
var is_serafin_shadow_x3: bool = false
var drops_floor_key_on_death: bool = true
var reposition_target: Vector2 = Vector2.ZERO
var reposition_heading_to_center: bool = false
var center_puddle_initialized: bool = false
var split_side_sign: float = 0.0
var initial_split_reposition_target: Vector2 = Vector2.ZERO
var wall_slam_stun_remaining: float = 0.0
var wall_slam_followup_telegraph_override: float = 0.0

var hit_flash_timer: float = 0.0
var anim_time: float = 0.0
var feedback_text: String = ""
var feedback_color: Color = Color.WHITE
var feedback_timer: float = 0.0
var knockback_velocity: Vector2 = Vector2.ZERO
var avoid_side_sign: float = 1.0
var avoid_commit_timer: float = 0.0

# Lista compartida de charcos estratégicos (máximo 6) entre la Tulpa principal y sus 2 clones de Fase 2
var shared_puddles: Array = [] # Array[Dictionary] -> {"pos": Vector2, "node": Node2D}

@onready var body_visual: Node2D = $BodyVisual
@onready var col_shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("boss")
	add_to_group("rank_epico")
	add_to_group("tulpa_boss")
	current_health = max_health
	if arena_center == Vector2.ZERO:
		arena_center = global_position
	if not is_split_clone:
		orbit_sign = 1.0 if randf() < 0.5 else -1.0
	active_wave_pattern_idx = randi() % WAVE_SIZE_PATTERNS.size()
	active_wave_step_idx = 0
	_resolve_boss_river()
	if is_serafin_shadow:
		_apply_shadow_shader_now()
	if is_split_clone and initial_split_reposition_target != Vector2.ZERO:
		reposition_target = initial_split_reposition_target
		reposition_heading_to_center = false
		_enter_state(State.REPOSITION_MOVE)
	else:
		_enter_state(State.RODEO)


func set_boss_river(river_node: Node2D) -> void:
	boss_river = river_node


func _resolve_boss_river() -> Node2D:
	if boss_river != null and is_instance_valid(boss_river):
		return boss_river
	if is_inside_tree():
		boss_river = get_tree().get_first_node_in_group("tulpa_boss_river") as Node2D
	return boss_river


## Configura una de las 2 versiones pequeñas de Fase 2 (< 50% HP = 350 HP) heredando TODAS las mecánicas
## con escala/potencia reducida de Fase 2, lados separados y compartiendo los 6 charcos estratégicos de la arena.
func configure_split_clone(
	parent_arena_center: Vector2,
	puddles_ref: Array,
	boost_mult: float,
	clone_hp: float,
	side_sign: float,
	initial_target: Vector2 = Vector2.ZERO
) -> void:
	is_split_clone = true
	has_split_phase2 = true
	power_scale = 0.65
	serafin_boost_mult = maxf(1.0, boost_mult)
	arena_center = parent_arena_center
	shared_puddles = puddles_ref
	split_side_sign = -1.0 if side_sign < 0.0 else 1.0
	orbit_sign = split_side_sign
	river_dir_sign = split_side_sign
	initial_split_reposition_target = initial_target
	river_swim_cooldown = 1.6 if split_side_sign < 0.0 else 3.4
	center_puddle_initialized = true
	max_health = round(clone_hp)
	current_health = max_health
	aggressive_slide_speed = REY_GOLEM_CHARGE_SPEED * 0.90
	water_impulse_damage = maxf(1.5, 3.0 * power_scale * serafin_boost_mult)
	water_impulse_knockback = 210.0 * 0.72
	wave_damage = maxf(2.0, 5.0 * power_scale * serafin_boost_mult)
	water_lance_damage = maxf(3.0, 6.0 * power_scale * serafin_boost_mult)
	active_wave_pattern_idx = randi() % WAVE_SIZE_PATTERNS.size()
	active_wave_step_idx = 0
	scale = Vector2(0.72, 0.72)


## Escalado seguro x3 cuando es invocado como Shadow / Espejo x3 de El Serafín
func apply_serafin_x3_boost(mult: float = 3.0) -> void:
	if is_serafin_shadow_x3:
		return
	is_serafin_shadow_x3 = true
	serafin_boost_mult = maxf(1.0, mult)
	max_health = round(max_health * serafin_boost_mult)
	current_health = max_health
	water_impulse_damage *= serafin_boost_mult
	wave_damage *= serafin_boost_mult
	water_lance_damage *= serafin_boost_mult
	glide_speed *= 1.14
	action_cooldown = maxf(0.28, action_cooldown / serafin_boost_mult)
	puddle_submerge_cooldown = maxf(0.55, puddle_submerge_cooldown / serafin_boost_mult)
	river_swim_cooldown = maxf(0.80, river_swim_cooldown / serafin_boost_mult)
	set_meta("serafin_boosted_x3", true)


## Configura a esta Tulpa como Tulpa Hidromorfa Shadow (Plasma Azul / Cian saturado + stats/habilidades x3)
func configure_serafin_shadow(mult: float = 3.0) -> void:
	is_serafin_shadow = true
	drops_floor_key_on_death = false
	add_to_group("serafin_shadows")
	if serafin_boost_mult <= 1.01:
		apply_serafin_x3_boost(mult)
	if is_inside_tree():
		_apply_shadow_shader_now()


func _apply_shadow_shader_now() -> void:
	if body_visual != null and SHADOW_FX_SCRIPT != null:
		SerafinShadowFX_JefeP2.apply_to_visual_rig(body_visual, SerafinShadowFX_JefeP2.PLASMA_CYAN_TINT, SerafinShadowFX_JefeP2.PLASMA_CYAN_CORE)


func _show_feedback(txt: String, col: Color) -> void:
	feedback_text = txt
	feedback_color = col
	feedback_timer = 0.90


func _next_wave_size_is_large() -> bool:
	var pat: Array = WAVE_SIZE_PATTERNS[active_wave_pattern_idx] as Array
	var is_large: bool = (int(pat[active_wave_step_idx]) == 1)
	active_wave_step_idx += 1
	if active_wave_step_idx >= pat.size():
		active_wave_step_idx = 0
		# Elegir un patrón distinto al recién completado para evitar repetición monótona
		var next_idx: int = (active_wave_pattern_idx + 1 + randi() % maxi(1, WAVE_SIZE_PATTERNS.size() - 1)) % WAVE_SIZE_PATTERNS.size()
		active_wave_pattern_idx = next_idx
	return is_large


func _enter_state(new_state: State) -> void:
	current_state = new_state
	var cd_div: float = maxf(1.0, serafin_boost_mult)
	match new_state:
		State.RODEO:
			_set_submerged(false)
			if action_cooldown <= 0.0:
				action_cooldown = maxf(0.38, (0.95 if not is_split_clone else 1.10) / cd_div)
		State.WATER_IMPULSE_TELEGRAPH:
			velocity = Vector2.ZERO
			impulse_hit_player = false
			impulse_stuck_to_player = false
			state_timer = maxf(0.22, 0.38 / cd_div)
			_show_feedback("DESLIZAMIENTO AGRESIVO", Color(0.32, 0.88, 1.0))
		State.WATER_IMPULSE_DASH:
			state_timer = 0.56 # Tiempo suficiente para deslizarse libremente hasta pegarse al jugador
		State.POST_SLIDE_WAIT:
			velocity = Vector2.ZERO
			state_timer = POST_SLIDE_WAVE_DELAY # 1.0s exacto pegado al jugador antes de lanzar la ola
			_show_feedback("OLA EN 1.0s", Color(0.42, 0.94, 1.0))
		State.BACKSTEP_SLIDE:
			state_timer = 0.24
			_show_feedback("DESLIZAMIENTO TRASERO", Color(0.45, 0.96, 1.0))
		State.WALL_SLAM_PAUSE:
			velocity = Vector2.ZERO
			state_timer = WALL_SLAM_RECOVERY_PAUSE
			_show_feedback("¡IMPACTO EN PARED! RECUPERANDO...", Color(1.0, 0.72, 0.34))
		State.WALL_SLAM_APPROACH:
			state_timer = 0.0
			_show_feedback("ACECHANDO (STUN PARED)", Color(0.42, 0.92, 1.0))
		State.PARALIZADO:
			velocity = Vector2.ZERO
			state_timer = PARALYZE_DURATION # 1.5s exactos al fallar ataque cercano
			_show_feedback("¡PARALIZADO! (1.5s)", Color(0.45, 0.95, 1.0))
		State.BACK_WAVE_CAST:
			velocity = Vector2.ZERO
			state_timer = maxf(0.28, 0.42 / cd_div)
			_show_feedback("OLA CARDINAL (3× MURO)", Color(0.26, 0.78, 1.0))
		State.FRONT_WAVE_CAST:
			velocity = Vector2.ZERO
			if wall_slam_followup_telegraph_override > 0.0:
				state_timer = wall_slam_followup_telegraph_override
				wall_slam_followup_telegraph_override = 0.0
				_show_feedback("¡GOLPE TRAS STUN!", Color(1.0, 0.45, 0.38))
			else:
				state_timer = maxf(0.30, 0.46 / cd_div)
				_show_feedback("OLAS FRONTALES", Color(0.22, 0.84, 1.0))
		State.MIRROR_WAVE_WAIT:
			velocity = Vector2.ZERO
			state_timer = MIRROR_WAVE_DELAY
			_show_feedback("RÉPLICA ESPEJO (0.5s)", Color(0.46, 0.96, 1.0))
		State.PUDDLE_SUBMERGE:
			velocity = Vector2.ZERO
			state_timer = 0.58
			is_river_swimming = false
			_set_submerged(true)
			_show_feedback("SUMERSIÓN EN CHARCO", Color(0.35, 0.92, 1.0))
		State.PUDDLE_EMERGE:
			global_position = submerge_target_pos
			is_river_swimming = false
			_set_submerged(false)
			velocity = Vector2.ZERO
			state_timer = 0.22
			_show_feedback("EMERSIÓN", Color(0.55, 0.98, 1.0))
		State.RIVER_APPROACH:
			is_river_swimming = false
			_set_submerged(false)
			river_approach_timer = 2.65
			_show_feedback("HACIA EL RÍO", Color(0.32, 0.86, 1.0))
		State.RIVER_ENTER:
			velocity = Vector2.ZERO
			knockback_velocity = Vector2.ZERO
			is_river_swimming = true
			_set_submerged(true)
			state_timer = RIVER_ENTER_DURATION
			_show_feedback("SE SUMERGE EN EL RÍO", Color(0.30, 0.88, 1.0))
		State.RIVER_SWIM:
			velocity = Vector2.ZERO
			knockback_velocity = Vector2.ZERO
			is_river_swimming = true
			_set_submerged(true)
			river_swim_elapsed = 0.0
			river_min_swim_time = randf_range(1.25, 2.05)
			river_max_swim_time = randf_range(2.90, 3.75)
			tulpa_river_entered.emit(global_position)
		State.RIVER_EMERGE:
			velocity = Vector2.ZERO
			knockback_velocity = Vector2.ZERO
			is_river_swimming = true
			_set_submerged(true)
			state_timer = RIVER_EMERGE_DURATION
			_show_feedback("¡EMERGE DEL RÍO!", Color(0.56, 0.98, 1.0))
		State.REPOSITION_MOVE:
			is_river_swimming = false
			_set_submerged(false)
			state_timer = 1.75
			_show_feedback("REPOSICIONANDO AL CENTRO" if reposition_heading_to_center else "DESPLAZAMIENTO TÁCTICO", Color(0.38, 0.90, 1.0))


func _set_submerged(is_hidden_state: bool) -> void:
	is_submerged_hidden = is_hidden_state
	if not is_hidden_state:
		is_river_swimming = false
	if body_visual != null:
		body_visual.visible = not is_hidden_state
	if col_shape != null:
		col_shape.set_deferred("disabled", is_hidden_state)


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
	if not _ray_hits_obstacle(base_dir, probe_dist) and not is_on_wall():
		return base_dir
	for deg: float in [35.0, 70.0, 105.0, 140.0]:
		for s: float in [avoid_side_sign, -avoid_side_sign]:
			var cand: Vector2 = base_dir.rotated(deg_to_rad(deg * s))
			if not _ray_hits_obstacle(cand, probe_dist):
				if avoid_commit_timer <= 0.0 or s == avoid_side_sign:
					avoid_side_sign = s
					avoid_commit_timer = 0.55
				return cand
	return base_dir.rotated(deg_to_rad(90.0 * avoid_side_sign))


## Separación suave para convivencia física limpia cuando coincidan los 3 jefes en escena
func _apply_boss_separation(delta: float) -> void:
	if is_submerged_hidden:
		return
	var sep_vec: Vector2 = Vector2.ZERO
	for node in get_tree().get_nodes_in_group("boss"):
		if node == self or not is_instance_valid(node) or not (node is Node2D):
			continue
		var diff: Vector2 = global_position - (node as Node2D).global_position
		var d: float = diff.length()
		if d > 0.1 and d < 76.0:
			sep_vec += diff.normalized() * ((76.0 - d) / 76.0)
	if sep_vec.length_squared() > 0.001:
		velocity += sep_vec.normalized() * 140.0 * clampf(delta * 10.0, 0.0, 1.0)


func _physics_process(delta: float) -> void:
	anim_time += delta
	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
	if feedback_timer > 0.0:
		feedback_timer = maxf(0.0, feedback_timer - delta)
	if action_cooldown > 0.0 and current_state == State.RODEO:
		action_cooldown = maxf(0.0, action_cooldown - delta)
	if puddle_submerge_cooldown > 0.0:
		puddle_submerge_cooldown = maxf(0.0, puddle_submerge_cooldown - delta)
	if river_swim_cooldown > 0.0:
		river_swim_cooldown = maxf(0.0, river_swim_cooldown - delta)
	if wave_cast_cooldown > 0.0:
		wave_cast_cooldown = maxf(0.0, wave_cast_cooldown - delta)
	if wall_slam_stun_remaining > 0.0:
		wall_slam_stun_remaining = maxf(0.0, wall_slam_stun_remaining - delta)
	_process_pending_mirror_volleys(delta)

	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	var valid_p: bool = (player != null and is_instance_valid(player) and player.get("is_dead") != true)
	var target: Node2D = player if valid_p else null

	match current_state:
		State.RODEO:
			_process_rodeo(delta, target)
		State.WATER_IMPULSE_TELEGRAPH:
			_process_impulse_telegraph(delta, target)
		State.WATER_IMPULSE_DASH:
			_process_impulse_dash(delta, target)
		State.POST_SLIDE_WAIT:
			_process_post_slide_wait(delta, target)
		State.BACKSTEP_SLIDE:
			_process_backstep_slide(delta, target)
		State.WALL_SLAM_PAUSE:
			_process_wall_slam_pause(delta, target)
		State.WALL_SLAM_APPROACH:
			_process_wall_slam_approach(delta, target)
		State.PARALIZADO:
			_process_paralizado(delta, target)
		State.BACK_WAVE_CAST:
			_process_back_wave_cast(delta, target)
		State.FRONT_WAVE_CAST:
			_process_front_wave_cast(delta, target)
		State.MIRROR_WAVE_WAIT:
			_process_mirror_wave_wait(delta, target)
		State.PUDDLE_SUBMERGE:
			_process_puddle_submerge(delta)
		State.PUDDLE_EMERGE:
			_process_puddle_emerge(delta, target)
		State.RIVER_APPROACH:
			_process_river_approach(delta, target)
		State.RIVER_ENTER:
			_process_river_enter(delta)
		State.RIVER_SWIM:
			_process_river_swim(delta, target)
		State.RIVER_EMERGE:
			_process_river_emerge(delta, target)
		State.REPOSITION_MOVE:
			_process_reposition_move(delta, target)

	if not is_submerged_hidden:
		_apply_boss_separation(delta)
		if knockback_velocity.length_squared() > 0.5:
			velocity += knockback_velocity
			knockback_velocity = knockback_velocity.lerp(Vector2.ZERO, 12.0 * delta)
		else:
			knockback_velocity = Vector2.ZERO
		velocity = velocity.limit_length(820.0)
		move_and_slide()

	_update_visuals()
	queue_redraw()


func _process_rodeo(delta: float, player: Node2D) -> void:
	if player == null:
		velocity = velocity.move_toward(Vector2.ZERO, 500.0 * delta)
		return

	var to_p: Vector2 = player.global_position - global_position
	var dist: float = to_p.length()
	var dir_to_p: Vector2 = to_p.normalized() if dist > 0.001 else Vector2.DOWN
	facing_direction = dir_to_p
	facing_dir = dir_to_p

	# Garantiza un charco inicial en la zona central de la arena al iniciar combate (para el ciclo Río -> Charco -> Ataque)
	if not center_puddle_initialized and get_parent() != null:
		center_puddle_initialized = true
		if _find_center_puddle_index() == -1:
			_spawn_center_puddle()

	# IA táctica de charcos SIN BUCLES:
	# Solo usa un charco alcanzable cuando existe intención real (acercarse/presionar o huir/alejarse)
	# y respeta tanto el cooldown global anti-bucle como el cooldown anti-repetición por charco.
	_prune_puddles()
	if puddle_submerge_cooldown <= 0.0 and shared_puddles.size() >= MIN_PUDDLES_FOR_STEALTH:
		var plan: Dictionary = _evaluate_tactical_puddle_plan(player, dist)
		if bool(plan.get("use_puddle", false)):
			var entry_idx: int = int(plan["entry_idx"])
			var exit_idx: int = int(plan["exit_idx"])
			var entry_pos: Vector2 = (shared_puddles[entry_idx] as Dictionary)["pos"] as Vector2
			var d_entry: float = global_position.distance_to(entry_pos)
			if d_entry <= PUDDLE_ENTER_MAX_DIST and action_cooldown <= 0.45:
				_start_puddle_submerge(player, entry_idx, exit_idx)
				return
			# Solo acercarse a un charco de entrada si está cerca (<= 200 px) y aporta ventaja táctica real
			if d_entry <= 200.0:
				var to_entry: Vector2 = (entry_pos - global_position).normalized()
				var steer_puddle: Vector2 = _steer_around_obstacles(to_entry, 72.0, delta)
				velocity = velocity.move_toward(steer_puddle * (glide_speed * 1.18), 720.0 * delta)
				return

	# Si Tulpa está pegada al río del Jefe del Piso 2 y el cooldown está listo, puede zambullirse para dar vueltas/flanquear
	var river_n: Node2D = _resolve_boss_river()
	if river_n != null and river_swim_cooldown <= 0.0 and action_cooldown <= 0.42:
		if river_n.has_method("project_world_point"):
			var proj_r: Dictionary = river_n.call("project_world_point", global_position) as Dictionary
			if float(proj_r.get("distance_to_river", 9999.0)) <= 105.0:
				if _start_river_approach_or_enter(player):
					return

	# Movimiento de rodeo fluido a glide_speed (+1.50% respecto al Rey Gólem) SIN daño de contacto
	var preferred_dist: float = 220.0 if not is_split_clone else 185.0
	var tangent: Vector2 = Vector2(-dir_to_p.y, dir_to_p.x) * orbit_sign
	var radial_pull: float = clampf((dist - preferred_dist) / 140.0, -0.75, 0.85)
	var desired: Vector2 = (tangent * 0.82 + dir_to_p * radial_pull).normalized()
	var steer: Vector2 = _steer_around_obstacles(desired, 76.0, delta)
	velocity = velocity.move_toward(steer * glide_speed, 680.0 * delta)

	if action_cooldown <= 0.0:
		_choose_next_tulpa_ability(player, dist, dir_to_p)


func _is_puddle_on_cooldown(puddle_idx: int) -> bool:
	if puddle_idx < 0 or puddle_idx >= shared_puddles.size():
		return true
	var pd: Dictionary = shared_puddles[puddle_idx] as Dictionary
	return Time.get_ticks_msec() < int(pd.get("cooldown_until_ms", 0))


func _evaluate_tactical_puddle_plan(player: Node2D, dist_to_player: float) -> Dictionary:
	var best_plan: Dictionary = {"use_puddle": false, "entry_idx": -1, "exit_idx": -1}
	if puddle_submerge_cooldown > 0.0 or shared_puddles.size() < MIN_PUDDLES_FOR_STEALTH or player == null:
		return best_plan

	var p_pos: Vector2 = player.global_position
	var want_flee: bool = (current_health < max_health * 0.45 and dist_to_player < 165.0)
	var want_press: bool = (dist_to_player >= LONG_RANGE_PUDDLE_DIST) or (is_split_clone and dist_to_player >= 245.0)
	if not want_flee and not want_press:
		return best_plan

	var best_score: float = 0.0
	for e_i in range(shared_puddles.size()):
		if _is_puddle_on_cooldown(e_i):
			continue
		var ep: Vector2 = (shared_puddles[e_i] as Dictionary)["pos"] as Vector2
		var d_to_entry: float = global_position.distance_to(ep)
		# Base: solo charcos entrables (<= 108 px); Shadow x3: hasta 200 px generando charco a sus pies
		var max_entry_reach: float = 200.0 if is_serafin_shadow_x3 else PUDDLE_ENTER_MAX_DIST
		if d_to_entry > max_entry_reach:
			continue
		for x_i in range(shared_puddles.size()):
			if x_i == e_i or _is_puddle_on_cooldown(x_i):
				continue
			var xp: Vector2 = (shared_puddles[x_i] as Dictionary)["pos"] as Vector2
			var d_exit_to_player: float = xp.distance_to(p_pos)
			var score: float = 0.0
			if want_flee:
				# Intención real de huir: el charco de salida debe alejar al menos 160 px de Rym
				if d_exit_to_player >= dist_to_player + 160.0:
					score = (d_exit_to_player - dist_to_player) - d_to_entry * 0.4
			elif want_press:
				# Intención real de acercarse/presionar: debe acercar >= 140 px y dejar en rango de combate útil (<= 330 px)
				var min_gain: float = 100.0 if is_split_clone else 140.0
				var max_exit_dist: float = 340.0 if not is_split_clone else 300.0
				if d_exit_to_player <= dist_to_player - min_gain and d_exit_to_player <= max_exit_dist:
					score = (dist_to_player - d_exit_to_player) - d_to_entry * 0.5
			if score > best_score:
				best_score = score
				best_plan = {"use_puddle": true, "entry_idx": e_i, "exit_idx": x_i}
	return best_plan


func _choose_next_tulpa_ability(player: Node2D, dist: float, dir_to_p: Vector2) -> void:
	_prune_puddles()

	# 1. Movilidad táctica constante con charcos (capacidad de hasta 9 charcos):
	#    - Generar charco a sus pies para desplazarse por la red existente.
	#    - Generar charco lejos de Rym, desplazarse a él y atacar desde la distancia.
	#    - Generar charco cerca de Rym, desplazarse a él y atacar a corta distancia.
	if puddle_submerge_cooldown <= 0.0 and player != null:
		if shared_puddles.size() >= MIN_PUDDLES_FOR_STEALTH:
			var plan: Dictionary = _evaluate_tactical_puddle_plan(player, dist)
			if bool(plan.get("use_puddle", false)):
				var e_idx: int = int(plan["entry_idx"])
				var ep: Vector2 = (shared_puddles[e_idx] as Dictionary)["pos"] as Vector2
				if global_position.distance_to(ep) > PUDDLE_ENTER_MAX_DIST:
					# Genera un charco justo a sus pies para entrar de inmediato en la red
					e_idx = _spawn_puddle_at_feet() if is_serafin_shadow_x3 else _find_nearby_enterable_puddle_index()
				if e_idx >= 0:
					attack_cycle_index += 1
					pending_puddle_attack_style = 0
					_start_puddle_submerge(player, e_idx, int(plan["exit_idx"]), true)
					return

		if is_serafin_shadow_x3 and ((attack_cycle_index % 2 == 1) or dist >= 310.0 or (current_health < max_health * 0.55 and dist <= 155.0)):
			if _try_execute_dynamic_puddle_maneuver(player, dist):
				attack_cycle_index += 1
				return

	# 2. Ciclo Río -> Charco -> Ataque
	var river_n: Node2D = _resolve_boss_river()
	if river_n != null and river_swim_cooldown <= 0.0 and dist > 185.0:
		var want_river_cycle: bool = (dist >= 275.0) or (attack_cycle_index > 0 and (attack_cycle_index % 3 == 2))
		if want_river_cycle and _start_river_approach_or_enter(player):
			return

	var mod_i: int = attack_cycle_index % 3
	attack_dir = dir_to_p
	if mod_i == 0:
		attack_cycle_index += 1
		_enter_state(State.WATER_IMPULSE_TELEGRAPH)
	elif wave_cast_cooldown > 0.0:
		if dist <= 300.0:
			attack_cycle_index += 1
			_enter_state(State.WATER_IMPULSE_TELEGRAPH)
		else:
			action_cooldown = maxf(action_cooldown, wave_cast_cooldown)
	elif mod_i == 1:
		attack_cycle_index += 1
		_enter_state(State.FRONT_WAVE_CAST)
	else:
		attack_cycle_index += 1
		_enter_state(State.BACK_WAVE_CAST)


func _clamp_puddle_to_arena(raw_pt: Vector2) -> Vector2:
	var rel: Vector2 = raw_pt - arena_center
	var max_r: float = 540.0
	if rel.length() > max_r:
		raw_pt = arena_center + rel.normalized() * max_r
	return _compute_wave_puddle_spawn_pos(raw_pt)


func _spawn_puddle_at_feet() -> int:
	return _spawn_tulpa_puddle(_clamp_puddle_to_arena(global_position), false, false)


## Ejecuta maniobras activas de generación de charcos:
## - Charco a sus pies -> red existente
## - Charco lejos de Rym -> teletransporte -> ataque a distancia
## - Charco cerca de Rym -> teletransporte -> ataque a corta distancia
func _try_execute_dynamic_puddle_maneuver(player: Node2D, dist_to_player: float) -> bool:
	if get_parent() == null or player == null:
		return false
	var entry_idx: int = _find_nearby_enterable_puddle_index()
	if entry_idx < 0:
		entry_idx = _spawn_puddle_at_feet()
	if entry_idx < 0:
		return false

	var p_pos: Vector2 = player.global_position
	var roll: float = randf()
	var choose_far_ranged: bool = (dist_to_player <= 185.0) or (roll < 0.45 and dist_to_player < 340.0)
	var choose_near_close: bool = (not choose_far_ranged) and (dist_to_player >= 220.0 or roll < 0.82)

	if choose_far_ranged:
		var away_vec: Vector2 = (arena_center - p_pos)
		var base_ang: float = away_vec.angle() if away_vec.length_squared() > 25.0 else (randf() * TAU)
		var far_ang: float = base_ang + randf_range(-0.75, 0.75)
		var far_pt: Vector2 = _clamp_puddle_to_arena(p_pos + Vector2.from_angle(far_ang) * randf_range(340.0, 450.0))
		if far_pt.distance_to(global_position) >= 95.0:
			var far_idx: int = _spawn_tulpa_puddle(far_pt, false, false)
			if far_idx >= 0 and far_idx != entry_idx:
				pending_puddle_attack_style = 2 # Ataque desde la distancia
				_show_feedback("CHARCO LEJANO -> ATAQUE A DISTANCIA", Color(0.40, 0.92, 1.0))
				_start_puddle_submerge(player, entry_idx, far_idx, true)
				return true

	if choose_near_close:
		var flank_ang: float = (global_position - p_pos).angle() + (PI * 0.65 * orbit_sign) + randf_range(-0.35, 0.35)
		var near_pt: Vector2 = _clamp_puddle_to_arena(p_pos + Vector2.from_angle(flank_ang) * randf_range(120.0, 172.0))
		if near_pt.distance_to(global_position) >= 95.0:
			var near_idx: int = _spawn_tulpa_puddle(near_pt, false, false)
			if near_idx >= 0 and near_idx != entry_idx:
				pending_puddle_attack_style = 1 # Ataque a corta distancia
				_show_feedback("CHARCO CERCANO -> ATAQUE CORTO", Color(0.52, 0.98, 1.0))
				_start_puddle_submerge(player, entry_idx, near_idx, true)
				return true

	# Desplazamiento táctico por la red usando el charco generado a sus pies
	if shared_puddles.size() >= 2:
		pending_puddle_attack_style = 0
		_start_puddle_submerge(player, entry_idx, -1, true)
		return true
	return false


func _process_impulse_telegraph(delta: float, player: Node2D) -> void:
	state_timer -= delta
	if player != null:
		var d_v: Vector2 = player.global_position - global_position
		if d_v.length_squared() > 0.01:
			attack_dir = d_v.normalized()
			facing_direction = attack_dir
			facing_dir = attack_dir
	if state_timer <= 0.0:
		_enter_state(State.WATER_IMPULSE_DASH)


func _process_impulse_dash(delta: float, player: Node2D) -> void:
	state_timer -= delta
	# Deslizamiento agresivo al ritmo del Rey Gólem (670 px/s) corrigiendo suavemente hasta pegarse al jugador
	if player != null and not impulse_hit_player:
		var to_p: Vector2 = player.global_position - global_position
		var dist_p: float = to_p.length()
		if dist_p > 0.01:
			var steer_p: Vector2 = _steer_around_obstacles(to_p.normalized(), 64.0, delta)
			attack_dir = attack_dir.lerp(steer_p, clampf(delta * 4.5, 0.0, 1.0)).normalized()
			facing_direction = attack_dir
			facing_dir = attack_dir

		velocity = attack_dir * aggressive_slide_speed

		var hit_r: float = STICK_TO_PLAYER_DIST + (10.0 if not is_split_clone else 4.0)
		if dist_p <= hit_r:
			impulse_stuck_to_player = true
			if player.has_method("take_damage"):
				var inflicted: float = float(player.call("take_damage", water_impulse_damage, global_position))
				if inflicted > 0.0:
					impulse_hit_player = true
					damage_inflicted_to_player += inflicted
					# Conserva intacta la fuerza actual del empuje (sin reducirla) y activa parálisis 1.0s / wall-slam 3.0s
					if player.has_method("apply_tulpa_push_knockback"):
						player.call("apply_tulpa_push_knockback", attack_dir * water_impulse_knockback, self)
					elif player.get("knockback_velocity") != null:
						player.set("knockback_velocity", attack_dir * water_impulse_knockback)
					# Se desliza a la espalda del jugador (si Rym choca pared, on_player_wall_slammed toma el control cronometrado)
					var p_face: Vector2 = (player.get("facing_dir") as Vector2) if (player.get("facing_dir") is Vector2) else attack_dir
					if p_face.length_squared() < 0.01:
						p_face = attack_dir
					backstep_target = player.global_position - p_face.normalized() * 68.0
					_enter_state(State.BACKSTEP_SLIDE)
					return
			# Llegó a pegarse al jugador (aunque Rym haya esquivado con dash/i-frames): espera 1.0s y lanza ola
			_enter_state(State.POST_SLIDE_WAIT)
			return
	else:
		velocity = attack_dir * aggressive_slide_speed

	if state_timer <= 0.0:
		# Si el ataque cercano falló y no llegó a impactar ni pegarse -> 1.5s de parálisis
		if not impulse_hit_player and not impulse_stuck_to_player:
			_enter_state(State.PARALIZADO)
		else:
			_enter_state(State.POST_SLIDE_WAIT)


func _process_backstep_slide(delta: float, player: Node2D) -> void:
	state_timer -= delta
	var to_back: Vector2 = backstep_target - global_position
	if to_back.length() > 14.0:
		var steer_b: Vector2 = _steer_around_obstacles(to_back.normalized(), 56.0, delta)
		velocity = steer_b * (aggressive_slide_speed * 0.85)
	else:
		velocity = Vector2.ZERO
	if player != null:
		facing_direction = (player.global_position - global_position).normalized()
		facing_dir = facing_direction
	if state_timer <= 0.0:
		# Tras pegarse a la espalda del jugador, espera 1.0s y dispara su ataque de ola
		_enter_state(State.POST_SLIDE_WAIT)


## Notificado por Player cuando el empuje de Tulpa estrella a Rym contra pared, límite de sala o pilar (3.0s de stun).
## Tulpa hace primero una pausa de recuperación y luego se acerca sincronizando su golpe justo al final de los 3.0s
## para dejar una ventana mínima pero justa de reacción.
func on_player_wall_slammed(_player_node: Node2D, stun_duration: float = 3.0) -> void:
	if current_health <= 0.0 or is_submerged_hidden:
		return
	wall_slam_stun_remaining = maxf(1.5, stun_duration)
	tulpa_wall_slam_triggered.emit(wall_slam_stun_remaining)
	_enter_state(State.WALL_SLAM_PAUSE)


func _process_wall_slam_pause(delta: float, player: Node2D) -> void:
	velocity = Vector2.ZERO
	state_timer -= delta
	if player != null:
		var d_p: Vector2 = player.global_position - global_position
		if d_p.length_squared() > 0.01:
			facing_direction = d_p.normalized()
			facing_dir = facing_direction
	if state_timer <= 0.0:
		_enter_state(State.WALL_SLAM_APPROACH)


func _process_wall_slam_approach(delta: float, player: Node2D) -> void:
	if player == null:
		_enter_state(State.RODEO)
		return
	var to_p: Vector2 = player.global_position - global_position
	var dist_p: float = to_p.length()
	var dir_p: Vector2 = to_p.normalized() if dist_p > 0.001 else Vector2.DOWN
	facing_direction = dir_p
	facing_dir = dir_p
	attack_dir = dir_p

	# Ajustar velocidad de acercamiento para llegar a distancia de presión (82 px) sin golpear antes de tiempo
	if dist_p > 82.0:
		var time_avail: float = maxf(0.25, wall_slam_stun_remaining - WALL_SLAM_PRE_STRIKE_WINDOW)
		var paced_speed: float = clampf((dist_p - 76.0) / time_avail, glide_speed * 0.65, glide_speed * 1.45)
		var steer_a: Vector2 = _steer_around_obstacles(dir_p, 64.0, delta)
		velocity = velocity.move_toward(steer_a * paced_speed, 680.0 * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, 680.0 * delta)

	# Inicia la telegrafía de golpe (0.62s) justo a ~0.36s de acabar el stun de 3.0s -> deja ~0.26s de reacción justa
	if wall_slam_stun_remaining <= WALL_SLAM_PRE_STRIKE_WINDOW:
		wall_slam_followup_telegraph_override = WALL_SLAM_FOLLOWUP_TELEGRAPH
		_enter_state(State.FRONT_WAVE_CAST)


## Al terminar el deslizamiento pegado al jugador, espera 1.0s y lanza su ataque de ola
func _process_post_slide_wait(delta: float, player: Node2D) -> void:
	state_timer -= delta
	if player != null:
		var to_p: Vector2 = player.global_position - global_position
		if to_p.length_squared() > 0.01:
			attack_dir = to_p.normalized()
			facing_direction = attack_dir
			facing_dir = attack_dir
		# Mantenerse pegado suavemente mientras cuenta el 1.0s
		if to_p.length() > 64.0:
			var steer_c: Vector2 = _steer_around_obstacles(attack_dir, 56.0, delta)
			velocity = velocity.move_toward(steer_c * (glide_speed * 1.10), 620.0 * delta)
		else:
			velocity = velocity.move_toward(Vector2.ZERO, 620.0 * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, 620.0 * delta)

	if state_timer <= 0.0:
		_maybe_spawn_wave_puddle()
		_fire_front_partial_waves(attack_dir, player)
		var post_cd_slide: float = maxf(0.85, 1.45 / maxf(1.0, serafin_boost_mult))
		if is_serafin_shadow_x3 and not pending_mirror_volleys.is_empty():
			mirror_pending_post_cd = post_cd_slide
			_enter_state(State.MIRROR_WAVE_WAIT)
		else:
			_finish_attack_and_reposition(player, post_cd_slide)


func _process_paralizado(delta: float, player: Node2D) -> void:
	velocity = Vector2.ZERO
	state_timer -= delta
	if state_timer <= 0.0:
		# Al terminar los 1.5s de parálisis, si Rym sigue muy cerca, dispara de inmediato lanza fina de agua a presión
		if player != null and global_position.distance_to(player.global_position) <= PARALYZE_RECOVERY_CLOSE_RANGE:
			_fire_pressurized_water_lance(player)
			action_cooldown = maxf(0.55, 0.90 / maxf(1.0, serafin_boost_mult))
		else:
			# El ataque cercano falló y no golpeó -> cooldown de 2.5s tras recuperarse
			action_cooldown = maxf(0.85, MISS_RECOVERY_COOLDOWN / maxf(1.0, serafin_boost_mult))
		_enter_state(State.RODEO)


func _on_projectile_attack_resolved(did_hit: bool) -> void:
	if not did_hit:
		# Si el ataque (ola o lanza) no golpeó al jugador -> establecer cooldown posterior en 2.5s
		var miss_cd: float = maxf(0.85, MISS_RECOVERY_COOLDOWN / maxf(1.0, serafin_boost_mult))
		action_cooldown = maxf(action_cooldown, miss_cd)


func _fire_pressurized_water_lance(player: Node2D) -> void:
	if get_parent() == null or TULPA_LANCE_SCRIPT == null or player == null:
		return
	var dir_l: Vector2 = (player.global_position - global_position).normalized()
	if dir_l.length_squared() < 0.001:
		dir_l = facing_direction
	facing_direction = dir_l
	facing_dir = dir_l

	var lance: Area2D = Area2D.new()
	lance.set_script(TULPA_LANCE_SCRIPT)
	lance.global_position = global_position + dir_l * 28.0 + Vector2(0.0, -18.0)
	lance.call(
		"setup_lance",
		dir_l,
		water_lance_damage,
		water_lance_speed,
		540.0 if not is_split_clone else 420.0,
		elevation_level,
		self,
		is_split_clone
	)
	if lance.has_signal("lance_resolved"):
		lance.connect("lance_resolved", _on_projectile_attack_resolved)
	get_parent().add_child(lance)
	_show_feedback("¡LANZA DE AGUA A PRESIÓN!", Color(0.68, 0.98, 1.0))
	tulpa_water_lance_fired.emit(lance)


func _snap_to_cardinal_direction(dir: Vector2) -> Vector2:
	if dir.length_squared() < 0.0001:
		return Vector2.DOWN
	if absf(dir.x) >= absf(dir.y):
		return Vector2.RIGHT if dir.x >= 0.0 else Vector2.LEFT
	return Vector2.DOWN if dir.y >= 0.0 else Vector2.UP


func _process_back_wave_cast(delta: float, player: Node2D) -> void:
	state_timer -= delta
	if player != null:
		var to_p: Vector2 = player.global_position - global_position
		if to_p.length_squared() > 0.01:
			# Restringido estrictamente a los 4 puntos cardinales (arriba, abajo, izquierda, derecha)
			attack_dir = _snap_to_cardinal_direction(to_p)
			facing_direction = attack_dir
			facing_dir = attack_dir
	else:
		attack_dir = _snap_to_cardinal_direction(facing_direction)
	if state_timer <= 0.0:
		_maybe_spawn_wave_puddle()
		_fire_back_straight_wave(attack_dir, player)
		var post_cd_back: float = maxf(0.95, WAVE_POST_ACTION_COOLDOWN / maxf(1.0, serafin_boost_mult))
		if is_serafin_shadow_x3 and not pending_mirror_volleys.is_empty():
			mirror_pending_post_cd = post_cd_back
			_enter_state(State.MIRROR_WAVE_WAIT)
		else:
			_finish_attack_and_reposition(player, post_cd_back)


func _process_front_wave_cast(delta: float, player: Node2D) -> void:
	state_timer -= delta
	if player != null:
		var to_p: Vector2 = player.global_position - global_position
		if to_p.length_squared() > 0.01:
			# Dirección frontal limpia hacia el jugador (proyectando los ataques hacia adelante de Tulpa)
			attack_dir = to_p.normalized()
			facing_direction = attack_dir
			facing_dir = attack_dir
	if state_timer <= 0.0:
		_maybe_spawn_wave_puddle()
		_fire_front_partial_waves(attack_dir, player)
		var post_cd_front: float = maxf(0.95, WAVE_POST_ACTION_COOLDOWN / maxf(1.0, serafin_boost_mult))
		if is_serafin_shadow_x3 and not pending_mirror_volleys.is_empty():
			mirror_pending_post_cd = post_cd_front
			_enter_state(State.MIRROR_WAVE_WAIT)
		else:
			_finish_attack_and_reposition(player, post_cd_front)


func _process_mirror_wave_wait(delta: float, player: Node2D) -> void:
	velocity = Vector2.ZERO
	state_timer -= delta
	if state_timer <= 0.0 and pending_mirror_volleys.is_empty():
		_finish_attack_and_reposition(player, mirror_pending_post_cd)


## Instancia compartida basada en la estructura del segundo ataque (WaveMode.FRONT_PARTIAL),
## manteniendo intacta su rotación limpia por travel_dir.angle(), hitbox centrada y señal wave_resolved.
func _spawn_front_style_wave(
	f_dir: Vector2,
	launch_pos: Vector2,
	length_px: float,
	thickness_px: float,
	speed_px: float,
	max_dist_px: float,
	dmg: float
) -> void:
	if get_parent() == null or TULPA_WAVE_SCRIPT == null:
		return
	var wave: Area2D = Area2D.new()
	wave.set_script(TULPA_WAVE_SCRIPT)
	if wave.has_signal("wave_resolved"):
		wave.connect("wave_resolved", _on_projectile_attack_resolved)
	get_parent().add_child(wave)
	wave.global_position = launch_pos
	wave.call(
		"setup_wave",
		1, # WaveMode.FRONT_PARTIAL
		f_dir,
		length_px,
		thickness_px,
		speed_px,
		max_dist_px,
		dmg,
		wave_knockback,
		elevation_level,
		self
	)


func _process_pending_mirror_volleys(delta: float) -> void:
	if pending_mirror_volleys.is_empty():
		return
	for i in range(pending_mirror_volleys.size() - 1, -1, -1):
		var entry: Dictionary = pending_mirror_volleys[i]
		var rem: float = float(entry.get("delay", 0.0)) - delta
		if rem <= 0.0:
			var specs: Array = entry.get("waves", []) as Array
			for w_raw in specs:
				var ws: Dictionary = w_raw as Dictionary
				_spawn_front_style_wave(
					ws["dir"] as Vector2,
					ws["pos"] as Vector2,
					float(ws["len"]),
					float(ws["thick"]),
					float(ws["spd"]),
					float(ws["dist"]),
					float(ws["dmg"])
				)
			pending_mirror_volleys.remove_at(i)
		else:
			entry["delay"] = rem


## Ataque largo grande de Tulpa con réplica espejo a los 0.5s en la misma dirección:
func _fire_back_straight_wave(launch_dir: Vector2, player: Node2D = null) -> void:
	if get_parent() == null or TULPA_WAVE_SCRIPT == null:
		return
	var raw_dir: Vector2 = launch_dir if launch_dir.length_squared() > 0.001 else facing_direction
	if player != null:
		var direct_p: Vector2 = player.global_position - global_position
		if direct_p.length_squared() > 0.01:
			raw_dir = direct_p
	var f_dir: Vector2 = _snap_to_cardinal_direction(raw_dir)
	var clone_mult: float = 0.72 if is_split_clone else 1.0
	var len_w: float = LARGE_WAVE_WIDTH * LONG_WAVE_LENGTH_MULT * clone_mult               # 540.0 px (2.5x) / 388.8 px en clones
	var thick_w: float = FRONT_LARGE_WAVE_THICKNESS * LONG_WAVE_THICKNESS_MULT * (0.85 if is_split_clone else 1.0)
	var launch_forward: float = minf(REY_GOLEM_LATERAL_ATTACK_DIST * 0.45, 78.0)
	var launch_pos: Vector2 = global_position + f_dir * launch_forward
	var reach_dist: float = len_w + 180.0
	_spawn_front_style_wave(
		f_dir,
		launch_pos,
		len_w,
		thick_w,
		325.0,
		reach_dist,
		wave_damage
	)
	# Segunda réplica espejo idéntica a los 0.5s exactos en la misma dirección
	if is_serafin_shadow_x3:
		pending_mirror_volleys.append({
		"delay": MIRROR_WAVE_DELAY,
		"waves": [{
			"dir": f_dir,
			"pos": launch_pos,
			"len": len_w,
			"thick": thick_w,
			"spd": 325.0,
			"dist": reach_dist,
			"dmg": wave_damage
		}]
	})
	wave_cast_cooldown = (WAVE_CAST_COOLDOWN_CLONE if is_split_clone else WAVE_CAST_COOLDOWN_MAIN) / clampf(serafin_boost_mult, 1.0, 3.0)


## Proyecta la formación de olas hacia adelante y programa una segunda réplica espejo idéntica tras 0.5s
## (por ejemplo: 2 olas iniciales + 2 olas espejo a los 0.5s = 4 olas totales en la misma dirección).
func _fire_front_partial_waves(front_dir: Vector2, player: Node2D) -> void:
	if get_parent() == null or TULPA_WAVE_SCRIPT == null:
		return
	var f_dir: Vector2 = front_dir.normalized() if front_dir.length_squared() > 0.001 else Vector2.DOWN
	if player != null:
		var direct_to_p: Vector2 = player.global_position - global_position
		if direct_to_p.length_squared() > 0.01:
			f_dir = direct_to_p.normalized()
	var perp: Vector2 = Vector2(-f_dir.y, f_dir.x)

	var is_large: bool = false if is_serafin_shadow_x3 else _next_wave_size_is_large()
	var clone_mult: float = 0.72 if is_split_clone else 1.0
	var base_w: float = (LARGE_WAVE_WIDTH if is_large else SMALL_WAVE_WIDTH) * clone_mult
	var wave_thick: float = (FRONT_LARGE_WAVE_THICKNESS if is_large else FRONT_SMALL_WAVE_THICKNESS) * (0.85 if is_split_clone else 1.0)
	var wave_spd: float = 248.0 if is_large else 296.0
	var wave_count: int = 2 if is_serafin_shadow_x3 else (1 if is_large else 2)
	var launch_forward: float = minf(REY_GOLEM_LATERAL_ATTACK_DIST * 0.45, 78.0)
	var reach_dist: float = REY_GOLEM_FRONT_REACH_DIST + FRONT_WAVE_START_DIST * 0.35
	var dmg_val: float = wave_damage * (1.15 if is_large else 0.90)

	var mirror_specs: Array[Dictionary] = []
	for i in range(wave_count):
		var lateral_off: float = 0.0
		if wave_count == 2:
			lateral_off = (-base_w * 0.76) if i == 0 else (base_w * 0.76)
		var launch_pos: Vector2 = global_position + f_dir * launch_forward + perp * lateral_off
		_spawn_front_style_wave(
			f_dir,
			launch_pos,
			base_w,
			wave_thick,
			wave_spd,
			reach_dist,
			dmg_val
		)
		mirror_specs.append({
			"dir": f_dir,
			"pos": launch_pos,
			"len": base_w,
			"thick": wave_thick,
			"spd": wave_spd,
			"dist": reach_dist,
			"dmg": dmg_val
		})

	if is_serafin_shadow_x3:
		pending_mirror_volleys.append({
		"delay": MIRROR_WAVE_DELAY,
		"waves": mirror_specs
	})
	wave_cast_cooldown = (WAVE_CAST_COOLDOWN_CLONE if is_split_clone else WAVE_CAST_COOLDOWN_MAIN) / clampf(serafin_boost_mult, 1.0, 3.0)


## Crea charco con límite estratégico máximo de 6 charcos:
## Conserva siempre intacto el charco pre-hecho del centro; el resto de charcos se crean al lanzar olas.
func _spawn_tulpa_puddle(pos: Vector2, is_premade_center: bool = false, _from_wave: bool = true) -> int:
	if get_parent() == null:
		return -1
	_prune_puddles()

	# Si ya está exactamente sobre un charco existente (< 38 px), reutilizar su índice sin duplicar encima
	for i in range(shared_puddles.size()):
		var pd: Dictionary = shared_puddles[i] as Dictionary
		if (pd["pos"] as Vector2).distance_to(pos) < 38.0:
			if is_premade_center:
				pd["is_center"] = true
				pd["is_premade_center"] = true
			return i

	# Límite estricto de 6 charcos simultáneos: reciclaje estratégico conservando intacto el charco central pre-hecho
	if shared_puddles.size() >= (MAX_TULPA_PUDDLES_SHADOW if is_serafin_shadow_x3 else MAX_TULPA_PUDDLES):
		_recycle_most_redundant_puddle(pos)

	var puddle_vis: Node2D = Node2D.new()
	puddle_vis.name = "TulpaPuddle"
	puddle_vis.position = pos
	puddle_vis.z_index = 17 if elevation_level == 1 else -8

	# Forma orgánica irregular estilo mancha de slime (lóbulos asimétricos + brillo interior + gotas satélite)
	var shape_data: Dictionary = _build_organic_water_puddle_shape(PUDDLE_RADIUS)
	var outer_pts: PackedVector2Array = shape_data["outer"] as PackedVector2Array
	var inner_pts: PackedVector2Array = shape_data["inner"] as PackedVector2Array
	var rim_pts: PackedVector2Array = outer_pts.duplicate()
	if not outer_pts.is_empty():
		rim_pts.append(outer_pts[0])
	var satellites: Array = shape_data["satellites"] as Array

	puddle_vis.draw.connect(func() -> void:
		for sat_raw in satellites:
			var sat: Dictionary = sat_raw as Dictionary
			var s_pts: PackedVector2Array = sat["pts"] as PackedVector2Array
			if s_pts.size() >= 3:
				puddle_vis.draw_colored_polygon(s_pts, Color(0.06, 0.44, 0.90, 0.42))
		if outer_pts.size() >= 3:
			puddle_vis.draw_colored_polygon(outer_pts, Color(0.06, 0.42, 0.88, 0.48))
		if inner_pts.size() >= 3:
			puddle_vis.draw_colored_polygon(inner_pts, Color(0.20, 0.70, 1.0, 0.40))
		if rim_pts.size() >= 3:
			puddle_vis.draw_polyline(rim_pts, Color(0.46, 0.94, 1.0, 0.82), 2.1)
	)
	get_parent().add_child(puddle_vis)
	puddle_vis.queue_redraw()
	var mark_center: bool = is_premade_center or (pos.distance_to(arena_center) <= CENTER_PUDDLE_ZONE_RADIUS)
	var src_tag: String = "premade_center" if is_premade_center else "wave"
	shared_puddles.append({
		"pos": pos,
		"node": puddle_vis,
		"cooldown_until_ms": 0,
		"is_center": mark_center,
		"is_premade_center": is_premade_center,
		"source": src_tag
	})
	tulpa_puddle_created.emit(pos, shared_puddles.size())
	return shared_puddles.size() - 1


func _find_center_puddle_index() -> int:
	_prune_puddles()
	for i in range(shared_puddles.size()):
		var pd: Dictionary = shared_puddles[i] as Dictionary
		if bool(pd.get("is_premade_center", false)) or bool(pd.get("is_center", false)) or ((pd["pos"] as Vector2).distance_to(arena_center) <= CENTER_PUDDLE_ZONE_RADIUS):
			return i
	return -1


## Coloca una sola vez el charco pre-hecho en el centro del mapa (permanece intacto durante el combate).
func _spawn_center_puddle() -> int:
	return _spawn_tulpa_puddle(arena_center, true, false)


## Calcula la posición óptima del charco creado por una ola respecto al canal del riachuelo:
## Prioriza colocarlo a una distancia moderada hacia el interior desde el borde del río (96 px desde la orilla / 138 px desde el eje),
## evitando tanto dejarlo pegado al borde del riachuelo como alejarlo demasiado para que Acuarium pueda usarlo antes.
func _compute_wave_puddle_spawn_pos(raw_pos: Vector2) -> Vector2:
	var river_n: Node2D = _resolve_boss_river()
	if river_n == null or not river_n.has_method("project_world_point"):
		return raw_pos
	var proj: Dictionary = river_n.call("project_world_point", raw_pos) as Dictionary
	var river_pt: Vector2 = proj["point"] as Vector2
	var inward_dir: Vector2 = (arena_center - river_pt).normalized()
	if inward_dir.length_squared() < 0.001:
		return raw_pos

	var inward_dist: float = (raw_pos - river_pt).dot(inward_dir)
	var min_from_axis: float = RIVER_BANK_HALF_WIDTH + RIVER_PUDDLE_MIN_BANK_MARGIN       # 120.0 px
	var pref_from_axis: float = RIVER_BANK_HALF_WIDTH + RIVER_PUDDLE_PREFERRED_BANK_MARGIN # 138.0 px
	var max_capture_axis: float = RIVER_BANK_HALF_WIDTH + RIVER_PUDDLE_CAPTURE_BAND_MAX    # 272.0 px

	if inward_dist < min_from_axis:
		# Demasiado pegado al borde o sobre el río -> desplazar limpio al margen moderado hacia el interior
		return river_pt + inward_dir * pref_from_axis
	if inward_dist <= max_capture_axis:
		# En la franja cercana al canal -> sesgar suavemente hacia la distancia moderada ideal para usarlo antes
		var adjusted_inward: float = lerpf(inward_dist, pref_from_axis, 0.65)
		var lateral_offset: Vector2 = (raw_pos - river_pt) - inward_dir * inward_dist
		return river_pt + inward_dir * adjusted_inward + lateral_offset * 0.65
	return raw_pos


## Todos los demás charcos se generan exclusivamente al lanzar las olas de Acuarium (sin spawns espontáneos),
## ajustando su margen respecto al riachuelo cuando nacen cerca del canal.
func _maybe_spawn_wave_puddle() -> void:
	var target_pos: Vector2 = _compute_wave_puddle_spawn_pos(global_position)
	_spawn_tulpa_puddle(target_pos, false, true)


func _build_organic_water_puddle_shape(base_r: float) -> Dictionary:
	var segs: int = 28
	var rot: float = randf() * TAU
	var cos_r: float = cos(rot)
	var sin_r: float = sin(rot)
	var aspect_x: float = randf_range(0.92, 1.24)
	var aspect_y: float = randf_range(0.76, 1.04)
	var ph1: float = randf() * TAU
	var ph2: float = randf() * TAU
	var ph3: float = randf() * TAU
	var ph4: float = randf() * TAU
	var amp1: float = randf_range(0.14, 0.24)
	var amp2: float = randf_range(0.09, 0.18)
	var amp3: float = randf_range(0.06, 0.13)
	var amp4: float = randf_range(0.03, 0.08)

	var outer_pts: PackedVector2Array = PackedVector2Array()
	var inner_pts: PackedVector2Array = PackedVector2Array()
	for i in range(segs):
		var a: float = (TAU / float(segs)) * float(i)
		var radial: float = (
			1.0
			+ amp1 * sin(a * 2.0 + ph1)
			+ amp2 * cos(a * 3.0 + ph2)
			+ amp3 * sin(a * 4.0 + ph3)
			+ amp4 * cos(a * 5.0 + ph4)
		)
		var lx: float = cos(a) * base_r * aspect_x * radial
		var ly: float = sin(a) * base_r * aspect_y * radial
		var pt: Vector2 = Vector2(lx * cos_r - ly * sin_r, lx * sin_r + ly * cos_r)
		outer_pts.append(pt)
		inner_pts.append(pt * 0.62 + Vector2(-3.0, -2.0))

	var sats: Array = []
	var sat_count: int = randi_range(2, 4)
	for _s in range(sat_count):
		var s_ang: float = randf() * TAU
		var s_dist: float = base_r * randf_range(0.96, 1.22)
		var s_center: Vector2 = Vector2.from_angle(s_ang) * s_dist
		var s_rx: float = base_r * randf_range(0.14, 0.24)
		var s_ry: float = base_r * randf_range(0.10, 0.19)
		var s_rot: float = randf() * TAU
		var s_pts: PackedVector2Array = PackedVector2Array()
		for k in range(10):
			var ka: float = (TAU / 10.0) * float(k)
			var kw: float = 1.0 + 0.16 * sin(ka * 2.0 + s_rot)
			var sx: float = cos(ka) * s_rx * kw
			var sy: float = sin(ka) * s_ry * kw
			s_pts.append(s_center + Vector2(sx * cos(s_rot) - sy * sin(s_rot), sx * sin(s_rot) + sy * cos(s_rot)))
		sats.append({"pts": s_pts})

	return {"outer": outer_pts, "inner": inner_pts, "satellites": sats}


## Elige estratégicamente qué charco eliminar al alcanzar el límite de 6:
## Conserva SIEMPRE intacto el charco pre-hecho del centro y recicla el charco de ola más pegado/redundante.
func _recycle_most_redundant_puddle(new_pos: Vector2) -> void:
	if shared_puddles.is_empty():
		return
	var best_remove_idx: int = -1
	var lowest_strategic_score: float = INF

	for i in range(shared_puddles.size()):
		var pd_i: Dictionary = shared_puddles[i] as Dictionary
		if bool(pd_i.get("is_premade_center", false)):
			continue
		var pi: Vector2 = pd_i["pos"] as Vector2
		# 1. Distancia al charco más cercano (incluyendo el nuevo que está por crearse)
		var min_neighbor_d: float = pi.distance_to(new_pos)
		var sum_dist_others: float = min_neighbor_d
		for j in range(shared_puddles.size()):
			if i == j:
				continue
			var pj: Vector2 = (shared_puddles[j] as Dictionary)["pos"] as Vector2
			var d_ij: float = pi.distance_to(pj)
			if d_ij < min_neighbor_d:
				min_neighbor_d = d_ij
			sum_dist_others += d_ij

		# 2. Valor de polo opuesto / extremo lejano respecto al centro de la arena y al resto de charcos
		var avg_spread: float = sum_dist_others / float(shared_puddles.size())
		var dist_from_center: float = pi.distance_to(arena_center)
		var river_band_bonus: float = 0.0
		var river_n_rec: Node2D = _resolve_boss_river()
		if river_n_rec != null and river_n_rec.has_method("project_world_point"):
			var pr_rec: Dictionary = river_n_rec.call("project_world_point", pi) as Dictionary
			var d_axis: float = float(pr_rec.get("distance_to_river", 9999.0))
			if d_axis >= (RIVER_BANK_HALF_WIDTH + RIVER_PUDDLE_MIN_BANK_MARGIN - 8.0) and d_axis <= (RIVER_BANK_HALF_WIDTH + RIVER_PUDDLE_PREFERRED_BANK_MARGIN + 48.0):
				river_band_bonus = 55.0
		var strategic_score: float = (min_neighbor_d * 1.65) + (avg_spread * 0.45) + (dist_from_center * 0.30) + river_band_bonus
		if strategic_score < lowest_strategic_score:
			lowest_strategic_score = strategic_score
			best_remove_idx = i

	if best_remove_idx < 0:
		return

	var removed_dict: Dictionary = shared_puddles[best_remove_idx] as Dictionary
	var removed_pos: Vector2 = removed_dict["pos"] as Vector2
	var removed_node = removed_dict.get("node")
	if is_instance_valid(removed_node):
		(removed_node as Node).queue_free()
	shared_puddles.remove_at(best_remove_idx)
	tulpa_puddle_recycled.emit(removed_pos, new_pos)


func _prune_puddles() -> void:
	for i in range(shared_puddles.size() - 1, -1, -1):
		var pd: Dictionary = shared_puddles[i] as Dictionary
		if not is_instance_valid(pd.get("node")):
			shared_puddles.remove_at(i)


## Devuelve el índice del charco más cercano SOLO si Tulpa está dentro del margen permitido
## (radio del charco + 1 radio adicional al lado = PUDDLE_ENTER_MAX_DIST = 108 px). Si no, devuelve -1.
func _find_nearby_enterable_puddle_index() -> int:
	var best_idx: int = -1
	var best_d: float = PUDDLE_ENTER_MAX_DIST
	for i in range(shared_puddles.size()):
		var p_pos: Vector2 = (shared_puddles[i] as Dictionary)["pos"] as Vector2
		var d: float = global_position.distance_to(p_pos)
		if d <= best_d:
			best_d = d
			best_idx = i
	return best_idx


func _start_puddle_submerge(player: Node2D, entry_idx: int, preferred_exit_idx: int = -1, from_river_chain: bool = false) -> void:
	_prune_puddles()
	var min_req: int = 2 if from_river_chain else MIN_PUDDLES_FOR_STEALTH
	if shared_puddles.size() < min_req or entry_idx < 0 or entry_idx >= shared_puddles.size():
		_enter_state(State.RODEO)
		return
	var entry_dict: Dictionary = shared_puddles[entry_idx] as Dictionary
	var entry_pos: Vector2 = entry_dict["pos"] as Vector2
	# Revalidar proximidad estricta antes de entrar (<= 108 px)
	if global_position.distance_to(entry_pos) > PUDDLE_ENTER_MAX_DIST:
		_enter_state(State.RODEO)
		return

	var exit_idx: int = preferred_exit_idx
	if exit_idx < 0 or exit_idx >= shared_puddles.size() or exit_idx == entry_idx:
		# Buscar un charco distinto no repetido que cumpla intención táctica real
		var best_alt: int = -1
		var best_metric: float = -INF
		var want_flee: bool = (not from_river_chain) and (current_health < max_health * 0.45)
		for i in range(shared_puddles.size()):
			if i == entry_idx:
				continue
			if not from_river_chain and _is_puddle_on_cooldown(i):
				continue
			var p_pos: Vector2 = (shared_puddles[i] as Dictionary)["pos"] as Vector2
			var d_p: float = p_pos.distance_to(player.global_position) if player != null else 0.0
			var m: float = d_p if want_flee else -d_p
			if m > best_metric:
				best_metric = m
				best_alt = i
		if best_alt < 0:
			_enter_state(State.RODEO)
			return
		exit_idx = best_alt

	var exit_dict: Dictionary = shared_puddles[exit_idx] as Dictionary
	var now_ms: int = Time.get_ticks_msec()
	var per_puddle_cd_ms: int = PUDDLE_PER_NODE_COOLDOWN_MS_CLONE if is_split_clone else PUDDLE_PER_NODE_COOLDOWN_MS_MAIN
	entry_dict["cooldown_until_ms"] = now_ms + per_puddle_cd_ms
	exit_dict["cooldown_until_ms"] = now_ms + per_puddle_cd_ms
	var base_puddle_cd: float = (PUDDLE_GLOBAL_COOLDOWN_CLONE if is_split_clone else PUDDLE_GLOBAL_COOLDOWN_MAIN) if is_serafin_shadow_x3 else (2.1 if is_split_clone else 4.2)
	puddle_submerge_cooldown = base_puddle_cd / clampf(serafin_boost_mult, 1.0, 3.0)
	pending_post_puddle_attack = from_river_chain

	submerge_target_pos = exit_dict["pos"] as Vector2
	tulpa_submerged.emit(entry_pos, submerge_target_pos)
	_enter_state(State.PUDDLE_SUBMERGE)


func _process_puddle_submerge(delta: float) -> void:
	state_timer -= delta
	if state_timer <= 0.0:
		_enter_state(State.PUDDLE_EMERGE)


func _process_puddle_emerge(delta: float, player: Node2D) -> void:
	state_timer -= delta
	if state_timer <= 0.0:
		var style: int = pending_puddle_attack_style
		pending_puddle_attack_style = 0
		if pending_post_puddle_attack and player != null:
			pending_post_puddle_attack = false
			pending_reposition_after_attack = true
			var to_p: Vector2 = (player.global_position - global_position).normalized()
			if to_p.length_squared() > 0.001:
				facing_direction = to_p
				facing_dir = to_p
				attack_dir = to_p
			var dist_p: float = global_position.distance_to(player.global_position)
			if style == 3:
				# Vino del río (33.33%) directo al charco central -> lanza ola inmediata
				wave_cast_cooldown = 0.0
				_enter_state(State.FRONT_WAVE_CAST if randf() < 0.72 else State.BACK_WAVE_CAST)
				return
			elif style == 1:
				# Charco generado cerca de Rym -> ataque a corta distancia
				_enter_state(State.WATER_IMPULSE_TELEGRAPH if randf() < 0.68 else State.FRONT_WAVE_CAST)
				return
			elif style == 2:
				# Charco generado lejos de Rym -> ataque desde la distancia
				if wave_cast_cooldown <= 0.0:
					_enter_state(State.FRONT_WAVE_CAST if randf() < 0.65 else State.BACK_WAVE_CAST)
				else:
					_fire_pressurized_water_lance(player)
					action_cooldown = maxf(0.45, 0.85 / maxf(1.0, serafin_boost_mult))
					_enter_state(State.RODEO)
				return

			var pick_roll: float = randf()
			if dist_p <= 300.0 and (pick_roll < 0.45 or wave_cast_cooldown > 0.0):
				_enter_state(State.WATER_IMPULSE_TELEGRAPH)
			elif wave_cast_cooldown <= 0.0:
				if pick_roll < 0.74:
					_enter_state(State.FRONT_WAVE_CAST)
				else:
					_enter_state(State.BACK_WAVE_CAST)
			else:
				action_cooldown = maxf(action_cooldown, maxf(0.40, wave_cast_cooldown * 0.70))
				_enter_state(State.RODEO)
			return
		pending_post_puddle_attack = false
		action_cooldown = maxf(0.24, 0.55 / maxf(1.0, serafin_boost_mult))
		_enter_state(State.RODEO)


## Secuencia prioritaria al salir del río: entrar en el charco de salida y teletransportarse hacia un charco
## de emboscada cercano al jugador (priorizando el charco central o el más ventajoso para atacar).
func _start_river_to_puddle_ambush(player: Node2D, entry_idx: int) -> bool:
	_prune_puddles()
	if entry_idx < 0 or entry_idx >= shared_puddles.size() or shared_puddles.size() < 2:
		return false
	var best_exit: int = -1
	var best_score: float = -INF
	var p_pos: Vector2 = player.global_position if player != null else arena_center
	for i in range(shared_puddles.size()):
		if i == entry_idx:
			continue
		var pd: Dictionary = shared_puddles[i] as Dictionary
		var pos_i: Vector2 = pd["pos"] as Vector2
		var d_to_p: float = pos_i.distance_to(p_pos)
		var is_c: bool = bool(pd.get("is_center", false)) or (pos_i.distance_to(arena_center) <= CENTER_PUDDLE_ZONE_RADIUS)
		var cd_penalty: float = 160.0 if _is_puddle_on_cooldown(i) else 0.0
		# Puntaje alto: cerca del jugador y/o charco central para emboscar y atacar de inmediato
		var sc: float = -d_to_p + (120.0 if is_c else 0.0) - cd_penalty
		if sc > best_score:
			best_score = sc
			best_exit = i
	if best_exit < 0:
		return false
	_start_puddle_submerge(player, entry_idx, best_exit, true)
	return true


func _finish_attack_and_reposition(player: Node2D, base_cd: float) -> void:
	action_cooldown = base_cd
	var has_river: bool = (_resolve_boss_river() != null)
	if pending_reposition_after_attack or (has_river and randf() < 0.68):
		pending_reposition_after_attack = false
		_enter_reposition_move(player, false)
	else:
		_enter_state(State.RODEO)


func _enter_reposition_move(player: Node2D, force_center: bool = false) -> void:
	var missing_center: bool = (_find_center_puddle_index() == -1)
	if force_center or missing_center or randf() < 0.54:
		var jitter: Vector2 = Vector2.from_angle(randf() * TAU) * randf_range(16.0, 74.0)
		reposition_target = arena_center + jitter
		reposition_heading_to_center = true
	else:
		reposition_target = _pick_reposition_target(player)
		reposition_heading_to_center = (reposition_target.distance_to(arena_center) <= CENTER_PUDDLE_ZONE_RADIUS)
	_enter_state(State.REPOSITION_MOVE)


func _pick_reposition_target(player: Node2D) -> Vector2:
	var away_dir: Vector2 = Vector2.RIGHT
	if player != null:
		var v_away: Vector2 = arena_center - player.global_position
		if v_away.length_squared() > 25.0:
			away_dir = v_away.normalized()
		else:
			away_dir = Vector2.from_angle(randf() * TAU)
	else:
		away_dir = Vector2.from_angle(randf() * TAU)

	# En mitades de Fase 2, sesga hacia su lado asignado para mantener a ambas mitades en flancos distintos
	if is_split_clone and not is_zero_approx(split_side_sign):
		var side_vec: Vector2 = Vector2(split_side_sign, randf_range(-0.55, 0.55)).normalized()
		away_dir = (away_dir * 0.45 + side_vec * 0.55).normalized()
	else:
		away_dir = away_dir.rotated(randf_range(-0.85, 0.85))

	var target_dist: float = randf_range(260.0, 440.0)
	return arena_center + away_dir * target_dist


func _process_reposition_move(delta: float, player: Node2D) -> void:
	state_timer -= delta
	var to_t: Vector2 = reposition_target - global_position
	var d_t: float = to_t.length()

	if d_t <= 44.0 or state_timer <= 0.0:
		velocity = velocity.move_toward(Vector2.ZERO, 800.0 * delta)
		reposition_heading_to_center = false
		if player != null:
			var to_p: Vector2 = (player.global_position - global_position).normalized()
			if to_p.length_squared() > 0.001:
				facing_direction = to_p
				facing_dir = to_p
		# Conserva cualquier cooldown mayor activo (como 2.5s por fallo o cadencia entre olas) sin recortarlo
		action_cooldown = maxf(action_cooldown, maxf(0.40, 0.65 / maxf(1.0, serafin_boost_mult)))
		_enter_state(State.RODEO)
		return

	var desired_d: Vector2 = to_t / maxf(0.001, d_t)
	var steer_r: Vector2 = _steer_around_obstacles(desired_d, 68.0, delta)
	var move_spd: float = glide_speed * (REPOSITION_MOVE_SPEED_MULT * (1.12 if is_split_clone else 1.0))
	velocity = velocity.move_toward(steer_r * move_spd, 840.0 * delta)
	facing_direction = steer_r
	facing_dir = steer_r


func _start_river_approach_or_enter(player: Node2D) -> bool:
	var river_n: Node2D = _resolve_boss_river()
	if river_n == null or not river_n.has_method("project_world_point"):
		return false
	var proj: Dictionary = river_n.call("project_world_point", global_position) as Dictionary
	var entry_pt: Vector2 = proj["point"] as Vector2
	var entry_arc: float = float(proj["dist"])
	var dist_to_r: float = float(proj["distance_to_river"])
	if dist_to_r > 790.0:
		return false

	river_entry_pos = entry_pt
	river_arc_dist = entry_arc
	# En mitades de Fase 2, conservar sentidos opuestos en el río; en Fase 1 variar tácticamente
	if is_split_clone and not is_zero_approx(split_side_sign):
		river_dir_sign = split_side_sign if randf() < 0.85 else -split_side_sign
	elif player != null and river_n.has_method("sample_tangent_at_distance"):
		var tang: Vector2 = river_n.call("sample_tangent_at_distance", entry_arc) as Vector2
		var to_p: Vector2 = (player.global_position - entry_pt).normalized()
		river_dir_sign = 1.0 if (tang.dot(to_p) >= 0.0) else -1.0
		if randf() < 0.35:
			river_dir_sign = -river_dir_sign
	else:
		river_dir_sign = 1.0 if randf() < 0.5 else -1.0

	if dist_to_r <= 82.0:
		global_position = entry_pt
		_enter_state(State.RIVER_ENTER)
	else:
		_enter_state(State.RIVER_APPROACH)
	return true


func _process_river_approach(delta: float, player: Node2D) -> void:
	var river_n: Node2D = _resolve_boss_river()
	if river_n == null or not river_n.has_method("project_world_point"):
		_enter_state(State.RODEO)
		return
	river_approach_timer -= delta
	var proj: Dictionary = river_n.call("project_world_point", global_position) as Dictionary
	river_entry_pos = proj["point"] as Vector2
	river_arc_dist = float(proj["dist"])
	var dist_to_r: float = float(proj["distance_to_river"])

	if dist_to_r <= 58.0:
		global_position = river_entry_pos
		_enter_state(State.RIVER_ENTER)
		return

	if river_approach_timer <= 0.0:
		river_swim_cooldown = 2.0
		_enter_state(State.RODEO)
		return

	var to_bank: Vector2 = (river_entry_pos - global_position).normalized()
	var steer_b: Vector2 = _steer_around_obstacles(to_bank, 64.0, delta)
	velocity = velocity.move_toward(steer_b * (glide_speed * 2.15), 980.0 * delta)
	facing_direction = steer_b
	facing_dir = steer_b
	var _unused_p: Node2D = player


func _process_river_enter(delta: float) -> void:
	state_timer -= delta
	global_position = global_position.lerp(river_entry_pos, clampf(delta * 14.0, 0.0, 1.0))
	if state_timer <= 0.0:
		global_position = river_entry_pos
		_enter_state(State.RIVER_SWIM)


func _process_river_swim(delta: float, player: Node2D) -> void:
	var river_n: Node2D = _resolve_boss_river()
	if river_n == null or not river_n.has_method("sample_point_at_distance"):
		_set_submerged(false)
		_enter_state(State.RODEO)
		return

	river_swim_elapsed += delta
	var base_spd: float = RIVER_SWIM_SPEED_CLONE if is_split_clone else RIVER_SWIM_SPEED_MAIN
	var speed_boost: float = clampf(1.0 + (serafin_boost_mult - 1.0) * 0.18, 1.0, 1.36)
	var swim_spd: float = base_spd * speed_boost
	river_arc_dist += river_dir_sign * swim_spd * delta

	var next_pos: Vector2 = river_n.call("sample_point_at_distance", river_arc_dist) as Vector2
	var tang: Vector2 = river_n.call("sample_tangent_at_distance", river_arc_dist) as Vector2
	river_move_dir = (tang * river_dir_sign).normalized()
	if river_move_dir.length_squared() < 0.001:
		river_move_dir = Vector2.RIGHT
	global_position = next_pos
	facing_direction = river_move_dir
	facing_dir = river_move_dir

	# Capacidad de emerger a voluntad tras el recorrido mínimo cuando logra buen ángulo/distancia o cumple el tiempo
	var should_emerge: bool = false
	if river_swim_elapsed >= river_max_swim_time:
		should_emerge = true
	elif river_swim_elapsed >= river_min_swim_time:
		if player == null:
			should_emerge = true
		else:
			var dist_p: float = global_position.distance_to(player.global_position)
			var p_face_v = player.get("facing_dir")
			var p_face: Vector2 = (p_face_v as Vector2).normalized() if (p_face_v is Vector2 and (p_face_v as Vector2).length_squared() > 0.01) else Vector2.DOWN
			var from_p: Vector2 = (global_position - player.global_position).normalized()
			var flanking_good: bool = (from_p.dot(p_face) <= 0.15) # A un costado o a la espalda de Rym
			var near_usable_puddle: bool = false
			for pd_raw in shared_puddles:
				var pd_r: Dictionary = pd_raw as Dictionary
				if not bool(pd_r.get("is_premade_center", false)):
					if (pd_r["pos"] as Vector2).distance_to(global_position) <= (RIVER_EMERGE_INWARD_OFFSET + PUDDLE_ENTER_MAX_DIST):
						near_usable_puddle = true
						break
			if near_usable_puddle and shared_puddles.size() >= 2:
				should_emerge = true
			elif dist_p >= 175.0 and dist_p <= 440.0 and flanking_good:
				should_emerge = true
			elif dist_p <= 300.0 and river_swim_elapsed >= (river_min_swim_time + 0.55):
				should_emerge = true

	if should_emerge:
		var inward: Vector2 = (arena_center - global_position).normalized()
		if inward.length_squared() < 0.001:
			inward = Vector2.DOWN
		river_emerge_pos = global_position + inward * RIVER_EMERGE_INWARD_OFFSET
		_enter_state(State.RIVER_EMERGE)


func _process_river_emerge(delta: float, player: Node2D) -> void:
	state_timer -= delta
	global_position = global_position.lerp(river_emerge_pos, clampf(delta * 10.0, 0.0, 1.0))
	if state_timer <= 0.0:
		global_position = river_emerge_pos
		_set_submerged(false)
		river_swim_cooldown = (RIVER_COOLDOWN_CLONE if is_split_clone else RIVER_COOLDOWN_MAIN) / clampf(serafin_boost_mult, 1.0, 3.0)
		tulpa_river_emerged.emit(global_position)

		if player != null:
			var to_p: Vector2 = (player.global_position - global_position).normalized()
			if to_p.length_squared() > 0.001:
				facing_direction = to_p
				facing_dir = to_p
				attack_dir = to_p

			# 33.33% (1/3) de probabilidad al salir del río: generar charco para ir al centro de la arena y lanzar una ola
			if is_serafin_shadow_x3 and randf() < RIVER_TO_CENTER_PUDDLE_CHANCE:
				var center_idx: int = _find_center_puddle_index()
				if center_idx < 0:
					center_idx = _spawn_center_puddle()
				var river_feet_idx: int = _find_nearby_enterable_puddle_index()
				if river_feet_idx < 0:
					river_feet_idx = _spawn_puddle_at_feet()
				if center_idx >= 0 and river_feet_idx >= 0 and center_idx != river_feet_idx:
					pending_puddle_attack_style = 3
					_show_feedback("¡RÍO -> CHARCO AL CENTRO -> OLA!", Color(0.36, 0.96, 1.0))
					_start_puddle_submerge(player, river_feet_idx, center_idx, true)
					return

			var nearby_puddle_idx: int = _find_nearby_enterable_puddle_index()
			var d_p: float = global_position.distance_to(player.global_position)

			if d_p <= 360.0 and wave_cast_cooldown <= 0.0 and randf() < RIVER_DIRECT_ATTACK_CHANCE:
				pending_reposition_after_attack = true
				_enter_state(State.FRONT_WAVE_CAST)
				return

			if nearby_puddle_idx >= 0 and _start_river_to_puddle_ambush(player, nearby_puddle_idx):
				return

		_enter_reposition_move(player, false)


func is_weak_point_hit_by_area(_attack_area: Area2D) -> bool:
	return true


func apply_repulsion(source_pos: Vector2, force_mult: float = 1.5) -> void:
	if is_submerged_hidden:
		return
	var push_dir: Vector2 = (global_position - source_pos).normalized()
	if push_dir.length_squared() > 0.001:
		knockback_velocity = push_dir * (95.0 * force_mult)


func apply_black_flash_push(push_dir: Vector2, force: float = 240.0) -> void:
	if is_submerged_hidden:
		return
	if push_dir.length_squared() > 0.001:
		knockback_velocity = push_dir.normalized() * force


func apply_true_percent_damage(hp_percent: float, source_pos: Vector2 = Vector2.ZERO) -> void:
	take_damage(max_health * hp_percent, source_pos, true, 1.0)


func take_damage(amount: float, source_pos: Vector2 = Vector2.ZERO, _hit_weak_point: bool = false, knockback_mult: float = 1.0) -> void:
	if current_health <= 0.0 or is_submerged_hidden:
		return
	var dmg: float = maxf(0.0, amount)
	current_health = maxf(0.0, current_health - dmg)
	hit_flash_timer = 0.12

	if source_pos != Vector2.ZERO and knockback_mult > 0.01:
		var push_dir: Vector2 = (global_position - source_pos).normalized()
		if push_dir.length_squared() > 0.01:
			knockback_velocity = push_dir * (55.0 * knockback_mult)

	# Fase 2: al bajar de o igualar el 50% de vida (350 HP en base 700 HP), se divide en 2 versiones pequeñas
	var split_threshold: float = max_health * PHASE2_SPLIT_HP_RATIO
	if not is_split_clone and not has_split_phase2 and current_health > 0.001 and current_health <= split_threshold:
		_trigger_phase2_split()
		return

	if current_health <= 0.001:
		_handle_death()


func _trigger_phase2_split() -> void:
	has_split_phase2 = true
	if get_parent() == null:
		return
	var packed: PackedScene = load(TULPA_SCENE_PATH) as PackedScene
	if packed == null:
		return

	var clone_hp: float = maxf(175.0 * serafin_boost_mult, round(current_health * 0.60))
	# Eje de separación lateral perpendicular hacia el jugador (o eje izquierda/derecha) para que cada mitad
	# aparezca y se dirija siempre hacia lados distintos de la arena.
	var split_axis: Vector2 = Vector2.RIGHT
	var player_ref: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if player_ref != null and is_instance_valid(player_ref):
		var to_p_s: Vector2 = player_ref.global_position - global_position
		if to_p_s.length_squared() > 16.0:
			var n_p: Vector2 = to_p_s.normalized()
			split_axis = Vector2(-n_p.y, n_p.x)
	split_axis = split_axis.rotated(randf_range(-0.32, 0.32)).normalized()
	var split_perp: Vector2 = Vector2(-split_axis.y, split_axis.x)

	var clones: Array = []
	for idx in range(2):
		var clone: CharacterBody2D = packed.instantiate() as CharacterBody2D
		if clone == null:
			continue
		var s_sign: float = -1.0 if idx == 0 else 1.0
		# Cada mitad aparece separada hacia su lado opuesto y recibe objetivo en el flanco contrario de la arena
		var spawn_offset: Vector2 = split_axis * (s_sign * 92.0) + split_perp * (s_sign * randf_range(12.0, 32.0))
		var target_offset: Vector2 = split_axis * (s_sign * 345.0) + split_perp * (s_sign * randf_range(-115.0, 115.0))
		if target_offset.length() > 500.0:
			target_offset = target_offset.normalized() * 500.0
		var side_target: Vector2 = arena_center + target_offset

		var spawn_pos: Vector2 = position + spawn_offset
		var from_center_s: Vector2 = spawn_pos - arena_center
		if from_center_s.length() > 640.0:
			spawn_pos = arena_center + from_center_s.normalized() * 640.0
		clone.position = spawn_pos
		clone.call("configure_split_clone", arena_center, shared_puddles, serafin_boost_mult, clone_hp, s_sign, side_target)
		if is_serafin_shadow_x3:
			clone.set("is_serafin_shadow_x3", true)
		if is_serafin_shadow:
			clone.set("is_serafin_shadow", true)
			clone.set("drops_floor_key_on_death", false)
			clone.add_to_group("serafin_shadows")
		var r_ref: Node2D = _resolve_boss_river()
		if r_ref != null and clone.has_method("set_boss_river"):
			clone.call("set_boss_river", r_ref)
		clone.collision_layer = collision_layer
		clone.collision_mask = collision_mask
		clone.z_index = z_index
		get_parent().call_deferred("add_child", clone)
		clones.append(clone)

	pending_mirror_volleys.clear()
	tulpa_phase2_split.emit(clones)
	current_health = 0.0
	queue_free()


func _handle_death() -> void:
	current_health = 0.0
	pending_mirror_volleys.clear()
	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if player != null and player.has_method("gain_mananita"):
		player.call("gain_mananita", 15.0 if is_serafin_shadow else 10.0)

	var other_tulpa_alive: bool = false
	for node in get_tree().get_nodes_in_group("tulpa_boss"):
		if node != self and is_instance_valid(node) and not node.is_queued_for_deletion():
			if float(node.get("current_health")) > 0.0:
				other_tulpa_alive = true
				break

	if not other_tulpa_alive:
		for p_raw in shared_puddles:
			var pn = (p_raw as Dictionary).get("node")
			if is_instance_valid(pn):
				(pn as Node).queue_free()
		shared_puddles.clear()
		if drops_floor_key_on_death and LLAVE_SCENE != null and get_parent() != null:
			var key_inst: LlaveSala_JefeP2 = LLAVE_SCENE.instantiate() as LlaveSala_JefeP2
			if key_inst:
				var drop_pos: Vector2 = arena_center if arena_center != Vector2.ZERO else global_position
				if player != null and is_instance_valid(player) and drop_pos.distance_to(player.global_position) < 135.0:
					var away: Vector2 = (drop_pos - player.global_position).normalized()
					if away.length_squared() < 0.01:
						away = Vector2.UP
					drop_pos = player.global_position + away * 155.0
				key_inst.global_position = drop_pos
				key_inst.pickup_delay = 0.5
				get_parent().call_deferred("add_child", key_inst)

	boss_defeated.emit(self)
	queue_free()


func _update_visuals() -> void:
	if body_visual == null:
		return
	if hit_flash_timer > 0.0:
		body_visual.modulate = Color(1.9, 1.95, 2.0, 1.0)
	elif current_state == State.PARALIZADO:
		var blink: float = 0.5 + 0.5 * sin(anim_time * 16.0)
		body_visual.modulate = Color(0.55, 0.95, 1.35, 0.78 + 0.22 * blink)
	else:
		body_visual.modulate = Color.WHITE


func _draw() -> void:
	if is_river_swimming and is_submerged_hidden:
		_draw_river_peek_animation()
		return
	if is_submerged_hidden:
		draw_arc(Vector2.ZERO, 28.0 + sin(anim_time * 8.0) * 4.0, 0.0, TAU, 24, Color(0.32, 0.90, 1.0, 0.55), 2.5)
		return

	var bob: float = sin(anim_time * 3.8) * 3.0
	var c_aura_fill: Color = Color(0.02, 0.72, 1.0, 0.24) if is_serafin_shadow else Color(0.06, 0.52, 0.98, 0.14)
	var c_aura_ring: Color = Color(0.18, 0.96, 1.0, 0.92) if is_serafin_shadow else Color(0.32, 0.88, 1.0, 0.62)
	var c_lower: Color = Color(0.02, 0.54, 0.98, 0.96) if is_serafin_shadow else Color(0.06, 0.44, 0.90, 0.88)
	var c_torso: Color = Color(0.06, 0.78, 1.0, 0.98) if is_serafin_shadow else Color(0.10, 0.58, 1.0, 0.92)
	var c_rim: Color = Color(0.76, 1.0, 1.0, 1.0) if is_serafin_shadow else Color(0.62, 0.96, 1.0, 0.90)
	var c_head: Color = Color(0.16, 0.90, 1.0, 0.99) if is_serafin_shadow else Color(0.18, 0.72, 1.0, 0.95)
	draw_circle(Vector2(0.0, -34.0 + bob), 54.0 if is_serafin_shadow else 50.0, c_aura_fill)
	draw_arc(Vector2(0.0, -34.0 + bob), 44.0 + sin(anim_time * 4.0) * 3.0, 0.0, TAU, 36, c_aura_ring, 2.8 if is_serafin_shadow else 2.2)

	var lower_body: PackedVector2Array = PackedVector2Array([
		Vector2(-24.0, 2.0), Vector2(24.0, 2.0),
		Vector2(18.0, -30.0 + bob), Vector2(-18.0, -30.0 + bob)
	])
	draw_colored_polygon(lower_body, c_lower)

	var torso: PackedVector2Array = PackedVector2Array([
		Vector2(-28.0, -28.0 + bob), Vector2(28.0, -28.0 + bob),
		Vector2(34.0, -64.0 + bob), Vector2(14.0, -82.0 + bob),
		Vector2(-14.0, -82.0 + bob), Vector2(-34.0, -64.0 + bob)
	])
	draw_colored_polygon(torso, c_torso)
	draw_polyline(torso + PackedVector2Array([torso[0]]), c_rim, 2.2)

	var head: PackedVector2Array = PackedVector2Array([
		Vector2(-12.0, -82.0 + bob), Vector2(12.0, -82.0 + bob),
		Vector2(8.0, -104.0 + bob), Vector2(0.0, -114.0 + bob), Vector2(-8.0, -104.0 + bob)
	])
	draw_colored_polygon(head, c_head)
	draw_circle(Vector2(-5.0, -90.0 + bob), 3.2, Color(0.92, 1.0, 1.0, 1.0))
	draw_circle(Vector2(5.0, -90.0 + bob), 3.2, Color(0.92, 1.0, 1.0, 1.0))
	draw_circle(Vector2(0.0, -54.0 + bob), 13.0 if is_serafin_shadow else 12.0, Color(0.74, 1.0, 1.0, 0.98) if is_serafin_shadow else Color(0.56, 0.96, 1.0, 0.92))

	if current_state == State.WATER_IMPULSE_TELEGRAPH:
		draw_line(Vector2.ZERO, attack_dir * 230.0, Color(0.32, 0.92, 1.0, 0.88), 5.0)
	elif current_state == State.POST_SLIDE_WAIT:
		var w_prog: float = clampf(1.0 - (state_timer / POST_SLIDE_WAVE_DELAY), 0.0, 1.0)
		draw_arc(Vector2.ZERO, 44.0 + 30.0 * w_prog, 0.0, TAU, 32, Color(0.36, 0.94, 1.0, 0.90), 3.0)
		draw_line(Vector2.ZERO, attack_dir * 190.0, Color(0.45, 0.96, 1.0, 0.78), 4.0)
	elif current_state == State.BACK_WAVE_CAST:
		draw_line(Vector2.ZERO, attack_dir * 240.0, Color(0.24, 0.78, 1.0, 0.85), 6.0)
	elif current_state == State.FRONT_WAVE_CAST:
		draw_line(Vector2.ZERO, attack_dir * 220.0, Color(0.40, 0.96, 1.0, 0.85), 4.5)
	elif current_state == State.PARALIZADO:
		draw_arc(Vector2(0.0, -40.0), 54.0, 0.0, TAU, 32, Color(0.45, 0.98, 1.0, 0.95), 3.5)

	var bar_w: float = 136.0 if not is_split_clone else 96.0
	var bar_h: float = 8.0
	var bar_pos: Vector2 = Vector2(-bar_w * 0.5, -128.0)
	var ratio: float = clampf(current_health / maxf(1.0, max_health), 0.0, 1.0)
	draw_rect(Rect2(bar_pos - Vector2(2.0, 2.0), Vector2(bar_w + 4.0, bar_h + 4.0)), Color(0.04, 0.08, 0.14, 0.95))
	draw_rect(Rect2(bar_pos, Vector2(bar_w * ratio, bar_h)), Color(0.20, 0.82, 1.0, 1.0))

	var font: Font = ThemeDB.fallback_font
	if font:
		var title_tag: String = "TULPA HIDROMORFA (CLON F2)" if is_split_clone else "TULPA HIDROMORFA (JEFE P2)"
		if is_serafin_shadow:
			title_tag = "TULPA SHADOW (CLON F2) [PLASMA AZUL ×3]" if is_split_clone else "TULPA HIDROMORFA SHADOW [PLASMA AZUL ×3]"
		elif serafin_boost_mult > 1.01:
			title_tag += " [×%d]" % int(round(serafin_boost_mult))
		var full_lbl: String = "%s // %d/%d HP" % [title_tag, int(ceil(current_health)), int(round(max_health))]
		draw_string(font, Vector2(-150.0, -134.0), full_lbl, HORIZONTAL_ALIGNMENT_CENTER, 300.0, 11, Color(0.70, 0.96, 1.0, 0.98))
		if feedback_timer > 0.0 and not feedback_text.is_empty():
			draw_string(font, Vector2(-120.0, -150.0), feedback_text, HORIZONTAL_ALIGNMENT_CENTER, 240.0, 11, feedback_color)


## Mini animación de Tulpa recorriendo el río:
## Muestra solo un pequeño punto / la parte superior de su cabeza asomando sobre el agua
## con estela de avance, ondas circulares y animación de entrada/emersión.
func _draw_river_peek_animation() -> void:
	var move_d: Vector2 = river_move_dir.normalized() if river_move_dir.length_squared() > 0.001 else Vector2.RIGHT
	var perp_d: Vector2 = Vector2(-move_d.y, move_d.x)

	if current_state == State.RIVER_ENTER:
		var prog: float = clampf(1.0 - (state_timer / RIVER_ENTER_DURATION), 0.0, 1.0)
		var ring_r: float = lerpf(18.0, 44.0, prog)
		draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 28, Color(0.54, 0.95, 1.0, (1.0 - prog) * 0.85), 3.0)
		draw_circle(Vector2.ZERO, lerpf(16.0, 8.0, prog), Color(0.18, 0.74, 1.0, 0.85))
		return

	if current_state == State.RIVER_EMERGE:
		var prog_e: float = clampf(1.0 - (state_timer / RIVER_EMERGE_DURATION), 0.0, 1.0)
		var burst_r: float = lerpf(14.0, 52.0, prog_e)
		draw_arc(Vector2.ZERO, burst_r, 0.0, TAU, 28, Color(0.68, 0.98, 1.0, (1.0 - prog_e * 0.7) * 0.95), 3.4)
		var col_h: float = lerpf(16.0, 74.0, prog_e)
		var emerge_poly: PackedVector2Array = PackedVector2Array([
			Vector2(-20.0, 4.0), Vector2(20.0, 4.0),
			Vector2(13.0, -col_h), Vector2(0.0, -col_h - 14.0), Vector2(-13.0, -col_h)
		])
		draw_colored_polygon(emerge_poly, Color(0.24, 0.80, 1.0, 0.88))
		return

	# Estado RIVER_SWIM: estela en V + ondas sobre el agua + puntito/cabecita asomando
	var bob: float = sin(anim_time * 13.0) * 2.2
	var wake_back: Vector2 = -move_d
	var wake_l: Vector2 = wake_back * 26.0 + perp_d * (14.0 + sin(anim_time * 16.0) * 2.5)
	var wake_r: Vector2 = wake_back * 26.0 - perp_d * (14.0 + cos(anim_time * 16.0) * 2.5)
	draw_line(Vector2.ZERO, wake_l, Color(0.68, 0.96, 1.0, 0.64), 2.4)
	draw_line(Vector2.ZERO, wake_r, Color(0.68, 0.96, 1.0, 0.64), 2.4)
	draw_circle(wake_back * 18.0, 4.5, Color(0.76, 0.98, 1.0, 0.42))
	draw_circle(wake_back * 30.0, 3.0, Color(0.76, 0.98, 1.0, 0.28))

	# Halo y onda circular en la superficie del agua
	var pulse: float = 16.0 + sin(anim_time * 11.0) * 3.0
	draw_circle(Vector2.ZERO, 17.5, Color(0.14, 0.68, 1.0, 0.28))
	draw_arc(Vector2.ZERO, pulse, 0.0, TAU, 24, Color(0.64, 0.96, 1.0, 0.78), 2.0)

	# Parte superior de la cabecita / puntito brillante de Tulpa asomando sobre el agua
	var head_tip: PackedVector2Array = PackedVector2Array([
		Vector2(-10.5, 2.0 + bob * 0.5),
		Vector2(10.5, 2.0 + bob * 0.5),
		Vector2(7.5, -8.5 + bob),
		Vector2(0.0, -16.0 + bob),
		Vector2(-7.5, -8.5 + bob)
	])
	draw_colored_polygon(head_tip, Color(0.22, 0.78, 1.0, 0.96))
	draw_polyline(head_tip + PackedVector2Array([head_tip[0]]), Color(0.78, 0.99, 1.0, 0.95), 1.6)

	# Dos ojitos luminosos pequeños asomando justo sobre la línea del agua orientados al avance
	var eye_shift: Vector2 = move_d * 2.4
	draw_circle(Vector2(-3.6, -4.2 + bob) + eye_shift, 2.0, Color(0.92, 1.0, 1.0, 1.0))
	draw_circle(Vector2(3.6, -4.2 + bob) + eye_shift, 2.0, Color(0.92, 1.0, 1.0, 1.0))

	# Collar de agua espumosa en la línea de flotación
	draw_line(Vector2(-13.5, 3.0), Vector2(13.5, 3.0), Color(0.82, 0.99, 1.0, 0.82), 2.2)

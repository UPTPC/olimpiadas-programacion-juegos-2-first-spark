extends CharacterBody2D
class_name SlimeLiquido_MobsP2

## Slime del Piso 2 (Estado Líquido) — 3 Variantes + División en Mini-Slimes + Charco de 8.0 s
## - MANA_DRAIN (Slime #1): Morado/índigo; al morir suelta 2 mini-slimes y un charco de drenaje de maná y dash (8.0s).
## - ACID_POISON (Slime #2): Verde ácido; al morir suelta 2 mini-slimes y un charco ácido pequeño de veneno (8.0s).
## - VISCOUS_SLOW (Slime #3): Azul claro viscoso; al morir suelta 2 mini-slimes y un charco amplio de ralentización (8.0s).

signal slime_defeated(slime: SlimeLiquido_MobsP2)
signal mini_slimes_spawned(minis: Array)
signal medium_slimes_spawned(mediums: Array)
signal slime_fused(new_big_slime: SlimeLiquido_MobsP2)
signal big_slimes_fused(new_big_slime: SlimeLiquido_MobsP2, involved_types: Array)
signal minis_quad_fused(new_mediums: Array)
signal rey_slime_ritual_triggered(epicenter: Vector2, triple_slime: SlimeLiquido_MobsP2, giga_slime: SlimeLiquido_MobsP2)

enum SlimeVariant {
	MANA_DRAIN = 0,
	ACID_POISON = 1,
	VISCOUS_SLOW = 2
}

enum State {
	ESPERA,
	PATRULLA,
	ACECHO,
	HUIDA,
	BUSCAR_FUSION,
	SALTO,
	RECUPERACION
}

const SLIME_SCENE_PATH: String = "res://mobs_piso_2/slime_liquido.tscn"
const SLIME_PUDDLE_SCRIPT: GDScript = preload("res://mobs_piso_2/slime_puddle.gd")
const ORBE_SCENE: PackedScene = preload("res://mobs_piso_2/orbe_curacion.tscn")
const PUDDLE_LIFETIME_SECONDS: float = 8.0
const KNOCKBACK_FORCE: float = 110.0
const MINI_SPAWN_INVULN_DURATION: float = 0.50
const MINI_FUSION_SURVIVE_TIME: float = 5.0
const MINI_FUSION_TRIGGER_DIST: float = 48.0
const QUAD_MINI_FUSION_RADIUS: float = 74.0 # Radio para fusión de 4 mini-slimes -> 2 slimes medianos
const FUSION_PROXIMITY_RADIUS: float = 145.0 # Radio corto de proximidad (nunca de punta a punta de la sala)
const MAX_FUSION_MATERIALS: int = 3
const MINI_FLEE_RADIUS: float = 195.0
const MEDIUM_VARIANT_3_CHANCE: float = 0.25 # Probabilidad de variante mediana que suelta 3 mini-slimes al morir
const GIGA_SLIME_HP: float = 200.0
const GIGA_SLIME_DAMAGE: float = 10.0
const GIGA_SLIME_SPEED_MULT: float = 0.85   # 15% más lento que los slimes medianos normales
const GIGA_SLIME_SCALE: float = 1.75
const GIGA_SLIME_PUDDLE_MULT: float = 1.40  # Charco excesivamente grande: 1.4x (+40%) del mediano
const SECRET_REY_SEEK_RADIUS: float = 280.0
const SECRET_REY_FUSION_DIST: float = 96.0
const REY_SLIME_SCENE_PATH: String = "res://jefe_piso_2/rey_slime.tscn"

@export var entity_rank: String = "Normal"
@export var variant: SlimeVariant = SlimeVariant.MANA_DRAIN
@export var is_mini_slime: bool = false
@export var is_giga_slime: bool = false
@export var in_rey_slime_arena: bool = false
@export var elevation_level: int = 0
@export var max_health: float = 64.0
@export var attack_damage: float = 3.0
@export var move_speed: float = 44.0
@export var hop_speed: float = 167.0
@export var big_hop_distance: float = 87.0
@export var big_hop_duration: float = 0.52
@export var big_hop_rest_time: float = 1.45
@export var mini_hop_distance_ratio: float = 0.5
@export var mini_hop_duration: float = 0.28
@export var mini_hop_rest_time: float = 0.62
@export var normal_speed_mult: float = 0.80 # -20% velocidad en estado normal / patrulla
@export var attack_speed_mult: float = 1.10 # +10% velocidad al atacar / avanzar hacia Rym
@export var detection_range: float = 300.0
@export var hop_trigger_range: float = 300.0
@export var mini_split_count: int = 2

var current_health: float = 64.0
var damage_inflicted_to_player: float = 0.0
var current_state: State = State.ESPERA
var state_timer: float = 0.0
var idle_wait_timer: float = 1.2
var hop_cooldown: float = 1.0
var active_hop_distance: float = 87.0
var active_hop_duration: float = 0.52
var active_hop_rest_time: float = 1.45
var active_jump_speed: float = 167.0
var hop_total_duration: float = 0.52
var is_patrol_hop: bool = false
var last_hop_mode: int = 0 # 0=patrulla, 1=acecho, 2=huida, 3=fusion
var spawn_invuln_timer: float = 0.0
var mini_survival_timer: float = 0.0
var can_fuse: bool = false
var is_fusing: bool = false
var fused_variants: Array[int] = []
var split_memory: Array[Dictionary] = [] # Memoria de fusión: [{variant: int, count: int}]
var has_custom_split_memory: bool = false
var fusion_count: int = 1
var is_big_fusion_slime: bool = false
var fusion_cooldown_timer: float = 1.0
var elemental_potency: int = 1
var puddle_reaction_cd: float = 0.85
var last_blocked_dir: Vector2 = Vector2.ZERO
var avoid_side_sign: float = 1.0
var avoid_commit_timer: float = 0.0
var spawn_position: Vector2 = Vector2.ZERO
var patrol_target: Vector2 = Vector2.ZERO
var hop_dir: Vector2 = Vector2.DOWN
var facing_direction: Vector2 = Vector2.DOWN
var facing_dir: Vector2 = Vector2.DOWN
var has_hit_this_hop: bool = false
var hit_flash_timer: float = 0.0
var wobble_time: float = 0.0
var knockback_velocity: Vector2 = Vector2.ZERO

@onready var body_visual: Node2D = $BodyVisual
@onready var outer_gel: Polygon2D = $BodyVisual/OuterGel
@onready var inner_core: Polygon2D = $BodyVisual/InnerCore
@onready var gloss_poly: Polygon2D = $BodyVisual/Gloss
@onready var left_eye: Polygon2D = $BodyVisual/LeftEye
@onready var right_eye: Polygon2D = $BodyVisual/RightEye


func _sync_hop_profile() -> void:
	if is_mini_slime:
		active_hop_distance = big_hop_distance * mini_hop_distance_ratio
		active_hop_duration = maxf(0.14, mini_hop_duration)
		active_hop_rest_time = maxf(0.25, mini_hop_rest_time)
	elif is_giga_slime:
		active_hop_distance = big_hop_distance * GIGA_SLIME_SPEED_MULT
		active_hop_duration = maxf(0.24, big_hop_duration)
		active_hop_rest_time = maxf(0.65, big_hop_rest_time / GIGA_SLIME_SPEED_MULT)
	else:
		active_hop_distance = big_hop_distance
		active_hop_duration = maxf(0.22, big_hop_duration)
		active_hop_rest_time = maxf(0.55, big_hop_rest_time)
	hop_speed = active_hop_distance / active_hop_duration
	active_jump_speed = hop_speed
	move_speed = active_hop_distance / (active_hop_duration + active_hop_rest_time)


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("slimes")
	if is_giga_slime:
		add_to_group("giga_slimes")
		add_to_group("rank_especial")
		entity_rank = "Especial"
		scale = Vector2(GIGA_SLIME_SCALE, GIGA_SLIME_SCALE)
	elif is_mini_slime:
		add_to_group("mini_slimes")
		add_to_group("rank_normal")
		scale = Vector2(0.58, 0.58)
		if max_health > 32.0:
			max_health = 24.0
		attack_damage = 2.0
	else:
		add_to_group("rank_normal")
		var scale_mult: float = 1.0 + 0.15 * float(maxi(0, fusion_count - 1))
		scale = Vector2(scale_mult, scale_mult)

	if fused_variants.is_empty():
		fused_variants = [int(variant)]
	fusion_count = clampi(fused_variants.size(), 1, MAX_FUSION_MATERIALS)
	if not is_mini_slime and not is_giga_slime and split_memory.is_empty():
		split_memory = [{"variant": int(variant), "count": maxi(2, mini_split_count)}]
	_sync_hop_profile()
	current_state = State.ESPERA
	idle_wait_timer = randf_range(0.45, 0.90) if is_mini_slime else randf_range(1.1, 2.2)
	hop_cooldown = randf_range(0.35, active_hop_rest_time)
	current_health = max_health
	spawn_position = global_position
	_apply_variant_visuals()
	_pick_patrol_target()


func configure_slime(var_type: SlimeVariant, is_mini: bool = false, elev: int = 0, combined_types: Array = [], split_override: int = -1) -> void:
	variant = var_type
	is_mini_slime = is_mini
	is_giga_slime = false
	entity_rank = "Normal"
	elevation_level = clampi(elev, 0, 1)
	fused_variants.clear()
	for t_v in combined_types:
		var tid: int = clampi(int(t_v), 0, 2)
		if not (tid in fused_variants) and fused_variants.size() < MAX_FUSION_MATERIALS:
			fused_variants.append(tid)
	if fused_variants.is_empty():
		fused_variants.append(int(variant))
	fusion_count = clampi(fused_variants.size(), 1, MAX_FUSION_MATERIALS)

	if is_mini_slime:
		max_health = 24.0
		current_health = 24.0
		attack_damage = 2.0
		split_memory.clear()
		has_custom_split_memory = false
	else:
		if split_override >= 2:
			mini_split_count = clampi(split_override, 2, 3)
		elif combined_types.is_empty():
			mini_split_count = 3 if randf() < MEDIUM_VARIANT_3_CHANCE else 2
		else:
			mini_split_count = 2

		if not has_custom_split_memory:
			split_memory.clear()
			if fused_variants.size() <= 1:
				split_memory.append({"variant": int(variant), "count": mini_split_count})
			else:
				for fv: int in fused_variants:
					split_memory.append({"variant": fv, "count": mini_split_count})

		match variant:
			SlimeVariant.MANA_DRAIN:
				max_health = 64.0
				attack_damage = 3.0
			SlimeVariant.ACID_POISON:
				max_health = 58.0
				attack_damage = 3.0
			SlimeVariant.VISCOUS_SLOW:
				max_health = 72.0
				attack_damage = 3.0
		if fusion_count > 1:
			max_health = round(max_health * (1.0 + 0.45 * float(fusion_count - 1)))
			attack_damage = round(attack_damage + float(fusion_count - 1))
		current_health = max_health
		var scale_mult: float = 1.0 + 0.15 * float(maxi(0, fusion_count - 1))
		scale = Vector2(scale_mult, scale_mult)

	_sync_hop_profile()
	if is_inside_tree():
		_apply_variant_visuals()


func configure_giga_slime(var_type: SlimeVariant, elev: int = 0, hp_mult: float = 1.0) -> void:
	variant = var_type
	is_mini_slime = false
	is_giga_slime = true
	entity_rank = "Especial"
	elevation_level = clampi(elev, 0, 1)
	fused_variants = [int(variant)]
	fusion_count = 1
	split_memory.clear()
	has_custom_split_memory = false
	max_health = round(GIGA_SLIME_HP * maxf(1.0, hp_mult))
	current_health = max_health
	attack_damage = GIGA_SLIME_DAMAGE
	scale = Vector2(GIGA_SLIME_SCALE, GIGA_SLIME_SCALE)
	_sync_hop_profile()
	if is_inside_tree():
		add_to_group("giga_slimes")
		add_to_group("rank_especial")
		_apply_variant_visuals()


func set_split_memory(mem: Array) -> void:
	split_memory.clear()
	for item in mem:
		if item is Dictionary:
			var d: Dictionary = item as Dictionary
			var v_id: int = clampi(int(d.get("variant", int(variant))), 0, 2)
			var cnt: int = maxi(1, int(d.get("count", 2)))
			split_memory.append({"variant": v_id, "count": cnt})
	has_custom_split_memory = not split_memory.is_empty()


func _get_effective_split_memory() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if is_mini_slime:
		out.append({"variant": int(variant), "count": 1})
		return out
	if not split_memory.is_empty():
		for item: Dictionary in split_memory:
			out.append({"variant": int(item.get("variant", int(variant))), "count": maxi(1, int(item.get("count", 2)))})
		return out
	if fused_variants.size() >= 2:
		for fv: int in fused_variants:
			out.append({"variant": fv, "count": maxi(2, mini_split_count)})
	else:
		out.append({"variant": int(variant), "count": maxi(2, mini_split_count)})
	return out


func get_total_split_mini_count() -> int:
	if is_mini_slime:
		return 0
	if is_giga_slime:
		return 4 # 2 slimes medianos -> 2 minis cada uno
	var total: int = 0
	for item: Dictionary in _get_effective_split_memory():
		total += int(item.get("count", 0))
	return total


## Condición exacta para el ritual del Rey Slime:
## Fusión Triple con los 3 tipos base (Maná=0, Veneno=1, Ralentización=2) en versión ×9 (3 de cada tipo),
## fuera de la Sala Especial del Rey Slime.
func is_triple_x9_all_three_types() -> bool:
	if is_mini_slime or is_giga_slime or in_rey_slime_arena or GameState.in_rey_slime_special_room:
		return false
	if fused_variants.size() < 3:
		return false
	var counts: Array[int] = [0, 0, 0]
	for item: Dictionary in _get_effective_split_memory():
		var v_id: int = clampi(int(item.get("variant", 0)), 0, 2)
		counts[v_id] += int(item.get("count", 0))
	return counts[0] >= 3 and counts[1] >= 3 and counts[2] >= 3


func _variant_color(v_id: int) -> Color:
	match v_id:
		SlimeVariant.MANA_DRAIN:
			return Color(0.42, 0.18, 0.84, 0.88)
		SlimeVariant.ACID_POISON:
			return Color(0.22, 0.82, 0.24, 0.90)
		_:
			return Color(0.36, 0.80, 0.98, 0.88)


func _apply_variant_visuals() -> void:
	var outer_col: Color = _variant_color(int(variant))
	var core_col: Color
	var eye_col: Color

	match variant:
		SlimeVariant.MANA_DRAIN:
			core_col = Color(0.28, 0.86, 1.0, 0.92)
			eye_col = Color(0.95, 0.95, 1.0, 1.0)
		SlimeVariant.ACID_POISON:
			core_col = Color(0.76, 1.0, 0.22, 0.95)
			eye_col = Color(0.08, 0.22, 0.06, 1.0)
		_:
			core_col = Color(0.74, 0.96, 1.0, 0.92)
			eye_col = Color(0.08, 0.22, 0.36, 1.0)

	if fused_variants.size() >= 2:
		var col2: Color = _variant_color(fused_variants[1])
		outer_col = outer_col.lerp(col2, 0.45)
		core_col = col2
		if fused_variants.size() >= 3:
			var col3: Color = _variant_color(fused_variants[2])
			outer_col = outer_col.lerp(col3, 0.32)
			eye_col = Color(1.0, 0.96, 0.65, 1.0)

	if outer_gel:
		outer_gel.color = outer_col
	if inner_core:
		inner_core.color = core_col
	if left_eye:
		left_eye.color = eye_col
	if right_eye:
		right_eye.color = eye_col


func _pick_patrol_target() -> void:
	var best_pt: Vector2 = spawn_position
	for _attempt in range(6):
		var ang: float = randf() * TAU
		var dir_v: Vector2 = Vector2.from_angle(ang)
		if last_blocked_dir.length_squared() > 0.1 and dir_v.dot(last_blocked_dir) > 0.35:
			continue
		var cand: Vector2 = spawn_position + dir_v * randf_range(50.0, 110.0)
		if cand.distance_to(global_position) >= 38.0:
			best_pt = cand
			break
	patrol_target = best_pt


func _enter_idle_wait() -> void:
	current_state = State.ESPERA
	velocity = Vector2.ZERO
	idle_wait_timer = randf_range(1.0, 1.8) if is_mini_slime else randf_range(1.7, 3.0)


func _physics_process(delta: float) -> void:
	if is_fusing:
		return
	wobble_time += delta * (4.8 if is_mini_slime else 3.4)
	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
	if spawn_invuln_timer > 0.0:
		spawn_invuln_timer = maxf(0.0, spawn_invuln_timer - delta)
	if fusion_cooldown_timer > 0.0:
		fusion_cooldown_timer = maxf(0.0, fusion_cooldown_timer - delta)
	if avoid_commit_timer > 0.0:
		avoid_commit_timer = maxf(0.0, avoid_commit_timer - delta)
	if hop_cooldown > 0.0:
		hop_cooldown = maxf(0.0, hop_cooldown - delta)
	if puddle_reaction_cd > 0.0:
		puddle_reaction_cd = maxf(0.0, puddle_reaction_cd - delta)

	if _check_secret_rey_slime_fusion():
		return
	_check_alchemical_puddle_reaction()

	if is_mini_slime and current_health > 0.0:
		mini_survival_timer += delta
		if not can_fuse and mini_survival_timer >= MINI_FUSION_SURVIVE_TIME:
			can_fuse = true

	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	var valid_target: bool = (
		player != null
		and is_instance_valid(player)
		and player.get("is_dead") != true
		and int(player.get("current_elevation")) == elevation_level
	)

	match current_state:
		State.ESPERA:
			_process_espera(delta, player if valid_target else null)
		State.PATRULLA:
			_process_patrulla(delta, player if valid_target else null)
		State.ACECHO:
			_process_acecho(delta, player if valid_target else null)
		State.HUIDA:
			_process_huida(delta, player if valid_target else null)
		State.BUSCAR_FUSION:
			_process_buscar_fusion(delta, player if valid_target else null)
		State.SALTO:
			_process_salto(delta, player if valid_target else null)
		State.RECUPERACION:
			_process_recuperacion(delta)

	if knockback_velocity.length_squared() > 0.5:
		velocity += knockback_velocity
		knockback_velocity = knockback_velocity.lerp(Vector2.ZERO, 13.0 * delta)
	else:
		knockback_velocity = Vector2.ZERO

	velocity = velocity.limit_length(520.0)
	move_and_slide()
	if current_state == State.SALTO and is_on_wall():
		last_blocked_dir = hop_dir
		if avoid_commit_timer <= 0.0:
			avoid_side_sign = -avoid_side_sign
			avoid_commit_timer = 1.1
		velocity = Vector2.ZERO
		current_state = State.RECUPERACION
		state_timer = 0.18 if is_mini_slime else 0.34
		hop_cooldown = active_hop_rest_time * (1.30 if is_patrol_hop else 0.85)
	_update_squish_visuals()
	queue_redraw()


func _hop_ray_blocked(dir: Vector2, probe_dist: float) -> bool:
	if not is_inside_tree() or get_world_2d() == null:
		return false
	var space_state: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var d_norm: Vector2 = dir.normalized()
	var perp: Vector2 = Vector2(-d_norm.y, d_norm.x)
	var half_span: float = 9.0 if is_mini_slime else 14.0
	var origins: Array[Vector2] = [global_position, global_position + perp * half_span, global_position - perp * half_span]
	for org: Vector2 in origins:
		var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(org, org + d_norm * probe_dist)
		q.exclude = [get_rid()]
		q.collision_mask = collision_mask
		q.collide_with_bodies = true
		q.collide_with_areas = false
		var hit: Dictionary = space_state.intersect_ray(q)
		if not hit.is_empty() and hit.get("collider") is StaticBody2D:
			return true
	return false


func _choose_clear_hop_direction(desired_dir: Vector2, desired_dist: float) -> Vector2:
	if desired_dir.length_squared() < 0.001:
		return Vector2.DOWN
	var base_dir: Vector2 = desired_dir.normalized()
	var probe_dist: float = desired_dist + (18.0 if is_mini_slime else 24.0)
	if not _hop_ray_blocked(base_dir, probe_dist):
		return base_dir

	var angles_deg: Array[float] = [32.0, 58.0, 86.0, 114.0, 142.0]
	var signs: Array[float] = [avoid_side_sign, -avoid_side_sign]
	for deg: float in angles_deg:
		for s: float in signs:
			var cand: Vector2 = base_dir.rotated(deg_to_rad(deg * s))
			if not _hop_ray_blocked(cand, probe_dist):
				if avoid_commit_timer <= 0.0 or s == avoid_side_sign:
					avoid_side_sign = s
					avoid_commit_timer = 1.15
				return cand

	return base_dir.rotated(deg_to_rad(95.0 * avoid_side_sign))


func _start_hop(direction: Vector2, patrol_mode: bool, target_dist: float = -1.0, hop_mode: int = -1) -> void:
	var raw_dir: Vector2 = direction.normalized() if direction.length_squared() > 0.001 else Vector2.DOWN
	var desired_dist: float = active_hop_distance * (0.78 if patrol_mode else 1.0)
	if target_dist > 0.0:
		desired_dist = clampf(target_dist, active_hop_distance * 0.48, active_hop_distance)
	hop_dir = _choose_clear_hop_direction(raw_dir, desired_dist)
	facing_direction = hop_dir
	facing_dir = hop_dir
	has_hit_this_hop = false
	is_patrol_hop = patrol_mode
	last_hop_mode = hop_mode if hop_mode >= 0 else (0 if patrol_mode else 1)
	var base_speed: float = active_hop_distance / maxf(0.10, active_hop_duration)
	var state_speed_mult: float = normal_speed_mult if patrol_mode else attack_speed_mult
	active_jump_speed = base_speed * state_speed_mult
	hop_total_duration = clampf(desired_dist / maxf(20.0, active_jump_speed), 0.14, 0.95)
	state_timer = hop_total_duration
	current_state = State.SALTO


func _get_merged_variants_with(other: SlimeLiquido_MobsP2) -> Array[int]:
	var merged: Array[int] = []
	for t_a: int in fused_variants:
		if not (t_a in merged):
			merged.append(t_a)
	for t_b: int in other.fused_variants:
		if not (t_b in merged):
			merged.append(t_b)
	return merged


func _can_fuse_with(other: SlimeLiquido_MobsP2) -> bool:
	if other == null or other == self or not is_instance_valid(other):
		return false
	# Restricción anti-bucle: dentro de la Sala del Rey Slime los slimes invocados no pueden fusionarse entre sí
	if in_rey_slime_arena or other.in_rey_slime_arena or GameState.in_rey_slime_special_room:
		return false
	# Los Giga Slimes NO pueden fusionarse con ningún otro slime en fusión normal
	if is_giga_slime or other.is_giga_slime:
		return false
	if is_fusing or other.is_fusing or fusion_cooldown_timer > 0.0 or other.fusion_cooldown_timer > 0.0:
		return false
	if current_health <= 0.0 or other.current_health <= 0.0 or other.elevation_level != elevation_level:
		return false
	# Proximidad corta estricta (nunca fusionar de punta a punta de la sala)
	if global_position.distance_to(other.global_position) > FUSION_PROXIMITY_RADIUS:
		return false

	var merged_types: Array[int] = _get_merged_variants_with(other)
	if merged_types.size() > MAX_FUSION_MATERIALS:
		return false

	# 1. Dos mini-slimes que sobrevivieron >= 5.0s (del mismo tipo o de tipos distintos)
	if is_mini_slime and other.is_mini_slime:
		return can_fuse and other.can_fuse

	# 2. Mini-slime listo (>= 5.0s) uniéndose a un slime grande de distinto tipo (hasta 3 materiales)
	if is_mini_slime != other.is_mini_slime:
		var mini_s: SlimeLiquido_MobsP2 = self if is_mini_slime else other
		var big_s: SlimeLiquido_MobsP2 = other if is_mini_slime else self
		return mini_s.can_fuse and big_s.fusion_count < MAX_FUSION_MATERIALS and merged_types.size() > big_s.fused_variants.size()

	# 3. Dos slimes grandes de DISTINTOS tipos/materiales (hasta 3 materiales combinados)
	var has_new_material: bool = merged_types.size() > maxi(fused_variants.size(), other.fused_variants.size())
	return has_new_material and (fusion_count + other.fusion_count <= MAX_FUSION_MATERIALS)


func _check_secret_rey_slime_fusion() -> bool:
	if not is_triple_x9_all_three_types() or is_fusing or current_health <= 0.0:
		return false
	if get_tree() == null:
		return false
	if get_tree().get_first_node_in_group("rey_slime") != null or get_tree().get_first_node_in_group("rey_slime_ritual") != null:
		return false

	var best_giga: SlimeLiquido_MobsP2 = null
	var best_d: float = SECRET_REY_SEEK_RADIUS
	for node in get_tree().get_nodes_in_group("giga_slimes"):
		if node == self or not is_instance_valid(node) or not (node is SlimeLiquido_MobsP2):
			continue
		var giga: SlimeLiquido_MobsP2 = node as SlimeLiquido_MobsP2
		if not giga.is_giga_slime or giga.is_fusing or giga.current_health <= 0.0 or giga.elevation_level != elevation_level:
			continue
		if giga.in_rey_slime_arena:
			continue
		var d: float = global_position.distance_to(giga.global_position)
		if d <= best_d:
			best_d = d
			best_giga = giga

	if best_giga == null:
		return false

	if best_d <= SECRET_REY_FUSION_DIST:
		is_fusing = true
		best_giga.is_fusing = true
		var epicenter: Vector2 = (global_position + best_giga.global_position) * 0.5
		if rey_slime_ritual_triggered.get_connections().size() > 0:
			rey_slime_ritual_triggered.emit(epicenter, self, best_giga)
		else:
			_spawn_standalone_rey_slime_ritual(epicenter)
		best_giga.queue_free()
		queue_free()
		return true

	# Atraerse hacia el Giga Slime cercano para completar la fórmula secreta
	if current_state != State.SALTO and hop_cooldown <= 0.0:
		var dir_g: Vector2 = (best_giga.global_position - global_position).normalized()
		if dir_g.length_squared() > 0.01:
			_start_hop(dir_g, false, best_d, 3)
	return false


func _spawn_standalone_rey_slime_ritual(epicenter: Vector2) -> void:
	var parent_n: Node = get_parent()
	if parent_n == null:
		return
	var ritual: Node2D = Node2D.new()
	ritual.name = "ReySlimeRitualStandalone"
	ritual.position = epicenter
	ritual.z_index = 28
	ritual.add_to_group("rey_slime_ritual")
	parent_n.add_child(ritual)

	var p_ref: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if p_ref != null and p_ref.has_method("_show_popup"):
		p_ref.call("_show_popup", "¡FUSIÓN SECRETA ALQUÍMICA! REY SLIME EN 5.0s...", Color(0.08, 0.88, 1.0))

	ritual.set_meta("elapsed", 0.0)
	ritual.draw.connect(func() -> void:
		var el: float = float(ritual.get_meta("elapsed", 0.0))
		var prog: float = clampf(el / 5.0, 0.0, 1.0)
		var rad: float = lerpf(28.0, 118.0, prog)
		ritual.draw_circle(Vector2.ZERO, rad, Color(0.08, 0.88, 1.0, 0.34 + 0.36 * prog))
		ritual.draw_arc(Vector2.ZERO, rad + 12.0, 0.0, TAU * prog, 40, Color(0.62, 0.98, 1.0, 0.95), 3.2)
		for k in range(8):
			var a: float = el * 3.8 + (TAU / 8.0) * float(k)
			var pr: float = lerpf(155.0, 16.0, fmod(prog * 2.2 + float(k) * 0.125, 1.0))
			ritual.draw_circle(Vector2.from_angle(a) * pr, 5.5, Color(0.32, 0.96, 1.0, 0.88))
		var fnt: Font = ThemeDB.fallback_font
		if fnt != null:
			ritual.draw_string(fnt, Vector2(-120.0, -rad - 18.0), "¡INVOCANDO AL REY SLIME! (%.1fs)" % maxf(0.0, 5.0 - el), HORIZONTAL_ALIGNMENT_CENTER, 240.0, 12, Color(0.45, 0.98, 1.0, 0.98))
	)

	var timer: Timer = Timer.new()
	timer.wait_time = 0.05
	timer.autostart = true
	ritual.add_child(timer)
	timer.timeout.connect(func() -> void:
		if not is_instance_valid(ritual):
			return
		var el: float = float(ritual.get_meta("elapsed", 0.0)) + 0.05
		ritual.set_meta("elapsed", el)
		ritual.queue_redraw()
		var pl: Node2D = ritual.get_tree().get_first_node_in_group("player") as Node2D
		if pl != null and pl.has_method("add_camera_shake"):
			pl.call("add_camera_shake", 1.8)
		if el >= 5.0:
			var rey_packed: PackedScene = null
			if ResourceLoader.exists(REY_SLIME_SCENE_PATH):
				rey_packed = load(REY_SLIME_SCENE_PATH) as PackedScene
			elif ResourceLoader.exists("res://scenes/rey_slime.tscn"):
				rey_packed = load("res://scenes/rey_slime.tscn") as PackedScene
			if rey_packed != null and ritual.get_parent() != null:
				var rey: Node2D = rey_packed.instantiate() as Node2D
				if rey != null:
					rey.position = ritual.position
					ritual.get_parent().add_child(rey)
			ritual.queue_free()
	)


## Reacción química de Slime + Charco Alquímico del Rey Slime:
## - Mismo efecto -> escala a nivel ×2 (Veneno ×2 / Ralentización ×2 / Drenaje ×2)
## - Efectos distintos -> combinación dual (ej. Veneno + Ralentización)
## - Tercer efecto distinto -> Slime de Fusión Triple + Charco de Fusión Triple
func _check_alchemical_puddle_reaction() -> void:
	if puddle_reaction_cd > 0.0 or is_fusing or current_health <= 0.0 or get_tree() == null:
		return
	for node in get_tree().get_nodes_in_group("slime_puddles"):
		if not is_instance_valid(node) or not (node is SlimePuddle_MobsP2):
			continue
		var pd: SlimePuddle_MobsP2 = node as SlimePuddle_MobsP2
		if not pd.is_rey_step_puddle or pd.elevation_level != elevation_level or pd.remaining_time <= 0.25:
			continue
		if global_position.distance_to(pd.global_position) > pd.puddle_radius * 0.86:
			continue

		var merged: Array[int] = fused_variants.duplicate()
		var added_new_type: bool = false
		for t_id: int in pd.active_types:
			if not (t_id in merged) and merged.size() < 3:
				merged.append(t_id)
				added_new_type = true

		if not added_new_type:
			# Mismo efecto: potencia ×2 (ej. Slime de Veneno + Charco de Veneno -> Veneno ×2)
			if elemental_potency < 2:
				elemental_potency = 2
				max_health = round(max_health * 1.25)
				current_health = minf(max_health, current_health + 16.0)
				attack_damage = round(attack_damage * 1.50)
				scale *= 1.12
				puddle_reaction_cd = 1.45
				pd.queue_free()
				queue_redraw()
				return
		elif merged.size() == 2:
			# Efectos distintos: combinación dual
			fused_variants.assign(merged)
			fusion_count = 2
			is_big_fusion_slime = true
			if pd.potency_level >= 2:
				elemental_potency = maxi(elemental_potency, 2)
			max_health = round(max_health * 1.25)
			current_health = minf(max_health, current_health + 18.0)
			attack_damage += 1.0
			_apply_variant_visuals()
			puddle_reaction_cd = 1.45
			pd.queue_free()
			queue_redraw()
			return
		elif merged.size() >= 3:
			# Triple combinación: forma Slime de Fusión Triple y eleva el charco a Fusión Triple
			fused_variants.assign([0, 1, 2])
			fusion_count = 3
			is_big_fusion_slime = true
			in_rey_slime_arena = true
			max_health = round(max_health * 1.30)
			current_health = minf(max_health, current_health + 22.0)
			attack_damage = maxf(attack_damage + 1.0, 5.0)
			_apply_variant_visuals()
			pd.upgrade_to_triple_fusion_puddle()
			puddle_reaction_cd = 2.20
			queue_redraw()
			return


func _find_fusion_partner() -> SlimeLiquido_MobsP2:
	if is_giga_slime or is_fusing or fusion_cooldown_timer > 0.0:
		return null
	if is_mini_slime and not can_fuse:
		return null
	if not is_mini_slime and fusion_count >= MAX_FUSION_MATERIALS:
		return null

	var best: SlimeLiquido_MobsP2 = null
	var best_d: float = FUSION_PROXIMITY_RADIUS
	for node in get_tree().get_nodes_in_group("slimes"):
		if node == self or not is_instance_valid(node) or not (node is SlimeLiquido_MobsP2):
			continue
		var other: SlimeLiquido_MobsP2 = node as SlimeLiquido_MobsP2
		if not _can_fuse_with(other):
			continue
		var d: float = global_position.distance_to(other.global_position)
		if d <= best_d:
			best_d = d
			best = other
	return best


func _find_any_other_mini_slime() -> SlimeLiquido_MobsP2:
	var best: SlimeLiquido_MobsP2 = null
	var best_d: float = INF
	for node in get_tree().get_nodes_in_group("mini_slimes"):
		if node == self or not is_instance_valid(node) or not (node is SlimeLiquido_MobsP2):
			continue
		var other: SlimeLiquido_MobsP2 = node as SlimeLiquido_MobsP2
		if not other.is_mini_slime or other.is_fusing or other.current_health <= 0.0:
			continue
		if other.elevation_level != elevation_level:
			continue
		var d: float = global_position.distance_to(other.global_position)
		if d < best_d:
			best_d = d
			best = other
	return best


func _try_quad_mini_fusion() -> bool:
	if in_rey_slime_arena or GameState.in_rey_slime_special_room:
		return false
	if not is_mini_slime or not can_fuse or is_fusing or fusion_cooldown_timer > 0.0:
		return false
	var cluster: Array[SlimeLiquido_MobsP2] = [self]
	for node in get_tree().get_nodes_in_group("mini_slimes"):
		if node == self or not is_instance_valid(node) or not (node is SlimeLiquido_MobsP2):
			continue
		var other: SlimeLiquido_MobsP2 = node as SlimeLiquido_MobsP2
		if not other.is_mini_slime or not other.can_fuse or other.is_fusing:
			continue
		if other.current_health <= 0.0 or other.elevation_level != elevation_level:
			continue
		if global_position.distance_to(other.global_position) <= QUAD_MINI_FUSION_RADIUS:
			cluster.append(other)
	if cluster.size() < 4:
		return false

	cluster.sort_custom(func(a: SlimeLiquido_MobsP2, b: SlimeLiquido_MobsP2) -> bool:
		return a.get_instance_id() < b.get_instance_id()
	)
	var quad: Array[SlimeLiquido_MobsP2] = [cluster[0], cluster[1], cluster[2], cluster[3]]
	if quad[0] != self:
		return false
	_perform_quad_mini_fusion(quad)
	return true


## Fusión de 4 mini-slimes -> 2 slimes medianos (con la lógica estándar de slimes medianos)
func _perform_quad_mini_fusion(quad: Array[SlimeLiquido_MobsP2]) -> void:
	if get_parent() == null:
		return
	var packed: PackedScene = load(SLIME_SCENE_PATH) as PackedScene
	if packed == null:
		return

	var centroid: Vector2 = Vector2.ZERO
	for m: SlimeLiquido_MobsP2 in quad:
		m.is_fusing = true
		centroid += m.position
	centroid /= float(quad.size())

	var spawned_mediums: Array = []
	for pair_idx in range(2):
		var a_m: SlimeLiquido_MobsP2 = quad[pair_idx * 2]
		var b_m: SlimeLiquido_MobsP2 = quad[pair_idx * 2 + 1]
		var pair_types: Array[int] = []
		if not (int(a_m.variant) in pair_types):
			pair_types.append(int(a_m.variant))
		if not (int(b_m.variant) in pair_types):
			pair_types.append(int(b_m.variant))
		var med: SlimeLiquido_MobsP2 = packed.instantiate() as SlimeLiquido_MobsP2
		if med != null:
			var side_off: Vector2 = Vector2(-24.0 if pair_idx == 0 else 24.0, 0.0)
			med.position = centroid + side_off
			med.configure_slime(pair_types[0] as SlimeVariant, false, elevation_level, pair_types)
			med.is_big_fusion_slime = (pair_types.size() >= 2)
			med.collision_layer = collision_layer
			med.collision_mask = collision_mask
			med.z_index = z_index
			med.spawn_invuln_timer = 0.30
			med.fusion_cooldown_timer = 2.0
			get_parent().call_deferred("add_child", med)
			spawned_mediums.append(med)
			slime_fused.emit(med)

	if not spawned_mediums.is_empty():
		minis_quad_fused.emit(spawned_mediums)

	for m: SlimeLiquido_MobsP2 in quad:
		if is_instance_valid(m):
			m.queue_free()


func _perform_fusion_with(partner: SlimeLiquido_MobsP2) -> void:
	if is_fusing or partner == null or not is_instance_valid(partner) or partner.is_fusing:
		return
	if get_parent() == null:
		return
	var packed: PackedScene = load(SLIME_SCENE_PATH) as PackedScene
	if packed == null:
		return

	var both_big: bool = (not is_mini_slime) and (not partner.is_mini_slime)
	is_fusing = true
	partner.is_fusing = true

	var merged_types: Array[int] = _get_merged_variants_with(partner)
	# Memoria de fusión combinada: suma las crías de todos los slimes fusionados
	# (2+2 -> 4, triple 2+2+2 -> 6, variante 3 + variante 2 -> 5, etc.)
	var combined_mem: Array[Dictionary] = []
	for e_a: Dictionary in _get_effective_split_memory():
		combined_mem.append(e_a)
	for e_b: Dictionary in partner._get_effective_split_memory():
		combined_mem.append(e_b)

	var new_big: SlimeLiquido_MobsP2 = packed.instantiate() as SlimeLiquido_MobsP2
	if new_big != null:
		new_big.position = (position + partner.position) * 0.5
		new_big.set_split_memory(combined_mem)
		new_big.configure_slime(merged_types[0] as SlimeVariant, false, elevation_level, merged_types)
		new_big.is_big_fusion_slime = both_big or (merged_types.size() >= 2)
		new_big.collision_layer = collision_layer
		new_big.collision_mask = collision_mask
		new_big.z_index = z_index
		new_big.spawn_invuln_timer = 0.30
		new_big.fusion_cooldown_timer = 1.6
		get_parent().call_deferred("add_child", new_big)
		slime_fused.emit(new_big)
		if both_big:
			big_slimes_fused.emit(new_big, merged_types.duplicate())

	partner.queue_free()
	queue_free()


func _process_espera(delta: float, player: Node2D) -> void:
	velocity = Vector2.ZERO
	if is_mini_slime and _try_quad_mini_fusion():
		return
	if _find_fusion_partner() != null:
		current_state = State.BUSCAR_FUSION
		return
	if is_mini_slime:
		var other_mini: SlimeLiquido_MobsP2 = _find_any_other_mini_slime()
		if other_mini == null:
			# Mini-slime solitario (no existe otro mini-slime): ataca directamente al jugador
			if player != null:
				current_state = State.ACECHO
				hop_cooldown = maxf(hop_cooldown, 0.22)
				return
		else:
			if can_fuse and other_mini.can_fuse:
				current_state = State.BUSCAR_FUSION
				return
			if player != null and global_position.distance_to(player.global_position) <= MINI_FLEE_RADIUS:
				current_state = State.HUIDA
				hop_cooldown = maxf(hop_cooldown, 0.22)
				return
	elif player != null and global_position.distance_to(player.global_position) <= detection_range:
		current_state = State.ACECHO
		hop_cooldown = maxf(hop_cooldown, 0.45)
		return

	idle_wait_timer -= delta
	if idle_wait_timer <= 0.0:
		_pick_patrol_target()
		hop_cooldown = maxf(hop_cooldown, 0.25 if is_mini_slime else 0.35)
		current_state = State.PATRULLA


func _process_patrulla(_delta: float, player: Node2D) -> void:
	velocity = Vector2.ZERO
	if is_mini_slime and _try_quad_mini_fusion():
		return
	if _find_fusion_partner() != null:
		current_state = State.BUSCAR_FUSION
		return
	if is_mini_slime:
		var other_mini: SlimeLiquido_MobsP2 = _find_any_other_mini_slime()
		if other_mini == null:
			if player != null:
				current_state = State.ACECHO
				hop_cooldown = maxf(hop_cooldown, 0.20)
				return
		else:
			if can_fuse and other_mini.can_fuse:
				current_state = State.BUSCAR_FUSION
				return
			if player != null and global_position.distance_to(player.global_position) <= MINI_FLEE_RADIUS:
				current_state = State.HUIDA
				hop_cooldown = maxf(hop_cooldown, 0.20)
				return
	elif player != null and global_position.distance_to(player.global_position) <= detection_range:
		current_state = State.ACECHO
		hop_cooldown = maxf(hop_cooldown, 0.40)
		return

	var to_t: Vector2 = patrol_target - global_position
	var dist_t: float = to_t.length()
	if dist_t < 24.0:
		_enter_idle_wait()
		return

	facing_direction = to_t.normalized()
	facing_dir = facing_direction

	if hop_cooldown <= 0.0:
		last_blocked_dir = Vector2.ZERO
		_start_hop(facing_direction, true, dist_t, 0)


func _process_acecho(_delta: float, player: Node2D) -> void:
	velocity = Vector2.ZERO
	if is_mini_slime and _try_quad_mini_fusion():
		return
	if _find_fusion_partner() != null:
		current_state = State.BUSCAR_FUSION
		return
	if is_mini_slime:
		var other_mini: SlimeLiquido_MobsP2 = _find_any_other_mini_slime()
		if other_mini != null:
			if can_fuse and other_mini.can_fuse:
				current_state = State.BUSCAR_FUSION
				return
			if player != null and global_position.distance_to(player.global_position) <= MINI_FLEE_RADIUS:
				current_state = State.HUIDA
				return
	if player == null:
		_enter_idle_wait()
		return
	var to_p: Vector2 = player.global_position - global_position
	var d: float = to_p.length()
	if not is_mini_slime and d > detection_range * 1.35:
		_enter_idle_wait()
		return
	if d > 6.0:
		facing_direction = to_p.normalized()
		facing_dir = facing_direction

	if hop_cooldown <= 0.0 and d > 6.0:
		_start_hop(facing_direction, false, d + 10.0, 1)


func _process_huida(_delta: float, player: Node2D) -> void:
	velocity = Vector2.ZERO
	if _try_quad_mini_fusion():
		return
	var other_mini: SlimeLiquido_MobsP2 = _find_any_other_mini_slime()
	if other_mini == null:
		# Si quedó completamente solo, deja de huir y ataca directamente al jugador
		if player != null:
			current_state = State.ACECHO
			return
	if can_fuse and (_find_fusion_partner() != null or (other_mini != null and other_mini.can_fuse)):
		current_state = State.BUSCAR_FUSION
		return
	if player == null:
		_enter_idle_wait()
		return

	var from_p: Vector2 = global_position - player.global_position
	var dist_p: float = from_p.length()
	if dist_p > MINI_FLEE_RADIUS + 55.0:
		_enter_idle_wait()
		return

	var flee_dir: Vector2 = from_p.normalized() if dist_p > 1.0 else Vector2.from_angle(randf() * TAU)
	if last_blocked_dir.length_squared() > 0.1 and flee_dir.dot(last_blocked_dir) > 0.4:
		var side_sign: float = 1.0 if (get_instance_id() % 2 == 0) else -1.0
		flee_dir = flee_dir.rotated(side_sign * PI * 0.48)
		last_blocked_dir = Vector2.ZERO
	facing_direction = flee_dir
	facing_dir = flee_dir

	if hop_cooldown <= 0.0:
		_start_hop(flee_dir, false, active_hop_distance, 2)


func _process_buscar_fusion(_delta: float, player: Node2D) -> void:
	velocity = Vector2.ZERO
	if is_mini_slime and _try_quad_mini_fusion():
		return
	var partner: SlimeLiquido_MobsP2 = _find_fusion_partner()
	# Si es mini-slime listo (>= 5s) y no tiene pareja en radio corto, buscar otro mini-slime disponible en la sala
	if partner == null and is_mini_slime and can_fuse:
		var any_mini: SlimeLiquido_MobsP2 = _find_any_other_mini_slime()
		if any_mini != null and any_mini.can_fuse:
			partner = any_mini
	if partner == null:
		if is_mini_slime:
			var other_m: SlimeLiquido_MobsP2 = _find_any_other_mini_slime()
			if other_m == null and player != null:
				current_state = State.ACECHO
			elif player != null and global_position.distance_to(player.global_position) <= MINI_FLEE_RADIUS:
				current_state = State.HUIDA
			else:
				_enter_idle_wait()
		elif player != null and global_position.distance_to(player.global_position) <= detection_range:
			current_state = State.ACECHO
		else:
			_enter_idle_wait()
		return

	var to_partner: Vector2 = partner.global_position - global_position
	var dist_partner: float = to_partner.length()
	var trigger_d: float = MINI_FUSION_TRIGGER_DIST if is_mini_slime else 56.0
	if dist_partner <= trigger_d:
		if is_mini_slime and _try_quad_mini_fusion():
			return
		if get_instance_id() < partner.get_instance_id():
			_perform_fusion_with(partner)
		return

	var fuse_dir: Vector2 = to_partner.normalized()
	facing_direction = fuse_dir
	facing_dir = fuse_dir

	if hop_cooldown <= 0.0:
		_start_hop(fuse_dir, false, dist_partner, 3)


func _process_salto(delta: float, player: Node2D) -> void:
	state_timer -= delta
	velocity = hop_dir * active_jump_speed

	if is_mini_slime and _try_quad_mini_fusion():
		return
	var partner_mid: SlimeLiquido_MobsP2 = _find_fusion_partner()
	if partner_mid != null and global_position.distance_to(partner_mid.global_position) <= (MINI_FUSION_TRIGGER_DIST if is_mini_slime else 56.0):
		if get_instance_id() < partner_mid.get_instance_id():
			_perform_fusion_with(partner_mid)
		return

	var hit_rad: float = 22.0 if is_mini_slime else (44.0 if is_giga_slime else 32.0)
	if last_hop_mode != 2 and not has_hit_this_hop and player != null and global_position.distance_to(player.global_position) <= hit_rad:
		if player.has_method("take_damage"):
			var inflicted: float = float(player.call("take_damage", attack_damage, global_position))
			if inflicted > 0.0:
				has_hit_this_hop = true
				damage_inflicted_to_player += inflicted

	if state_timer <= 0.0:
		velocity = Vector2.ZERO
		current_state = State.RECUPERACION
		state_timer = 0.20 if is_mini_slime else 0.36
		hop_cooldown = active_hop_rest_time * (1.25 if is_patrol_hop else 1.0)


func _process_recuperacion(delta: float) -> void:
	state_timer -= delta
	velocity = velocity.move_toward(Vector2.ZERO, 950.0 * delta)
	if state_timer <= 0.0:
		velocity = Vector2.ZERO
		if last_hop_mode == 0:
			_enter_idle_wait()
		elif last_hop_mode == 2:
			current_state = State.HUIDA
		elif last_hop_mode == 3:
			current_state = State.BUSCAR_FUSION
		else:
			current_state = State.ACECHO


func _update_squish_visuals() -> void:
	if body_visual == null:
		return
	if hit_flash_timer > 0.0:
		body_visual.modulate = Color(1.9, 1.85, 2.0, 1.0)
	elif spawn_invuln_timer > 0.0:
		var blink: bool = sin(Time.get_ticks_msec() * 0.045) > 0.0
		body_visual.modulate = Color(1.25, 1.45, 1.8, 0.72) if blink else Color(0.85, 0.95, 1.15, 0.55)
	elif is_mini_slime and can_fuse:
		var pulse_f: float = 0.5 + 0.5 * sin(wobble_time * 2.4)
		body_visual.modulate = Color(1.0 + 0.25 * pulse_f, 1.0 + 0.15 * pulse_f, 1.0 + 0.30 * pulse_f, 1.0)
	else:
		body_visual.modulate = Color.WHITE

	if current_state == State.SALTO:
		var prog: float = clampf(1.0 - (state_timer / maxf(0.05, hop_total_duration)), 0.0, 1.0)
		var arc: float = sin(prog * PI)
		var arc_height: float = 12.0 if is_mini_slime else 19.0
		body_visual.scale = Vector2(lerpf(1.0, 0.84, arc), lerpf(1.0, 1.22, arc))
		body_visual.position.y = -arc * arc_height
	elif current_state == State.RECUPERACION:
		body_visual.scale = Vector2(1.18, 0.82)
		body_visual.position.y = 2.0
	elif (current_state == State.ACECHO or current_state == State.PATRULLA or current_state == State.HUIDA or current_state == State.BUSCAR_FUSION) and hop_cooldown <= 0.18:
		body_visual.scale = Vector2(1.14, 0.86)
		body_visual.position.y = 1.5
	else:
		var sq: float = sin(wobble_time) * 0.06
		body_visual.scale = Vector2(1.0 + sq, 1.0 - sq)
		body_visual.position.y = 0.0


func apply_repulsion(source_pos: Vector2, force_mult: float = 1.6) -> void:
	var push_dir: Vector2 = (global_position - source_pos).normalized()
	if push_dir.length_squared() < 0.01:
		push_dir = -facing_direction
	knockback_velocity = push_dir * (KNOCKBACK_FORCE * force_mult)


func apply_true_percent_damage(hp_percent: float, source_pos: Vector2 = Vector2.ZERO) -> void:
	if current_health <= 0.0 or spawn_invuln_timer > 0.0 or is_fusing:
		return
	take_damage(max_health * hp_percent, source_pos, true, 1.0)


func take_damage(amount: float, source_pos: Vector2 = Vector2.ZERO, _hit_weak_point: bool = false, knockback_mult: float = 1.0) -> void:
	if current_health <= 0.0 or spawn_invuln_timer > 0.0 or is_fusing:
		return
	current_health = maxf(0.0, current_health - amount)
	hit_flash_timer = 0.11

	if source_pos != Vector2.ZERO and knockback_mult > 0.01:
		var push_dir: Vector2 = (global_position - source_pos).normalized()
		if push_dir.length_squared() > 0.01:
			knockback_velocity = push_dir * (KNOCKBACK_FORCE * knockback_mult)

	if is_mini_slime:
		if current_state == State.ESPERA or current_state == State.PATRULLA:
			current_state = State.HUIDA
			hop_cooldown = maxf(hop_cooldown, 0.18)
	elif current_state == State.ESPERA or current_state == State.PATRULLA:
		current_state = State.ACECHO
		hop_cooldown = maxf(hop_cooldown, 0.40)

	if current_health <= 0.001:
		_handle_death()


func _handle_death() -> void:
	current_health = 0.0
	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if player and player.has_method("gain_mananita"):
		var mana_drop: float = 3.5 if is_mini_slime else (12.0 if is_giga_slime else 7.5)
		player.call("gain_mananita", mana_drop)

	# Si es un Giga Slime: genera su charco 1.4x (+40%) y suelta 2 slimes medianos (cada uno soltará 2 minis al morir)
	if is_giga_slime:
		_spawn_death_puddle()
		_spawn_giga_split_mediums()
	elif not is_mini_slime:
		_spawn_death_puddle()
		_spawn_mini_slimes()

	_spawn_healing_orb()
	slime_defeated.emit(self)
	queue_free()


func _spawn_death_puddle() -> void:
	if get_parent() == null or SLIME_PUDDLE_SCRIPT == null:
		return
	var puddle: Area2D = Area2D.new()
	puddle.set_script(SLIME_PUDDLE_SCRIPT)
	puddle.position = position
	var r_mult: float = GIGA_SLIME_PUDDLE_MULT if is_giga_slime else 1.0
	puddle.call("setup_puddle", int(variant), elevation_level, PUDDLE_LIFETIME_SECONDS, fused_variants.duplicate(), r_mult, elemental_potency, in_rey_slime_arena)
	get_parent().call_deferred("add_child", puddle)


## Al morir un Giga Slime, suelta 2 slimes medianos (cada uno configurado con 2 minis -> 4 minis totales si mueren ambos).
func _spawn_giga_split_mediums() -> void:
	if get_parent() == null:
		return
	var packed: PackedScene = load(SLIME_SCENE_PATH) as PackedScene
	if packed == null:
		return
	var spawned_meds: Array = []
	for idx in range(2):
		var med: SlimeLiquido_MobsP2 = packed.instantiate() as SlimeLiquido_MobsP2
		if med == null:
			continue
		var ang: float = (PI * float(idx)) + randf_range(-0.35, 0.35)
		med.position = position + Vector2.from_angle(ang) * 34.0
		med.configure_slime(variant, false, elevation_level, [], 2)
		med.spawn_invuln_timer = MINI_SPAWN_INVULN_DURATION
		med.fusion_cooldown_timer = 1.6
		med.collision_layer = collision_layer
		med.collision_mask = collision_mask
		med.z_index = z_index
		med.knockback_velocity = Vector2.from_angle(ang) * 120.0
		get_parent().call_deferred("add_child", med)
		spawned_meds.append(med)
	if not spawned_meds.is_empty():
		medium_slimes_spawned.emit(spawned_meds)


func _spawn_mini_slimes() -> void:
	if get_parent() == null:
		return
	var packed: PackedScene = load(SLIME_SCENE_PATH) as PackedScene
	if packed == null:
		return

	# Memoria de fusión y variantes:
	# - 2 medianos normales -> 2 + 2 = 4 minis
	# - Triple fusión -> suma proporcional de los 3 slimes fusionados
	# - Variante 3 + Variante 2 -> 3 + 2 = 5 minis
	var types_to_spawn: Array[int] = []
	for mem_entry: Dictionary in _get_effective_split_memory():
		var t_id: int = clampi(int(mem_entry.get("variant", int(variant))), 0, 2)
		var cnt: int = maxi(1, int(mem_entry.get("count", 2)))
		for _c in range(cnt):
			types_to_spawn.append(t_id)

	var total_minis: int = types_to_spawn.size()
	var spawned: Array = []
	for i in range(total_minis):
		var mini_slime: SlimeLiquido_MobsP2 = packed.instantiate() as SlimeLiquido_MobsP2
		if mini_slime == null:
			continue
		var ang: float = (TAU / float(maxi(1, total_minis))) * float(i) + randf_range(-0.35, 0.35)
		var off: Vector2 = Vector2.from_angle(ang) * 24.0
		var mini_var: SlimeVariant = types_to_spawn[i] as SlimeVariant
		mini_slime.position = position + off
		mini_slime.configure_slime(mini_var, true, elevation_level)
		mini_slime.spawn_invuln_timer = MINI_SPAWN_INVULN_DURATION
		mini_slime.collision_layer = collision_layer
		mini_slime.collision_mask = collision_mask
		mini_slime.z_index = z_index
		mini_slime.knockback_velocity = Vector2.from_angle(ang) * 145.0
		get_parent().call_deferred("add_child", mini_slime)
		spawned.append(mini_slime)

	if not spawned.is_empty():
		mini_slimes_spawned.emit(spawned)


func _spawn_healing_orb() -> void:
	var max_heal: float = (damage_inflicted_to_player * 0.5) * 0.70
	if max_heal <= 0.001 or ORBE_SCENE == null or get_parent() == null:
		return
	var orb: OrbeCuracion_MobsP2 = ORBE_SCENE.instantiate() as OrbeCuracion_MobsP2
	if orb:
		orb.position = position + Vector2(0.0, -6.0)
		orb.setup_from_enemy_damage(damage_inflicted_to_player * 0.70)
		get_parent().call_deferred("add_child", orb)


func _draw() -> void:
	var bar_w: float = 34.0 if is_mini_slime else 48.0
	var bar_h: float = 4.0 if is_mini_slime else 5.0
	var bar_y: float = -34.0 if is_mini_slime else -46.0
	var ratio: float = clampf(current_health / maxf(1.0, max_health), 0.0, 1.0)
	draw_rect(Rect2(Vector2(-bar_w * 0.5 - 1.0, bar_y - 1.0), Vector2(bar_w + 2.0, bar_h + 2.0)), Color(0.04, 0.04, 0.08, 0.9))

	var fill_col: Color
	match variant:
		SlimeVariant.MANA_DRAIN:
			fill_col = Color(0.68, 0.34, 1.0)
		SlimeVariant.ACID_POISON:
			fill_col = Color(0.42, 0.96, 0.32)
		_:
			fill_col = Color(0.45, 0.88, 1.0)
	draw_rect(Rect2(Vector2(-bar_w * 0.5, bar_y), Vector2(bar_w * ratio, bar_h)), fill_col)

	# Indicador visual de materiales combinados, variante x3 o Giga Slime
	var font_s: Font = ThemeDB.fallback_font
	if is_giga_slime and font_s:
		draw_string(font_s, Vector2(-46.0, bar_y - 6.0), "GIGA (200 HP)", HORIZONTAL_ALIGNMENT_CENTER, 92.0, 9, Color(1.0, 0.90, 0.45, 0.96))
	elif not is_mini_slime:
		var total_split: int = get_total_split_mini_count()
		if fused_variants.size() >= 2:
			var dot_spacing: float = 10.0
			var start_dx: float = -0.5 * dot_spacing * float(fused_variants.size() - 1)
			for f_idx in range(fused_variants.size()):
				var d_col: Color = _variant_color(fused_variants[f_idx])
				d_col.a = 1.0
				draw_circle(Vector2(start_dx + float(f_idx) * dot_spacing, bar_y - 7.0), 3.2, d_col)
				draw_arc(Vector2(0.0, -12.0), 26.0 + float(f_idx) * 4.5, wobble_time + float(f_idx) * 2.0, wobble_time + float(f_idx) * 2.0 + PI * 0.85, 14, Color(d_col.r, d_col.g, d_col.b, 0.72), 2.0)
		if is_triple_x9_all_three_types() and font_s:
			draw_string(font_s, Vector2(-52.0, bar_y - 14.0), "TRIPLE ×9", HORIZONTAL_ALIGNMENT_CENTER, 104.0, 9, Color(0.25, 0.98, 1.0, 0.98))
		elif elemental_potency >= 2 and font_s:
			draw_string(font_s, Vector2(-42.0, bar_y - 14.0), "POTENCIA ×2", HORIZONTAL_ALIGNMENT_CENTER, 84.0, 9, Color(1.0, 0.94, 0.44, 0.98))
		elif total_split >= 3 and font_s:
			draw_string(font_s, Vector2(-36.0, bar_y - 14.0), "×%d" % total_split, HORIZONTAL_ALIGNMENT_CENTER, 72.0, 9, Color(0.95, 0.96, 0.72, 0.94))

	if is_mini_slime:
		if can_fuse:
			var ring_r: float = 24.0 + 3.0 * sin(wobble_time * 2.5)
			draw_arc(Vector2(0.0, -8.0), ring_r, 0.0, TAU, 24, Color(fill_col.r, fill_col.g, fill_col.b, 0.72), 2.0)
		elif mini_survival_timer > 0.35:
			var fuse_prog: float = clampf(mini_survival_timer / MINI_FUSION_SURVIVE_TIME, 0.0, 1.0)
			draw_rect(Rect2(Vector2(-bar_w * 0.5, bar_y - 5.0), Vector2(bar_w * fuse_prog, 2.0)), Color(0.95, 0.92, 0.42, 0.80))

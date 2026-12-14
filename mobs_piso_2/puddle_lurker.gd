extends CharacterBody2D
class_name PuddleLurker_MobsP2

## Mob de los Charcos del Piso 2 (Estado Líquido)
## - Spawn limitado (~3 de cada 8 charcos, nunca en todos los charcos de una sala).
## - Totalmente sumergido: invulnerable (0 daño) y no detectable (colisión y visibilidad desactivadas).
## - Puede intercambiarse entre charcos cercanos (<= swap_max_range, nunca lejanos).
## - Cuando Rym se acerca a distancia corta/moderada, emerge con breve telegrafía y dispara un proyectil
##   de agua a presión de 5.0 de daño con cadencia estrictamente alterna: 3.0s -> 4.0s -> 3.0s -> 4.0s.

signal lurker_defeated(mob: PuddleLurker_MobsP2)
signal puddle_swapped(mob: PuddleLurker_MobsP2, new_puddle_index: int)
signal water_jet_fired(projectile: Area2D)

enum State {
	SUMERGIDO,
	INTERCAMBIO,
	EMERGIENDO,
	DISPARANDO,
	SUMERGIENDOSE
}

const WATER_JET_SCRIPT: GDScript = preload("res://mobs_piso_2/water_jet_projectile.gd")
const ORBE_SCENE: PackedScene = preload("res://mobs_piso_2/orbe_curacion.tscn")
const ATTACK_INTERVAL_A: float = 3.0
const ATTACK_INTERVAL_B: float = 4.0

@export var entity_rank: String = "Normal"
@export var max_health: float = 46.0
@export var attack_damage: float = 5.0
@export var projectile_speed: float = 430.0
@export var detect_range: float = 700.0 # x2.5 sobre los 280.0 px originales
@export var swap_max_range: float = 340.0
@export var telegraph_duration: float = 0.55
@export var exposed_duration: float = 0.80
@export var submerge_duration: float = 0.35
@export var swap_travel_duration: float = 0.40
@export var elevation_level: int = 0

var current_health: float = 46.0
var damage_inflicted_to_player: float = 0.0
var current_state: State = State.SUMERGIDO
var state_timer: float = 0.0
var next_attack_interval: float = ATTACK_INTERVAL_A
var use_four_second_next: bool = false
var aim_dir: Vector2 = Vector2.DOWN
var hit_flash_timer: float = 0.0
var anim_time: float = 0.0

var room_puddles: Array = [] # Array[Dictionary] compartido con la sala: {"pos", "radius", "occupied_by"}
var current_puddle_index: int = -1
var pending_swap_index: int = -1

var attack_cadence_timer: Timer = null
var swap_cooldown_timer: Timer = null

@onready var body_visual: Node2D = $BodyVisual
@onready var col_shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("puddle_lurkers")
	add_to_group("rank_normal")
	current_health = max_health

	attack_cadence_timer = Timer.new()
	attack_cadence_timer.name = "AttackCadenceTimer"
	attack_cadence_timer.one_shot = true
	attack_cadence_timer.timeout.connect(_on_attack_cadence_timeout)
	add_child(attack_cadence_timer)

	swap_cooldown_timer = Timer.new()
	swap_cooldown_timer.name = "SwapCooldownTimer"
	swap_cooldown_timer.one_shot = true
	swap_cooldown_timer.wait_time = 2.6
	add_child(swap_cooldown_timer)

	_enter_submerged_state(false)


func setup_lurker(puddles_ref: Array, start_idx: int, elev: int = 0) -> void:
	room_puddles = puddles_ref
	elevation_level = clampi(elev, 0, 1)
	z_index = 22 if elevation_level == 1 else 2
	if start_idx >= 0 and start_idx < room_puddles.size():
		current_puddle_index = start_idx
		var p_dict: Dictionary = room_puddles[start_idx] as Dictionary
		p_dict["occupied_by"] = self
		position = p_dict["pos"] as Vector2


func is_submerged() -> bool:
	return current_state == State.SUMERGIDO or current_state == State.INTERCAMBIO


func _set_detectable_and_solid(active: bool) -> void:
	var layer_bit: int = 1 if elevation_level == 0 else 2
	visible = active
	if active:
		if not is_in_group("enemies"):
			add_to_group("enemies")
		collision_layer = layer_bit
		collision_mask = layer_bit
		if col_shape:
			col_shape.disabled = false
	else:
		if is_in_group("enemies"):
			remove_from_group("enemies")
		collision_layer = 0
		collision_mask = 0
		if col_shape:
			col_shape.disabled = true


func _enter_submerged_state(allow_swap_soon: bool = true) -> void:
	current_state = State.SUMERGIDO
	state_timer = 0.0
	velocity = Vector2.ZERO
	_set_detectable_and_solid(false)
	if allow_swap_soon and swap_cooldown_timer != null:
		swap_cooldown_timer.start(randf_range(1.6, 2.8))


func _physics_process(delta: float) -> void:
	anim_time += delta
	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(0.0, hit_flash_timer - delta)

	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	var valid_player: bool = (
		player != null
		and is_instance_valid(player)
		and player.get("is_dead") != true
		and int(player.get("current_elevation")) == elevation_level
	)

	match current_state:
		State.SUMERGIDO:
			_process_sumergido(player if valid_player else null)
		State.INTERCAMBIO:
			_process_intercambio(delta)
		State.EMERGIENDO:
			_process_emergiendo(delta, player if valid_player else null)
		State.DISPARANDO:
			_process_disparando(delta)
		State.SUMERGIENDOSE:
			_process_sumergiendose(delta)

	_update_visuals()
	if visible:
		queue_redraw()


func _process_sumergido(player: Node2D) -> void:
	if player == null:
		if attack_cadence_timer != null and not attack_cadence_timer.is_stopped():
			attack_cadence_timer.stop()
		return

	var dist: float = global_position.distance_to(player.global_position)
	if dist <= detect_range:
		if attack_cadence_timer != null and attack_cadence_timer.is_stopped():
			var interval: float = ATTACK_INTERVAL_B if use_four_second_next else ATTACK_INTERVAL_A
			next_attack_interval = interval
			attack_cadence_timer.start(interval)
	else:
		if attack_cadence_timer != null and not attack_cadence_timer.is_stopped():
			attack_cadence_timer.stop()
		# Si Rym está cerca de otro charco cercano (<= swap_max_range), intenta intercambiarse silenciosamente
		if swap_cooldown_timer != null and swap_cooldown_timer.is_stopped():
			_try_swap_to_nearby_puddle(player)


func _on_attack_cadence_timeout() -> void:
	if current_state != State.SUMERGIDO or current_health <= 0.0:
		return
	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if player == null or not is_instance_valid(player) or player.get("is_dead") == true:
		return
	if int(player.get("current_elevation")) != elevation_level:
		return
	if global_position.distance_to(player.global_position) > detect_range * 1.18:
		return

	# Alternancia estricta de cadencia: 3.0s -> 4.0s -> 3.0s -> 4.0s...
	use_four_second_next = not use_four_second_next
	var to_p: Vector2 = player.global_position - global_position
	aim_dir = to_p.normalized() if to_p.length_squared() > 1.0 else Vector2.DOWN

	current_state = State.EMERGIENDO
	state_timer = telegraph_duration
	_set_detectable_and_solid(true)


func _process_emergiendo(delta: float, player: Node2D) -> void:
	state_timer -= delta
	if player != null and state_timer > 0.14:
		var to_p: Vector2 = player.global_position - global_position
		if to_p.length_squared() > 1.0:
			aim_dir = to_p.normalized()
	if state_timer <= 0.0:
		_fire_water_jet()
		current_state = State.DISPARANDO
		state_timer = exposed_duration


func _fire_water_jet() -> void:
	if get_parent() == null or WATER_JET_SCRIPT == null:
		return
	var proj: Area2D = Area2D.new()
	proj.set_script(WATER_JET_SCRIPT)
	proj.position = position + aim_dir * 20.0 + Vector2(0.0, -10.0)
	proj.call("setup_projectile", aim_dir, attack_damage, projectile_speed, elevation_level, self)
	get_parent().add_child(proj)
	water_jet_fired.emit(proj)


func _process_disparando(delta: float) -> void:
	state_timer -= delta
	if state_timer <= 0.0:
		current_state = State.SUMERGIENDOSE
		state_timer = submerge_duration


func _process_sumergiendose(delta: float) -> void:
	state_timer -= delta
	if state_timer <= 0.0:
		var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
		_enter_submerged_state(true)
		# Tras sumergirse, puede cambiar a otro charco cercano (<= swap_max_range)
		if randf() < 0.65:
			_try_swap_to_nearby_puddle(player)


func _try_swap_to_nearby_puddle(player: Node2D) -> bool:
	if room_puddles.size() <= 1 or current_puddle_index < 0:
		return false
	var candidates: Array[int] = []
	for idx in range(room_puddles.size()):
		if idx == current_puddle_index:
			continue
		var p_dict: Dictionary = room_puddles[idx] as Dictionary
		var occ = p_dict.get("occupied_by")
		if occ != null and is_instance_valid(occ):
			continue
		var p_pos: Vector2 = p_dict["pos"] as Vector2
		if position.distance_to(p_pos) <= swap_max_range:
			candidates.append(idx)

	if candidates.is_empty():
		if swap_cooldown_timer != null:
			swap_cooldown_timer.start(2.2)
		return false

	# Preferir un charco cercano a Rym si existe dentro del alcance de intercambio
	var chosen_idx: int = candidates[randi() % candidates.size()]
	if player != null and is_instance_valid(player):
		var best_dist: float = INF
		for c_idx: int in candidates:
			var c_pos: Vector2 = (room_puddles[c_idx] as Dictionary)["pos"] as Vector2
			var d_p: float = c_pos.distance_to(player.global_position)
			if d_p < best_dist:
				best_dist = d_p
				chosen_idx = c_idx

	# Liberar charco actual y reservar el destino
	var old_dict: Dictionary = room_puddles[current_puddle_index] as Dictionary
	if old_dict.get("occupied_by") == self:
		old_dict["occupied_by"] = null
	var new_dict: Dictionary = room_puddles[chosen_idx] as Dictionary
	new_dict["occupied_by"] = self

	pending_swap_index = chosen_idx
	current_state = State.INTERCAMBIO
	state_timer = swap_travel_duration
	_set_detectable_and_solid(false)
	if attack_cadence_timer != null and not attack_cadence_timer.is_stopped():
		attack_cadence_timer.stop()
	return true


func _process_intercambio(delta: float) -> void:
	state_timer -= delta
	if state_timer <= 0.0:
		if pending_swap_index >= 0 and pending_swap_index < room_puddles.size():
			current_puddle_index = pending_swap_index
			position = (room_puddles[current_puddle_index] as Dictionary)["pos"] as Vector2
			puddle_swapped.emit(self, current_puddle_index)
		pending_swap_index = -1
		_enter_submerged_state(true)


func apply_repulsion(_source_pos: Vector2, _force_mult: float = 1.0) -> void:
	# Anclado al charco mientras está emergido; invulnerable sumergido
	pass


func apply_true_percent_damage(hp_percent: float, source_pos: Vector2 = Vector2.ZERO) -> void:
	if is_submerged() or current_health <= 0.0:
		return
	take_damage(max_health * hp_percent, source_pos, true, 0.0)


func take_damage(amount: float, _source_pos: Vector2 = Vector2.ZERO, _hit_weak_point: bool = false, _knockback_mult: float = 1.0) -> void:
	if is_submerged() or current_health <= 0.0:
		return
	current_health = maxf(0.0, current_health - amount)
	hit_flash_timer = 0.12
	if current_health <= 0.001:
		_handle_death()


func _handle_death() -> void:
	current_health = 0.0
	_release_puddle_claim()
	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if player and player.has_method("gain_mananita"):
		player.call("gain_mananita", 6.0)
	_spawn_healing_orb()
	lurker_defeated.emit(self)
	queue_free()


func _exit_tree() -> void:
	_release_puddle_claim()


func _release_puddle_claim() -> void:
	if current_puddle_index >= 0 and current_puddle_index < room_puddles.size():
		var p_dict: Dictionary = room_puddles[current_puddle_index] as Dictionary
		if p_dict.get("occupied_by") == self:
			p_dict["occupied_by"] = null
	if pending_swap_index >= 0 and pending_swap_index < room_puddles.size():
		var p2: Dictionary = room_puddles[pending_swap_index] as Dictionary
		if p2.get("occupied_by") == self:
			p2["occupied_by"] = null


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
	if body_visual == null or not visible:
		return
	if hit_flash_timer > 0.0:
		body_visual.modulate = Color(1.9, 1.9, 2.0, 1.0)
	else:
		body_visual.modulate = Color.WHITE

	if current_state == State.EMERGIENDO:
		var prog: float = clampf(1.0 - (state_timer / maxf(0.05, telegraph_duration)), 0.0, 1.0)
		body_visual.scale = Vector2(lerpf(0.55, 1.05, prog), lerpf(0.25, 1.12, prog))
		body_visual.position.y = lerpf(8.0, -2.0, prog)
	elif current_state == State.DISPARANDO:
		body_visual.scale = Vector2(1.0 + 0.05 * sin(anim_time * 16.0), 1.0 - 0.05 * sin(anim_time * 16.0))
		body_visual.position.y = 0.0
	elif current_state == State.SUMERGIENDOSE:
		var prog: float = clampf(state_timer / maxf(0.05, submerge_duration), 0.0, 1.0)
		body_visual.scale = Vector2(lerpf(0.45, 1.0, prog), lerpf(0.20, 1.0, prog))
		body_visual.position.y = lerpf(10.0, 0.0, prog)


func _draw() -> void:
	if not visible:
		return
	# Ondas de agua alrededor al emerger o sumergirse
	var ripple_r: float = 24.0 + 6.0 * sin(anim_time * 10.0)
	draw_arc(Vector2(0.0, 2.0), ripple_r, 0.0, TAU, 24, Color(0.56, 0.92, 1.0, 0.72), 2.2)

	# Telegrafía clara del chorro de agua a presión
	if current_state == State.EMERGIENDO:
		var prog: float = clampf(1.0 - (state_timer / maxf(0.05, telegraph_duration)), 0.0, 1.0)
		var start_p: Vector2 = Vector2(0.0, -10.0)
		var end_p: Vector2 = start_p + aim_dir * lerpf(40.0, 170.0, prog)
		draw_line(start_p, end_p, Color(0.32, 0.88, 1.0, 0.35 + 0.55 * prog), 2.5 + 2.5 * prog)
		draw_circle(start_p + aim_dir * 16.0, 4.0 + 4.0 * prog, Color(0.84, 0.98, 1.0, 0.9))

	# Barra de vida visible únicamente cuando emerge del charco
	var bar_w: float = 40.0
	var bar_h: float = 4.0
	var bar_y: float = -42.0
	var ratio: float = clampf(current_health / maxf(1.0, max_health), 0.0, 1.0)
	draw_rect(Rect2(Vector2(-bar_w * 0.5 - 1.0, bar_y - 1.0), Vector2(bar_w + 2.0, bar_h + 2.0)), Color(0.04, 0.06, 0.12, 0.9))
	draw_rect(Rect2(Vector2(-bar_w * 0.5, bar_y), Vector2(bar_w * ratio, bar_h)), Color(0.24, 0.84, 1.0, 1.0))

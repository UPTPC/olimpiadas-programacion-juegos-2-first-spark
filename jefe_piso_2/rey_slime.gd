extends CharacterBody2D

## Jefe Secreto: Rey Slime (Piso 2 / Evento de Fusión Alquímica)
## - Escala: 2.5x el tamaño del Giga Slime (ancho ~192.5 px, alto ~144.4 px, colisión 70 px, impacto 110 px).
## - Apariencia: Azul cian brillante/cristalino Color(0.08, 0.88, 1.0) con núcleo translúcido y
##   coronita dorada tosca/humilde estilo Terraria arriba que rebota y se inclina al saltar.
## - Stats: 500.0 HP | 15.0 HP de daño de contacto / aplastamiento.
## - Mecánicas:
##   1. Deja charcos pequeños/medianos al caminar/pisar (Veneno, Ralentización, Drenaje de Maná y variantes ×2).
##   2. Invoca periódicamente slimes de cualquier tipo, tamaño y fusión (minis, medianos, duales, triples, Giga Slimes),
##      EXCLUYENDO estrictamente al monstruo de petróleo (Sloog), y marcados con in_rey_slime_arena = true
##      para impedir que se fusionen entre sí o formen otro Rey Slime.

signal boss_defeated(boss: Node2D)
signal slime_minion_summoned(minion: Node2D)

enum State {
	MARCHA,
	PREPARAR_SALTO,
	SALTO_APLASTANTE,
	ATERRIZAJE,
	INVOCAR_SLIMES
}

const SLIME_SCENE: PackedScene = preload("res://jefe_piso_2/slime_liquido.tscn")
const SLIME_PUDDLE_SCRIPT: GDScript = preload("res://jefe_piso_2/slime_puddle.gd")
const ORBE_SCENE: PackedScene = preload("res://jefe_piso_2/orbe_curacion.tscn")

# Dimensiones exactas = 2.5x Giga Slime (Giga = 1.75x mediano -> 4.375x mediano)
const BODY_HALF_WIDTH: float = 96.25
const BODY_HEIGHT: float = 144.4
const CRUSH_HIT_RADIUS: float = 110.0
const CONTACT_HIT_COOLDOWN: float = 0.80
const KNOCKBACK_RESIST_FORCE: float = 48.0

const STEP_PUDDLE_INTERVAL: float = 1.12
const MAX_STEP_PUDDLES: int = 12
const STEP_PUDDLE_LIFETIME: float = 9.0
const POTENCY_X2_CHANCE: float = 0.36

const SUMMON_COOLDOWN_BASE: float = 5.2
const MAX_SUMMONED_SLIMES: int = 8

@export var entity_rank: String = "Épico"
@export var boss_title: String = "REY SLIME — SOBERANO CIAN"
@export var max_health: float = 500.0
@export var attack_damage: float = 15.0
@export var walk_speed: float = 88.0
@export var hop_speed: float = 345.0
@export var hop_duration: float = 0.58
@export var elevation_level: int = 0
@export var arena_center: Vector2 = Vector2.ZERO
@export var arena_half_extents: Vector2 = Vector2(660.0, 480.0)

var current_health: float = 500.0
var damage_inflicted_to_player: float = 0.0
var current_state: State = State.MARCHA
var state_timer: float = 2.2
var hop_cooldown: float = 2.1
var summon_cooldown: float = 3.2
var step_puddle_timer: float = 0.55
var step_element_cycle: int = 0
var contact_cd_timer: float = 0.0
var hit_flash_timer: float = 0.0
var wobble_time: float = 0.0
var facing_direction: Vector2 = Vector2.DOWN
var facing_dir: Vector2 = Vector2.DOWN
var hop_dir: Vector2 = Vector2.DOWN
var has_crushed_this_hop: bool = false
var knockback_velocity: Vector2 = Vector2.ZERO

# Física visual del gel y de la coronita humilde estilo Terraria
var gel_squish: Vector2 = Vector2.ONE
var gel_lift_y: float = 0.0
var crown_offset_y: float = 0.0
var crown_vel_y: float = 0.0
var crown_tilt: float = 0.0

# Entrada aérea desde lo alto de la Sala Especial + ondas gelatinosas al impactar
var is_intro_dropping: bool = false
var intro_drop_timer: float = 0.0
var intro_drop_duration: float = 0.72
var intro_shockwave_timer: float = 0.0
const INTRO_SHOCKWAVE_DURATION: float = 0.68

var active_step_puddles: Array[Node2D] = []
var summoned_slimes: Array[Node2D] = []

# HUD superior dedicado de Jefe
var boss_hud_layer: CanvasLayer = null
var boss_hud_fill: ColorRect = null
var boss_hud_label: Label = null

@onready var body_visual: Node2D = $BodyVisual
@onready var hurtbox_area: Area2D = $BossHurtbox


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("boss")
	add_to_group("rank_epico")
	add_to_group("rey_slime")
	current_health = max_health
	if arena_center == Vector2.ZERO:
		arena_center = global_position
	if hurtbox_area != null:
		hurtbox_area.add_to_group("boss_hurtbox")
	_build_boss_top_hud()
	queue_redraw()


## Inicia la caída colosal del Rey Slime desde el techo de la Sala Especial con impacto de ondas gelatinosas.
func start_sky_drop_intro(duration: float = 0.72) -> void:
	is_intro_dropping = true
	intro_drop_duration = maxf(0.25, duration)
	intro_drop_timer = intro_drop_duration
	gel_lift_y = -780.0
	gel_squish = Vector2(0.82, 1.26)
	crown_offset_y = -14.0
	velocity = Vector2.ZERO
	queue_redraw()


func _exit_tree() -> void:
	if boss_hud_layer != null and is_instance_valid(boss_hud_layer):
		boss_hud_layer.queue_free()


func _build_boss_top_hud() -> void:
	boss_hud_layer = CanvasLayer.new()
	boss_hud_layer.name = "ReySlimeBossHUD"
	boss_hud_layer.layer = 18
	add_child(boss_hud_layer)

	var panel: ColorRect = ColorRect.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.offset_left = -270.0
	panel.offset_right = 270.0
	panel.offset_top = 50.0
	panel.offset_bottom = 96.0
	panel.color = Color(0.03, 0.09, 0.14, 0.88)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_hud_layer.add_child(panel)

	var top_rim: ColorRect = ColorRect.new()
	top_rim.offset_right = 540.0
	top_rim.offset_bottom = 2.0
	top_rim.color = Color(0.08, 0.88, 1.0, 0.96)
	top_rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(top_rim)

	boss_hud_label = Label.new()
	boss_hud_label.offset_left = 12.0
	boss_hud_label.offset_top = 4.0
	boss_hud_label.offset_right = 528.0
	boss_hud_label.offset_bottom = 22.0
	boss_hud_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_hud_label.add_theme_font_size_override("font_size", 12)
	boss_hud_label.add_theme_color_override("font_color", Color(0.62, 0.98, 1.0, 1.0))
	boss_hud_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(boss_hud_label)

	var bar_bg: ColorRect = ColorRect.new()
	bar_bg.offset_left = 20.0
	bar_bg.offset_top = 26.0
	bar_bg.offset_right = 520.0
	bar_bg.offset_bottom = 40.0
	bar_bg.color = Color(0.05, 0.14, 0.20, 1.0)
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(bar_bg)

	boss_hud_fill = ColorRect.new()
	boss_hud_fill.offset_left = 20.0
	boss_hud_fill.offset_top = 26.0
	boss_hud_fill.offset_right = 520.0
	boss_hud_fill.offset_bottom = 40.0
	boss_hud_fill.color = Color(0.08, 0.88, 1.0, 1.0)
	boss_hud_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(boss_hud_fill)
	_refresh_boss_hud()


func _refresh_boss_hud() -> void:
	var ratio: float = clampf(current_health / maxf(1.0, max_health), 0.0, 1.0)
	if boss_hud_label != null:
		boss_hud_label.text = "👑 %s  —  %d / %d HP" % [boss_title, int(ceil(current_health)), int(round(max_health))]
	if boss_hud_fill != null:
		boss_hud_fill.size.x = 500.0 * ratio
		boss_hud_fill.color = Color(0.75, 1.0, 1.0, 1.0) if hit_flash_timer > 0.0 else Color(0.08, 0.88, 1.0, 1.0)


func _physics_process(delta: float) -> void:
	wobble_time += delta * 2.9
	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
	if intro_shockwave_timer > 0.0:
		intro_shockwave_timer = maxf(0.0, intro_shockwave_timer - delta)

	if is_intro_dropping:
		intro_drop_timer = maxf(0.0, intro_drop_timer - delta)
		var prog: float = clampf(1.0 - (intro_drop_timer / intro_drop_duration), 0.0, 1.0)
		var fall_curve: float = prog * prog
		gel_lift_y = lerpf(-780.0, 0.0, fall_curve)
		gel_squish = Vector2(0.82, 1.26)
		crown_offset_y = -12.0
		velocity = Vector2.ZERO
		if intro_drop_timer <= 0.0:
			is_intro_dropping = false
			gel_lift_y = 10.0
			gel_squish = Vector2(1.36, 0.66)
			crown_vel_y = -135.0
			intro_shockwave_timer = INTRO_SHOCKWAVE_DURATION
			current_state = State.ATERRIZAJE
			state_timer = 0.42
			hop_cooldown = 1.75
			summon_cooldown = 2.8
			var p_land: Node2D = get_tree().get_first_node_in_group("player") as Node2D
			if p_land != null and p_land.has_method("add_camera_shake"):
				p_land.call("add_camera_shake", 5.4)
		_refresh_boss_hud()
		queue_redraw()
		return

	if contact_cd_timer > 0.0:
		contact_cd_timer = maxf(0.0, contact_cd_timer - delta)
	if hop_cooldown > 0.0:
		hop_cooldown = maxf(0.0, hop_cooldown - delta)
	if summon_cooldown > 0.0:
		summon_cooldown = maxf(0.0, summon_cooldown - delta)

	_prune_lists()

	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	var valid_p: Node2D = null
	if player != null and is_instance_valid(player) and player.get("is_dead") != true:
		valid_p = player

	match current_state:
		State.MARCHA:
			_process_marcha(delta, valid_p)
		State.PREPARAR_SALTO:
			_process_preparar_salto(delta, valid_p)
		State.SALTO_APLASTANTE:
			_process_salto_aplastante(delta, valid_p)
		State.ATERRIZAJE:
			_process_aterrizaje(delta, valid_p)
		State.INVOCAR_SLIMES:
			_process_invocar_slimes(delta)

	# Daño de contacto / aplastamiento continuo (15.0 HP)
	if valid_p != null and contact_cd_timer <= 0.0 and current_state != State.SALTO_APLASTANTE:
		if global_position.distance_to(valid_p.global_position) <= CRUSH_HIT_RADIUS * 0.88:
			_inflict_crush_damage(valid_p, 2.8)

	if knockback_velocity.length_squared() > 0.5:
		velocity += knockback_velocity
		knockback_velocity = knockback_velocity.lerp(Vector2.ZERO, 11.0 * delta)
	else:
		knockback_velocity = Vector2.ZERO

	velocity = velocity.limit_length(520.0)
	move_and_slide()

	_update_gel_and_crown_physics(delta)
	_refresh_boss_hud()
	queue_redraw()


func _process_marcha(delta: float, player: Node2D) -> void:
	if player == null:
		velocity = velocity.move_toward(Vector2.ZERO, 400.0 * delta)
		return

	var to_p: Vector2 = player.global_position - global_position
	var dist: float = to_p.length()
	if dist > 6.0:
		facing_direction = to_p.normalized()
		facing_dir = facing_direction
		velocity = velocity.move_toward(facing_direction * walk_speed, 540.0 * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, 480.0 * delta)

	# Al caminar/pisar deja charcos pequeños/medianos alquímicos (no charcos gigantes por salto)
	if velocity.length() > 18.0:
		step_puddle_timer -= delta
		if step_puddle_timer <= 0.0:
			step_puddle_timer = STEP_PUDDLE_INTERVAL
			_spawn_step_alchemical_puddle()

	if summon_cooldown <= 0.0 and summoned_slimes.size() < MAX_SUMMONED_SLIMES:
		current_state = State.INVOCAR_SLIMES
		state_timer = 0.52
		velocity = Vector2.ZERO
		return

	if hop_cooldown <= 0.0 and dist >= 95.0:
		current_state = State.PREPARAR_SALTO
		state_timer = 0.48
		hop_dir = facing_direction
		velocity = Vector2.ZERO


func _process_preparar_salto(delta: float, player: Node2D) -> void:
	velocity = Vector2.ZERO
	state_timer -= delta
	if player != null and state_timer > 0.12:
		var d: Vector2 = player.global_position - global_position
		if d.length_squared() > 9.0:
			hop_dir = d.normalized()
			facing_direction = hop_dir
			facing_dir = hop_dir
	if state_timer <= 0.0:
		current_state = State.SALTO_APLASTANTE
		state_timer = hop_duration
		has_crushed_this_hop = false


func _process_salto_aplastante(delta: float, player: Node2D) -> void:
	state_timer -= delta
	velocity = hop_dir * hop_speed

	if not has_crushed_this_hop and state_timer <= hop_duration * 0.45 and player != null:
		if global_position.distance_to(player.global_position) <= CRUSH_HIT_RADIUS:
			if _inflict_crush_damage(player, 4.5):
				has_crushed_this_hop = true

	if state_timer <= 0.0 or is_on_wall():
		velocity = Vector2.ZERO
		current_state = State.ATERRIZAJE
		state_timer = 0.38
		hop_cooldown = randf_range(1.85, 2.55)
		crown_vel_y = -95.0
		if player != null and player.has_method("add_camera_shake"):
			player.call("add_camera_shake", 3.2)
		if not has_crushed_this_hop and player != null and global_position.distance_to(player.global_position) <= CRUSH_HIT_RADIUS:
			_inflict_crush_damage(player, 4.5)


func _process_aterrizaje(delta: float, _player: Node2D) -> void:
	velocity = Vector2.ZERO
	state_timer -= delta
	if state_timer <= 0.0:
		current_state = State.MARCHA


func _process_invocar_slimes(delta: float) -> void:
	velocity = Vector2.ZERO
	state_timer -= delta
	if state_timer <= 0.0:
		_summon_slime_wave()
		summon_cooldown = SUMMON_COOLDOWN_BASE
		current_state = State.MARCHA


func _inflict_crush_damage(player: Node2D, shake: float) -> bool:
	if player == null or not player.has_method("take_damage"):
		return false
	var inflicted: float = float(player.call("take_damage", attack_damage, global_position))
	if inflicted > 0.0:
		contact_cd_timer = CONTACT_HIT_COOLDOWN
		damage_inflicted_to_player += inflicted
		if shake > 0.0 and player.has_method("add_camera_shake"):
			player.call("add_camera_shake", shake)
		return true
	return false


## Deja charcos pequeños/medianos elementales al caminar/pisar (incluyendo variantes potenciadas ×2)
func _spawn_step_alchemical_puddle() -> void:
	if get_parent() == null or SLIME_PUDDLE_SCRIPT == null:
		return
	if active_step_puddles.size() >= MAX_STEP_PUDDLES:
		var oldest: Node2D = active_step_puddles.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()

	var elem_id: int = step_element_cycle % 3
	step_element_cycle += 1
	var potency: int = 2 if randf() < POTENCY_X2_CHANCE else 1
	var r_mult: float = randf_range(0.68, 0.94) # Charco pequeño/mediano de pisada (nunca charco gigante)
	var foot_jitter: Vector2 = Vector2(randf_range(-24.0, 24.0), randf_range(-12.0, 14.0))

	var puddle: Area2D = Area2D.new()
	puddle.set_script(SLIME_PUDDLE_SCRIPT)
	puddle.position = position + foot_jitter
	puddle.call("setup_puddle", elem_id, elevation_level, STEP_PUDDLE_LIFETIME, [elem_id], r_mult, potency, true)
	get_parent().add_child(puddle)
	active_step_puddles.append(puddle)


## Invoca slimes de cualquier tipo, tamaño y fusión elemental (minis, medianos, duales, triples, Giga Slimes),
## EXCLUYENDO estrictamente al monstruo de petróleo (Sloog), y deshabilitando su fusión hacia otro Rey Slime.
func _summon_slime_wave() -> void:
	if get_parent() == null or SLIME_SCENE == null:
		return
	var slots_avail: int = MAX_SUMMONED_SLIMES - summoned_slimes.size()
	if slots_avail <= 0:
		return

	var has_active_giga: bool = false
	for s_existing: Node2D in summoned_slimes:
		if is_instance_valid(s_existing) and s_existing.get("is_giga_slime") == true:
			has_active_giga = true
			break

	var spawn_count: int = mini(slots_avail, randi_range(1, 2))
	for i in range(spawn_count):
		var sl: Node2D = SLIME_SCENE.instantiate() as Node2D
		if sl == null:
			continue
		var ang: float = randf() * TAU
		var raw_pos: Vector2 = position + Vector2.from_angle(ang) * randf_range(125.0, 185.0)
		raw_pos.x = clampf(raw_pos.x, arena_center.x - arena_half_extents.x, arena_center.x + arena_half_extents.x)
		raw_pos.y = clampf(raw_pos.y, arena_center.y - arena_half_extents.y, arena_center.y + arena_half_extents.y)
		sl.position = raw_pos
		sl.set("in_rey_slime_arena", true)

		var roll: float = randf()
		var base_elem: int = randi() % 3
		if roll < 0.28:
			# Mini-Slime
			sl.call("configure_slime", base_elem, true, elevation_level)
		elif roll < 0.60:
			# Slime Mediano (normal o ×3 crías)
			var sp_ovr: int = 3 if randf() < 0.35 else 2
			sl.call("configure_slime", base_elem, false, elevation_level, [base_elem], sp_ovr)
		elif roll < 0.80:
			# Slime Fusión Dual
			var second_elem: int = (base_elem + 1 + (randi() % 2)) % 3
			sl.call("configure_slime", base_elem, false, elevation_level, [base_elem, second_elem])
			sl.set("is_big_fusion_slime", true)
		elif roll < 0.92 or has_active_giga:
			# Slime Fusión Triple
			sl.call("configure_slime", base_elem, false, elevation_level, [0, 1, 2])
			sl.set("is_big_fusion_slime", true)
		else:
			# Giga Slime de cualquier color
			sl.call("configure_giga_slime", base_elem, elevation_level, 1.0)
			has_active_giga = true

		sl.set("in_rey_slime_arena", true)
		sl.set("spawn_invuln_timer", 0.45)
		get_parent().add_child(sl)
		summoned_slimes.append(sl)
		slime_minion_summoned.emit(sl)


func _prune_lists() -> void:
	for i in range(active_step_puddles.size() - 1, -1, -1):
		if not is_instance_valid(active_step_puddles[i]) or active_step_puddles[i].is_queued_for_deletion():
			active_step_puddles.remove_at(i)
	for j in range(summoned_slimes.size() - 1, -1, -1):
		if not is_instance_valid(summoned_slimes[j]) or summoned_slimes[j].is_queued_for_deletion():
			summoned_slimes.remove_at(j)


func _update_gel_and_crown_physics(delta: float) -> void:
	var target_squish: Vector2 = Vector2.ONE
	var target_lift: float = 0.0
	var target_tilt: float = sin(wobble_time * 1.4) * 0.06

	match current_state:
		State.PREPARAR_SALTO:
			target_squish = Vector2(1.20, 0.78)
			target_lift = 6.0
			target_tilt = -0.14 * signf(hop_dir.x if absf(hop_dir.x) > 0.05 else 1.0)
		State.SALTO_APLASTANTE:
			var prog: float = clampf(1.0 - (state_timer / maxf(0.05, hop_duration)), 0.0, 1.0)
			var arc: float = sin(prog * PI)
			target_squish = Vector2(lerpf(1.0, 0.84, arc), lerpf(1.0, 1.22, arc))
			target_lift = -arc * 58.0
			target_tilt = clampf(hop_dir.x * 0.26, -0.26, 0.26)
		State.ATERRIZAJE:
			target_squish = Vector2(1.24, 0.75)
			target_lift = 8.0
			target_tilt = sin(wobble_time * 9.0) * 0.18
		State.INVOCAR_SLIMES:
			var pulse_s: float = sin(wobble_time * 8.0) * 0.10
			target_squish = Vector2(1.08 + pulse_s, 0.92 - pulse_s)
		_:
			var sq: float = sin(wobble_time) * 0.055
			target_squish = Vector2(1.0 + sq, 1.0 - sq)
			target_tilt = clampf(velocity.x * 0.0014, -0.15, 0.15) + sin(wobble_time * 1.3) * 0.05

	gel_squish = gel_squish.lerp(target_squish, clampf(12.0 * delta, 0.0, 1.0))
	gel_lift_y = lerpf(gel_lift_y, target_lift, clampf(14.0 * delta, 0.0, 1.0))

	# Resorte suave para que la coronita dorada rebote con inercia sobre el domo gelatinoso
	crown_vel_y += (-crown_offset_y * 65.0 - crown_vel_y * 7.5) * delta
	crown_offset_y = clampf(crown_offset_y + crown_vel_y * delta, -18.0, 12.0)
	crown_tilt = lerpf(crown_tilt, target_tilt, clampf(9.0 * delta, 0.0, 1.0))


func is_weak_point_hit_by_area(_attack_area: Area2D) -> bool:
	return false


func apply_repulsion(source_pos: Vector2, force_mult: float = 1.5) -> void:
	var push_dir: Vector2 = (global_position - source_pos).normalized()
	if push_dir.length_squared() < 0.01:
		push_dir = -facing_direction
	knockback_velocity = push_dir * (KNOCKBACK_RESIST_FORCE * force_mult * 0.5)


func apply_true_percent_damage(hp_percent: float, source_pos: Vector2 = Vector2.ZERO) -> void:
	if current_health <= 0.0:
		return
	take_damage(max_health * clampf(hp_percent, 0.0, 0.18), source_pos, true, 1.0)


func take_damage(amount: float, source_pos: Vector2 = Vector2.ZERO, _hit_weak_point: bool = false, knockback_mult: float = 1.0) -> void:
	if current_health <= 0.0 or is_intro_dropping:
		return
	current_health = maxf(0.0, current_health - amount)
	hit_flash_timer = 0.11
	crown_vel_y = -55.0

	if source_pos != Vector2.ZERO and knockback_mult > 0.01 and current_state != State.SALTO_APLASTANTE:
		var push_dir: Vector2 = (global_position - source_pos).normalized()
		if push_dir.length_squared() > 0.01:
			knockback_velocity = push_dir * (KNOCKBACK_RESIST_FORCE * knockback_mult)

	_refresh_boss_hud()
	if current_health <= 0.001:
		_handle_death()


func _handle_death() -> void:
	current_health = 0.0
	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if player != null and player.has_method("gain_mananita"):
		player.call("gain_mananita", 25.0)
	if damage_inflicted_to_player > 0.01 and ORBE_SCENE != null and get_parent() != null:
		var orb: Node2D = ORBE_SCENE.instantiate() as Node2D
		if orb != null:
			orb.position = position
			orb.call("setup_from_enemy_damage", damage_inflicted_to_player)
			get_parent().call_deferred("add_child", orb)
	boss_defeated.emit(self)
	queue_free()


func _build_dome_polygon(half_w: float, height: float, y_shift: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	var segs: int = 26
	for i in range(segs + 1):
		var t: float = float(i) / float(segs)
		var ang: float = PI * t # PI -> 0 (izquierda a derecha pasando por arriba)
		var x: float = -cos(ang) * half_w * gel_squish.x
		var y: float = -sin(ang) * height * gel_squish.y + y_shift
		pts.append(Vector2(x, y))
	# Base redondeada gelatinosa
	pts.append(Vector2(half_w * 0.86 * gel_squish.x, 12.0 * gel_squish.y + y_shift))
	pts.append(Vector2(0.0, 16.0 * gel_squish.y + y_shift))
	pts.append(Vector2(-half_w * 0.86 * gel_squish.x, 12.0 * gel_squish.y + y_shift))
	return pts


func _draw() -> void:
	# 0. Ondas de impacto gelatinosas cian al aterrizar desde lo alto
	if intro_shockwave_timer > 0.0:
		var sw_prog: float = clampf(1.0 - (intro_shockwave_timer / INTRO_SHOCKWAVE_DURATION), 0.0, 1.0)
		var sw_alpha: float = (1.0 - sw_prog) * 0.88
		for ring_i in range(3):
			var r_t: float = clampf(sw_prog * 1.25 - float(ring_i) * 0.16, 0.0, 1.0)
			if r_t > 0.01:
				var rad_sw: float = lerpf(72.0, 295.0, r_t)
				draw_arc(Vector2.ZERO, rad_sw, 0.0, TAU, 48, Color(0.16, 0.94, 1.0, sw_alpha * (1.0 - float(ring_i) * 0.24)), 5.0 - float(ring_i) * 1.1)

	# 1. Sombra colosal en el suelo (crece conforme cae desde el techo)
	var shadow_scale: float = 1.0
	if is_intro_dropping:
		shadow_scale = clampf(1.0 - (absf(gel_lift_y) / 780.0) * 0.72, 0.28, 1.0)
	var sh_pts: PackedVector2Array = PackedVector2Array()
	var sh_rx: float = BODY_HALF_WIDTH * 1.02 * shadow_scale
	var sh_ry: float = 28.0 * shadow_scale
	for i in range(24):
		var a: float = (TAU / 24.0) * float(i)
		sh_pts.append(Vector2(cos(a) * sh_rx, sin(a) * sh_ry))
	draw_colored_polygon(sh_pts, Color(0.0, 0.04, 0.08, 0.44 * shadow_scale))

	# Estelas verticales de aire durante la caída inicial
	if is_intro_dropping:
		for w_i in range(5):
			var wx: float = -64.0 + float(w_i) * 32.0
			var wy: float = gel_lift_y - BODY_HEIGHT - 16.0
			draw_line(Vector2(wx, wy), Vector2(wx, wy - 74.0), Color(0.65, 0.99, 1.0, 0.55), 2.2)

	# 2. Cuerpo gelatinoso azul cian brillante/cristalino Color(0.08, 0.88, 1.0)
	var flash: bool = hit_flash_timer > 0.0
	var outer_col: Color = Color(0.88, 0.99, 1.0, 0.94) if flash else Color(0.08, 0.88, 1.0, 0.78)
	var rim_col: Color = Color(0.72, 0.99, 1.0, 0.96)
	var mid_col: Color = Color(0.22, 0.94, 1.0, 0.54)
	var core_col: Color = Color(0.78, 1.0, 1.0, 0.70)

	var outer_pts: PackedVector2Array = _build_dome_polygon(BODY_HALF_WIDTH, BODY_HEIGHT, gel_lift_y)
	draw_colored_polygon(outer_pts, outer_col)
	if outer_pts.size() >= 3:
		var closed_rim: PackedVector2Array = outer_pts.duplicate()
		closed_rim.append(outer_pts[0])
		draw_polyline(closed_rim, rim_col, 3.0, true)

	# Capa intermedia translúcida
	var mid_pts: PackedVector2Array = _build_dome_polygon(BODY_HALF_WIDTH * 0.72, BODY_HEIGHT * 0.74, gel_lift_y - 8.0)
	draw_colored_polygon(mid_pts, mid_col)

	# Núcleo cristalino translúcido suspendido en el interior
	var core_center: Vector2 = Vector2(0.0, -BODY_HEIGHT * 0.44 * gel_squish.y + gel_lift_y)
	var crystal_pts: PackedVector2Array = PackedVector2Array([
		core_center + Vector2(0.0, -28.0),
		core_center + Vector2(22.0, -6.0),
		core_center + Vector2(14.0, 22.0),
		core_center + Vector2(-14.0, 22.0),
		core_center + Vector2(-22.0, -6.0)
	])
	draw_colored_polygon(crystal_pts, core_col)

	# Brillo especular cristalino superior izquierdo
	var gloss_pts: PackedVector2Array = PackedVector2Array([
		Vector2(-58.0 * gel_squish.x, -BODY_HEIGHT * 0.62 * gel_squish.y + gel_lift_y),
		Vector2(-26.0 * gel_squish.x, -BODY_HEIGHT * 0.82 * gel_squish.y + gel_lift_y),
		Vector2(-14.0 * gel_squish.x, -BODY_HEIGHT * 0.70 * gel_squish.y + gel_lift_y),
		Vector2(-44.0 * gel_squish.x, -BODY_HEIGHT * 0.50 * gel_squish.y + gel_lift_y)
	])
	draw_colored_polygon(gloss_pts, Color(1.0, 1.0, 1.0, 0.50))

	# Ojos reales severos
	var eye_look: Vector2 = facing_direction * 5.0
	var eye_y: float = -BODY_HEIGHT * 0.46 * gel_squish.y + gel_lift_y
	draw_rect(Rect2(Vector2(-32.0, eye_y) + eye_look, Vector2(14.0, 14.0)), Color(0.04, 0.18, 0.28, 0.96))
	draw_rect(Rect2(Vector2(18.0, eye_y) + eye_look, Vector2(14.0, 14.0)), Color(0.04, 0.18, 0.28, 0.96))
	draw_rect(Rect2(Vector2(-29.0, eye_y + 2.0) + eye_look, Vector2(5.0, 5.0)), Color(0.86, 1.0, 1.0, 0.98))
	draw_rect(Rect2(Vector2(21.0, eye_y + 2.0) + eye_look, Vector2(5.0, 5.0)), Color(0.86, 1.0, 1.0, 0.98))

	# 3. Coronita dorada tosca/humilde ("culera" estilo Terraria) encajada arriba con rebote e inclinación
	var crown_base: Vector2 = Vector2(
		sin(crown_tilt) * 14.0,
		-BODY_HEIGHT * gel_squish.y + gel_lift_y + crown_offset_y + 4.0
	)
	_draw_humble_pixel_crown(crown_base, crown_tilt)

	# 4. Barra de vida flotante encima de la coronita
	var bar_w: float = 156.0
	var bar_h: float = 8.0
	var bar_y: float = crown_base.y - 38.0
	var ratio: float = clampf(current_health / maxf(1.0, max_health), 0.0, 1.0)
	draw_rect(Rect2(Vector2(-bar_w * 0.5 - 2.0, bar_y - 2.0), Vector2(bar_w + 4.0, bar_h + 4.0)), Color(0.02, 0.06, 0.10, 0.92))
	draw_rect(Rect2(Vector2(-bar_w * 0.5, bar_y), Vector2(bar_w * ratio, bar_h)), Color(0.08, 0.88, 1.0, 1.0))
	var fnt: Font = ThemeDB.fallback_font
	if fnt != null:
		draw_string(
			fnt,
			Vector2(-120.0, bar_y - 6.0),
			"REY SLIME (%d / %d HP)" % [int(ceil(current_health)), int(round(max_health))],
			HORIZONTAL_ALIGNMENT_CENTER,
			240.0,
			11,
			Color(0.75, 0.99, 1.0, 0.98)
		)


func _rot_pt(pt: Vector2, ang: float, origin: Vector2) -> Vector2:
	var c: float = cos(ang)
	var s: float = sin(ang)
	return origin + Vector2(pt.x * c - pt.y * s, pt.x * s + pt.y * c)


## Dibuja la coronita dorada tosca/humilde estilo pixel-art clásico encajada en el gel superior
func _draw_humble_pixel_crown(origin: Vector2, tilt: float) -> void:
	# Silueta exterior pixelada ligeramente chueca/humilde (propósito cómico frente al cuerpo colosal)
	var outline_raw: Array[Vector2] = [
		Vector2(-24.0, 2.0),
		Vector2(-26.0, -15.0),
		Vector2(-13.0, -7.0),
		Vector2(-1.0, -21.0),
		Vector2(11.0, -8.0),
		Vector2(25.0, -14.0),
		Vector2(23.0, 2.0)
	]
	var gold_raw: Array[Vector2] = [
		Vector2(-21.0, 0.0),
		Vector2(-23.0, -12.0),
		Vector2(-12.0, -4.0),
		Vector2(-1.0, -17.0),
		Vector2(10.0, -5.0),
		Vector2(22.0, -11.0),
		Vector2(20.0, 0.0)
	]
	var out_pts: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in outline_raw:
		out_pts.append(_rot_pt(p, tilt, origin))
	draw_colored_polygon(out_pts, Color("#713F12"))

	var gold_pts: PackedVector2Array = PackedVector2Array()
	for p2: Vector2 in gold_raw:
		gold_pts.append(_rot_pt(p2, tilt, origin))
	draw_colored_polygon(gold_pts, Color("#FACC15"))

	# Banda inferior dorada oscura + 3 piedritas dispares (roja, cian y verde)
	var band_pts: PackedVector2Array = PackedVector2Array([
		_rot_pt(Vector2(-21.0, 0.0), tilt, origin),
		_rot_pt(Vector2(20.0, 0.0), tilt, origin),
		_rot_pt(Vector2(20.0, -4.0), tilt, origin),
		_rot_pt(Vector2(-21.0, -4.0), tilt, origin)
	])
	draw_colored_polygon(band_pts, Color("#D97706"))
	draw_circle(_rot_pt(Vector2(-12.0, -3.0), tilt, origin), 2.6, Color(0.95, 0.18, 0.26))
	draw_circle(_rot_pt(Vector2(-0.5, -5.0), tilt, origin), 3.1, Color(0.18, 0.78, 1.0))
	draw_circle(_rot_pt(Vector2(11.0, -3.0), tilt, origin), 2.5, Color(0.24, 0.92, 0.36))

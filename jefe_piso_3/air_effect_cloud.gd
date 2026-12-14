extends Area2D
class_name AirEffectCloud_JefeP3

## Nube de Efecto Aleatoria de la Jefa del Piso 3 (Aire / Viento)
## Soporta los 3 efectos nuevos del Piso 3 y los 3 efectos anteriores de los slimes:
## - ICE (0): Hielo — ralentización gradual desde 0.0s hasta congelar 2.0s a los 3.0s.
## - DARKNESS (1): Oscurecimiento / Ceguera progresiva — leve desde 1.0s hasta 6.0s -> ceguera total 3.0s.
## - FATIGUE (2): Cansancio — -3% de estamina máxima/s + 2.0s residual al salir.
## - SLIME_MANA (3): Drenaje de Maná + supresión de 1 Dash (efecto slime #1).
## - SLIME_ACID (4): Ácido / Veneno (efecto slime #2).
## - SLIME_SLOW (5): Baba Viscosa / Ralentización (efecto slime #3).
## Cuando varias nubes convergen dentro del Torbellino, sus efectos se unifican en una sola nube
## combinada (active_effects sin duplicados), al estilo de la fusión de charcos de slime.

enum CloudEffect {
	ICE = 0,
	DARKNESS = 1,
	FATIGUE = 2,
	SLIME_MANA = 3,
	SLIME_ACID = 4,
	SLIME_SLOW = 5
}

signal cloud_expired(cloud: Area2D)
signal cloud_effects_unified(cloud: Area2D, unified_effects: Array)

@export var cloud_effect: CloudEffect = CloudEffect.ICE
@export var cloud_radius: float = 96.0
@export var cloud_duration: float = 14.0
@export var elevation_level: int = 0

var base_cloud_radius: float = 96.0
var active_effects: Array[int] = [0]
var applied_effects_to_player: Array[int] = []
var remaining_time: float = 14.0
var anim_time: float = 0.0
var drift_phase: float = 0.0
var arena_center: Vector2 = Vector2.ZERO
var arena_half_size: Vector2 = Vector2(560.0, 420.0)
var has_arena_bounds: bool = false
var player_inside: Node2D = null
var col_shape: CollisionShape2D = null
var swirl_feedback: float = 0.0
var fusion_pulse_timer: float = 0.0
var is_whirlwind_hosted: bool = false
var is_consumed: bool = false

# Geometría de cúmulo de nube (7 lóbulos asimétricos más anchos que altos)
const CLOUD_PUFFS: Array[Dictionary] = [
	{"off": Vector2(-0.62, 0.08), "rad": 0.44},
	{"off": Vector2(-0.34, -0.22), "rad": 0.54},
	{"off": Vector2(0.02, -0.32), "rad": 0.60},
	{"off": Vector2(0.38, -0.20), "rad": 0.52},
	{"off": Vector2(0.64, 0.08), "rad": 0.42},
	{"off": Vector2(-0.24, 0.16), "rad": 0.46},
	{"off": Vector2(0.24, 0.16), "rad": 0.46}
]


func _ready() -> void:
	add_to_group("air_effect_clouds")
	base_cloud_radius = cloud_radius
	if active_effects.is_empty():
		active_effects = [int(cloud_effect)]
	remaining_time = cloud_duration
	drift_phase = randf() * TAU
	monitoring = true
	monitorable = false
	_configure_layers()
	_setup_collision()
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)
	queue_redraw()


func setup_cloud(
	effect_kind: int,
	radius_px: float = 96.0,
	duration_s: float = 14.0,
	elev: int = 0,
	center_bounds: Vector2 = Vector2.ZERO,
	half_bounds: Vector2 = Vector2.ZERO,
	combined_effects: Array = []
) -> void:
	cloud_effect = clampi(effect_kind, 0, 5) as CloudEffect
	base_cloud_radius = maxf(54.0, radius_px)
	cloud_duration = maxf(3.0, duration_s)
	remaining_time = cloud_duration
	elevation_level = clampi(elev, 0, 1)

	active_effects.clear()
	for eff_v in combined_effects:
		var e_id: int = clampi(int(eff_v), 0, 5)
		if not (e_id in active_effects):
			active_effects.append(e_id)
	if active_effects.is_empty():
		active_effects.append(int(cloud_effect))
	active_effects.sort()

	_recompute_fusion_radius()
	if half_bounds.x > 10.0 and half_bounds.y > 10.0:
		arena_center = center_bounds
		arena_half_size = half_bounds
		has_arena_bounds = true
	_configure_layers()
	_setup_collision()
	queue_redraw()


func get_active_effects() -> Array[int]:
	var copy_arr: Array[int] = []
	for e_id: int in active_effects:
		copy_arr.append(e_id)
	return copy_arr


func set_whirlwind_hosted(hosted: bool, min_duration: float = 0.0) -> void:
	is_whirlwind_hosted = hosted
	if hosted and min_duration > 0.0:
		remaining_time = maxf(remaining_time, min_duration)


## Unifica efectos entrantes de otras nubes en esta nube sin duplicar estados.
## Si Rym está actualmente dentro, aplica de forma inmediata y única los efectos recién añadidos.
func merge_effects_from(incoming_effects: Array, min_remaining_s: float = 0.0) -> bool:
	if is_consumed:
		return false
	var added_any: bool = false
	var newly_added: Array[int] = []
	for eff_v in incoming_effects:
		var e_id: int = clampi(int(eff_v), 0, 5)
		if not (e_id in active_effects):
			active_effects.append(e_id)
			newly_added.append(e_id)
			added_any = true

	if added_any:
		active_effects.sort()
		_recompute_fusion_radius()
		_setup_collision()
		if player_inside != null and is_instance_valid(player_inside):
			for new_id: int in newly_added:
				_apply_single_enter(player_inside, new_id)

	if min_remaining_s > 0.0:
		remaining_time = maxf(remaining_time, min_remaining_s)
	fusion_pulse_timer = 0.55
	swirl_feedback = 0.35
	cloud_effects_unified.emit(self, get_active_effects())
	queue_redraw()
	return added_any


## Libera limpiamente todos los estados aplicados sobre Rym y elimina esta nube (usado al absorberse o disiparse el torbellino).
func consume_into_whirlwind() -> void:
	if is_consumed:
		return
	is_consumed = true
	_release_player_effect()
	queue_free()


func _recompute_fusion_radius() -> void:
	var extra_count: int = mini(4, maxi(0, active_effects.size() - 1))
	cloud_radius = base_cloud_radius * (1.0 + 0.08 * float(extra_count))


func _configure_layers() -> void:
	var layer_bit: int = 1 if elevation_level == 0 else 2
	collision_layer = 0
	collision_mask = layer_bit
	z_index = 18 if elevation_level == 1 else 1


func _setup_collision() -> void:
	if col_shape == null or not is_instance_valid(col_shape):
		col_shape = CollisionShape2D.new()
		col_shape.name = "CloudCollision"
		add_child(col_shape)
	# Cápsula horizontal ajustada a la silueta ancha de nube
	var cap: CapsuleShape2D = CapsuleShape2D.new()
	cap.radius = cloud_radius * 0.72
	cap.height = cloud_radius * 2.08
	col_shape.shape = cap
	col_shape.rotation = PI * 0.5


func apply_whirlwind_pull(vortex_center: Vector2, pull_speed: float, delta: float) -> void:
	if is_consumed:
		return
	var to_center: Vector2 = vortex_center - global_position
	var dist: float = to_center.length()
	if is_whirlwind_hosted:
		global_position = global_position.lerp(vortex_center, clampf(delta * 9.0, 0.0, 1.0))
	elif dist <= 22.0:
		global_position = global_position.lerp(vortex_center, clampf(delta * 8.0, 0.0, 1.0))
	else:
		var dir: Vector2 = to_center / dist
		var tangent: Vector2 = Vector2(-dir.y, dir.x)
		var step: Vector2 = (dir * pull_speed + tangent * (pull_speed * 0.24)) * delta
		global_position += step
	swirl_feedback = 0.26
	if has_arena_bounds and not is_whirlwind_hosted:
		var margin: float = cloud_radius * 0.60
		global_position.x = clampf(global_position.x, arena_center.x - arena_half_size.x + margin, arena_center.x + arena_half_size.x - margin)
		global_position.y = clampf(global_position.y, arena_center.y - arena_half_size.y + margin, arena_center.y + arena_half_size.y - margin)


func _is_point_inside_cloud(world_pt: Vector2) -> bool:
	var rel: Vector2 = world_pt - global_position
	var rx: float = maxf(1.0, cloud_radius * 1.06)
	var ry: float = maxf(1.0, cloud_radius * 0.74)
	var norm_sq: float = (rel.x * rel.x) / (rx * rx) + (rel.y * rel.y) / (ry * ry)
	return norm_sq <= 1.0


func _apply_single_enter(player: Node2D, eff_idx: int) -> void:
	if eff_idx in applied_effects_to_player:
		return
	applied_effects_to_player.append(eff_idx)
	if eff_idx <= 2:
		if player.has_method("enter_air_effect_cloud"):
			player.call("enter_air_effect_cloud", eff_idx)
	else:
		if player.has_method("enter_slime_puddle"):
			player.call("enter_slime_puddle", eff_idx - 3)


func _apply_single_exit(player: Node2D, eff_idx: int) -> void:
	if eff_idx <= 2:
		if player.has_method("exit_air_effect_cloud"):
			player.call("exit_air_effect_cloud", eff_idx)
	else:
		if player.has_method("exit_slime_puddle"):
			player.call("exit_slime_puddle", eff_idx - 3)


func _apply_enter_to_player(player: Node2D) -> void:
	for eff_idx: int in active_effects:
		_apply_single_enter(player, eff_idx)


func _physics_process(delta: float) -> void:
	if is_consumed:
		return
	anim_time += delta
	if not is_whirlwind_hosted:
		remaining_time -= delta
	if swirl_feedback > 0.0:
		swirl_feedback = maxf(0.0, swirl_feedback - delta)
	if fusion_pulse_timer > 0.0:
		fusion_pulse_timer = maxf(0.0, fusion_pulse_timer - delta)

	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if player != null and is_instance_valid(player) and player.get("is_dead") != true:
		var same_elev: bool = int(player.get("current_elevation")) == elevation_level
		var inside_now: bool = same_elev and _is_point_inside_cloud(player.global_position)
		if inside_now and player_inside == null:
			player_inside = player
			_apply_enter_to_player(player)
		elif (not inside_now) and player_inside != null:
			_release_player_effect()
	elif player_inside != null:
		_release_player_effect()

	queue_redraw()
	if not is_whirlwind_hosted and remaining_time <= 0.0:
		_release_player_effect()
		cloud_expired.emit(self)
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if is_consumed or body == null or not body.is_in_group("player"):
		return
	if body.get("is_dead") == true or int(body.get("current_elevation")) != elevation_level:
		return
	if player_inside == null and _is_point_inside_cloud(body.global_position):
		player_inside = body
		_apply_enter_to_player(body)


func _on_body_exited(body: Node2D) -> void:
	if body != null and body == player_inside and not _is_point_inside_cloud(body.global_position):
		_release_player_effect()


func _release_player_effect() -> void:
	if player_inside != null and is_instance_valid(player_inside):
		for eff_idx: int in applied_effects_to_player:
			_apply_single_exit(player_inside, eff_idx)
	applied_effects_to_player.clear()
	player_inside = null


func _exit_tree() -> void:
	_release_player_effect()


func _get_palette_for_effect(eff_id: int, alpha: float) -> Dictionary:
	match eff_id:
		CloudEffect.ICE:
			return {
				"body": Color(0.42, 0.86, 1.0, 0.30 * alpha),
				"highlight": Color(0.84, 0.97, 1.0, 0.36 * alpha),
				"rim": Color(0.72, 0.96, 1.0, 0.74 * alpha),
				"mote": Color(0.92, 0.99, 1.0, 0.90 * alpha),
				"label": "HIELO"
			}
		CloudEffect.DARKNESS:
			return {
				"body": Color(0.14, 0.10, 0.28, 0.50 * alpha),
				"highlight": Color(0.36, 0.28, 0.58, 0.34 * alpha),
				"rim": Color(0.60, 0.46, 0.96, 0.76 * alpha),
				"mote": Color(0.78, 0.66, 1.0, 0.86 * alpha),
				"label": "OSCURIDAD"
			}
		CloudEffect.FATIGUE:
			return {
				"body": Color(0.84, 0.66, 0.28, 0.30 * alpha),
				"highlight": Color(1.0, 0.88, 0.58, 0.34 * alpha),
				"rim": Color(0.98, 0.82, 0.38, 0.74 * alpha),
				"mote": Color(1.0, 0.90, 0.60, 0.88 * alpha),
				"label": "CANSANCIO"
			}
		CloudEffect.SLIME_MANA:
			return {
				"body": Color(0.48, 0.24, 0.86, 0.32 * alpha),
				"highlight": Color(0.78, 0.56, 1.0, 0.34 * alpha),
				"rim": Color(0.74, 0.46, 1.0, 0.74 * alpha),
				"mote": Color(0.88, 0.72, 1.0, 0.88 * alpha),
				"label": "DRENAJE"
			}
		CloudEffect.SLIME_ACID:
			return {
				"body": Color(0.22, 0.78, 0.28, 0.32 * alpha),
				"highlight": Color(0.62, 1.0, 0.56, 0.34 * alpha),
				"rim": Color(0.42, 0.98, 0.46, 0.74 * alpha),
				"mote": Color(0.76, 1.0, 0.66, 0.90 * alpha),
				"label": "VENENO"
			}
		_:
			return {
				"body": Color(0.26, 0.74, 0.88, 0.32 * alpha),
				"highlight": Color(0.66, 0.94, 1.0, 0.34 * alpha),
				"rim": Color(0.46, 0.90, 1.0, 0.74 * alpha),
				"mote": Color(0.78, 0.96, 1.0, 0.88 * alpha),
				"label": "VISCOSO"
			}


func _draw() -> void:
	if is_consumed:
		return
	var fade_in: float = clampf(anim_time / 0.38, 0.0, 1.0)
	var fade_out: float = 1.0 if is_whirlwind_hosted else clampf(remaining_time / 0.95, 0.0, 1.0)
	var alpha: float = fade_in * fade_out
	if alpha <= 0.01:
		return

	var effects_list: Array[int] = active_effects
	if effects_list.is_empty():
		effects_list = [int(cloud_effect)]
	var eff_count: int = effects_list.size()
	var palettes: Array[Dictionary] = []
	var avg_r: float = 0.0
	var avg_g: float = 0.0
	var avg_b: float = 0.0
	var avg_a: float = 0.0
	var label_parts: Array[String] = []
	for e_id: int in effects_list:
		var pal: Dictionary = _get_palette_for_effect(e_id, alpha)
		palettes.append(pal)
		var bc: Color = pal["body"] as Color
		avg_r += bc.r
		avg_g += bc.g
		avg_b += bc.b
		avg_a += bc.a
		label_parts.append(str(pal["label"]))

	var inv_n: float = 1.0 / float(maxi(1, eff_count))
	var blended_body: Color = Color(avg_r * inv_n, avg_g * inv_n, avg_b * inv_n, minf(0.56, avg_a * inv_n * (1.15 if eff_count > 1 else 1.0)))

	var breath: float = 1.0 + 0.035 * sin(anim_time * 2.6 + drift_phase)
	var r: float = cloud_radius * breath
	var swirl_mul: float = 2.6 if (swirl_feedback > 0.0 or is_whirlwind_hosted) else 1.0

	# 1. Sombra suave proyectada en el suelo bajo la nube
	var shadow_col: Color = Color(0.02, 0.04, 0.08, 0.16 * alpha)
	for puff_s: Dictionary in CLOUD_PUFFS:
		var sp: Vector2 = (puff_s["off"] as Vector2) * r + Vector2(0.0, r * 0.16)
		var sr: float = float(puff_s["rad"]) * r * 0.92
		draw_circle(sp, sr, shadow_col)

	# 2. Base mullida inferior unificada de la nube
	var belly_pts: PackedVector2Array = PackedVector2Array([
		Vector2(-r * 0.86, r * 0.26),
		Vector2(-r * 0.56, r * 0.44),
		Vector2(0.0, r * 0.48),
		Vector2(r * 0.56, r * 0.44),
		Vector2(r * 0.86, r * 0.26),
		Vector2(r * 0.74, -r * 0.14),
		Vector2(-r * 0.74, -r * 0.14)
	])
	draw_colored_polygon(belly_pts, Color(blended_body.r * 0.85, blended_body.g * 0.85, blended_body.b * 0.90, blended_body.a * 0.86))

	# 3. Cúmulos volumétricos principales: en fusión, cada lóbulo alterna ordenadamente las paletas unificadas
	for idx in range(CLOUD_PUFFS.size()):
		var puff: Dictionary = CLOUD_PUFFS[idx]
		var pal_i: Dictionary = palettes[idx % eff_count]
		var p_body: Color = pal_i["body"] as Color
		var p_high: Color = pal_i["highlight"] as Color
		var p_rim: Color = pal_i["rim"] as Color

		var base_off: Vector2 = (puff["off"] as Vector2) * r
		var bob: Vector2 = Vector2(
			cos(anim_time * 1.4 * swirl_mul + drift_phase + float(idx) * 1.1) * 4.5,
			sin(anim_time * 1.8 * swirl_mul + drift_phase + float(idx) * 1.3) * 3.8
		)
		var pos: Vector2 = base_off + bob
		var pr: float = float(puff["rad"]) * r * (0.96 + 0.05 * sin(anim_time * 2.2 + float(idx)))
		draw_circle(pos, pr, p_body)
		if base_off.y < 0.0:
			draw_circle(pos + Vector2(0.0, -pr * 0.18), pr * 0.68, p_high)
		var arc_start: float = PI * 1.05 if base_off.y < 0.0 else 0.15
		var arc_end: float = PI * 1.95 if base_off.y < 0.0 else PI - 0.15
		draw_arc(pos, pr * 0.96, arc_start, arc_end, 18, Color(p_rim.r, p_rim.g, p_rim.b, p_rim.a * 0.78), 2.2)

	# 4. Pulso luminoso al unificarse efectos dentro del Torbellino
	if fusion_pulse_timer > 0.0:
		var fp: float = clampf(fusion_pulse_timer / 0.55, 0.0, 1.0)
		draw_arc(Vector2.ZERO, lerpf(r * 0.45, r * 1.18, 1.0 - fp), 0.0, TAU, 36, Color(0.95, 1.0, 1.0, 0.82 * fp), 3.4)

	if swirl_feedback > 0.0 or is_whirlwind_hosted:
		for s_i in range(eff_count):
			var pal_s: Dictionary = palettes[s_i]
			var s_rim: Color = pal_s["rim"] as Color
			var sa: float = anim_time * 4.8 + (TAU / float(maxi(1, eff_count))) * float(s_i)
			draw_arc(Vector2.ZERO, r * 0.96, sa, sa + (TAU / float(maxi(1, eff_count))) * 0.68, 18, Color(s_rim.r, s_rim.g, s_rim.b, 0.68 * alpha), 2.4)

	# 5. Partículas temáticas representando todos los efectos unificados
	var mote_total: int = maxi(7, eff_count * 3)
	for m_i in range(mote_total):
		var e_m: int = effects_list[m_i % eff_count]
		var pal_m: Dictionary = palettes[m_i % eff_count]
		var mote_col: Color = pal_m["mote"] as Color
		var rim_m: Color = pal_m["rim"] as Color
		var high_m: Color = pal_m["highlight"] as Color
		var ma: float = (TAU / float(mote_total)) * float(m_i) + anim_time * 1.05 + drift_phase
		var mx: float = cos(ma) * r * (0.28 + 0.52 * fmod(float(m_i) * 0.37 + anim_time * 0.18, 1.0))
		var my: float = sin(ma) * r * (0.22 + 0.36 * fmod(float(m_i) * 0.51 + anim_time * 0.15, 1.0)) - r * 0.06
		var mp: Vector2 = Vector2(mx, my)
		match e_m:
			CloudEffect.ICE:
				draw_line(mp + Vector2(-4.5, 0.0), mp + Vector2(4.5, 0.0), mote_col, 1.5)
				draw_line(mp + Vector2(0.0, -4.5), mp + Vector2(0.0, 4.5), mote_col, 1.5)
			CloudEffect.DARKNESS:
				draw_circle(mp, 4.4, Color(0.05, 0.03, 0.12, 0.72 * alpha))
				draw_arc(mp, 4.6, 0.0, TAU, 10, mote_col, 1.2)
			CloudEffect.FATIGUE:
				draw_line(mp + Vector2(0.0, -4.5), mp + Vector2(0.0, 5.0), mote_col, 1.6)
				draw_circle(mp + Vector2(0.0, 5.0), 2.2, mote_col)
			CloudEffect.SLIME_MANA:
				draw_circle(mp, 3.2, mote_col)
				draw_arc(mp, 5.4, 0.0, TAU, 10, rim_m, 1.0)
			CloudEffect.SLIME_ACID:
				draw_circle(mp, 3.6, mote_col)
				draw_circle(mp + Vector2(4.0, -3.0), 1.8, high_m)
			_:
				draw_circle(mp, 3.5, mote_col)

	var font: Font = ThemeDB.fallback_font
	if font:
		var display_label: String = " + ".join(label_parts)
		if eff_count > 1:
			display_label = "FUSIÓN: " + display_label
		var label_col: Color = Color(0.96, 0.99, 1.0, 0.92 * alpha) if eff_count > 1 else (palettes[0]["mote"] as Color)
		draw_string(
			font,
			Vector2(-150.0, 4.0),
			display_label,
			HORIZONTAL_ALIGNMENT_CENTER,
			300.0,
			10 if eff_count > 1 else 11,
			Color(label_col.r, label_col.g, label_col.b, 0.92 * alpha)
		)

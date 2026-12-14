extends Area2D
class_name SlimePuddle_MobsP2

## Charco de Slime del Piso 2 (Estado Líquido)
## - Permanece activo en el suelo exactamente 8.0 segundos desde la muerte del slime principal.
## - Mientras Rym está encima, el efecto se mantiene activo y pausado; al salir (o al expirar el charco)
##   comienza la cuenta regresiva residual correspondiente:
##   * MANA_DRAIN (0): -1 Dash (5.0s) y 10 maná/s dentro; al salir 1.5s drenando 15 maná totales.
##   * ACID_POISON (1): charco pequeño ácido que daña encima y pausa Veneno en 2.0s; al salir 0.5♥ cada 1.0s.
##   * VISCOUS_SLOW (2): charco viscoso más amplio que ralentiza; al salir dura 3.0s bajando.

enum PuddleType {
	MANA_DRAIN = 0,
	ACID_POISON = 1,
	VISCOUS_SLOW = 2
}

const DEFAULT_LIFETIME: float = 8.0

@export var puddle_type: PuddleType = PuddleType.MANA_DRAIN
@export var lifetime: float = DEFAULT_LIFETIME
@export var puddle_radius: float = 54.0
@export var size_variation_min: float = 0.78
@export var size_variation_max: float = 1.26
@export var elevation_level: int = 0
@export var potency_level: int = 1

var remaining_time: float = DEFAULT_LIFETIME
var anim_time: float = 0.0
var player_inside: Player = null
var active_types: Array[int] = [0]
var is_rey_step_puddle: bool = false
var has_sprouted_triple_slime: bool = false
var triple_sprout_timer: float = 0.0
var extra_acid_tick_accum: float = 0.0
var col_poly: CollisionPolygon2D = null
var bubble_seeds: Array[Dictionary] = []
var size_scale: float = 1.0
var custom_radius_multiplier: float = 1.0
var aspect_x: float = 1.0
var aspect_y: float = 0.88
var shape_rotation: float = 0.0
var lobe_phases: Array[float] = []
var lobe_amps: Array[float] = []
var base_contour_pts: PackedVector2Array = PackedVector2Array()
var satellite_blobs: Array[Dictionary] = []
var shape_initialized: bool = false


func _ready() -> void:
	add_to_group("slime_puddles")
	remaining_time = lifetime
	monitoring = true
	monitorable = false
	_ensure_organic_shape()
	_configure_by_type()
	_setup_collision()
	_init_bubbles()
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)
	queue_redraw()


func setup_puddle(
	kind: int,
	elev: int = 0,
	custom_lifetime: float = DEFAULT_LIFETIME,
	combined_types: Array = [],
	radius_mult: float = 1.0,
	custom_potency: int = 1,
	from_rey_slime: bool = false
) -> void:
	puddle_type = clampi(kind, 0, 2) as PuddleType
	elevation_level = clampi(elev, 0, 1)
	lifetime = custom_lifetime
	remaining_time = custom_lifetime
	custom_radius_multiplier = maxf(0.45, radius_mult)
	potency_level = clampi(custom_potency, 1, 2)
	is_rey_step_puddle = from_rey_slime
	active_types.clear()
	for t_var in combined_types:
		var t_id: int = clampi(int(t_var), 0, 2)
		if not (t_id in active_types) and active_types.size() < 3:
			active_types.append(t_id)
	if active_types.is_empty():
		active_types.append(int(puddle_type))
	_ensure_organic_shape()
	_configure_by_type()
	if is_inside_tree():
		_setup_collision()


func upgrade_to_triple_fusion_puddle() -> void:
	active_types.clear()
	active_types.assign([0, 1, 2])
	is_rey_step_puddle = true
	remaining_time = maxf(remaining_time, DEFAULT_LIFETIME)
	lifetime = maxf(lifetime, DEFAULT_LIFETIME)
	_configure_by_type()
	if is_inside_tree():
		_setup_collision()
	queue_redraw()


func _ensure_organic_shape() -> void:
	if shape_initialized:
		return
	shape_initialized = true
	size_scale = randf_range(size_variation_min, size_variation_max)
	aspect_x = randf_range(0.84, 1.24)
	aspect_y = randf_range(0.74, 1.08)
	shape_rotation = randf() * TAU
	lobe_phases = [randf() * TAU, randf() * TAU, randf() * TAU, randf() * TAU]
	lobe_amps = [
		randf_range(0.10, 0.22),
		randf_range(0.08, 0.18),
		randf_range(0.05, 0.13),
		randf_range(0.03, 0.09)
	]
	satellite_blobs.clear()
	var blob_count: int = randi_range(2, 4)
	for _i in range(blob_count):
		satellite_blobs.append({
			"ang": randf() * TAU,
			"dist_mult": randf_range(0.92, 1.18),
			"rx_mult": randf_range(0.14, 0.28),
			"ry_mult": randf_range(0.11, 0.22),
			"rot": randf() * TAU
		})


func _configure_by_type() -> void:
	if active_types.is_empty():
		active_types.append(int(puddle_type))
	var base_rad: float = 42.0
	for t_id: int in active_types:
		match t_id:
			PuddleType.MANA_DRAIN:
				base_rad = maxf(base_rad, 56.0)
			PuddleType.ACID_POISON:
				base_rad = maxf(base_rad, 42.0)
			PuddleType.VISCOUS_SLOW:
				base_rad = maxf(base_rad, 76.0)

	var fusion_bonus: float = 1.0 + 0.10 * float(maxi(0, active_types.size() - 1))
	puddle_radius = base_rad * size_scale * fusion_bonus * custom_radius_multiplier
	base_contour_pts = _build_contour_points(0.0)
	collision_layer = 0
	collision_mask = 1 if elevation_level == 0 else 2
	z_index = 17 if elevation_level == 1 else -8


func _build_contour_points(t: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	var segs: int = 28
	var cos_r: float = cos(shape_rotation)
	var sin_r: float = sin(shape_rotation)
	for i in range(segs):
		var a: float = (TAU / float(segs)) * float(i)
		var radial: float = (
			1.0
			+ lobe_amps[0] * sin(a * 2.0 + lobe_phases[0])
			+ lobe_amps[1] * cos(a * 3.0 + lobe_phases[1])
			+ lobe_amps[2] * sin(a * 4.0 + lobe_phases[2])
			+ lobe_amps[3] * cos(a * 5.0 + lobe_phases[3])
		)
		if t > 0.0:
			radial += 0.035 * sin(a * 3.0 + t * 2.2) + 0.025 * cos(a * 5.0 - t * 1.7)
		var lx: float = cos(a) * puddle_radius * aspect_x * radial
		var ly: float = sin(a) * puddle_radius * aspect_y * radial
		pts.append(Vector2(lx * cos_r - ly * sin_r, lx * sin_r + ly * cos_r))
	return pts


func _setup_collision() -> void:
	if col_poly == null or not is_instance_valid(col_poly):
		col_poly = CollisionPolygon2D.new()
		add_child(col_poly)
	if base_contour_pts.is_empty():
		base_contour_pts = _build_contour_points(0.0)
	col_poly.polygon = base_contour_pts


func _init_bubbles() -> void:
	bubble_seeds.clear()
	for i in range(7):
		bubble_seeds.append({
			"ang": (TAU / 7.0) * float(i) + randf_range(-0.3, 0.3),
			"dist": randf_range(0.16, 0.66),
			"phase": randf_range(0.0, TAU),
			"size": randf_range(2.8, 6.0) * clampf(size_scale, 0.85, 1.18)
		})


func _physics_process(delta: float) -> void:
	anim_time += delta
	remaining_time -= delta

	# Respaldo geométrico ajustado a la silueta irregular real del charco
	var p_node: Node = get_tree().get_first_node_in_group("player")
	if p_node is Player and is_instance_valid(p_node):
		var p: Player = p_node as Player
		var same_elev: bool = (p.current_elevation == elevation_level)
		var local_p: Vector2 = to_local(p.global_position)
		var within: bool = same_elev and (not p.is_dead) and (
			(not base_contour_pts.is_empty() and Geometry2D.is_point_in_polygon(local_p, base_contour_pts))
			or local_p.length() <= puddle_radius * 0.72
		)
		if within and player_inside == null:
			_register_player_enter(p)
		elif not within and player_inside != null:
			_register_player_exit()
	elif player_inside != null:
		_register_player_exit()

	# Efecto potenciado ×2 mientras Rym pisa un charco alquímico ×2
	if player_inside != null and is_instance_valid(player_inside) and not player_inside.is_dead and potency_level >= 2:
		if 0 in active_types:
			player_inside.current_mananita = maxf(0.0, player_inside.current_mananita - 10.0 * delta)
			player_inside.mananita_changed.emit(player_inside.current_mananita, player_inside.max_mananita)
		if 1 in active_types:
			extra_acid_tick_accum += delta
			if extra_acid_tick_accum >= 0.75:
				extra_acid_tick_accum -= 0.75
				if player_inside.has_method("take_status_damage"):
					player_inside.call("take_status_damage", 1.0, Color(0.32, 0.96, 0.36), "ÁCIDO ×2 (-0.5♥)")
		if 2 in active_types:
			player_inside.velocity *= clampf(1.0 - 3.2 * delta, 0.70, 1.0)
	else:
		extra_acid_tick_accum = 0.0

	# De los charcos de Fusión Triple (3 efectos) pueden emerger slimes elementales o slimes triples (nunca otro Rey Slime)
	if is_rey_step_puddle and active_types.size() >= 3 and not has_sprouted_triple_slime and remaining_time > 1.2:
		triple_sprout_timer += delta
		if triple_sprout_timer >= 1.35:
			has_sprouted_triple_slime = true
			_sprout_elemental_slime_from_triple_puddle()

	queue_redraw()

	if remaining_time <= 0.0:
		_register_player_exit()
		queue_free()


func _exit_tree() -> void:
	_register_player_exit()


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		var p: Player = body as Player
		if p.current_elevation == elevation_level and not p.is_dead:
			_register_player_enter(p)


func _on_body_exited(body: Node2D) -> void:
	if body == player_inside:
		_register_player_exit()


func _register_player_enter(p: Player) -> void:
	if player_inside == p:
		return
	player_inside = p
	if is_instance_valid(player_inside):
		for t_id: int in active_types:
			player_inside.enter_slime_puddle(t_id)


func _register_player_exit() -> void:
	if player_inside != null:
		if is_instance_valid(player_inside):
			for t_id: int in active_types:
				player_inside.exit_slime_puddle(t_id)
		player_inside = null


func _colors_for_type(t_id: int, fade: float) -> Dictionary:
	match t_id:
		PuddleType.MANA_DRAIN:
			return {
				"base": Color(0.36, 0.14, 0.72, 0.56 * fade),
				"inner": Color(0.48, 0.22, 0.88, 0.36 * fade),
				"rim": Color(0.68, 0.34, 1.0, 0.86 * fade),
				"bubble": Color(0.45, 0.85, 1.0, 0.82 * fade)
			}
		PuddleType.ACID_POISON:
			return {
				"base": Color(0.18, 0.68, 0.16, 0.60 * fade),
				"inner": Color(0.38, 0.88, 0.22, 0.36 * fade),
				"rim": Color(0.46, 1.0, 0.28, 0.90 * fade),
				"bubble": Color(0.78, 1.0, 0.42, 0.88 * fade)
			}
		_:
			return {
				"base": Color(0.28, 0.72, 0.92, 0.54 * fade),
				"inner": Color(0.48, 0.86, 1.0, 0.34 * fade),
				"rim": Color(0.58, 0.92, 1.0, 0.86 * fade),
				"bubble": Color(0.84, 0.98, 1.0, 0.84 * fade)
			}


func _sprout_elemental_slime_from_triple_puddle() -> void:
	if get_parent() == null or get_tree() == null:
		return
	if get_tree().get_nodes_in_group("slimes").size() >= 18:
		return
	var packed: PackedScene = load("res://mobs_piso_2/slime_liquido.tscn") as PackedScene
	if packed == null:
		return
	var sl: Node2D = packed.instantiate() as Node2D
	if sl == null:
		return
	sl.position = position
	sl.set("in_rey_slime_arena", true)
	if randf() < 0.50:
		sl.call("configure_slime", randi() % 3, false, elevation_level, [0, 1, 2])
		sl.set("is_big_fusion_slime", true)
	else:
		sl.call("configure_slime", randi() % 3, false, elevation_level)
	sl.set("in_rey_slime_arena", true)
	sl.set("spawn_invuln_timer", 0.45)
	get_parent().call_deferred("add_child", sl)


func _draw() -> void:
	var fade: float = clampf(remaining_time / 1.0, 0.0, 1.0)
	var primary_pal: Dictionary = _colors_for_type(active_types[0] if not active_types.is_empty() else int(puddle_type), fade)
	var base_col: Color = primary_pal["base"] as Color
	var inner_col: Color = primary_pal["inner"] as Color
	var rim_col: Color = primary_pal["rim"] as Color
	var bubble_col: Color = primary_pal["bubble"] as Color

	if active_types.size() >= 2:
		var pal_b: Dictionary = _colors_for_type(active_types[1], fade)
		base_col = base_col.lerp(pal_b["base"] as Color, 0.42)
		inner_col = pal_b["inner"] as Color
		if active_types.size() >= 3:
			var pal_c: Dictionary = _colors_for_type(active_types[2], fade)
			base_col = base_col.lerp(pal_c["base"] as Color, 0.32)
			rim_col = pal_c["rim"] as Color

	# Silueta irregular orgánica del charco con ondulación líquida viva
	var pts: PackedVector2Array = _build_contour_points(anim_time)
	draw_colored_polygon(pts, base_col)

	# Capa interior más densa (muestra el segundo material en charcos fusionados)
	var core_pts: PackedVector2Array = PackedVector2Array()
	for pt: Vector2 in pts:
		core_pts.append(pt * 0.66)
	draw_colored_polygon(core_pts, inner_col)

	# Anillo interior adicional si hay 3 materiales fusionados
	if active_types.size() >= 3:
		var pal_3: Dictionary = _colors_for_type(active_types[2], fade)
		var core3_pts: PackedVector2Array = PackedVector2Array()
		for pt: Vector2 in pts:
			core3_pts.append(pt * 0.38)
		draw_colored_polygon(core3_pts, pal_3["inner"] as Color)

	# Gotas/salpicaduras satélite alrededor del charco para romper la uniformidad
	for s_idx in range(satellite_blobs.size()):
		var sb: Dictionary = satellite_blobs[s_idx]
		var s_col: Color = base_col
		if active_types.size() >= 2:
			s_col = (_colors_for_type(active_types[s_idx % active_types.size()], fade))["base"] as Color
		var s_ang: float = float(sb["ang"]) + shape_rotation
		var s_dist: float = puddle_radius * float(sb["dist_mult"]) * ((aspect_x + aspect_y) * 0.5)
		var s_center: Vector2 = Vector2(cos(s_ang) * s_dist, sin(s_ang) * s_dist * 0.88)
		var s_rx: float = puddle_radius * float(sb["rx_mult"])
		var s_ry: float = puddle_radius * float(sb["ry_mult"])
		var s_rot: float = float(sb["rot"])
		var b_pts: PackedVector2Array = PackedVector2Array()
		for k in range(10):
			var ka: float = (TAU / 10.0) * float(k)
			var vx: float = cos(ka) * s_rx
			var vy: float = sin(ka) * s_ry
			b_pts.append(s_center + Vector2(vx * cos(s_rot) - vy * sin(s_rot), vx * sin(s_rot) + vy * cos(s_rot)))
		draw_colored_polygon(b_pts, s_col)

	# Borde orgánico proporcional a la duración restante (8.0s -> 0.0s)
	var life_ratio: float = clampf(remaining_time / maxf(0.01, lifetime), 0.0, 1.0)
	var edge_count: int = maxi(2, int(round(float(pts.size()) * life_ratio)))
	var rim_pts: PackedVector2Array = PackedVector2Array()
	for i in range(edge_count):
		rim_pts.append(pts[i % pts.size()])
	if life_ratio >= 0.99 and not pts.is_empty():
		rim_pts.append(pts[0])
	if rim_pts.size() >= 2:
		draw_polyline(rim_pts, rim_col, 2.4, true)

	# Burbujas / partículas internas con los colores de todos los materiales fusionados
	var cos_r: float = cos(shape_rotation)
	var sin_r: float = sin(shape_rotation)
	for b_idx in range(bubble_seeds.size()):
		var b_info: Dictionary = bubble_seeds[b_idx]
		var b_col: Color = bubble_col
		if active_types.size() >= 2:
			b_col = (_colors_for_type(active_types[b_idx % active_types.size()], fade))["bubble"] as Color
		var ang: float = float(b_info["ang"])
		var d_frac: float = float(b_info["dist"])
		var ph: float = float(b_info["phase"])
		var sz: float = float(b_info["size"])
		var pulse: float = 0.5 + 0.5 * sin(anim_time * 3.6 + ph)
		var bx: float = cos(ang) * puddle_radius * aspect_x * d_frac
		var by: float = sin(ang) * puddle_radius * aspect_y * d_frac
		var pos: Vector2 = Vector2(bx * cos_r - by * sin_r, bx * sin(shape_rotation) + by * cos(shape_rotation))
		draw_circle(pos, sz * (0.45 + 0.55 * pulse), b_col)

	if potency_level >= 2 or (is_rey_step_puddle and active_types.size() >= 3):
		var halo_r: float = puddle_radius * 0.52
		draw_arc(Vector2.ZERO, halo_r, 0.0, TAU, 24, Color(1.0, 0.94, 0.48, 0.78 * fade), 2.0)
		var fnt: Font = ThemeDB.fallback_font
		if fnt != null:
			var p_lbl: String = "TRIPLE" if active_types.size() >= 3 else "×2"
			draw_string(fnt, Vector2(-28.0, 4.0), p_lbl, HORIZONTAL_ALIGNMENT_CENTER, 56.0, 10, Color(1.0, 0.96, 0.62, 0.94 * fade))

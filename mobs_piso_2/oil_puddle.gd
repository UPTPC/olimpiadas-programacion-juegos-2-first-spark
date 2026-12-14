extends Area2D
class_name OilPuddle_MobsP2

## Charco Amorfo Amplio de Petróleo Denso generado por Sloog_MobsP2 al explotar (Piso 2)
## - Inflige 7.0 de daño a Rym al entrar / permanecer sobre el petróleo denso.
## - Ralentiza tanto a Rym como a TODOS los mobs que pasen sobre él, con una duración de 4.0s en quitarse.

const OIL_SLOW_SCRIPT: GDScript = preload("res://mobs_piso_2/oil_slow_effect.gd")
const DEFAULT_LIFETIME: float = 12.0
const OIL_DAMAGE: float = 7.0
const OIL_SLOW_DURATION: float = 4.0
const OIL_SLOW_MULT: float = 0.52
const OIL_TICK_INTERVAL: float = 1.45

@export var lifetime: float = DEFAULT_LIFETIME
@export var puddle_radius: float = 124.0
@export var elevation_level: int = 0

var remaining_time: float = DEFAULT_LIFETIME
var anim_time: float = 0.0
var player_inside: Player = null
var player_damage_tick: float = 0.0
var mobs_inside: Dictionary = {} # instance_id -> CharacterBody2D

var col_poly: CollisionPolygon2D = null
var shape_initialized: bool = false
var size_scale: float = 1.0
var aspect_x: float = 1.08
var aspect_y: float = 0.86
var shape_rotation: float = 0.0
var lobe_phases: Array[float] = []
var lobe_amps: Array[float] = []
var base_contour_pts: PackedVector2Array = PackedVector2Array()
var satellite_blobs: Array[Dictionary] = []
var bubble_seeds: Array[Dictionary] = []


func _ready() -> void:
	remaining_time = lifetime
	monitoring = true
	monitorable = false
	_ensure_amorphous_shape()
	_configure_layers()
	_setup_collision()
	_init_bubbles()
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)
	queue_redraw()


func setup_oil_puddle(elev: int = 0, custom_lifetime: float = DEFAULT_LIFETIME, custom_radius: float = 124.0) -> void:
	elevation_level = clampi(elev, 0, 1)
	lifetime = custom_lifetime
	remaining_time = custom_lifetime
	puddle_radius = custom_radius
	_ensure_amorphous_shape()
	_configure_layers()
	if is_inside_tree():
		_setup_collision()


func _ensure_amorphous_shape() -> void:
	if shape_initialized:
		return
	shape_initialized = true
	size_scale = randf_range(0.94, 1.14)
	aspect_x = randf_range(0.96, 1.24)
	aspect_y = randf_range(0.76, 1.02)
	shape_rotation = randf() * TAU
	lobe_phases = [randf() * TAU, randf() * TAU, randf() * TAU, randf() * TAU]
	lobe_amps = [
		randf_range(0.14, 0.24),
		randf_range(0.09, 0.18),
		randf_range(0.06, 0.14),
		randf_range(0.04, 0.10)
	]
	satellite_blobs.clear()
	for _i in range(randi_range(3, 5)):
		satellite_blobs.append({
			"ang": randf() * TAU,
			"dist_mult": randf_range(0.96, 1.20),
			"rx_mult": randf_range(0.12, 0.24),
			"ry_mult": randf_range(0.10, 0.20),
			"rot": randf() * TAU
		})


func _configure_layers() -> void:
	puddle_radius = maxf(96.0, puddle_radius) * size_scale
	base_contour_pts = _build_contour_points(0.0)
	collision_layer = 0
	collision_mask = 1 if elevation_level == 0 else 2
	z_index = 17 if elevation_level == 1 else -8


func _build_contour_points(t: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	var segs: int = 32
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
			radial += 0.025 * sin(a * 3.0 + t * 1.4) + 0.018 * cos(a * 5.0 - t * 1.1)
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
	for i in range(10):
		bubble_seeds.append({
			"ang": (TAU / 10.0) * float(i) + randf_range(-0.3, 0.3),
			"dist": randf_range(0.14, 0.72),
			"phase": randf_range(0.0, TAU),
			"size": randf_range(3.5, 7.2)
		})


func _is_world_point_inside(world_pt: Vector2) -> bool:
	var local_p: Vector2 = to_local(world_pt)
	if not base_contour_pts.is_empty() and Geometry2D.is_point_in_polygon(local_p, base_contour_pts):
		return true
	return local_p.length() <= puddle_radius * 0.70


func _physics_process(delta: float) -> void:
	anim_time += delta
	remaining_time -= delta

	# 1. Comprobar Rym (daño de 7.0 + ralentización de 4.0s)
	var p_node: Node = get_tree().get_first_node_in_group("player")
	if p_node is Player and is_instance_valid(p_node):
		var p: Player = p_node as Player
		var same_elev: bool = (p.current_elevation == elevation_level)
		var within: bool = same_elev and (not p.is_dead) and _is_world_point_inside(p.global_position)
		if within:
			if player_inside == null:
				_register_player_enter(p)
			player_damage_tick -= delta
			if player_damage_tick <= 0.0:
				player_damage_tick = OIL_TICK_INTERVAL
				p.take_damage(OIL_DAMAGE, global_position)
		elif player_inside != null:
			_register_player_exit()
	elif player_inside != null:
		_register_player_exit()

	# 2. Comprobar TODOS los mobs en la sala para aplicarles ralentización de 4.0s
	for node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node) or not (node is CharacterBody2D):
			continue
		var mob: CharacterBody2D = node as CharacterBody2D
		var mob_elev: int = int(mob.get("elevation_level")) if mob.get("elevation_level") != null else 0
		var mid: int = mob.get_instance_id()
		var inside_now: bool = (mob_elev == elevation_level) and _is_world_point_inside(mob.global_position)
		if inside_now and not mobs_inside.has(mid):
			_register_mob_enter(mob)
		elif not inside_now and mobs_inside.has(mid):
			_register_mob_exit(mid)

	# Limpiar mobs liberados
	for mid_key in mobs_inside.keys():
		if not is_instance_valid(mobs_inside[mid_key]):
			mobs_inside.erase(mid_key)

	queue_redraw()
	if remaining_time <= 0.0:
		_cleanup_all_inside()
		queue_free()


func _exit_tree() -> void:
	_cleanup_all_inside()


func _cleanup_all_inside() -> void:
	_register_player_exit()
	for mid_key in mobs_inside.keys():
		_register_mob_exit(int(mid_key))
	mobs_inside.clear()


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		var p: Player = body as Player
		if p.current_elevation == elevation_level and not p.is_dead:
			_register_player_enter(p)
	elif body is CharacterBody2D and body.is_in_group("enemies"):
		_register_mob_enter(body as CharacterBody2D)


func _on_body_exited(body: Node2D) -> void:
	if body == player_inside:
		_register_player_exit()
	elif body is CharacterBody2D and mobs_inside.has(body.get_instance_id()):
		_register_mob_exit(body.get_instance_id())


func _register_player_enter(p: Player) -> void:
	if player_inside == p:
		return
	player_inside = p
	player_damage_tick = OIL_TICK_INTERVAL
	if is_instance_valid(player_inside):
		if player_inside.has_method("enter_oil_puddle"):
			player_inside.call("enter_oil_puddle", OIL_SLOW_DURATION)
		player_inside.take_damage(OIL_DAMAGE, global_position)


func _register_player_exit() -> void:
	if player_inside != null:
		if is_instance_valid(player_inside) and player_inside.has_method("exit_oil_puddle"):
			player_inside.call("exit_oil_puddle", OIL_SLOW_DURATION)
		player_inside = null


func _register_mob_enter(mob: CharacterBody2D) -> void:
	if mob == null or not is_instance_valid(mob) or OIL_SLOW_SCRIPT == null:
		return
	var mid: int = mob.get_instance_id()
	if mobs_inside.has(mid):
		return
	mobs_inside[mid] = mob
	var eff: Node = mob.get_node_or_null("OilSlowEffect_MobsP2")
	if eff == null:
		eff = Node2D.new()
		eff.set_script(OIL_SLOW_SCRIPT)
		mob.add_child(eff)
	eff.call("set_inside_oil", true, OIL_SLOW_DURATION)


func _register_mob_exit(mid: int) -> void:
	if not mobs_inside.has(mid):
		return
	var mob = mobs_inside[mid]
	mobs_inside.erase(mid)
	if is_instance_valid(mob):
		var eff: Node = (mob as Node).get_node_or_null("OilSlowEffect_MobsP2")
		if eff != null and eff.has_method("set_inside_oil"):
			eff.call("set_inside_oil", false, OIL_SLOW_DURATION)


func _draw() -> void:
	var fade: float = clampf(remaining_time / 1.2, 0.0, 1.0)
	var oil_base: Color = Color(0.03, 0.03, 0.05, 0.88 * fade)
	var oil_core: Color = Color(0.01, 0.01, 0.02, 0.94 * fade)
	var oil_sheen: Color = Color(0.18, 0.14, 0.28, 0.48 * fade)
	var oil_rim: Color = Color(0.32, 0.24, 0.44, 0.72 * fade)

	var pts: PackedVector2Array = _build_contour_points(anim_time)
	draw_colored_polygon(pts, oil_base)

	var inner_pts: PackedVector2Array = PackedVector2Array()
	for pt: Vector2 in pts:
		inner_pts.append(pt * 0.72)
	draw_colored_polygon(inner_pts, oil_core)

	var sheen_pts: PackedVector2Array = PackedVector2Array()
	for pt: Vector2 in pts:
		sheen_pts.append(pt * 0.42 + Vector2(-puddle_radius * 0.14, -puddle_radius * 0.10))
	draw_colored_polygon(sheen_pts, oil_sheen)

	for sb: Dictionary in satellite_blobs:
		var s_ang: float = float(sb["ang"]) + shape_rotation
		var s_dist: float = puddle_radius * float(sb["dist_mult"]) * ((aspect_x + aspect_y) * 0.5)
		var s_center: Vector2 = Vector2(cos(s_ang) * s_dist, sin(s_ang) * s_dist * 0.86)
		var s_rx: float = puddle_radius * float(sb["rx_mult"])
		var s_ry: float = puddle_radius * float(sb["ry_mult"])
		var s_rot: float = float(sb["rot"])
		var b_pts: PackedVector2Array = PackedVector2Array()
		for k in range(10):
			var ka: float = (TAU / 10.0) * float(k)
			var vx: float = cos(ka) * s_rx
			var vy: float = sin(ka) * s_ry
			b_pts.append(s_center + Vector2(vx * cos(s_rot) - vy * sin(s_rot), vx * sin(s_rot) + vy * cos(s_rot)))
		draw_colored_polygon(b_pts, oil_base)

	var life_ratio: float = clampf(remaining_time / maxf(0.01, lifetime), 0.0, 1.0)
	var edge_count: int = maxi(2, int(round(float(pts.size()) * life_ratio)))
	var rim_pts: PackedVector2Array = PackedVector2Array()
	for i in range(edge_count):
		rim_pts.append(pts[i % pts.size()])
	if rim_pts.size() >= 2:
		draw_polyline(rim_pts, oil_rim, 2.2, true)

	var cos_r: float = cos(shape_rotation)
	var sin_r: float = sin(shape_rotation)
	for b_info: Dictionary in bubble_seeds:
		var ang: float = float(b_info["ang"])
		var d_frac: float = float(b_info["dist"])
		var ph: float = float(b_info["phase"])
		var sz: float = float(b_info["size"])
		var pulse: float = 0.5 + 0.5 * sin(anim_time * 2.6 + ph)
		var bx: float = cos(ang) * puddle_radius * aspect_x * d_frac
		var by: float = sin(ang) * puddle_radius * aspect_y * d_frac
		var pos: Vector2 = Vector2(bx * cos_r - by * sin_r, bx * sin_r + by * cos_r)
		draw_circle(pos, sz * (0.45 + 0.55 * pulse), Color(0.24, 0.18, 0.36, 0.72 * fade))

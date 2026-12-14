extends Area2D
class_name NyxCrystalArrow_MobsP1

## Proyectil de Cristal en Forma de Flecha Esmeralda lanzado por Nyx_MobsP1 (Piso 1 — Rango Raro)
## - Vuela desde los brazos de Nyx_MobsP1 hacia Rym.
## - Al llegar cerca del jugador (o alcanzar su punto objetivo/obstáculo), se divide en 8 fragmentos
##   en una zona expansiva que crece desde un punto pequeño hasta el 75% del radio de la onda expansiva del Rey Gólem.

signal crystal_split(origin: Vector2, max_radius: float, fragment_count: int)
signal player_hit(damage: float)

enum Phase {
	FLYING,
	SPLITTING
}

const REY_GOLEM_SHOCKWAVE_RADIUS: float = 315.0
const FRAGMENT_BURST_MAX_RADIUS: float = REY_GOLEM_SHOCKWAVE_RADIUS * 0.75 * 0.70 # 165.375 px (-30% sobre 236.25 px)
const FRAGMENT_COUNT: int = 8
const SPLIT_PROXIMITY_TO_PLAYER: float = 86.0
const BURST_DURATION: float = 0.52

var phase: Phase = Phase.FLYING
var travel_dir: Vector2 = Vector2.RIGHT
var target_position: Vector2 = Vector2.ZERO
var arrow_speed: float = 460.0
var max_travel_distance: float = 630.0
var traveled_distance: float = 0.0
var arrow_damage: float = 5.0
var fragment_damage: float = 4.0
var elevation_level: int = 0
var source_mob: Node = null

var burst_timer: float = 0.0
var current_burst_radius: float = 8.0
var fragment_base_angle: float = 0.0
var has_hit_player: bool = false
var trail_points: Array[Vector2] = []
var col_shape: CollisionShape2D = null


func _ready() -> void:
	add_to_group("nyx_crystal_arrows")
	monitoring = true
	monitorable = false
	_configure_layers()
	_setup_collision()
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	queue_redraw()


func setup_arrow(
	dir: Vector2,
	target_pos: Vector2,
	dmg_direct: float,
	dmg_fragment: float,
	speed: float,
	max_range: float,
	elev: int,
	owner_mob: Node = null
) -> void:
	travel_dir = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	target_position = target_pos
	arrow_damage = dmg_direct
	fragment_damage = dmg_fragment
	arrow_speed = speed
	max_travel_distance = maxf(180.0, max_range)
	elevation_level = clampi(elev, 0, 1)
	source_mob = owner_mob
	fragment_base_angle = travel_dir.angle()
	_configure_layers()


func _configure_layers() -> void:
	var layer_bit: int = 1 if elevation_level == 0 else 2
	collision_layer = 0
	collision_mask = layer_bit
	z_index = 24 if elevation_level == 1 else 6


func _setup_collision() -> void:
	if col_shape != null and is_instance_valid(col_shape):
		return
	col_shape = CollisionShape2D.new()
	var c: CircleShape2D = CircleShape2D.new()
	c.radius = 9.0
	col_shape.shape = c
	add_child(col_shape)


func _physics_process(delta: float) -> void:
	if phase == Phase.FLYING:
		_process_flying(delta)
	else:
		_process_splitting(delta)
	queue_redraw()


func _process_flying(delta: float) -> void:
	trail_points.append(global_position)
	if trail_points.size() > 7:
		trail_points.pop_front()

	var step: float = arrow_speed * delta
	global_position += travel_dir * step
	traveled_distance += step

	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if player != null and is_instance_valid(player) and player.get("is_dead") != true:
		var same_elev: bool = (int(player.get("current_elevation")) == elevation_level)
		if same_elev:
			var d_player: float = global_position.distance_to(player.global_position)
			if d_player <= 20.0:
				_apply_damage_to_player(player, arrow_damage)
				_trigger_fragment_split()
				return
			if d_player <= SPLIT_PROXIMITY_TO_PLAYER and traveled_distance >= 52.0:
				_trigger_fragment_split()
				return

	if traveled_distance >= max_travel_distance:
		_trigger_fragment_split()
		return

	if target_position != Vector2.ZERO and global_position.distance_to(target_position) <= 26.0 and traveled_distance >= 48.0:
		_trigger_fragment_split()


func _on_body_entered(body: Node2D) -> void:
	if phase != Phase.FLYING:
		return
	if body == source_mob:
		return
	if body is Player:
		var p: Player = body as Player
		if p.current_elevation == elevation_level and not p.is_dead:
			_apply_damage_to_player(p, arrow_damage)
			_trigger_fragment_split()
	elif body is StaticBody2D:
		_trigger_fragment_split()


func _trigger_fragment_split() -> void:
	if phase == Phase.SPLITTING:
		return
	phase = Phase.SPLITTING
	burst_timer = 0.0
	current_burst_radius = 8.0
	trail_points.clear()
	monitoring = false
	if col_shape != null and is_instance_valid(col_shape):
		col_shape.set_deferred("disabled", true)
	crystal_split.emit(global_position, FRAGMENT_BURST_MAX_RADIUS, FRAGMENT_COUNT)


func _process_splitting(delta: float) -> void:
	burst_timer += delta
	var prog: float = clampf(burst_timer / BURST_DURATION, 0.0, 1.0)
	# Crece desde un punto pequeño (8 px) hasta exactamente el 75% de la onda del Rey Gólem (236.25 px)
	var eased: float = 1.0 - pow(1.0 - prog, 1.85)
	current_burst_radius = lerpf(8.0, FRAGMENT_BURST_MAX_RADIUS, eased)

	if not has_hit_player and prog < 0.92:
		var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
		if player != null and is_instance_valid(player) and player.get("is_dead") != true:
			if int(player.get("current_elevation")) == elevation_level:
				var p_local: Vector2 = player.global_position - global_position
				var p_dist: float = p_local.length()
				var hit_frag: bool = false
				if current_burst_radius >= 12.0 and absf(p_dist - current_burst_radius) <= 18.0:
					hit_frag = true
				else:
					for i in range(FRAGMENT_COUNT):
						var ang: float = fragment_base_angle + (TAU / float(FRAGMENT_COUNT)) * float(i)
						var frag_pos: Vector2 = Vector2.from_angle(ang) * current_burst_radius
						if p_local.distance_to(frag_pos) <= 22.0:
							hit_frag = true
							break
				if hit_frag:
					_apply_damage_to_player(player, fragment_damage)

	if burst_timer >= BURST_DURATION:
		queue_free()


func _apply_damage_to_player(player: Node2D, dmg: float) -> void:
	if has_hit_player or player == null or not is_instance_valid(player):
		return
	has_hit_player = true
	if player.has_method("take_damage"):
		var inflicted: float = float(player.call("take_damage", dmg, global_position))
		if inflicted > 0.0:
			player_hit.emit(inflicted)
			if source_mob != null and is_instance_valid(source_mob):
				var prev_dmg = source_mob.get("damage_inflicted_to_player")
				if prev_dmg != null:
					source_mob.set("damage_inflicted_to_player", float(prev_dmg) + inflicted)


func _draw() -> void:
	if phase == Phase.FLYING:
		# Estela energética verde esmeralda
		for idx in range(trail_points.size()):
			var tp: Vector2 = trail_points[idx] - global_position
			var ratio: float = float(idx + 1) / float(maxi(1, trail_points.size()))
			draw_circle(tp, 3.8 * ratio, Color(0.16, 0.96, 0.56, 0.34 * ratio))

		# Flecha de cristal esmeralda afilada orientada a travel_dir
		var f: Vector2 = travel_dir
		var s: Vector2 = Vector2(-f.y, f.x)
		var arrow_pts: PackedVector2Array = PackedVector2Array([
			f * 18.0,
			f * 3.0 + s * 6.5,
			-f * 2.0 + s * 2.8,
			-f * 14.0 + s * 4.5,
			-f * 10.0,
			-f * 14.0 - s * 4.5,
			-f * 2.0 - s * 2.8,
			f * 3.0 - s * 6.5
		])
		draw_circle(Vector2.ZERO, 12.0, Color(0.10, 0.95, 0.52, 0.24))
		draw_colored_polygon(arrow_pts, Color(0.14, 0.92, 0.54, 0.96))
		var core_pts: PackedVector2Array = PackedVector2Array([
			f * 13.0,
			f * 1.0 + s * 2.6,
			-f * 9.0,
			f * 1.0 - s * 2.6
		])
		draw_colored_polygon(core_pts, Color(0.76, 1.0, 0.88, 0.95))
		draw_polyline(arrow_pts + PackedVector2Array([arrow_pts[0]]), Color(0.68, 1.0, 0.82, 0.92), 1.4)
		return

	# Fase SPLITTING: zona expansiva con 8 fragmentos de cristal esmeralda
	var prog: float = clampf(burst_timer / BURST_DURATION, 0.0, 1.0)
	var fade: float = clampf(1.0 - maxf(0.0, (prog - 0.62) / 0.38), 0.0, 1.0)
	var r: float = current_burst_radius

	draw_circle(Vector2.ZERO, r, Color(0.08, 0.86, 0.46, 0.14 * fade))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 44, Color(0.24, 1.0, 0.62, 0.88 * fade), 3.0)
	draw_arc(Vector2.ZERO, r * 0.72, 0.0, TAU, 36, Color(0.65, 1.0, 0.84, 0.42 * fade), 1.6)

	for i in range(FRAGMENT_COUNT):
		var ang: float = fragment_base_angle + (TAU / float(FRAGMENT_COUNT)) * float(i)
		var dir_i: Vector2 = Vector2.from_angle(ang)
		var side_i: Vector2 = Vector2(-dir_i.y, dir_i.x)
		var tip_pos: Vector2 = dir_i * r
		var tail_pos: Vector2 = dir_i * maxf(2.0, r - 22.0)
		draw_line(tail_pos, tip_pos, Color(0.22, 1.0, 0.62, 0.58 * fade), 2.2)

		var shard: PackedVector2Array = PackedVector2Array([
			tip_pos + dir_i * 9.0,
			tip_pos - dir_i * 2.0 + side_i * 4.5,
			tip_pos - dir_i * 11.0,
			tip_pos - dir_i * 2.0 - side_i * 4.5
		])
		draw_colored_polygon(shard, Color(0.18, 0.96, 0.58, 0.96 * fade))
		draw_circle(tip_pos, 3.2, Color(0.84, 1.0, 0.92, 0.92 * fade))

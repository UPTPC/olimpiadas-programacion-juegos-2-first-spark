extends Area2D
class_name TulpaWaterLance_JefeP2

## Lanza / Flecha fina de Agua a Presión disparada por Tulpa al recuperarse de 1.5s de parálisis
## si Rym permanece muy cerca. Visualmente es un rayo estrecho y veloz distinto a las olas y explosiones.

signal lance_hit_player(damage: float)
signal lance_resolved(did_hit: bool)

var travel_dir: Vector2 = Vector2.RIGHT
var lance_speed: float = 920.0
var max_range: float = 540.0
var traveled: float = 0.0
var lance_damage: float = 6.0
var lance_knockback: float = 260.0
var elevation_level: int = 0
var source_boss: Node = null
var is_mini_clone_lance: bool = false

var has_hit: bool = false
var trail_pts: Array[Vector2] = []
var col_shape: CollisionShape2D = null


func _ready() -> void:
	add_to_group("tulpa_water_lances")
	monitoring = true
	monitorable = false
	_configure_layers()
	_setup_collision()
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	queue_redraw()


func setup_lance(
	dir: Vector2,
	dmg: float,
	speed_px: float,
	range_px: float,
	elev: int,
	owner_boss: Node = null,
	mini_mode: bool = false
) -> void:
	travel_dir = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	lance_damage = maxf(1.5, dmg)
	lance_speed = maxf(420.0, speed_px)
	max_range = maxf(180.0, range_px)
	elevation_level = clampi(elev, 0, 1)
	source_boss = owner_boss
	is_mini_clone_lance = mini_mode
	rotation = travel_dir.angle()
	if is_inside_tree():
		global_rotation = travel_dir.angle()
	_configure_layers()
	queue_redraw()


func _configure_layers() -> void:
	var layer_bit: int = 1 if elevation_level == 0 else 2
	collision_layer = 0
	collision_mask = layer_bit
	z_index = 25 if elevation_level == 1 else 7


func _setup_collision() -> void:
	if col_shape != null and is_instance_valid(col_shape):
		return
	col_shape = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = Vector2(56.0 if not is_mini_clone_lance else 42.0, 10.0)
	col_shape.shape = rect
	add_child(col_shape)


func _physics_process(delta: float) -> void:
	trail_pts.append(global_position)
	if trail_pts.size() > 6:
		trail_pts.pop_front()

	var step: float = lance_speed * delta
	global_position += travel_dir * step
	traveled += step

	if not has_hit:
		var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
		if player != null and is_instance_valid(player) and player.get("is_dead") != true:
			if int(player.get("current_elevation")) == elevation_level:
				var local_p: Vector2 = to_local(player.global_position)
				var half_len: float = 34.0 if not is_mini_clone_lance else 26.0
				if absf(local_p.x) <= half_len and absf(local_p.y) <= 14.0:
					_apply_hit(player)
					return

	queue_redraw()
	if traveled >= max_range:
		lance_resolved.emit(has_hit)
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if has_hit or body == source_boss:
		return
	if body is Player:
		var p: Player = body as Player
		if p.current_elevation == elevation_level and not p.is_dead:
			_apply_hit(p)
	elif body is StaticBody2D:
		lance_resolved.emit(has_hit)
		queue_free()


func _apply_hit(player: Node2D) -> void:
	if has_hit:
		return
	has_hit = true
	if player.has_method("take_damage"):
		var inflicted: float = float(player.call("take_damage", lance_damage, global_position))
		if inflicted > 0.0:
			lance_hit_player.emit(inflicted)
			if source_boss != null and is_instance_valid(source_boss):
				var prev_dmg = source_boss.get("damage_inflicted_to_player")
				if prev_dmg != null:
					source_boss.set("damage_inflicted_to_player", float(prev_dmg) + inflicted)
	if player.get("knockback_velocity") != null:
		player.set("knockback_velocity", travel_dir * lance_knockback)
	lance_resolved.emit(true)
	queue_free()


func _draw() -> void:
	var scale_len: float = 1.0 if not is_mini_clone_lance else 0.78
	# Estela fina de alta presión
	for i in range(trail_pts.size()):
		var rel: Vector2 = to_local(trail_pts[i])
		var ratio: float = float(i + 1) / float(maxi(1, trail_pts.size()))
		draw_line(rel - Vector2(18.0 * scale_len, 0.0), rel, Color(0.32, 0.90, 1.0, 0.36 * ratio), 3.0 * ratio)

	# Rayo / flecha fina de agua a presión (estrecho, largo y afilado)
	var tip_x: float = 42.0 * scale_len
	var tail_x: float = -42.0 * scale_len
	draw_line(Vector2(tail_x, 0.0), Vector2(tip_x, 0.0), Color(0.14, 0.68, 1.0, 0.82), 9.0)
	draw_line(Vector2(tail_x + 6.0, 0.0), Vector2(tip_x + 4.0, 0.0), Color(0.78, 0.98, 1.0, 0.98), 3.6)

	var spear_head: PackedVector2Array = PackedVector2Array([
		Vector2(tip_x + 12.0, 0.0),
		Vector2(tip_x - 8.0, -6.5),
		Vector2(tip_x - 3.0, 0.0),
		Vector2(tip_x - 8.0, 6.5)
	])
	draw_colored_polygon(spear_head, Color(0.86, 1.0, 1.0, 0.98))
	draw_polyline(spear_head + PackedVector2Array([spear_head[0]]), Color(0.24, 0.88, 1.0, 0.95), 1.4)

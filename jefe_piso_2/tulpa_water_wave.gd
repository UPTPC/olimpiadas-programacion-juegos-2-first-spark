extends Area2D
class_name TulpaWaterWave_JefeP2

## Ola de Agua del Jefe del Piso 2 (Tulpa Hidromorfa)
## - Modo BACK_WAVE: ola en línea recta hacia atrás de longitud exacta 3x muro del Piso 1 (504.0 px).
## - Modo FRONT_PARTIAL: 1 o 2 olas parciales/hundidas en línea recta (horizontal o diagonal) pensadas para rodearse,
##   atravesables con Destello Negro evolucionado como recurso de emergencia (sin StaticBody2D bloqueante).

signal wave_passed_by_black_flash(wave: Area2D)
signal wave_hit_player(damage: float)
signal wave_resolved(did_hit: bool)

enum WaveMode {
	BACK_WAVE,
	FRONT_PARTIAL
}

var wave_mode: WaveMode = WaveMode.FRONT_PARTIAL
var travel_dir: Vector2 = Vector2.RIGHT
var wave_length: float = 190.0
var wave_thickness: float = 34.0
var travel_speed: float = 290.0
var max_travel_distance: float = 504.0
var traveled_distance: float = 0.0
var wave_damage: float = 5.0
var wave_knockback: float = 210.0
var elevation_level: int = 0
var source_boss: Node = null

var lifetime: float = 2.2
var anim_time: float = 0.0
var has_hit_player: bool = false
var black_flash_parted: bool = false
var parted_timer: float = 0.0
var col_shape: CollisionShape2D = null


func _ready() -> void:
	add_to_group("tulpa_passable_waves")
	monitoring = true
	monitorable = true
	_apply_wave_rotation()
	_configure_layers()
	_setup_collision()
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	queue_redraw()


func _snap_cardinal(dir: Vector2) -> Vector2:
	if dir.length_squared() < 0.0001:
		return Vector2.RIGHT
	if absf(dir.x) >= absf(dir.y):
		return Vector2.RIGHT if dir.x >= 0.0 else Vector2.LEFT
	return Vector2.DOWN if dir.y >= 0.0 else Vector2.UP


func _apply_wave_rotation() -> void:
	var target_rot: float = 0.0
	if wave_mode == WaveMode.BACK_WAVE:
		travel_dir = _snap_cardinal(travel_dir)
		if travel_dir == Vector2.RIGHT:
			target_rot = 0.0
		elif travel_dir == Vector2.DOWN:
			target_rot = PI * 0.5
		elif travel_dir == Vector2.LEFT:
			target_rot = PI
		else:
			target_rot = -PI * 0.5
	else:
		target_rot = travel_dir.angle()
	rotation = target_rot
	if is_inside_tree():
		global_rotation = target_rot


func setup_wave(
	mode: int,
	dir: Vector2,
	length_px: float,
	thickness_px: float,
	speed_px: float,
	max_dist_px: float,
	dmg: float,
	kb_force: float,
	elev: int,
	owner_boss: Node = null
) -> void:
	wave_mode = mode as WaveMode
	travel_dir = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	if wave_mode == WaveMode.BACK_WAVE:
		travel_dir = _snap_cardinal(travel_dir)
	wave_length = maxf(64.0, length_px)
	wave_thickness = maxf(20.0, thickness_px)
	travel_speed = maxf(60.0, speed_px)
	max_travel_distance = maxf(120.0, max_dist_px)
	wave_damage = maxf(1.0, dmg)
	wave_knockback = kb_force
	elevation_level = clampi(elev, 0, 1)
	source_boss = owner_boss
	_apply_wave_rotation()
	lifetime = clampf((max_travel_distance / travel_speed) + 0.45, 0.9, 4.0)
	_configure_layers()
	if is_inside_tree():
		_setup_collision()
	queue_redraw()


func _configure_layers() -> void:
	var layer_bit: int = 1 if elevation_level == 0 else 2
	collision_layer = 0
	collision_mask = layer_bit
	z_index = 21 if elevation_level == 1 else 3


func _setup_collision() -> void:
	if col_shape == null or not is_instance_valid(col_shape):
		col_shape = CollisionShape2D.new()
		add_child(col_shape)
	# Pivote/centro de la hitbox exactamente en el centro geométrico (0, 0) del conjunto
	col_shape.position = Vector2.ZERO
	col_shape.rotation = 0.0
	var rect: RectangleShape2D = RectangleShape2D.new()
	if wave_mode == WaveMode.BACK_WAVE:
		# Ola larga centrada en (0, 0) a lo largo de su eje cardinal (+X local rotado por cardinal)
		rect.size = Vector2(wave_length, wave_thickness)
	else:
		# Ola parcial frontal centrada en (0, 0) perpendicular a su avance
		rect.size = Vector2(wave_thickness, wave_length)
	col_shape.shape = rect


func pass_through_with_black_flash() -> void:
	if black_flash_parted:
		return
	black_flash_parted = true
	parted_timer = 0.28
	wave_passed_by_black_flash.emit(self)


func _physics_process(delta: float) -> void:
	anim_time += delta
	lifetime -= delta
	if parted_timer > 0.0:
		parted_timer = maxf(0.0, parted_timer - delta)
	if wave_mode == WaveMode.BACK_WAVE:
		_apply_wave_rotation()

	var step: float = travel_speed * delta
	global_position += travel_dir * step
	traveled_distance += step

	# Comprobación continua con Rym respetando Destello Negro evolucionado como recurso de emergencia
	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if player != null and is_instance_valid(player) and player.get("is_dead") != true:
		if int(player.get("current_elevation")) == elevation_level:
			var local_p: Vector2 = to_local(player.global_position)
			var half_x: float = (wave_length * 0.5) if wave_mode == WaveMode.BACK_WAVE else (wave_thickness * 0.5)
			var half_y: float = (wave_thickness * 0.5) if wave_mode == WaveMode.BACK_WAVE else (wave_length * 0.5)
			var inside_wave: bool = (absf(local_p.x) <= half_x + 12.0) and (absf(local_p.y) <= half_y + 12.0)
			if inside_wave:
				var is_bf: bool = (player.get("is_black_flashing") == true)
				var bf_evo: bool = (player.get("black_flash_evolved") == true)
				if is_bf and bf_evo:
					pass_through_with_black_flash()
				elif not has_hit_player and not is_bf and player.get("is_dashing") != true:
					_apply_wave_hit(player)

	queue_redraw()
	if traveled_distance >= max_travel_distance or lifetime <= 0.0:
		wave_resolved.emit(has_hit_player)
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		var p: Player = body as Player
		if p.current_elevation != elevation_level or p.is_dead:
			return
		if p.is_black_flashing and p.black_flash_evolved:
			pass_through_with_black_flash()
			return
		if not has_hit_player and not p.is_dashing and not p.is_black_flashing:
			_apply_wave_hit(p)


func _apply_wave_hit(player: Node2D) -> void:
	has_hit_player = true
	if player.has_method("take_damage"):
		var inflicted: float = float(player.call("take_damage", wave_damage, global_position))
		if inflicted > 0.0:
			wave_hit_player.emit(inflicted)
			if source_boss != null and is_instance_valid(source_boss):
				var prev_dmg = source_boss.get("damage_inflicted_to_player")
				if prev_dmg != null:
					source_boss.set("damage_inflicted_to_player", float(prev_dmg) + inflicted)
	if player.get("knockback_velocity") != null:
		player.set("knockback_velocity", travel_dir * wave_knockback)


func _draw() -> void:
	var fade: float = clampf(minf(lifetime * 2.5, (max_travel_distance - traveled_distance) / 60.0), 0.18, 1.0)
	var half_x: float = (wave_length * 0.5) if wave_mode == WaveMode.BACK_WAVE else (wave_thickness * 0.5)
	var half_y: float = (wave_thickness * 0.5) if wave_mode == WaveMode.BACK_WAVE else (wave_length * 0.5)
	var rect: Rect2 = Rect2(Vector2(-half_x, -half_y), Vector2(half_x * 2.0, half_y * 2.0))

	if wave_mode == WaveMode.BACK_WAVE:
		# Conjunto completo (rectángulo + punta de flecha) centrado exactamente en (0, 0) de -half_x a +half_x
		var arrow_len: float = minf(28.0, wave_length * 0.16)
		var body_end_x: float = half_x - arrow_len
		var body_rect: Rect2 = Rect2(Vector2(-half_x, -half_y), Vector2(wave_length - arrow_len, half_y * 2.0))
		draw_rect(body_rect, Color(0.08, 0.52, 0.96, 0.44 * fade))
		draw_rect(body_rect, Color(0.36, 0.88, 1.0, 0.88 * fade), false, 2.4)

		# Punta de flecha contenida exactamente hasta +half_x (misma simetría central y rotación cardinal)
		var prow: PackedVector2Array = PackedVector2Array([
			Vector2(half_x, 0.0),
			Vector2(body_end_x, -half_y * 1.15),
			Vector2(body_end_x + arrow_len * 0.28, 0.0),
			Vector2(body_end_x, half_y * 1.15)
		])
		draw_colored_polygon(prow, Color(0.68, 0.96, 1.0, 0.92 * fade))
		draw_polyline(prow + PackedVector2Array([prow[0]]), Color(0.86, 1.0, 1.0, 0.92 * fade), 1.6)
		for i in range(6):
			var lx: float = lerpf(-half_x + 18.0, body_end_x - 14.0, float(i) / 5.0)
			var crest_y: float = sin(anim_time * 9.0 + float(i) * 1.1) * (half_y * 0.45)
			draw_circle(Vector2(lx, crest_y), 7.2, Color(0.70, 0.96, 1.0, 0.65 * fade))
	else:
		# Ola parcial / hundida frontal (reutilizada también escalada 2.5x largo y 1.6x grosor en el ataque largo grande)
		var base_a: float = 0.28 if black_flash_parted else 0.54
		draw_rect(rect, Color(0.06, 0.42, 0.86, base_a * fade))
		draw_rect(rect, Color(0.42, 0.92, 1.0, 0.92 * fade), false, clampf(wave_thickness * 0.075, 2.4, 3.8))
		# Espuma y crestas escaladas proporcionalmente al largo y grosor real de la ola
		var crest_count: int = clampi(int(round(wave_length / 42.0)), 5, 13)
		var crest_radius: float = clampf(wave_thickness * 0.19, 5.5, 10.5)
		var crest_amp: float = clampf(half_x * 0.28, 3.5, 8.5)
		for i in range(crest_count):
			var t_c: float = float(i) / float(maxi(1, crest_count - 1))
			var ly: float = lerpf(-half_y + 14.0, half_y - 14.0, t_c)
			var cx: float = sin(anim_time * 10.0 + float(i)) * crest_amp
			draw_circle(Vector2(cx, ly), crest_radius, Color(0.76, 0.98, 1.0, 0.72 * fade))
		if black_flash_parted:
			draw_line(Vector2(-half_x - 10.0, 0.0), Vector2(half_x + 10.0, 0.0), Color(0.55, 0.35, 1.0, 0.95), 4.0)

extends Area2D
class_name AirBossWhirlwind_JefeP3

## Habilidad Especial — Torbellino de la Jefa del Piso 3 (Aire / Viento)
## - Aplica una atracción moderada sobre Rym hacia su centro (permite maniobrar o escapar con Dash).
## - Dentro de su rango, atrae hacia su centro los proyectiles activos y las nubes de efecto cercanas.
## - Unificación de efectos: cuando varias nubes/zonas de efecto convergen dentro del torbellino,
##   se fusionan ordenadamente en una sola nube combinada centrada en el vórtice (sin duplicar ni
##   superponer efectos desordenados) y se limpian completamente al disiparse el torbellino.

signal whirlwind_finished(whirlwind: Area2D)
signal whirlwind_effects_unified(whirlwind: Area2D, unified_effects: Array)

@export var pull_radius: float = 270.0
@export var cloud_pull_radius: float = 340.0
@export var cloud_absorb_radius: float = 82.0
@export var duration: float = 5.5
@export var player_pull_min_speed: float = 95.0
@export var player_pull_max_speed: float = 148.0
@export var projectile_pull_speed: float = 340.0
@export var cloud_pull_speed: float = 118.0
@export var elevation_level: int = 0

var elapsed_time: float = 0.0
var remaining_time: float = 5.5
var spin_angle: float = 0.0
var source_boss: Node2D = null
var col_shape: CollisionShape2D = null

var unified_cloud: Area2D = null
var absorbed_effects: Array[int] = []
var fusion_flash_timer: float = 0.0


func _ready() -> void:
	add_to_group("air_whirlwinds")
	remaining_time = duration
	monitoring = true
	monitorable = false
	_configure_layers()
	_setup_collision()
	queue_redraw()


func setup_whirlwind(
	radius_px: float = 270.0,
	dur_s: float = 5.5,
	elev: int = 0,
	owner_boss: Node2D = null
) -> void:
	pull_radius = maxf(140.0, radius_px)
	cloud_pull_radius = pull_radius * 1.26
	cloud_absorb_radius = maxf(56.0, pull_radius * (82.0 / 270.0))
	duration = maxf(2.0, dur_s)
	remaining_time = duration
	elevation_level = clampi(elev, 0, 1)
	source_boss = owner_boss
	_configure_layers()
	_setup_collision()
	queue_redraw()


func _configure_layers() -> void:
	var layer_bit: int = 1 if elevation_level == 0 else 2
	collision_layer = 0
	collision_mask = layer_bit
	z_index = 20 if elevation_level == 1 else 3


func _setup_collision() -> void:
	if col_shape == null or not is_instance_valid(col_shape):
		col_shape = CollisionShape2D.new()
		col_shape.name = "WhirlwindRange"
		add_child(col_shape)
	var circle: CircleShape2D = CircleShape2D.new()
	circle.radius = pull_radius
	col_shape.shape = circle


func _physics_process(delta: float) -> void:
	elapsed_time += delta
	remaining_time -= delta
	spin_angle += delta * 6.4
	if fusion_flash_timer > 0.0:
		fusion_flash_timer = maxf(0.0, fusion_flash_timer - delta)

	if unified_cloud != null and not is_instance_valid(unified_cloud):
		unified_cloud = null
		absorbed_effects.clear()

	var active_strength: float = clampf(elapsed_time / 0.35, 0.0, 1.0) * clampf(remaining_time / 0.45, 0.0, 1.0)
	if active_strength > 0.05:
		_pull_player(active_strength)
		_pull_active_projectiles(active_strength, delta)
		_pull_and_unify_effect_clouds(active_strength, delta)

	if unified_cloud != null and is_instance_valid(unified_cloud):
		unified_cloud.global_position = unified_cloud.global_position.lerp(global_position, clampf(delta * 10.0, 0.0, 1.0))

	queue_redraw()
	if remaining_time <= 0.0:
		_cleanup_hosted_cloud()
		whirlwind_finished.emit(self)
		queue_free()


func _cleanup_hosted_cloud() -> void:
	if unified_cloud != null and is_instance_valid(unified_cloud):
		if unified_cloud.has_method("consume_into_whirlwind"):
			unified_cloud.call("consume_into_whirlwind")
		else:
			unified_cloud.queue_free()
	unified_cloud = null
	absorbed_effects.clear()


func _exit_tree() -> void:
	_cleanup_hosted_cloud()


func _pull_player(strength: float) -> void:
	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if player == null or not is_instance_valid(player) or player.get("is_dead") == true:
		return
	if int(player.get("current_elevation")) != elevation_level:
		return
	var to_center: Vector2 = global_position - player.global_position
	var dist: float = to_center.length()
	if dist > pull_radius or dist < 14.0:
		return
	var dir: Vector2 = to_center / dist
	var tangent: Vector2 = Vector2(-dir.y, dir.x)
	# Atracción moderada que se suaviza en el borde exterior para dar margen claro de escape/maniobra
	var proximity: float = clampf(1.0 - (dist / maxf(1.0, pull_radius)), 0.0, 1.0)
	var pull_mag: float = lerpf(player_pull_min_speed, player_pull_max_speed, proximity) * strength
	var pull_vel: Vector2 = (dir * pull_mag) + (tangent * (pull_mag * 0.22))
	if player.has_method("apply_external_pull_velocity"):
		player.call("apply_external_pull_velocity", pull_vel)


func _pull_active_projectiles(strength: float, delta: float) -> void:
	var seen_ids: Dictionary = {}
	var proj_groups: Array[String] = [
		"air_wind_projectiles",
		"cuttable_projectiles",
		"tulpa_water_lances",
		"nyx_crystal_arrows",
		"water_jet_projectiles"
	]
	for grp: String in proj_groups:
		for node in get_tree().get_nodes_in_group(grp):
			if not is_instance_valid(node) or not (node is Node2D) or node.is_queued_for_deletion():
				continue
			var nid: int = node.get_instance_id()
			if seen_ids.has(nid):
				continue
			seen_ids[nid] = true

			var proj: Node2D = node as Node2D
			var p_elev = proj.get("elevation_level")
			if p_elev != null and int(p_elev) != elevation_level:
				continue
			var dist: float = global_position.distance_to(proj.global_position)
			if dist > pull_radius:
				continue

			if proj.has_method("apply_whirlwind_pull"):
				proj.call("apply_whirlwind_pull", global_position, projectile_pull_speed * strength, delta)
			else:
				_pull_generic_projectile(proj, strength, delta)


func _pull_generic_projectile(proj: Node2D, strength: float, delta: float) -> void:
	var to_center: Vector2 = global_position - proj.global_position
	var dist: float = to_center.length()
	if dist <= 18.0:
		proj.queue_free()
		return
	var inward: Vector2 = to_center / dist
	var swirl: Vector2 = Vector2(-inward.y, inward.x)
	var pull_vec: Vector2 = (inward * 0.85 + swirl * 0.35).normalized()
	proj.global_position += pull_vec * (projectile_pull_speed * 0.65 * strength) * delta

	var cur_dir = proj.get("direction")
	if cur_dir is Vector2 and (cur_dir as Vector2).length_squared() > 0.001:
		var new_d: Vector2 = (cur_dir as Vector2).normalized().lerp(pull_vec, clampf(delta * 5.8 * strength, 0.0, 1.0)).normalized()
		proj.set("direction", new_d)
		proj.rotation = new_d.angle()
	else:
		var t_dir = proj.get("travel_dir")
		if t_dir is Vector2 and (t_dir as Vector2).length_squared() > 0.001:
			var new_td: Vector2 = (t_dir as Vector2).normalized().lerp(pull_vec, clampf(delta * 5.8 * strength, 0.0, 1.0)).normalized()
			proj.set("travel_dir", new_td)
			proj.rotation = new_td.angle()


func _pull_and_unify_effect_clouds(strength: float, delta: float) -> void:
	var clouds_snapshot: Array = get_tree().get_nodes_in_group("air_effect_clouds")
	for node in clouds_snapshot:
		if not is_instance_valid(node) or not (node is Area2D) or node.is_queued_for_deletion():
			continue
		var cloud: Area2D = node as Area2D
		if cloud == unified_cloud:
			continue
		if cloud.get("is_consumed") == true:
			continue
		var c_elev = cloud.get("elevation_level")
		if c_elev != null and int(c_elev) != elevation_level:
			continue

		var dist: float = global_position.distance_to(cloud.global_position)
		if dist > cloud_pull_radius:
			continue

		# Si la nube converge dentro del núcleo del torbellino, se unifica ordenadamente
		if dist <= cloud_absorb_radius:
			_absorb_cloud_into_whirlwind(cloud)
			continue

		var proximity: float = clampf(1.0 - (dist / maxf(1.0, cloud_pull_radius)), 0.18, 1.0)
		var speed_now: float = cloud_pull_speed * lerpf(0.80, 1.45, proximity) * strength
		if cloud.has_method("apply_whirlwind_pull"):
			cloud.call("apply_whirlwind_pull", global_position, speed_now, delta)
		else:
			var dir: Vector2 = (global_position - cloud.global_position).normalized()
			cloud.global_position += dir * speed_now * delta


func _absorb_cloud_into_whirlwind(cloud: Area2D) -> void:
	var incoming: Array = []
	if cloud.has_method("get_active_effects"):
		incoming = cloud.call("get_active_effects") as Array
	else:
		var single_eff = cloud.get("cloud_effect")
		if single_eff != null:
			incoming.append(int(single_eff))

	if unified_cloud == null or not is_instance_valid(unified_cloud):
		unified_cloud = cloud
		if unified_cloud.has_method("set_whirlwind_hosted"):
			unified_cloud.call("set_whirlwind_hosted", true, remaining_time + 0.5)
		_sync_absorbed_effects_from_unified()
		fusion_flash_timer = 0.40
		whirlwind_effects_unified.emit(self, absorbed_effects.duplicate())
		return

	# Fusión ordenada en la nube unificada existente (sin duplicar efectos ni dejar nubes encimadas)
	if unified_cloud.has_method("merge_effects_from"):
		unified_cloud.call("merge_effects_from", incoming, remaining_time + 0.5)
	if cloud.has_method("consume_into_whirlwind"):
		cloud.call("consume_into_whirlwind")
	else:
		cloud.queue_free()

	_sync_absorbed_effects_from_unified()
	fusion_flash_timer = 0.50
	whirlwind_effects_unified.emit(self, absorbed_effects.duplicate())


func _sync_absorbed_effects_from_unified() -> void:
	absorbed_effects.clear()
	if unified_cloud != null and is_instance_valid(unified_cloud) and unified_cloud.has_method("get_active_effects"):
		var raw_arr: Array = unified_cloud.call("get_active_effects") as Array
		for e_v in raw_arr:
			var e_id: int = clampi(int(e_v), 0, 5)
			if not (e_id in absorbed_effects):
				absorbed_effects.append(e_id)
		absorbed_effects.sort()


func _accent_color_for_effect(eff_id: int) -> Color:
	match eff_id:
		0: # ICE
			return Color(0.58, 0.94, 1.0, 1.0)
		1: # DARKNESS
			return Color(0.64, 0.48, 0.98, 1.0)
		2: # FATIGUE
			return Color(0.98, 0.82, 0.38, 1.0)
		3: # SLIME_MANA
			return Color(0.76, 0.46, 1.0, 1.0)
		4: # SLIME_ACID
			return Color(0.42, 0.98, 0.46, 1.0)
		_: # SLIME_SLOW
			return Color(0.46, 0.90, 1.0, 1.0)


func _draw() -> void:
	var fade_in: float = clampf(elapsed_time / 0.35, 0.0, 1.0)
	var fade_out: float = clampf(remaining_time / 0.45, 0.0, 1.0)
	var alpha: float = fade_in * fade_out
	if alpha <= 0.01:
		return

	var has_absorbed: bool = not absorbed_effects.is_empty()
	var eff_n: int = absorbed_effects.size()

	# Zona de atracción exterior clara y legible
	draw_circle(Vector2.ZERO, pull_radius, Color(0.42, 0.88, 0.96, 0.06 * alpha))
	draw_arc(Vector2.ZERO, pull_radius, 0.0, TAU, 56, Color(0.56, 0.94, 0.98, 0.38 * alpha), 2.0)

	# Espirales concéntricas del torbellino (toman los colores unificados si absorbió nubes)
	for ring_i in range(4):
		var frac: float = float(ring_i + 1) / 4.0
		var rr: float = lerpf(22.0, pull_radius * 0.86, frac)
		var start_a: float = spin_angle * (1.45 - 0.25 * frac) + float(ring_i) * 1.35
		var span_a: float = PI * (1.15 - 0.15 * frac)
		var base_c: Color = Color(0.72, 0.96, 1.0, 1.0)
		if has_absorbed:
			base_c = base_c.lerp(_accent_color_for_effect(absorbed_effects[ring_i % eff_n]), 0.65)
		var col_r: Color = Color(base_c.r, base_c.g, base_c.b, (0.72 - 0.12 * frac) * alpha)
		draw_arc(Vector2.ZERO, rr, start_a, start_a + span_a, 28, col_r, 3.2 - frac * 1.2)
		draw_arc(Vector2.ZERO, rr * 0.92, start_a + PI, start_a + PI + span_a * 0.78, 22, Color(base_c.r, base_c.g, base_c.b, 0.46 * alpha), 2.0)

	# Corrientes en espiral convergiendo hacia el ojo del vórtice
	for stream_i in range(6):
		var base_a: float = (TAU / 6.0) * float(stream_i) + spin_angle * 0.85
		var pts: PackedVector2Array = PackedVector2Array()
		for seg in range(7):
			var t: float = float(seg) / 6.0
			var rad: float = lerpf(pull_radius * 0.82, 12.0, t)
			var ang: float = base_a + t * 2.1
			pts.append(Vector2(cos(ang) * rad, sin(ang) * rad * 0.88))
		var s_col: Color = Color(0.84, 0.99, 1.0, 0.38 * alpha)
		if has_absorbed:
			var ac: Color = _accent_color_for_effect(absorbed_effects[stream_i % eff_n])
			s_col = Color(ac.r, ac.g, ac.b, 0.50 * alpha)
		draw_polyline(pts, s_col, 2.0 if has_absorbed else 1.8)

	# Pulso visual al unificar efectos en el centro del vórtice
	if fusion_flash_timer > 0.0:
		var ff: float = clampf(fusion_flash_timer / 0.50, 0.0, 1.0)
		draw_arc(Vector2.ZERO, lerpf(28.0, cloud_absorb_radius * 1.35, 1.0 - ff), 0.0, TAU, 32, Color(0.95, 1.0, 1.0, 0.82 * ff), 3.2)

	# Ojo central del torbellino escalado proporcionalmente al radio (+35%)
	var eye_scale: float = clampf(pull_radius / 270.0, 0.75, 1.80)
	var eye_r: float = (18.0 * eye_scale) + 3.0 * sin(elapsed_time * 9.0)
	draw_circle(Vector2.ZERO, eye_r, Color(0.76, 0.98, 1.0, 0.42 * alpha))
	draw_circle(Vector2.ZERO, eye_r * 0.52, Color(0.96, 1.0, 1.0, 0.85 * alpha))
	draw_arc(Vector2.ZERO, eye_r + 6.0 * eye_scale, -spin_angle * 1.8, -spin_angle * 1.8 + PI * 1.4, 28, Color(0.90, 1.0, 1.0, 0.88 * alpha), 2.6)

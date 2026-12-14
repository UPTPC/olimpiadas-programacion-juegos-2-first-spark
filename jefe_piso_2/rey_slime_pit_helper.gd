extends Node2D

## Controlador compartido de la Sala Especial del Rey Slime y su cinemática de caída (5.0 s):
## 1. Grietas luminosas cian/oscuras bajo Rym y la fusión + escombros + temblor progresivo (0.0 -> 3.8 s).
## 2. Apertura de boquete/agujero + caída vertical de Rym con estela de viento y fundido oscuro (3.8 -> 5.0 s).
## 3. Aterrizaje en la Sala Especial del Rey Slime (1480x1100 px, temática cian/gelatinosa subterránea) +
##    caída aérea del Rey Slime con ondas gelatinosas + Portal de Retorno a Mazmorra o Arena de Pruebas.

signal ritual_started
signal rey_slime_spawned(boss: Node2D, spawn_with_ai: bool)
signal returned_from_special_room

const REY_SLIME_SCENE: PackedScene = preload("res://jefe_piso_2/rey_slime.tscn")

const RITUAL_TOTAL_DURATION: float = 5.0
const CRACK_PHASE_DURATION: float = 3.8
const ARENA_CENTER: Vector2 = Vector2(0.0, -48000.0)
const ARENA_SIZE: Vector2 = Vector2(1480.0, 1100.0) # Mayor que sala normal, menor que sala del Serafín (1856x1856)

var floor_layer: Node2D = null
var world_y_sort: Node2D = null
var player: Player = null
var banner_label: Label = null
var camera_zones_layer: Node2D = null
var zone_camera: ZoneCameraController = null
var from_test_arena: bool = false

var arena_built: bool = false
var ritual_active: bool = false
var ritual_elapsed: float = 0.0
var arena_active: bool = false
var portal_active: bool = false
var spawn_ai_enabled: bool = true
var pending_disable_ai_after_drop: bool = false

var fusion_epicenter: Vector2 = Vector2.ZERO
var sinkhole_pos: Vector2 = Vector2.ZERO
var return_pos: Vector2 = Vector2.ZERO
var return_elev: int = 0
var saved_player_scale: Vector2 = Vector2.ONE

var ritual_fx_node: Node2D = null
var return_portal_node: Node2D = null
var active_boss: Node2D = null
var fade_layer: CanvasLayer = null
var fade_rect: ColorRect = null
var post_land_fade_timer: float = 0.0

var crack_branches: Array[Dictionary] = []
var debris_particles: Array[Dictionary] = []


func setup_controller(
	p_floor_layer: Node2D,
	p_world_y_sort: Node2D,
	p_player: Player,
	p_banner_label: Label,
	p_cam_zones_layer: Node2D = null,
	p_zone_camera: ZoneCameraController = null,
	p_from_test_arena: bool = false
) -> void:
	floor_layer = p_floor_layer
	world_y_sort = p_world_y_sort
	player = p_player
	banner_label = p_banner_label
	camera_zones_layer = p_cam_zones_layer
	zone_camera = p_zone_camera
	from_test_arena = p_from_test_arena
	_ensure_fade_layer()


func _exit_tree() -> void:
	if player != null and is_instance_valid(player):
		player.scale = saved_player_scale
		player.modal_movement_locked = false
	if fade_layer != null and is_instance_valid(fade_layer):
		fade_layer.queue_free()
	GameState.in_rey_slime_special_room = false


func is_busy_or_inside_arena() -> bool:
	return ritual_active or arena_active


func _ensure_fade_layer() -> void:
	if fade_layer != null and is_instance_valid(fade_layer):
		return
	fade_layer = CanvasLayer.new()
	fade_layer.name = "ReySlimePitFadeLayer"
	fade_layer.layer = 30
	add_child(fade_layer)

	fade_rect = ColorRect.new()
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_rect.color = Color(0.01, 0.04, 0.08, 0.0)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_rect.visible = false
	fade_layer.add_child(fade_rect)


func start_pitfall_sequence(epicenter: Vector2, with_ai: bool = true) -> bool:
	if ritual_active or arena_active or GameState.in_rey_slime_special_room:
		return false
	if player == null or not is_instance_valid(player) or world_y_sort == null:
		return false

	ritual_active = true
	ritual_elapsed = 0.0
	spawn_ai_enabled = with_ai
	fusion_epicenter = epicenter
	sinkhole_pos = player.global_position
	return_pos = player.global_position
	return_elev = player.current_elevation
	saved_player_scale = player.scale

	_generate_crack_and_debris_seeds()

	if ritual_fx_node != null and is_instance_valid(ritual_fx_node):
		ritual_fx_node.queue_free()
	ritual_fx_node = Node2D.new()
	ritual_fx_node.name = "ReySlimeGroundShatterFX"
	ritual_fx_node.z_index = -3
	ritual_fx_node.add_to_group("rey_slime_ritual")
	world_y_sort.add_child(ritual_fx_node)
	ritual_fx_node.draw.connect(_on_draw_ground_shatter_fx)

	player._show_popup("¡EL SUELO SE RESQUEBRAJA! CEDIENDO AL ABISMO CIAN...", Color(0.08, 0.88, 1.0))
	if banner_label != null:
		banner_label.text = "¡FRACTURA SUBTERRÁNEA!  |  EL SUELO CEDE HACIA LA SALA ESPECIAL DEL REY SLIME (5.0 s)"

	ritual_started.emit()
	return true


func _generate_crack_and_debris_seeds() -> void:
	crack_branches.clear()
	for i in range(11):
		var base_a: float = (TAU / 11.0) * float(i) + randf_range(-0.16, 0.16)
		var seg_angles: Array[float] = [
			base_a,
			base_a + randf_range(-0.34, 0.34),
			base_a + randf_range(-0.48, 0.48),
			base_a + randf_range(-0.38, 0.38)
		]
		crack_branches.append({
			"angles": seg_angles,
			"len": randf_range(95.0, 165.0)
		})

	debris_particles.clear()
	for j in range(18):
		debris_particles.append({
			"offset": Vector2(randf_range(-115.0, 115.0), randf_range(-75.0, 75.0)),
			"speed": randf_range(48.0, 118.0),
			"phase": randf(),
			"size": randf_range(3.2, 6.8)
		})


func _physics_process(delta: float) -> void:
	if post_land_fade_timer > 0.0:
		post_land_fade_timer = maxf(0.0, post_land_fade_timer - delta)
		if fade_rect != null:
			var f_a: float = clampf(post_land_fade_timer / 0.38, 0.0, 1.0)
			fade_rect.color.a = f_a
			fade_rect.visible = f_a > 0.01

	if pending_disable_ai_after_drop and active_boss != null and is_instance_valid(active_boss):
		if active_boss.get("is_intro_dropping") == false:
			pending_disable_ai_after_drop = false
			rey_slime_spawned.emit(active_boss, false)

	if ritual_active:
		_process_ritual_sequence(delta)
		return

	if arena_active and portal_active and return_portal_node != null and is_instance_valid(return_portal_node):
		return_portal_node.queue_redraw()
		if player != null and is_instance_valid(player) and player.global_position.distance_to(return_portal_node.global_position) <= 70.0:
			_complete_return_from_special_room()


func _process_ritual_sequence(delta: float) -> void:
	ritual_elapsed += delta
	var total_prog: float = clampf(ritual_elapsed / RITUAL_TOTAL_DURATION, 0.0, 1.0)

	# Mientras se agrieta el suelo antes de abrirse el boquete, el epicentro bajo Rym sigue sus pies
	if ritual_elapsed < CRACK_PHASE_DURATION and player != null and is_instance_valid(player):
		sinkhole_pos = sinkhole_pos.lerp(player.global_position, clampf(delta * 5.5, 0.0, 1.0))
		player.add_camera_shake(lerpf(1.2, 4.4, ritual_elapsed / CRACK_PHASE_DURATION))

	# Fase de apertura de boquete y caída vertical de Rym (3.8 -> 5.0 s)
	if ritual_elapsed >= CRACK_PHASE_DURATION and player != null and is_instance_valid(player):
		var fall_prog: float = clampf((ritual_elapsed - CRACK_PHASE_DURATION) / (RITUAL_TOTAL_DURATION - CRACK_PHASE_DURATION), 0.0, 1.0)
		player.modal_movement_locked = true
		player.velocity = Vector2.ZERO
		var target_fall_pos: Vector2 = sinkhole_pos + Vector2(0.0, 56.0 * fall_prog * fall_prog)
		player.global_position = player.global_position.lerp(target_fall_pos, clampf(delta * 14.0, 0.0, 1.0))
		var shrink: float = lerpf(1.0, 0.22, fall_prog)
		player.scale = saved_player_scale * shrink
		player.add_camera_shake(4.8)

		if fade_rect != null:
			fade_rect.visible = true
			fade_rect.color = Color(0.01, 0.04, 0.08, clampf(pow(fall_prog, 1.35) * 0.98, 0.0, 0.98))

	if ritual_fx_node != null and is_instance_valid(ritual_fx_node):
		ritual_fx_node.queue_redraw()

	if total_prog >= 1.0:
		ritual_active = false
		if ritual_fx_node != null and is_instance_valid(ritual_fx_node):
			ritual_fx_node.queue_free()
		ritual_fx_node = null
		_enter_rey_slime_special_room()


func _on_draw_ground_shatter_fx() -> void:
	if ritual_fx_node == null or not is_instance_valid(ritual_fx_node):
		return
	var crack_prog: float = clampf(ritual_elapsed / CRACK_PHASE_DURATION, 0.0, 1.0)
	var hole_prog: float = clampf((ritual_elapsed - CRACK_PHASE_DURATION) / (RITUAL_TOTAL_DURATION - CRACK_PHASE_DURATION), 0.0, 1.0)

	# 1. Vórtice de absorción cian en el epicentro de la fusión (si dista de Rym)
	if fusion_epicenter.distance_to(sinkhole_pos) > 32.0:
		var v_rad: float = lerpf(24.0, 74.0, crack_prog) * (1.0 - hole_prog * 0.7)
		ritual_fx_node.draw_circle(fusion_epicenter, v_rad, Color(0.08, 0.88, 1.0, 0.36))
		ritual_fx_node.draw_line(fusion_epicenter, sinkhole_pos, Color(0.14, 0.92, 1.0, 0.68 * crack_prog), 3.0)

	# 2. Resplandor subterráneo bajo las grietas
	ritual_fx_node.draw_circle(sinkhole_pos, lerpf(28.0, 138.0, crack_prog), Color(0.06, 0.78, 0.98, 0.16 * crack_prog))

	# 3. Grietas irregulares oscuras y cian brillante irradiando bajo Rym
	for b_info: Dictionary in crack_branches:
		var angs: Array = b_info["angles"] as Array
		var max_len: float = float(b_info["len"]) * crack_prog
		var cur_pt: Vector2 = sinkhole_pos
		for s_idx in range(angs.size()):
			var seg_len: float = max_len * 0.25
			var next_pt: Vector2 = cur_pt + Vector2.from_angle(float(angs[s_idx])) * seg_len
			ritual_fx_node.draw_line(cur_pt, next_pt, Color(0.02, 0.03, 0.06, 0.95), 5.2 - float(s_idx) * 0.9)
			ritual_fx_node.draw_line(cur_pt, next_pt, Color(0.10, 0.92, 1.0, 0.92), 2.2 - float(s_idx) * 0.35)
			cur_pt = next_pt

	# 4. Apertura del boquete abisal cuando el suelo cede (3.8 -> 5.0 s)
	if hole_prog > 0.001:
		var hole_rx: float = lerpf(16.0, 108.0, hole_prog)
		var hole_ry: float = lerpf(11.0, 74.0, hole_prog)
		var hole_pts: PackedVector2Array = PackedVector2Array()
		var rim_pts: PackedVector2Array = PackedVector2Array()
		for k in range(18):
			var a: float = (TAU / 18.0) * float(k)
			var jag: float = 0.84 + 0.22 * sin(float(k) * 2.7 + 1.1)
			var p: Vector2 = sinkhole_pos + Vector2(cos(a) * hole_rx * jag, sin(a) * hole_ry * jag)
			hole_pts.append(p)
			rim_pts.append(p)
		rim_pts.append(hole_pts[0])
		ritual_fx_node.draw_colored_polygon(hole_pts, Color(0.01, 0.02, 0.05, 0.98))
		ritual_fx_node.draw_polyline(rim_pts, Color(0.12, 0.94, 1.0, 0.95), 3.2, true)

		# Estelas verticales de viento alrededor de Rym mientras cae por el boquete
		if player != null and is_instance_valid(player):
			var p_pos: Vector2 = player.global_position
			for w in range(6):
				var wx: float = p_pos.x - 30.0 + float(w) * 12.0
				var wy: float = p_pos.y - 12.0 - fmod(ritual_elapsed * 240.0 + float(w) * 19.0, 52.0)
				ritual_fx_node.draw_line(Vector2(wx, wy), Vector2(wx, wy - 36.0), Color(0.72, 0.99, 1.0, 0.78), 2.0)

	# 5. Escombros de roca y chispas cian cayendo hacia las grietas
	for d_info: Dictionary in debris_particles:
		var base_off: Vector2 = d_info["offset"] as Vector2
		var spd: float = float(d_info["speed"])
		var ph: float = fmod(float(d_info["phase"]) + ritual_elapsed * (spd / 95.0), 1.0)
		var d_pos: Vector2 = sinkhole_pos + base_off * (1.0 - ph * 0.65) + Vector2(0.0, ph * 34.0)
		var sz: float = float(d_info["size"]) * (1.0 - ph * 0.4)
		ritual_fx_node.draw_rect(Rect2(d_pos - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), Color(0.18, 0.34, 0.44, 0.88))
		ritual_fx_node.draw_circle(d_pos + Vector2(0.0, -3.0), sz * 0.35, Color(0.14, 0.94, 1.0, 0.76))

	var fnt: Font = ThemeDB.fallback_font
	if fnt != null:
		var msg: String = "¡SUELO CEDIENDO!" if hole_prog > 0.01 else ("¡SUELO RESQUEBRAJÁNDOSE! (%.1f s)" % maxf(0.0, RITUAL_TOTAL_DURATION - ritual_elapsed))
		ritual_fx_node.draw_string(fnt, sinkhole_pos + Vector2(-150.0, -108.0), msg, HORIZONTAL_ALIGNMENT_CENTER, 300.0, 13, Color(0.65, 0.99, 1.0, 0.98))


func _ensure_special_room_built() -> void:
	if arena_built or floor_layer == null:
		return
	arena_built = true

	var half_w: float = ARENA_SIZE.x * 0.5 # 740 px
	var half_h: float = ARENA_SIZE.y * 0.5 # 550 px
	var wall_t: float = 64.0

	var arena_vis: Node2D = Node2D.new()
	arena_vis.name = "ReySlimeSubterraneanArena"
	arena_vis.position = ARENA_CENTER
	arena_vis.z_index = -18
	floor_layer.add_child(arena_vis)
	arena_vis.draw.connect(func() -> void:
		var outer_rect: Rect2 = Rect2(Vector2(-half_w - 48.0, -half_h - 48.0), ARENA_SIZE + Vector2(96.0, 96.0))
		var floor_rect: Rect2 = Rect2(Vector2(-half_w, -half_h), ARENA_SIZE)
		# Roca abisal exterior + suelo gelatinoso cian subterráneo
		arena_vis.draw_rect(outer_rect, Color(0.02, 0.05, 0.09, 1.0))
		arena_vis.draw_rect(floor_rect, Color(0.04, 0.11, 0.17, 1.0))

		# Iluminación ambiental cian/subterránea radial + haz de luz del boquete superior en el centro
		arena_vis.draw_circle(Vector2.ZERO, 540.0, Color(0.06, 0.48, 0.64, 0.12))
		arena_vis.draw_circle(Vector2.ZERO, 330.0, Color(0.08, 0.78, 0.96, 0.14))
		arena_vis.draw_circle(Vector2(0.0, -20.0), 155.0, Color(0.32, 0.95, 1.0, 0.15))

		# Venas bioluminiscentes gelatinosas y cuadrícula alquímica
		var gx: float = -half_w + 92.0
		while gx < half_w:
			arena_vis.draw_line(Vector2(gx, -half_h), Vector2(gx, half_h), Color(0.08, 0.42, 0.56, 0.34), 1.2)
			gx += 92.0
		var gy: float = -half_h + 92.0
		while gy < half_h:
			arena_vis.draw_line(Vector2(-half_w, gy), Vector2(half_w, gy), Color(0.08, 0.42, 0.56, 0.34), 1.2)
			gy += 92.0

		arena_vis.draw_arc(Vector2.ZERO, 165.0, 0.0, TAU, 56, Color(0.14, 0.92, 1.0, 0.32), 2.4)
		arena_vis.draw_arc(Vector2.ZERO, 360.0, 0.0, TAU, 72, Color(0.08, 0.82, 0.98, 0.22), 2.0)

		# Formaciones cristalinas cian en las esquinas y bordes de la caverna
		var crystal_spots: Array[Vector2] = [
			Vector2(-half_w + 34.0, -half_h + 34.0),
			Vector2(half_w - 34.0, -half_h + 34.0),
			Vector2(-half_w + 34.0, half_h - 34.0),
			Vector2(half_w - 34.0, half_h - 34.0),
			Vector2(0.0, -half_h + 24.0),
			Vector2(0.0, half_h - 24.0)
		]
		for c_pos: Vector2 in crystal_spots:
			arena_vis.draw_circle(c_pos, 26.0, Color(0.08, 0.88, 1.0, 0.22))
			var c_poly: PackedVector2Array = PackedVector2Array([
				c_pos + Vector2(0.0, -18.0),
				c_pos + Vector2(14.0, -2.0),
				c_pos + Vector2(8.0, 14.0),
				c_pos + Vector2(-10.0, 14.0),
				c_pos + Vector2(-15.0, -4.0)
			])
			arena_vis.draw_colored_polygon(c_poly, Color(0.16, 0.92, 1.0, 0.65))

		arena_vis.draw_rect(floor_rect, Color(0.10, 0.90, 1.0, 0.88), false, 6.0)
	)
	arena_vis.queue_redraw()

	# Colisiones periféricas cerradas de la Sala Especial
	var walls_cfg: Array[Dictionary] = [
		{"pos": ARENA_CENTER + Vector2(0.0, -half_h - wall_t * 0.5), "size": Vector2(ARENA_SIZE.x + wall_t * 2.0, wall_t)},
		{"pos": ARENA_CENTER + Vector2(0.0, half_h + wall_t * 0.5), "size": Vector2(ARENA_SIZE.x + wall_t * 2.0, wall_t)},
		{"pos": ARENA_CENTER + Vector2(-half_w - wall_t * 0.5, 0.0), "size": Vector2(wall_t, ARENA_SIZE.y)},
		{"pos": ARENA_CENTER + Vector2(half_w + wall_t * 0.5, 0.0), "size": Vector2(wall_t, ARENA_SIZE.y)}
	]
	for cfg: Dictionary in walls_cfg:
		var wb: StaticBody2D = StaticBody2D.new()
		wb.position = cfg["pos"] as Vector2
		wb.collision_layer = 1
		wb.collision_mask = 1
		var wc: CollisionShape2D = CollisionShape2D.new()
		var wr: RectangleShape2D = RectangleShape2D.new()
		wr.size = cfg["size"] as Vector2
		wc.shape = wr
		wb.add_child(wc)
		floor_layer.add_child(wb)

	if camera_zones_layer != null:
		var zone: CameraZone = CameraZone.new()
		zone.position = ARENA_CENTER
		zone.collision_layer = 4
		zone.collision_mask = 7
		zone.monitoring = true
		zone.monitorable = true
		zone.zone_name = "SALA_ESPECIAL_REY_SLIME"
		zone.zone_priority = 5
		zone.zone_elevation_level = 0
		zone.room_bounds_size = ARENA_SIZE
		zone.frame_padding_px = Vector2(64.0, 64.0)
		zone.auto_fit_to_room_bounds = true
		zone.mode = CameraZone.CameraMode.COMBAT_FRAME
		zone.room_player_bias = 0.25
		zone.clamp_follow_to_bounds = true
		var zcol: CollisionShape2D = CollisionShape2D.new()
		var zshape: RectangleShape2D = RectangleShape2D.new()
		zshape.size = ARENA_SIZE
		zcol.shape = zshape
		zone.add_child(zcol)
		camera_zones_layer.add_child(zone)
		if zone_camera != null:
			zone_camera.register_zone(zone)


func _enter_rey_slime_special_room() -> void:
	if player == null or not is_instance_valid(player) or world_y_sort == null:
		return
	_ensure_special_room_built()

	GameState.in_rey_slime_special_room = true
	arena_active = true
	portal_active = false
	post_land_fade_timer = 0.38

	# Rym aterriza en la zona central de la Sala Especial
	player.scale = saved_player_scale
	player.modal_movement_locked = false
	player.set_elevation_level(0)
	player.global_position = ARENA_CENTER + Vector2(0.0, 150.0)
	player.velocity = Vector2.ZERO
	player.add_camera_shake(3.0)
	if zone_camera != null:
		zone_camera.snap_to_player_zone()

	# El Rey Slime cae desde lo alto frente al centro con impacto de ondas gelatinosas
	var boss: Node2D = REY_SLIME_SCENE.instantiate() as Node2D
	if boss != null:
		boss.position = ARENA_CENTER + Vector2(0.0, -95.0)
		boss.set("arena_center", ARENA_CENTER)
		boss.set("arena_half_extents", ARENA_SIZE * 0.5 - Vector2(96.0, 96.0))
		boss.z_index = 2
		if boss is CollisionObject2D:
			(boss as CollisionObject2D).collision_layer = 1
			(boss as CollisionObject2D).collision_mask = 1
		if boss.has_signal("boss_defeated"):
			boss.connect("boss_defeated", _on_rey_slime_defeated)
		world_y_sort.add_child(boss)
		if boss.has_method("start_sky_drop_intro"):
			boss.call("start_sky_drop_intro", 0.72)
		active_boss = boss
		if spawn_ai_enabled:
			pending_disable_ai_after_drop = false
			rey_slime_spawned.emit(boss, true)
		else:
			pending_disable_ai_after_drop = true

	player._show_popup("¡CAVIDAD SUBTERRÁNEA — REY SLIME!", Color(0.08, 0.88, 1.0))
	if banner_label != null:
		banner_label.text = "SALA ESPECIAL DEL REY SLIME (500 HP)  |  ¡DERROTA AL SOBERANO CIAN!"


func _on_rey_slime_defeated(_boss: Node2D) -> void:
	active_boss = null
	pending_disable_ai_after_drop = false
	portal_active = true

	if return_portal_node != null and is_instance_valid(return_portal_node):
		return_portal_node.queue_free()

	return_portal_node = Node2D.new()
	return_portal_node.name = "ReySlimeReturnPortal"
	return_portal_node.position = ARENA_CENTER
	return_portal_node.z_index = 5
	world_y_sort.add_child(return_portal_node)
	var dest_txt: String = "PORTAL -> ARENA DE PRUEBAS" if from_test_arena else "PORTAL -> MAZMORRA"
	return_portal_node.draw.connect(func() -> void:
		var t_sec: float = float(Time.get_ticks_msec()) * 0.004
		var r_outer: float = 54.0 + sin(t_sec) * 4.5
		return_portal_node.draw_circle(Vector2.ZERO, r_outer, Color(0.08, 0.88, 1.0, 0.36))
		return_portal_node.draw_circle(Vector2.ZERO, 30.0, Color(0.75, 1.0, 1.0, 0.80))
		return_portal_node.draw_arc(Vector2.ZERO, r_outer + 6.0, t_sec, t_sec + PI * 1.5, 32, Color("#FACC15"), 3.2)
		var fnt: Font = ThemeDB.fallback_font
		if fnt != null:
			return_portal_node.draw_string(fnt, Vector2(-130.0, -70.0), dest_txt, HORIZONTAL_ALIGNMENT_CENTER, 260.0, 12, Color(0.68, 0.99, 1.0, 0.98))
	)
	return_portal_node.queue_redraw()

	if player != null and is_instance_valid(player):
		player._show_popup("¡REY SLIME DERROTADO! CRUZA EL PORTAL CIAN PARA REGRESAR", Color("#FACC15"))
	if banner_label != null:
		banner_label.text = "¡REY SLIME DERROTADO!  |  ENTRA AL PORTAL CIAN CENTRAL PARA REGRESAR"


func _cleanup_special_room_entities() -> void:
	var special_rect: Rect2 = Rect2(ARENA_CENTER - ARENA_SIZE * 0.70, ARENA_SIZE * 1.40)
	if get_tree() == null:
		return
	for sl in get_tree().get_nodes_in_group("slimes"):
		if is_instance_valid(sl) and sl is Node2D and special_rect.has_point((sl as Node2D).global_position):
			sl.queue_free()
	for pd in get_tree().get_nodes_in_group("slime_puddles"):
		if is_instance_valid(pd) and pd is Node2D and special_rect.has_point((pd as Node2D).global_position):
			pd.queue_free()
	if active_boss != null and is_instance_valid(active_boss):
		active_boss.queue_free()
	active_boss = null


func _complete_return_from_special_room() -> void:
	portal_active = false
	arena_active = false
	ritual_active = false
	pending_disable_ai_after_drop = false
	GameState.in_rey_slime_special_room = false

	if return_portal_node != null and is_instance_valid(return_portal_node):
		return_portal_node.queue_free()
	return_portal_node = null

	_cleanup_special_room_entities()
	post_land_fade_timer = 0.30
	if fade_rect != null:
		fade_rect.visible = true
		fade_rect.color.a = 0.85

	if player != null and is_instance_valid(player):
		player.scale = saved_player_scale
		player.modal_movement_locked = false
		player.set_elevation_level(return_elev)
		player.global_position = return_pos
		player.velocity = Vector2.ZERO
		player._show_popup("REGRESO DE LA SALA DEL REY SLIME", Color(0.38, 0.96, 1.0))
	if zone_camera != null:
		zone_camera.snap_to_player_zone()

	returned_from_special_room.emit()


func force_abort_and_return() -> void:
	if not ritual_active and not arena_active:
		return
	if ritual_fx_node != null and is_instance_valid(ritual_fx_node):
		ritual_fx_node.queue_free()
	ritual_fx_node = null
	_complete_return_from_special_room()

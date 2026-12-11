extends Camera2D
class_name ZoneCameraController

## Controlador de Cámara por Zonas (Camera2D).
## Gestiona transiciones suaves de posición y zoom según los Area2D (CameraZone) que atraviesa Rym:
## - FIXED_ROOM:    Cámara bloqueada/fija centrada en la sala inicial.
## - TUNNEL_FOLLOW: Cámara siguiendo a Rym con acercamiento (mini zoom ~1.15 - 1.20) para cerrar el encuadre.
## - COMBAT_FRAME:  Cámara encuadrada a la sala de combate (calcula posición y zoom automático o manual).

signal active_zone_changed(zone: CameraZone, mode_label: String)

@export_group("Referencias")
@export var target_player_path: NodePath
@export var initial_zone_path: NodePath

@export_group("Ajustes Globales por Defecto")
@export var default_zoom: Vector2 = Vector2(1.0, 1.0)
@export var default_tunnel_zoom: Vector2 = Vector2(1.18, 1.18)
@export var default_position_smooth_speed: float = 6.5
@export var default_zoom_smooth_speed: float = 5.5
@export var follow_vertical_offset: float = -20.0
@export var min_auto_zoom: float = 0.55
@export var max_auto_zoom: float = 1.35

const THRESHOLD_HYSTERESIS_PX: float = 14.0
const ZONE_SWITCH_DEBOUNCE_SEC: float = 0.14

var target_player: Node2D = null
var registered_zones: Array[CameraZone] = []
var active_zones: Array[CameraZone] = []
var current_zone: CameraZone = null
var zone_switch_cooldown: float = 0.0
var shake_strength: float = 0.0
var zoom_multiplier: Vector2 = Vector2.ONE


func _ready() -> void:
	# La interpolación la controlamos explícitamente por zona para transiciones exactas entre modos
	position_smoothing_enabled = false
	make_current()
	_resolve_player_reference()
	_connect_all_camera_zones()
	# Diferido para garantizar que todas las CameraZone y Player ya ejecutaron su _ready()
	_activate_initial_zone.call_deferred()


func _resolve_player_reference() -> void:
	if not target_player_path.is_empty():
		target_player = get_node_or_null(target_player_path) as Node2D
	if target_player == null:
		target_player = get_tree().get_first_node_in_group("player") as Node2D

	if target_player != null:
		if target_player.has_method("bind_external_camera_controller"):
			target_player.call("bind_external_camera_controller", self)
		else:
			var player_cam: Camera2D = target_player.get_node_or_null("Camera2D") as Camera2D
			if player_cam:
				player_cam.enabled = false


func _connect_all_camera_zones() -> void:
	for node in get_tree().get_nodes_in_group("camera_zones"):
		if node is CameraZone:
			register_zone(node as CameraZone)


func register_zone(zone: CameraZone) -> void:
	if zone == null:
		return
	if not (zone in registered_zones):
		registered_zones.append(zone)
	if not zone.player_entered_zone.is_connected(_on_zone_entered):
		zone.player_entered_zone.connect(_on_zone_entered)
	if not zone.player_exited_zone.is_connected(_on_zone_exited):
		zone.player_exited_zone.connect(_on_zone_exited)


func clear_registered_zones() -> void:
	registered_zones.clear()
	active_zones.clear()
	current_zone = null


func snap_to_player_zone() -> void:
	if target_player == null or not is_instance_valid(target_player):
		_resolve_player_reference()
	_connect_all_camera_zones()
	active_zones.clear()
	zone_switch_cooldown = 0.0
	if target_player != null:
		for z: CameraZone in registered_zones:
			if is_instance_valid(z) and z.matches_player_elevation(target_player) and z.contains_world_point(target_player.global_position):
				active_zones.append(z)
	_select_best_active_zone(true)


func _activate_initial_zone() -> void:
	if target_player == null:
		_resolve_player_reference()

	# Volver a conectar todas las CameraZone ahora que todos los nodos hermanos ya corrieron _ready()
	_connect_all_camera_zones()
	active_zones.clear()
	zone_switch_cooldown = 0.0

	# Detectar en qué CameraZone nació Rym
	if target_player != null:
		for z: CameraZone in registered_zones:
			if is_instance_valid(z) and z.matches_player_elevation(target_player) and z.contains_world_point(target_player.global_position):
				if not (z in active_zones):
					active_zones.append(z)

	# Si no se detectó solapamiento todavía, usar la zona inicial explícita como respaldo
	if active_zones.is_empty() and not initial_zone_path.is_empty():
		var init_zone: CameraZone = get_node_or_null(initial_zone_path) as CameraZone
		if init_zone != null:
			register_zone(init_zone)
			active_zones.append(init_zone)

	_select_best_active_zone(true)


func _physics_process(delta: float) -> void:
	if target_player == null or not is_instance_valid(target_player):
		_resolve_player_reference()
		return

	if zone_switch_cooldown > 0.0:
		zone_switch_cooldown = maxf(0.0, zone_switch_cooldown - delta)

	if registered_zones.is_empty():
		_connect_all_camera_zones()

	var p_pos: Vector2 = target_player.global_position
	var detected: Array[CameraZone] = []
	for i in range(registered_zones.size() - 1, -1, -1):
		var z = registered_zones[i]
		if not is_instance_valid(z):
			registered_zones.remove_at(i)
			continue
		var cz: CameraZone = z as CameraZone
		if not cz.matches_player_elevation(target_player):
			continue
		# Detección puntual determinista (evita oscilaciones por el borde del colisionador circular al pegarse a un umbral)
		if cz.contains_world_point(p_pos):
			detected.append(cz)

	# Histéresis en el umbral: si Rym sigue dentro o a <= 14 px de la zona actual y no entró claramente a otra, mantenerla estable
	if current_zone != null and is_instance_valid(current_zone) and current_zone.matches_player_elevation(target_player):
		var still_near_current: bool = current_zone.contains_world_point_with_margin(p_pos, THRESHOLD_HYSTERESIS_PX)
		if detected.is_empty() and still_near_current:
			return
		var best_cand: CameraZone = _pick_highest_priority_zone(detected)
		if best_cand != current_zone:
			if best_cand != null and still_near_current:
				# Exigir haber cruzado el labio del umbral (> 6 px dentro de la nueva zona) o haber salido de la actual
				if not best_cand.contains_world_point_with_margin(p_pos, -6.0) and current_zone.contains_world_point(p_pos):
					return
			if zone_switch_cooldown > 0.0 and still_near_current:
				return

	if detected != active_zones:
		active_zones = detected
		_select_best_active_zone(false)


func _on_zone_entered(_zone: CameraZone, _player_body: Node2D) -> void:
	# La selección real se ejecuta de forma determinista con histéresis en _physics_process para evitar rebotes en umbrales
	pass


func _on_zone_exited(_zone: CameraZone, _player_body: Node2D) -> void:
	pass


func _pick_highest_priority_zone(zones_list: Array[CameraZone]) -> CameraZone:
	var best: CameraZone = null
	for z: CameraZone in zones_list:
		if not is_instance_valid(z):
			continue
		if best == null or z.zone_priority >= best.zone_priority:
			best = z
	return best


func _select_best_active_zone(snap_immediately: bool) -> void:
	var best: CameraZone = _pick_highest_priority_zone(active_zones)

	if best != current_zone:
		current_zone = best
		if not snap_immediately:
			zone_switch_cooldown = ZONE_SWITCH_DEBOUNCE_SEC
		var label_str: String = current_zone.get_mode_display_name() if current_zone != null else "LIBRE (Seguimiento)"
		active_zone_changed.emit(current_zone, label_str)

	if snap_immediately and current_zone != null:
		var snap_target: Dictionary = _compute_zone_camera_target(current_zone)
		global_position = snap_target["pos"] as Vector2
		zoom = snap_target["zoom"] as Vector2


func add_camera_shake(amount: float) -> void:
	if not GameState.camera_shake_enabled:
		return
	shake_strength = maxf(shake_strength, amount)


func set_zoom_multiplier(mult: Vector2) -> void:
	zoom_multiplier = mult


func _process(delta: float) -> void:
	if target_player == null or not is_instance_valid(target_player):
		_resolve_player_reference()
		return

	# Sacudida de cámara (compatible con golpes y habilidades de Rym)
	if shake_strength > 0.1:
		offset = Vector2(
			randf_range(-shake_strength, shake_strength),
			randf_range(-shake_strength, shake_strength)
		)
		shake_strength = lerpf(shake_strength, 0.0, 14.0 * delta)
	else:
		shake_strength = 0.0
		offset = Vector2.ZERO

	var desired_pos: Vector2 = target_player.global_position + Vector2(0.0, follow_vertical_offset)
	var desired_zoom: Vector2 = default_zoom
	var pos_speed: float = default_position_smooth_speed
	var z_speed: float = default_zoom_smooth_speed

	if current_zone != null and is_instance_valid(current_zone):
		var target_data: Dictionary = _compute_zone_camera_target(current_zone)
		desired_pos = target_data["pos"] as Vector2
		desired_zoom = target_data["zoom"] as Vector2
		pos_speed = current_zone.position_lerp_speed if current_zone.position_lerp_speed > 0.0 else default_position_smooth_speed
		z_speed = current_zone.zoom_lerp_speed if current_zone.zoom_lerp_speed > 0.0 else default_zoom_smooth_speed

	var final_zoom: Vector2 = Vector2(
		desired_zoom.x * zoom_multiplier.x,
		desired_zoom.y * zoom_multiplier.y
	)

	var pos_t: float = 1.0 - exp(-pos_speed * delta)
	var zoom_t: float = 1.0 - exp(-z_speed * delta)
	global_position = global_position.lerp(desired_pos, pos_t)
	zoom = zoom.lerp(final_zoom, zoom_t)


func _compute_zone_camera_target(zone: CameraZone) -> Dictionary:
	var zone_center: Vector2 = zone.get_zone_center_world()
	var player_pos: Vector2 = (target_player.global_position + Vector2(0.0, follow_vertical_offset)) if target_player != null else zone_center
	var target_pos: Vector2 = zone_center
	var target_z: Vector2 = zone.target_zoom

	match zone.mode:
		CameraZone.CameraMode.FIXED_ROOM:
			# Modo 1: Cámara fija bloqueada en el centro de la sala (no sigue a Rym)
			target_pos = zone_center
			if zone.auto_fit_to_room_bounds:
				target_z = _compute_fit_zoom_for_room(zone.room_bounds_size, zone.frame_padding_px)
			else:
				target_z = zone.target_zoom

		CameraZone.CameraMode.TUNNEL_FOLLOW:
			# Modo 2: Cámara siguiendo a Rym con mini zoom para cerrar el encuadre del pasillo
			target_z = zone.target_zoom if zone.target_zoom.x > 0.01 else default_tunnel_zoom
			target_pos = player_pos
			if zone.clamp_follow_to_bounds:
				target_pos = _clamp_camera_pos_to_bounds(target_pos, zone.get_zone_bounds_rect_world(), target_z)

		CameraZone.CameraMode.COMBAT_FRAME:
			# Modo 3: Cámara encuadrada a la sala de combate (auto-fit o zoom manual + sesgo opcional hacia Rym)
			if zone.auto_fit_to_room_bounds:
				target_z = _compute_fit_zoom_for_room(zone.room_bounds_size, zone.frame_padding_px)
			else:
				target_z = zone.target_zoom

			if zone.room_player_bias > 0.001:
				target_pos = zone_center.lerp(player_pos, clampf(zone.room_player_bias, 0.0, 1.0))
				if zone.clamp_follow_to_bounds:
					target_pos = _clamp_camera_pos_to_bounds(target_pos, zone.get_zone_bounds_rect_world(), target_z)
			else:
				target_pos = zone_center

	return {
		"pos": target_pos,
		"zoom": target_z
	}


func _compute_fit_zoom_for_room(room_size: Vector2, padding: Vector2) -> Vector2:
	var vp_size: Vector2 = get_viewport_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		vp_size = Vector2(1280.0, 720.0)
	var needed_w: float = maxf(64.0, room_size.x + padding.x)
	var needed_h: float = maxf(64.0, room_size.y + padding.y)
	var z_fit: float = minf(vp_size.x / needed_w, vp_size.y / needed_h)
	z_fit = clampf(z_fit, min_auto_zoom, max_auto_zoom)
	return Vector2(z_fit, z_fit)


func _clamp_camera_pos_to_bounds(desired: Vector2, bounds: Rect2, cam_zoom: Vector2) -> Vector2:
	var vp_size: Vector2 = get_viewport_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		vp_size = Vector2(1280.0, 720.0)
	var half_view: Vector2 = (vp_size * 0.5) / Vector2(maxf(0.1, cam_zoom.x), maxf(0.1, cam_zoom.y))
	var res: Vector2 = desired

	if bounds.size.x <= half_view.x * 2.0:
		res.x = bounds.get_center().x
	else:
		res.x = clampf(res.x, bounds.position.x + half_view.x, bounds.end.x - half_view.x)

	if bounds.size.y <= half_view.y * 2.0:
		res.y = bounds.get_center().y
	else:
		res.y = clampf(res.y, bounds.position.y + half_view.y, bounds.end.y - half_view.y)

	return res

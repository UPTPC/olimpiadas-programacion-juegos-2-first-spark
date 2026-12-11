extends Area2D
class_name CameraZone

## Zona de Control de Cámara (Area2D) configurable desde el Inspector.
## Soporta los 3 modos de cámara solicitados:
## 1. FIXED_ROOM    -> Cámara fija centrada en la sala (no sigue al jugador).
## 2. TUNNEL_FOLLOW -> Cámara siguiendo suavemente al jugador + mini zoom (ej. 1.15 - 1.20).
## 3. COMBAT_FRAME  -> Cámara encuadrada a la sala de combate (ajustando posición/zoom según su tamaño).

signal player_entered_zone(zone: CameraZone, player_body: Node2D)
signal player_exited_zone(zone: CameraZone, player_body: Node2D)

enum CameraMode {
	FIXED_ROOM,
	TUNNEL_FOLLOW,
	COMBAT_FRAME
}

@export_group("Identidad y Modo de Cámara")
@export var zone_name: String = "Zona de Cámara"
@export var mode: CameraMode = CameraMode.FIXED_ROOM
@export var zone_priority: int = 0
## Nivel de elevación asociado (-1 = cualquiera, 0 = nivel base, 1 = nivel elevado/pasarela)
@export var zone_elevation_level: int = -1

@export_group("Encuadre y Zoom")
@export var target_zoom: Vector2 = Vector2(1.0, 1.0)
@export var auto_fit_to_room_bounds: bool = false
@export var room_bounds_size: Vector2 = Vector2(960.0, 600.0)
@export var frame_padding_px: Vector2 = Vector2(96.0, 96.0)
@export var center_offset: Vector2 = Vector2.ZERO

@export_group("Seguimiento y Límites")
@export var clamp_follow_to_bounds: bool = false
@export_range(0.0, 1.0, 0.05) var room_player_bias: float = 0.0
@export var position_lerp_speed: float = 6.5
@export var zoom_lerp_speed: float = 5.5

@export_group("Depuración Visual")
@export var draw_debug_bounds: bool = false
@export var debug_color: Color = Color(0.22, 0.74, 0.98, 0.35)


func _ready() -> void:
	add_to_group("camera_zones")
	monitoring = true
	monitorable = true
	if collision_layer == 0:
		collision_layer = 1
	if collision_mask == 0:
		collision_mask = 1
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)
	if not area_entered.is_connected(_on_area_entered):
		area_entered.connect(_on_area_entered)
	if not area_exited.is_connected(_on_area_exited):
		area_exited.connect(_on_area_exited)
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if body != null and body.is_in_group("player"):
		player_entered_zone.emit(self, body)


func _on_body_exited(body: Node2D) -> void:
	if body != null and body.is_in_group("player"):
		player_exited_zone.emit(self, body)


func _on_area_entered(_area: Area2D) -> void:
	# Ignorar Area2D auxiliares (como hitboxes de ataque KsexunaHitbox) para evitar disparos falsos cerca de umbrales
	return


func _on_area_exited(_area: Area2D) -> void:
	return


func matches_player_elevation(player_node: Node2D) -> bool:
	if zone_elevation_level < 0 or player_node == null:
		return true
	var p_elev = player_node.get("current_elevation")
	if p_elev == null:
		return true
	return int(p_elev) == zone_elevation_level


func contains_world_point(world_pt: Vector2) -> bool:
	return contains_world_point_with_margin(world_pt, 0.0)


func contains_world_point_with_margin(world_pt: Vector2, margin: float) -> bool:
	var has_shapes: bool = false
	for child in get_children():
		if child is CollisionShape2D:
			var col_shape: CollisionShape2D = child as CollisionShape2D
			if col_shape.disabled or col_shape.shape == null:
				continue
			has_shapes = true
			var local_pt: Vector2 = col_shape.to_local(world_pt)
			if col_shape.shape is RectangleShape2D:
				var half_s: Vector2 = (col_shape.shape as RectangleShape2D).size * 0.5
				var rect: Rect2 = Rect2(-half_s, half_s * 2.0).grow(margin)
				if rect.size.x > 0.0 and rect.size.y > 0.0 and rect.has_point(local_pt):
					return true
			elif col_shape.shape is CircleShape2D:
				var r: float = maxf(0.0, (col_shape.shape as CircleShape2D).radius + margin)
				if local_pt.length_squared() <= r * r:
					return true
		elif child is CollisionPolygon2D:
			var col_poly: CollisionPolygon2D = child as CollisionPolygon2D
			if not col_poly.disabled and col_poly.polygon.size() >= 3:
				has_shapes = true
				if Geometry2D.is_point_in_polygon(col_poly.to_local(world_pt), col_poly.polygon):
					return true
	if has_shapes:
		return false
	var fallback_rect: Rect2 = get_zone_bounds_rect_world().grow(margin)
	return fallback_rect.size.x > 0.0 and fallback_rect.size.y > 0.0 and fallback_rect.has_point(world_pt)


func get_zone_center_world() -> Vector2:
	return global_position + center_offset


func get_zone_bounds_rect_world() -> Rect2:
	var c: Vector2 = get_zone_center_world()
	return Rect2(c - room_bounds_size * 0.5, room_bounds_size)


func get_mode_display_name() -> String:
	match mode:
		CameraMode.FIXED_ROOM:
			return "FIXED_ROOM (Cámara Fija)"
		CameraMode.TUNNEL_FOLLOW:
			return "TUNNEL_FOLLOW (Seguimiento + Mini Zoom)"
		CameraMode.COMBAT_FRAME:
			return "COMBAT_FRAME (Encuadre de Sala)"
	return "DESCONOCIDO"


func _draw() -> void:
	if not draw_debug_bounds:
		return
	var local_rect: Rect2 = Rect2(center_offset - room_bounds_size * 0.5, room_bounds_size)
	draw_rect(local_rect, debug_color, false, 2.0)

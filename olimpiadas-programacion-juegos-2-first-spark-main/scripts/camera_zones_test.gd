extends Node2D
class_name CameraZonesTest

## Escena de Prueba — Control de Cámara por Zonas (Area2D)
## Secuencia izquierda -> derecha con los 3 modos de cámara:
## 1. Sala Inicial    (FIXED_ROOM):    Cámara fija centrada en la sala inicial (no sigue a Rym).
## 2. Túnel           (TUNNEL_FOLLOW): Cámara siguiendo suavemente a Rym + mini zoom (1.18x).
## 3. Sala de Combate (COMBAT_FRAME):  Cámara encuadrada a la sala de combate con enemigos listos para golpear.

const WALL_THICKNESS: float = 64.0

@onready var floor_layer: Node2D = $ArenaFloor
@onready var spawn_point: Marker2D = $SpawnPoint
@onready var world_y_sort: Node2D = $WorldYSort
@onready var player: Player = $WorldYSort/Player
@onready var camera_zones_root: Node2D = $CameraZones
@onready var zone_camera: ZoneCameraController = $ZoneCameraController
@onready var room_banner_label: Label = $HUD/RoomBannerLabel


func _ready() -> void:
	GameState.is_room_in_lockdown = false
	_build_test_geometry()
	_position_player_at_spawn()

	if zone_camera:
		if camera_zones_root:
			for child in camera_zones_root.get_children():
				if child is CameraZone:
					zone_camera.register_zone(child as CameraZone)
		if not zone_camera.active_zone_changed.is_connected(_on_active_zone_changed):
			zone_camera.active_zone_changed.connect(_on_active_zone_changed)

	_update_live_banner()


func _position_player_at_spawn() -> void:
	if player == null:
		return
	player.global_position = spawn_point.global_position if spawn_point != null else Vector2(-180.0, 0.0)
	player.facing_dir = Vector2.RIGHT
	GameState.player_world_pos = player.global_position


func _process(_delta: float) -> void:
	if player != null and is_instance_valid(player):
		GameState.player_world_pos = player.global_position
	_update_live_banner()


func _on_active_zone_changed(_zone: CameraZone, _mode_label: String) -> void:
	_update_live_banner()


func _update_live_banner() -> void:
	if room_banner_label == null or zone_camera == null:
		return
	var z_name: String = zone_camera.current_zone.zone_name if zone_camera.current_zone != null else "Sin Zona"
	var m_name: String = zone_camera.current_zone.get_mode_display_name() if zone_camera.current_zone != null else "Seguimiento Libre"
	room_banner_label.text = "TEST CÁMARA  |  %s  |  %s  |  Zoom: %.2fx" % [z_name, m_name, zone_camera.zoom.x]


func _build_test_geometry() -> void:
	# 1. Suelo Zona 1: Sala Inicial (840 x 520, centro 0, 0)
	_add_floor_rect(Rect2(-420.0, -260.0, 840.0, 520.0), Color(0.14, 0.14, 0.11, 1.0))
	_add_floor_rect(Rect2(-384.0, -224.0, 768.0, 448.0), Color(0.22, 0.20, 0.13, 1.0))

	# 2. Suelo Zona 2: Túnel (920 x 144, X: 420..1340, Y: -72..72)
	_add_floor_rect(Rect2(420.0, -72.0, 920.0, 144.0), Color(0.09, 0.11, 0.16, 1.0))
	_add_floor_rect(Rect2(420.0, -24.0, 920.0, 48.0), Color(0.14, 0.19, 0.28, 0.85))
	for x_mark in range(520, 1300, 140):
		_add_floor_rect(Rect2(float(x_mark) - 4.0, -56.0, 8.0, 112.0), Color(0.22, 0.74, 0.98, 0.20))

	# 3. Suelo Zona 3: Sala de Combate (1160 x 660, X: 1340..2500, Y: -330..330)
	_add_floor_rect(Rect2(1340.0, -330.0, 1160.0, 660.0), Color(0.14, 0.10, 0.14, 1.0))
	_add_floor_rect(Rect2(1384.0, -286.0, 1072.0, 572.0), Color(0.21, 0.13, 0.20, 1.0))

	# 4. Muros perimetrales 2.5D completamente sellados
	var walls: Array[Rect2] = [
		# Sala Inicial
		Rect2(-484.0, -324.0, WALL_THICKNESS, 648.0),
		Rect2(-484.0, -324.0, 968.0, WALL_THICKNESS),
		Rect2(-484.0, 260.0, 968.0, WALL_THICKNESS),
		Rect2(420.0, -324.0, WALL_THICKNESS, 252.0),
		Rect2(420.0, 72.0, WALL_THICKNESS, 252.0),
		# Túnel
		Rect2(420.0, -136.0, 920.0, WALL_THICKNESS),
		Rect2(420.0, 72.0, 920.0, WALL_THICKNESS),
		# Sala de Combate
		Rect2(1276.0, -394.0, WALL_THICKNESS, 322.0),
		Rect2(1276.0, 72.0, WALL_THICKNESS, 322.0),
		Rect2(1276.0, -394.0, 1288.0, WALL_THICKNESS),
		Rect2(1276.0, 330.0, 1288.0, WALL_THICKNESS),
		Rect2(2500.0, -394.0, WALL_THICKNESS, 788.0)
	]
	for w_rect: Rect2 in walls:
		_spawn_wall_body(w_rect)


func _add_floor_rect(rect: Rect2, col: Color) -> void:
	var poly: Polygon2D = Polygon2D.new()
	poly.color = col
	poly.polygon = PackedVector2Array([
		rect.position,
		rect.position + Vector2(rect.size.x, 0.0),
		rect.position + rect.size,
		rect.position + Vector2(0.0, rect.size.y)
	])
	floor_layer.add_child(poly)


func _spawn_wall_body(rect: Rect2) -> void:
	var wall_body: StaticBody2D = StaticBody2D.new()
	var base_center: Vector2 = Vector2(rect.position.x + rect.size.x * 0.5, rect.position.y + rect.size.y)
	wall_body.position = base_center

	var hw: float = rect.size.x * 0.5
	var h: float = rect.size.y

	var front_face: Polygon2D = Polygon2D.new()
	front_face.color = Color(0.18, 0.21, 0.30, 1.0)
	front_face.polygon = PackedVector2Array([
		Vector2(-hw, 0.0),
		Vector2(hw, 0.0),
		Vector2(hw, -h),
		Vector2(-hw, -h)
	])
	wall_body.add_child(front_face)

	var top_face: Polygon2D = Polygon2D.new()
	top_face.color = Color(0.27, 0.31, 0.43, 1.0)
	top_face.polygon = PackedVector2Array([
		Vector2(-hw, -18.0),
		Vector2(hw, -18.0),
		Vector2(hw, -h - 18.0),
		Vector2(-hw, -h - 18.0)
	])
	wall_body.add_child(top_face)

	var col: CollisionShape2D = CollisionShape2D.new()
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = rect.size
	col.shape = shape
	col.position = Vector2(0.0, -h * 0.5)
	wall_body.add_child(col)

	world_y_sort.add_child(wall_body)

extends Node2D
class_name Piso4Plasma

## Piso 4 (Elemento 4 — Plasma / Cámara del Jefe Final — Versión Expandida)
## - Pasillo largo y recto 4.0x más largo: 5600 px (Y = +120 hasta Y = -5480).
## - Arena de batalla de El Serafín 3.0x más grande: 3360 x 2640 px (X = -1680..+1680, Y = -5480..-8120).
## - Transición de cámara por zonas (Pasillo TUNNEL_FOLLOW + mini zoom -> Arena COMBAT_FRAME amplio).
## - El minimapa queda completamente oculto mientras el jugador esté en el Piso 4.

const CORRIDOR_HALF_W: float = 128.0
const CORRIDOR_SOUTH_Y: float = 120.0
const CORRIDOR_NORTH_Y: float = -5480.0 # 5600 px de largo (4.0x los 1400 px originales)

const THRONE_HALF_W: float = 1680.0     # 3360 px de ancho (3.0x los 1120 px originales)
const THRONE_SOUTH_Y: float = -5480.0
const THRONE_NORTH_Y: float = -8120.0   # 2640 px de profundidad (3.0x los 880 px originales)
const WALL_THICKNESS: float = 64.0

const FLOOR_BASE_COLOR: Color = Color(0.11, 0.08, 0.16, 1.0)
const FLOOR_ACCENT_COLOR: Color = Color(0.16, 0.11, 0.24, 1.0)
const CARPET_COLOR: Color = Color(0.32, 0.10, 0.26, 0.94)
const CARPET_TRIM_COLOR: Color = Color(0.78, 0.58, 0.28, 0.85)
const DAIS_COLOR: Color = Color(0.20, 0.14, 0.30, 1.0)
const DAIS_STEP_COLOR: Color = Color(0.28, 0.19, 0.40, 1.0)

var in_throne_room: bool = false

@onready var floor_layer: Node2D = $ArenaFloor
@onready var spawn_point: Marker2D = $SpawnPoint
@onready var camera_zones_root: Node2D = get_node_or_null("CameraZones") as Node2D
@onready var zone_camera: ZoneCameraController = get_node_or_null("ZoneCameraController") as ZoneCameraController
@onready var world_y_sort: Node2D = $WorldYSort
@onready var player: Player = $WorldYSort/Player
@onready var el_serafin: ElSerafin = $WorldYSort/ElSerafin
@onready var room_info_label: Label = $HUD/RoomBannerLabel


func _ready() -> void:
	GameState.current_floor = 4
	GameState.is_room_in_lockdown = false
	GameState.has_active_chill_checkpoint = false

	_build_fixed_plasma_architecture()
	_position_player_at_spawn()

	if zone_camera != null:
		if camera_zones_root != null:
			for child in camera_zones_root.get_children():
				if child is CameraZone:
					zone_camera.register_zone(child as CameraZone)
		zone_camera.snap_to_player_zone()

	_update_banner(in_throne_room)
	GameState.map_updated.emit()


func _position_player_at_spawn() -> void:
	if player == null:
		return
	if GameState.pending_return_from_3d:
		GameState.pending_return_from_3d = false
		player.global_position = GameState.return_from_3d_player_pos
		in_throne_room = player.global_position.y <= THRONE_SOUTH_Y
	elif GameState.pending_spawn_at_boss:
		GameState.pending_spawn_at_boss = false
		player.global_position = Vector2(0.0, -6850.0)
		in_throne_room = true
	else:
		var spawn_pos: Vector2 = spawn_point.global_position if spawn_point != null else Vector2.ZERO
		player.global_position = spawn_pos
		in_throne_room = player.global_position.y <= THRONE_SOUTH_Y
	player.facing_dir = Vector2.UP
	GameState.player_world_pos = player.global_position


func _physics_process(_delta: float) -> void:
	if player == null or player.is_dead:
		return
	GameState.player_world_pos = player.global_position

	var now_in_throne: bool = player.global_position.y <= THRONE_SOUTH_Y
	if now_in_throne != in_throne_room:
		in_throne_room = now_in_throne
		_update_banner(in_throne_room)


func _update_banner(is_throne: bool) -> void:
	if room_info_label == null:
		return
	if is_throne:
		room_info_label.text = "PISO 4 (PLASMA)  |  ARENA DEL TRONO — EL SERAFÍN (FASE 1)"
	else:
		room_info_label.text = "PISO 4 (PLASMA)  |  PASILLO LARGO DEL TRONO (AVANZA HACIA EL NORTE)"


func _build_fixed_plasma_architecture() -> void:
	# 1. Suelo del pasillo largo y recto (4.0x = 5600 px)
	_add_floor_rect(
		Rect2(-CORRIDOR_HALF_W, CORRIDOR_NORTH_Y, CORRIDOR_HALF_W * 2.0, CORRIDOR_SOUTH_Y - CORRIDOR_NORTH_Y),
		FLOOR_BASE_COLOR
	)

	# 2. Suelo principal de la Arena del Serafín (3.0x = 3360 x 2640 px)
	_add_floor_rect(
		Rect2(-THRONE_HALF_W, THRONE_NORTH_Y, THRONE_HALF_W * 2.0, THRONE_SOUTH_Y - THRONE_NORTH_Y),
		FLOOR_BASE_COLOR
	)
	_add_floor_rect(
		Rect2(-THRONE_HALF_W + 72.0, THRONE_NORTH_Y + 72.0, (THRONE_HALF_W - 72.0) * 2.0, (THRONE_SOUTH_Y - THRONE_NORTH_Y) - 144.0),
		FLOOR_ACCENT_COLOR
	)

	# 3. Alfombra ceremonial central recta desde el inicio del pasillo hasta la escalinata del trono
	_add_floor_rect(Rect2(-54.0, -7620.0, 108.0, 7705.0), CARPET_TRIM_COLOR)
	_add_floor_rect(Rect2(-46.0, -7616.0, 92.0, 7697.0), CARPET_COLOR)

	# 4. Marcas rúnicas luminosas a lo largo del pasillo 4.0x
	for y_step in range(-120, -5440, -240):
		var rune_bar: Polygon2D = Polygon2D.new()
		rune_bar.color = Color(0.68, 0.32, 1.0, 0.24)
		rune_bar.polygon = PackedVector2Array([
			Vector2(-108.0, float(y_step) - 6.0),
			Vector2(108.0, float(y_step) - 6.0),
			Vector2(108.0, float(y_step) + 6.0),
			Vector2(-108.0, float(y_step) + 6.0)
		])
		floor_layer.add_child(rune_bar)

	# 5. Gran sello ceremonial central en la Arena del Serafín (amplio para las futuras fases y espejos x3)
	var circle_center: Vector2 = Vector2(0.0, -6740.0)
	var outer_pts: PackedVector2Array = PackedVector2Array()
	var inner_pts: PackedVector2Array = PackedVector2Array()
	for i in range(24):
		var a: float = (TAU / 24.0) * float(i)
		outer_pts.append(circle_center + Vector2.from_angle(a) * 520.0)
		inner_pts.append(circle_center + Vector2.from_angle(a) * 320.0)
	var outer_sigil: Polygon2D = Polygon2D.new()
	outer_sigil.color = Color(0.65, 0.28, 0.98, 0.11)
	outer_sigil.polygon = outer_pts
	floor_layer.add_child(outer_sigil)

	var inner_sigil: Polygon2D = Polygon2D.new()
	inner_sigil.color = Color(0.78, 0.42, 1.0, 0.14)
	inner_sigil.polygon = inner_pts
	floor_layer.add_child(inner_sigil)

	# 6. Escalinata y tarima elevada del trono al fondo norte de la arena
	_add_floor_rect(Rect2(-380.0, -8050.0, 760.0, 450.0), DAIS_STEP_COLOR)
	_add_floor_rect(Rect2(-320.0, -8020.0, 640.0, 380.0), DAIS_COLOR)
	_add_floor_rect(Rect2(-260.0, -7990.0, 520.0, 310.0), Color(0.25, 0.14, 0.34, 1.0))

	# 7. Muros perimetrales 2.5D completamente sellados
	var walls: Array[Rect2] = [
		# Pasillo 4.0x: Sur, Oeste y Este
		Rect2(-CORRIDOR_HALF_W - WALL_THICKNESS, CORRIDOR_SOUTH_Y, (CORRIDOR_HALF_W + WALL_THICKNESS) * 2.0, WALL_THICKNESS),
		Rect2(-CORRIDOR_HALF_W - WALL_THICKNESS, CORRIDOR_NORTH_Y, WALL_THICKNESS, CORRIDOR_SOUTH_Y - CORRIDOR_NORTH_Y),
		Rect2(CORRIDOR_HALF_W, CORRIDOR_NORTH_Y, WALL_THICKNESS, CORRIDOR_SOUTH_Y - CORRIDOR_NORTH_Y),
		# Arena del Serafín 3.0x: Alas Sur flanqueando la entrada del pasillo
		Rect2(-THRONE_HALF_W - WALL_THICKNESS, THRONE_SOUTH_Y, (THRONE_HALF_W + WALL_THICKNESS) - CORRIDOR_HALF_W, WALL_THICKNESS),
		Rect2(CORRIDOR_HALF_W, THRONE_SOUTH_Y, (THRONE_HALF_W + WALL_THICKNESS) - CORRIDOR_HALF_W, WALL_THICKNESS),
		# Arena del Serafín 3.0x: Oeste, Este y Norte
		Rect2(-THRONE_HALF_W - WALL_THICKNESS, THRONE_NORTH_Y - WALL_THICKNESS, WALL_THICKNESS, (THRONE_SOUTH_Y - THRONE_NORTH_Y) + WALL_THICKNESS),
		Rect2(THRONE_HALF_W, THRONE_NORTH_Y - WALL_THICKNESS, WALL_THICKNESS, (THRONE_SOUTH_Y - THRONE_NORTH_Y) + WALL_THICKNESS),
		Rect2(-THRONE_HALF_W - WALL_THICKNESS, THRONE_NORTH_Y - WALL_THICKNESS, (THRONE_HALF_W + WALL_THICKNESS) * 2.0, WALL_THICKNESS)
	]
	for w_rect: Rect2 in walls:
		_spawn_wall_body(w_rect)

	# 8. Pilares ceremoniales amplios flanqueando la arena colosal 3.0x (dejan todo el centro libre para combate y espejos)
	var throne_pillars: Array[Vector2] = [
		Vector2(-1180.0, -5860.0), Vector2(1180.0, -5860.0),
		Vector2(-1180.0, -6400.0), Vector2(1180.0, -6400.0),
		Vector2(-1180.0, -6940.0), Vector2(1180.0, -6940.0),
		Vector2(-1180.0, -7480.0), Vector2(1180.0, -7480.0),
		Vector2(-640.0, -7820.0), Vector2(640.0, -7820.0)
	]
	for p_pos: Vector2 in throne_pillars:
		_spawn_ceremonial_pillar(p_pos)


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
	front_face.color = Color(0.18, 0.14, 0.28, 1.0)
	front_face.polygon = PackedVector2Array([
		Vector2(-hw, 0.0),
		Vector2(hw, 0.0),
		Vector2(hw, -h),
		Vector2(-hw, -h)
	])
	wall_body.add_child(front_face)

	var top_face: Polygon2D = Polygon2D.new()
	top_face.color = Color(0.28, 0.22, 0.42, 1.0)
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


func _spawn_ceremonial_pillar(pos: Vector2) -> void:
	var p: StaticBody2D = StaticBody2D.new()
	p.position = pos

	var shadow: Polygon2D = Polygon2D.new()
	shadow.color = Color(0.0, 0.0, 0.0, 0.42)
	shadow.polygon = PackedVector2Array([Vector2(-30, 4), Vector2(30, 4), Vector2(36, -14), Vector2(-24, -14)])
	p.add_child(shadow)

	var front: Polygon2D = Polygon2D.new()
	front.color = Color(0.22, 0.18, 0.34, 1.0)
	front.polygon = PackedVector2Array([Vector2(-24, 0), Vector2(24, 0), Vector2(24, -92), Vector2(-24, -92)])
	p.add_child(front)

	var rune: Polygon2D = Polygon2D.new()
	rune.color = Color(0.84, 0.45, 1.0, 0.88)
	rune.polygon = PackedVector2Array([Vector2(-3, -16), Vector2(3, -16), Vector2(3, -74), Vector2(-3, -74)])
	p.add_child(rune)

	var top: Polygon2D = Polygon2D.new()
	top.color = Color(0.36, 0.28, 0.52, 1.0)
	top.polygon = PackedVector2Array([Vector2(-26, -92), Vector2(26, -92), Vector2(26, -116), Vector2(-26, -116)])
	p.add_child(top)

	var col: CollisionShape2D = CollisionShape2D.new()
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = Vector2(48.0, 24.0)
	col.shape = shape
	col.position = Vector2(0.0, -10.0)
	p.add_child(col)

	world_y_sort.add_child(p)

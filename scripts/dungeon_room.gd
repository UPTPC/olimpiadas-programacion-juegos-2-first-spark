extends Node2D
class_name DungeonRoom

## Controlador de Grutas Variadas, Salas Chill y Cámara del Jefe (Fase 5)
## - Construye dinámicamente la geometría de cueva según room_shape:
##   START_1X1 (Sala 0), STANDARD_CAVE, L_SHAPE, LONG_CORRIDOR, DIAGONAL_CAVERN
## - Salas Chill (2 a 3 por piso): Fuente luminosa / Brasero central que restaura vida (20/20) y actualiza Checkpoint al acercarse

const ACARO_SCENE: PackedScene = preload("res://scenes/acaro_escoria.tscn")
const GOLEM_SCENE: PackedScene = preload("res://scenes/golem_solido.tscn")
const REY_GOLEM_DUMMY_SCENE: PackedScene = preload("res://scenes/rey_golem_dummy.tscn")

const ENTRY_SPAWN_POSITIONS: Dictionary = {
	"": Vector2(640.0, 460.0),
	"N": Vector2(640.0, 125.0),
	"S": Vector2(640.0, 655.0),
	"W": Vector2(125.0, 390.0),
	"E": Vector2(1155.0, 390.0)
}

const DOOR_POSITIONS: Dictionary = {
	"N": Vector2(640.0, 36.0),
	"S": Vector2(640.0, 744.0),
	"W": Vector2(36.0, 390.0),
	"E": Vector2(1244.0, 390.0)
}

var room_data: Dictionary = {}
var room_distance: int = 0
var room_shape: String = "START_1X1"
var is_room_cleared: bool = false
var is_boss_room: bool = false
var is_chill_room: bool = false
var chill_checkpoint_triggered: bool = false
var transition_cooldown: float = 0.40
var cave_obstacle_rects: Array[Rect2] = []

@onready var world_y_sort: Node2D = $WorldYSort
@onready var player: Player = $WorldYSort/Player
@onready var room_info_label: Label = $ArenaFloor/RoomInfoLabel
@onready var doors_root: Node2D = $Doors
@onready var special_exit_door: Node2D = $PuertaSalidaEspecial
@onready var chill_sanctuary: Node2D = $SantuarioChill


func _ready() -> void:
	if room_info_label:
		room_info_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room_data = GameState.get_current_room_data()
	room_distance = int(room_data.get("distance", 0))
	room_shape = str(room_data.get("room_shape", "START_1X1"))
	is_room_cleared = bool(room_data.get("cleared", false))
	is_boss_room = bool(room_data.get("is_boss_room", false))
	is_chill_room = bool(room_data.get("is_chill_room", false))

	_position_player_on_entry()
	_build_cave_geometry()
	_configure_chill_sanctuary()
	_configure_special_exit_door()
	_configure_doors()

	if is_chill_room:
		is_room_cleared = true
		GameState.mark_current_room_cleared()
		_unlock_active_doors()
	elif not is_room_cleared:
		_spawn_enemies_for_room()
		_lock_active_doors()
	else:
		_unlock_active_doors()

	_update_floor_header()


func _physics_process(delta: float) -> void:
	if transition_cooldown > 0.0:
		transition_cooldown = maxf(0.0, transition_cooldown - delta)

	# Fuente luminosa / Brasero en Sala Chill: restaura vida y actualiza Checkpoint al acercarse
	if is_chill_room and player and not player.is_dead and chill_sanctuary:
		var dist_to_brazier: float = player.global_position.distance_to(chill_sanctuary.global_position)
		if dist_to_brazier <= 110.0:
			if not chill_checkpoint_triggered or player.current_health < player.max_health:
				chill_checkpoint_triggered = true
				var missing: float = player.max_health - player.current_health
				if missing > 0.01:
					player.heal_from_orb(missing)
				GameState.save_player_state(player)
				GameState.save_checkpoint(GameState.current_room_coords)
				var lbl: Label = chill_sanctuary.get_node_or_null("ChillLabel") as Label
				if lbl:
					lbl.text = "¡BRASERO DEL SANTUARIO ACTIVO! // VIDA 20/20 Y CHECKPOINT ACTUALIZADO"

	if not is_room_cleared:
		var alive_enemies: int = get_tree().get_nodes_in_group("enemies").size()
		if alive_enemies == 0:
			_on_all_enemies_cleared()
	else:
		if transition_cooldown <= 0.0 and player and not player.is_dead:
			_check_door_crossing()


func _position_player_on_entry() -> void:
	if player == null:
		return
	var entry_dir: String = GameState.entry_direction
	player.global_position = ENTRY_SPAWN_POSITIONS.get(entry_dir, ENTRY_SPAWN_POSITIONS[""]) as Vector2


## Construye dinámicamente los muros interiores de roca 2.5D según room_shape y las puertas activas
func _build_cave_geometry() -> void:
	cave_obstacle_rects.clear()
	if room_shape == "START_1X1" or is_boss_room or is_chill_room:
		return

	# En grutas con geometría especial, ocultar los 4 pilares genéricos si solapan con las formaciones de roca
	for p_name: String in ["PilarNorOeste", "PilarNorEste", "PilarSurOeste", "PilarSurEste"]:
		var pillar: Node2D = world_y_sort.get_node_or_null(p_name) as Node2D
		if pillar and room_shape != "STANDARD_CAVE":
			pillar.queue_free()

	var conns: Dictionary = room_data.get("connections", {"N": false, "S": false, "E": false, "W": false})
	var seed_val: int = int(room_data.get("layout_seed", 0))

	match room_shape:
		"STANDARD_CAVE":
			# Formaciones rocosas orgánicas en las 4 esquinas de la caverna
			_add_cave_rock_block(Rect2(40.0, 40.0, 160.0, 110.0))
			_add_cave_rock_block(Rect2(1080.0, 40.0, 160.0, 110.0))
			_add_cave_rock_block(Rect2(40.0, 630.0, 160.0, 110.0))
			_add_cave_rock_block(Rect2(1080.0, 630.0, 160.0, 110.0))

		"L_SHAPE":
			# Gruta en forma de L con un gran bloque rocoso sólido ocupando una esquina interior
			# Respetando siempre los canales de paso de las puertas N (x=540..740), S (x=540..740), W (y=300..480), E (y=300..480)
			var corner_idx: int = absi(seed_val) % 4
			if corner_idx == 0:
				_add_cave_rock_block(Rect2(40.0, 40.0, 450.0, 235.0))
				_add_cave_rock_block(Rect2(40.0, 275.0, 210.0, 40.0) if not bool(conns.get("W", false)) else Rect2(1060.0, 560.0, 180.0, 180.0))
			elif corner_idx == 1:
				_add_cave_rock_block(Rect2(790.0, 40.0, 450.0, 235.0))
				_add_cave_rock_block(Rect2(40.0, 560.0, 180.0, 180.0))
			elif corner_idx == 2:
				_add_cave_rock_block(Rect2(40.0, 505.0, 450.0, 235.0))
				_add_cave_rock_block(Rect2(1060.0, 40.0, 180.0, 180.0))
			else:
				_add_cave_rock_block(Rect2(790.0, 505.0, 450.0, 235.0))
				_add_cave_rock_block(Rect2(40.0, 40.0, 180.0, 180.0))

		"LONG_CORRIDOR":
			# Pasillo estrecho y alargado (horizontal o vertical según conexiones)
			var has_ew: bool = bool(conns.get("E", false)) or bool(conns.get("W", false))
			var has_ns: bool = bool(conns.get("N", false)) or bool(conns.get("S", false))
			var make_horizontal: bool = has_ew and (not has_ns or (absi(seed_val) % 2 == 0))

			if make_horizontal:
				# Pasillo horizontal (deja canal central y abre brecha norte/sur si hay puerta N o S)
				_add_cave_rock_block(Rect2(40.0, 40.0, 470.0, 210.0))
				_add_cave_rock_block(Rect2(770.0, 40.0, 470.0, 210.0))
				if not bool(conns.get("N", false)):
					_add_cave_rock_block(Rect2(510.0, 40.0, 260.0, 210.0))
				_add_cave_rock_block(Rect2(40.0, 530.0, 470.0, 210.0))
				_add_cave_rock_block(Rect2(770.0, 530.0, 470.0, 210.0))
				if not bool(conns.get("S", false)):
					_add_cave_rock_block(Rect2(510.0, 530.0, 260.0, 210.0))
			else:
				# Pasillo vertical (deja canal central y abre brecha este/oeste si hay puerta W o E)
				_add_cave_rock_block(Rect2(40.0, 40.0, 380.0, 240.0))
				_add_cave_rock_block(Rect2(40.0, 500.0, 380.0, 240.0))
				if not bool(conns.get("W", false)):
					_add_cave_rock_block(Rect2(40.0, 280.0, 380.0, 220.0))
				_add_cave_rock_block(Rect2(860.0, 40.0, 380.0, 240.0))
				_add_cave_rock_block(Rect2(860.0, 500.0, 380.0, 240.0))
				if not bool(conns.get("E", false)):
					_add_cave_rock_block(Rect2(860.0, 280.0, 380.0, 220.0))

		"DIAGONAL_CAVERN":
			# Gruta con muros escalonados en diagonal que obligan a desplazarse en ángulo
			if absi(seed_val) % 2 == 0:
				# Escalones en Noroeste y Sureste (corredor diagonal de Suroeste a Noreste)
				_add_cave_rock_block(Rect2(40.0, 40.0, 440.0, 150.0))
				_add_cave_rock_block(Rect2(40.0, 190.0, 270.0, 95.0))
				_add_cave_rock_block(Rect2(800.0, 590.0, 440.0, 150.0))
				_add_cave_rock_block(Rect2(970.0, 495.0, 270.0, 95.0))
			else:
				# Escalones en Noreste y Suroeste (corredor diagonal de Noroeste a Sureste)
				_add_cave_rock_block(Rect2(800.0, 40.0, 440.0, 150.0))
				_add_cave_rock_block(Rect2(970.0, 190.0, 270.0, 95.0))
				_add_cave_rock_block(Rect2(40.0, 590.0, 440.0, 150.0))
				_add_cave_rock_block(Rect2(40.0, 495.0, 270.0, 95.0))


func _add_cave_rock_block(rect: Rect2) -> void:
	cave_obstacle_rects.append(rect.grow(24.0))

	var rock_body: StaticBody2D = StaticBody2D.new()
	# Posicionamos el nodo en la base inferior del bloque para que funcione con WorldYSort 2.5D
	var base_center: Vector2 = Vector2(rect.position.x + rect.size.x * 0.5, rect.position.y + rect.size.y)
	rock_body.position = base_center

	var hw: float = rect.size.x * 0.5
	var h: float = rect.size.y

	# Sombra
	var shadow: Polygon2D = Polygon2D.new()
	shadow.color = Color(0.0, 0.0, 0.0, 0.42)
	shadow.polygon = PackedVector2Array([
		Vector2(-hw - 6.0, 6.0),
		Vector2(hw + 6.0, 6.0),
		Vector2(hw + 10.0, -h + 6.0),
		Vector2(-hw - 2.0, -h + 6.0)
	])
	rock_body.add_child(shadow)

	# Cara frontal de roca 2.5D
	var front_face: Polygon2D = Polygon2D.new()
	front_face.color = Color(0.16, 0.18, 0.27, 1.0)
	front_face.polygon = PackedVector2Array([
		Vector2(-hw, 0.0),
		Vector2(hw, 0.0),
		Vector2(hw, -h),
		Vector2(-hw, -h)
	])
	rock_body.add_child(front_face)

	# Cara superior iluminada 2.5D
	var top_face: Polygon2D = Polygon2D.new()
	top_face.color = Color(0.24, 0.27, 0.38, 1.0)
	top_face.polygon = PackedVector2Array([
		Vector2(-hw, -32.0),
		Vector2(hw, -32.0),
		Vector2(hw, -h - 24.0),
		Vector2(-hw, -h - 24.0)
	])
	rock_body.add_child(top_face)

	# Borde rúnico sutil
	var trim: Polygon2D = Polygon2D.new()
	trim.color = Color(0.45, 0.28, 0.72, 0.55)
	trim.polygon = PackedVector2Array([
		Vector2(-hw + 8.0, -28.0),
		Vector2(hw - 8.0, -28.0),
		Vector2(hw - 8.0, -32.0),
		Vector2(-hw + 8.0, -32.0)
	])
	rock_body.add_child(trim)

	var col: CollisionShape2D = CollisionShape2D.new()
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = rect.size
	col.shape = shape
	col.position = Vector2(0.0, -h * 0.5)
	rock_body.add_child(col)

	world_y_sort.add_child(rock_body)


func _is_point_blocked_by_cave(pt: Vector2) -> bool:
	for r: Rect2 in cave_obstacle_rects:
		if r.has_point(pt):
			return true
	return false


func _configure_chill_sanctuary() -> void:
	if chill_sanctuary == null:
		return
	chill_sanctuary.visible = is_chill_room
	var lbl: Label = chill_sanctuary.get_node_or_null("ChillLabel") as Label
	if lbl:
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.text = "FUENTE LUMINOSA DEL SANTUARIO // ACÉRCATE PARA CURAR Y GUARDAR CHECKPOINT"


func _configure_doors() -> void:
	var conns: Dictionary = room_data.get("connections", {"N": false, "S": false, "E": false, "W": false})
	for d_key: String in ["N", "S", "E", "W"]:
		var door_node: Node2D = doors_root.get_node_or_null("Door_" + d_key) as Node2D
		if door_node == null:
			continue
		var has_conn: bool = bool(conns.get(d_key, false))
		var frame_poly: Polygon2D = door_node.get_node_or_null("DoorFrame") as Polygon2D
		var force_field: Polygon2D = door_node.get_node_or_null("ForceFieldVisual") as Polygon2D
		var wall_seal: Polygon2D = door_node.get_node_or_null("SolidWallFill") as Polygon2D
		var col_shape: CollisionShape2D = door_node.get_node_or_null("ForceFieldBody/CollisionShape2D") as CollisionShape2D

		if has_conn:
			if frame_poly:
				frame_poly.visible = true
			if force_field:
				force_field.visible = true
			if wall_seal:
				wall_seal.visible = false
			if col_shape:
				col_shape.set_deferred("disabled", is_room_cleared)
		else:
			if frame_poly:
				frame_poly.visible = false
			if force_field:
				force_field.visible = false
			if wall_seal:
				wall_seal.visible = true
			if col_shape:
				col_shape.set_deferred("disabled", false)


func _configure_special_exit_door() -> void:
	if special_exit_door == null:
		return
	special_exit_door.visible = is_boss_room
	var blocker: CollisionShape2D = special_exit_door.get_node_or_null("DoorBlocker/CollisionShape2D") as CollisionShape2D
	if blocker:
		blocker.set_deferred("disabled", not is_boss_room or is_room_cleared)
	var lbl: Label = special_exit_door.get_node_or_null("DoorStatusLabel") as Label
	if lbl:
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _lock_active_doors() -> void:
	var conns: Dictionary = room_data.get("connections", {})
	for d_key: String in ["N", "S", "E", "W"]:
		if not bool(conns.get(d_key, false)):
			continue
		var door_node: Node2D = doors_root.get_node_or_null("Door_" + d_key) as Node2D
		if door_node == null:
			continue
		var force_field: Polygon2D = door_node.get_node_or_null("ForceFieldVisual") as Polygon2D
		var col_shape: CollisionShape2D = door_node.get_node_or_null("ForceFieldBody/CollisionShape2D") as CollisionShape2D
		if force_field:
			force_field.color = Color(0.95, 0.18, 0.36, 0.78)
		if col_shape:
			col_shape.set_deferred("disabled", false)


func _unlock_active_doors() -> void:
	var conns: Dictionary = room_data.get("connections", {})
	for d_key: String in ["N", "S", "E", "W"]:
		if not bool(conns.get(d_key, false)):
			continue
		var door_node: Node2D = doors_root.get_node_or_null("Door_" + d_key) as Node2D
		if door_node == null:
			continue
		var force_field: Polygon2D = door_node.get_node_or_null("ForceFieldVisual") as Polygon2D
		var col_shape: CollisionShape2D = door_node.get_node_or_null("ForceFieldBody/CollisionShape2D") as CollisionShape2D
		if force_field:
			force_field.color = Color(0.18, 0.95, 0.92, 0.45)
		if col_shape:
			col_shape.set_deferred("disabled", true)

	if special_exit_door and is_boss_room:
		var blocker: CollisionShape2D = special_exit_door.get_node_or_null("DoorBlocker/CollisionShape2D") as CollisionShape2D
		if blocker:
			blocker.set_deferred("disabled", true)
		var seal_poly: Polygon2D = special_exit_door.get_node_or_null("SealBarrier") as Polygon2D
		if seal_poly:
			seal_poly.color = Color(1.0, 0.85, 0.25, 0.78)
		var lbl: Label = special_exit_door.get_node_or_null("DoorStatusLabel") as Label
		if lbl:
			lbl.text = "PORTAL AL PISO %d ABIERTO - Avanza al Portal Dorado" % (GameState.current_floor + 1)
			lbl.modulate = Color(1.0, 0.92, 0.38, 1.0)


func _on_all_enemies_cleared() -> void:
	is_room_cleared = true
	GameState.mark_current_room_cleared()
	_unlock_active_doors()
	_update_floor_header()


func _find_safe_spawn_point(preferred: Vector2, player_spawn: Vector2, index_offset: int) -> Vector2:
	var candidates: Array[Vector2] = [
		preferred,
		Vector2(640.0, 390.0) + Vector2(float((index_offset % 3) - 1) * 140.0, float(int(index_offset / 3.0) - 1) * 90.0),
		Vector2(540.0, 340.0),
		Vector2(740.0, 340.0),
		Vector2(540.0, 440.0),
		Vector2(740.0, 440.0),
		Vector2(640.0, 300.0),
		Vector2(640.0, 480.0),
		Vector2(420.0, 390.0),
		Vector2(860.0, 390.0)
	]
	for pt: Vector2 in candidates:
		if not _is_point_blocked_by_cave(pt) and pt.distance_to(player_spawn) >= 120.0:
			return pt
	return Vector2(640.0, 390.0)


func _spawn_enemies_for_room() -> void:
	if is_boss_room:
		if REY_GOLEM_DUMMY_SCENE != null:
			var rey: ReyGolemDummy = REY_GOLEM_DUMMY_SCENE.instantiate() as ReyGolemDummy
			if rey:
				rey.position = Vector2(640.0, 250.0)
				world_y_sort.add_child(rey)
		return

	var dist: int = room_distance
	var num_acaros: int = 0
	var num_golems: int = 0

	if dist <= 0:
		num_acaros = 3
		num_golems = 0
	elif dist == 1:
		num_acaros = 5
		num_golems = 0
	elif dist == 2:
		num_acaros = 6
		num_golems = 1
	elif dist == 3:
		num_acaros = 5
		num_golems = 2
	elif dist == 4:
		num_acaros = 4
		num_golems = 3
	else:
		num_acaros = 3
		num_golems = 3

	# Sala 1 queda en estado base (1.0x); el +10% por sala aplica a partir de Sala 2 en adelante
	var hp_multiplier: float = 1.0 + (0.10 * float(maxi(0, dist - 1)))

	var acaro_positions: Array[Vector2] = [
		Vector2(460.0, 320.0),
		Vector2(820.0, 320.0),
		Vector2(460.0, 460.0),
		Vector2(820.0, 460.0),
		Vector2(640.0, 290.0),
		Vector2(640.0, 490.0)
	]

	var golem_positions: Array[Vector2] = [
		Vector2(640.0, 310.0),
		Vector2(490.0, 390.0),
		Vector2(790.0, 390.0),
		Vector2(640.0, 470.0)
	]

	var player_spawn: Vector2 = player.global_position if player else Vector2(640.0, 460.0)

	for i in range(num_acaros):
		var acaro: AcaroEscoria = ACARO_SCENE.instantiate() as AcaroEscoria
		if acaro:
			var pos: Vector2 = _find_safe_spawn_point(acaro_positions[i % acaro_positions.size()], player_spawn, i)
			acaro.position = pos
			acaro.max_health = round(acaro.max_health * hp_multiplier)
			acaro.current_health = acaro.max_health
			world_y_sort.add_child(acaro)

	for j in range(num_golems):
		var golem: GolemSolido = GOLEM_SCENE.instantiate() as GolemSolido
		if golem:
			var g_pos: Vector2 = _find_safe_spawn_point(golem_positions[j % golem_positions.size()], player_spawn, j + 3)
			golem.position = g_pos
			golem.max_health = round(golem.max_health * hp_multiplier)
			golem.current_health = golem.max_health
			golem.drops_room_key = false
			world_y_sort.add_child(golem)


func _check_door_crossing() -> void:
	var conns: Dictionary = room_data.get("connections", {})
	for d_key: String in ["N", "S", "E", "W"]:
		if not bool(conns.get(d_key, false)):
			continue
		var d_pos: Vector2 = DOOR_POSITIONS[d_key] as Vector2
		if player.global_position.distance_to(d_pos) <= 54.0:
			if GameState.try_move_to_room(d_key, player):
				get_tree().reload_current_scene()
				return

	if special_exit_door and is_boss_room and is_room_cleared:
		if player.global_position.distance_to(special_exit_door.global_position) <= 56.0:
			GameState.save_player_state(player)
			GameState.advance_to_next_floor()
			get_tree().reload_current_scene()


func _update_floor_header() -> void:
	if room_info_label == null:
		return
	var hp_bonus_pct: int = room_distance * 10
	if is_boss_room:
		room_info_label.text = "CÁMARA DEL REY GOLEM  |  DISTANCIA: %d  |  %s" % [
			room_distance,
			"REY GOLEM DERROTADO" if is_room_cleared else "JEFE DEL PISO (1 HP DUMMY)"
		]
	elif is_chill_room:
		room_info_label.text = "SALA CHILL (FUENTE LUMINOSA / BRASERO)  |  DISTANCIA: %d  |  CHECKPOINT" % room_distance
	else:
		var status_str: String = "DESPEJADA" if is_room_cleared else "EN COMBATE"
		room_info_label.text = "PISO %d  |  %s  |  DIST: %d (+%d%% HP)  |  %s" % [
			GameState.current_floor, room_shape, room_distance, hp_bonus_pct, status_str
		]

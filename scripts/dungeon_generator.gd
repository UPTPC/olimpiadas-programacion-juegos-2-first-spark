extends Node2D
class_name DungeonGenerator

## Generador y Controlador de Mazmorra Continua (Fase 8: Escala 40 HP, Pilares Infestados, Regreso del Abismo y Esqueleto de Hierro)
## 1. Salas ampliadas 2.2x con MACRO_PITCH_TILES = 76 para pasillos largos sin solapamiento.
## 2. Spawn Seguro Tras Cerrar Rejas:
##    - Mientras cleared == false, la sala está completamente vacía de enemigos antes de entrar.
##    - Trigger Area2D retraído 48 px hacia el interior desde las puertas.
##    - Al activarse: primero cierra las rejas físicas (StaticBody2D) e inmediatamente después instancia los enemigos
##      con margen >= 120 px lejos de cualquier puerta/reja.
## 3. Niebla Visual (RoomFogOverlay #090812):
##    - Cuando Rym está dentro de una sala, solo esa sala tiene modulate.a = 0.0 y todas las demás 1.0.
##    - Cuando Rym camina por un pasillo, todas las salas mantienen su velo negro opaco (modulate.a = 1.0).
## 4. Fase 8:
##    - Escalado de daño enemigo por distancia (Escorias: 1/2/3/5 HP; Golems: 4/6/8 HP).
##    - Pilares Infestados (~40% de los pilares en salas de combate): invocan 1-2 Ácaros cada 6.5s cuando Rym está a < 150 px (máx 3 activaciones).
##    - Nuevo enemigo Esqueleto de Hierro en salas con distance >= 5 (80% prob, 1 a 2 por sala).

const ACARO_SCENE_PATH: String = "res://scenes/acaro_escoria.tscn"
const GOLEM_SCENE_PATH: String = "res://scenes/golem_solido.tscn"
const ESQUELETO_SCENE_PATH: String = "res://scenes/esqueleto_hierro.tscn"
const AVISPA_AIRE_SCENE_PATH: String = "res://scenes/avispa_aire.tscn"
const BURBUJA_PRESURIZADA_SCENE_PATH: String = "res://scenes/burbuja_presurizada.tscn"
const SLIME_LIQUIDO_SCENE_PATH: String = "res://scenes/slime_liquido.tscn"
const PUDDLE_LURKER_SCENE_PATH: String = "res://scenes/puddle_lurker.tscn"
const BLUE_LIQUID_MOB_SCENE_PATH: String = "res://scenes/blue_liquid_mob.tscn"
const SLOOG_SCENE_PATH: String = "res://scenes/sloog.tscn"
const NYX_SCENE_PATH: String = "res://scenes/nyx.tscn"
const GUARDIAN_PISO1_SCENE_PATH: String = "res://scenes/guardian_piso1.tscn"
const TULPA_PISO2_SCENE_PATH: String = "res://scenes/jefe_piso2_tulpa.tscn"
const TULPA_BOSS_RIVER_SCRIPT_PATH: String = "res://scripts/tulpa_boss_river.gd"
const JEFE_PISO3_AIRE_SCENE_PATH: String = "res://scenes/jefe_piso3_aire.tscn"
const REY_GOLEM_DUMMY_SCENE_PATH: String = "res://scenes/rey_golem_dummy.tscn"
const REY_SLIME_PIT_HELPER_SCRIPT_PATH: String = "res://scripts/rey_slime_pit_helper.gd"
const ORBE_SCENE_PATH: String = "res://scenes/orbe_curacion.tscn"

var _cached_scenes: Dictionary = {}
var _cached_scripts: Dictionary = {}


func _load_scene_if_exists(path: String) -> PackedScene:
	if _cached_scenes.has(path):
		return _cached_scenes[path] as PackedScene
	if not ResourceLoader.exists(path):
		return null
	var sc: PackedScene = load(path) as PackedScene
	_cached_scenes[path] = sc
	return sc


func _load_script_if_exists(path: String) -> GDScript:
	if _cached_scripts.has(path):
		return _cached_scripts[path] as GDScript
	if not ResourceLoader.exists(path):
		return null
	var scr: GDScript = load(path) as GDScript
	_cached_scripts[path] = scr
	return scr

const TILE_SIZE: float = 32.0
const MACRO_PITCH_TILES: int = 76
const CORRIDOR_HALF_WIDTH_TILES: int = 2 # 4 tiles = 128 px de ancho físico
const TRIGGER_INSET_PX: float = 48.0
const SAFE_SPAWN_DOOR_MARGIN_PX: float = 140.0 # >= 120 px lejos de cualquier puerta/reja
const FOG_COLOR: Color = Color("#090812")
const INFESTED_PILLAR_TRIGGER_DIST: float = 150.0
const INFESTED_PILLAR_COOLDOWN: float = 6.5
const INFESTED_PILLAR_MAX_ACTIVATIONS: int = 3

var room_runtime: Dictionary = {} # Vector2i -> Dictionary
var corridor_rects_world: Array[Dictionary] = [] # {"a": Vector2i, "b": Vector2i, "rect": Rect2}
var elevation_ramps: Array[Dictionary] = [] # Rampas 0 <-> 1 para sincronización continua de elevación y z_index
var corridor_fog_entries: Array[Dictionary] = [] # Velos oscuros que ocultan los túneles mientras Rym está dentro de una sala
var floor2_puddle_mob_bag: Array[bool] = [] # Bolsa balanceada 3 de cada 8 charcos para PuddleLurker en Piso 2
var active_locked_room: Vector2i = Vector2i(-999, -999)
var current_inside_room: Vector2i = Vector2i(-999, -999)
var is_in_lockdown: bool = false
var chill_heal_accumulator: float = 0.0
var portal_node: Node2D = null
var portal_unlocked: bool = false
var fog_layer: Node2D = null
var rey_slime_pit_helper: Node2D = null
var rey_slime_origin_room: Vector2i = Vector2i(-999, -999)
var b2_se_dash_times: Array[float] = []
var b2_prev_dashing: bool = false

@onready var floor_layer: Node2D = $ArenaFloor
@onready var spawn_point: Marker2D = get_node_or_null("SpawnPoint") as Marker2D
@onready var camera_zones_layer: Node2D = get_node_or_null("CameraZones") as Node2D
@onready var zone_camera: ZoneCameraController = get_node_or_null("ZoneCameraController") as ZoneCameraController
@onready var world_y_sort: Node2D = $WorldYSort
@onready var player: Player = $WorldYSort/Player
@onready var room_info_label: Label = $HUD/RoomBannerLabel


func _ready() -> void:
	if GameState.is_fixed_floor():
		GameState.load_floor_data(1)
	elif GameState.dungeon_map.is_empty():
		GameState.load_floor_data(GameState.current_floor)
	if player and not player.abyss_return_completed.is_connected(_on_player_abyss_return_completed):
		player.abyss_return_completed.connect(_on_player_abyss_return_completed)
	_setup_fog_layer()
	_build_entire_continuous_floor()
	_setup_rey_slime_pit_helper()


func _setup_rey_slime_pit_helper() -> void:
	if rey_slime_pit_helper != null and is_instance_valid(rey_slime_pit_helper):
		rey_slime_pit_helper.queue_free()
		rey_slime_pit_helper = null
	var helper_script: GDScript = _load_script_if_exists(REY_SLIME_PIT_HELPER_SCRIPT_PATH)
	if helper_script == null:
		return
	rey_slime_pit_helper = Node2D.new()
	rey_slime_pit_helper.name = "ReySlimePitHelper"
	rey_slime_pit_helper.set_script(helper_script)
	add_child(rey_slime_pit_helper)
	if rey_slime_pit_helper.has_method("setup_controller"):
		rey_slime_pit_helper.call("setup_controller", floor_layer, world_y_sort, player, room_info_label, camera_zones_layer, zone_camera, false)
	if rey_slime_pit_helper.has_signal("returned_from_special_room"):
		rey_slime_pit_helper.connect("returned_from_special_room", _on_returned_from_rey_slime_special_room)


func _exit_tree() -> void:
	GameState.in_rey_slime_special_room = false


func _setup_fog_layer() -> void:
	if fog_layer != null and is_instance_valid(fog_layer):
		fog_layer.queue_free()
	fog_layer = Node2D.new()
	fog_layer.name = "FogLayer"
	fog_layer.z_index = 0
	add_child(fog_layer)


func _set_lockdown_state(locked: bool) -> void:
	is_in_lockdown = locked
	GameState.is_room_in_lockdown = locked


func _build_entire_continuous_floor() -> void:
	GameState.ensure_chill_before_trap_rooms()
	room_runtime.clear()
	corridor_rects_world.clear()
	elevation_ramps.clear()
	corridor_fog_entries.clear()
	floor2_puddle_mob_bag.clear()
	if zone_camera != null:
		zone_camera.clear_registered_zones()
	if camera_zones_layer != null:
		for child in camera_zones_layer.get_children():
			child.queue_free()
	active_locked_room = Vector2i(-999, -999)
	current_inside_room = GameState.START_COORDS
	_set_lockdown_state(false)
	portal_unlocked = false

	var floor_tiles_by_level: Dictionary = {
		0: {},
		1: {}
	}

	# En el Piso 1 no se generan barreras/cortes de elevación en los túneles (pasillos 100% transitables sin Destello Negro mejorado)
	if GameState.current_floor == 1:
		for k_r: Vector2i in GameState.dungeon_map.keys():
			(GameState.dungeon_map[k_r] as Dictionary)["elevation_level"] = 0
		GameState.overpass_links.clear()

	# 1. Tallar todas las cámaras orgánicas de gruta separadas por elevation_level (0 y 1)
	for coords: Vector2i in GameState.dungeon_map.keys():
		var room: Dictionary = GameState.dungeon_map[coords]
		var elev: int = 0 if GameState.current_floor == 1 else clampi(int(room.get("elevation_level", 0)), 0, 1)
		var tile_rects: Array[Rect2i] = get_room_tile_rects(room)
		for tile_r: Rect2i in tile_rects:
			_carve_tile_rect(floor_tiles_by_level[elev] as Dictionary, tile_r)
		_draw_room_floor_visuals(room, tile_rects)
		_init_room_runtime_entry(coords, room, tile_rects)

	# 2. Tallar pasillos ortogonales entre cámaras conectadas (sin barreras en túneles del Piso 1)
	for coords: Vector2i in GameState.dungeon_map.keys():
		var room: Dictionary = GameState.dungeon_map[coords]
		var elev_a: int = 0 if GameState.current_floor == 1 else clampi(int(room.get("elevation_level", 0)), 0, 1)
		var conns: Dictionary = room["connections"]
		for d_key: String in ["E", "S"]:
			if bool(conns.get(d_key, false)):
				var n_coords: Vector2i = coords + (GameState.DIR_VECTORS[d_key] as Vector2i)
				if GameState.dungeon_map.has(n_coords):
					var room_b: Dictionary = GameState.dungeon_map[n_coords]
					var elev_b: int = 0 if GameState.current_floor == 1 else clampi(int(room_b.get("elevation_level", 0)), 0, 1)
					var corr_tile_rect: Rect2i = _get_corridor_tile_rect(coords, n_coords, d_key)
					var w_rect: Rect2 = Rect2(
						Vector2(corr_tile_rect.position) * TILE_SIZE,
						Vector2(corr_tile_rect.size) * TILE_SIZE
					)
					if elev_a == elev_b or GameState.current_floor == 1:
						_carve_tile_rect(floor_tiles_by_level[elev_a] as Dictionary, corr_tile_rect)
						_draw_corridor_floor_visual(corr_tile_rect, elev_a)
					else:
						_build_elevation_ramp_corridor(corr_tile_rect, d_key == "E", elev_a, elev_b, floor_tiles_by_level)

					corridor_rects_world.append({
						"a": coords,
						"b": n_coords,
						"rect": w_rect.grow(16.0),
						"elevation_level": maxi(elev_a, elev_b)
					})
					var corr_cam_elev: int = elev_a if elev_a == elev_b else -1
					_create_corridor_camera_zone(coords, n_coords, w_rect, d_key == "E", corr_cam_elev)
					_create_corridor_fog_overlay(w_rect, d_key == "E", elev_a, elev_b)

	# 2b. Construir puentes / pasarelas superpuestas (solo en Piso 2+; nunca en Piso 1)
	if GameState.current_floor >= 2:
		_build_overpass_bridges(floor_tiles_by_level)

	# 3. Generar muros perimetrales 2.5D separados por nivel de elevación (sin colisiones cruzadas entre alturas)
	_generate_merged_walls_from_floor(floor_tiles_by_level[0] as Dictionary, 0)
	_generate_merged_walls_from_floor(floor_tiles_by_level[1] as Dictionary, 1)

	# 4. Configurar cada cámara (rejas, triggers Area2D, CameraZone, pilares, fuentes Chill, velos RoomFogOverlay por nivel)
	for coords: Vector2i in GameState.dungeon_map.keys():
		_populate_chamber(coords)

	# 5. Posicionar a Rym en el SpawnPoint / Checkpoint activo (o restaurar tras volver del plano 3D / spawn en jefe F2)
	if player:
		var returning_3d: bool = GameState.pending_return_from_3d
		var spawn_at_boss: bool = (not returning_3d) and GameState.pending_spawn_at_boss and GameState.dungeon_map.has(GameState.boss_room_coords)
		GameState.pending_return_from_3d = false
		GameState.pending_spawn_at_boss = false

		var spawn_c: Vector2i = GameState.checkpoint_coords if GameState.dungeon_map.has(GameState.checkpoint_coords) else GameState.START_COORDS
		var spawn_world: Vector2 = GameState.macro_to_world_center(spawn_c)
		if returning_3d and GameState.dungeon_map.has(GameState.return_from_3d_room_coords):
			spawn_c = GameState.return_from_3d_room_coords
			spawn_world = GameState.return_from_3d_player_pos
		elif spawn_at_boss:
			spawn_c = GameState.boss_room_coords
			var boss_room_dict: Dictionary = GameState.dungeon_map[spawn_c]
			boss_room_dict["cleared"] = false
			spawn_world = GameState.macro_to_world_center(spawn_c) + Vector2(0.0, 260.0)
		if spawn_point != null:
			spawn_point.global_position = spawn_world
			player.global_position = spawn_point.global_position
		else:
			player.global_position = spawn_world
		if spawn_at_boss:
			player.facing_dir = Vector2.UP
		var spawn_elev: int = clampi(int((GameState.dungeon_map[spawn_c] as Dictionary).get("elevation_level", 0)), 0, 1)
		player.set_elevation_level(spawn_elev)
		GameState.current_room_coords = spawn_c
		current_inside_room = spawn_c
		GameState.player_world_pos = player.global_position
		GameState.mark_room_discovered(spawn_c)
		_update_room_fog_overlays(1.0)
		_update_hud_banner_for_room(spawn_c)
		if zone_camera != null:
			zone_camera.snap_to_player_zone()
		if spawn_at_boss:
			_on_player_entered_room_trigger.call_deferred(spawn_c)


func _on_player_abyss_return_completed(target_coords: Vector2i) -> void:
	current_inside_room = target_coords
	if player and GameState.dungeon_map.has(target_coords):
		var target_elev: int = clampi(int((GameState.dungeon_map[target_coords] as Dictionary).get("elevation_level", 0)), 0, 1)
		player.set_elevation_level(target_elev)
	_update_room_fog_overlays(1.0)
	_update_hud_banner_for_room(target_coords)
	if zone_camera != null:
		zone_camera.snap_to_player_zone()


## Devuelve los rectángulos en coordenadas de tiles que componen la silueta orgánica de cada gruta/cámara.
## Todas las formas mantienen libres los ejes cardinales centrales para garantizar entradas limpias a los pasillos.
static func get_room_tile_rects(room: Dictionary) -> Array[Rect2i]:
	var coords: Vector2i = room["coords"] as Vector2i
	var rel: Vector2i = coords - GameState.START_COORDS
	var center_t: Vector2i = rel * MACRO_PITCH_TILES
	var size_t: Vector2i = room.get("size_tiles", Vector2i(40, 40)) as Vector2i
	var hw: int = int(size_t.x / 2.0)
	var hh: int = int(size_t.y / 2.0)
	var shape_name: String = str(room.get("room_shape", "GROTTO_CAVERN"))
	var seed_v: int = absi(int(room.get("layout_seed", 0)))

	match shape_name:
		"START_PANORAMIC":
			return [Rect2i(center_t.x - hw, center_t.y - hh, size_t.x, size_t.y)]

		"GROTTO_CAVERN":
			var shift_x: int = -3 if (seed_v % 2 == 0) else 3
			var shift_y: int = -3 if (int(seed_v / 2.0) % 2 == 0) else 3
			return [
				Rect2i(center_t.x - hw, center_t.y - 9, size_t.x, 18),
				Rect2i(center_t.x - 10, center_t.y - hh, 20, size_t.y),
				Rect2i(center_t.x - (hw - 4), center_t.y - (hh - 4), size_t.x - 8, size_t.y - 8),
				Rect2i(center_t.x - 12 + shift_x, center_t.y - 12 + shift_y, 24, 24)
			]

		"GROTTO_CRESCENT":
			var side: int = 1 if (seed_v % 2 == 0) else -1
			return [
				Rect2i(center_t.x - hw, center_t.y - 8, size_t.x, 16),
				Rect2i(center_t.x - 8, center_t.y - hh, 16, size_t.y),
				Rect2i(center_t.x - (hw - 3) + side * 2, center_t.y - (hh - 5), size_t.x - 10, size_t.y - 10),
				Rect2i(center_t.x - (hw - 7) - side * 3, center_t.y - (hh - 2), size_t.x - 16, size_t.y - 6)
			]

		"GROTTO_CROSS":
			return [
				Rect2i(center_t.x - hw, center_t.y - 10, size_t.x, 20),
				Rect2i(center_t.x - 10, center_t.y - hh, 20, size_t.y),
				Rect2i(center_t.x - 15, center_t.y - 15, 30, 30)
			]

		"GROTTO_CHAMBER_H":
			var off_y: int = -2 if (seed_v % 2 == 0) else 2
			return [
				Rect2i(center_t.x - hw, center_t.y - 8, size_t.x, 16),
				Rect2i(center_t.x - (hw - 6), center_t.y - hh, size_t.x - 12, size_t.y),
				Rect2i(center_t.x - 12, center_t.y - (hh - 2) + off_y, 24, size_t.y - 4)
			]

		"GROTTO_CHAMBER_V":
			var off_x: int = -2 if (seed_v % 2 == 0) else 2
			return [
				Rect2i(center_t.x - 8, center_t.y - hh, 16, size_t.y),
				Rect2i(center_t.x - hw, center_t.y - (hh - 6), size_t.x, size_t.y - 12),
				Rect2i(center_t.x - (hw - 2) + off_x, center_t.y - 12, size_t.x - 4, 24)
			]

		"CHILL_30X30", "TRAP_36X36":
			return [
				Rect2i(center_t.x - hw, center_t.y - (hh - 4), size_t.x, size_t.y - 8),
				Rect2i(center_t.x - (hw - 4), center_t.y - hh, size_t.x - 8, size_t.y)
			]

		"BOSS_58X58":
			return [
				Rect2i(center_t.x - hw, center_t.y - (hh - 5), size_t.x, size_t.y - 10),
				Rect2i(center_t.x - (hw - 5), center_t.y - hh, size_t.x - 10, size_t.y)
			]

		"L_SHAPE":
			var cut_inner: int = 7
			var corner: int = absi(int(room.get("l_cutout_corner", 0))) % 4
			match corner:
				0:
					return [
						Rect2i(center_t.x - cut_inner, center_t.y - hh, hw + cut_inner, size_t.y),
						Rect2i(center_t.x - hw, center_t.y - cut_inner, hw - cut_inner, hh + cut_inner)
					]
				1:
					return [
						Rect2i(center_t.x - hw, center_t.y - hh, hw + cut_inner, size_t.y),
						Rect2i(center_t.x + cut_inner, center_t.y - cut_inner, hw - cut_inner, hh + cut_inner)
					]
				2:
					return [
						Rect2i(center_t.x - cut_inner, center_t.y - hh, hw + cut_inner, size_t.y),
						Rect2i(center_t.x - hw, center_t.y - hh, hw - cut_inner, hh + cut_inner)
					]
				_:
					return [
						Rect2i(center_t.x - hw, center_t.y - hh, hw + cut_inner, size_t.y),
						Rect2i(center_t.x + cut_inner, center_t.y - hh, hw - cut_inner, hh + cut_inner)
					]

	return [
		Rect2i(center_t.x - hw, center_t.y - (hh - 3), size_t.x, size_t.y - 6),
		Rect2i(center_t.x - (hw - 3), center_t.y - hh, size_t.x - 6, size_t.y)
	]


func _get_corridor_tile_rect(a: Vector2i, b: Vector2i, dir_from_a: String) -> Rect2i:
	var room_a: Dictionary = GameState.dungeon_map[a]
	var room_b: Dictionary = GameState.dungeon_map[b]
	var ca: Vector2i = (a - GameState.START_COORDS) * MACRO_PITCH_TILES
	var cb: Vector2i = (b - GameState.START_COORDS) * MACRO_PITCH_TILES
	var sa: Vector2i = room_a.get("size_tiles", Vector2i(40, 40)) as Vector2i
	var sb: Vector2i = room_b.get("size_tiles", Vector2i(40, 40)) as Vector2i

	if dir_from_a == "E":
		var x_start: int = ca.x + int(sa.x / 2.0) - 1
		var x_end: int = cb.x - int(sb.x / 2.0) + 1
		return Rect2i(x_start, ca.y - CORRIDOR_HALF_WIDTH_TILES, maxi(2, x_end - x_start), CORRIDOR_HALF_WIDTH_TILES * 2)
	else:
		var y_start: int = ca.y + int(sa.y / 2.0) - 1
		var y_end: int = cb.y - int(sb.y / 2.0) + 1
		return Rect2i(ca.x - CORRIDOR_HALF_WIDTH_TILES, y_start, CORRIDOR_HALF_WIDTH_TILES * 2, maxi(2, y_end - y_start))


func _carve_tile_rect(floor_tiles: Dictionary, rect: Rect2i) -> void:
	for tx in range(rect.position.x, rect.position.x + rect.size.x):
		for ty in range(rect.position.y, rect.position.y + rect.size.y):
			floor_tiles[Vector2i(tx, ty)] = true


func _draw_room_floor_visuals(room: Dictionary, tile_rects: Array[Rect2i]) -> void:
	var r_type: String = str(room.get("room_type", "NORMAL"))
	var elev: int = clampi(int(room.get("elevation_level", 0)), 0, 1)
	var floor_z: int = 16 if elev == 1 else -10
	var base_col: Color = Color(0.11, 0.13, 0.19, 1.0)
	var accent_col: Color = Color(0.15, 0.18, 0.27, 1.0)
	var rock_col: Color = Color(0.20, 0.22, 0.30, 0.55)

	match r_type:
		"START":
			base_col = Color(0.15, 0.14, 0.10, 1.0)
			accent_col = Color(0.28, 0.24, 0.12, 1.0)
		"CHILL":
			base_col = Color(0.09, 0.16, 0.22, 1.0)
			accent_col = Color(0.13, 0.25, 0.34, 1.0)
		"TRAP":
			base_col = Color(0.16, 0.10, 0.13, 1.0)
			accent_col = Color(0.25, 0.13, 0.17, 1.0)
		"BOSS":
			if GameState.current_floor == 2:
				# Piso 2 (Tulpa): elimina el borde/franja rojo oscuro y lo integra con tonos pétreos húmedos para el río
				base_col = Color(0.10, 0.16, 0.24, 1.0)
				accent_col = Color(0.14, 0.21, 0.30, 1.0)
				rock_col = Color(0.19, 0.27, 0.38, 0.65)
			else:
				base_col = Color(0.17, 0.08, 0.12, 1.0)
				accent_col = Color(0.28, 0.10, 0.17, 1.0)
		_:
			if elev == 1:
				# Nivel elevado: tonos pétreos cálidos/gruta superior con sombra proyectada debajo
				base_col = Color(0.16, 0.15, 0.23, 1.0)
				accent_col = Color(0.22, 0.21, 0.32, 1.0)
				rock_col = Color(0.32, 0.28, 0.42, 0.60)

	var is_floor2_boss: bool = (r_type == "BOSS" and GameState.current_floor == 2)
	if is_floor2_boss:
		# Doble pasada limpia: primero toda la base y luego todo el interior para evitar costuras/líneas verticales oscuras
		for tile_r: Rect2i in tile_rects:
			var pos_px: Vector2 = Vector2(tile_r.position) * TILE_SIZE
			var size_px: Vector2 = Vector2(tile_r.size) * TILE_SIZE
			var poly: Polygon2D = Polygon2D.new()
			poly.z_index = floor_z
			poly.color = base_col
			poly.polygon = PackedVector2Array([
				pos_px,
				pos_px + Vector2(size_px.x, 0.0),
				pos_px + size_px,
				pos_px + Vector2(0.0, size_px.y)
			])
			floor_layer.add_child(poly)
		var inner_m2: float = 34.0
		for tile_r: Rect2i in tile_rects:
			var pos_px2: Vector2 = Vector2(tile_r.position) * TILE_SIZE
			var size_px2: Vector2 = Vector2(tile_r.size) * TILE_SIZE
			if size_px2.x > 100.0 and size_px2.y > 100.0:
				var inner2: Polygon2D = Polygon2D.new()
				inner2.z_index = floor_z
				inner2.color = accent_col
				inner2.polygon = PackedVector2Array([
					pos_px2 + Vector2(inner_m2, inner_m2),
					pos_px2 + Vector2(size_px2.x - inner_m2, inner_m2),
					pos_px2 + size_px2 - Vector2(inner_m2, inner_m2),
					pos_px2 + Vector2(inner_m2, size_px2.y - inner_m2)
				])
				floor_layer.add_child(inner2)
	else:
		for tile_r: Rect2i in tile_rects:
			var pos_px: Vector2 = Vector2(tile_r.position) * TILE_SIZE
			var size_px: Vector2 = Vector2(tile_r.size) * TILE_SIZE

			if elev == 1:
				var cliff_shadow: Polygon2D = Polygon2D.new()
				cliff_shadow.z_index = 14
				cliff_shadow.color = Color(0.02, 0.01, 0.05, 0.55)
				cliff_shadow.polygon = PackedVector2Array([
					pos_px + Vector2(14.0, 18.0),
					pos_px + Vector2(size_px.x + 14.0, 18.0),
					pos_px + size_px + Vector2(14.0, 18.0),
					pos_px + Vector2(14.0, size_px.y + 18.0)
				])
				floor_layer.add_child(cliff_shadow)

			var poly: Polygon2D = Polygon2D.new()
			poly.z_index = floor_z
			poly.color = base_col
			poly.polygon = PackedVector2Array([
				pos_px,
				pos_px + Vector2(size_px.x, 0.0),
				pos_px + size_px,
				pos_px + Vector2(0.0, size_px.y)
			])
			floor_layer.add_child(poly)

			var inner_margin: float = 34.0
			if size_px.x > 100.0 and size_px.y > 100.0:
				var inner: Polygon2D = Polygon2D.new()
				inner.z_index = floor_z
				inner.color = accent_col
				inner.polygon = PackedVector2Array([
					pos_px + Vector2(inner_margin, inner_margin),
					pos_px + Vector2(size_px.x - inner_margin, inner_margin),
					pos_px + size_px - Vector2(inner_margin, inner_margin),
					pos_px + Vector2(inner_margin, size_px.y - inner_margin)
				])
				floor_layer.add_child(inner)

	# Estratos rocosos y detalles orgánicos de cueva (deterministas según layout_seed)
	# En el Jefe del Piso 2 se sustituyen por 6-7 piedras irregulares dedicadas con separación media garantizada.
	if r_type != "START" and not is_floor2_boss:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = int(room.get("layout_seed", 1337))
		var center_w: Vector2 = GameState.macro_to_world_center(room["coords"] as Vector2i)
		for _i in range(6):
			var off: Vector2 = Vector2(rng.randf_range(-340.0, 340.0), rng.randf_range(-280.0, 280.0))
			var pt: Vector2 = center_w + off
			var inside: bool = false
			for tile_r: Rect2i in tile_rects:
				var wr: Rect2 = Rect2(Vector2(tile_r.position) * TILE_SIZE, Vector2(tile_r.size) * TILE_SIZE).grow(-56.0)
				if wr.has_point(pt):
					inside = true
					break
			if not inside:
				continue
			var rad_x: float = rng.randf_range(26.0, 62.0)
			var rad_y: float = rng.randf_range(18.0, 44.0)
			var patch: Polygon2D = Polygon2D.new()
			patch.z_index = floor_z
			patch.color = rock_col
			patch.position = pt
			patch.polygon = PackedVector2Array([
				Vector2(-rad_x, -rad_y * 0.35),
				Vector2(-rad_x * 0.4, -rad_y),
				Vector2(rad_x * 0.55, -rad_y * 0.8),
				Vector2(rad_x, rad_y * 0.2),
				Vector2(rad_x * 0.35, rad_y),
				Vector2(-rad_x * 0.6, rad_y * 0.75)
			])
			floor_layer.add_child(patch)


func _draw_corridor_floor_visual(tile_r: Rect2i, elev: int = 0) -> void:
	var pos_px: Vector2 = Vector2(tile_r.position) * TILE_SIZE
	var size_px: Vector2 = Vector2(tile_r.size) * TILE_SIZE
	var floor_z: int = 16 if elev == 1 else -10

	if elev == 1:
		var shadow_p: Polygon2D = Polygon2D.new()
		shadow_p.z_index = 14
		shadow_p.color = Color(0.02, 0.01, 0.05, 0.58)
		shadow_p.polygon = PackedVector2Array([
			pos_px + Vector2(10.0, 14.0),
			pos_px + Vector2(size_px.x + 10.0, 14.0),
			pos_px + size_px + Vector2(10.0, 14.0),
			pos_px + Vector2(10.0, size_px.y + 14.0)
		])
		floor_layer.add_child(shadow_p)

	var poly: Polygon2D = Polygon2D.new()
	poly.z_index = floor_z
	poly.color = Color(0.15, 0.14, 0.22, 1.0) if elev == 1 else Color(0.09, 0.11, 0.16, 1.0)
	poly.polygon = PackedVector2Array([
		pos_px,
		pos_px + Vector2(size_px.x, 0.0),
		pos_px + size_px,
		pos_px + Vector2(0.0, size_px.y)
	])
	floor_layer.add_child(poly)


## Divide un pasillo que conecta dos elevaciones distintas (0 <-> 1) con una rampa de escalones de piedra
## manteniendo el piso/franjas de rampa siempre por debajo de Rym y sincronizando su elevación antes del borde elevado.
func _build_elevation_ramp_corridor(
	corr_rect: Rect2i,
	is_horizontal: bool,
	elev_a: int,
	elev_b: int,
	floor_tiles_by_level: Dictionary
) -> void:
	var rect_a_col: Rect2i
	var rect_b_col: Rect2i
	var vis_elev1_rect: Rect2i
	var ramp_rect_px: Rect2
	var sensor_a_rect: Rect2
	var sensor_b_rect: Rect2
	var mid_px: float = 0.0
	var ramp_world_rect: Rect2 = Rect2(Vector2(corr_rect.position) * TILE_SIZE, Vector2(corr_rect.size) * TILE_SIZE)

	if is_horizontal:
		var mid_x: int = corr_rect.position.x + int(corr_rect.size.x / 2.0)
		var end_x: int = corr_rect.position.x + corr_rect.size.x
		# Solapar +-4 tiles en colisiones para permitir transición temprana de z_index sin chocar con bordes de nivel
		rect_a_col = Rect2i(corr_rect.position.x, corr_rect.position.y, maxi(4, mini(end_x, mid_x + 4) - corr_rect.position.x), corr_rect.size.y)
		var start_b_x: int = maxi(corr_rect.position.x, mid_x - 4)
		rect_b_col = Rect2i(start_b_x, corr_rect.position.y, maxi(4, end_x - start_b_x), corr_rect.size.y)
		mid_px = float(mid_x) * TILE_SIZE
		var y_px: float = float(corr_rect.position.y) * TILE_SIZE
		var h_px: float = float(corr_rect.size.y) * TILE_SIZE
		ramp_rect_px = Rect2(mid_px - 36.0, y_px, 72.0, h_px)
		sensor_a_rect = Rect2(mid_px - 88.0, y_px, 76.0, h_px)
		sensor_b_rect = Rect2(mid_px + 12.0, y_px, 76.0, h_px)
		if elev_a == 1:
			var vis_w_a: int = maxi(1, (mid_x - 2) - corr_rect.position.x)
			vis_elev1_rect = Rect2i(corr_rect.position.x, corr_rect.position.y, vis_w_a, corr_rect.size.y)
		else:
			var vis_start_b: int = mini(end_x - 1, mid_x + 2)
			vis_elev1_rect = Rect2i(vis_start_b, corr_rect.position.y, maxi(1, end_x - vis_start_b), corr_rect.size.y)
	else:
		var mid_y: int = corr_rect.position.y + int(corr_rect.size.y / 2.0)
		var end_y: int = corr_rect.position.y + corr_rect.size.y
		rect_a_col = Rect2i(corr_rect.position.x, corr_rect.position.y, corr_rect.size.x, maxi(4, mini(end_y, mid_y + 4) - corr_rect.position.y))
		var start_b_y: int = maxi(corr_rect.position.y, mid_y - 4)
		rect_b_col = Rect2i(corr_rect.position.x, start_b_y, corr_rect.size.x, maxi(4, end_y - start_b_y))
		mid_px = float(mid_y) * TILE_SIZE
		var x_px: float = float(corr_rect.position.x) * TILE_SIZE
		var w_px: float = float(corr_rect.size.x) * TILE_SIZE
		ramp_rect_px = Rect2(x_px, mid_px - 36.0, w_px, 72.0)
		# Cuando el nivel elevado está arriba (elev_a == 1), adelantar el sensor hacia abajo para que la cabeza de Rym nunca quede bajo el piso elevado
		if elev_a == 1:
			sensor_a_rect = Rect2(x_px, mid_px - 76.0, w_px, 104.0)
			sensor_b_rect = Rect2(x_px, mid_px + 52.0, w_px, 64.0)
			var vis_h_a: int = maxi(1, (mid_y - 2) - corr_rect.position.y)
			vis_elev1_rect = Rect2i(corr_rect.position.x, corr_rect.position.y, corr_rect.size.x, vis_h_a)
		else:
			sensor_a_rect = Rect2(x_px, mid_px - 88.0, w_px, 76.0)
			sensor_b_rect = Rect2(x_px, mid_px + 12.0, w_px, 76.0)
			var vis_start_by: int = mini(end_y - 1, mid_y + 2)
			vis_elev1_rect = Rect2i(corr_rect.position.x, vis_start_by, corr_rect.size.x, maxi(1, end_y - vis_start_by))

	_carve_tile_rect(floor_tiles_by_level[elev_a] as Dictionary, rect_a_col)
	_carve_tile_rect(floor_tiles_by_level[elev_b] as Dictionary, rect_b_col)

	# Base continua en z_index = -10 bajo todo el pasillo + tramo visual elevado solo más allá del borde de la rampa
	_draw_corridor_floor_visual(corr_rect, 0)
	_draw_corridor_floor_visual(vis_elev1_rect, 1)

	# Visual de escalones/rampa pétrea: z_index = -6 y -5 (sobre el piso -10 y SIEMPRE debajo de Rym en nivel 0 [z=2] y nivel 1 [z=22])
	var ramp_base: Polygon2D = Polygon2D.new()
	ramp_base.z_index = -6
	ramp_base.color = Color(0.24, 0.22, 0.34, 1.0)
	ramp_base.polygon = PackedVector2Array([
		ramp_rect_px.position,
		ramp_rect_px.position + Vector2(ramp_rect_px.size.x, 0.0),
		ramp_rect_px.position + ramp_rect_px.size,
		ramp_rect_px.position + Vector2(0.0, ramp_rect_px.size.y)
	])
	floor_layer.add_child(ramp_base)

	for s_i in range(4):
		var frac: float = float(s_i + 1) / 5.0
		var step_bar: Polygon2D = Polygon2D.new()
		step_bar.z_index = -5
		step_bar.color = Color(0.75, 0.62, 0.32, 0.72)
		if is_horizontal:
			var sx: float = ramp_rect_px.position.x + ramp_rect_px.size.x * frac
			step_bar.polygon = PackedVector2Array([
				Vector2(sx - 2.0, ramp_rect_px.position.y + 8.0),
				Vector2(sx + 2.0, ramp_rect_px.position.y + 8.0),
				Vector2(sx + 2.0, ramp_rect_px.end.y - 8.0),
				Vector2(sx - 2.0, ramp_rect_px.end.y - 8.0)
			])
		else:
			var sy: float = ramp_rect_px.position.y + ramp_rect_px.size.y * frac
			step_bar.polygon = PackedVector2Array([
				Vector2(ramp_rect_px.position.x + 8.0, sy - 2.0),
				Vector2(ramp_rect_px.end.x - 8.0, sy - 2.0),
				Vector2(ramp_rect_px.end.x - 8.0, sy + 2.0),
				Vector2(ramp_rect_px.position.x + 8.0, sy + 2.0)
			])
		floor_layer.add_child(step_bar)

	elevation_ramps.append({
		"rect": ramp_world_rect.grow(8.0),
		"is_horizontal": is_horizontal,
		"mid_px": mid_px,
		"elev_a": elev_a,
		"elev_b": elev_b
	})

	_spawn_elevation_sensor(sensor_a_rect, elev_a)
	_spawn_elevation_sensor(sensor_b_rect, elev_b)


func _spawn_elevation_sensor(rect_px: Rect2, target_elev: int) -> void:
	var area: Area2D = Area2D.new()
	area.collision_layer = 4
	area.collision_mask = 7
	area.monitoring = true
	area.monitorable = false
	var col: CollisionShape2D = CollisionShape2D.new()
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = rect_px.size
	col.shape = shape
	col.position = rect_px.get_center()
	area.add_child(col)
	area.body_entered.connect(func(body: Node2D) -> void:
		if body == player and player != null and player.current_elevation != target_elev:
			player.set_elevation_level(target_elev)
	)
	world_y_sort.add_child(area)


## Construye pasarelas / puentes elevados (elevation_level = 1) que superponen dos grutas elevadas
## pasando limpiamente POR ENCIMA de una cámara de nivel 0 sin bloquear ni colisionar con el nivel inferior.
func _build_overpass_bridges(floor_tiles_by_level: Dictionary) -> void:
	for ov: Dictionary in GameState.overpass_links:
		var a: Vector2i = ov["from"] as Vector2i
		var b: Vector2i = ov["to"] as Vector2i
		var d_key: String = str(ov.get("dir", "E"))
		if not GameState.dungeon_map.has(a) or not GameState.dungeon_map.has(b):
			continue
		var room_a: Dictionary = GameState.dungeon_map[a]
		var room_b: Dictionary = GameState.dungeon_map[b]
		var ca: Vector2i = (a - GameState.START_COORDS) * MACRO_PITCH_TILES
		var cb: Vector2i = (b - GameState.START_COORDS) * MACRO_PITCH_TILES
		var sa: Vector2i = room_a.get("size_tiles", Vector2i(40, 40)) as Vector2i
		var sb: Vector2i = room_b.get("size_tiles", Vector2i(40, 40)) as Vector2i

		var bridge_tr: Rect2i
		var is_horiz: bool = (d_key == "E")
		if is_horiz:
			var x_start: int = ca.x + int(sa.x / 2.0) - 2
			var x_end: int = cb.x - int(sb.x / 2.0) + 2
			bridge_tr = Rect2i(x_start, ca.y - CORRIDOR_HALF_WIDTH_TILES, maxi(4, x_end - x_start), CORRIDOR_HALF_WIDTH_TILES * 2)
		else:
			var y_start: int = ca.y + int(sa.y / 2.0) - 2
			var y_end: int = cb.y - int(sb.y / 2.0) + 2
			bridge_tr = Rect2i(ca.x - CORRIDOR_HALF_WIDTH_TILES, y_start, CORRIDOR_HALF_WIDTH_TILES * 2, maxi(4, y_end - y_start))

		_carve_tile_rect(floor_tiles_by_level[1] as Dictionary, bridge_tr)
		_draw_corridor_floor_visual(bridge_tr, 1)

		# Barandales visuales dorados/pétreos en el puente elevado
		var w_rect: Rect2 = Rect2(Vector2(bridge_tr.position) * TILE_SIZE, Vector2(bridge_tr.size) * TILE_SIZE)
		var trim_col: Color = Color(0.86, 0.68, 0.30, 0.85)
		if is_horiz:
			for y_bar: float in [w_rect.position.y + 4.0, w_rect.end.y - 10.0]:
				var bar: Polygon2D = Polygon2D.new()
				bar.z_index = 18
				bar.color = trim_col
				bar.polygon = PackedVector2Array([
					Vector2(w_rect.position.x, y_bar),
					Vector2(w_rect.end.x, y_bar),
					Vector2(w_rect.end.x, y_bar + 6.0),
					Vector2(w_rect.position.x, y_bar + 6.0)
				])
				floor_layer.add_child(bar)
		else:
			for x_bar: float in [w_rect.position.x + 4.0, w_rect.end.x - 10.0]:
				var bar: Polygon2D = Polygon2D.new()
				bar.z_index = 18
				bar.color = trim_col
				bar.polygon = PackedVector2Array([
					Vector2(x_bar, w_rect.position.y),
					Vector2(x_bar + 6.0, w_rect.position.y),
					Vector2(x_bar + 6.0, w_rect.end.y),
					Vector2(x_bar, w_rect.end.y)
				])
				floor_layer.add_child(bar)

		corridor_rects_world.append({
			"a": a,
			"b": b,
			"rect": w_rect.grow(16.0),
			"elevation_level": 1
		})
		_create_corridor_camera_zone(a, b, w_rect, is_horiz, 1)
		_create_corridor_fog_overlay(w_rect, is_horiz, 1, 1)


func _generate_merged_walls_from_floor(floor_tiles: Dictionary, elev: int = 0) -> void:
	var wall_tiles: Dictionary = {}
	for ft_var in floor_tiles.keys():
		var ft: Vector2i = ft_var as Vector2i
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				if dx == 0 and dy == 0:
					continue
				var nt: Vector2i = Vector2i(ft.x + dx, ft.y + dy)
				if not floor_tiles.has(nt):
					wall_tiles[nt] = true

	var remaining: Dictionary = wall_tiles.duplicate()
	var wall_keys: Array = remaining.keys()

	for k_var in wall_keys:
		var start_t: Vector2i = k_var as Vector2i
		if not remaining.has(start_t):
			continue

		var w: int = 1
		while remaining.has(Vector2i(start_t.x + w, start_t.y)):
			w += 1

		var h: int = 1
		var can_expand_y: bool = true
		while can_expand_y:
			for ix in range(w):
				if not remaining.has(Vector2i(start_t.x + ix, start_t.y + h)):
					can_expand_y = false
					break
			if can_expand_y:
				h += 1

		for iy in range(h):
			for ix in range(w):
				remaining.erase(Vector2i(start_t.x + ix, start_t.y + iy))

		var rect_px: Rect2 = Rect2(
			Vector2(start_t) * TILE_SIZE,
			Vector2(float(w) * TILE_SIZE, float(h) * TILE_SIZE)
		)
		_spawn_merged_wall_body(rect_px, elev)


func _spawn_merged_wall_body(rect: Rect2, elev: int = 0) -> void:
	var wall_body: StaticBody2D = StaticBody2D.new()
	var base_center: Vector2 = Vector2(rect.position.x + rect.size.x * 0.5, rect.position.y + rect.size.y)
	wall_body.position = base_center
	wall_body.collision_layer = 1 if elev == 0 else 2
	wall_body.collision_mask = 1 if elev == 0 else 2
	wall_body.z_index = 0 if elev == 0 else 20

	var hw: float = rect.size.x * 0.5
	var h: float = rect.size.y

	var front_face: Polygon2D = Polygon2D.new()
	front_face.color = Color(0.24, 0.22, 0.34, 1.0) if elev == 1 else Color(0.18, 0.21, 0.30, 1.0)
	front_face.polygon = PackedVector2Array([
		Vector2(-hw, 0.0),
		Vector2(hw, 0.0),
		Vector2(hw, -h),
		Vector2(-hw, -h)
	])
	wall_body.add_child(front_face)

	var top_face: Polygon2D = Polygon2D.new()
	top_face.color = Color(0.36, 0.33, 0.48, 1.0) if elev == 1 else Color(0.27, 0.31, 0.43, 1.0)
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


func _init_room_runtime_entry(coords: Vector2i, room: Dictionary, tile_rects: Array[Rect2i]) -> void:
	var world_rects: Array[Rect2] = []
	for tile_r: Rect2i in tile_rects:
		world_rects.append(Rect2(Vector2(tile_r.position) * TILE_SIZE, Vector2(tile_r.size) * TILE_SIZE))

	room_runtime[coords] = {
		"coords": coords,
		"center_world": GameState.macro_to_world_center(coords),
		"world_rects": world_rects,
		"enemies": [],
		"infested_pillars": [],
		"pillar_positions": [],
		"deep_pools": [],
		"shallow_pools": [],
		"puddle_mobs": [],
		"slime_fusions": [],
		"gates": [],
		"door_positions": [],
		"fountain": null,
		"fog_overlay": null,
		"trigger_area": null,
		"combat_started": false,
		"trap_wave": 0
	}
	var _unused: Dictionary = room


func _populate_chamber(coords: Vector2i) -> void:
	var room: Dictionary = GameState.dungeon_map[coords]
	var rt: Dictionary = room_runtime[coords]
	var center_w: Vector2 = rt["center_world"] as Vector2
	var r_type: String = str(room.get("room_type", "NORMAL"))
	var elev: int = clampi(int(room.get("elevation_level", 0)), 0, 1)
	var size_t: Vector2i = room.get("size_tiles", Vector2i(40, 40)) as Vector2i
	var half_px: Vector2 = Vector2(size_t) * TILE_SIZE * 0.5

	# 1. Crear Rejas/Compuertas físicas en las entradas de pasillo de esta cámara (y puentes elevados)
	var conns: Dictionary = room["connections"]
	var door_positions_arr: Array = rt["door_positions"] as Array
	for d_key: String in ["N", "S", "E", "W"]:
		var has_door: bool = bool(conns.get(d_key, false))
		if not has_door:
			for ov: Dictionary in GameState.overpass_links:
				var ov_dir: String = str(ov.get("dir", "E"))
				if (ov["from"] as Vector2i) == coords and d_key == ov_dir:
					has_door = true
					break
				if (ov["to"] as Vector2i) == coords and d_key == GameState.OPPOSITE_DIR[ov_dir]:
					has_door = true
					break
		if has_door:
			var gate_pos: Vector2 = center_w
			var is_horiz_gate: bool = true
			match d_key:
				"N":
					gate_pos = center_w + Vector2(0.0, -half_px.y - 14.0)
					is_horiz_gate = true
				"S":
					gate_pos = center_w + Vector2(0.0, half_px.y + 14.0)
					is_horiz_gate = true
				"W":
					gate_pos = center_w + Vector2(-half_px.x - 14.0, 0.0)
					is_horiz_gate = false
				"E":
					gate_pos = center_w + Vector2(half_px.x + 14.0, 0.0)
					is_horiz_gate = false
			door_positions_arr.append(gate_pos)
			var gate_dict: Dictionary = _create_room_gate(gate_pos, is_horiz_gate, r_type == "TRAP", elev)
			(rt["gates"] as Array).append(gate_dict)

	# 2. Crear Trigger Area2D retraído 48 px hacia el interior de la habitación desde las puertas
	_create_room_interior_trigger(coords, rt)

	# 3. Crear Capa de Niebla Visual (RoomFogOverlay #090812) para ocultar la habitación desde afuera
	_create_room_fog_overlay(coords, rt)

	# 3b. Crear CameraZone (Area2D) para transiciones automáticas Sala Fija / Encuadre de Sala
	_create_room_camera_zone(coords, room, rt)

	# 4. Poblar decoración y estructuras estáticas (incluyendo ~40% Pilares Infestados en salas de combate)
	match r_type:
		"START":
			_spawn_start_chamber_decor(center_w)
		"CHILL":
			var fountain_node: Node2D = _spawn_chill_fountain(center_w, elev)
			rt["fountain"] = fountain_node
		"TRAP":
			_spawn_trap_chamber_decor(center_w, elev)
			_spawn_normal_chamber_pillars(coords, room, center_w)
		"BOSS":
			_spawn_boss_chamber_structures(coords, room, center_w)
		"NORMAL":
			_spawn_normal_chamber_pillars(coords, room, center_w)


## Crea un Area2D retraído 48 px hacia el interior de la habitación para que Rym cruce completamente la puerta antes de cerrar rejas
func _create_room_interior_trigger(coords: Vector2i, rt: Dictionary) -> void:
	var room: Dictionary = GameState.dungeon_map[coords]
	var elev: int = clampi(int(room.get("elevation_level", 0)), 0, 1)
	var area: Area2D = Area2D.new()
	area.name = "RoomTrigger_%d_%d" % [coords.x, coords.y]
	area.collision_layer = 0
	area.collision_mask = 1 if elev == 0 else 2
	area.monitoring = true
	area.monitorable = false

	for wr_var in (rt["world_rects"] as Array):
		var wr: Rect2 = (wr_var as Rect2).grow(-TRIGGER_INSET_PX)
		if wr.size.x > 16.0 and wr.size.y > 16.0:
			var col: CollisionShape2D = CollisionShape2D.new()
			var shape: RectangleShape2D = RectangleShape2D.new()
			shape.size = wr.size
			col.shape = shape
			col.position = wr.position + wr.size * 0.5
			area.add_child(col)

	area.body_entered.connect(func(body: Node2D) -> void:
		if body == player and not is_in_lockdown and player.current_elevation == elev:
			_on_player_entered_room_trigger(coords)
	)
	world_y_sort.add_child(area)
	rt["trigger_area"] = area


## Crea el RoomFogOverlay (#090812) que cubre la sala cuando Rym no está dentro de ella (ajustado al interior sin invadir pasillos)
func _create_room_fog_overlay(coords: Vector2i, rt: Dictionary) -> void:
	var elev: int = clampi(int((GameState.dungeon_map[coords] as Dictionary).get("elevation_level", 0)), 0, 1)
	var fog_node: Node2D = Node2D.new()
	fog_node.name = "RoomFogOverlay"
	fog_node.z_index = 32 if elev == 1 else 12
	for wr_var in (rt["world_rects"] as Array):
		var wr: Rect2 = (wr_var as Rect2).grow(2.0)
		var poly: Polygon2D = Polygon2D.new()
		poly.color = FOG_COLOR
		poly.polygon = PackedVector2Array([
			wr.position,
			wr.position + Vector2(wr.size.x, 0.0),
			wr.position + wr.size,
			wr.position + Vector2(0.0, wr.size.y)
		])
		fog_node.add_child(poly)
	fog_layer.add_child(fog_node)
	rt["fog_overlay"] = fog_node


## Crea un velo oscuro (#090812) sobre el cuerpo interior de cada túnel dejando visible únicamente la boca/entrada
## (~48 px) cuando Rym está dentro de una sala, y revelando todo el túnel al entrar en él.
func _create_corridor_fog_overlay(w_rect: Rect2, is_horizontal: bool, elev_a: int, elev_b: int) -> void:
	if fog_layer == null:
		return
	var fog_rect: Rect2
	var reveal_rect: Rect2
	if is_horizontal:
		if w_rect.size.x <= 176.0:
			return
		fog_rect = Rect2(w_rect.position.x + 80.0, w_rect.position.y - 48.0, w_rect.size.x - 160.0, w_rect.size.y + 96.0)
		reveal_rect = Rect2(w_rect.position.x + 28.0, w_rect.position.y - 16.0, maxf(16.0, w_rect.size.x - 56.0), w_rect.size.y + 32.0)
	else:
		if w_rect.size.y <= 176.0:
			return
		fog_rect = Rect2(w_rect.position.x - 48.0, w_rect.position.y + 80.0, w_rect.size.x + 96.0, w_rect.size.y - 160.0)
		reveal_rect = Rect2(w_rect.position.x - 16.0, w_rect.position.y + 28.0, w_rect.size.x + 32.0, maxf(16.0, w_rect.size.y - 56.0))

	var max_elev: int = maxi(elev_a, elev_b)
	var corr_fog: Node2D = Node2D.new()
	corr_fog.name = "CorridorFogOverlay"
	corr_fog.z_index = 31 if max_elev == 1 else 11

	var poly: Polygon2D = Polygon2D.new()
	poly.color = FOG_COLOR
	poly.polygon = PackedVector2Array([
		fog_rect.position,
		fog_rect.position + Vector2(fog_rect.size.x, 0.0),
		fog_rect.position + fog_rect.size,
		fog_rect.position + Vector2(0.0, fog_rect.size.y)
	])
	corr_fog.add_child(poly)
	fog_layer.add_child(corr_fog)

	corridor_fog_entries.append({
		"fog_node": corr_fog,
		"reveal_rect": reveal_rect,
		"elev_a": elev_a,
		"elev_b": elev_b
	})


## Crea una CameraZone (Area2D) para cada habitación del piso:
## - START / CHILL: FIXED_ROOM (cámara fija centrada en la sala)
## - NORMAL / TRAP / BOSS: COMBAT_FRAME (encuadre de sala de combate)
func _create_room_camera_zone(coords: Vector2i, room: Dictionary, rt: Dictionary) -> void:
	if camera_zones_layer == null:
		return
	var r_type: String = str(room.get("room_type", "NORMAL"))
	var room_elev: int = clampi(int(room.get("elevation_level", 0)), 0, 1)
	var center_w: Vector2 = rt["center_world"] as Vector2
	var size_t: Vector2i = room.get("size_tiles", Vector2i(40, 40)) as Vector2i
	var size_px: Vector2 = Vector2(size_t) * TILE_SIZE

	var zone: CameraZone = CameraZone.new()
	zone.name = "RoomCamZone_%d_%d" % [coords.x, coords.y]
	zone.position = center_w
	zone.collision_layer = 4
	zone.collision_mask = 7
	zone.monitoring = true
	zone.monitorable = true
	zone.zone_name = "%s (%d,%d)" % [r_type, coords.x, coords.y]
	zone.zone_priority = 2
	zone.zone_elevation_level = room_elev
	zone.room_bounds_size = size_px
	zone.frame_padding_px = Vector2(72.0, 72.0)
	zone.auto_fit_to_room_bounds = true
	zone.position_lerp_speed = 6.5
	zone.zoom_lerp_speed = 5.2

	if r_type == "START":
		# Sala Inicial panorámica (42x24 tiles = 1344x768 px): llena toda la pantalla 16:9
		# mostrando solo los 4 umbrales/entradas en los bordes y ocultando los pasillos exteriores.
		zone.mode = CameraZone.CameraMode.FIXED_ROOM
		zone.auto_fit_to_room_bounds = false
		zone.target_zoom = Vector2(0.915, 0.915)
		zone.room_player_bias = 0.0
		zone.clamp_follow_to_bounds = false
	elif r_type == "CHILL":
		zone.mode = CameraZone.CameraMode.FIXED_ROOM
		zone.room_player_bias = 0.0
		zone.clamp_follow_to_bounds = false
	else:
		zone.mode = CameraZone.CameraMode.COMBAT_FRAME
		zone.room_player_bias = 0.25
		zone.clamp_follow_to_bounds = true

	for wr_var in (rt["world_rects"] as Array):
		var wr: Rect2 = wr_var as Rect2
		var col: CollisionShape2D = CollisionShape2D.new()
		var shape: RectangleShape2D = RectangleShape2D.new()
		shape.size = wr.size
		col.shape = shape
		col.position = (wr.position + wr.size * 0.5) - center_w
		zone.add_child(col)

	camera_zones_layer.add_child(zone)
	if zone_camera != null:
		zone_camera.register_zone(zone)


## Crea una CameraZone (Area2D) de túnel para cada pasillo físico:
## - TUNNEL_FOLLOW con mini zoom (1.18x) siguiendo suavemente a Rym
## - Recorta 44 px en cada extremo (el pasillo entra 32 px dentro de cada sala -> deja 12 px limpios tras el umbral)
func _create_corridor_camera_zone(a: Vector2i, b: Vector2i, w_rect: Rect2, is_horizontal: bool, elev: int = -1) -> void:
	if camera_zones_layer == null:
		return
	var inner_rect: Rect2 = w_rect
	if is_horizontal and inner_rect.size.x > 96.0:
		inner_rect.position.x += 44.0
		inner_rect.size.x -= 88.0
	elif not is_horizontal and inner_rect.size.y > 96.0:
		inner_rect.position.y += 44.0
		inner_rect.size.y -= 88.0

	var center_c: Vector2 = inner_rect.get_center()
	var zone: CameraZone = CameraZone.new()
	zone.name = "CorridorCamZone_%d_%d_%d_%d" % [a.x, a.y, b.x, b.y]
	zone.position = center_c
	zone.collision_layer = 4
	zone.collision_mask = 7
	zone.monitoring = true
	zone.monitorable = true
	zone.zone_name = "Túnel"
	zone.mode = CameraZone.CameraMode.TUNNEL_FOLLOW
	zone.zone_priority = 3
	zone.zone_elevation_level = elev
	zone.target_zoom = Vector2(1.18, 1.18)
	zone.auto_fit_to_room_bounds = false
	zone.room_bounds_size = inner_rect.size
	zone.clamp_follow_to_bounds = false
	zone.position_lerp_speed = 7.2
	zone.zoom_lerp_speed = 5.5

	var col: CollisionShape2D = CollisionShape2D.new()
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = inner_rect.size
	col.shape = shape
	zone.add_child(col)

	camera_zones_layer.add_child(zone)
	if zone_camera != null:
		zone_camera.register_zone(zone)


func _create_room_gate(pos: Vector2, is_horizontal: bool, is_trap_gate: bool, elev: int = 0) -> Dictionary:
	var gate_body: StaticBody2D = StaticBody2D.new()
	gate_body.position = pos
	_apply_elevation_to_node(gate_body, elev)

	var g_size: Vector2 = Vector2(140.0, 26.0) if is_horizontal else Vector2(26.0, 140.0)
	var col: CollisionShape2D = CollisionShape2D.new()
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = g_size
	col.shape = shape
	col.disabled = true
	gate_body.add_child(col)

	var bar_visual: Polygon2D = Polygon2D.new()
	var hw: float = g_size.x * 0.5
	var hh: float = g_size.y * 0.5
	bar_visual.color = Color(0.95, 0.16, 0.25, 0.88) if is_trap_gate else Color(0.88, 0.22, 0.42, 0.85)
	bar_visual.polygon = PackedVector2Array([
		Vector2(-hw, -hh),
		Vector2(hw, -hh),
		Vector2(hw, hh),
		Vector2(-hw, hh)
	])
	bar_visual.visible = false
	gate_body.add_child(bar_visual)

	world_y_sort.add_child(gate_body)
	return {
		"body": gate_body,
		"collider": col,
		"visual": bar_visual
	}


func _set_room_gates_locked(coords: Vector2i, locked: bool) -> void:
	if not room_runtime.has(coords):
		return
	var rt: Dictionary = room_runtime[coords]
	for g_var in (rt["gates"] as Array):
		var g: Dictionary = g_var as Dictionary
		var col = g.get("collider")
		var vis = g.get("visual")
		if is_instance_valid(col):
			(col as CollisionShape2D).disabled = not locked
			(col as CollisionShape2D).set_deferred("disabled", not locked)
		if is_instance_valid(vis):
			(vis as Polygon2D).visible = locked


## Destruye y desactiva permanentemente todos los colisionadores y visuales de las rejas de una habitación limpia
func _unlock_room_doors(coords: Vector2i) -> void:
	if not room_runtime.has(coords):
		return
	var rt: Dictionary = room_runtime[coords]
	var gates_arr: Array = rt["gates"] as Array
	for g_var in gates_arr:
		var g: Dictionary = g_var as Dictionary
		var col = g.get("collider")
		var vis = g.get("visual")
		var body = g.get("body")
		if is_instance_valid(col):
			(col as CollisionShape2D).disabled = true
			(col as CollisionShape2D).set_deferred("disabled", true)
		if is_instance_valid(vis):
			(vis as Polygon2D).visible = false
		if is_instance_valid(body):
			(body as Node).queue_free()
	gates_arr.clear()

	var trig = rt.get("trigger_area")
	if is_instance_valid(trig):
		(trig as Area2D).set_deferred("monitoring", false)
		(trig as Node).queue_free()
	rt["trigger_area"] = null


func _spawn_start_chamber_decor(center_w: Vector2) -> void:
	var ring: Polygon2D = Polygon2D.new()
	ring.position = center_w
	ring.color = Color("#FACC15")
	ring.color.a = 0.24
	ring.polygon = PackedVector2Array([
		Vector2(0, -180), Vector2(128, -128), Vector2(180, 0), Vector2(128, 128),
		Vector2(0, 180), Vector2(-128, 128), Vector2(-180, 0), Vector2(-128, -128)
	])
	floor_layer.add_child(ring)


func _spawn_chill_fountain(center_w: Vector2, elev: int = 0) -> Node2D:
	var s_node: Node2D = Node2D.new()
	s_node.position = center_w
	s_node.z_index = 22 if elev == 1 else 2

	var aura: Polygon2D = Polygon2D.new()
	aura.color = Color(0.22, 0.74, 0.97, 0.26)
	aura.polygon = PackedVector2Array([
		Vector2(0, -140), Vector2(98, -98), Vector2(140, 0), Vector2(98, 98),
		Vector2(0, 140), Vector2(-98, 98), Vector2(-140, 0), Vector2(-98, -98)
	])
	s_node.add_child(aura)

	var basin: Polygon2D = Polygon2D.new()
	basin.color = Color(0.18, 0.36, 0.48, 1.0)
	basin.polygon = PackedVector2Array([
		Vector2(-42, 18), Vector2(42, 18), Vector2(34, -18), Vector2(-34, -18)
	])
	s_node.add_child(basin)

	var crystal: Polygon2D = Polygon2D.new()
	crystal.color = Color("#38BDF8")
	crystal.polygon = PackedVector2Array([
		Vector2(0, -72), Vector2(22, -30), Vector2(0, 6), Vector2(-22, -30)
	])
	s_node.add_child(crystal)

	world_y_sort.add_child(s_node)
	return s_node


func _spawn_trap_chamber_decor(center_w: Vector2, elev: int = 0) -> void:
	var sigil: Polygon2D = Polygon2D.new()
	sigil.position = center_w
	sigil.z_index = 16 if elev == 1 else -9
	sigil.color = Color(0.93, 0.26, 0.26, 0.16)
	sigil.polygon = PackedVector2Array([
		Vector2(0, -130), Vector2(130, 0), Vector2(0, 130), Vector2(-130, 0)
	])
	floor_layer.add_child(sigil)


## Genera obstáculos interiores específicos por piso:
## - Piso 1: estalactitas/formaciones rocosas inferiores en posiciones aleatorias (sin cuadrícula fija de 4 pilares; ~40% infestadas de escoria)
## - Piso 2: sin pilares/estalactitas; genera lagunas de agua poco profunda (pisables) y lagunas profundas/huecos (no pisables)
## - Piso 3+: pilares estándar (sin infestación)
func _spawn_normal_chamber_pillars(coords: Vector2i, room: Dictionary, center_w: Vector2) -> void:
	var elev: int = clampi(int(room.get("elevation_level", 0)), 0, 1)
	var rt: Dictionary = room_runtime[coords]
	var infested_list: Array = rt["infested_pillars"] as Array
	var pillar_positions_list: Array = rt["pillar_positions"] as Array

	if GameState.current_floor == 1:
		var world_rects: Array = rt["world_rects"] as Array
		var target_count: int = randi_range(3, 5)
		var placed: int = 0
		var attempts: int = 0
		while placed < target_count and attempts < 48:
			attempts += 1
			if world_rects.is_empty():
				break
			var base_rect: Rect2 = (world_rects[randi() % world_rects.size()] as Rect2).grow(-140.0)
			if base_rect.size.x <= 40.0 or base_rect.size.y <= 40.0:
				continue
			var cand: Vector2 = Vector2(
				randf_range(base_rect.position.x, base_rect.end.x),
				randf_range(base_rect.position.y, base_rect.end.y)
			)
			if cand.distance_to(center_w) < 92.0:
				continue
			if not _is_world_point_safe_for_spawn(room, cand, 140.0, false):
				continue
			var too_close: bool = false
			for existing_var in pillar_positions_list:
				if cand.distance_to(existing_var as Vector2) < 145.0:
					too_close = true
					break
			if too_close:
				continue
			var is_infested: bool = randf() < 0.40
			var p_info: Dictionary = _spawn_floor1_stalactite_formation(cand, is_infested, elev)
			pillar_positions_list.append(cand)
			if is_infested:
				infested_list.append(p_info)
			placed += 1
		return

	if GameState.current_floor == 2:
		_spawn_floor2_water_features(coords, room, center_w, elev)
		return

	# Piso 3+: pilares estándar sin infestación
	var shape_name: String = str(room.get("room_shape", "GROTTO_CAVERN"))
	var offsets: Array[Vector2] = []
	match shape_name:
		"GROTTO_CAVERN", "GROTTO_CRESCENT", "GROTTO_CROSS", "SQUARE_LARGE":
			offsets = [Vector2(-240, -210), Vector2(240, -210), Vector2(-240, 210), Vector2(240, 210)]
		"GROTTO_CHAMBER_H", "RECT_WIDE", "ELONGATED_H":
			offsets = [Vector2(-340, -110), Vector2(340, -110), Vector2(-340, 110), Vector2(340, 110)]
		"GROTTO_CHAMBER_V", "RECT_TALL", "ELONGATED_V":
			offsets = [Vector2(-110, -320), Vector2(110, -320), Vector2(-110, 320), Vector2(110, 320)]
		"L_SHAPE":
			offsets = [Vector2(0, 0), Vector2(-220, 0), Vector2(220, 0)]
		_:
			offsets = [Vector2(-220, -190), Vector2(220, -190), Vector2(-220, 190), Vector2(220, 190)]

	for off: Vector2 in offsets:
		var p_pos: Vector2 = center_w + off
		if _is_world_point_safe_for_spawn(room, p_pos, 140.0, false):
			_spawn_25d_pillar(p_pos, false, elev)
			pillar_positions_list.append(p_pos)


## Formación rocosa / estalactita inferior del Piso 1 (silueta orgánica irregular en lugar de columna rectangular)
func _spawn_floor1_stalactite_formation(pos: Vector2, is_infested: bool = false, elev: int = 0) -> Dictionary:
	var p: StaticBody2D = StaticBody2D.new()
	p.position = pos
	_apply_elevation_to_node(p, elev)

	var h_scale: float = randf_range(0.86, 1.16)
	var flip_x: float = -1.0 if randf() < 0.5 else 1.0

	var shadow: Polygon2D = Polygon2D.new()
	shadow.color = Color(0.0, 0.0, 0.0, 0.40)
	shadow.polygon = PackedVector2Array([
		Vector2(-32, 4), Vector2(-14, 11), Vector2(18, 10), Vector2(34, 2),
		Vector2(24, -10), Vector2(-18, -11)
	])
	p.add_child(shadow)

	var main_spire: Polygon2D = Polygon2D.new()
	main_spire.color = Color(0.24, 0.18, 0.34, 1.0) if is_infested else Color(0.20, 0.22, 0.30, 1.0)
	main_spire.polygon = PackedVector2Array([
		Vector2(-26.0 * flip_x, 2.0),
		Vector2(-19.0 * flip_x, -26.0 * h_scale),
		Vector2(-9.0 * flip_x, -62.0 * h_scale),
		Vector2(2.0 * flip_x, -92.0 * h_scale),
		Vector2(12.0 * flip_x, -56.0 * h_scale),
		Vector2(22.0 * flip_x, -22.0 * h_scale),
		Vector2(27.0 * flip_x, 3.0)
	])
	p.add_child(main_spire)

	var facet: Polygon2D = Polygon2D.new()
	facet.color = Color(0.35, 0.28, 0.47, 0.92) if is_infested else Color(0.32, 0.36, 0.46, 0.90)
	facet.polygon = PackedVector2Array([
		Vector2(-6.0 * flip_x, 1.0),
		Vector2(-4.0 * flip_x, -46.0 * h_scale),
		Vector2(2.0 * flip_x, -92.0 * h_scale),
		Vector2(10.0 * flip_x, -48.0 * h_scale),
		Vector2(16.0 * flip_x, 2.0)
	])
	p.add_child(facet)

	var side_tooth: Polygon2D = Polygon2D.new()
	side_tooth.color = Color(0.18, 0.15, 0.26, 1.0) if is_infested else Color(0.16, 0.19, 0.26, 1.0)
	side_tooth.polygon = PackedVector2Array([
		Vector2(10.0 * flip_x, 4.0),
		Vector2(18.0 * flip_x, -44.0 * h_scale),
		Vector2(29.0 * flip_x, -16.0 * h_scale),
		Vector2(30.0 * flip_x, 4.0)
	])
	p.add_child(side_tooth)

	var rune: Polygon2D = Polygon2D.new()
	rune.color = Color(0.86, 0.24, 1.0, 0.92) if is_infested else Color(0.45, 0.50, 0.64, 0.45)
	rune.polygon = PackedVector2Array([
		Vector2(-2.0, -14.0 * h_scale),
		Vector2(3.0, -14.0 * h_scale),
		Vector2(1.0, -58.0 * h_scale),
		Vector2(-3.0, -48.0 * h_scale)
	])
	p.add_child(rune)

	var crack_poly: Polygon2D = null
	var glow_poly: Polygon2D = null
	if is_infested:
		glow_poly = Polygon2D.new()
		glow_poly.color = Color(0.76, 0.18, 0.98, 0.28)
		glow_poly.polygon = PackedVector2Array([
			Vector2(-36, 6), Vector2(0, 15), Vector2(36, 6),
			Vector2(38, -26), Vector2(0, -46), Vector2(-38, -26)
		])
		p.add_child(glow_poly)

		crack_poly = Polygon2D.new()
		crack_poly.color = Color(0.92, 0.36, 1.0, 0.95)
		crack_poly.polygon = PackedVector2Array([
			Vector2(-12, -14), Vector2(-4, -30), Vector2(-10, -44),
			Vector2(4, -64 * h_scale), Vector2(11, -46), Vector2(3, -30), Vector2(10, -14)
		])
		p.add_child(crack_poly)

	var col: CollisionShape2D = CollisionShape2D.new()
	var shape: CircleShape2D = CircleShape2D.new()
	shape.radius = 22.0
	col.shape = shape
	col.position = Vector2(0.0, -6.0)
	p.add_child(col)

	world_y_sort.add_child(p)
	return {
		"pos": pos,
		"node": p,
		"rune": rune,
		"crack": crack_poly,
		"glow": glow_poly,
		"activations": 0,
		"cooldown": 0.0,
		"inert": not is_infested
	}


## Obstáculos acuáticos del Piso 2 (Estado Líquido):
## - Charcos / lagunas de agua poco profunda (pisables, sin colisión)
## - Lagunas profundas / huecos abisales (no pisables, con colisión StaticBody2D por nivel de elevación)
func _spawn_floor2_water_features(coords: Vector2i, room: Dictionary, center_w: Vector2, elev: int) -> void:
	var rt: Dictionary = room_runtime[coords]
	var world_rects: Array = rt["world_rects"] as Array
	var pillar_positions_list: Array = rt["pillar_positions"] as Array
	var deep_pools_list: Array = rt["deep_pools"] as Array
	if world_rects.is_empty():
		return

	# 1. Lagunas profundas / huecos (NO pisables) con margen amplio para no bloquear puertas ni atrapar a Rym
	var deep_target: int = randi_range(1, 3)
	var deep_placed: int = 0
	var deep_attempts: int = 0
	while deep_placed < deep_target and deep_attempts < 42:
		deep_attempts += 1
		var r_pick: Rect2 = (world_rects[randi() % world_rects.size()] as Rect2).grow(-155.0)
		if r_pick.size.x <= 50.0 or r_pick.size.y <= 50.0:
			continue
		var cand: Vector2 = Vector2(
			randf_range(r_pick.position.x, r_pick.end.x),
			randf_range(r_pick.position.y, r_pick.end.y)
		)
		if cand.distance_to(center_w) < 110.0:
			continue
		if not _is_world_point_safe_for_spawn(room, cand, 165.0, false):
			continue
		var too_close: bool = false
		for d_info_var in deep_pools_list:
			var d_info: Dictionary = d_info_var as Dictionary
			if cand.distance_to(d_info["pos"] as Vector2) < 185.0:
				too_close = true
				break
		if too_close:
			continue
		var rx: float = randf_range(54.0, 78.0)
		var ry: float = randf_range(40.0, 58.0)
		_spawn_floor2_deep_pool(cand, rx, ry, elev)
		pillar_positions_list.append(cand)
		deep_pools_list.append({"pos": cand, "radius": maxf(rx, ry) + 22.0})
		deep_placed += 1

	# 2. Charcos / lagunas de agua poco profunda (PISABLES; garantizamos al menos 2 para permitir spawn de Charky en cualquier sala desde Sala 1)
	var shallow_pools_list: Array = rt["shallow_pools"] as Array
	var shallow_target: int = randi_range(2, 4)
	var shallow_positions: Array[Vector2] = []
	var shallow_attempts: int = 0
	while shallow_positions.size() < shallow_target and shallow_attempts < 64:
		shallow_attempts += 1
		var margin_in: float = -110.0 if shallow_attempts <= 40 else -82.0
		var r_pick: Rect2 = (world_rects[randi() % world_rects.size()] as Rect2).grow(margin_in)
		if r_pick.size.x <= 40.0 or r_pick.size.y <= 40.0:
			continue
		var cand: Vector2 = Vector2(
			randf_range(r_pick.position.x, r_pick.end.x),
			randf_range(r_pick.position.y, r_pick.end.y)
		)
		var overlaps_deep: bool = false
		for d_info_var in deep_pools_list:
			var d_info: Dictionary = d_info_var as Dictionary
			if cand.distance_to(d_info["pos"] as Vector2) < float(d_info["radius"]) + 42.0:
				overlaps_deep = true
				break
		if overlaps_deep:
			continue
		var overlaps_shallow: bool = false
		var min_sp: float = 126.0 if shallow_attempts <= 40 else 96.0
		for sp: Vector2 in shallow_positions:
			if cand.distance_to(sp) < min_sp:
				overlaps_shallow = true
				break
		if overlaps_shallow:
			continue
		var rx: float = randf_range(60.0, 102.0)
		var ry: float = randf_range(44.0, 74.0)
		_spawn_floor2_shallow_pool(cand, rx, ry, elev)
		shallow_positions.append(cand)
		shallow_pools_list.append({
			"pos": cand,
			"radius": maxf(rx, ry),
			"occupied_by": null
		})

	# 3. Mob de los charcos (Charky / PuddleLurker): disponible a partir de la Sala 2 (dist >= 2),
	# manteniendo el límite (~3 de cada 8 charcos y nunca en todos los charcos de la sala)
	var room_dist: int = int(room.get("distance", 0))
	var lurker_scene: PackedScene = _load_scene_if_exists(PUDDLE_LURKER_SCENE_PATH)
	if room_dist >= 2 and lurker_scene != null and not shallow_pools_list.is_empty():
		var max_mobs_here: int = maxi(0, shallow_pools_list.size() - 1) if shallow_pools_list.size() >= 2 else 1
		var spawned_here: int = 0
		var puddle_mobs_arr: Array = rt["puddle_mobs"] as Array
		for p_idx in range(shallow_pools_list.size()):
			if spawned_here >= max_mobs_here:
				break
			if not _draw_floor2_puddle_mob_slot():
				continue
			var lurker: CharacterBody2D = lurker_scene.instantiate() as CharacterBody2D
			if lurker == null:
				continue
			lurker.call("setup_lurker", shallow_pools_list, p_idx, elev)
			world_y_sort.add_child(lurker)
			GameState.roll_and_apply_rare_mob_variants(lurker)
			puddle_mobs_arr.append(lurker)
			spawned_here += 1


func _draw_floor2_puddle_mob_slot() -> bool:
	if floor2_puddle_mob_bag.is_empty():
		floor2_puddle_mob_bag = [true, true, true, false, false, false, false, false]
		floor2_puddle_mob_bag.shuffle()
	return bool(floor2_puddle_mob_bag.pop_back())


func _build_organic_pool_polygon(rx: float, ry: float, points_count: int = 12) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	var phase_a: float = randf() * TAU
	var phase_b: float = randf() * TAU
	for i in range(points_count):
		var ang: float = (TAU * float(i)) / float(points_count)
		var wobble: float = 1.0 + 0.14 * sin(ang * 2.0 + phase_a) + 0.09 * cos(ang * 3.0 + phase_b)
		pts.append(Vector2(cos(ang) * rx * wobble, sin(ang) * ry * wobble))
	return pts


func _spawn_floor2_shallow_pool(pos: Vector2, rx: float, ry: float, elev: int) -> void:
	var pool_z: int = 17 if elev == 1 else -9
	var container: Node2D = Node2D.new()
	container.position = pos
	container.z_index = pool_z

	var outer_pts: PackedVector2Array = _build_organic_pool_polygon(rx, ry, 14)
	var outer: Polygon2D = Polygon2D.new()
	outer.color = Color(0.16, 0.56, 0.78, 0.34)
	outer.polygon = outer_pts
	container.add_child(outer)

	var inner_pts: PackedVector2Array = PackedVector2Array()
	for pt: Vector2 in outer_pts:
		inner_pts.append(pt * 0.76)
	var inner: Polygon2D = Polygon2D.new()
	inner.color = Color(0.24, 0.74, 0.92, 0.32)
	inner.polygon = inner_pts
	container.add_child(inner)

	var sheen_pts: PackedVector2Array = PackedVector2Array()
	for pt: Vector2 in outer_pts:
		sheen_pts.append(pt * 0.36 + Vector2(-rx * 0.16, -ry * 0.14))
	var sheen: Polygon2D = Polygon2D.new()
	sheen.color = Color(0.72, 0.96, 1.0, 0.24)
	sheen.polygon = sheen_pts
	container.add_child(sheen)

	floor_layer.add_child(container)


func _spawn_floor2_deep_pool(pos: Vector2, rx: float, ry: float, elev: int) -> void:
	var pool_z: int = 17 if elev == 1 else -9
	var outer_pts: PackedVector2Array = _build_organic_pool_polygon(rx, ry, 14)

	var visual_root: Node2D = Node2D.new()
	visual_root.position = pos
	visual_root.z_index = pool_z

	# Borde húmedo exterior
	var rim_pts: PackedVector2Array = PackedVector2Array()
	for pt: Vector2 in outer_pts:
		rim_pts.append(pt * 1.12)
	var rim: Polygon2D = Polygon2D.new()
	rim.color = Color(0.18, 0.52, 0.70, 0.42)
	rim.polygon = rim_pts
	visual_root.add_child(rim)

	# Talud oscuro del hueco/laguna profunda
	var edge: Polygon2D = Polygon2D.new()
	edge.color = Color(0.06, 0.16, 0.28, 0.96)
	edge.polygon = outer_pts
	visual_root.add_child(edge)

	# Cuerpo profundo no pisable
	var deep_pts: PackedVector2Array = PackedVector2Array()
	for pt: Vector2 in outer_pts:
		deep_pts.append(pt * 0.80)
	var deep_core: Polygon2D = Polygon2D.new()
	deep_core.color = Color(0.02, 0.05, 0.13, 0.98)
	deep_core.polygon = deep_pts
	visual_root.add_child(deep_core)

	# Fosa central abisal
	var abyss_pts: PackedVector2Array = PackedVector2Array()
	for pt: Vector2 in outer_pts:
		abyss_pts.append(pt * 0.52 + Vector2(0.0, 4.0))
	var abyss: Polygon2D = Polygon2D.new()
	abyss.color = Color(0.01, 0.02, 0.06, 1.0)
	abyss.polygon = abyss_pts
	visual_root.add_child(abyss)

	floor_layer.add_child(visual_root)

	# Colisión sólida (no pisable) ajustada al interior profundo para evitar enganches en la orilla
	var col_body: StaticBody2D = StaticBody2D.new()
	col_body.position = pos
	_apply_elevation_to_node(col_body, elev)
	var col_poly: CollisionPolygon2D = CollisionPolygon2D.new()
	var col_pts: PackedVector2Array = PackedVector2Array()
	for pt: Vector2 in outer_pts:
		col_pts.append(pt * 0.86)
	col_poly.polygon = col_pts
	col_body.add_child(col_poly)
	world_y_sort.add_child(col_body)


func _spawn_25d_pillar(pos: Vector2, is_infested: bool = false, elev: int = 0) -> Dictionary:
	var p: StaticBody2D = StaticBody2D.new()
	p.position = pos
	_apply_elevation_to_node(p, elev)

	var shadow: Polygon2D = Polygon2D.new()
	shadow.color = Color(0, 0, 0, 0.38)
	shadow.polygon = PackedVector2Array([Vector2(-28, 4), Vector2(28, 4), Vector2(34, -14), Vector2(-22, -14)])
	p.add_child(shadow)

	var front: Polygon2D = Polygon2D.new()
	front.color = Color(0.24, 0.19, 0.34, 1.0) if is_infested else Color(0.20, 0.23, 0.33, 1.0)
	front.polygon = PackedVector2Array([Vector2(-24, 0), Vector2(24, 0), Vector2(24, -80), Vector2(-24, -80)])
	p.add_child(front)

	var rune: Polygon2D = Polygon2D.new()
	rune.color = Color(0.86, 0.24, 1.0, 0.92) if is_infested else Color(0.65, 0.28, 0.98, 0.78)
	rune.polygon = PackedVector2Array([Vector2(-3, -14), Vector2(3, -14), Vector2(3, -64), Vector2(-3, -64)])
	p.add_child(rune)

	var crack_poly: Polygon2D = null
	var glow_poly: Polygon2D = null
	if is_infested:
		glow_poly = Polygon2D.new()
		glow_poly.color = Color(0.76, 0.18, 0.98, 0.26)
		glow_poly.polygon = PackedVector2Array([
			Vector2(-34, 6), Vector2(0, 14), Vector2(34, 6),
			Vector2(38, -28), Vector2(0, -44), Vector2(-38, -28)
		])
		p.add_child(glow_poly)

		crack_poly = Polygon2D.new()
		crack_poly.color = Color(0.92, 0.36, 1.0, 0.95)
		crack_poly.polygon = PackedVector2Array([
			Vector2(-14, -18), Vector2(-4, -34), Vector2(-11, -48),
			Vector2(6, -68), Vector2(14, -50), Vector2(4, -34), Vector2(12, -16)
		])
		p.add_child(crack_poly)

	var top: Polygon2D = Polygon2D.new()
	top.color = Color(0.32, 0.36, 0.48, 1.0)
	top.polygon = PackedVector2Array([Vector2(-24, -80), Vector2(24, -80), Vector2(24, -104), Vector2(-24, -104)])
	p.add_child(top)

	var col: CollisionShape2D = CollisionShape2D.new()
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = Vector2(48.0, 24.0)
	col.shape = shape
	col.position = Vector2(0.0, -10.0)
	p.add_child(col)

	world_y_sort.add_child(p)
	return {
		"pos": pos,
		"node": p,
		"rune": rune,
		"crack": crack_poly,
		"glow": glow_poly,
		"activations": 0,
		"cooldown": 0.0,
		"inert": not is_infested
	}


func _spawn_boss_chamber_structures(coords: Vector2i, room: Dictionary, center_w: Vector2) -> void:
	if GameState.current_floor == 2:
		var river_node: Node2D = _spawn_floor2_boss_river(coords, center_w)
		_spawn_floor2_boss_irregular_rocks(coords, room, center_w, river_node)
	else:
		var pillar_offsets: Array[Vector2] = [
			Vector2(-480, -440), Vector2(480, -440),
			Vector2(-480, 440), Vector2(480, 440),
			Vector2(-520, 0), Vector2(520, 0)
		]
		for off: Vector2 in pillar_offsets:
			if GameState.current_floor == 1:
				_spawn_floor1_stalactite_formation(center_w + off, false, 0)
			else:
				_spawn_25d_pillar(center_w + off, false, 0)

	portal_node = Node2D.new()
	portal_node.position = center_w + Vector2(0.0, -240.0)
	portal_node.visible = false

	var p_frame: Polygon2D = Polygon2D.new()
	p_frame.color = Color("#FACC15")
	p_frame.polygon = PackedVector2Array([
		Vector2(0, -48), Vector2(46, -16), Vector2(30, 36), Vector2(-30, 36), Vector2(-46, -16)
	])
	portal_node.add_child(p_frame)

	var p_core: Polygon2D = Polygon2D.new()
	p_core.color = Color(0.2, 0.95, 1.0, 0.85)
	p_core.polygon = PackedVector2Array([
		Vector2(0, -32), Vector2(30, -10), Vector2(20, 26), Vector2(-20, 26), Vector2(-30, -10)
	])
	portal_node.add_child(p_core)
	world_y_sort.add_child(portal_node)


## Crea el río / riachuelo continuo del mapa del Jefe del Piso 2 en lugar de la antigua franja rojo oscuro.
func _spawn_floor2_boss_river(coords: Vector2i, center_w: Vector2) -> Node2D:
	var river_script: GDScript = _load_script_if_exists(TULPA_BOSS_RIVER_SCRIPT_PATH)
	if floor_layer == null or river_script == null:
		return null
	var river: Node2D = Node2D.new()
	river.name = "TulpaBossRiver"
	river.set_script(river_script)
	floor_layer.add_child(river)
	river.call("setup_boss_river", center_w, 720.0, 148.0, 68.0)
	if room_runtime.has(coords):
		var rt: Dictionary = room_runtime[coords]
		rt["boss_river"] = river
	return river


## Distribuye entre 6 y 7 piedras pequeñas e irregulares por la arena del Jefe del Piso 2,
## inspiradas en los polígonos irregulares decorativos existentes y respetando siempre una distancia media entre sí.
func _spawn_floor2_boss_irregular_rocks(coords: Vector2i, room: Dictionary, center_w: Vector2, river_node: Node2D) -> void:
	if world_y_sort == null:
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(room.get("layout_seed", 2048)) + 771
	var target_count: int = rng.randi_range(6, 7)
	var portal_pos: Vector2 = center_w + Vector2(0.0, -240.0)
	var placed_positions: Array[Vector2] = []
	var rt: Dictionary = room_runtime[coords] if room_runtime.has(coords) else {}
	var pillar_positions_list: Array = (rt["pillar_positions"] as Array) if rt.has("pillar_positions") else []

	# Distribución por sectores angulares con jitter radial/angular + distancia media estricta (>= 275 px)
	var base_angle: float = rng.randf_range(0.0, TAU)
	var sector_step: float = TAU / float(target_count)
	for idx in range(target_count):
		var placed_ok: bool = false
		for min_sep: float in [275.0, 240.0, 215.0]:
			for _attempt in range(28):
				var ang: float = base_angle + float(idx) * sector_step + rng.randf_range(-sector_step * 0.34, sector_step * 0.34)
				var rad: float = rng.randf_range(235.0, 565.0)
				var cand: Vector2 = center_w + Vector2(cos(ang), sin(ang)) * rad

				if cand.distance_to(center_w) < 185.0:
					continue
				if cand.distance_to(portal_pos) < 135.0:
					continue
				if not _is_world_point_safe_for_spawn(room, cand, 160.0, false):
					continue
				if river_node != null and river_node.has_method("is_point_near_river"):
					if bool(river_node.call("is_point_near_river", cand, 92.0)):
						continue

				var too_close: bool = false
				for prev_p: Vector2 in placed_positions:
					if cand.distance_to(prev_p) < min_sep:
						too_close = true
						break
				if too_close:
					continue

				_create_floor2_boss_irregular_rock_node(cand, rng)
				placed_positions.append(cand)
				pillar_positions_list.append(cand)
				placed_ok = true
				break
			if placed_ok:
				break


func _create_floor2_boss_irregular_rock_node(pos: Vector2, rng: RandomNumberGenerator) -> StaticBody2D:
	var rock: StaticBody2D = StaticBody2D.new()
	rock.name = "BossIrregularRock"
	rock.position = pos
	_apply_elevation_to_node(rock, 0)

	var rx: float = rng.randf_range(21.0, 28.0)
	var ry: float = rng.randf_range(15.0, 21.0)
	var rot_off: float = rng.randf_range(-0.35, 0.35)
	var vert_count: int = rng.randi_range(6, 7)

	var base_pts: PackedVector2Array = PackedVector2Array()
	var top_pts: PackedVector2Array = PackedVector2Array()
	var shadow_pts: PackedVector2Array = PackedVector2Array()
	for i in range(vert_count):
		var a: float = rot_off + (TAU * float(i) / float(vert_count)) + rng.randf_range(-0.18, 0.18)
		var r_jit: float = rng.randf_range(0.76, 1.14)
		var pt: Vector2 = Vector2(cos(a) * rx * r_jit, sin(a) * ry * r_jit)
		base_pts.append(pt)
		top_pts.append(pt * 0.72 + Vector2(-2.0, -5.5))
		shadow_pts.append(pt * 1.12 + Vector2(3.5, 5.0))

	# Sombra suave integrada al piso
	var shadow: Polygon2D = Polygon2D.new()
	shadow.color = Color(0.02, 0.05, 0.10, 0.42)
	shadow.polygon = shadow_pts
	rock.add_child(shadow)

	# Cuerpo principal irregular de piedra oscura/pizarra húmeda
	var body_poly: Polygon2D = Polygon2D.new()
	body_poly.color = Color(0.18, 0.24, 0.33, 1.0)
	body_poly.polygon = base_pts
	rock.add_child(body_poly)

	# Faceta superior irregular más clara (estilo piedras irregulares existentes con volumen 2.5D)
	var facet_poly: Polygon2D = Polygon2D.new()
	facet_poly.color = Color(0.29, 0.37, 0.49, 0.94)
	facet_poly.polygon = top_pts
	rock.add_child(facet_poly)

	# Borde sutil de brillo húmedo cian-pizarra
	var rim: Line2D = Line2D.new()
	var rim_pts: PackedVector2Array = base_pts.duplicate()
	rim_pts.append(base_pts[0])
	rim.points = rim_pts
	rim.width = 1.6
	rim.default_color = Color(0.46, 0.68, 0.84, 0.38)
	rock.add_child(rim)

	# Colisión compacta y redondeada para nunca trabar ni estorbar de forma injusta
	var col: CollisionShape2D = CollisionShape2D.new()
	var shape: CircleShape2D = CircleShape2D.new()
	shape.radius = clampf((rx + ry) * 0.38, 14.0, 18.0)
	col.shape = shape
	col.position = Vector2(0.0, -1.0)
	rock.add_child(col)

	world_y_sort.add_child(rock)
	return rock


## Verifica que un punto de aparición esté estrictamente dentro del rectángulo interior seguro de la sala (room_bounds.grow(-96.0)),
## a una distancia mínima >= 140 px de cualquier puerta o reja, y libre de pilares (StaticBody2D) u otros obstáculos.
func _is_world_point_safe_for_spawn(room: Dictionary, pt: Vector2, wall_margin: float = 125.0, check_pillars: bool = true) -> bool:
	var coords: Vector2i = room["coords"] as Vector2i
	if not room_runtime.has(coords):
		return false
	var rt: Dictionary = room_runtime[coords]
	var interior_margin: float = maxf(96.0, wall_margin)

	# 1. Debe estar dentro de alguno de los rectángulos interiores de la sala con margen >= 96.0 px respecto a muros
	var inside_rect: bool = false
	for r_var in (rt["world_rects"] as Array):
		var r: Rect2 = (r_var as Rect2).grow(-interior_margin)
		if r.has_point(pt):
			inside_rect = true
			break
	if not inside_rect:
		return false

	# 2. Debe estar a >= 140 px (> 120 px) de distancia de todas las puertas/rejas de la sala
	for door_pos_var in (rt["door_positions"] as Array):
		var d_pos: Vector2 = door_pos_var as Vector2
		if pt.distance_to(d_pos) < SAFE_SPAWN_DOOR_MARGIN_PX:
			return false

	# 3. Debe estar libre de pilares/estalactitas y lagunas profundas para evitar eyecciones físicas al instanciar
	if check_pillars:
		for p_pos_var in (rt["pillar_positions"] as Array):
			var p_pos: Vector2 = p_pos_var as Vector2
			if pt.distance_to(p_pos) < 72.0:
				return false
		for d_info_var in (rt.get("deep_pools", []) as Array):
			var d_info: Dictionary = d_info_var as Dictionary
			if pt.distance_to(d_info["pos"] as Vector2) < float(d_info.get("radius", 92.0)):
				return false

		if is_inside_tree() and get_world_2d() != null:
			var space_state: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
			var pt_query: PhysicsPointQueryParameters2D = PhysicsPointQueryParameters2D.new()
			pt_query.position = pt
			pt_query.collide_with_bodies = true
			pt_query.collide_with_areas = false
			var hits: Array[Dictionary] = space_state.intersect_point(pt_query, 4)
			for hit_dict: Dictionary in hits:
				var col_obj: Object = hit_dict.get("collider")
				if col_obj is StaticBody2D:
					return false

	return true


func _is_point_free_of_existing_enemies(rt: Dictionary, pt: Vector2, min_dist: float = 48.0) -> bool:
	for e_var in (rt["enemies"] as Array):
		var e = e_var
		if is_instance_valid(e) and e is Node2D:
			if (e as Node2D).position.distance_to(pt) < min_dist:
				return false
	return true


func _find_safe_interior_spawn_point(room: Dictionary, center_w: Vector2, preferred_offset: Vector2) -> Vector2:
	var coords: Vector2i = room["coords"] as Vector2i
	var rt: Dictionary = room_runtime.get(coords, {}) as Dictionary
	var candidate: Vector2 = center_w + preferred_offset
	if _is_world_point_safe_for_spawn(room, candidate, 125.0, true) and _is_point_free_of_existing_enemies(rt, candidate, 48.0):
		return candidate

	var radii: Array[float] = [140.0, 180.0, 220.0, 260.0, 300.0, 96.0]
	for rad: float in radii:
		for step in range(16):
			var ang: float = (TAU / 16.0) * float(step)
			var test_pt: Vector2 = center_w + Vector2.from_angle(ang) * rad
			if _is_world_point_safe_for_spawn(room, test_pt, 105.0, true) and _is_point_free_of_existing_enemies(rt, test_pt, 44.0):
				return test_pt

	# Segundo pase sin restricción entre enemigos pero garantizando ausencia total de pilares y dentro de room_bounds.grow(-96.0)
	for rad: float in radii:
		for step in range(16):
			var ang: float = (TAU / 16.0) * float(step)
			var test_pt: Vector2 = center_w + Vector2.from_angle(ang) * rad
			if _is_world_point_safe_for_spawn(room, test_pt, 96.0, true):
				return test_pt

	return center_w + Vector2(0.0, 110.0)


## Comprueba si una posición en coordenadas de mundo sigue dentro de los límites físicos de la sala (room_bounds.grow(tolerance))
func _is_point_within_room_bounds(rt: Dictionary, pt: Vector2, tolerance: float = 64.0) -> bool:
	for r_var in (rt["world_rects"] as Array):
		var r: Rect2 = (r_var as Rect2).grow(tolerance)
		if r.has_point(pt):
			return true
	return false


## Daño de Ácaros de Escoria por tramo de sala (tope 3.0 HP):
## - Salas 1 a 3: 1.0 HP fijo
## - Salas 4 a 8: aleatorio randi_range(1, 2) HP
## - Sala 9+:     aleatorio randi_range(1, 3) HP
## Devuelve el rango (min, max); el Ácaro tira el dado en cada golpe.
func _get_acaro_damage_range_for_distance(dist: int) -> Vector2i:
	if dist <= 3:
		return Vector2i(1, 1)
	elif dist <= 8:
		return Vector2i(1, 2)
	else:
		return Vector2i(1, 3)


func _get_acaro_damage_for_distance(dist: int) -> float:
	return float(_get_acaro_damage_range_for_distance(dist).x)


func _apply_acaro_damage_range(acaro: AcaroEscoria, dist: int) -> void:
	var rng: Vector2i = _get_acaro_damage_range_for_distance(dist)
	acaro.damage_min = rng.x
	acaro.damage_max = rng.y
	acaro.base_assigned_damage = float(rng.x)
	acaro.attack_damage = float(rng.x)


## Escalado de Daño de Golems Sólidos por Distancia:
## - Base: Dist 0-1 = 4.0 HP, Dist 2-3 = 6.0 HP, Dist 4+ = 8.0 HP
## - Balance Piso 1: Daño duplicado (2.0x -> 8.0 / 12.0 / 16.0 HP)
func _get_golem_damage_for_distance(dist: int) -> float:
	var base_dmg: float = 8.0
	if dist <= 1:
		base_dmg = 4.0
	elif dist <= 3:
		base_dmg = 6.0
	else:
		base_dmg = 8.0

	if GameState.current_floor == 1:
		return base_dmg * 2.0
	return base_dmg


## Escalado de vida de mobs por sala:
## - Sala 0 y Sala 1 (dist <= 1): 1.0x (estado base limpio, sin atributos extra de sala).
## - Sala 2 en adelante (dist >= 2): +10% acumulado desde Sala 2 (Sala 2 = 1.10x, Sala 3 = 1.20x, etc.).
## - Tope máximo: +100% (x2.0 de la vida base) a partir de la Sala 11.
const ROOM_HP_SCALE_STEP: float = 0.10
const ROOM_HP_SCALE_MAX: float = 2.0
const GIGA_SLIME_MIN_ROOM: int = 6
const IRON_SKELETON_MIN_ROOM: int = 5
const IRON_SKELETON_MAX_PER_ROOM: int = 2
const FLOOR3_AIR_MOBS_MIN_ROOM: int = 3


func _get_room_mob_hp_multiplier(dist: int) -> float:
	return minf(ROOM_HP_SCALE_MAX, 1.0 + (ROOM_HP_SCALE_STEP * float(maxi(0, dist - 1))))


func _spawn_normal_chamber_enemies_now(coords: Vector2i, room: Dictionary, center_w: Vector2) -> void:
	var dist: int = int(room.get("distance", 1))
	var hp_mult: float = _get_room_mob_hp_multiplier(dist)

	# Piso 2 (Estado Líquido):
	# - Sala 1+: 2 slimes base (Drenaje de Maná y Viscoso)
	# - Sala 2+: se habilitan Slime de Veneno y Charky (PuddleLurker)
	# - Sala 4+: se habilita Lancero Acústico (BlueLiquidMob)
	# - Sala 5+: se habilita Sloog (Especial)
	if GameState.current_floor == 2:
		var slime_count: int = 3 if dist <= 2 else (4 if dist <= 4 else 5)
		_spawn_floor2_slimes_in_room(coords, room, center_w, slime_count, hp_mult)
		if dist >= 4:
			var blue_count: int = 1 if dist == 4 else 2
			_spawn_floor2_blue_liquid_mobs(coords, room, center_w, blue_count, hp_mult)
			_instantiate_enemies_in_room(coords, room, center_w, 2, 0, hp_mult)
		if dist >= 5:
			_spawn_floor2_sloogs_in_room(coords, room, center_w, 1, hp_mult)
			# Esqueletos de Hierro removidos del Piso 2 (solo aparecen en Piso 1 desde la Sala 5)
		return

	var num_acaros: int = 3
	var num_golems: int = 0

	if dist <= 1:
		num_acaros = 4
		num_golems = 0
	elif dist == 2:
		num_acaros = 5
		num_golems = 1
	elif dist == 3:
		num_acaros = 5
		num_golems = 1
	elif dist == 4:
		num_acaros = 4
		num_golems = 2
	else:
		num_acaros = 4
		num_golems = 2

	_instantiate_enemies_in_room(coords, room, center_w, num_acaros, num_golems, hp_mult)

	# Piso 3 (Aire / Viento): Avispa de Aire y Burbuja Presurizada desde la Sala 3
	if GameState.current_floor == 3 and dist >= FLOOR3_AIR_MOBS_MIN_ROOM:
		_spawn_floor3_air_mobs(coords, room, center_w, dist, hp_mult)

	# Mob Raro del Piso 1: Nyx (50 HP, aura verde tipo linterna, flechas de esmeralda)
	if GameState.current_floor == 1 and dist >= 2:
		var nyx_chance: float = 0.45 if dist <= 3 else 0.60
		if randf() < nyx_chance:
			_spawn_floor1_nyx_in_room(coords, room, center_w, 1, hp_mult)

	# Esqueleto de Hierro: SOLO en Piso 1 a partir de la Sala 5 (máximo 2 por sala)
	if GameState.current_floor == 1 and dist >= IRON_SKELETON_MIN_ROOM and randf() < 0.80:
		_spawn_iron_skeletons_in_room(coords, room, center_w, randi_range(1, IRON_SKELETON_MAX_PER_ROOM))


## Instancia las 3 variantes de Slime del Piso 2 garantizando variedad (al menos 1 de cada tipo si count >= 3)
## y conectando sus mini-slimes al registro de enemigos activos de la sala.
func _spawn_floor2_slimes_in_room(coords: Vector2i, room: Dictionary, center_w: Vector2, count: int, hp_mult: float) -> void:
	var slime_scene: PackedScene = _load_scene_if_exists(SLIME_LIQUIDO_SCENE_PATH)
	if slime_scene == null or not room_runtime.has(coords):
		return
	var rt: Dictionary = room_runtime[coords]
	var enemies_arr: Array = rt["enemies"] as Array
	var elev: int = clampi(int(room.get("elevation_level", 0)), 0, 1)
	var slime_offsets: Array[Vector2] = [
		Vector2(-230.0, -170.0), Vector2(230.0, -170.0),
		Vector2(0.0, 210.0), Vector2(-260.0, 170.0), Vector2(260.0, 170.0)
	]

	var dist: int = int(room.get("distance", 1))
	# Sala 1: solo los 2 slimes base (0 = Drenaje de Maná, 2 = Viscoso)
	# Sala 2+: se desbloquea el Slime de Veneno (1 = Ácido/Veneno)
	var variants_order: Array[int] = []
	if dist < 2:
		variants_order = [0, 2]
	else:
		variants_order = [0, 1, 2]
	variants_order.shuffle()

	for i in range(count):
		var var_id: int = variants_order[i % variants_order.size()]
		var pref_off: Vector2 = slime_offsets[i % slime_offsets.size()]
		var spawn_pt: Vector2 = _find_safe_interior_spawn_point(room, center_w, pref_off)
		if player and spawn_pt.distance_to(player.global_position) < 130.0:
			spawn_pt = _find_safe_interior_spawn_point(room, center_w, -pref_off)

		# Giga Slime: cámaras inferiores desde la Sala 6 (1 por sala, sustituye al último slime mediano)
		var is_giga_spawn: bool = (dist >= GIGA_SLIME_MIN_ROOM and i == count - 1 and count >= 2)
		var slime: CharacterBody2D = slime_scene.instantiate() as CharacterBody2D
		if slime == null:
			continue
		slime.position = spawn_pt
		if is_giga_spawn:
			slime.call("configure_giga_slime", var_id, elev, hp_mult)
			if slime.has_signal("medium_slimes_spawned"):
				slime.connect("medium_slimes_spawned", func(meds: Array) -> void:
					_on_medium_slimes_spawned(meds, coords)
				)
		else:
			slime.call("configure_slime", var_id, false, elev)
			var scaled_hp: float = round(float(slime.get("max_health")) * hp_mult)
			slime.set("max_health", scaled_hp)
			slime.set("current_health", scaled_hp)
		_apply_elevation_to_node(slime, elev)
		if slime.has_signal("mini_slimes_spawned"):
			slime.connect("mini_slimes_spawned", func(minis: Array) -> void:
				_on_slime_mini_slimes_spawned(minis, coords)
			)
		if slime.has_signal("slime_fused"):
			slime.connect("slime_fused", _on_slime_fused.bind(coords))
		if slime.has_signal("big_slimes_fused"):
			slime.connect("big_slimes_fused", _on_big_slimes_fused.bind(coords))
		if slime.has_signal("rey_slime_ritual_triggered") and not slime.is_connected("rey_slime_ritual_triggered", _on_rey_slime_ritual_triggered.bind(coords)):
			slime.connect("rey_slime_ritual_triggered", _on_rey_slime_ritual_triggered.bind(coords))
		world_y_sort.add_child(slime)
		GameState.roll_and_apply_rare_mob_variants(slime)
		enemies_arr.append(slime)


## Registra en la sala los 2 slimes medianos soltados por un Giga Slime (y conecta sus propias señales de minis/fusión).
func _on_medium_slimes_spawned(mediums: Array, coords: Vector2i) -> void:
	for med in mediums:
		if is_instance_valid(med) and med is Node2D and (med as Node).has_signal("slime_fused"):
			_on_slime_fused(med as Node2D, coords)


## Piso 3: Avispa de Aire (80 HP) y Burbuja Presurizada (variante 4..7) desde la Sala 3.
func _spawn_floor3_air_mobs(coords: Vector2i, room: Dictionary, center_w: Vector2, dist: int, hp_mult: float) -> void:
	if not room_runtime.has(coords):
		return
	var rt: Dictionary = room_runtime[coords]
	var enemies_arr: Array = rt["enemies"] as Array
	var elev: int = clampi(int(room.get("elevation_level", 0)), 0, 1)
	var wasp_count: int = 1 if dist <= 4 else 2
	var bubble_count: int = 1 if dist <= 4 else 2
	var air_offsets: Array[Vector2] = [Vector2(-220.0, -180.0), Vector2(220.0, 170.0), Vector2(0.0, -230.0), Vector2(-250.0, 160.0)]
	var wasp_scene: PackedScene = _load_scene_if_exists(AVISPA_AIRE_SCENE_PATH)
	var bubble_scene: PackedScene = _load_scene_if_exists(BURBUJA_PRESURIZADA_SCENE_PATH)

	for i in range(wasp_count):
		if wasp_scene == null:
			break
		var wasp: CharacterBody2D = wasp_scene.instantiate() as CharacterBody2D
		if wasp == null:
			continue
		var w_off: Vector2 = air_offsets[i % air_offsets.size()]
		var w_pt: Vector2 = _find_safe_interior_spawn_point(room, center_w, w_off)
		if player and w_pt.distance_to(player.global_position) < 170.0:
			w_pt = _find_safe_interior_spawn_point(room, center_w, -w_off)
		wasp.position = w_pt
		wasp.call("configure_wasp", elev, hp_mult)
		_apply_elevation_to_node(wasp, elev)
		world_y_sort.add_child(wasp)
		GameState.roll_and_apply_rare_mob_variants(wasp)
		enemies_arr.append(wasp)

	for j in range(bubble_count):
		if bubble_scene == null:
			break
		var bub: CharacterBody2D = bubble_scene.instantiate() as CharacterBody2D
		if bub == null:
			continue
		var b_off: Vector2 = air_offsets[(j + 2) % air_offsets.size()]
		var b_pt: Vector2 = _find_safe_interior_spawn_point(room, center_w, b_off)
		if player and b_pt.distance_to(player.global_position) < 170.0:
			b_pt = _find_safe_interior_spawn_point(room, center_w, -b_off)
		bub.position = b_pt
		bub.call("configure_bubble", elev, -1)
		_apply_elevation_to_node(bub, elev)
		world_y_sort.add_child(bub)
		enemies_arr.append(bub)


func _on_slime_mini_slimes_spawned(minis: Array, coords: Vector2i) -> void:
	if not room_runtime.has(coords):
		return
	var rt: Dictionary = room_runtime[coords]
	var enemies_arr: Array = rt["enemies"] as Array
	for m in minis:
		if is_instance_valid(m) and not (m in enemies_arr):
			enemies_arr.append(m)
			if m is Node:
				var m_node: Node = m as Node
				if m_node.has_signal("slime_fused") and not m_node.is_connected("slime_fused", _on_slime_fused.bind(coords)):
					m_node.connect("slime_fused", _on_slime_fused.bind(coords))
				if m_node.has_signal("minis_quad_fused") and not m_node.is_connected("minis_quad_fused", _on_minis_quad_fused.bind(coords)):
					m_node.connect("minis_quad_fused", _on_minis_quad_fused.bind(coords))


func _on_slime_fused(new_big: Node2D, coords: Vector2i) -> void:
	if not room_runtime.has(coords) or not is_instance_valid(new_big):
		return
	var rt: Dictionary = room_runtime[coords]
	var enemies_arr: Array = rt["enemies"] as Array
	if new_big in enemies_arr:
		return
	enemies_arr.append(new_big)
	if new_big.has_signal("mini_slimes_spawned"):
		new_big.connect("mini_slimes_spawned", func(minis: Array) -> void:
			_on_slime_mini_slimes_spawned(minis, coords)
		)
	if new_big.has_signal("slime_fused") and not new_big.is_connected("slime_fused", _on_slime_fused.bind(coords)):
		new_big.connect("slime_fused", _on_slime_fused.bind(coords))
	if new_big.has_signal("big_slimes_fused") and not new_big.is_connected("big_slimes_fused", _on_big_slimes_fused.bind(coords)):
		new_big.connect("big_slimes_fused", _on_big_slimes_fused.bind(coords))
	if new_big.has_signal("rey_slime_ritual_triggered") and not new_big.is_connected("rey_slime_ritual_triggered", _on_rey_slime_ritual_triggered.bind(coords)):
		new_big.connect("rey_slime_ritual_triggered", _on_rey_slime_ritual_triggered.bind(coords))


func _on_big_slimes_fused(new_big: Node2D, involved_types: Array, coords: Vector2i) -> void:
	if not room_runtime.has(coords) or not is_instance_valid(new_big):
		return
	var rt: Dictionary = room_runtime[coords]
	var fusions_arr: Array = rt["slime_fusions"] as Array
	fusions_arr.append({
		"slime_id": new_big.get_instance_id(),
		"involved_types": involved_types.duplicate(),
		"timestamp_ms": Time.get_ticks_msec()
	})
	GameState.register_room_slime_fusion(coords, involved_types)


func _on_minis_quad_fused(new_mediums: Array, coords: Vector2i) -> void:
	if not room_runtime.has(coords):
		return
	for med in new_mediums:
		if is_instance_valid(med) and med is Node2D and (med as Node).has_signal("slime_fused"):
			_on_slime_fused(med as Node2D, coords)


func _spawn_floor2_sloogs_in_room(coords: Vector2i, room: Dictionary, center_w: Vector2, count: int, hp_mult: float) -> void:
	var sloog_scene: PackedScene = _load_scene_if_exists(SLOOG_SCENE_PATH)
	if sloog_scene == null or not room_runtime.has(coords):
		return
	var rt: Dictionary = room_runtime[coords]
	var enemies_arr: Array = rt["enemies"] as Array
	var elev: int = clampi(int(room.get("elevation_level", 0)), 0, 1)
	var sloog_offsets: Array[Vector2] = [Vector2(0.0, -180.0), Vector2(-210.0, 140.0), Vector2(210.0, 140.0)]
	for i in range(count):
		var sloog_mob: CharacterBody2D = sloog_scene.instantiate() as CharacterBody2D
		if sloog_mob == null:
			continue
		var pref_off: Vector2 = sloog_offsets[i % sloog_offsets.size()]
		var spawn_pt: Vector2 = _find_safe_interior_spawn_point(room, center_w, pref_off)
		if player and spawn_pt.distance_to(player.global_position) < 150.0:
			spawn_pt = _find_safe_interior_spawn_point(room, center_w, -pref_off)
		sloog_mob.position = spawn_pt
		sloog_mob.call("configure_sloog", elev, hp_mult)
		_apply_elevation_to_node(sloog_mob, elev)
		world_y_sort.add_child(sloog_mob)
		GameState.roll_and_apply_rare_mob_variants(sloog_mob)
		enemies_arr.append(sloog_mob)


func _spawn_floor1_nyx_in_room(coords: Vector2i, room: Dictionary, center_w: Vector2, count: int, hp_mult: float) -> void:
	var nyx_scene: PackedScene = _load_scene_if_exists(NYX_SCENE_PATH)
	if nyx_scene == null or not room_runtime.has(coords):
		return
	var rt: Dictionary = room_runtime[coords]
	var enemies_arr: Array = rt["enemies"] as Array
	var elev: int = clampi(int(room.get("elevation_level", 0)), 0, 1)
	var nyx_offsets: Array[Vector2] = [Vector2(210.0, -170.0), Vector2(-210.0, 170.0), Vector2(0.0, -210.0)]
	for i in range(count):
		var nyx_mob: CharacterBody2D = nyx_scene.instantiate() as CharacterBody2D
		if nyx_mob == null:
			continue
		var pref_off: Vector2 = nyx_offsets[i % nyx_offsets.size()]
		var spawn_pt: Vector2 = _find_safe_interior_spawn_point(room, center_w, pref_off)
		if player and spawn_pt.distance_to(player.global_position) < 170.0:
			spawn_pt = _find_safe_interior_spawn_point(room, center_w, -pref_off)
		nyx_mob.position = spawn_pt
		nyx_mob.call("configure_nyx", elev, hp_mult)
		_apply_elevation_to_node(nyx_mob, elev)
		world_y_sort.add_child(nyx_mob)
		GameState.roll_and_apply_rare_mob_variants(nyx_mob)
		enemies_arr.append(nyx_mob)


func _spawn_floor2_blue_liquid_mobs(coords: Vector2i, room: Dictionary, center_w: Vector2, count: int, hp_mult: float) -> void:
	var blue_scene: PackedScene = _load_scene_if_exists(BLUE_LIQUID_MOB_SCENE_PATH)
	if blue_scene == null or not room_runtime.has(coords):
		return
	var rt: Dictionary = room_runtime[coords]
	var enemies_arr: Array = rt["enemies"] as Array
	var elev: int = clampi(int(room.get("elevation_level", 0)), 0, 1)
	var blue_offsets: Array[Vector2] = [Vector2(0.0, -210.0), Vector2(-240.0, 150.0), Vector2(240.0, 150.0)]
	for i in range(count):
		var mob: CharacterBody2D = blue_scene.instantiate() as CharacterBody2D
		if mob == null:
			continue
		var pref_off: Vector2 = blue_offsets[i % blue_offsets.size()]
		var spawn_pt: Vector2 = _find_safe_interior_spawn_point(room, center_w, pref_off)
		if player and spawn_pt.distance_to(player.global_position) < 140.0:
			spawn_pt = _find_safe_interior_spawn_point(room, center_w, -pref_off)
		mob.position = spawn_pt
		mob.call("configure_mob", elev, hp_mult)
		_apply_elevation_to_node(mob, elev)
		world_y_sort.add_child(mob)
		GameState.roll_and_apply_rare_mob_variants(mob)
		enemies_arr.append(mob)


func _spawn_iron_skeletons_in_room(coords: Vector2i, room: Dictionary, center_w: Vector2, count: int) -> void:
	var esqueleto_scene: PackedScene = _load_scene_if_exists(ESQUELETO_SCENE_PATH)
	if esqueleto_scene == null or not room_runtime.has(coords):
		return
	# Regla de reubicación: solo Piso 1 desde la Sala 5, con máximo de 2 Esqueletos de Hierro vivos por sala
	if GameState.current_floor != 1 or int(room.get("distance", 1)) < IRON_SKELETON_MIN_ROOM:
		return
	var rt: Dictionary = room_runtime[coords]
	var enemies_arr: Array = rt["enemies"] as Array
	var existing_skeletons: int = 0
	for e in enemies_arr:
		if is_instance_valid(e) and e is Node and (e as Node).is_in_group("iron_skeletons"):
			existing_skeletons += 1
	count = mini(count, IRON_SKELETON_MAX_PER_ROOM - existing_skeletons)
	if count <= 0:
		return
	var elev: int = clampi(int(room.get("elevation_level", 0)), 0, 1)
	var skel_offsets: Array[Vector2] = [Vector2(-190.0, -160.0), Vector2(190.0, 160.0)]

	for i in range(count):
		var skel: CharacterBody2D = esqueleto_scene.instantiate() as CharacterBody2D
		if skel:
			var pref_off: Vector2 = skel_offsets[i % skel_offsets.size()]
			var spawn_pt: Vector2 = _find_safe_interior_spawn_point(room, center_w, pref_off)
			if player and spawn_pt.distance_to(player.global_position) < 130.0:
				spawn_pt = _find_safe_interior_spawn_point(room, center_w, -pref_off)
			skel.position = spawn_pt
			_apply_elevation_to_node(skel, elev)
			world_y_sort.add_child(skel)
			GameState.roll_and_apply_rare_mob_variants(skel)
			enemies_arr.append(skel)


## Instancia enemigos aplicando:
## - Multiplicador x1.75 (redondeado hacia arriba con ceili) para la cantidad base de Ácaros de Escoria
## - Aparición en Manada (clusters compactos de 4 a 6 ácaros separados 28-40 px entre sí alrededor de un mismo punto de spawn)
## - Escalado de daño por distancia de la Fase 8
func _instantiate_enemies_in_room(
	coords: Vector2i,
	room: Dictionary,
	center_w: Vector2,
	base_acaros: int,
	num_golems: int,
	hp_mult: float
) -> void:
	var rt: Dictionary = room_runtime[coords]
	var enemies_arr: Array = rt["enemies"] as Array
	var elev: int = clampi(int(room.get("elevation_level", 0)), 0, 1)
	var dist: int = int(room.get("distance", 1))
	var golem_dmg: float = _get_golem_damage_for_distance(dist)
	var acaro_scene: PackedScene = _load_scene_if_exists(ACARO_SCENE_PATH)
	var golem_scene: PackedScene = _load_scene_if_exists(GOLEM_SCENE_PATH)

	var total_acaros: int = (ceili(float(base_acaros) * 1.75) + randi_range(1, 2)) if (base_acaros > 0 and acaro_scene != null) else 0
	var pack_size: int = 5 # Clusters de 4 a 6 ácaros por manada

	var pack_anchor_offsets: Array[Vector2] = [
		Vector2(-240, -190), Vector2(240, -190),
		Vector2(-240, 190), Vector2(240, 190),
		Vector2(0, -230), Vector2(0, 230),
		Vector2(-290, 0), Vector2(290, 0)
	]

	var spawned_count: int = 0
	var pack_idx: int = 0
	while spawned_count < total_acaros:
		var current_pack_count: int = mini(pack_size, total_acaros - spawned_count)
		var anchor_off: Vector2 = pack_anchor_offsets[pack_idx % pack_anchor_offsets.size()]
		var pack_center: Vector2 = _find_safe_interior_spawn_point(room, center_w, anchor_off)
		if player and pack_center.distance_to(player.global_position) < 130.0:
			pack_center = _find_safe_interior_spawn_point(room, center_w, -anchor_off)

		for m in range(current_pack_count):
			var acaro: AcaroEscoria = acaro_scene.instantiate() as AcaroEscoria
			if acaro:
				var angle: float = (TAU / float(maxi(1, current_pack_count))) * float(m) + randf_range(-0.2, 0.2)
				var member_offset: Vector2 = Vector2.from_angle(angle) * randf_range(18.0, 26.0)
				var member_pt: Vector2 = pack_center + member_offset
				if not _is_world_point_safe_for_spawn(room, member_pt, 100.0):
					member_pt = pack_center
				acaro.position = member_pt
				acaro.max_health = round(acaro.max_health * hp_mult)
				acaro.current_health = acaro.max_health
				_apply_acaro_damage_range(acaro, dist)
				_apply_elevation_to_node(acaro, elev)
				world_y_sort.add_child(acaro)
				GameState.roll_and_apply_rare_mob_variants(acaro)
				enemies_arr.append(acaro)

		spawned_count += current_pack_count
		pack_idx += 1

	if golem_scene != null:
		for j in range(num_golems):
			var golem: CharacterBody2D = golem_scene.instantiate() as CharacterBody2D
			if golem:
				var g_off: Vector2 = pack_anchor_offsets[(j + 4) % pack_anchor_offsets.size()] * 0.85
				var g_pt: Vector2 = _find_safe_interior_spawn_point(room, center_w, g_off)
				if player and g_pt.distance_to(player.global_position) < 120.0:
					g_pt = _find_safe_interior_spawn_point(room, center_w, -g_off)
				golem.position = g_pt
				var scaled_g_hp: float = round(float(golem.get("max_health")) * hp_mult)
				golem.set("max_health", scaled_g_hp)
				golem.set("current_health", scaled_g_hp)
				golem.set("attack_damage", golem_dmg)
				golem.set("drops_room_key", false)
				_apply_elevation_to_node(golem, elev)
				world_y_sort.add_child(golem)
				GameState.roll_and_apply_rare_mob_variants(golem)
				enemies_arr.append(golem)


func _physics_process(delta: float) -> void:
	if player == null or player.is_dead:
		return

	GameState.player_world_pos = player.global_position
	var in_rey_pit: bool = rey_slime_pit_helper != null and is_instance_valid(rey_slime_pit_helper) and bool(rey_slime_pit_helper.call("is_busy_or_inside_arena"))
	if not in_rey_pit:
		_update_spatial_discovery_and_triggers()
		_update_room_fog_overlays(delta)
		_process_active_room_logic(delta)
		_process_b2_corner_transfer()
		_check_boss_portal_crossing()


func _apply_elevation_to_node(node: Node2D, elev: int) -> void:
	var layer_bit: int = 1 if elev == 0 else 2
	node.z_index = 2 if elev == 0 else 22
	if node is CollisionObject2D:
		(node as CollisionObject2D).collision_layer = layer_bit
		(node as CollisionObject2D).collision_mask = layer_bit


func _update_spatial_discovery_and_triggers() -> void:
	var p_pos: Vector2 = player.global_position

	# 0. Sincronización continua de elevación en rampas (evita quedar bajo pisos/muros al correr, usar dash o subir hacia arriba)
	for ramp_info: Dictionary in elevation_ramps:
		var r_rect: Rect2 = ramp_info["rect"] as Rect2
		if not r_rect.has_point(p_pos):
			continue
		var is_horiz: bool = bool(ramp_info["is_horizontal"])
		var mid_px: float = float(ramp_info["mid_px"])
		var elev_a: int = int(ramp_info["elev_a"])
		var elev_b: int = int(ramp_info["elev_b"])
		var axis_pos: float = p_pos.x if is_horiz else p_pos.y
		var desired_elev: int = player.current_elevation
		if not is_horiz and elev_a == 1:
			if axis_pos <= mid_px + 28.0:
				desired_elev = 1
			elif axis_pos >= mid_px + 52.0:
				desired_elev = 0
		else:
			if axis_pos <= mid_px - 12.0:
				desired_elev = elev_a
			elif axis_pos >= mid_px + 12.0:
				desired_elev = elev_b
		if desired_elev != player.current_elevation:
			player.set_elevation_level(desired_elev)
		break

	var p_elev: int = player.current_elevation

	# 1. Comprobar si Rym está pisando algún pasillo físico para revelarlo en el minimapa
	for c_info: Dictionary in corridor_rects_world:
		var r: Rect2 = c_info["rect"] as Rect2
		if r.has_point(p_pos):
			GameState.mark_corridor_discovered(c_info["a"] as Vector2i, c_info["b"] as Vector2i)

	# 2. Detectar si Rym está físicamente dentro de alguna sala en SU MISMO nivel de elevación
	var detected_inside: Vector2i = Vector2i(-999, -999)
	for coords: Vector2i in room_runtime.keys():
		var room_elev: int = clampi(int((GameState.dungeon_map[coords] as Dictionary).get("elevation_level", 0)), 0, 1)
		if room_elev != p_elev:
			continue
		var rt: Dictionary = room_runtime[coords]
		var inside_outer: bool = false
		var inside_trigger_48: bool = false

		var outer_margin: float = 10.0 if coords == current_inside_room else 0.0
		for wr_var in (rt["world_rects"] as Array):
			var wr: Rect2 = wr_var as Rect2
			if wr.grow(outer_margin).has_point(p_pos):
				inside_outer = true
			if wr.grow(-TRIGGER_INSET_PX).has_point(p_pos):
				inside_trigger_48 = true

		if inside_outer:
			detected_inside = coords
			if GameState.current_room_coords != coords:
				GameState.current_room_coords = coords
				GameState.save_player_state(player)
			var newly_discovered: bool = GameState.mark_room_discovered(coords)
			if newly_discovered:
				# Fase 8 (Sección 1): Reducción del 30% en curaciones normales fuera de las Salas Chill
				var heal_b: float = (player.max_health * 0.05) * 0.70
				if player.current_health < player.max_health:
					player.heal_from_orb(heal_b)
			_update_hud_banner_for_room(coords)

		if inside_trigger_48 and not is_in_lockdown:
			_on_player_entered_room_trigger(coords)

	current_inside_room = detected_inside


## Regla de Niebla Visual (Fase 7):
## - Cuando Rym está dentro de una sala o cruzando su umbral/puerta, el velo negro (#090812) de esa sala se desvanece (0.0)
##   para que Rym nunca quede recortado ni oculto al subir o entrar desde un pasillo.
## - Cuando Rym camina en mitad de un pasillo lejos de los umbrales, las salas mantienen su velo negro opaco (1.0).
func _update_room_fog_overlays(delta: float) -> void:
	var fade_speed: float = 12.0 * delta
	var p_pos: Vector2 = player.global_position if player != null else Vector2.ZERO
	var p_elev: int = player.current_elevation if player != null else 0
	for coords: Vector2i in room_runtime.keys():
		var rt: Dictionary = room_runtime[coords]
		var fog_node = rt.get("fog_overlay")
		if not is_instance_valid(fog_node):
			continue
		var reveal_room: bool = (coords == current_inside_room)
		if not reveal_room and player != null and GameState.dungeon_map.has(coords):
			var room_elev: int = clampi(int((GameState.dungeon_map[coords] as Dictionary).get("elevation_level", 0)), 0, 1)
			if room_elev == p_elev:
				for d_pos_var in (rt.get("door_positions", []) as Array):
					var d_pos: Vector2 = d_pos_var as Vector2
					if p_pos.distance_to(d_pos) <= 84.0:
						reveal_room = true
						break
		var target_alpha: float = 0.0 if reveal_room else 1.0
		var curr_a: float = (fog_node as Node2D).modulate.a
		(fog_node as Node2D).modulate.a = move_toward(curr_a, target_alpha, fade_speed)

	# Velos de túneles: ocultos mientras Rym está dentro de una sala (solo se ve la entrada); revelados al entrar en el túnel
	var corr_fade_speed: float = 14.0 * delta
	for entry: Dictionary in corridor_fog_entries:
		var c_fog = entry.get("fog_node")
		if not is_instance_valid(c_fog):
			continue
		var rev_rect: Rect2 = entry["reveal_rect"] as Rect2
		var ea: int = int(entry["elev_a"])
		var eb: int = int(entry["elev_b"])
		var elev_ok: bool = (ea != eb) or (p_elev == ea)
		var reveal_tunnel: bool = (player != null) and elev_ok and rev_rect.has_point(p_pos)
		var target_c_alpha: float = 0.0 if reveal_tunnel else 1.0
		var curr_ca: float = (c_fog as Node2D).modulate.a
		(c_fog as Node2D).modulate.a = move_toward(curr_ca, target_c_alpha, corr_fade_speed)


## Lógica obligatoria de Spawn Seguro Tras Cerrar Rejas:
## 1. Se activa únicamente cuando Rym ya cruzó el trigger interior (retraído 48 px desde las puertas).
## 2. Primero cierra todas las rejas físicas (StaticBody2D) de la sala.
## 3. Inmediatamente después instancia los enemigos dentro del área segura (>= 140 px lejos de cualquier puerta/reja).
func _on_player_entered_room_trigger(coords: Vector2i) -> void:
	if is_in_lockdown or not GameState.dungeon_map.has(coords):
		return
	var room: Dictionary = GameState.dungeon_map[coords]
	if bool(room.get("cleared", false)):
		return

	var r_type: String = str(room.get("room_type", "NORMAL"))
	var rt: Dictionary = room_runtime[coords]
	if bool(rt.get("combat_started", false)):
		return

	var center_w: Vector2 = rt["center_world"] as Vector2

	if r_type == "TRAP":
		if player.global_position.distance_to(center_w) <= 320.0:
			_set_lockdown_state(true)
			active_locked_room = coords
			rt["combat_started"] = true
			var total_rounds: int = clampi(int(room.get("trap_total_rounds", 2)), 2, 3)
			rt["trap_total_rounds"] = total_rounds
			rt["trap_wave"] = 1
			_set_room_gates_locked(coords, true)
			_spawn_red_chamber_round_enemies(coords, room, center_w, 1)
			player._show_popup("¡CÁMARA ROJA! RONDA 1 / %d" % total_rounds, Color("#EF4444"))
			_update_hud_banner_for_room(coords)

	elif r_type == "NORMAL":
		_set_lockdown_state(true)
		active_locked_room = coords
		rt["combat_started"] = true
		_set_room_gates_locked(coords, true)
		_spawn_normal_chamber_enemies_now(coords, room, center_w)
		_update_hud_banner_for_room(coords)

	elif r_type == "BOSS":
		var guardian_scene: PackedScene = _load_scene_if_exists(GUARDIAN_PISO1_SCENE_PATH)
		var tulpa_scene: PackedScene = _load_scene_if_exists(TULPA_PISO2_SCENE_PATH)
		var air_boss_scene: PackedScene = _load_scene_if_exists(JEFE_PISO3_AIRE_SCENE_PATH)
		var rey_golem_scene: PackedScene = _load_scene_if_exists(REY_GOLEM_DUMMY_SCENE_PATH)

		_set_lockdown_state(true)
		active_locked_room = coords
		rt["combat_started"] = true
		_set_room_gates_locked(coords, true)
		if GameState.current_floor == 1 and guardian_scene != null:
			var guardian: CharacterBody2D = guardian_scene.instantiate() as CharacterBody2D
			if guardian:
				guardian.position = center_w + Vector2(0.0, -100.0)
				guardian.set("arena_center", center_w)
				world_y_sort.add_child(guardian)
				(rt["enemies"] as Array).append(guardian)
		elif GameState.current_floor == 2 and tulpa_scene != null:
			var tulpa: CharacterBody2D = tulpa_scene.instantiate() as CharacterBody2D
			if tulpa:
				tulpa.position = center_w + Vector2(0.0, -90.0)
				tulpa.set("arena_center", center_w)
				var boss_river_node: Node2D = rt.get("boss_river") as Node2D
				if boss_river_node != null and tulpa.has_method("set_boss_river"):
					tulpa.call("set_boss_river", boss_river_node)
				if tulpa.has_signal("tulpa_phase2_split"):
					tulpa.connect("tulpa_phase2_split", _on_tulpa_phase2_split.bind(coords))
				world_y_sort.add_child(tulpa)
				(rt["enemies"] as Array).append(tulpa)
		elif GameState.current_floor == 3 and air_boss_scene != null:
			var air_boss: CharacterBody2D = air_boss_scene.instantiate() as CharacterBody2D
			if air_boss:
				var half_w_px: float = maxf(280.0, float(int(room.get("w", 36))) * TILE_SIZE * 0.5 - 96.0)
				var half_h_px: float = maxf(240.0, float(int(room.get("h", 36))) * TILE_SIZE * 0.5 - 96.0)
				air_boss.position = center_w + Vector2(0.0, -90.0)
				air_boss.set("arena_center", center_w)
				air_boss.set("arena_half_size", Vector2(half_w_px, half_h_px))
				world_y_sort.add_child(air_boss)
				(rt["enemies"] as Array).append(air_boss)
		elif rey_golem_scene != null:
			var rey: Node2D = rey_golem_scene.instantiate() as Node2D
			if rey:
				rey.position = center_w + Vector2(0.0, -80.0)
				rey.set("arena_center", center_w)
				world_y_sort.add_child(rey)
				(rt["enemies"] as Array).append(rey)
		_update_hud_banner_for_room(coords)


func _on_tulpa_phase2_split(clones: Array, coords: Vector2i) -> void:
	if not room_runtime.has(coords):
		return
	var rt: Dictionary = room_runtime[coords]
	var enemies_arr: Array = rt["enemies"] as Array
	for cl in clones:
		if is_instance_valid(cl) and not (cl in enemies_arr):
			enemies_arr.append(cl)
	if player != null and is_instance_valid(player):
		player._show_popup("¡FASE 2! LA TULPA SE DIVIDE EN 2", Color(0.32, 0.90, 1.0))


func _spawn_red_chamber_round_enemies(coords: Vector2i, room: Dictionary, center_w: Vector2, round_idx: int) -> void:
	var dist: int = int(room.get("distance", 2))
	var hp_mult: float = minf(ROOM_HP_SCALE_MAX, _get_room_mob_hp_multiplier(dist) + (0.08 * float(maxi(0, round_idx - 1))))
	if GameState.current_floor == 2:
		var slime_cnt: int = 3 + round_idx
		_spawn_floor2_slimes_in_room(coords, room, center_w, slime_cnt, hp_mult)
		if dist >= 4:
			_spawn_floor2_blue_liquid_mobs(coords, room, center_w, 1 if round_idx < 3 else 2, hp_mult)
		if dist >= 5:
			_spawn_floor2_sloogs_in_room(coords, room, center_w, 1, hp_mult)
	else:
		var acaros_cnt: int = 5 if round_idx == 1 else (4 if round_idx == 2 else 6)
		var golems_cnt: int = 1 if round_idx == 1 else 2
		_instantiate_enemies_in_room(coords, room, center_w, acaros_cnt, golems_cnt, hp_mult)
		if GameState.current_floor == 1 and round_idx >= 2 and randf() < 0.55:
			_spawn_floor1_nyx_in_room(coords, room, center_w, 1, hp_mult)
		if GameState.current_floor == 3 and dist >= FLOOR3_AIR_MOBS_MIN_ROOM:
			_spawn_floor3_air_mobs(coords, room, center_w, dist, hp_mult)
	# Esqueleto de Hierro: solo Piso 1 desde la Sala 5 (máx. 2 por sala)
	if GameState.current_floor == 1 and dist >= IRON_SKELETON_MIN_ROOM and randf() < 0.80:
		_spawn_iron_skeletons_in_room(coords, room, center_w, randi_range(1, IRON_SKELETON_MAX_PER_ROOM))


func _process_active_room_logic(delta: float) -> void:
	var curr_coords: Vector2i = GameState.current_room_coords
	if GameState.dungeon_map.has(curr_coords):
		var curr_room: Dictionary = GameState.dungeon_map[curr_coords]
		if str(curr_room.get("room_type", "")) == "CHILL":
			var center_c: Vector2 = GameState.macro_to_world_center(curr_coords)
			if player.global_position.distance_to(center_c) <= 180.0:
				if GameState.checkpoint_coords != curr_coords or not GameState.has_active_chill_checkpoint:
					GameState.save_checkpoint(curr_coords)
					player._show_popup("CHECKPOINT DE SANTUARIO GUARDADO", Color("#38BDF8"))
				# Las fuentes mágicas de las Salas Chill mantienen el 100% de su curación completa
				if player.current_health < player.max_health:
					chill_heal_accumulator += delta * 10.0
					if chill_heal_accumulator >= 1.0:
						var h_step: float = floor(chill_heal_accumulator)
						chill_heal_accumulator -= h_step
						player.heal_from_orb(h_step)
						GameState.save_player_state(player)

	if not is_in_lockdown or not room_runtime.has(active_locked_room):
		return
	if rey_slime_pit_helper != null and is_instance_valid(rey_slime_pit_helper) and bool(rey_slime_pit_helper.call("is_busy_or_inside_arena")):
		return

	var rt: Dictionary = room_runtime[active_locked_room]
	var enemies_arr: Array = rt["enemies"] as Array
	for i in range(enemies_arr.size() - 1, -1, -1):
		var e = enemies_arr[i]
		if not is_instance_valid(e) or (e as Node).is_queued_for_deletion():
			enemies_arr.remove_at(i)
			continue
		var is_dying_enemy: bool = (e as Node).get("is_dying") == true
		if not is_dying_enemy and float((e as Node).get("current_health")) <= 0.0:
			enemies_arr.remove_at(i)
			continue
		# Salvavidas Anti-Bloqueo (Fase 8.1): Si algún enemigo cruzó los muros fuera de room_bounds.grow(64.0), eliminarlo automáticamente
		if e is Node2D and (e as Node).is_inside_tree() and not _is_point_within_room_bounds(rt, (e as Node2D).global_position, 64.0):
			(e as Node).queue_free()
			enemies_arr.remove_at(i)

	# Procesar Pilares Infestados mientras la sala siga en combate activo (cleared == false)
	if not enemies_arr.is_empty():
		_process_infested_pillars_in_room(active_locked_room, rt, delta)

	if enemies_arr.is_empty():
		var room: Dictionary = GameState.dungeon_map[active_locked_room]
		var r_type: String = str(room.get("room_type", "NORMAL"))
		var center_w: Vector2 = rt["center_world"] as Vector2

		if r_type == "TRAP":
			var trap_wave: int = int(rt.get("trap_wave", 1))
			var total_rounds: int = clampi(int(rt.get("trap_total_rounds", int(room.get("trap_total_rounds", 2)))), 2, 3)
			if trap_wave < total_rounds:
				var next_round: int = trap_wave + 1
				rt["trap_wave"] = next_round
				_spawn_red_chamber_round_enemies(active_locked_room, room, center_w, next_round)
				player._show_popup("¡CÁMARA ROJA! RONDA %d / %d" % [next_round, total_rounds], Color("#EF4444"))
				_update_hud_banner_for_room(active_locked_room)
				return

		var cleared_coords: Vector2i = active_locked_room
		room["cleared"] = true
		_deactivate_all_infested_pillars(rt)
		_set_lockdown_state(false)
		active_locked_room = Vector2i(-999, -999)
		_unlock_room_doors(cleared_coords)
		GameState.mark_room_cleared(cleared_coords)

		if r_type == "TRAP":
			# Sin ganancia directa de vida al ganar rondas: acumula el bono para la Absorción de Plasma del jefe
			var completed_rounds: int = clampi(int(rt.get("trap_total_rounds", int(room.get("trap_total_rounds", 2)))), 2, 3)
			GameState.register_red_chamber_victory(completed_rounds)
			var mult_tag: String = " (BONO 1.25×)" if completed_rounds >= 3 else ""
			player._show_popup("¡CÁMARA ROJA (%d RONDAS) SUPERADA!%s" % [completed_rounds, mult_tag], Color(1.0, 0.78, 0.28))
		elif r_type == "BOSS":
			GameState.apply_plasma_absorption(player)
			portal_unlocked = true
			if portal_node:
				portal_node.visible = true

		_update_hud_banner_for_room(cleared_coords)


## Pilares Infestados (Fase 8, Sección 4):
## Mientras la sala esté en combate (cleared == false) y Rym se acerque a < 150 px de un Pilar Infestado,
## invoca entre 1 y 2 Ácaros de Escoria cada 6.5 segundos, con un límite estricto de 3 activaciones por pilar.
func _process_infested_pillars_in_room(coords: Vector2i, rt: Dictionary, delta: float) -> void:
	if GameState.current_floor != 1 or not GameState.dungeon_map.has(coords):
		return
	var room: Dictionary = GameState.dungeon_map[coords]
	var elev: int = clampi(int(room.get("elevation_level", 0)), 0, 1)
	var dist: int = int(room.get("distance", 1))
	var hp_mult: float = _get_room_mob_hp_multiplier(dist)
	var enemies_arr: Array = rt["enemies"] as Array
	var pillars_arr: Array = rt["infested_pillars"] as Array

	for p_var in pillars_arr:
		var p_info: Dictionary = p_var as Dictionary
		if bool(p_info.get("inert", false)):
			continue
		var acts: int = int(p_info.get("activations", 0))
		if acts >= INFESTED_PILLAR_MAX_ACTIVATIONS:
			_set_pillar_inert(p_info)
			continue

		var cd: float = maxf(0.0, float(p_info.get("cooldown", 0.0)) - delta)
		p_info["cooldown"] = cd

		var p_pos: Vector2 = p_info["pos"] as Vector2
		var acaro_scene: PackedScene = _load_scene_if_exists(ACARO_SCENE_PATH)
		if acaro_scene != null and cd <= 0.0 and player.global_position.distance_to(p_pos) < INFESTED_PILLAR_TRIGGER_DIST:
			var spawn_num: int = randi_range(1, 2)
			for s_idx in range(spawn_num):
				var acaro: AcaroEscoria = acaro_scene.instantiate() as AcaroEscoria
				if acaro:
					var ang: float = randf_range(0.0, TAU)
					var radial_off: Vector2 = Vector2.from_angle(ang) * randf_range(76.0, 92.0)
					var s_pt: Vector2 = p_pos + radial_off
					if not _is_world_point_safe_for_spawn(room, s_pt, 96.0):
						s_pt = p_pos + Vector2(0.0, 78.0)
					acaro.position = s_pt
					acaro.max_health = round(acaro.max_health * hp_mult)
					acaro.current_health = acaro.max_health
					_apply_acaro_damage_range(acaro, dist)
					_apply_elevation_to_node(acaro, elev)
					world_y_sort.add_child(acaro)
					GameState.roll_and_apply_rare_mob_variants(acaro)
					enemies_arr.append(acaro)

			acts += 1
			p_info["activations"] = acts
			p_info["cooldown"] = INFESTED_PILLAR_COOLDOWN
			player._show_popup("¡PILAR INFESTADO (%d/3)!" % acts, Color(0.86, 0.38, 1.0))

			if acts >= INFESTED_PILLAR_MAX_ACTIVATIONS:
				_set_pillar_inert(p_info)


func _set_pillar_inert(p_info: Dictionary) -> void:
	p_info["inert"] = true
	var crack = p_info.get("crack")
	if is_instance_valid(crack):
		(crack as Polygon2D).color = Color(0.28, 0.26, 0.34, 0.45)
	var glow = p_info.get("glow")
	if is_instance_valid(glow):
		(glow as Polygon2D).visible = false
	var rune = p_info.get("rune")
	if is_instance_valid(rune):
		(rune as Polygon2D).color = Color(0.35, 0.32, 0.42, 0.5)


func _deactivate_all_infested_pillars(rt: Dictionary) -> void:
	for p_var in (rt["infested_pillars"] as Array):
		var p_info: Dictionary = p_var as Dictionary
		_set_pillar_inert(p_info)


func _spawn_trap_bonus_orbs(center_w: Vector2) -> void:
	var orb_scene: PackedScene = _load_scene_if_exists(ORBE_SCENE_PATH)
	if orb_scene == null:
		return
	for i in range(2):
		var orb: OrbeCuracion = orb_scene.instantiate() as OrbeCuracion
		if orb:
			orb.global_position = center_w + Vector2(float(i * 42 - 21), 0.0)
			orb.setup_from_enemy_damage(12.0)
			world_y_sort.call_deferred("add_child", orb)


func _check_boss_portal_crossing() -> void:
	if not portal_unlocked or portal_node == null or not portal_node.visible:
		return
	if player.global_position.distance_to(portal_node.global_position) <= 58.0:
		GameState.save_player_state(player)
		GameState.advance_to_next_floor()
		var next_scene_path: String = GameState.get_scene_path_for_floor(GameState.current_floor)
		if ResourceLoader.exists(next_scene_path):
			get_tree().change_scene_to_file(next_scene_path)


func _update_hud_banner_for_room(coords: Vector2i) -> void:
	if not GameState.dungeon_map.has(coords):
		return
	var room: Dictionary = GameState.dungeon_map[coords]
	var r_type: String = str(room.get("room_type", "NORMAL"))
	var r_shape: String = str(room.get("room_shape", "GROTTO_CAVERN"))
	var elev: int = clampi(int(room.get("elevation_level", 0)), 0, 1)
	var elev_tag: String = "  |  NIVEL 1 (ELEVADO)" if elev == 1 else ""
	var dist: int = int(room.get("distance", 0))
	var cleared: bool = bool(room.get("cleared", false))

	if room_info_label:
		match r_type:
			"START":
				room_info_label.text = "CÁMARA 0 (INICIO AMPLIO)  |  4 SALIDAS ABIERTAS"
			"CHILL":
				room_info_label.text = "SALA CHILL (SANTUARIO)%s  |  FUENTE LUMINOSA (100%% CURACIÓN) Y CHECKPOINT" % elev_tag
			"TRAP":
				var t_rounds: int = clampi(int(room.get("trap_total_rounds", 2)), 2, 3)
				if cleared:
					room_info_label.text = "CÁMARA ROJA (%d RONDAS) [SUPERADA]%s  |  BONO ACUMULADO PARA PLASMA" % [t_rounds, elev_tag]
				elif is_in_lockdown:
					var w_num: int = int((room_runtime[coords] as Dictionary).get("trap_wave", 1))
					room_info_label.text = "¡CÁMARA ROJA SELLADA!%s  |  RONDA %d / %d EN CURSO" % [elev_tag, w_num, t_rounds]
				else:
					room_info_label.text = "CÁMARA ROJA (%d RONDAS)...%s  |  DISTANCIA: %d" % [t_rounds, elev_tag, dist]
			"BOSS":
				if GameState.current_floor == 1:
					room_info_label.text = "CÁMARA DEL GUARDIÁN — EL COLOSO DE BASALTO  |  %s" % (
						"PORTAL AL PISO 2 ABIERTO" if cleared else "¡DERROTA AL COLOSO DE BASALTO (500 HP)!"
					)
				elif GameState.current_floor == 2:
					room_info_label.text = "CÁMARA DEL GUARDIÁN — TULPA HIDROMORFA  |  %s" % (
						"PORTAL AL PISO 3 ABIERTO" if cleared else "¡DERROTA A LA TULPA HIDROMORFA (700 HP)!"
					)
				elif GameState.current_floor == 3:
					room_info_label.text = "CÁMARA DEL VENDAVAL — CÉFIRA (JEFA PISO 3)  |  %s" % (
						"PORTAL AL PISO 4 ABIERTO" if cleared else "¡DERROTA A CÉFIRA, HERALDO DEL VIENTO (900 HP)!"
					)
				else:
					room_info_label.text = "CÁMARA COLOSAL DEL REY GOLEM (58x58)  |  %s" % (
						"PORTAL AL SIGUIENTE PISO ABIERTO" if cleared else "¡DERROTA AL REY GOLEM!"
					)
			_:
				room_info_label.text = "GRUTA [%s]%s  |  DISTANCIA: %d (+%d%% HP)  |  %s" % [
					r_shape, elev_tag, dist, dist * 10, "REJAS ABIERTAS" if cleared else "REJAS CERRADAS (EN COMBATE)"
				]


# ==============================================================================
# EVENTO SECRETO: REY SLIME — SUELO RESQUEBRAJADO, CAÍDA Y SALA ESPECIAL
# ==============================================================================

func _on_rey_slime_ritual_triggered(epicenter: Vector2, _triple_slime: Node2D, _giga_slime: Node2D, coords: Vector2i) -> void:
	if rey_slime_pit_helper == null or not is_instance_valid(rey_slime_pit_helper):
		return
	rey_slime_origin_room = coords
	rey_slime_pit_helper.call("start_pitfall_sequence", epicenter, true)


func _on_returned_from_rey_slime_special_room() -> void:
	if GameState.dungeon_map.has(rey_slime_origin_room):
		_update_hud_banner_for_room(rey_slime_origin_room)


func _has_b2_room9_chill_condition(room10_coords: Vector2i) -> bool:
	# Verifica que exista una Sala Chill / Checkpoint azul en la Sala 9 (conectada, en ruta o registrada en el piso)
	for d_vec_var in GameState.DIR_VECTORS.values():
		var nb: Vector2i = room10_coords + (d_vec_var as Vector2i)
		if GameState.dungeon_map.has(nb):
			var nb_r: Dictionary = GameState.dungeon_map[nb]
			if int(nb_r.get("distance", -1)) == 9 and str(nb_r.get("room_type", "")) == "CHILL":
				return true
	var path: Array[Vector2i] = GameState.get_path_from_start(room10_coords)
	for pc: Vector2i in path:
		if GameState.dungeon_map.has(pc):
			var pr: Dictionary = GameState.dungeon_map[pc]
			if int(pr.get("distance", -1)) == 9 and str(pr.get("room_type", "")) == "CHILL":
				return true
	for cc: Vector2i in GameState.chill_rooms_coords:
		if GameState.dungeon_map.has(cc) and int((GameState.dungeon_map[cc] as Dictionary).get("distance", -1)) == 9:
			return true
	return false


func _is_near_any_bottom_right_corner(rt: Dictionary, pt: Vector2) -> bool:
	for wr_var in (rt.get("world_rects", []) as Array):
		var wr: Rect2 = wr_var as Rect2
		var se_pt: Vector2 = wr.position + wr.size
		if absf(pt.x - se_pt.x) <= 136.0 and absf(pt.y - se_pt.y) <= 136.0:
			return true
	return false


func _process_b2_corner_transfer() -> void:
	if player == null or not is_instance_valid(player):
		b2_prev_dashing = false
		return
	var now_dashing: bool = player.is_dashing
	var dash_started: bool = (now_dashing and not b2_prev_dashing) or Input.is_action_just_pressed("dash")
	b2_prev_dashing = now_dashing

	if GameState.current_floor != 2 or not is_in_lockdown or not room_runtime.has(active_locked_room) or not GameState.dungeon_map.has(active_locked_room):
		b2_se_dash_times.clear()
		return

	var room: Dictionary = GameState.dungeon_map[active_locked_room]
	var rt: Dictionary = room_runtime[active_locked_room]
	var total_waves: int = int(rt.get("trap_total_rounds", int(room.get("trap_total_rounds", 2))))
	if int(room.get("distance", 0)) != 10 or str(room.get("room_type", "")) != "TRAP" or total_waves != 3:
		b2_se_dash_times.clear()
		return
	if (rt["enemies"] as Array).is_empty() or not _has_b2_room9_chill_condition(active_locked_room):
		b2_se_dash_times.clear()
		return

	var now_sec: float = float(Time.get_ticks_msec()) * 0.001
	for i in range(b2_se_dash_times.size() - 1, -1, -1):
		if now_sec - b2_se_dash_times[i] > 2.8:
			b2_se_dash_times.remove_at(i)

	if not dash_started:
		return

	var mv: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var diag_se: bool = (mv.x > 0.32 and mv.y > 0.32) or (player.dash_dir.x > 0.32 and player.dash_dir.y > 0.32)
	if diag_se and _is_near_any_bottom_right_corner(rt, player.global_position):
		b2_se_dash_times.append(now_sec)
		if b2_se_dash_times.size() >= 3:
			b2_se_dash_times.clear()
			player.global_position = rt["center_world"] as Vector2
			GameState.toggle_sector_b2_cache()

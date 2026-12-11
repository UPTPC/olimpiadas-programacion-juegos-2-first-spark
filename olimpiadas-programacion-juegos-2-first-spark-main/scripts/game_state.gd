extends Node

## GameState - Autoload de Mazmorra Continua de Gran Escala (Fase 6)
## - Genera el grafo completo de 24 a 32 cámaras conectadas por pasillos con bucles, ramas y callejones sin salida:
##   * 1 Cámara 0 (Inicio, 16x16 tiles, 4 salidas obligatorias, Amarillo #FACC15)
##   * 16 a 22 Salas Normales de Combate (SQUARE_LARGE, RECT_WIDE, RECT_TALL, L_SHAPE, ELONGATED_H, ELONGATED_V)
##   * 3 a 4 Salas Chill / Santuarios (Azul cian #38BDF8)
##   * 2 a 3 Salas Trampa / Emboscada de 2 oleadas (Rojo #EF4444)
##   * 1 Cámara Colosal del Jefe (26x26 tiles, distancia >= 7, Vinotinto #881337)
## - Mantiene estadísticas persistentes (Base 20 HP), Absorción de Plasma y Checkpoints en Salas Chill.

signal map_updated
signal floor_completed(new_floor: int)
signal progression_updated
signal player_health_synced(current_hp: float, max_hp: float)
signal rare_mob_variant_spawned(mob: Node, is_triple: bool, is_golden: bool)
signal red_chamber_victory_recorded(total_rounds: int, wins_2r: int, wins_3r: int)
signal keybinds_changed
signal input_device_changed(device: int)

const DEVICE_KEYBOARD_MOUSE: int = 0
const DEVICE_GAMEPAD: int = 1
const GAMEPAD_DEADZONE_MOVE: float = 0.20
const GAMEPAD_DEADZONE_AIM: float = 0.22

const GOLDEN_VARIANT_AURA_SCRIPT_PATH: String = "res://scripts/golden_variant_aura.gd"
const MOB_TRIPLE_VARIANT_CHANCE: float = 0.01       # 1% de probabilidad de mob x3 (daño x3, vel. ataque x3, vida x3)
const MOB_GOLDEN_VARIANT_CHANCE: float = 0.0001     # 0.01% de probabilidad de variante Dorada (acumulable con x3)

const PLASMA_BASE_ATTR_PCT: float = 0.25            # % fijo base de mejora al absorber el plasma
const RED_CHAMBER_2R_BONUS_PCT: float = 0.08        # Bono por cada cámara roja de 2 rondas ganada
const RED_CHAMBER_3R_MULT: float = 1.25             # Cada cámara roja de 3 rondas otorga 1.25x respecto a la de 2 rondas (+10%)

const GRID_SIZE: int = 41
const START_COORDS: Vector2i = Vector2i(20, 20)
const TILE_SIZE: float = 32.0
const MACRO_PITCH_TILES: int = 76
const SAVE_FILE_PATH: String = "user://saves_centinela.cfg"
const QUICK_PLAY_SAVE_PATH: String = "user://quick_play_temp.cfg"
const CONTROLS_CONFIG_PATH: String = "user://controls_config.cfg"
const LEGACY_KEYBINDS_FILE_PATH: String = "user://keybinds.cfg"
const QUICK_PLAY_SLOT_ID: int = -1

const REBINDABLE_ACTIONS: Array[Dictionary] = [
	{"action": "move_up", "label": "Mover Arriba", "type": "key", "code": KEY_W, "alt_type": "key", "alt_code": KEY_UP},
	{"action": "move_down", "label": "Mover Abajo", "type": "key", "code": KEY_S, "alt_type": "key", "alt_code": KEY_DOWN},
	{"action": "move_left", "label": "Mover Izquierda", "type": "key", "code": KEY_A, "alt_type": "key", "alt_code": KEY_LEFT},
	{"action": "move_right", "label": "Mover Derecha", "type": "key", "code": KEY_D, "alt_type": "key", "alt_code": KEY_RIGHT},
	{"action": "attack_basic", "label": "Filo de K-Setsúna (Ataque)", "type": "mouse", "code": MOUSE_BUTTON_LEFT, "alt_type": "key", "alt_code": KEY_J},
	{"action": "dash", "label": "Dash / Esquivar", "type": "key", "code": KEY_SPACE, "alt_type": "key", "alt_code": KEY_SHIFT},
	{"action": "skill_black_flash", "label": "Destello Negro", "type": "key", "code": KEY_Q, "alt_type": "mouse", "alt_code": MOUSE_BUTTON_RIGHT},
	{"action": "skill_void_reflect", "label": "Reflejo del Vacío", "type": "key", "code": KEY_E, "alt_type": "key", "alt_code": KEY_2},
	{"action": "skill_prism_gaze", "label": "Mirada del Prisma", "type": "key", "code": KEY_R, "alt_type": "key", "alt_code": KEY_F},
	{"action": "skill_abyss_return", "label": "Regreso del Abismo", "type": "key", "code": KEY_G, "alt_type": "", "alt_code": 0},
	{"action": "interact", "label": "Interactuar", "type": "key", "code": KEY_C, "alt_type": "", "alt_code": 0},
	{"action": "toggle_map", "label": "Mostrar / Ocultar Mapa", "type": "key", "code": KEY_M, "alt_type": "", "alt_code": 0},
	{"action": "respawn_checkpoint", "label": "Volver al Checkpoint", "type": "key", "code": KEY_BACKSPACE, "alt_type": "", "alt_code": 0},
	{"action": "pause_game", "label": "Pausar Partida", "type": "key", "code": KEY_ESCAPE, "alt_type": "", "alt_code": 0}
]

const GAMEPAD_REBINDABLE_ACTIONS: Array[Dictionary] = [
	{"action": "attack_basic", "label": "Filo de K-Setsúna (Ataque)", "type": "joy_btn", "code": JOY_BUTTON_A, "axis_sign": 1.0, "alt_type": "joy_axis", "alt_code": JOY_AXIS_TRIGGER_RIGHT, "alt_sign": 1.0},
	{"action": "dash", "label": "Dash / Esquivar", "type": "joy_btn", "code": JOY_BUTTON_B, "axis_sign": 1.0, "alt_type": "joy_btn", "alt_code": JOY_BUTTON_RIGHT_SHOULDER, "alt_sign": 1.0},
	{"action": "skill_black_flash", "label": "Destello Negro", "type": "joy_btn", "code": JOY_BUTTON_X, "axis_sign": 1.0, "alt_type": "joy_axis", "alt_code": JOY_AXIS_TRIGGER_LEFT, "alt_sign": 1.0},
	{"action": "skill_void_reflect", "label": "Reflejo del Vacío", "type": "joy_btn", "code": JOY_BUTTON_Y, "axis_sign": 1.0, "alt_type": "", "alt_code": -1, "alt_sign": 1.0},
	{"action": "skill_prism_gaze", "label": "Mirada del Prisma", "type": "joy_btn", "code": JOY_BUTTON_LEFT_SHOULDER, "axis_sign": 1.0, "alt_type": "", "alt_code": -1, "alt_sign": 1.0},
	{"action": "skill_abyss_return", "label": "Regreso del Abismo", "type": "joy_btn", "code": JOY_BUTTON_RIGHT_STICK, "axis_sign": 1.0, "alt_type": "", "alt_code": -1, "alt_sign": 1.0},
	{"action": "interact", "label": "Interactuar", "type": "joy_btn", "code": JOY_BUTTON_LEFT_STICK, "axis_sign": 1.0, "alt_type": "", "alt_code": -1, "alt_sign": 1.0},
	{"action": "toggle_map", "label": "Mostrar / Ocultar Mapa", "type": "joy_btn", "code": JOY_BUTTON_BACK, "axis_sign": 1.0, "alt_type": "", "alt_code": -1, "alt_sign": 1.0},
	{"action": "pause_game", "label": "Pausar Partida", "type": "joy_btn", "code": JOY_BUTTON_START, "axis_sign": 1.0, "alt_type": "", "alt_code": -1, "alt_sign": 1.0}
]

const ACTION_ALIASES: Dictionary = {
	"skill_black_flash": "black_flash",
	"skill_void_reflect": "void_reflection",
	"skill_prism_gaze": "prism_gaze",
	"pause_game": "pause"
}
const MAX_FLOORS: int = 4

const ENTITY_RANKS: Dictionary = {
	"golem": "Especial",
	"golem_solido": "Especial",
	"esqueleto": "Especial",
	"esqueleto_hierro": "Especial",
	"sloog": "Especial",
	"nyx": "Raro",
	"rey_golem": "Épico",
	"guardian_piso1": "Épico",
	"minijefe_piso2": "Épico",
	"jefe_piso2_tulpa": "Épico",
	"tulpa_piso2": "Épico",
	"jefe_piso3_aire": "Épico",
	"minijefe_piso3": "Épico",
	"el_serafin": "Final boss",
	"acaro_escoria": "Normal",
	"slime_liquido": "Normal",
	"charky": "Normal",
	"puddle_lurker": "Normal",
	"lancero_acustico": "Normal",
	"blue_liquid_mob": "Normal",
	"avispa_aire": "Normal",
	"burbuja_presurizada": "Normal",
	"giga_slime": "Especial",
	"rey_slime": "Épico"
}

const FLOOR_CONFIG: Dictionary = {
	1: {
		"id": 1,
		"name": "Piso 1 — Sólido",
		"element": "Sólido",
		"scene_path": "res://scenes/dungeon_floor.tscn",
		"is_fixed": false
	},
	2: {
		"id": 2,
		"name": "Piso 2 — Líquido",
		"element": "Líquido",
		"scene_path": "res://scenes/dungeon_floor.tscn",
		"is_fixed": false
	},
	3: {
		"id": 3,
		"name": "Piso 3 — Gaseoso",
		"element": "Gaseoso",
		"scene_path": "res://scenes/dungeon_floor.tscn",
		"is_fixed": false
	},
	4: {
		"id": 4,
		"name": "Piso 4 — Plasma (Sala del Trono)",
		"element": "Plasma",
		"scene_path": "res://scenes/piso_4_plasma.tscn",
		"is_fixed": true
	}
}

const NORMAL_SHAPES: Array[String] = [
	"GROTTO_CAVERN",
	"GROTTO_CRESCENT",
	"GROTTO_CROSS",
	"GROTTO_CHAMBER_H",
	"GROTTO_CHAMBER_V",
	"L_SHAPE",
	"RECT_WIDE",
	"RECT_TALL"
]

const DIR_VECTORS: Dictionary = {
	"N": Vector2i(0, -1),
	"S": Vector2i(0, 1),
	"E": Vector2i(1, 0),
	"W": Vector2i(-1, 0)
}

const OPPOSITE_DIR: Dictionary = {
	"N": "S",
	"S": "N",
	"E": "W",
	"W": "E"
}

# Estadísticas persistentes de Rym (Daño Numérico Real + Escala 40 HP -> 60 HP post-Piso 1)
var player_max_hp: float = 40.0
var player_hp: float = 40.0
var player_mananita: float = 0.0
var player_max_stamina: float = 100.0
var player_stamina: float = 100.0
var player_move_speed: float = 240.0
var player_max_dashes: int = 2
var player_attack_speed_multiplier: float = 2.0
var player_basic_damage: float = 12.0
var player_black_flash_damage: float = 22.0
var black_flash_evolved: bool = false
var attack_power_multiplier: float = 1.0
var void_reflect_charges: int = 4
var unlocked_abilities: Array[String] = []
var latest_ability_notice: String = ""
var pending_spawn_at_boss: bool = false

# Estado de retorno limpio para la prueba 3D (Poder Prohibido — Primera Persona) y Mapa de Pruebas
var pending_return_from_3d: bool = false
var pending_3d_death: bool = false
var return_from_3d_scene_path: String = ""
var return_from_3d_room_coords: Vector2i = Vector2i(-999, -999)
var return_from_3d_player_pos: Vector2 = Vector2.ZERO

const HITBOX_DEBUG_OVERLAY_SCRIPT_PATH: String = "res://scripts/hitbox_debug_overlay.gd"
const EXHIBITION_GALLERY_SCENE_PATH: String = "res://scenes/exhibition_gallery.tscn"
const SECTOR_B2_SCENE_PATH: String = "res://scenes/sector_b2_cache.tscn"

var _cached_scripts: Dictionary = {}


func _load_script_if_exists(path: String) -> GDScript:
	if _cached_scripts.has(path):
		return _cached_scripts[path] as GDScript
	if not ResourceLoader.exists(path):
		return null
	var scr: GDScript = load(path) as GDScript
	_cached_scripts[path] = scr
	return scr

# Opciones globales y atajos configurables (reasignables)
var camera_shake_enabled: bool = true
var debug_reveal_map: bool = false
var debug_show_hitboxes: bool = false
var hitbox_debug_overlay: Node2D = null
var exhibition_return_scene_path: String = ""
var sector_b2_return_scene_path: String = ""
var map_visible_preference: bool = true
var keybindings: Dictionary = {
	"toggle_map": KEY_M,
	"toggle_reveal_map": KEY_F1,
	"toggle_debug_menu": KEY_F2,
	"toggle_test_spawner": KEY_F3,
	"toggle_boss_sim_menu": KEY_F4,
	"toggle_hitboxes": KEY_F5,
	"toggle_exhibition_gallery": KEY_F6,
	"toggle_sector_b2": KEY_F7
}
var custom_keybinds: Dictionary = {} # action_name -> {"type": "key"|"mouse", "code": int, "customized": bool}
var custom_gamepad_binds: Dictionary = {} # action_name -> {"type": "joy_btn"|"joy_axis", "code": int, "axis_sign": float, "customized": bool}
var custom_touch_config: Dictionary = {
	"enabled": false,
	"layout_preset": "default",
	"opacity": 0.85,
	"button_scale": 1.0
}
var gamepad_deadzone: float = GAMEPAD_DEADZONE_MOVE
var gamepad_vibration_enabled: bool = true
var keybinds_initialized: bool = false
var active_input_device: int = 0
var gamepad_connected: bool = false

# Estado del Mundo / Slot de Partida actual
var active_slot_id: int = 0
var active_world_name: String = "Expedición #1"
var is_quick_play_session: bool = false
var current_floor: int = 1
var checkpoint_coords: Vector2i = START_COORDS
var checkpoint_world_pos: Vector2 = Vector2.ZERO
var has_active_chill_checkpoint: bool = false
var is_room_in_lockdown: bool = false
var in_rey_slime_special_room: bool = false

# Datos para la Ventana de Notificación del Sistema (Estilo Solo Leveling) al subir de piso
var pending_level_up_notification: bool = false
var plasma_absorbed_this_floor: bool = false
var red_chambers_2_rounds_won: int = 0
var red_chambers_3_rounds_won: int = 0
var level_up_stats: Dictionary = {
	"new_floor": 2,
	"prev_hp": 40,
	"hp_inc": 20,
	"new_hp": 60,
	"prev_vel": 240,
	"vel_inc": 15,
	"new_vel": 255,
	"prev_basic_dmg": 12,
	"basic_dmg_inc": 4,
	"new_basic_dmg": 16,
	"prev_bf_dmg": 22,
	"bf_dmg_inc": 6,
	"new_bf_dmg": 28,
	"prev_dashes": 2,
	"new_dashes": 3,
	"unlocked_ability": "DESTELLO NEGRO EVOLUCIONADO: Rompe bloques sólidos y empuja enemigos hacia donde apuntas"
}

# Grafo del Piso Continuo y caché de los 3 pisos de laberinto pregenerados (Pisos 1, 2 y 3)
# El Piso 4 (Plasma) usa su escena fija dedicada (res://scenes/piso_4_plasma.tscn)
var pregenerated_floors: Dictionary = {} # int (1..3) -> Dictionary
var dungeon_map: Dictionary = {} # Vector2i -> Dictionary
var discovered_corridors: Dictionary = {} # String ("x1,y1_x2,y2") -> bool
var overpass_links: Array[Dictionary] = [] # Puentes elevados (elevation_level = 1) que cruzan sobre nivel 0
var current_room_coords: Vector2i = START_COORDS
var boss_room_coords: Vector2i = START_COORDS
var chill_rooms_coords: Array[Vector2i] = []
var trap_rooms_coords: Array[Vector2i] = []
var room_slime_fusions: Dictionary = {} # Vector2i -> Array[Dictionary] (memoria de fusiones de slimes grandes por sala)
var player_world_pos: Vector2 = Vector2.ZERO
var pending_new_room_heal: bool = false


func _ready() -> void:
	randomize()
	_delete_quick_play_temp_file()
	register_configurable_input_actions()
	setup_gamepad_input_map()
	gamepad_connected = not Input.get_connected_joypads().is_empty()
	if not Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.connect(_on_joy_connection_changed)
	if pregenerated_floors.is_empty():
		pregenerate_all_floors()
	if dungeon_map.is_empty():
		load_floor_data(current_floor)
	_ensure_hitbox_debug_overlay()


func _ensure_hitbox_debug_overlay() -> void:
	if hitbox_debug_overlay != null and is_instance_valid(hitbox_debug_overlay):
		return
	var overlay_script: GDScript = _load_script_if_exists(HITBOX_DEBUG_OVERLAY_SCRIPT_PATH)
	if overlay_script == null:
		return
	var overlay: Node2D = Node2D.new()
	overlay.name = "HitboxDebugOverlay"
	overlay.set_script(overlay_script)
	add_child(overlay)
	hitbox_debug_overlay = overlay


func toggle_debug_hitboxes() -> bool:
	debug_show_hitboxes = not debug_show_hitboxes
	_ensure_hitbox_debug_overlay()
	return debug_show_hitboxes


## Alterna con F6 hacia la Sala de Exhibición y Testeo (8 ángulos sin IA, proyectiles y entidades)
## o regresa limpiamente a la escena anterior sin bucles ni duplicados.
func toggle_exhibition_gallery() -> void:
	if get_tree() == null or get_tree().current_scene == null:
		return
	if not ResourceLoader.exists(EXHIBITION_GALLERY_SCENE_PATH):
		return
	var curr_path: String = get_tree().current_scene.scene_file_path
	var p_node: Node = get_tree().get_first_node_in_group("player")
	if p_node != null and is_instance_valid(p_node):
		p_node.set("modal_movement_locked", false)
		save_player_state(p_node)
	get_tree().paused = false

	if curr_path == EXHIBITION_GALLERY_SCENE_PATH or get_tree().current_scene.name == "ExhibitionGallery":
		var target: String = exhibition_return_scene_path
		exhibition_return_scene_path = ""
		if target.is_empty() or target == EXHIBITION_GALLERY_SCENE_PATH or not ResourceLoader.exists(target):
			target = get_scene_path_for_floor(current_floor)
		get_tree().change_scene_to_file(target)
	else:
		if not curr_path.is_empty() and curr_path != EXHIBITION_GALLERY_SCENE_PATH:
			exhibition_return_scene_path = curr_path
		else:
			exhibition_return_scene_path = get_scene_path_for_floor(current_floor)
		get_tree().change_scene_to_file(EXHIBITION_GALLERY_SCENE_PATH)


func toggle_sector_b2_cache() -> void:
	if get_tree() == null or get_tree().current_scene == null:
		return
	if not ResourceLoader.exists(SECTOR_B2_SCENE_PATH):
		return
	var curr_path: String = get_tree().current_scene.scene_file_path
	var p_node: Node = get_tree().get_first_node_in_group("player")
	if p_node != null and is_instance_valid(p_node):
		p_node.set("modal_movement_locked", false)
		save_player_state(p_node)
	get_tree().paused = false

	if curr_path == SECTOR_B2_SCENE_PATH or get_tree().current_scene.name == "SectorB2Cache":
		var target: String = sector_b2_return_scene_path
		sector_b2_return_scene_path = ""
		if target.is_empty() or target == SECTOR_B2_SCENE_PATH or not ResourceLoader.exists(target):
			target = get_scene_path_for_floor(current_floor)
		get_tree().change_scene_to_file(target)
	else:
		if curr_path == "res://scenes/dungeon_floor.tscn" and p_node != null and is_instance_valid(p_node):
			prepare_3d_realm_entry(p_node, curr_path)
		if not curr_path.is_empty() and curr_path != SECTOR_B2_SCENE_PATH:
			sector_b2_return_scene_path = curr_path
		else:
			sector_b2_return_scene_path = get_scene_path_for_floor(current_floor)
		get_tree().change_scene_to_file(SECTOR_B2_SCENE_PATH)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		if is_quick_play_session:
			discard_quick_play_session()
		else:
			_delete_quick_play_temp_file()


func _delete_quick_play_temp_file() -> void:
	if FileAccess.file_exists(QUICK_PLAY_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(QUICK_PLAY_SAVE_PATH))


## Registra o actualiza los atajos configurables en InputMap y carga user://controls_config.cfg de forma persistente.
func register_configurable_input_actions() -> void:
	for action_name: String in keybindings.keys():
		var keycode: Key = int(keybindings[action_name]) as Key
		set_keybinding(action_name, keycode)
	load_controls_config()


func ensure_keybinds_initialized() -> void:
	if not keybinds_initialized:
		load_controls_config()


func _get_rebind_action_def(action_name: String) -> Dictionary:
	for entry: Dictionary in REBINDABLE_ACTIONS:
		if str(entry["action"]) == action_name:
			return entry
	return {}


func _get_gamepad_rebind_action_def(action_name: String) -> Dictionary:
	for entry: Dictionary in GAMEPAD_REBINDABLE_ACTIONS:
		if str(entry["action"]) == action_name:
			return entry
	return {}


func _make_input_event(bind_type: String, bind_code: int) -> InputEvent:
	if bind_type == "mouse":
		var mb: InputEventMouseButton = InputEventMouseButton.new()
		mb.button_index = bind_code as MouseButton
		return mb
	var kev: InputEventKey = InputEventKey.new()
	kev.keycode = bind_code as Key
	kev.physical_keycode = bind_code as Key
	return kev


func _make_gamepad_event(bind_type: String, bind_code: int, axis_sign: float = 1.0) -> InputEvent:
	if bind_type == "joy_axis":
		return _joy_axis_event(bind_code as JoyAxis, 1.0 if axis_sign >= 0.0 else -1.0)
	return _joy_button_event(bind_code as JoyButton)


func _is_km_event(ev: InputEvent) -> bool:
	return (ev is InputEventKey) or (ev is InputEventMouseButton)


func _is_gamepad_event(ev: InputEvent) -> bool:
	return (ev is InputEventJoypadButton) or (ev is InputEventJoypadMotion)


func _sync_alias_action(action_name: String) -> void:
	if not ACTION_ALIASES.has(action_name) or not InputMap.has_action(action_name):
		return
	var alias_name: String = str(ACTION_ALIASES[action_name])
	if not InputMap.has_action(alias_name):
		InputMap.add_action(alias_name)
	else:
		InputMap.action_erase_events(alias_name)
	InputMap.action_set_deadzone(alias_name, gamepad_deadzone)
	for ev: InputEvent in InputMap.action_get_events(action_name):
		InputMap.action_add_event(alias_name, ev)


## Actualiza ÚNICAMENTE los eventos de Teclado y Ratón de `action_name` en InputMap, sin borrar ni tocar los del mando.
func apply_km_binding_to_input_map(action_name: String) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	else:
		var existing: Array[InputEvent] = InputMap.action_get_events(action_name).duplicate()
		for ev: InputEvent in existing:
			if _is_km_event(ev):
				InputMap.action_erase_event(action_name, ev)

	var cfg_entry: Dictionary = custom_keybinds.get(action_name, {}) as Dictionary
	var def_entry: Dictionary = _get_rebind_action_def(action_name)
	if cfg_entry.is_empty():
		if def_entry.is_empty():
			return
		cfg_entry = {
			"type": str(def_entry["type"]),
			"code": int(def_entry["code"]),
			"customized": false
		}
		custom_keybinds[action_name] = cfg_entry

	var p_type: String = str(cfg_entry.get("type", "key"))
	var p_code: int = int(cfg_entry.get("code", 0))
	if p_code != 0:
		InputMap.action_add_event(action_name, _make_input_event(p_type, p_code))
		if p_type == "key" and keybindings.has(action_name):
			keybindings[action_name] = p_code as Key

	if not bool(cfg_entry.get("customized", false)) and not def_entry.is_empty():
		var alt_type: String = str(def_entry.get("alt_type", ""))
		var alt_code: int = int(def_entry.get("alt_code", 0))
		if not alt_type.is_empty() and alt_code != 0:
			InputMap.action_add_event(action_name, _make_input_event(alt_type, alt_code))

	_sync_alias_action(action_name)


## Actualiza ÚNICAMENTE los eventos de Mando de `action_name` en InputMap, sin borrar ni tocar el teclado/ratón.
func apply_gamepad_binding_to_input_map(action_name: String) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	else:
		var existing: Array[InputEvent] = InputMap.action_get_events(action_name).duplicate()
		for ev: InputEvent in existing:
			if _is_gamepad_event(ev):
				InputMap.action_erase_event(action_name, ev)

	var gp_def: Dictionary = _get_gamepad_rebind_action_def(action_name)
	if not gp_def.is_empty():
		var gp_cfg: Dictionary = custom_gamepad_binds.get(action_name, {}) as Dictionary
		if gp_cfg.is_empty():
			gp_cfg = {
				"type": str(gp_def["type"]),
				"code": int(gp_def["code"]),
				"axis_sign": float(gp_def.get("axis_sign", 1.0)),
				"customized": false
			}
			custom_gamepad_binds[action_name] = gp_cfg
		var g_type: String = str(gp_cfg.get("type", "joy_btn"))
		var g_code: int = int(gp_cfg.get("code", -1))
		var g_sign: float = float(gp_cfg.get("axis_sign", 1.0))
		if g_code >= 0:
			var main_ev: InputEvent = _make_gamepad_event(g_type, g_code, g_sign)
			if not InputMap.action_has_event(action_name, main_ev):
				InputMap.action_add_event(action_name, main_ev)
		if not bool(gp_cfg.get("customized", false)):
			var alt_t: String = str(gp_def.get("alt_type", ""))
			var alt_c: int = int(gp_def.get("alt_code", -1))
			var alt_s: float = float(gp_def.get("alt_sign", 1.0))
			if not alt_t.is_empty() and alt_c >= 0:
				var alt_ev: InputEvent = _make_gamepad_event(alt_t, alt_c, alt_s)
				if not InputMap.action_has_event(action_name, alt_ev):
					InputMap.action_add_event(action_name, alt_ev)
		InputMap.action_set_deadzone(action_name, gamepad_deadzone)
	else:
		for ev_fixed: InputEvent in _get_fixed_gamepad_events_for_action(action_name):
			if not InputMap.action_has_event(action_name, ev_fixed):
				InputMap.action_add_event(action_name, ev_fixed)
		if action_name.begins_with("aim_"):
			InputMap.action_set_deadzone(action_name, clampf(gamepad_deadzone + 0.02, 0.10, 0.42))
		elif not _get_fixed_gamepad_events_for_action(action_name).is_empty():
			InputMap.action_set_deadzone(action_name, gamepad_deadzone)

	_sync_alias_action(action_name)


func _apply_single_action_to_input_map(action_name: String) -> void:
	apply_km_binding_to_input_map(action_name)
	apply_gamepad_binding_to_input_map(action_name)


# ============================================================
# SOPORTE DE MANDO (GAMEPAD) — Xbox / PlayStation / genéricos
# ============================================================

## Registra aim_*, pause_game y la navegación de UI y aplica el mando de forma aislada a todas las acciones.
func setup_gamepad_input_map() -> void:
	ensure_keybinds_initialized()
	for extra_action: String in ["aim_left", "aim_right", "aim_up", "aim_down", "pause_game"]:
		if not InputMap.has_action(extra_action):
			InputMap.add_action(extra_action)
		apply_gamepad_binding_to_input_map(extra_action)
	for entry: Dictionary in REBINDABLE_ACTIONS:
		var act_name: String = str(entry["action"])
		apply_gamepad_binding_to_input_map(act_name)
	for gp_entry: Dictionary in GAMEPAD_REBINDABLE_ACTIONS:
		var gp_act: String = str(gp_entry["action"])
		apply_gamepad_binding_to_input_map(gp_act)
	for ui_pair: Array in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var ui_act: String = str(ui_pair[0])
		if InputMap.has_action(ui_act):
			var ui_ev: InputEventJoypadButton = _joy_button_event(int(ui_pair[1]) as JoyButton)
			if not InputMap.action_has_event(ui_act, ui_ev):
				InputMap.action_add_event(ui_act, ui_ev)


func _joy_button_event(btn: JoyButton) -> InputEventJoypadButton:
	var ev: InputEventJoypadButton = InputEventJoypadButton.new()
	ev.button_index = btn
	return ev


func _joy_axis_event(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var ev: InputEventJoypadMotion = InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	return ev


func _get_fixed_gamepad_events_for_action(action_name: String) -> Array[InputEvent]:
	var out: Array[InputEvent] = []
	match action_name:
		"move_left":
			out.append(_joy_axis_event(JOY_AXIS_LEFT_X, -1.0))
			out.append(_joy_button_event(JOY_BUTTON_DPAD_LEFT))
		"move_right":
			out.append(_joy_axis_event(JOY_AXIS_LEFT_X, 1.0))
			out.append(_joy_button_event(JOY_BUTTON_DPAD_RIGHT))
		"move_up":
			out.append(_joy_axis_event(JOY_AXIS_LEFT_Y, -1.0))
			out.append(_joy_button_event(JOY_BUTTON_DPAD_UP))
		"move_down":
			out.append(_joy_axis_event(JOY_AXIS_LEFT_Y, 1.0))
			out.append(_joy_button_event(JOY_BUTTON_DPAD_DOWN))
		"aim_left":
			out.append(_joy_axis_event(JOY_AXIS_RIGHT_X, -1.0))
		"aim_right":
			out.append(_joy_axis_event(JOY_AXIS_RIGHT_X, 1.0))
		"aim_up":
			out.append(_joy_axis_event(JOY_AXIS_RIGHT_Y, -1.0))
		"aim_down":
			out.append(_joy_axis_event(JOY_AXIS_RIGHT_Y, 1.0))
	return out


func _add_gamepad_events_to_action(action_name: String) -> void:
	apply_gamepad_binding_to_input_map(action_name)


## Detección automática del dispositivo activo (teclado/ratón <-> mando)
func _input(event: InputEvent) -> void:
	var new_device: int = active_input_device
	if event is InputEventJoypadButton:
		new_device = DEVICE_GAMEPAD
	elif event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) > gamepad_deadzone:
			new_device = DEVICE_GAMEPAD
	elif event is InputEventKey or event is InputEventMouseButton:
		new_device = DEVICE_KEYBOARD_MOUSE
	elif event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length_squared() > 1.0:
		new_device = DEVICE_KEYBOARD_MOUSE
	if new_device != active_input_device:
		active_input_device = new_device
		input_device_changed.emit(active_input_device)


func _on_joy_connection_changed(_device: int, connected: bool) -> void:
	gamepad_connected = not Input.get_connected_joypads().is_empty()
	if connected:
		active_input_device = DEVICE_GAMEPAD
		var scene: Node = get_tree().current_scene if get_tree() != null else null
		if scene != null and (get_tree().paused or scene.scene_file_path.contains("main_menu")):
			focus_first_button(scene)
	elif not gamepad_connected:
		active_input_device = DEVICE_KEYBOARD_MOUSE
	input_device_changed.emit(active_input_device)


## Da foco al primer botón visible y habilitado dentro de `root` (navegación por mando/teclado en menús).
func focus_first_button(root: Node) -> void:
	if root == null or not is_instance_valid(root):
		return
	var btn: Button = _find_first_focusable_button(root)
	if btn != null:
		btn.grab_focus.call_deferred()


func _find_first_focusable_button(node: Node) -> Button:
	if node is CanvasItem and not (node as CanvasItem).visible:
		return null
	if node is Button:
		var b: Button = node as Button
		if not b.disabled and b.focus_mode != Control.FOCUS_NONE and b.is_visible_in_tree():
			return b
	for c: Node in node.get_children():
		var found: Button = _find_first_focusable_button(c)
		if found != null:
			return found
	return null


## Vibración háptica sutil (respeta la opción de Vibración del mando)
func gamepad_rumble(weak: float, strong: float, duration: float) -> void:
	if not gamepad_vibration_enabled or active_input_device != DEVICE_GAMEPAD:
		return
	for dev_id: int in Input.get_connected_joypads():
		Input.start_joy_vibration(dev_id, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), duration)


func set_gamepad_deadzone(new_dz: float) -> void:
	ensure_keybinds_initialized()
	gamepad_deadzone = snappedf(clampf(new_dz, 0.10, 0.40), 0.05)
	for extra_action: String in ["move_left", "move_right", "move_up", "move_down", "aim_left", "aim_right", "aim_up", "aim_down"]:
		apply_gamepad_binding_to_input_map(extra_action)
	for gp_entry: Dictionary in GAMEPAD_REBINDABLE_ACTIONS:
		apply_gamepad_binding_to_input_map(str(gp_entry["action"]))
	save_controls_config()
	keybinds_changed.emit()


func set_gamepad_vibration_enabled(enabled: bool, preview_pulse: bool = false) -> void:
	ensure_keybinds_initialized()
	gamepad_vibration_enabled = enabled
	if not enabled:
		for dev_id: int in Input.get_connected_joypads():
			Input.stop_joy_vibration(dev_id)
	elif preview_pulse:
		for dev_id: int in Input.get_connected_joypads():
			Input.start_joy_vibration(dev_id, 0.35, 0.20, 0.12)
	save_controls_config()
	keybinds_changed.emit()


## Carga user://controls_config.cfg con perfiles aislados [keyboard_mouse], [gamepad] y [touch].
func load_controls_config() -> void:
	custom_keybinds.clear()
	custom_gamepad_binds.clear()

	var cfg: ConfigFile = ConfigFile.new()
	var loaded_ok: bool = (cfg.load(CONTROLS_CONFIG_PATH) == OK)
	var legacy_cfg: ConfigFile = ConfigFile.new()
	var legacy_ok: bool = (not loaded_ok) and (legacy_cfg.load(LEGACY_KEYBINDS_FILE_PATH) == OK)

	# 1. Perfil Teclado y Ratón
	for entry: Dictionary in REBINDABLE_ACTIONS:
		var act: String = str(entry["action"])
		var def_t: String = str(entry["type"])
		var def_c: int = int(entry["code"])
		if loaded_ok and cfg.has_section_key("keyboard_mouse", act + "_type") and cfg.has_section_key("keyboard_mouse", act + "_code"):
			var saved_t: String = str(cfg.get_value("keyboard_mouse", act + "_type", def_t))
			var saved_c: int = int(cfg.get_value("keyboard_mouse", act + "_code", def_c))
			var is_custom: bool = bool(cfg.get_value("keyboard_mouse", act + "_custom", (saved_t != def_t or saved_c != def_c)))
			custom_keybinds[act] = {"type": saved_t, "code": saved_c, "customized": is_custom}
		elif legacy_ok and legacy_cfg.has_section_key("keybinds", act + "_type") and legacy_cfg.has_section_key("keybinds", act + "_code"):
			var leg_t: String = str(legacy_cfg.get_value("keybinds", act + "_type", def_t))
			var leg_c: int = int(legacy_cfg.get_value("keybinds", act + "_code", def_c))
			var leg_custom: bool = bool(legacy_cfg.get_value("keybinds", act + "_custom", (leg_t != def_t or leg_c != def_c)))
			custom_keybinds[act] = {"type": leg_t, "code": leg_c, "customized": leg_custom}
		else:
			custom_keybinds[act] = {"type": def_t, "code": def_c, "customized": false}

	# 2. Perfil Mando (independiente) + Deadzone + Vibración
	if loaded_ok:
		gamepad_deadzone = clampf(float(cfg.get_value("gamepad", "deadzone", GAMEPAD_DEADZONE_MOVE)), 0.10, 0.40)
		gamepad_vibration_enabled = bool(cfg.get_value("gamepad", "vibration_enabled", true))
	else:
		gamepad_deadzone = GAMEPAD_DEADZONE_MOVE
		gamepad_vibration_enabled = true

	for gp_entry: Dictionary in GAMEPAD_REBINDABLE_ACTIONS:
		var gp_act: String = str(gp_entry["action"])
		var gp_def_t: String = str(gp_entry["type"])
		var gp_def_c: int = int(gp_entry["code"])
		var gp_def_s: float = float(gp_entry.get("axis_sign", 1.0))
		if loaded_ok and cfg.has_section_key("gamepad", gp_act + "_type") and cfg.has_section_key("gamepad", gp_act + "_code"):
			var gp_t: String = str(cfg.get_value("gamepad", gp_act + "_type", gp_def_t))
			var gp_c: int = int(cfg.get_value("gamepad", gp_act + "_code", gp_def_c))
			var gp_s: float = float(cfg.get_value("gamepad", gp_act + "_axis_sign", gp_def_s))
			var gp_custom: bool = bool(cfg.get_value("gamepad", gp_act + "_custom", (gp_t != gp_def_t or gp_c != gp_def_c)))
			custom_gamepad_binds[gp_act] = {"type": gp_t, "code": gp_c, "axis_sign": gp_s, "customized": gp_custom}
		else:
			custom_gamepad_binds[gp_act] = {"type": gp_def_t, "code": gp_def_c, "axis_sign": gp_def_s, "customized": false}

	# 3. Espacio reservado Táctil ([touch]) separado de teclado y mando
	if loaded_ok and cfg.has_section("touch"):
		custom_touch_config["enabled"] = bool(cfg.get_value("touch", "enabled", false))
		custom_touch_config["layout_preset"] = str(cfg.get_value("touch", "layout_preset", "default"))
		custom_touch_config["opacity"] = clampf(float(cfg.get_value("touch", "opacity", 0.85)), 0.20, 1.0)
		custom_touch_config["button_scale"] = clampf(float(cfg.get_value("touch", "button_scale", 1.0)), 0.50, 1.60)

	# Aplicar ambos perfiles al InputMap de forma aislada
	for entry_apply: Dictionary in REBINDABLE_ACTIONS:
		apply_km_binding_to_input_map(str(entry_apply["action"]))
	for extra_gp: String in ["move_left", "move_right", "move_up", "move_down", "aim_left", "aim_right", "aim_up", "aim_down"]:
		apply_gamepad_binding_to_input_map(extra_gp)
	for gp_apply: Dictionary in GAMEPAD_REBINDABLE_ACTIONS:
		apply_gamepad_binding_to_input_map(str(gp_apply["action"]))

	keybinds_initialized = true
	if not loaded_ok:
		save_controls_config()
	keybinds_changed.emit()


func load_keybinds_from_config() -> void:
	load_controls_config()


func save_controls_config() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	for entry: Dictionary in REBINDABLE_ACTIONS:
		var act: String = str(entry["action"])
		var kb: Dictionary = custom_keybinds.get(act, {}) as Dictionary
		if kb.is_empty():
			continue
		cfg.set_value("keyboard_mouse", act + "_type", str(kb.get("type", "key")))
		cfg.set_value("keyboard_mouse", act + "_code", int(kb.get("code", 0)))
		cfg.set_value("keyboard_mouse", act + "_custom", bool(kb.get("customized", false)))

	cfg.set_value("gamepad", "deadzone", gamepad_deadzone)
	cfg.set_value("gamepad", "vibration_enabled", gamepad_vibration_enabled)
	for gp_entry: Dictionary in GAMEPAD_REBINDABLE_ACTIONS:
		var gp_act: String = str(gp_entry["action"])
		var gp_b: Dictionary = custom_gamepad_binds.get(gp_act, {}) as Dictionary
		if gp_b.is_empty():
			continue
		cfg.set_value("gamepad", gp_act + "_type", str(gp_b.get("type", "joy_btn")))
		cfg.set_value("gamepad", gp_act + "_code", int(gp_b.get("code", 0)))
		cfg.set_value("gamepad", gp_act + "_axis_sign", float(gp_b.get("axis_sign", 1.0)))
		cfg.set_value("gamepad", gp_act + "_custom", bool(gp_b.get("customized", false)))

	cfg.set_value("touch", "enabled", bool(custom_touch_config.get("enabled", false)))
	cfg.set_value("touch", "layout_preset", str(custom_touch_config.get("layout_preset", "default")))
	cfg.set_value("touch", "opacity", float(custom_touch_config.get("opacity", 0.85)))
	cfg.set_value("touch", "button_scale", float(custom_touch_config.get("button_scale", 1.0)))

	cfg.save(CONTROLS_CONFIG_PATH)


func save_keybinds_to_config() -> void:
	save_controls_config()


## Reasigna ÚNICAMENTE el perfil de Teclado y Ratón sin tocar los botones del mando.
func set_action_binding_from_event(action_name: String, event: InputEvent) -> Dictionary:
	ensure_keybinds_initialized()
	var b_type: String = ""
	var b_code: int = 0
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		var kc: int = kev.keycode if kev.keycode != 0 else kev.physical_keycode
		if kc == 0:
			return {"ok": false, "conflicts": []}
		b_type = "key"
		b_code = kc
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		b_type = "mouse"
		b_code = int(mb.button_index)
	else:
		return {"ok": false, "conflicts": []}

	var def_entry: Dictionary = _get_rebind_action_def(action_name)
	var is_default_match: bool = (
		not def_entry.is_empty()
		and str(def_entry["type"]) == b_type
		and int(def_entry["code"]) == b_code
	)
	custom_keybinds[action_name] = {
		"type": b_type,
		"code": b_code,
		"customized": not is_default_match
	}
	apply_km_binding_to_input_map(action_name)
	save_controls_config()
	keybinds_changed.emit()

	var conflicts: Array[String] = find_conflicting_actions(action_name, b_type, b_code)
	return {
		"ok": true,
		"label": format_binding_label(b_type, b_code),
		"conflicts": conflicts
	}


## Reasigna ÚNICAMENTE el perfil de Mando (InputEventJoypadButton o gatillos L2/R2 con abs(axis_value) > 0.5) sin tocar teclado/ratón.
func set_gamepad_binding_from_event(action_name: String, event: InputEvent) -> Dictionary:
	ensure_keybinds_initialized()
	var g_type: String = ""
	var g_code: int = -1
	var g_sign: float = 1.0
	if event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		if not jb.pressed:
			return {"ok": false, "conflicts": []}
		g_type = "joy_btn"
		g_code = int(jb.button_index)
	elif event is InputEventJoypadMotion:
		var jm: InputEventJoypadMotion = event as InputEventJoypadMotion
		if absf(jm.axis_value) <= 0.5:
			return {"ok": false, "conflicts": []}
		if jm.axis != JOY_AXIS_TRIGGER_LEFT and jm.axis != JOY_AXIS_TRIGGER_RIGHT:
			return {"ok": false, "conflicts": []}
		g_type = "joy_axis"
		g_code = int(jm.axis)
		g_sign = 1.0 if jm.axis_value >= 0.0 else -1.0
	else:
		return {"ok": false, "conflicts": []}

	var gp_def: Dictionary = _get_gamepad_rebind_action_def(action_name)
	var is_def_match: bool = (
		not gp_def.is_empty()
		and str(gp_def["type"]) == g_type
		and int(gp_def["code"]) == g_code
	)
	custom_gamepad_binds[action_name] = {
		"type": g_type,
		"code": g_code,
		"axis_sign": g_sign,
		"customized": not is_def_match
	}
	apply_gamepad_binding_to_input_map(action_name)
	save_controls_config()
	keybinds_changed.emit()

	var conflicts: Array[String] = find_conflicting_gamepad_actions(action_name, g_type, g_code, g_sign)
	return {
		"ok": true,
		"label": format_gamepad_binding_label(g_type, g_code, g_sign),
		"conflicts": conflicts
	}


func reset_single_keybind_to_default(action_name: String) -> void:
	ensure_keybinds_initialized()
	var def_entry: Dictionary = _get_rebind_action_def(action_name)
	if def_entry.is_empty():
		return
	custom_keybinds[action_name] = {
		"type": str(def_entry["type"]),
		"code": int(def_entry["code"]),
		"customized": false
	}
	apply_km_binding_to_input_map(action_name)
	save_controls_config()
	keybinds_changed.emit()


func reset_single_gamepad_bind_to_default(action_name: String) -> void:
	ensure_keybinds_initialized()
	var gp_def: Dictionary = _get_gamepad_rebind_action_def(action_name)
	if gp_def.is_empty():
		return
	custom_gamepad_binds[action_name] = {
		"type": str(gp_def["type"]),
		"code": int(gp_def["code"]),
		"axis_sign": float(gp_def.get("axis_sign", 1.0)),
		"customized": false
	}
	apply_gamepad_binding_to_input_map(action_name)
	save_controls_config()
	keybinds_changed.emit()


## Restablece ÚNICAMENTE la pestaña Teclado y Ratón a sus valores originales (sin tocar el mando).
func reset_all_keybinds_to_defaults() -> void:
	ensure_keybinds_initialized()
	for entry: Dictionary in REBINDABLE_ACTIONS:
		var act: String = str(entry["action"])
		custom_keybinds[act] = {
			"type": str(entry["type"]),
			"code": int(entry["code"]),
			"customized": false
		}
		apply_km_binding_to_input_map(act)
	save_controls_config()
	keybinds_changed.emit()


## Restablece ÚNICAMENTE la pestaña Mando (botones, deadzone 0.20 y vibración activa) sin tocar teclado/ratón.
func reset_all_gamepad_binds_to_defaults() -> void:
	ensure_keybinds_initialized()
	gamepad_deadzone = GAMEPAD_DEADZONE_MOVE
	gamepad_vibration_enabled = true
	for gp_entry: Dictionary in GAMEPAD_REBINDABLE_ACTIONS:
		var gp_act: String = str(gp_entry["action"])
		custom_gamepad_binds[gp_act] = {
			"type": str(gp_entry["type"]),
			"code": int(gp_entry["code"]),
			"axis_sign": float(gp_entry.get("axis_sign", 1.0)),
			"customized": false
		}
		apply_gamepad_binding_to_input_map(gp_act)
	for extra_gp: String in ["move_left", "move_right", "move_up", "move_down", "aim_left", "aim_right", "aim_up", "aim_down"]:
		apply_gamepad_binding_to_input_map(extra_gp)
	save_controls_config()
	keybinds_changed.emit()


func find_conflicting_actions(action_name: String, bind_type: String, bind_code: int) -> Array[String]:
	var conflicts: Array[String] = []
	for entry: Dictionary in REBINDABLE_ACTIONS:
		var other_act: String = str(entry["action"])
		if other_act == action_name:
			continue
		var other_kb: Dictionary = custom_keybinds.get(other_act, {}) as Dictionary
		if str(other_kb.get("type", "")) == bind_type and int(other_kb.get("code", 0)) == bind_code:
			conflicts.append(str(entry["label"]))
	return conflicts


func find_conflicting_gamepad_actions(action_name: String, bind_type: String, bind_code: int, axis_sign: float = 1.0) -> Array[String]:
	var conflicts: Array[String] = []
	for gp_entry: Dictionary in GAMEPAD_REBINDABLE_ACTIONS:
		var other_act: String = str(gp_entry["action"])
		if other_act == action_name:
			continue
		var other_gp: Dictionary = custom_gamepad_binds.get(other_act, {}) as Dictionary
		if str(other_gp.get("type", "")) == bind_type and int(other_gp.get("code", -1)) == bind_code:
			if bind_type != "joy_axis" or signf(float(other_gp.get("axis_sign", 1.0))) == signf(axis_sign):
				conflicts.append(str(gp_entry["label"]))
	return conflicts


func get_all_binding_conflicts() -> Dictionary:
	ensure_keybinds_initialized()
	var result: Dictionary = {}
	for entry: Dictionary in REBINDABLE_ACTIONS:
		var act: String = str(entry["action"])
		var kb: Dictionary = custom_keybinds.get(act, {}) as Dictionary
		var b_type: String = str(kb.get("type", "key"))
		var b_code: int = int(kb.get("code", 0))
		var confs: Array[String] = find_conflicting_actions(act, b_type, b_code)
		if not confs.is_empty():
			result[act] = confs
	return result


func get_all_gamepad_binding_conflicts() -> Dictionary:
	ensure_keybinds_initialized()
	var result: Dictionary = {}
	for gp_entry: Dictionary in GAMEPAD_REBINDABLE_ACTIONS:
		var gp_act: String = str(gp_entry["action"])
		var gp: Dictionary = custom_gamepad_binds.get(gp_act, {}) as Dictionary
		var g_type: String = str(gp.get("type", "joy_btn"))
		var g_code: int = int(gp.get("code", -1))
		var g_sign: float = float(gp.get("axis_sign", 1.0))
		var confs: Array[String] = find_conflicting_gamepad_actions(gp_act, g_type, g_code, g_sign)
		if not confs.is_empty():
			result[gp_act] = confs
	return result


func format_binding_label(bind_type: String, bind_code: int) -> String:
	if bind_type == "mouse":
		match bind_code:
			MOUSE_BUTTON_LEFT:
				return "Clic Izq."
			MOUSE_BUTTON_RIGHT:
				return "Clic Der."
			MOUSE_BUTTON_MIDDLE:
				return "Clic Medio"
			MOUSE_BUTTON_XBUTTON1:
				return "Ratón 4"
			MOUSE_BUTTON_XBUTTON2:
				return "Ratón 5"
			_:
				return "Ratón %d" % bind_code
	match bind_code:
		KEY_ESCAPE:
			return "ESC"
		KEY_SPACE:
			return "Espacio"
		KEY_SHIFT:
			return "Shift"
		KEY_CTRL:
			return "Ctrl"
		KEY_ALT:
			return "Alt"
		KEY_BACKSPACE:
			return "Retroceso"
		KEY_TAB:
			return "Tab"
		KEY_ENTER, KEY_KP_ENTER:
			return "Enter"
		KEY_UP:
			return "Flecha Arriba"
		KEY_DOWN:
			return "Flecha Abajo"
		KEY_LEFT:
			return "Flecha Izq."
		KEY_RIGHT:
			return "Flecha Der."
		_:
			var k_str: String = OS.get_keycode_string(bind_code as Key)
			return k_str if not k_str.is_empty() else ("Tecla %d" % bind_code)


func format_gamepad_binding_label(bind_type: String, bind_code: int, axis_sign: float = 1.0) -> String:
	if bind_type == "joy_axis":
		match bind_code:
			JOY_AXIS_TRIGGER_LEFT:
				return "LT / L2"
			JOY_AXIS_TRIGGER_RIGHT:
				return "RT / R2"
			_:
				return "Eje %d%s" % [bind_code, "+" if axis_sign >= 0.0 else "-"]
	match bind_code:
		JOY_BUTTON_A:
			return "A / ✕"
		JOY_BUTTON_B:
			return "B / ○"
		JOY_BUTTON_X:
			return "X / □"
		JOY_BUTTON_Y:
			return "Y / △"
		JOY_BUTTON_LEFT_SHOULDER:
			return "LB / L1"
		JOY_BUTTON_RIGHT_SHOULDER:
			return "RB / R1"
		JOY_BUTTON_LEFT_STICK:
			return "L3 (Stick Izq.)"
		JOY_BUTTON_RIGHT_STICK:
			return "R3 (Stick Der.)"
		JOY_BUTTON_BACK:
			return "Select / View"
		JOY_BUTTON_START:
			return "Start / Menu"
		JOY_BUTTON_DPAD_UP:
			return "Cruceta Arriba"
		JOY_BUTTON_DPAD_DOWN:
			return "Cruceta Abajo"
		JOY_BUTTON_DPAD_LEFT:
			return "Cruceta Izq."
		JOY_BUTTON_DPAD_RIGHT:
			return "Cruceta Der."
		_:
			return "Botón %d" % bind_code


func get_action_binding_display(action_name: String) -> String:
	ensure_keybinds_initialized()
	var kb: Dictionary = custom_keybinds.get(action_name, {}) as Dictionary
	if kb.is_empty():
		return get_keybinding_label(action_name)
	return format_binding_label(str(kb.get("type", "key")), int(kb.get("code", 0)))


func get_gamepad_binding_display(action_name: String) -> String:
	ensure_keybinds_initialized()
	var gp: Dictionary = custom_gamepad_binds.get(action_name, {}) as Dictionary
	if gp.is_empty():
		return "—"
	return format_gamepad_binding_label(str(gp.get("type", "joy_btn")), int(gp.get("code", 0)), float(gp.get("axis_sign", 1.0)))


func set_keybinding(action_name: String, keycode: Key) -> void:
	keybindings[action_name] = keycode
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	else:
		var existing: Array[InputEvent] = InputMap.action_get_events(action_name).duplicate()
		for ev_old: InputEvent in existing:
			if _is_km_event(ev_old):
				InputMap.action_erase_event(action_name, ev_old)
	var ev: InputEventKey = InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	InputMap.action_add_event(action_name, ev)


func get_keybinding_label(action_name: String) -> String:
	if custom_keybinds.has(action_name):
		return get_action_binding_display(action_name)
	var kc: Key = int(keybindings.get(action_name, KEY_M)) as Key
	return OS.get_keycode_string(kc)


func get_entity_rank(entity_key: String) -> String:
	return str(ENTITY_RANKS.get(entity_key.to_lower(), "Normal"))


func register_room_slime_fusion(coords: Vector2i, involved_types: Array) -> void:
	if not room_slime_fusions.has(coords):
		room_slime_fusions[coords] = []
	var arr: Array = room_slime_fusions[coords] as Array
	arr.append({
		"types": involved_types.duplicate(),
		"floor": current_floor,
		"timestamp": Time.get_ticks_msec()
	})


func get_floor_info(floor_num: int) -> Dictionary:
	var clamped_f: int = clampi(floor_num, 1, MAX_FLOORS)
	return FLOOR_CONFIG.get(clamped_f, FLOOR_CONFIG[1]) as Dictionary


func get_scene_path_for_floor(floor_num: int) -> String:
	var candidate_path: String = str(get_floor_info(floor_num).get("scene_path", "res://scenes/dungeon_floor.tscn"))
	if ResourceLoader.exists(candidate_path):
		return candidate_path
	return "res://scenes/dungeon_floor.tscn"


func is_fixed_floor(floor_num: int = -1) -> bool:
	var f: int = current_floor if floor_num < 0 else floor_num
	var info: Dictionary = get_floor_info(f)
	if not bool(info.get("is_fixed", false)):
		return false
	var fixed_path: String = str(info.get("scene_path", ""))
	return not fixed_path.is_empty() and ResourceLoader.exists(fixed_path)


## Pregenera los 3 laberintos base (Pisos 1, 2 y 3) usando exactamente la misma lógica sin duplicar código.
## El Piso 4 (Plasma) es una escena fija y no requiere laberinto procedural.
func pregenerate_all_floors() -> void:
	pregenerated_floors.clear()
	for f in range(1, 4):
		generate_floor()
		pregenerated_floors[f] = {
			"dungeon_map": dungeon_map.duplicate(true),
			"discovered_corridors": discovered_corridors.duplicate(true),
			"overpass_links": overpass_links.duplicate(true),
			"boss_room_coords": boss_room_coords,
			"chill_rooms_coords": chill_rooms_coords.duplicate(),
			"trap_rooms_coords": trap_rooms_coords.duplicate()
		}
	load_floor_data(clampi(current_floor, 1, MAX_FLOORS))


## Carga los datos pregenerados del piso indicado (1..4) en el estado activo.
func load_floor_data(floor_num: int) -> void:
	var target_floor: int = clampi(floor_num, 1, MAX_FLOORS)
	current_floor = target_floor
	is_room_in_lockdown = false
	in_rey_slime_special_room = false
	has_active_chill_checkpoint = false
	pending_new_room_heal = false
	plasma_absorbed_this_floor = false

	if is_fixed_floor(target_floor):
		current_room_coords = START_COORDS
		checkpoint_coords = START_COORDS
		checkpoint_world_pos = Vector2.ZERO
		player_world_pos = Vector2.ZERO
		overpass_links.clear()
		map_updated.emit()
		return

	if not pregenerated_floors.has(target_floor):
		generate_floor()
		pregenerated_floors[target_floor] = {
			"dungeon_map": dungeon_map.duplicate(true),
			"discovered_corridors": discovered_corridors.duplicate(true),
			"overpass_links": overpass_links.duplicate(true),
			"boss_room_coords": boss_room_coords,
			"chill_rooms_coords": chill_rooms_coords.duplicate(),
			"trap_rooms_coords": trap_rooms_coords.duplicate()
		}

	var cached: Dictionary = pregenerated_floors[target_floor] as Dictionary
	dungeon_map = cached["dungeon_map"] as Dictionary
	discovered_corridors = cached["discovered_corridors"] as Dictionary
	overpass_links.assign(cached.get("overpass_links", []) as Array)
	boss_room_coords = cached["boss_room_coords"] as Vector2i
	chill_rooms_coords.assign(cached["chill_rooms_coords"] as Array)
	trap_rooms_coords.assign(cached["trap_rooms_coords"] as Array)

	current_room_coords = START_COORDS
	checkpoint_coords = START_COORDS
	checkpoint_world_pos = Vector2.ZERO
	player_world_pos = Vector2.ZERO
	map_updated.emit()


## Teletransporte directo a cualquiera de los 4 pisos (usado por el menú Debug F2).
func teleport_to_floor(floor_num: int, spawn_at_boss: bool = false) -> String:
	var target_floor: int = clampi(floor_num, 1, MAX_FLOORS)
	pending_level_up_notification = false
	pending_spawn_at_boss = spawn_at_boss

	if target_floor >= 2:
		if player_max_hp < 60.0:
			player_max_hp = 60.0
			player_hp = player_max_hp
		if player_basic_damage < 16.0:
			player_basic_damage = 16.0
		if player_black_flash_damage < 28.0:
			player_black_flash_damage = 28.0
		if player_max_dashes < 3:
			player_max_dashes = 3
		if not black_flash_evolved:
			black_flash_evolved = true
			if not ("DESTELLO NEGRO EVOLUCIONADO" in unlocked_abilities):
				unlocked_abilities.append("DESTELLO NEGRO EVOLUCIONADO")
		attack_power_multiplier = player_basic_damage / 12.0
		progression_updated.emit()

	if pregenerated_floors.is_empty():
		pregenerate_all_floors()
	load_floor_data(target_floor)
	save_current_slot()
	return get_scene_path_for_floor(target_floor)


func teleport_to_floor_boss(floor_num: int) -> String:
	return teleport_to_floor(floor_num, true)


## Guarda el estado y posición exactos de Rym antes de fracturar la realidad hacia el plano 3D.
func prepare_3d_realm_entry(player: Node, scene_path: String = "") -> void:
	if player and is_instance_valid(player):
		save_player_state(player)
		if player is Node2D:
			return_from_3d_player_pos = (player as Node2D).global_position
	else:
		return_from_3d_player_pos = player_world_pos
	return_from_3d_room_coords = current_room_coords
	return_from_3d_scene_path = scene_path if not scene_path.is_empty() else get_scene_path_for_floor(current_floor)
	pending_return_from_3d = true
	save_current_slot()


func get_return_2d_scene_path() -> String:
	if not return_from_3d_scene_path.is_empty():
		return return_from_3d_scene_path
	return get_scene_path_for_floor(current_floor)


## Sincroniza daño recibido en entornos de prueba (Prueba 3D / Mapa de Pruebas) con la vida real de Rym
func apply_external_player_damage(amount: float) -> float:
	var dmg: float = maxf(0.0, amount)
	if dmg <= 0.0:
		return player_hp
	player_hp = clampf(player_hp - dmg, 0.0, player_max_hp)
	player_health_synced.emit(player_hp, player_max_hp)
	save_current_slot()
	return player_hp


func set_synced_player_health(new_hp: float) -> void:
	player_hp = clampf(new_hp, 0.0, player_max_hp)
	player_health_synced.emit(player_hp, player_max_hp)
	save_current_slot()


## Aplica una fase de evolución completa de Rym (Fase 1, Fase 2 o Fase 3) para el selector del menú F3
## sincronizando atributos, dashes, Destello Negro evolucionado, HUD y vida real sin duplicar nodos.
func apply_rym_evolution_phase(phase_num: int, player: Node) -> Dictionary:
	var p: int = clampi(phase_num, 1, 3)
	var hp_ratio: float = clampf(player_hp / maxf(1.0, player_max_hp), 0.0, 1.0)
	match p:
		1:
			player_max_hp = 40.0
			player_move_speed = 240.0
			player_max_stamina = 100.0
			player_max_dashes = 2
			player_basic_damage = 12.0
			player_black_flash_damage = 22.0
			black_flash_evolved = false
			unlocked_abilities.clear()
		2:
			player_max_hp = 60.0
			player_move_speed = 255.0
			player_max_stamina = 100.0
			player_max_dashes = 3
			player_basic_damage = 16.0
			player_black_flash_damage = 28.0
			black_flash_evolved = true
			if not ("DESTELLO NEGRO EVOLUCIONADO" in unlocked_abilities):
				unlocked_abilities.append("DESTELLO NEGRO EVOLUCIONADO")
		3:
			player_max_hp = 90.0
			player_move_speed = 312.0 # +30% sobre velocidad base (240 -> 312)
			player_max_stamina = 150.0 # +50 de estamina extra (100 -> 150)
			player_max_dashes = 4
			player_basic_damage = 24.0
			player_black_flash_damage = 42.0 # 1.50x equivalente al crecimiento del filo (28 -> 42)
			black_flash_evolved = true
			if not ("DESTELLO NEGRO EVOLUCIONADO" in unlocked_abilities):
				unlocked_abilities.append("DESTELLO NEGRO EVOLUCIONADO")

	attack_power_multiplier = player_basic_damage / 12.0
	player_hp = clampf(round(player_max_hp * hp_ratio), 1.0, player_max_hp)
	player_stamina = player_max_stamina

	if player != null and is_instance_valid(player):
		player.set("max_health", player_max_hp)
		player.set("current_health", player_hp)
		player.set("max_stamina", player_max_stamina)
		player.set("current_stamina", player_stamina)
		player.set("move_speed", player_move_speed)
		player.set("max_dashes", player_max_dashes)
		player.set("max_dash_charges", player_max_dashes)
		player.set("dash_charges", player_max_dashes)
		player.set("attack_damage", player_basic_damage)
		player.set("black_flash_damage", player_black_flash_damage)
		player.set("skill1_damage_per_tick", player_black_flash_damage)
		player.set("black_flash_evolved", black_flash_evolved)
		if player.has_signal("health_changed"):
			player.emit_signal("health_changed", player_hp, player_max_hp)
		if player.has_signal("stamina_changed"):
			player.emit_signal("stamina_changed", player_stamina, player_max_stamina)

	progression_updated.emit()
	player_health_synced.emit(player_hp, player_max_hp)
	save_current_slot()
	return {
		"phase": p,
		"max_hp": int(round(player_max_hp)),
		"hp": int(round(player_hp)),
		"dashes": player_max_dashes,
		"basic_dmg": int(round(player_basic_damage)),
		"bf_dmg": int(round(player_black_flash_damage)),
		"bf_evolved": black_flash_evolved
	}


## [DEBUG F4] Restablece las estadísticas de Rym a la línea base exacta previa al jefe del piso indicado
## para evitar duplicar bonos si se repite la simulación varias veces durante las pruebas.
func _apply_pre_boss_baseline_for_floor(boss_floor: int) -> void:
	var bf: int = clampi(boss_floor, 1, 3)
	match bf:
		1:
			player_max_hp = 40.0
			player_hp = 40.0
			player_move_speed = 240.0
			player_max_stamina = 100.0
			player_stamina = 100.0
			player_max_dashes = 2
			player_basic_damage = 12.0
			player_black_flash_damage = 22.0
			black_flash_evolved = false
			unlocked_abilities.clear()
		2:
			player_max_hp = 60.0
			player_hp = 60.0
			player_move_speed = 255.0
			player_max_stamina = 100.0
			player_stamina = 100.0
			player_max_dashes = 3
			player_basic_damage = 16.0
			player_black_flash_damage = 28.0
			black_flash_evolved = true
			unlocked_abilities.clear()
			unlocked_abilities.append("DESTELLO NEGRO EVOLUCIONADO")
		3:
			player_max_hp = 90.0
			player_hp = 90.0
			player_move_speed = 312.0
			player_max_stamina = 150.0
			player_stamina = 150.0
			player_max_dashes = 3
			player_basic_damage = 24.0
			player_black_flash_damage = 42.0
			black_flash_evolved = true
			unlocked_abilities.clear()
			unlocked_abilities.append("DESTELLO NEGRO EVOLUCIONADO")
			unlocked_abilities.append("REFLEJO DEL VACÍO EVOLUCIONADO")
	attack_power_multiplier = player_basic_damage / 12.0


## [DEBUG F4] Simula limpiamente la derrota del jefe de `defeated_boss_floor` (1, 2 o 3):
## - Normaliza primero a la línea base previa a ese jefe para no acumular/duplicar bonos al reintentar.
## - Ejecuta apply_plasma_absorption(player) y prepara la notificación del sistema + pantalla de evolución.
## - Si `advance_floor_scene` es true, prepara la transición al piso siguiente y devuelve la ruta de escena.
func simulate_boss_defeat_progression(defeated_boss_floor: int, player: Node, advance_floor_scene: bool = false) -> Dictionary:
	var bf: int = clampi(defeated_boss_floor, 1, 3)
	var saved_floor: int = current_floor
	_apply_pre_boss_baseline_for_floor(bf)

	# Simulación limpia e idempotente (sin residuos de intentos previos)
	red_chambers_2_rounds_won = 0
	red_chambers_3_rounds_won = 0
	plasma_absorbed_this_floor = false
	current_floor = bf
	apply_plasma_absorption(player)

	var target_floor: int = clampi(bf + 1, 1, MAX_FLOORS)
	var next_scene_path: String = ""
	if advance_floor_scene:
		current_floor = target_floor
		level_up_stats["new_floor"] = current_floor
		pending_level_up_notification = true
		plasma_absorbed_this_floor = false
		has_active_chill_checkpoint = false
		pending_new_room_heal = false
		pending_spawn_at_boss = false
		if pregenerated_floors.is_empty():
			pregenerate_all_floors()
		load_floor_data(current_floor)
		save_checkpoint(START_COORDS)
		next_scene_path = get_scene_path_for_floor(current_floor)
	else:
		# Mantener la escena/piso actual, disparando igualmente el modal de mejoras y evolución aquí mismo
		current_floor = saved_floor
		level_up_stats["new_floor"] = target_floor
		pending_level_up_notification = true

	progression_updated.emit()
	player_health_synced.emit(player_hp, player_max_hp)
	save_current_slot()
	return {
		"defeated_boss_floor": bf,
		"target_floor": target_floor,
		"advance_scene": advance_floor_scene,
		"scene_path": next_scene_path,
		"stats": level_up_stats.duplicate()
	}


## [DEBUG F4] Restablece limpiamente a Rym a estadísticas base del Piso 1 para repetir pruebas desde cero.
func reset_player_to_floor1_baseline(player: Node) -> void:
	_apply_pre_boss_baseline_for_floor(1)
	plasma_absorbed_this_floor = false
	pending_level_up_notification = false
	red_chambers_2_rounds_won = 0
	red_chambers_3_rounds_won = 0
	if player != null and is_instance_valid(player):
		player.set("max_health", player_max_hp)
		player.set("current_health", player_hp)
		player.set("max_stamina", player_max_stamina)
		player.set("current_stamina", player_stamina)
		player.set("move_speed", player_move_speed)
		player.set("max_dashes", player_max_dashes)
		player.set("max_dash_charges", player_max_dashes)
		player.set("dash_charges", player_max_dashes)
		player.set("attack_damage", player_basic_damage)
		player.set("black_flash_damage", player_black_flash_damage)
		player.set("skill1_damage_per_tick", player_black_flash_damage)
		player.set("black_flash_evolved", black_flash_evolved)
		if player.has_signal("health_changed"):
			player.emit_signal("health_changed", player_hp, player_max_hp)
		if player.has_signal("stamina_changed"):
			player.emit_signal("stamina_changed", player_stamina, player_max_stamina)
		if player.has_method("_show_popup"):
			player.call("_show_popup", "[F4] RYM RESTABLECIDO A BASE PISO 1", Color(0.55, 0.92, 1.0))
	progression_updated.emit()
	player_health_synced.emit(player_hp, player_max_hp)
	save_current_slot()


func macro_to_world_center(coords: Vector2i) -> Vector2:
	var rel: Vector2i = coords - START_COORDS
	return Vector2(float(rel.x * MACRO_PITCH_TILES) * TILE_SIZE, float(rel.y * MACRO_PITCH_TILES) * TILE_SIZE)


func get_corridor_key(a: Vector2i, b: Vector2i) -> String:
	if a.x < b.x or (a.x == b.x and a.y <= b.y):
		return "%d,%d_%d,%d" % [a.x, a.y, b.x, b.y]
	return "%d,%d_%d,%d" % [b.x, b.y, a.x, a.y]


func mark_corridor_discovered(a: Vector2i, b: Vector2i) -> void:
	var k: String = get_corridor_key(a, b)
	if not discovered_corridors.get(k, false):
		discovered_corridors[k] = true
		map_updated.emit()


func is_corridor_discovered(a: Vector2i, b: Vector2i) -> bool:
	return bool(discovered_corridors.get(get_corridor_key(a, b), false))


func start_quick_play_session() -> void:
	discard_quick_play_session()
	is_quick_play_session = true
	active_slot_id = QUICK_PLAY_SLOT_ID
	active_world_name = "Partida Rápida (Temporal)"
	player_max_hp = 40.0
	player_hp = 40.0
	player_mananita = 0.0
	player_max_stamina = 100.0
	player_stamina = 100.0
	player_move_speed = 240.0
	player_max_dashes = 2
	player_attack_speed_multiplier = 2.0
	player_basic_damage = 12.0
	player_black_flash_damage = 22.0
	black_flash_evolved = false
	attack_power_multiplier = 1.0
	void_reflect_charges = 4
	unlocked_abilities.clear()
	latest_ability_notice = ""
	pending_spawn_at_boss = false
	pending_return_from_3d = false
	return_from_3d_scene_path = ""
	return_from_3d_room_coords = Vector2i(-999, -999)
	return_from_3d_player_pos = Vector2.ZERO
	current_floor = 1
	pending_new_room_heal = false
	pending_level_up_notification = false
	plasma_absorbed_this_floor = false
	pregenerate_all_floors()
	save_checkpoint(START_COORDS)


func discard_quick_play_session() -> void:
	is_quick_play_session = false
	active_slot_id = QUICK_PLAY_SLOT_ID
	active_world_name = "Expedición #1"
	unlocked_abilities.clear()
	latest_ability_notice = ""
	pending_spawn_at_boss = false
	pending_return_from_3d = false
	return_from_3d_scene_path = ""
	return_from_3d_room_coords = Vector2i(-999, -999)
	return_from_3d_player_pos = Vector2.ZERO
	pending_new_room_heal = false
	pending_level_up_notification = false
	plasma_absorbed_this_floor = false
	has_active_chill_checkpoint = false
	is_room_in_lockdown = false
	_delete_quick_play_temp_file()


func start_new_world(slot_id: int, world_name: String) -> void:
	is_quick_play_session = false
	_delete_quick_play_temp_file()
	active_slot_id = clampi(slot_id, 0, 2)
	active_world_name = world_name.strip_edges() if not world_name.strip_edges().is_empty() else ("Mundo #%d" % (active_slot_id + 1))
	player_max_hp = 40.0
	player_hp = 40.0
	player_mananita = 0.0
	player_max_stamina = 100.0
	player_stamina = 100.0
	player_move_speed = 240.0
	player_max_dashes = 2
	player_attack_speed_multiplier = 2.0
	player_basic_damage = 12.0
	player_black_flash_damage = 22.0
	black_flash_evolved = false
	attack_power_multiplier = 1.0
	void_reflect_charges = 4
	unlocked_abilities.clear()
	latest_ability_notice = ""
	pending_spawn_at_boss = false
	current_floor = 1
	pending_new_room_heal = false
	pending_level_up_notification = false
	plasma_absorbed_this_floor = false
	pregenerate_all_floors()
	save_checkpoint(START_COORDS)
	save_current_slot()


func load_world_slot(slot_id: int) -> bool:
	if slot_id < 0:
		return false
	is_quick_play_session = false
	_delete_quick_play_temp_file()
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(SAVE_FILE_PATH) != OK:
		return false
	var sec: String = "slot_%d" % slot_id
	if not cfg.has_section(sec):
		return false

	active_slot_id = slot_id
	active_world_name = str(cfg.get_value(sec, "world_name", "Mundo #%d" % (slot_id + 1)))
	current_floor = clampi(int(cfg.get_value(sec, "current_floor", 1)), 1, MAX_FLOORS)
	var raw_max: float = float(cfg.get_value(sec, "player_max_hp", 40.0))
	if raw_max < 40.0:
		raw_max = 40.0
	player_max_hp = clampf(raw_max, 40.0, 120.0)
	var raw_cur: float = float(cfg.get_value(sec, "player_hp", 40.0))
	if raw_cur <= 20.0 and float(cfg.get_value(sec, "player_max_hp", 40.0)) <= 20.0:
		raw_cur *= 2.0
	player_hp = clampf(raw_cur, 1.0, player_max_hp)
	player_mananita = float(cfg.get_value(sec, "player_mananita", 0.0))
	player_move_speed = float(cfg.get_value(sec, "player_move_speed", 240.0))
	var default_dashes: int = 3 if current_floor >= 2 else 2
	player_max_dashes = maxi(2, int(cfg.get_value(sec, "player_max_dashes", default_dashes)))
	player_attack_speed_multiplier = 2.0
	var default_basic: float = 24.0 if current_floor >= 3 else (16.0 if current_floor >= 2 else 12.0)
	var default_bf: float = 42.0 if current_floor >= 3 else (28.0 if current_floor >= 2 else 22.0)
	var default_stamina: float = 150.0 if current_floor >= 3 else 100.0
	player_basic_damage = maxf(12.0, float(cfg.get_value(sec, "player_basic_damage", default_basic)))
	player_black_flash_damage = maxf(22.0, float(cfg.get_value(sec, "player_black_flash_damage", default_bf)))
	black_flash_evolved = bool(cfg.get_value(sec, "black_flash_evolved", current_floor >= 2))
	attack_power_multiplier = player_basic_damage / 12.0
	player_max_stamina = maxf(100.0, float(cfg.get_value(sec, "player_max_stamina", default_stamina)))
	player_stamina = player_max_stamina
	void_reflect_charges = int(cfg.get_value(sec, "void_reflect_charges", 4))
	unlocked_abilities.clear()
	if black_flash_evolved:
		unlocked_abilities.append("DESTELLO NEGRO EVOLUCIONADO")
	latest_ability_notice = ""
	pending_spawn_at_boss = false
	pending_new_room_heal = false
	pending_level_up_notification = false
	plasma_absorbed_this_floor = false
	red_chambers_2_rounds_won = int(cfg.get_value(sec, "red_chambers_2_rounds_won", 0))
	red_chambers_3_rounds_won = int(cfg.get_value(sec, "red_chambers_3_rounds_won", 0))
	if pregenerated_floors.is_empty():
		pregenerate_all_floors()
	load_floor_data(current_floor)
	save_checkpoint(START_COORDS)
	return true


func save_current_slot() -> void:
	# Partida Rápida es temporal y aislada: nunca escribe ni sobrescribe las ranuras guardadas (slot_0..slot_2)
	if is_quick_play_session or active_slot_id < 0:
		return
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(SAVE_FILE_PATH)
	var sec: String = "slot_%d" % active_slot_id
	cfg.set_value(sec, "world_name", active_world_name)
	cfg.set_value(sec, "current_floor", current_floor)
	cfg.set_value(sec, "player_max_hp", player_max_hp)
	cfg.set_value(sec, "player_hp", clampf(player_hp, 1.0, player_max_hp))
	cfg.set_value(sec, "player_mananita", player_mananita)
	cfg.set_value(sec, "player_max_stamina", player_max_stamina)
	cfg.set_value(sec, "player_move_speed", player_move_speed)
	cfg.set_value(sec, "player_max_dashes", player_max_dashes)
	cfg.set_value(sec, "player_basic_damage", player_basic_damage)
	cfg.set_value(sec, "player_black_flash_damage", player_black_flash_damage)
	cfg.set_value(sec, "black_flash_evolved", black_flash_evolved)
	cfg.set_value(sec, "attack_power_multiplier", attack_power_multiplier)
	cfg.set_value(sec, "void_reflect_charges", void_reflect_charges)
	cfg.set_value(sec, "red_chambers_2_rounds_won", red_chambers_2_rounds_won)
	cfg.set_value(sec, "red_chambers_3_rounds_won", red_chambers_3_rounds_won)
	cfg.set_value(sec, "saved_at", Time.get_datetime_string_from_system(false, true))
	cfg.save(SAVE_FILE_PATH)


func delete_world_slot(slot_id: int) -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(SAVE_FILE_PATH) == OK:
		var sec: String = "slot_%d" % slot_id
		if cfg.has_section(sec):
			cfg.erase_section(sec)
			cfg.save(SAVE_FILE_PATH)


func get_all_slots_info() -> Array[Dictionary]:
	var cfg: ConfigFile = ConfigFile.new()
	var has_file: bool = (cfg.load(SAVE_FILE_PATH) == OK)
	var list: Array[Dictionary] = []
	for i in range(3):
		var sec: String = "slot_%d" % i
		if has_file and cfg.has_section(sec):
			var max_h: float = maxf(40.0, float(cfg.get_value(sec, "player_max_hp", 40.0)))
			var raw_hp: float = clampf(float(cfg.get_value(sec, "player_hp", 40.0)), 1.0, max_h)
			list.append({
				"slot_id": i,
				"exists": true,
				"world_name": str(cfg.get_value(sec, "world_name", "Mundo #%d" % (i + 1))),
				"current_floor": int(cfg.get_value(sec, "current_floor", 1)),
				"player_hp": int(round(raw_hp)),
				"player_max_hp": int(round(max_h)),
				"saved_at": str(cfg.get_value(sec, "saved_at", ""))
			})
		else:
			list.append({
				"slot_id": i,
				"exists": false,
				"world_name": "[ Ranura Vacía #%d ]" % (i + 1),
				"current_floor": 1,
				"player_hp": 40,
				"player_max_hp": 40,
				"saved_at": ""
			})
	return list


func save_checkpoint(coords: Vector2i) -> void:
	checkpoint_coords = coords
	checkpoint_world_pos = macro_to_world_center(coords)
	if coords != START_COORDS and dungeon_map.has(coords):
		if bool((dungeon_map[coords] as Dictionary).get("is_chill_room", false)):
			has_active_chill_checkpoint = true
	save_current_slot()


func has_chill_checkpoint_on_floor() -> bool:
	return has_active_chill_checkpoint and checkpoint_coords != START_COORDS and dungeon_map.has(checkpoint_coords)


## Registra la victoria de una cámara roja (2 o 3 rondas) sin otorgar vida directa.
## El bono acumulado se aplica al derrotar al jefe del piso y absorber el plasma/maná.
func register_red_chamber_victory(total_rounds: int) -> void:
	if total_rounds >= 3:
		red_chambers_3_rounds_won += 1
	else:
		red_chambers_2_rounds_won += 1
	red_chamber_victory_recorded.emit(total_rounds, red_chambers_2_rounds_won, red_chambers_3_rounds_won)
	save_current_slot()


## Variantes raras en mobs (1% x3 y 0.01% Dorada, acumulables).
## Excluye estrictamente a todos los jefes/minijefes y a El Serafín.
func roll_and_apply_rare_mob_variants(mob: Node, force_triple: bool = false, force_golden: bool = false) -> Dictionary:
	var result: Dictionary = {"is_triple": false, "is_golden": false}
	if mob == null or not is_instance_valid(mob):
		return result
	if mob.get_meta("rare_variants_rolled", false):
		return {
			"is_triple": bool(mob.get_meta("variant_triple_x3", false)),
			"is_golden": bool(mob.get_meta("variant_golden", false))
		}
	mob.set_meta("rare_variants_rolled", true)

	# Exclusión estricta de jefes, minijefes y El Serafín
	var rank_val = mob.get("entity_rank")
	var rank_str: String = str(rank_val) if rank_val != null else ""
	if (
		mob.is_in_group("boss")
		or mob.is_in_group("final_boss")
		or mob.is_in_group("rank_epico")
		or mob.is_in_group("rank_final_boss")
		or rank_str == "Épico"
		or rank_str == "Final boss"
	):
		return result

	var is_triple: bool = force_triple or (randf() < MOB_TRIPLE_VARIANT_CHANCE)
	var is_golden: bool = force_golden or (randf() < MOB_GOLDEN_VARIANT_CHANCE)
	result["is_triple"] = is_triple
	result["is_golden"] = is_golden
	if not is_triple and not is_golden:
		return result

	if is_triple:
		mob.set_meta("variant_triple_x3", true)
		mob.add_to_group("variant_triple_x3")
		# 1. Vida x3
		var mh = mob.get("max_health")
		if mh != null and float(mh) > 0.0:
			var new_mh: float = round(float(mh) * 3.0)
			mob.set("max_health", new_mh)
			mob.set("current_health", new_mh)
		# 2. Daño x3
		for dmg_prop: String in ["attack_damage", "melee_damage", "projectile_damage", "arrow_damage", "fragment_damage"]:
			var dv = mob.get(dmg_prop)
			if dv != null and float(dv) > 0.0:
				mob.set(dmg_prop, float(dv) * 3.0)
		# 3. Velocidad de ataque x3 (acortando intervalos de forma segura)
		for cd_prop: String in [
			"attack_interval", "attack_interval_normal", "attack_interval_close",
			"ranged_fire_interval", "melee_attack_interval", "attack_cooldown",
			"telegraph_duration", "melee_telegraph_duration", "hop_rest_time",
			"active_hop_rest_time", "bite_cooldown", "next_attack_interval"
		]:
			var cv = mob.get(cd_prop)
			if cv != null and float(cv) > 0.0:
				mob.set(cd_prop, maxf(0.18, float(cv) / 3.0))
		for child in mob.get_children():
			if child is Timer:
				var tm: Timer = child as Timer
				if tm.name.find("Attack") != -1 or tm.name.find("Cadence") != -1 or tm.name.find("Cooldown") != -1:
					tm.wait_time = maxf(0.25, tm.wait_time / 3.0)

	if is_golden:
		mob.set_meta("variant_golden", true)
		mob.add_to_group("variant_golden")

	var aura_script: GDScript = _load_script_if_exists(GOLDEN_VARIANT_AURA_SCRIPT_PATH)
	if aura_script != null:
		var aura: Node2D = Node2D.new()
		aura.set_script(aura_script)
		mob.add_child(aura)
		aura.call("configure_variant", is_triple, is_golden)

	rare_mob_variant_spawned.emit(mob, is_triple, is_golden)
	return result


## Absorción de Plasma al derrotar al Guardián del Piso:
## Suma al % fijo base de mejora los bonos acumulados de cámaras rojas ganadas (2 rondas y 3 rondas con 1.25x).
func apply_plasma_absorption(player: Node) -> void:
	if plasma_absorbed_this_floor:
		return
	plasma_absorbed_this_floor = true

	var wins_2r: int = red_chambers_2_rounds_won
	var wins_3r: int = red_chambers_3_rounds_won
	var bonus_2r_pct: float = float(wins_2r) * RED_CHAMBER_2R_BONUS_PCT
	var bonus_3r_pct: float = float(wins_3r) * (RED_CHAMBER_2R_BONUS_PCT * RED_CHAMBER_3R_MULT)
	var red_bonus_pct: float = bonus_2r_pct + bonus_3r_pct
	var total_pct: float = PLASMA_BASE_ATTR_PCT + red_bonus_pct
	var red_scale_factor: float = 1.0 + (red_bonus_pct / maxf(0.01, PLASMA_BASE_ATTR_PCT))

	var prev_hp: int = int(round(player_max_hp))
	var prev_vel: int = int(round(player_move_speed))
	var prev_stamina: int = int(round(player_max_stamina))
	var prev_basic: int = int(round(player_basic_damage))
	var prev_bf: int = int(round(player_black_flash_damage))
	var prev_dashes: int = player_max_dashes

	var hp_inc: int = 0
	var vel_inc: int = 0
	var vel_bonus_pct: int = 0
	var stamina_inc: int = 0
	var stamina_bonus_pct: int = 0
	var basic_inc: int = 0
	var bf_inc: int = 0

	if current_floor == 2:
		# Absorción de Plasma (Piso 2 -> Piso 3):
		# - HP Máximo: 90 HP base (+ bono extra de cámaras rojas si aplica)
		# - Filo de K-Setsúna: 24 de daño (+8 / 1.50x sobre 16 base)
		# - Destello Negro: 42 de daño (crecimiento equivalente 1.50x sobre 28 base)
		# - Velocidad Base: +30% extra (x 1.30)
		# - Estamina: +50 extra para un total de 150 (100 -> 150)
		var extra_red_factor: float = maxf(0.0, red_scale_factor - 1.0)
		var target_hp: float = maxf(90.0, round(90.0 + 30.0 * extra_red_factor))
		player_max_hp = maxf(player_max_hp + 1.0, target_hp)
		hp_inc = maxi(1, int(round(player_max_hp)) - prev_hp)
		player_hp = player_max_hp

		var target_vel: float = round(player_move_speed * 1.30)
		player_move_speed = maxf(player_move_speed + 10.0, target_vel)
		vel_inc = maxi(1, int(round(player_move_speed)) - prev_vel)
		vel_bonus_pct = 30

		var target_stamina: float = maxf(150.0, player_max_stamina + 50.0)
		stamina_inc = maxi(1, int(round(target_stamina)) - prev_stamina)
		stamina_bonus_pct = 50
		player_max_stamina = target_stamina
		player_stamina = player_max_stamina

		var target_basic: float = maxf(24.0, round(24.0 + 8.0 * extra_red_factor))
		player_basic_damage = maxf(player_basic_damage + 1.0, target_basic)
		basic_inc = maxi(1, int(round(player_basic_damage)) - prev_basic)

		var target_bf: float = maxf(42.0, round(42.0 + 14.0 * extra_red_factor))
		player_black_flash_damage = maxf(player_black_flash_damage + 1.0, target_bf)
		bf_inc = maxi(1, int(round(player_black_flash_damage)) - prev_bf)

		if player_max_dashes < 3:
			player_max_dashes = 3
		black_flash_evolved = true
		if not ("DESTELLO NEGRO EVOLUCIONADO" in unlocked_abilities):
			unlocked_abilities.append("DESTELLO NEGRO EVOLUCIONADO")
	else:
		var base_hp_inc: float = 20.0 if current_floor == 1 else maxf(10.0, player_max_hp * PLASMA_BASE_ATTR_PCT)
		hp_inc = maxi(1, int(round(base_hp_inc * red_scale_factor)))
		player_max_hp += float(hp_inc)
		player_hp = player_max_hp

		vel_inc = maxi(10, int(round(15.0 * (1.0 + red_bonus_pct))))
		player_move_speed += float(vel_inc)

		var base_basic_inc: float = maxf(4.0, player_basic_damage * PLASMA_BASE_ATTR_PCT)
		basic_inc = maxi(1, int(round(base_basic_inc * red_scale_factor)))
		player_basic_damage += float(basic_inc)

		var base_bf_inc: float = maxf(6.0, player_black_flash_damage * PLASMA_BASE_ATTR_PCT)
		bf_inc = maxi(1, int(round(base_bf_inc * red_scale_factor)))
		player_black_flash_damage += float(bf_inc)

	var new_basic: int = int(round(player_basic_damage))
	var new_bf: int = int(round(player_black_flash_damage))
	attack_power_multiplier = player_basic_damage / 12.0

	var unlocked_ability_str: String = ""
	if current_floor == 1:
		if player_max_dashes < 3:
			player_max_dashes = 3
		black_flash_evolved = true
		unlocked_ability_str = "DESTELLO NEGRO EVOLUCIONADO: Rompe bloques sólidos y empuja enemigos hacia donde apuntas"
		if not ("DESTELLO NEGRO EVOLUCIONADO" in unlocked_abilities):
			unlocked_abilities.append("DESTELLO NEGRO EVOLUCIONADO")
	elif current_floor == 2:
		unlocked_ability_str = "REFLEJO DEL VACÍO EVOLUCIONADO: Onda expansiva de empuje (+25%, 50% en jefes) + stun de 1.5s"
		if not ("REFLEJO DEL VACÍO EVOLUCIONADO" in unlocked_abilities):
			unlocked_abilities.append("REFLEJO DEL VACÍO EVOLUCIONADO")
	else:
		unlocked_ability_str = "RESONANCIA DE PLASMA PISO %d (+%d%% atributos | Cámaras rojas: %d×2R, %d×3R)" % [
			current_floor + 1,
			int(round(total_pct * 100.0)),
			wins_2r,
			wins_3r
		]

	latest_ability_notice = unlocked_ability_str

	level_up_stats = {
		"new_floor": current_floor + 1,
		"prev_hp": prev_hp,
		"hp_inc": hp_inc,
		"new_hp": int(round(player_max_hp)),
		"prev_vel": prev_vel,
		"vel_inc": vel_inc,
		"vel_bonus_pct": vel_bonus_pct,
		"new_vel": int(round(player_move_speed)),
		"prev_stamina": prev_stamina,
		"stamina_inc": stamina_inc,
		"stamina_bonus_pct": stamina_bonus_pct,
		"new_stamina": int(round(player_max_stamina)),
		"prev_basic_dmg": prev_basic,
		"basic_dmg_inc": basic_inc,
		"new_basic_dmg": new_basic,
		"prev_bf_dmg": prev_bf,
		"bf_dmg_inc": bf_inc,
		"new_bf_dmg": new_bf,
		"prev_dashes": prev_dashes,
		"new_dashes": player_max_dashes,
		"red_2r_wins": wins_2r,
		"red_3r_wins": wins_3r,
		"base_plasma_pct": int(round(PLASMA_BASE_ATTR_PCT * 100.0)),
		"red_bonus_pct": int(round(red_bonus_pct * 100.0)),
		"total_plasma_pct": int(round(total_pct * 100.0)),
		"unlocked_ability": unlocked_ability_str
	}

	# Consumir el acumulado de cámaras rojas del piso al absorber el plasma
	red_chambers_2_rounds_won = 0
	red_chambers_3_rounds_won = 0

	if player and is_instance_valid(player):
		player.set("max_health", player_max_hp)
		player.set("current_health", player_hp)
		player.set("max_stamina", player_max_stamina)
		player.set("current_stamina", player_stamina)
		player.set("move_speed", player_move_speed)
		player.set("max_dashes", player_max_dashes)
		player.set("max_dash_charges", player_max_dashes)
		player.set("dash_charges", player_max_dashes)
		player.set("attack_damage", player_basic_damage)
		player.set("black_flash_damage", player_black_flash_damage)
		player.set("skill1_damage_per_tick", player_black_flash_damage)
		player.set("black_flash_evolved", black_flash_evolved)
		if player.has_signal("health_changed"):
			player.emit_signal("health_changed", player_hp, player_max_hp)
		if player.has_signal("stamina_changed"):
			player.emit_signal("stamina_changed", player_stamina, player_max_stamina)
		if player.has_method("_show_popup"):
			player.call("_show_popup", "¡GUARDIÁN DERROTADO! PORTAL AL PISO %d ABIERTO" % (current_floor + 1), Color(1.0, 0.85, 0.25))
	progression_updated.emit()
	save_current_slot()


func reset_run() -> void:
	if is_fixed_floor():
		player_hp = player_max_hp
		player_stamina = player_max_stamina
		player_world_pos = Vector2.ZERO
		pending_new_room_heal = false
		map_updated.emit()
		return

	if dungeon_map.has(checkpoint_coords):
		player_hp = player_max_hp
		player_stamina = player_max_stamina
		current_room_coords = checkpoint_coords
		player_world_pos = macro_to_world_center(checkpoint_coords)
		pending_new_room_heal = false
		map_updated.emit()
		return

	player_max_hp = 40.0
	player_hp = player_max_hp
	player_mananita = 0.0
	player_max_stamina = 100.0
	player_stamina = player_max_stamina
	player_move_speed = 240.0
	player_max_dashes = 2
	player_basic_damage = 12.0
	player_black_flash_damage = 22.0
	black_flash_evolved = false
	attack_power_multiplier = 1.0
	void_reflect_charges = 4
	pending_new_room_heal = false
	pending_spawn_at_boss = false
	pregenerate_all_floors()


func advance_to_next_floor() -> void:
	if not plasma_absorbed_this_floor:
		apply_plasma_absorption(null)
	var prev_floor: int = current_floor
	current_floor = clampi(current_floor + 1, 1, MAX_FLOORS)
	if prev_floor == 1 and current_floor >= 2:
		if player_max_dashes < 3:
			player_max_dashes = 3
		black_flash_evolved = true
		level_up_stats["prev_dashes"] = 2
		level_up_stats["new_dashes"] = 3
		level_up_stats["unlocked_ability"] = "DESTELLO NEGRO EVOLUCIONADO: Rompe bloques sólidos y empuja enemigos hacia donde apuntas"
		latest_ability_notice = str(level_up_stats["unlocked_ability"])
	level_up_stats["new_floor"] = current_floor
	pending_level_up_notification = true
	plasma_absorbed_this_floor = false
	red_chambers_2_rounds_won = 0
	red_chambers_3_rounds_won = 0
	has_active_chill_checkpoint = false
	pending_new_room_heal = false
	load_floor_data(current_floor)
	save_checkpoint(START_COORDS)
	progression_updated.emit()
	floor_completed.emit(current_floor)


func save_player_state(player: Node) -> void:
	if player == null or not is_instance_valid(player):
		return
	player_max_hp = float(player.get("max_health"))
	player_hp = clampf(float(player.get("current_health")), 0.0, player_max_hp)
	player_mananita = clampf(float(player.get("current_mananita")), 0.0, float(player.get("max_mananita")))
	player_max_stamina = float(player.get("max_stamina"))
	player_stamina = clampf(float(player.get("current_stamina")), 0.0, player_max_stamina)
	if player is Node2D:
		player_world_pos = (player as Node2D).global_position


## Generador Procedural de Laberinto de Grutas con Elevaciones (35 a 45 Cámaras):
## - 1 Cámara 0 panorámica (42x24 tiles, 4 salidas obligatorias, nivel 0, sin enemigos)
## - 1 Cámara Colosal del Jefe (58x58 tiles, distancia >= 8, nivel 0)
## - 4 a 5 Salas Chill / Santuarios (separadas por >= 3 pasos)
## - 3 a 4 Salas Trampa / Emboscada de 2 oleadas
## - 26 a 35 Grutas Orgánicas con ramificaciones, hileras, bucles y pasarelas elevadas (elevation_level = 0 y 1)
func generate_floor() -> void:
	var target_total_rooms: int = randi_range(36, 44)
	var success: bool = false

	for _attempt in range(70):
		dungeon_map.clear()
		discovered_corridors.clear()
		overpass_links.clear()
		_create_room_node(START_COORDS)

		# 1. Crear obligatoriamente las 4 salidas de la Cámara 0 (N, S, E, W)
		var cardinal_roots: Dictionary = {}
		for d_key: String in ["N", "S", "E", "W"]:
			var n_pos: Vector2i = START_COORDS + (DIR_VECTORS[d_key] as Vector2i)
			_create_room_node(n_pos)
			_link_rooms(START_COORDS, n_pos, d_key)
			cardinal_roots[d_key] = n_pos

		var dirs: Array[String] = ["N", "S", "E", "W"]
		dirs.shuffle()
		var boss_dir: String = dirs[0]
		var branch_dir_1: String = dirs[1]
		var branch_dir_2: String = dirs[2]
		var branch_dir_3: String = dirs[3]

		# 2. Rama principal hacia la Cámara Colosal del Jefe (distancia entre 8 y 11)
		var target_boss_dist: int = randi_range(8, 11)
		var boss_end: Vector2i = _grow_tree_chain(
			cardinal_roots[boss_dir] as Vector2i,
			target_boss_dist - 1,
			boss_dir,
			Vector2i(-999, -999)
		)
		if boss_end == Vector2i(-999, -999):
			continue
		boss_room_coords = boss_end

		# 3. Crecer las otras 3 ramas principales con mayor extensión y hileras serpenteantes
		var _end1: Vector2i = _grow_tree_chain(cardinal_roots[branch_dir_1] as Vector2i, randi_range(6, 8), branch_dir_1, boss_room_coords)
		var _end2: Vector2i = _grow_tree_chain(cardinal_roots[branch_dir_2] as Vector2i, randi_range(6, 8), branch_dir_2, boss_room_coords)
		var _end3: Vector2i = _grow_tree_chain(cardinal_roots[branch_dir_3] as Vector2i, randi_range(5, 7), branch_dir_3, boss_room_coords)

		# 4. Expandir bifurcaciones y desvíos hasta alcanzar 35 a 45 cámaras sin encimamientos accidentales
		var guard: int = 0
		while dungeon_map.size() < target_total_rooms and guard < 360:
			guard += 1
			var keys: Array = dungeon_map.keys()
			var from_c: Vector2i = keys[randi() % keys.size()] as Vector2i
			if from_c == START_COORDS or from_c == boss_room_coords:
				continue
			_grow_tree_chain(from_c, randi_range(1, 3), "", boss_room_coords)

		# 5. Añadir 3 a 5 conexiones en bucle (loops) respetando distancia >= 7 al Jefe
		var loops_added: int = 0
		var all_coords: Array = dungeon_map.keys()
		all_coords.shuffle()
		for c_var in all_coords:
			if loops_added >= 5:
				break
			var c: Vector2i = c_var as Vector2i
			if c == boss_room_coords or c == START_COORDS:
				continue
			for d_key: String in ["E", "S"]:
				var n: Vector2i = c + (DIR_VECTORS[d_key] as Vector2i)
				if dungeon_map.has(n) and n != boss_room_coords and n != START_COORDS:
					var conns_c: Dictionary = (dungeon_map[c] as Dictionary)["connections"]
					if not bool(conns_c.get(d_key, false)):
						_link_rooms(c, n, d_key)
						_recalculate_bfs_distances()
						if int((dungeon_map[boss_room_coords] as Dictionary)["distance"]) < 7:
							_unlink_rooms(c, n, d_key)
							_recalculate_bfs_distances()
						else:
							loops_added += 1
							break

		_recalculate_bfs_distances()
		var final_boss_dist: int = int((dungeon_map[boss_room_coords] as Dictionary)["distance"])
		if dungeon_map.size() >= 35 and dungeon_map.size() <= 45 and final_boss_dist >= 7:
			success = true
			break

	if not success:
		_build_fallback_large_dungeon()

	# Asignar formas orgánicas de gruta y tipos base
	var shape_idx: int = 0
	for k: Vector2i in dungeon_map.keys():
		var r: Dictionary = dungeon_map[k]
		r["is_start"] = (k == START_COORDS)
		r["is_boss_room"] = false
		r["is_chill_room"] = false
		r["is_trap_room"] = false
		r["room_type"] = "NORMAL"
		r["elevation_level"] = 0
		r["visited"] = false
		r["discovered"] = false
		r["cleared"] = false

		if k == START_COORDS:
			r["room_shape"] = "START_PANORAMIC"
			r["size_tiles"] = Vector2i(42, 24) # 1344 x 768 px (proporción panorámica 16:9 a pantalla completa)
		else:
			var s_name: String = NORMAL_SHAPES[shape_idx % NORMAL_SHAPES.size()]
			shape_idx += 1
			r["room_shape"] = s_name
			r["size_tiles"] = _get_size_for_shape(s_name)

	# 1. Configurar Cámara 0 (Amarillo #FACC15, Nivel 0)
	var start_room: Dictionary = dungeon_map[START_COORDS]
	start_room["room_type"] = "START"
	start_room["elevation_level"] = 0
	start_room["visited"] = true
	start_room["discovered"] = true
	start_room["cleared"] = true

	# 2. Configurar ÚNICA Cámara Colosal del Jefe (58x58 tiles, distancia >= 7, Nivel 0)
	if int((dungeon_map[boss_room_coords] as Dictionary)["distance"]) < 7:
		var best_c: Vector2i = boss_room_coords
		var best_d: int = -1
		for k: Vector2i in dungeon_map.keys():
			var d: int = int((dungeon_map[k] as Dictionary)["distance"])
			if d > best_d:
				best_d = d
				best_c = k
		boss_room_coords = best_c

	var boss_room: Dictionary = dungeon_map[boss_room_coords]
	boss_room["is_boss_room"] = true
	boss_room["room_type"] = "BOSS"
	boss_room["room_shape"] = "BOSS_58X58"
	boss_room["size_tiles"] = Vector2i(58, 58)
	boss_room["elevation_level"] = 0

	# 3. Seleccionar 4 a 5 Salas Chill / Santuarios (Azul cian #38BDF8) con separación >= 3 pasos
	chill_rooms_coords.clear()
	var target_chills: int = randi_range(4, 5)
	var cand_keys: Array = dungeon_map.keys()
	cand_keys.shuffle()
	for cv in cand_keys:
		var c: Vector2i = cv as Vector2i
		if c == START_COORDS or c == boss_room_coords:
			continue
		var d: int = int((dungeon_map[c] as Dictionary)["distance"])
		if d < 2:
			continue
		var ok: bool = true
		for ex: Vector2i in chill_rooms_coords:
			if _get_graph_distance_between(c, ex) < 3:
				ok = false
				break
		if ok:
			_convert_room_to_chill(c)
			if chill_rooms_coords.size() >= target_chills:
				break

	# 4. Seleccionar 3 a 4 Salas Trampa / Emboscada (Rojo #EF4444) y asegurar Sala Chill 1-2 salas antes
	trap_rooms_coords.clear()
	var target_traps: int = randi_range(3, 4)
	for cv in cand_keys:
		var c: Vector2i = cv as Vector2i
		if c == START_COORDS or c == boss_room_coords or (c in chill_rooms_coords):
			continue
		var d: int = int((dungeon_map[c] as Dictionary)["distance"])
		if d >= 3 and d <= 10:
			var too_close_to_other_trap: bool = false
			for ex_trap: Vector2i in trap_rooms_coords:
				if _get_graph_distance_between(c, ex_trap) < 2:
					too_close_to_other_trap = true
					break
			if too_close_to_other_trap:
				continue
			trap_rooms_coords.append(c)
			var trap_room: Dictionary = dungeon_map[c]
			trap_room["is_trap_room"] = true
			trap_room["room_type"] = "TRAP"
			trap_room["room_shape"] = "TRAP_36X36"
			trap_room["size_tiles"] = Vector2i(36, 36)
			# Alternar y mezclar cámaras rojas de 2 y 3 rondas en cada piso
			trap_room["trap_total_rounds"] = 3 if (trap_rooms_coords.size() % 2 == 0) else 2
			if trap_rooms_coords.size() >= target_traps:
				break

	ensure_chill_before_trap_rooms()

	# 5. Asignar niveles de elevación (elevation_level = 0 y 1) y pasarelas superpuestas sin colisiones cruzadas
	_assign_grotto_elevations_and_overpasses()

	current_room_coords = START_COORDS
	checkpoint_coords = START_COORDS
	player_world_pos = Vector2.ZERO
	map_updated.emit()


## Asigna secciones elevadas (elevation_level = 1) y 1 a 3 puentes/pasarelas superpuestos (overpass_links)
## que cruzan limpiamente por encima de cámaras de nivel 0 sin bloquear ni colisionar entre alturas.
func _assign_grotto_elevations_and_overpasses() -> void:
	overpass_links.clear()
	var used_overpass_nodes: Dictionary = {}
	var all_keys: Array = dungeon_map.keys()
	all_keys.shuffle()

	for k_var in all_keys:
		if overpass_links.size() >= 3:
			break
		var a: Vector2i = k_var as Vector2i
		if a == START_COORDS or a == boss_room_coords or used_overpass_nodes.has(a):
			continue
		for d_key: String in ["E", "S"]:
			var step_v: Vector2i = DIR_VECTORS[d_key] as Vector2i
			var mid: Vector2i = a + step_v
			var b: Vector2i = a + step_v * 2
			if not dungeon_map.has(mid) or not dungeon_map.has(b):
				continue
			if mid == START_COORDS or mid == boss_room_coords or b == START_COORDS or b == boss_room_coords:
				continue
			if used_overpass_nodes.has(mid) or used_overpass_nodes.has(b):
				continue

			var room_a: Dictionary = dungeon_map[a]
			var room_mid: Dictionary = dungeon_map[mid]
			var room_b: Dictionary = dungeon_map[b]
			var opp_key: String = OPPOSITE_DIR[d_key]
			# Solo crear pasarela superpuesta si A y B NO tienen conexión directa a través de mid en esa dirección
			if bool((room_a["connections"] as Dictionary).get(d_key, false)):
				continue
			if bool((room_b["connections"] as Dictionary).get(opp_key, false)):
				continue
			if int(room_mid.get("elevation_level", 0)) != 0:
				continue

			# Elevar ambos extremos a nivel 1 y tender la pasarela elevada por encima de mid (nivel 0)
			room_a["elevation_level"] = 1
			room_b["elevation_level"] = 1
			room_mid["elevation_level"] = 0
			used_overpass_nodes[a] = true
			used_overpass_nodes[mid] = true
			used_overpass_nodes[b] = true
			overpass_links.append({
				"from": a,
				"to": b,
				"over": mid,
				"dir": d_key,
				"elevation_level": 1
			})
			break

	# Elevar adicionalmente 1 pequeña cresta contigua (3 a 5 grutas) si hay pocas salas en nivel 1
	var elev1_count: int = 0
	for k: Vector2i in dungeon_map.keys():
		if int((dungeon_map[k] as Dictionary).get("elevation_level", 0)) == 1:
			elev1_count += 1

	if elev1_count < 6:
		for k_var in all_keys:
			var seed_c: Vector2i = k_var as Vector2i
			if seed_c == START_COORDS or seed_c == boss_room_coords or used_overpass_nodes.has(seed_c):
				continue
			var r_seed: Dictionary = dungeon_map[seed_c]
			if int(r_seed.get("distance", 0)) < 3:
				continue
			r_seed["elevation_level"] = 1
			elev1_count += 1
			var conns: Dictionary = r_seed["connections"]
			for d_key: String in DIR_VECTORS.keys():
				if elev1_count >= 8:
					break
				if bool(conns.get(d_key, false)):
					var nb: Vector2i = seed_c + (DIR_VECTORS[d_key] as Vector2i)
					if dungeon_map.has(nb) and nb != START_COORDS and nb != boss_room_coords and not used_overpass_nodes.has(nb):
						(dungeon_map[nb] as Dictionary)["elevation_level"] = 1
						elev1_count += 1
			if elev1_count >= 7:
				break


func _convert_room_to_chill(c: Vector2i) -> void:
	if not dungeon_map.has(c) or c == START_COORDS or c == boss_room_coords:
		return
	var cr: Dictionary = dungeon_map[c]
	cr["is_chill_room"] = true
	cr["is_trap_room"] = false
	cr["is_boss_room"] = false
	cr["room_type"] = "CHILL"
	cr["room_shape"] = "CHILL_30X30"
	cr["size_tiles"] = Vector2i(30, 30)
	cr["cleared"] = true
	if not (c in chill_rooms_coords):
		chill_rooms_coords.append(c)


## Verifica el camino desde la Cámara 0 hacia cada Sala Trampa y garantiza que exista
## al menos una Sala Chill (Santuario) ubicada directamente entre 1 y 2 salas antes de entrar a la Sala Trampa.
func ensure_chill_before_trap_rooms() -> void:
	for trap_c: Vector2i in trap_rooms_coords:
		if not dungeon_map.has(trap_c):
			continue
		var path: Array[Vector2i] = get_path_from_start(trap_c)
		var n: int = path.size()
		if n < 2:
			continue

		var prev_candidates: Array[Vector2i] = []
		if n >= 2:
			prev_candidates.append(path[n - 2]) # 1 sala antes de la Sala Trampa
		if n >= 3:
			prev_candidates.append(path[n - 3]) # 2 salas antes de la Sala Trampa

		var already_has_chill: bool = false
		for pc: Vector2i in prev_candidates:
			if dungeon_map.has(pc) and bool((dungeon_map[pc] as Dictionary).get("is_chill_room", false)):
				already_has_chill = true
				break

		if not already_has_chill:
			for pc: Vector2i in prev_candidates:
				if pc != START_COORDS and pc != boss_room_coords and not (pc in trap_rooms_coords):
					_convert_room_to_chill(pc)
					break


## Devuelve el camino más corto de coordenadas desde START_COORDS hasta target_c
func get_path_from_start(target_c: Vector2i) -> Array[Vector2i]:
	if target_c == START_COORDS:
		return [START_COORDS]
	var parent_map: Dictionary = {}
	var visited: Dictionary = {START_COORDS: true}
	var queue: Array[Vector2i] = [START_COORDS]
	var found: bool = false

	while not queue.is_empty():
		var curr: Vector2i = queue.pop_front()
		if curr == target_c:
			found = true
			break
		if not dungeon_map.has(curr):
			continue
		var conns: Dictionary = (dungeon_map[curr] as Dictionary)["connections"]
		for d_key: String in DIR_VECTORS.keys():
			if bool(conns.get(d_key, false)):
				var nxt: Vector2i = curr + (DIR_VECTORS[d_key] as Vector2i)
				if dungeon_map.has(nxt) and not visited.has(nxt):
					visited[nxt] = true
					parent_map[nxt] = curr
					queue.append(nxt)

	var path: Array[Vector2i] = []
	if not found:
		return path
	var step: Vector2i = target_c
	while step != START_COORDS:
		path.push_front(step)
		step = parent_map[step] as Vector2i
	path.push_front(START_COORDS)
	return path


func _get_size_for_shape(shape_name: String) -> Vector2i:
	# Dimensiones de grutas orgánicas y cámaras ampliadas (garantizan margen para pasillos en 76 tiles)
	match shape_name:
		"GROTTO_CAVERN":
			return Vector2i(44, 40)
		"GROTTO_CRESCENT":
			return Vector2i(44, 42)
		"GROTTO_CROSS":
			return Vector2i(48, 46)
		"GROTTO_CHAMBER_H":
			return Vector2i(52, 32)
		"GROTTO_CHAMBER_V":
			return Vector2i(32, 52)
		"SQUARE_LARGE":
			return Vector2i(40, 40)
		"RECT_WIDE":
			return Vector2i(48, 30)
		"RECT_TALL":
			return Vector2i(30, 48)
		"L_SHAPE":
			return Vector2i(40, 40)
		"ELONGATED_H":
			return Vector2i(52, 26)
		"ELONGATED_V":
			return Vector2i(26, 52)
	return Vector2i(38, 38)


func _build_fallback_large_dungeon() -> void:
	dungeon_map.clear()
	discovered_corridors.clear()
	overpass_links.clear()
	_create_room_node(START_COORDS)

	for d_key: String in ["N", "S", "E", "W"]:
		var n_pos: Vector2i = START_COORDS + (DIR_VECTORS[d_key] as Vector2i)
		_create_room_node(n_pos)
		_link_rooms(START_COORDS, n_pos, d_key)

	# Rama Norte (9 pasos hasta Cámara del Jefe)
	var north_dirs: Array[String] = ["N", "E", "N", "W", "N", "E", "N", "N", "W"]
	var curr_n: Vector2i = START_COORDS + Vector2i(0, -1)
	for d_str in north_dirs:
		var nxt: Vector2i = curr_n + (DIR_VECTORS[d_str] as Vector2i)
		_create_room_node(nxt)
		_link_rooms(curr_n, nxt, d_str)
		curr_n = nxt
	boss_room_coords = curr_n

	# Rama Sur (8 salas)
	var south_dirs: Array[String] = ["S", "W", "S", "E", "S", "S", "W", "S"]
	var curr_s: Vector2i = START_COORDS + Vector2i(0, 1)
	for d_str in south_dirs:
		var nxt: Vector2i = curr_s + (DIR_VECTORS[d_str] as Vector2i)
		_create_room_node(nxt)
		_link_rooms(curr_s, nxt, d_str)
		curr_s = nxt

	# Rama Este (8 salas)
	var east_dirs: Array[String] = ["E", "S", "E", "N", "E", "E", "S", "E"]
	var curr_e: Vector2i = START_COORDS + Vector2i(1, 0)
	for d_str in east_dirs:
		var nxt: Vector2i = curr_e + (DIR_VECTORS[d_str] as Vector2i)
		_create_room_node(nxt)
		_link_rooms(curr_e, nxt, d_str)
		curr_e = nxt

	# Rama Oeste (8 salas)
	var west_dirs: Array[String] = ["W", "N", "W", "S", "W", "W", "N", "W"]
	var curr_w: Vector2i = START_COORDS + Vector2i(-1, 0)
	for d_str in west_dirs:
		var nxt: Vector2i = curr_w + (DIR_VECTORS[d_str] as Vector2i)
		_create_room_node(nxt)
		_link_rooms(curr_w, nxt, d_str)
		curr_w = nxt

	_recalculate_bfs_distances()


func _create_room_node(coords: Vector2i) -> void:
	dungeon_map[coords] = {
		"coords": coords,
		"distance": 0,
		"connections": {"N": false, "S": false, "E": false, "W": false},
		"visited": false,
		"discovered": false,
		"cleared": false,
		"is_start": coords == START_COORDS,
		"is_boss_room": false,
		"is_chill_room": false,
		"is_trap_room": false,
		"room_type": "NORMAL",
		"room_shape": "GROTTO_CAVERN",
		"size_tiles": Vector2i(44, 40),
		"elevation_level": 0,
		"l_cutout_corner": randi() % 4,
		"layout_seed": randi()
	}


func _link_rooms(a: Vector2i, b: Vector2i, dir_from_a: String) -> void:
	var room_a: Dictionary = dungeon_map[a]
	var room_b: Dictionary = dungeon_map[b]
	(room_a["connections"] as Dictionary)[dir_from_a] = true
	var opp: String = OPPOSITE_DIR[dir_from_a]
	(room_b["connections"] as Dictionary)[opp] = true


func _unlink_rooms(a: Vector2i, b: Vector2i, dir_from_a: String) -> void:
	var room_a: Dictionary = dungeon_map[a]
	var room_b: Dictionary = dungeon_map[b]
	(room_a["connections"] as Dictionary)[dir_from_a] = false
	var opp: String = OPPOSITE_DIR[dir_from_a]
	(room_b["connections"] as Dictionary)[opp] = false


func _recalculate_bfs_distances() -> void:
	for k: Vector2i in dungeon_map.keys():
		(dungeon_map[k] as Dictionary)["distance"] = 999

	var queue: Array[Vector2i] = [START_COORDS]
	(dungeon_map[START_COORDS] as Dictionary)["distance"] = 0

	while not queue.is_empty():
		var curr: Vector2i = queue.pop_front()
		var curr_room: Dictionary = dungeon_map[curr]
		var curr_d: int = int(curr_room["distance"])

		var conns: Dictionary = curr_room["connections"]
		for d_key: String in DIR_VECTORS.keys():
			if bool(conns[d_key]):
				var neighbor: Vector2i = curr + (DIR_VECTORS[d_key] as Vector2i)
				if dungeon_map.has(neighbor):
					var n_room: Dictionary = dungeon_map[neighbor]
					if int(n_room["distance"]) > curr_d + 1:
						n_room["distance"] = curr_d + 1
						queue.append(neighbor)


func _get_graph_distance_between(from_c: Vector2i, to_c: Vector2i) -> int:
	if from_c == to_c:
		return 0
	var visited_dist: Dictionary = {from_c: 0}
	var queue: Array[Vector2i] = [from_c]
	while not queue.is_empty():
		var curr: Vector2i = queue.pop_front()
		var d: int = int(visited_dist[curr])
		if curr == to_c:
			return d
		if not dungeon_map.has(curr):
			continue
		var conns: Dictionary = (dungeon_map[curr] as Dictionary)["connections"]
		for d_key: String in DIR_VECTORS.keys():
			if bool(conns.get(d_key, false)):
				var nxt: Vector2i = curr + (DIR_VECTORS[d_key] as Vector2i)
				if dungeon_map.has(nxt) and not visited_dist.has(nxt):
					visited_dist[nxt] = d + 1
					queue.append(nxt)
	return 999


func _grow_tree_chain(start_pos: Vector2i, steps: int, preferred_dir: String, forbidden_adj: Vector2i) -> Vector2i:
	var curr: Vector2i = start_pos
	var last_d: String = preferred_dir
	var straight_run: int = 0

	for _i in range(steps):
		var candidates: Array[String] = []
		for d_key: String in DIR_VECTORS.keys():
			if d_key == last_d and straight_run >= 2:
				continue
			var next_pos: Vector2i = curr + (DIR_VECTORS[d_key] as Vector2i)
			if not _is_in_bounds(next_pos) or dungeon_map.has(next_pos):
				continue
			if forbidden_adj != Vector2i(-999, -999) and _is_adjacent(next_pos, forbidden_adj):
				continue
			if _count_placed_neighbors(next_pos) == 1:
				candidates.append(d_key)

		if candidates.is_empty():
			return Vector2i(-999, -999)

		var chosen: String = candidates[randi() % candidates.size()]
		var next_coords: Vector2i = curr + (DIR_VECTORS[chosen] as Vector2i)
		_create_room_node(next_coords)
		_link_rooms(curr, next_coords, chosen)

		if chosen == last_d:
			straight_run += 1
		else:
			last_d = chosen
			straight_run = 1
		curr = next_coords

	return curr


func _is_in_bounds(c: Vector2i) -> bool:
	return c.x >= 1 and c.x < GRID_SIZE - 1 and c.y >= 1 and c.y < GRID_SIZE - 1


func _is_adjacent(a: Vector2i, b: Vector2i) -> bool:
	return absi(a.x - b.x) + absi(a.y - b.y) == 1


func _count_placed_neighbors(c: Vector2i) -> int:
	var count: int = 0
	for d_key: String in DIR_VECTORS.keys():
		var n: Vector2i = c + (DIR_VECTORS[d_key] as Vector2i)
		if dungeon_map.has(n):
			count += 1
	return count


func get_current_room_data() -> Dictionary:
	if not dungeon_map.has(current_room_coords):
		generate_floor()
	return dungeon_map[current_room_coords] as Dictionary


func mark_room_discovered(coords: Vector2i) -> bool:
	if not dungeon_map.has(coords):
		return false
	var room: Dictionary = dungeon_map[coords]
	var was_new: bool = not bool(room.get("discovered", false))
	room["discovered"] = true
	room["visited"] = true
	if was_new:
		map_updated.emit()
	return was_new


func mark_room_cleared(coords: Vector2i) -> void:
	if dungeon_map.has(coords):
		var room: Dictionary = dungeon_map[coords]
		room["cleared"] = true
		map_updated.emit()


func mark_current_room_cleared() -> void:
	mark_room_cleared(current_room_coords)


func toggle_debug_reveal_map() -> void:
	debug_reveal_map = not debug_reveal_map
	map_updated.emit()

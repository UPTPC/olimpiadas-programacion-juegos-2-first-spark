extends Node2D
class_name TestCombatArena

## Mapa Amplio de Pruebas de Combate y Mobs (Accesible desde F2 -> Mapa de Pruebas)
## - Arena despejada con cuadrícula métrica y anillos de referencia de rangos.
## - Tecla F3: abre/alterna el menú de spawn para invocar TODOS los mobs y jefes del juego
##   eligiendo entre IA ACTIVA o SIN IA (estáticos/pasivos para probar daño y rangos).
## - Barra de vida sincronizada en la parte inferior conectada directamente a la vida real de Rym.

signal mob_spawned(mob: Node, mob_id: String, ai_enabled: bool)
signal spawner_toggled(is_open: bool)
signal arena_cleared(removed_count: int)
signal rym_phase_changed(phase_num: int)

const ARENA_HALF_W: float = 1300.0
const ARENA_HALF_H: float = 950.0
const WALL_THICKNESS: float = 64.0

const DUMMY_MONITOR_SCRIPT: GDScript = preload("res://scripts/test_dummy_monitor.gd")

const ACARO_SCENE: PackedScene = preload("res://scenes/acaro_escoria.tscn")
const GOLEM_SCENE: PackedScene = preload("res://scenes/golem_solido.tscn")
const ESQUELETO_SCENE: PackedScene = preload("res://scenes/esqueleto_hierro.tscn")
const AVISPA_AIRE_SCENE: PackedScene = preload("res://scenes/avispa_aire.tscn")
const BURBUJA_PRESURIZADA_SCENE: PackedScene = preload("res://scenes/burbuja_presurizada.tscn")
const SLIME_LIQUIDO_SCENE: PackedScene = preload("res://scenes/slime_liquido.tscn")
const PUDDLE_LURKER_SCENE: PackedScene = preload("res://scenes/puddle_lurker.tscn")
const BLUE_LIQUID_MOB_SCENE: PackedScene = preload("res://scenes/blue_liquid_mob.tscn")
const SLOOG_SCENE: PackedScene = preload("res://scenes/sloog.tscn")
const NYX_SCENE: PackedScene = preload("res://scenes/nyx.tscn")
const GUARDIAN_PISO1_SCENE: PackedScene = preload("res://scenes/guardian_piso1.tscn")
const TULPA_PISO2_SCENE: PackedScene = preload("res://scenes/jefe_piso2_tulpa.tscn")
const JEFE_PISO3_AIRE_SCENE: PackedScene = preload("res://scenes/jefe_piso3_aire.tscn")
const REY_GOLEM_DUMMY_SCENE: PackedScene = preload("res://scenes/rey_golem_dummy.tscn")
const REY_SLIME_SCENE: PackedScene = preload("res://scenes/rey_slime.tscn")
const REY_SLIME_PIT_HELPER_SCRIPT: GDScript = preload("res://scripts/rey_slime_pit_helper.gd")
const EL_SERAFIN_SCENE: PackedScene = preload("res://scenes/el_serafin.tscn")

const MOB_CATALOG: Array[Dictionary] = [
	{"id": "acaro", "label": "Ácaro de Escoria", "rank": "Normal", "color": Color(0.84, 0.90, 0.98)},
	{"id": "slime_mana", "label": "Slime Drenaje Maná", "rank": "Normal", "color": Color(0.76, 0.56, 1.0)},
	{"id": "slime_poison", "label": "Slime de Veneno", "rank": "Normal", "color": Color(0.45, 0.98, 0.52)},
	{"id": "slime_slow", "label": "Slime Viscoso", "rank": "Normal", "color": Color(0.48, 0.88, 1.0)},
	{"id": "mini_slime", "label": "Mini-Slime (Aleatorio)", "rank": "Normal", "color": Color(0.72, 0.94, 1.0)},
	{"id": "slime_x3", "label": "Slime Mediano Variante x3", "rank": "Normal", "color": Color(0.86, 0.96, 0.66)},
	{"id": "slime_fusion_2_2", "label": "Slime Fusión (2+2 = 4 minis)", "rank": "Normal", "color": Color(0.78, 0.82, 1.0)},
	{"id": "slime_fusion_3_2", "label": "Slime Fusión (3+2 = 5 minis)", "rank": "Normal", "color": Color(0.88, 0.78, 1.0)},
	{"id": "giga_slime", "label": "Giga Slime (200 HP, Sala 6+)", "rank": "Especial", "color": Color(1.0, 0.88, 0.42)},
	{"id": "avispa_aire", "label": "Avispa de Aire (Piso 3)", "rank": "Normal", "color": Color(0.70, 0.98, 1.0)},
	{"id": "burbuja_presurizada", "label": "Burbuja Presurizada (Piso 3)", "rank": "Normal", "color": Color(0.62, 0.92, 1.0)},
	{"id": "charky", "label": "Charky (Charcos)", "rank": "Normal", "color": Color(0.42, 0.92, 0.98)},
	{"id": "lancero", "label": "Lancero Acústico", "rank": "Normal", "color": Color(0.38, 0.78, 1.0)},
	{"id": "nyx", "label": "Nyx (Piso 1)", "rank": "Raro", "color": Color(0.32, 1.0, 0.64)},
	{"id": "golem", "label": "Gólem Sólido", "rank": "Especial", "color": Color(1.0, 0.78, 0.36)},
	{"id": "esqueleto", "label": "Esqueleto de Hierro", "rank": "Especial", "color": Color(0.96, 0.82, 0.44)},
	{"id": "sloog", "label": "Sloog (100 HP)", "rank": "Especial", "color": Color(0.86, 0.68, 1.0)},
	{"id": "rey_golem", "label": "Rey Gólem (Jefe P1)", "rank": "Épico", "color": Color(1.0, 0.56, 0.28)},
	{"id": "tulpa_piso2", "label": "Tulpa Hidromorfa (Jefe P2)", "rank": "Épico", "color": Color(0.34, 0.88, 1.0)},
	{"id": "jefe_piso3_aire", "label": "Céfira — Aire/Viento (Jefa P3)", "rank": "Épico", "color": Color(0.56, 0.98, 0.96)},
	{"id": "minijefe_p3", "label": "Mini-Jefe Piso 3", "rank": "Épico", "color": Color(1.0, 0.48, 0.42)},
	{"id": "el_serafin", "label": "El Serafín", "rank": "Final boss", "color": Color(1.0, 0.38, 0.72)},
	{"id": "shadow_rey_golem", "label": "Shadow Rey Gólem (×3)", "rank": "Shadow ×3", "color": Color(1.0, 0.28, 0.36)},
	{"id": "shadow_tulpa", "label": "Shadow Acuarium / Tulpa (×3)", "rank": "Shadow ×3", "color": Color(0.22, 0.94, 1.0)},
	{"id": "shadow_cefira", "label": "Shadow Céfira (×3)", "rank": "Shadow ×3", "color": Color(0.88, 0.42, 1.0)},
	{"id": "trio_shadows_x3", "label": "★ Invocar Trío Shadows (×3 Simultáneos)", "rank": "Trío ×3", "color": Color(1.0, 0.76, 0.32)},
	{"id": "rey_slime", "label": "Invocar Rey Slime", "rank": "Jefe Secreto", "color": Color(0.12, 0.92, 1.0)},
	{"id": "slime_triple_x9", "label": "Slime Triple ×9 (3+3+3)", "rank": "Fusión ×9", "color": Color(0.58, 0.98, 0.88)}
]

var ai_enabled_for_spawn: bool = true
var active_rym_phase: int = 1
var spawned_mobs: Array[Node] = []
var test_shallow_pools: Array = []
var spawn_ring_counter: int = 0
var spawner_open: bool = false

# UI de Spawner (F3) y barra inferior de vida sincronizada
var spawner_layer: CanvasLayer = null
var spawner_panel: ColorRect = null
var ai_toggle_btn: Button = null
var rym_phase_btns: Array[Button] = []
var clear_mobs_btn: Button = null
var count_status_label: Label = null
var bottom_hp_label: Label = null
var bottom_hp_fill: ColorRect = null
var bottom_hp_flash_timer: float = 0.0
var rey_slime_pit_helper: Node2D = null

@onready var arena_floor: Node2D = $ArenaFloor
@onready var world_y_sort: Node2D = $WorldYSort
@onready var player: Player = $WorldYSort/Player
@onready var hud: HUD = $HUD


func _ready() -> void:
	GameState.is_room_in_lockdown = false
	_build_arena_geometry()
	_build_test_puddles()
	_build_spawner_and_bottom_hud()

	if player != null:
		player.global_position = Vector2(0.0, 120.0)
		player.set_elevation_level(0)
		player.bind_external_camera_controller(null)
		if player.camera != null:
			player.camera.enabled = true
			player.camera.zoom = Vector2(0.92, 0.92)
		if not player.health_changed.is_connected(_on_player_health_changed):
			player.health_changed.connect(_on_player_health_changed)

	if not GameState.player_health_synced.is_connected(_on_game_state_health_synced):
		GameState.player_health_synced.connect(_on_game_state_health_synced)

	if hud != null:
		var banner_txt: String = "MAPA DE PRUEBAS DE COMBATE  |  [F3] INVOCAR MOBS  |  [F2] DEBUG / REGRESO"
		if hud.has_method("set_room_banner"):
			hud.call("set_room_banner", banner_txt)
		else:
			var banner_lbl: Label = hud.get_node_or_null("RoomBannerLabel") as Label
			if banner_lbl != null:
				banner_lbl.text = banner_txt
		var map_root_node: Control = hud.get_node_or_null("MapRoot") as Control
		if map_root_node != null:
			map_root_node.visible = false

	_refresh_bottom_hp_bar(GameState.player_hp, GameState.player_max_hp)
	_refresh_spawner_status()
	_setup_rey_slime_pit_helper()
	queue_redraw()


func _exit_tree() -> void:
	GameState.in_rey_slime_special_room = false


func _setup_rey_slime_pit_helper() -> void:
	if rey_slime_pit_helper != null and is_instance_valid(rey_slime_pit_helper):
		rey_slime_pit_helper.queue_free()
	var banner_lbl: Label = hud.get_node_or_null("RoomBannerLabel") as Label if hud != null else null
	rey_slime_pit_helper = Node2D.new()
	rey_slime_pit_helper.name = "ReySlimePitHelperArena"
	rey_slime_pit_helper.set_script(REY_SLIME_PIT_HELPER_SCRIPT)
	add_child(rey_slime_pit_helper)
	rey_slime_pit_helper.call("setup_controller", arena_floor, world_y_sort, player, banner_lbl, null, null, true)
	rey_slime_pit_helper.connect("rey_slime_spawned", _on_pit_rey_slime_spawned)
	rey_slime_pit_helper.connect("returned_from_special_room", _on_returned_from_rey_slime_special_room)


func _on_pit_rey_slime_spawned(boss: Node2D, with_ai: bool) -> void:
	if boss == null or not is_instance_valid(boss):
		return
	if not (boss in spawned_mobs):
		spawned_mobs.append(boss)
	if boss.has_signal("slime_minion_summoned") and not boss.is_connected("slime_minion_summoned", _on_rey_slime_minion_summoned):
		boss.connect("slime_minion_summoned", _on_rey_slime_minion_summoned)
	if not with_ai:
		_disable_mob_ai(boss, "Rey Slime", "Jefe Secreto")
	_refresh_spawner_status()
	mob_spawned.emit(boss, "rey_slime", with_ai)


func _on_rey_slime_minion_summoned(minion: Node2D) -> void:
	if is_instance_valid(minion) and not (minion in spawned_mobs):
		spawned_mobs.append(minion)
		_refresh_spawner_status()


func _on_returned_from_rey_slime_special_room() -> void:
	if hud != null:
		var banner_txt: String = "MAPA DE PRUEBAS DE COMBATE  |  [F3] INVOCAR MOBS  |  [F2] DEBUG / REGRESO"
		var banner_lbl: Label = hud.get_node_or_null("RoomBannerLabel") as Label
		if banner_lbl != null:
			banner_lbl.text = banner_txt
	_refresh_spawner_status()


func _wire_slime_fusion_signals(slime_node: Node) -> void:
	if slime_node == null or not is_instance_valid(slime_node):
		return
	if slime_node.has_signal("rey_slime_ritual_triggered") and not slime_node.is_connected("rey_slime_ritual_triggered", _on_arena_rey_slime_fusion):
		slime_node.connect("rey_slime_ritual_triggered", _on_arena_rey_slime_fusion)
	if slime_node.has_signal("slime_fused") and not slime_node.is_connected("slime_fused", _on_arena_slime_fused):
		slime_node.connect("slime_fused", _on_arena_slime_fused)


func _on_arena_slime_fused(new_big: Node) -> void:
	if is_instance_valid(new_big):
		if not (new_big in spawned_mobs):
			spawned_mobs.append(new_big)
		_wire_slime_fusion_signals(new_big)
		_refresh_spawner_status()


func _on_arena_rey_slime_fusion(epicenter: Vector2, _triple_s: Node, _giga_s: Node) -> void:
	if rey_slime_pit_helper != null and is_instance_valid(rey_slime_pit_helper):
		_set_spawner_open(false)
		rey_slime_pit_helper.call("start_pitfall_sequence", epicenter, true)


func _input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	if spawner_open and event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B:
		get_viewport().set_input_as_handled()
		_set_spawner_open(false)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: int = event.keycode if event.keycode != 0 else event.physical_keycode
		if kc == KEY_F3:
			get_viewport().set_input_as_handled()
			_toggle_spawner_modal()
			return
		if spawner_open and kc == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_set_spawner_open(false)
			return


func _physics_process(delta: float) -> void:
	if bottom_hp_flash_timer > 0.0:
		bottom_hp_flash_timer = maxf(0.0, bottom_hp_flash_timer - delta)
		if bottom_hp_fill != null:
			bottom_hp_fill.color = Color(1.0, 0.55, 0.62, 1.0) if bottom_hp_flash_timer > 0.0 else Color(0.92, 0.16, 0.30, 1.0)

	# Limpiar referencias a enemigos eliminados
	var changed: bool = false
	for i in range(spawned_mobs.size() - 1, -1, -1):
		var m: Node = spawned_mobs[i]
		if not is_instance_valid(m) or m.is_queued_for_deletion():
			spawned_mobs.remove_at(i)
			changed = true
	if changed:
		_refresh_spawner_status()


func _build_arena_geometry() -> void:
	var walls_cfg: Array[Dictionary] = [
		{"pos": Vector2(0.0, -ARENA_HALF_H - WALL_THICKNESS * 0.5), "size": Vector2(ARENA_HALF_W * 2.0 + WALL_THICKNESS * 2.0, WALL_THICKNESS)},
		{"pos": Vector2(0.0, ARENA_HALF_H + WALL_THICKNESS * 0.5), "size": Vector2(ARENA_HALF_W * 2.0 + WALL_THICKNESS * 2.0, WALL_THICKNESS)},
		{"pos": Vector2(-ARENA_HALF_W - WALL_THICKNESS * 0.5, 0.0), "size": Vector2(WALL_THICKNESS, ARENA_HALF_H * 2.0)},
		{"pos": Vector2(ARENA_HALF_W + WALL_THICKNESS * 0.5, 0.0), "size": Vector2(WALL_THICKNESS, ARENA_HALF_H * 2.0)}
	]
	for cfg: Dictionary in walls_cfg:
		var body: StaticBody2D = StaticBody2D.new()
		body.position = cfg["pos"] as Vector2
		body.collision_layer = 1
		body.collision_mask = 1
		var col: CollisionShape2D = CollisionShape2D.new()
		var rect: RectangleShape2D = RectangleShape2D.new()
		rect.size = cfg["size"] as Vector2
		col.shape = rect
		body.add_child(col)
		arena_floor.add_child(body)

	# Dibujar piso despejado, cuadrícula métrica y círculos de rango
	var floor_draw: Node2D = Node2D.new()
	floor_draw.name = "ArenaGridVisual"
	floor_draw.z_index = -20
	floor_draw.draw.connect(_on_arena_floor_draw.bind(floor_draw))
	arena_floor.add_child(floor_draw)
	floor_draw.queue_redraw()


func _on_arena_floor_draw(canvas: Node2D) -> void:
	var full_rect: Rect2 = Rect2(Vector2(-ARENA_HALF_W, -ARENA_HALF_H), Vector2(ARENA_HALF_W * 2.0, ARENA_HALF_H * 2.0))
	canvas.draw_rect(full_rect, Color(0.08, 0.10, 0.15, 1.0))

	# Cuadrícula cada 100 px
	var grid_col: Color = Color(0.16, 0.22, 0.32, 0.55)
	var x: float = -ARENA_HALF_W
	while x <= ARENA_HALF_W:
		var col_x: Color = Color(0.26, 0.38, 0.54, 0.72) if is_zero_approx(x) else grid_col
		canvas.draw_line(Vector2(x, -ARENA_HALF_H), Vector2(x, ARENA_HALF_H), col_x, 1.5 if is_zero_approx(x) else 1.0)
		x += 100.0
	var y: float = -ARENA_HALF_H
	while y <= ARENA_HALF_H:
		var col_y: Color = Color(0.26, 0.38, 0.54, 0.72) if is_zero_approx(y) else grid_col
		canvas.draw_line(Vector2(-ARENA_HALF_W, y), Vector2(ARENA_HALF_W, y), col_y, 1.5 if is_zero_approx(y) else 1.0)
		y += 100.0

	# Anillos de referencia de rangos desde el centro (0, 0)
	var ref_rings: Array[Dictionary] = [
		{"r": 190.0, "col": Color(0.32, 0.96, 0.62, 0.26), "label": "190 px (Rango medio Gólem / Huida Nyx)"},
		{"r": 236.25, "col": Color(0.22, 1.0, 0.58, 0.22), "label": "236 px (75% Onda Rey Gólem / 8 Frag. Nyx)"},
		{"r": 315.0, "col": Color(1.0, 0.58, 0.28, 0.22), "label": "315 px (Onda Rey Gólem)"},
		{"r": 700.0, "col": Color(0.36, 0.85, 1.0, 0.18), "label": "700 px (Rango Charky)"},
		{"r": 840.0, "col": Color(0.34, 1.0, 0.68, 0.18), "label": "840 px (Rango Nyx = Charky x1.2)"}
	]
	var font: Font = ThemeDB.fallback_font
	for ring: Dictionary in ref_rings:
		var r_val: float = float(ring["r"])
		var r_col: Color = ring["col"] as Color
		canvas.draw_arc(Vector2.ZERO, r_val, 0.0, TAU, 72, r_col, 1.6)
		if font:
			canvas.draw_string(font, Vector2(8.0, -r_val + 14.0), str(ring["label"]), HORIZONTAL_ALIGNMENT_LEFT, 320.0, 10, r_col.lightened(0.35))

	# Borde del perímetro
	canvas.draw_rect(full_rect, Color(0.28, 0.72, 0.96, 0.88), false, 6.0)


func _build_test_puddles() -> void:
	# 2 charcos poco profundos de prueba para que Charky con IA pueda emerger e intercambiarse
	test_shallow_pools.clear()
	var pool_positions: Array[Vector2] = [Vector2(-320.0, -240.0), Vector2(-110.0, -240.0)]
	for p_pos: Vector2 in pool_positions:
		test_shallow_pools.append({
			"pos": p_pos,
			"radius": 66.0,
			"occupied_by": null
		})
		var vis: Node2D = Node2D.new()
		vis.position = p_pos
		vis.z_index = -10
		vis.draw.connect(func() -> void:
			vis.draw_circle(Vector2.ZERO, 62.0, Color(0.10, 0.36, 0.56, 0.42))
			vis.draw_arc(Vector2.ZERO, 62.0, 0.0, TAU, 28, Color(0.35, 0.82, 0.98, 0.55), 2.0)
		)
		arena_floor.add_child(vis)
		vis.queue_redraw()


func _build_spawner_and_bottom_hud() -> void:
	spawner_layer = CanvasLayer.new()
	spawner_layer.name = "TestArenaUILayer"
	spawner_layer.layer = 25
	add_child(spawner_layer)

	# 1. Barra de vida sincronizada en la parte inferior de la pantalla (encima de controles)
	var hp_panel: ColorRect = ColorRect.new()
	hp_panel.name = "SyncedBottomHPPanel"
	hp_panel.offset_left = 410.0
	hp_panel.offset_top = 634.0
	hp_panel.offset_right = 870.0
	hp_panel.offset_bottom = 680.0
	hp_panel.color = Color(0.04, 0.06, 0.12, 0.88)
	hp_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spawner_layer.add_child(hp_panel)

	var hp_border: ColorRect = ColorRect.new()
	hp_border.offset_top = 0.0
	hp_border.offset_right = 460.0
	hp_border.offset_bottom = 2.0
	hp_border.color = Color(0.92, 0.24, 0.38, 0.92)
	hp_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_panel.add_child(hp_border)

	bottom_hp_label = Label.new()
	bottom_hp_label.offset_left = 12.0
	bottom_hp_label.offset_top = 4.0
	bottom_hp_label.offset_right = 448.0
	bottom_hp_label.offset_bottom = 22.0
	bottom_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bottom_hp_label.add_theme_font_size_override("font_size", 11)
	bottom_hp_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.92, 0.98))
	bottom_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_panel.add_child(bottom_hp_label)

	var hp_back: ColorRect = ColorRect.new()
	hp_back.offset_left = 20.0
	hp_back.offset_top = 25.0
	hp_back.offset_right = 440.0
	hp_back.offset_bottom = 39.0
	hp_back.color = Color(0.18, 0.06, 0.10, 1.0)
	hp_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_panel.add_child(hp_back)

	bottom_hp_fill = ColorRect.new()
	bottom_hp_fill.offset_left = 20.0
	bottom_hp_fill.offset_top = 25.0
	bottom_hp_fill.offset_right = 440.0
	bottom_hp_fill.offset_bottom = 39.0
	bottom_hp_fill.color = Color(0.92, 0.16, 0.30, 1.0)
	bottom_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_panel.add_child(bottom_hp_fill)

	# 2. Panel modal Spawner (Tecla F3)
	spawner_panel = ColorRect.new()
	spawner_panel.name = "TestSpawnerModal"
	spawner_panel.visible = false
	spawner_panel.offset_left = 250.0
	spawner_panel.offset_top = 42.0
	spawner_panel.offset_right = 1030.0
	spawner_panel.offset_bottom = 618.0
	spawner_panel.color = Color(0.04, 0.06, 0.12, 0.96)
	spawner_layer.add_child(spawner_panel)

	# Bordes luminosos del panel F3
	var b_top: ColorRect = ColorRect.new()
	b_top.offset_right = 780.0
	b_top.offset_bottom = 3.0
	b_top.color = Color(0.24, 0.96, 0.62, 1.0)
	b_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spawner_panel.add_child(b_top)

	var b_bot: ColorRect = ColorRect.new()
	b_bot.offset_top = 573.0
	b_bot.offset_right = 780.0
	b_bot.offset_bottom = 576.0
	b_bot.color = Color(0.22, 0.74, 0.98, 1.0)
	b_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spawner_panel.add_child(b_bot)

	var title: Label = Label.new()
	title.offset_left = 18.0
	title.offset_top = 10.0
	title.offset_right = 762.0
	title.offset_bottom = 34.0
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(0.32, 1.0, 0.68, 1.0))
	title.text = "[ INVOCADOR DE PRUEBAS — TODOS LOS MOBS Y JEFES (F3) ]"
	spawner_panel.add_child(title)

	# Selector de IA Activa vs Sin IA (estático/pasivo)
	ai_toggle_btn = Button.new()
	ai_toggle_btn.offset_left = 28.0
	ai_toggle_btn.offset_top = 40.0
	ai_toggle_btn.offset_right = 510.0
	ai_toggle_btn.offset_bottom = 74.0
	ai_toggle_btn.focus_mode = Control.FOCUS_ALL
	ai_toggle_btn.add_theme_font_size_override("font_size", 13)
	ai_toggle_btn.pressed.connect(_on_toggle_ai_mode)
	spawner_panel.add_child(ai_toggle_btn)

	count_status_label = Label.new()
	count_status_label.offset_left = 524.0
	count_status_label.offset_top = 46.0
	count_status_label.offset_right = 754.0
	count_status_label.offset_bottom = 70.0
	count_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count_status_label.add_theme_font_size_override("font_size", 12)
	count_status_label.add_theme_color_override("font_color", Color(0.84, 0.92, 1.0, 0.95))
	spawner_panel.add_child(count_status_label)

	# Selector de Evolución de Rym (Fase 1, Fase 2 y Fase 3)
	var evo_lbl: Label = Label.new()
	evo_lbl.offset_left = 28.0
	evo_lbl.offset_top = 88.0
	evo_lbl.offset_right = 186.0
	evo_lbl.offset_bottom = 112.0
	evo_lbl.add_theme_font_size_override("font_size", 12)
	evo_lbl.add_theme_color_override("font_color", Color(0.76, 0.56, 1.0, 0.98))
	evo_lbl.text = "EVOLUCIÓN DE RYM:"
	spawner_panel.add_child(evo_lbl)

	rym_phase_btns.clear()
	var phase_specs: Array[Dictionary] = [
		{"num": 1, "x1": 190.0, "x2": 366.0, "txt": "Fase 1 (Base)"},
		{"num": 2, "x1": 378.0, "x2": 560.0, "txt": "Fase 2 (Destello+)"},
		{"num": 3, "x1": 572.0, "x2": 752.0, "txt": "Fase 3 (Avanzada)"}
	]
	for ps: Dictionary in phase_specs:
		var p_btn: Button = Button.new()
		p_btn.offset_left = float(ps["x1"])
		p_btn.offset_top = 82.0
		p_btn.offset_right = float(ps["x2"])
		p_btn.offset_bottom = 116.0
		p_btn.focus_mode = Control.FOCUS_ALL
		p_btn.add_theme_font_size_override("font_size", 12)
		p_btn.text = str(ps["txt"])
		var p_num: int = int(ps["num"])
		p_btn.pressed.connect(func() -> void:
			_on_select_rym_phase(p_num)
		)
		spawner_panel.add_child(p_btn)
		rym_phase_btns.append(p_btn)

	# Detectar fase actual de Rym según estado de GameState
	if GameState.player_max_hp >= 75.0 or GameState.player_max_dashes >= 4:
		active_rym_phase = 3
	elif GameState.black_flash_evolved or GameState.player_max_hp >= 55.0:
		active_rym_phase = 2
	else:
		active_rym_phase = 1
	_refresh_rym_phase_buttons()

	# Contenedor con Scroll (ScrollContainer) para todos los mobs, jefes y Shadows ×3
	# Se corta limpiamente 16 px por encima de la fila inferior de utilidades (502 -> 518 px)
	var mob_scroll: ScrollContainer = ScrollContainer.new()
	mob_scroll.name = "MobCatalogScroll"
	mob_scroll.offset_left = 28.0
	mob_scroll.offset_top = 124.0
	mob_scroll.offset_right = 752.0
	mob_scroll.offset_bottom = 502.0
	mob_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	mob_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mob_scroll.follow_focus = true
	spawner_panel.add_child(mob_scroll)

	var mob_grid: GridContainer = GridContainer.new()
	mob_grid.name = "MobCatalogGrid"
	mob_grid.columns = 2
	mob_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mob_grid.add_theme_constant_override("h_separation", 16)
	mob_grid.add_theme_constant_override("v_separation", 6)
	mob_scroll.add_child(mob_grid)

	for idx in range(MOB_CATALOG.size()):
		var entry: Dictionary = MOB_CATALOG[idx]
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(344.0, 34.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.focus_mode = Control.FOCUS_ALL
		btn.add_theme_font_size_override("font_size", 12)
		btn.add_theme_color_override("font_color", entry["color"] as Color)
		btn.text = "%s  [%s]" % [str(entry["label"]), str(entry["rank"])]
		var mob_id: String = str(entry["id"])
		var mob_label: String = str(entry["label"])
		var mob_rank: String = str(entry["rank"])
		btn.pressed.connect(func() -> void:
			_spawn_test_mob(mob_id, mob_label, mob_rank)
		)
		mob_grid.add_child(btn)

	# Separador sutil entre el ScrollContainer (bottom 502) y la barra inferior (top 518: margen limpio de 16 px)
	var sep_line: ColorRect = ColorRect.new()
	sep_line.offset_left = 28.0
	sep_line.offset_top = 509.0
	sep_line.offset_right = 752.0
	sep_line.offset_bottom = 510.0
	sep_line.color = Color(0.24, 0.56, 0.78, 0.45)
	sep_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spawner_panel.add_child(sep_line)

	# Barra de utilidades inferior del panel F3 (16 px debajo del ScrollContainer)
	var util_y: float = 518.0
	clear_mobs_btn = Button.new()
	clear_mobs_btn.offset_left = 28.0
	clear_mobs_btn.offset_top = util_y
	clear_mobs_btn.offset_right = 216.0
	clear_mobs_btn.offset_bottom = util_y + 38.0
	clear_mobs_btn.focus_mode = Control.FOCUS_ALL
	clear_mobs_btn.add_theme_font_size_override("font_size", 12)
	clear_mobs_btn.add_theme_color_override("font_color", Color(1.0, 0.56, 0.56, 1.0))
	clear_mobs_btn.text = "Limpiar Mobs (0)"
	clear_mobs_btn.pressed.connect(_clear_all_spawned_mobs)
	spawner_panel.add_child(clear_mobs_btn)

	var heal_btn: Button = Button.new()
	heal_btn.offset_left = 228.0
	heal_btn.offset_top = util_y
	heal_btn.offset_right = 398.0
	heal_btn.offset_bottom = util_y + 38.0
	heal_btn.focus_mode = Control.FOCUS_ALL
	heal_btn.add_theme_font_size_override("font_size", 12)
	heal_btn.add_theme_color_override("font_color", Color(0.45, 1.0, 0.72, 1.0))
	heal_btn.text = "Curar Rym 100%"
	heal_btn.pressed.connect(_on_heal_rym_full)
	spawner_panel.add_child(heal_btn)

	var return_btn: Button = Button.new()
	return_btn.offset_left = 410.0
	return_btn.offset_top = util_y
	return_btn.offset_right = 594.0
	return_btn.offset_bottom = util_y + 38.0
	return_btn.focus_mode = Control.FOCUS_ALL
	return_btn.add_theme_font_size_override("font_size", 12)
	return_btn.add_theme_color_override("font_color", Color(0.48, 0.86, 1.0, 1.0))
	return_btn.text = "Volver a la Mazmorra"
	return_btn.pressed.connect(_on_return_to_dungeon)
	spawner_panel.add_child(return_btn)

	var close_btn: Button = Button.new()
	close_btn.offset_left = 606.0
	close_btn.offset_top = util_y
	close_btn.offset_right = 752.0
	close_btn.offset_bottom = util_y + 38.0
	close_btn.focus_mode = Control.FOCUS_ALL
	close_btn.add_theme_font_size_override("font_size", 12)
	close_btn.add_theme_color_override("font_color", Color(0.95, 0.65, 0.70, 1.0))
	close_btn.text = "Cerrar (F3)"
	close_btn.pressed.connect(func() -> void: _set_spawner_open(false))
	spawner_panel.add_child(close_btn)

	_refresh_ai_toggle_button()


func _toggle_spawner_modal() -> void:
	_set_spawner_open(not spawner_open)


func _set_spawner_open(open_now: bool) -> void:
	spawner_open = open_now
	if spawner_panel != null:
		spawner_panel.visible = spawner_open
	if player != null and is_instance_valid(player):
		player.modal_movement_locked = spawner_open
	_refresh_spawner_status()
	if spawner_open and spawner_panel != null:
		GameState.focus_first_button(spawner_panel)
	spawner_toggled.emit(spawner_open)


func _on_toggle_ai_mode() -> void:
	ai_enabled_for_spawn = not ai_enabled_for_spawn
	_refresh_ai_toggle_button()


func _on_select_rym_phase(phase_num: int) -> void:
	active_rym_phase = clampi(phase_num, 1, 3)
	var info: Dictionary = GameState.apply_rym_evolution_phase(active_rym_phase, player)
	_refresh_rym_phase_buttons()
	_refresh_bottom_hp_bar(GameState.player_hp, GameState.player_max_hp)
	rym_phase_changed.emit(active_rym_phase)
	if player != null and is_instance_valid(player):
		var evo_tag: String = " | DESTELLO EVO" if bool(info.get("bf_evolved", false)) else ""
		player._show_popup(
			"RYM FASE %d (%d HP | %d DASH%s)" % [
				active_rym_phase,
				int(info.get("max_hp", 40)),
				int(info.get("dashes", 2)),
				evo_tag
			],
			Color(0.76, 0.56, 1.0)
		)


func _refresh_rym_phase_buttons() -> void:
	var labels: Array[String] = ["Fase 1 (Base)", "Fase 2 (Destello+)", "Fase 3 (Avanzada)"]
	for i in range(rym_phase_btns.size()):
		var b: Button = rym_phase_btns[i]
		if b == null:
			continue
		var is_sel: bool = (active_rym_phase == i + 1)
		b.text = ("★ " + labels[i]) if is_sel else labels[i]
		b.add_theme_color_override(
			"font_color",
			Color(0.82, 0.58, 1.0, 1.0) if is_sel else Color(0.76, 0.82, 0.92, 0.88)
		)


func _refresh_ai_toggle_button() -> void:
	if ai_toggle_btn == null:
		return
	if ai_enabled_for_spawn:
		ai_toggle_btn.text = "[ MODO SPAWN: CON IA ACTIVA ]"
		ai_toggle_btn.add_theme_color_override("font_color", Color(0.36, 1.0, 0.68, 1.0))
	else:
		ai_toggle_btn.text = "[ MODO SPAWN: SIN IA (ESTÁTICO / PASIVO) ]"
		ai_toggle_btn.add_theme_color_override("font_color", Color(1.0, 0.84, 0.36, 1.0))


func _refresh_spawner_status() -> void:
	var n: int = spawned_mobs.size()
	if count_status_label != null:
		count_status_label.text = "Mobs activos: %d" % n
	if clear_mobs_btn != null:
		clear_mobs_btn.text = "Limpiar Mobs (%d)" % n


func _compute_spawn_position() -> Vector2:
	var base: Vector2 = player.global_position if player != null else Vector2.ZERO
	var f_dir: Vector2 = player.facing_dir.normalized() if (player != null and player.facing_dir.length_squared() > 0.01) else Vector2.UP
	var spread_ang: float = float(spawn_ring_counter % 7 - 3) * 0.24
	spawn_ring_counter += 1
	var raw: Vector2 = base + f_dir.rotated(spread_ang) * 230.0
	return Vector2(
		clampf(raw.x, -ARENA_HALF_W + 120.0, ARENA_HALF_W - 120.0),
		clampf(raw.y, -ARENA_HALF_H + 120.0, ARENA_HALF_H - 120.0)
	)


func _clamp_to_arena(pt: Vector2) -> Vector2:
	return Vector2(
		clampf(pt.x, -ARENA_HALF_W + 140.0, ARENA_HALF_W - 140.0),
		clampf(pt.y, -ARENA_HALF_H + 140.0, ARENA_HALF_H - 140.0)
	)


func _instantiate_shadow_boss_x3(shadow_id: String, spawn_pos: Vector2) -> Node2D:
	var boss: Node2D = null
	var shadow_label: String = ""
	match shadow_id:
		"shadow_rey_golem":
			boss = GUARDIAN_PISO1_SCENE.instantiate() as Node2D
			shadow_label = "Shadow Rey Gólem (×3)"
			if boss != null:
				boss.set("arena_center", Vector2.ZERO)
		"shadow_tulpa":
			boss = TULPA_PISO2_SCENE.instantiate() as Node2D
			shadow_label = "Shadow Acuarium / Tulpa (×3)"
			if boss != null:
				boss.set("arena_center", Vector2.ZERO)
		"shadow_cefira":
			boss = JEFE_PISO3_AIRE_SCENE.instantiate() as Node2D
			shadow_label = "Shadow Céfira (×3)"
			if boss != null:
				boss.set("arena_center", Vector2.ZERO)
				boss.set("arena_half_size", Vector2(ARENA_HALF_W - 220.0, ARENA_HALF_H - 180.0))

	if boss == null:
		return null

	boss.position = _clamp_to_arena(spawn_pos)
	boss.set("is_serafin_shadow", true)
	boss.set("is_serafin_shadow_x3", true)
	if boss.has_method("configure_serafin_shadow"):
		boss.call("configure_serafin_shadow", 3.0)
	elif boss.has_method("apply_serafin_x3_boost"):
		boss.call("apply_serafin_x3_boost", 3.0)
	boss.set("is_serafin_shadow_x3", true)

	world_y_sort.add_child(boss)
	if boss.has_method("_apply_shadow_shader_now"):
		boss.call("_apply_shadow_shader_now")
	if shadow_id == "shadow_tulpa" and boss.has_signal("tulpa_phase2_split"):
		boss.connect("tulpa_phase2_split", _on_test_tulpa_split)

	if not ai_enabled_for_spawn:
		_disable_mob_ai(boss, shadow_label, "Shadow ×3")

	spawned_mobs.append(boss)
	mob_spawned.emit(boss, shadow_id, ai_enabled_for_spawn)
	return boss


func _spawn_test_mob(mob_id: String, mob_label: String, mob_rank: String) -> void:
	if world_y_sort == null:
		return
	var spawn_pt: Vector2 = _compute_spawn_position()

	# Invocación de Shadows ×3 individuales o Trío simultáneo en formación triangular amplia
	if mob_id in ["shadow_rey_golem", "shadow_tulpa", "shadow_cefira"]:
		var sh_boss: Node2D = _instantiate_shadow_boss_x3(mob_id, spawn_pt)
		if sh_boss != null:
			_refresh_spawner_status()
			if player != null and is_instance_valid(player):
				var mode_s: String = "CON IA" if ai_enabled_for_spawn else "SIN IA"
				player._show_popup("INVOCADO: %s (%s)" % [mob_label.to_upper(), mode_s], Color(1.0, 0.42, 0.78))
		return

	if mob_id == "trio_shadows_x3":
		var center_ref: Vector2 = player.global_position if player != null else Vector2.ZERO
		var trio_specs: Array[Dictionary] = [
			{"id": "shadow_rey_golem", "off": Vector2(0.0, -290.0)},
			{"id": "shadow_tulpa", "off": Vector2(320.0, 165.0)},
			{"id": "shadow_cefira", "off": Vector2(-320.0, 165.0)}
		]
		for spec: Dictionary in trio_specs:
			_instantiate_shadow_boss_x3(str(spec["id"]), center_ref + (spec["off"] as Vector2))
		_refresh_spawner_status()
		if player != null and is_instance_valid(player):
			var mode_t: String = "CON IA" if ai_enabled_for_spawn else "SIN IA"
			player._show_popup("¡TRÍO SHADOWS ×3 INVOCADO! (%s)" % mode_t, Color(1.0, 0.76, 0.32))
		return

	if mob_id == "rey_slime":
		if rey_slime_pit_helper != null and is_instance_valid(rey_slime_pit_helper):
			_set_spawner_open(false)
			rey_slime_pit_helper.call("start_pitfall_sequence", spawn_pt, ai_enabled_for_spawn)
		return

	var mob: Node2D = null

	match mob_id:
		"acaro":
			mob = ACARO_SCENE.instantiate() as Node2D
		"slime_mana":
			mob = SLIME_LIQUIDO_SCENE.instantiate() as Node2D
			if mob != null:
				mob.call("configure_slime", 0, false, 0)
		"slime_poison":
			mob = SLIME_LIQUIDO_SCENE.instantiate() as Node2D
			if mob != null:
				mob.call("configure_slime", 1, false, 0)
		"slime_slow":
			mob = SLIME_LIQUIDO_SCENE.instantiate() as Node2D
			if mob != null:
				mob.call("configure_slime", 2, false, 0)
		"mini_slime":
			mob = SLIME_LIQUIDO_SCENE.instantiate() as Node2D
			if mob != null:
				mob.call("configure_slime", randi() % 3, true, 0)
		"slime_x3":
			mob = SLIME_LIQUIDO_SCENE.instantiate() as Node2D
			if mob != null:
				mob.call("configure_slime", randi() % 3, false, 0, [], 3)
		"slime_fusion_2_2":
			mob = SLIME_LIQUIDO_SCENE.instantiate() as Node2D
			if mob != null:
				mob.call("set_split_memory", [{"variant": 0, "count": 2}, {"variant": 2, "count": 2}])
				mob.call("configure_slime", 0, false, 0, [0, 2])
		"slime_fusion_3_2":
			mob = SLIME_LIQUIDO_SCENE.instantiate() as Node2D
			if mob != null:
				mob.call("set_split_memory", [{"variant": 0, "count": 3}, {"variant": 1, "count": 2}])
				mob.call("configure_slime", 0, false, 0, [0, 1])
		"giga_slime":
			mob = SLIME_LIQUIDO_SCENE.instantiate() as Node2D
			if mob != null:
				mob.call("configure_giga_slime", randi() % 3, 0, 1.0)
		"avispa_aire":
			mob = AVISPA_AIRE_SCENE.instantiate() as Node2D
			if mob != null:
				mob.call("configure_wasp", 0, 1.0)
		"burbuja_presurizada":
			mob = BURBUJA_PRESURIZADA_SCENE.instantiate() as Node2D
			if mob != null:
				mob.call("configure_bubble", 0, -1)
		"charky":
			mob = PUDDLE_LURKER_SCENE.instantiate() as Node2D
		"lancero":
			mob = BLUE_LIQUID_MOB_SCENE.instantiate() as Node2D
			if mob != null:
				mob.call("configure_mob", 0, 1.0)
		"nyx":
			mob = NYX_SCENE.instantiate() as Node2D
			if mob != null:
				mob.call("configure_nyx", 0, 1.0)
		"golem":
			mob = GOLEM_SCENE.instantiate() as Node2D
		"esqueleto":
			mob = ESQUELETO_SCENE.instantiate() as Node2D
		"sloog":
			mob = SLOOG_SCENE.instantiate() as Node2D
			if mob != null:
				mob.call("configure_sloog", 0, 1.0)
		"rey_golem":
			mob = GUARDIAN_PISO1_SCENE.instantiate() as Node2D
			if mob != null:
				mob.set("arena_center", Vector2.ZERO)
		"tulpa_piso2":
			mob = TULPA_PISO2_SCENE.instantiate() as Node2D
			if mob != null:
				mob.set("arena_center", Vector2.ZERO)
		"jefe_piso3_aire":
			mob = JEFE_PISO3_AIRE_SCENE.instantiate() as Node2D
			if mob != null:
				mob.set("arena_center", Vector2.ZERO)
				mob.set("arena_half_size", Vector2(ARENA_HALF_W - 220.0, ARENA_HALF_H - 180.0))
		"minijefe_p3":
			mob = REY_GOLEM_DUMMY_SCENE.instantiate() as Node2D
			if mob != null:
				mob.set("arena_center", Vector2.ZERO)
		"slime_triple_x9":
			mob = SLIME_LIQUIDO_SCENE.instantiate() as Node2D
			if mob != null:
				mob.call("set_split_memory", [{"variant": 0, "count": 3}, {"variant": 1, "count": 3}, {"variant": 2, "count": 3}])
				mob.call("configure_slime", 0, false, 0, [0, 1, 2])
		"el_serafin":
			mob = EL_SERAFIN_SCENE.instantiate() as Node2D

	if mob == null:
		return

	mob.position = spawn_pt
	world_y_sort.add_child(mob)
	GameState.roll_and_apply_rare_mob_variants(mob)
	_wire_slime_fusion_signals(mob)
	if mob_id == "tulpa_piso2" and mob.has_signal("tulpa_phase2_split"):
		mob.connect("tulpa_phase2_split", _on_test_tulpa_split)

	# Configuración post-ready específica de Charky (charcos si tiene IA; visible directo si no tiene IA)
	if mob_id == "charky":
		if ai_enabled_for_spawn and not test_shallow_pools.is_empty():
			var free_idx: int = 0
			for p_i in range(test_shallow_pools.size()):
				var pd: Dictionary = test_shallow_pools[p_i] as Dictionary
				if pd.get("occupied_by") == null or not is_instance_valid(pd.get("occupied_by")):
					free_idx = p_i
					break
			mob.call("setup_lurker", test_shallow_pools, free_idx, 0)
		else:
			mob.position = spawn_pt
			if mob.has_method("_set_detectable_and_solid"):
				mob.call("_set_detectable_and_solid", true)

	if not ai_enabled_for_spawn:
		_disable_mob_ai(mob, mob_label, mob_rank)

	spawned_mobs.append(mob)
	_refresh_spawner_status()
	mob_spawned.emit(mob, mob_id, ai_enabled_for_spawn)

	if player != null and is_instance_valid(player):
		var mode_txt: String = "CON IA" if ai_enabled_for_spawn else "SIN IA"
		player._show_popup("INVOCADO: %s (%s)" % [mob_label.to_upper(), mode_txt], Color(0.38, 1.0, 0.72))


func _on_test_tulpa_split(clones: Array) -> void:
	for cl in clones:
		if is_instance_valid(cl):
			if (cl as Node).get("is_serafin_shadow") == true:
				(cl as Node).set("is_serafin_shadow_x3", true)
			if not (cl in spawned_mobs):
				spawned_mobs.append(cl as Node)
	_refresh_spawner_status()


func _disable_mob_ai(mob: Node2D, mob_label: String, mob_rank: String) -> void:
	mob.set_physics_process(false)
	mob.set_process(false)
	if mob is CharacterBody2D:
		(mob as CharacterBody2D).velocity = Vector2.ZERO
	# Garantizar vulnerabilidad y visibilidad para probar daño en modo pasivo
	if mob.get("is_vulnerable_phase") != null:
		mob.set("is_vulnerable_phase", true)
	if mob.has_method("_set_detectable_and_solid"):
		mob.call("_set_detectable_and_solid", true)
	# Detener todos los Timers internos para que no cambien de fase ni disparen solos
	for child in mob.get_children():
		if child is Timer:
			(child as Timer).stop()
			(child as Timer).paused = true
	if DUMMY_MONITOR_SCRIPT != null:
		var mon: Node2D = Node2D.new()
		mon.set_script(DUMMY_MONITOR_SCRIPT)
		mon.call("configure_monitor", mob_label, mob_rank)
		mob.add_child(mon)


func _clear_all_spawned_mobs() -> void:
	if rey_slime_pit_helper != null and is_instance_valid(rey_slime_pit_helper):
		rey_slime_pit_helper.call("force_abort_and_return")
	var removed: int = 0
	for m: Node in spawned_mobs:
		if is_instance_valid(m):
			m.queue_free()
			removed += 1
	spawned_mobs.clear()
	for node in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(node) and not node.is_queued_for_deletion():
			node.queue_free()
			removed += 1
	if world_y_sort != null:
		for child: Node in world_y_sort.get_children():
			if child != player and is_instance_valid(child) and not child.is_queued_for_deletion():
				child.queue_free()
	for pd_raw in test_shallow_pools:
		var pd: Dictionary = pd_raw as Dictionary
		pd["occupied_by"] = null
	_refresh_spawner_status()
	arena_cleared.emit(removed)
	if player != null and is_instance_valid(player):
		player._show_popup("ARENA DESPEJADA", Color(0.45, 0.90, 1.0))


func _on_heal_rym_full() -> void:
	if player == null or not is_instance_valid(player):
		return
	player.current_health = player.max_health
	player.health_changed.emit(player.current_health, player.max_health)
	GameState.save_player_state(player)
	GameState.set_synced_player_health(player.current_health)
	player._show_popup("VIDA RESTAURADA AL 100%", Color(0.36, 1.0, 0.68))


func _on_return_to_dungeon() -> void:
	_set_spawner_open(false)
	if player != null and is_instance_valid(player):
		player.modal_movement_locked = false
		GameState.save_player_state(player)
		GameState.save_current_slot()
	get_tree().paused = false
	var target_scene: String = GameState.get_return_2d_scene_path()
	if target_scene == "res://scenes/test_combat_arena.tscn" or target_scene.is_empty():
		target_scene = GameState.get_scene_path_for_floor(GameState.current_floor)
	get_tree().change_scene_to_file(target_scene)


func _on_player_health_changed(curr_hp: float, max_hp: float) -> void:
	if curr_hp < GameState.player_hp:
		bottom_hp_flash_timer = 0.22
	GameState.player_max_hp = max_hp
	GameState.player_hp = clampf(curr_hp, 0.0, max_hp)
	_refresh_bottom_hp_bar(curr_hp, max_hp)


func _on_game_state_health_synced(curr_hp: float, max_hp: float) -> void:
	_refresh_bottom_hp_bar(curr_hp, max_hp)


func _refresh_bottom_hp_bar(curr_hp: float, max_hp: float) -> void:
	var ratio: float = clampf(curr_hp / maxf(1.0, max_hp), 0.0, 1.0)
	if bottom_hp_label != null:
		bottom_hp_label.text = "VIDA REAL DE RYM (SINCRONIZADA): %d / %d HP" % [int(ceil(curr_hp)), int(round(max_hp))]
	if bottom_hp_fill != null:
		bottom_hp_fill.size.x = 420.0 * ratio

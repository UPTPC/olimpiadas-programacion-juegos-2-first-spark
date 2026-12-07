extends Control
class_name MainMenu

## Menú Principal con Selector/Creador de Partidas y acceso a Opciones / Teclas y Controles

const CONTROLS_PANEL_SCRIPT: GDScript = preload("res://scripts/options_menu.gd")

var selected_slot_id: int = 0
var slots_data: Array[Dictionary] = []

@onready var title_view: Control = $TitleView
@onready var world_select_view: Control = $WorldSelectView

@onready var play_worlds_btn: Button = $TitleView/PlayWorldsBtn
@onready var quick_play_btn: Button = $TitleView/QuickPlayBtn
@onready var controls_menu_btn: Button = get_node_or_null("TitleView/ControlsMenuBtn") as Button
@onready var quit_btn: Button = $TitleView/QuitBtn

@onready var slot_0_btn: Button = $WorldSelectView/SlotsPanel/Slot0Btn
@onready var slot_1_btn: Button = $WorldSelectView/SlotsPanel/Slot1Btn
@onready var slot_2_btn: Button = $WorldSelectView/SlotsPanel/Slot2Btn
@onready var selected_info_label: Label = $WorldSelectView/SelectedInfoLabel
@onready var world_name_input: LineEdit = $WorldSelectView/WorldNameInput
@onready var play_selected_btn: Button = $WorldSelectView/PlaySelectedBtn
@onready var create_new_btn: Button = $WorldSelectView/CreateNewBtn
@onready var delete_slot_btn: Button = $WorldSelectView/DeleteSlotBtn
@onready var back_to_title_btn: Button = $WorldSelectView/BackToTitleBtn

var options_panel: ColorRect = null
var fullscreen_opt_btn: Button = null
var shake_opt_btn: Button = null
var open_controls_tab_btn: Button = null
var controls_panel: ControlsConfigPanel = null


func _ready() -> void:
	get_tree().paused = false
	GameState.ensure_keybinds_initialized()
	if GameState.is_quick_play_session:
		GameState.discard_quick_play_session()
	title_view.visible = true
	world_select_view.visible = false

	play_worlds_btn.pressed.connect(_on_open_world_select)
	quick_play_btn.pressed.connect(_on_quick_play)
	if controls_menu_btn != null:
		controls_menu_btn.pressed.connect(_on_open_options_menu)
	quit_btn.pressed.connect(_on_quit)

	slot_0_btn.pressed.connect(func() -> void: _select_slot(0))
	slot_1_btn.pressed.connect(func() -> void: _select_slot(1))
	slot_2_btn.pressed.connect(func() -> void: _select_slot(2))

	play_selected_btn.pressed.connect(_on_play_selected)
	create_new_btn.pressed.connect(_on_create_new_world)
	delete_slot_btn.pressed.connect(_on_delete_slot)
	back_to_title_btn.pressed.connect(_on_back_to_title)

	_build_main_menu_options_and_controls()
	_refresh_slots_ui()
	GameState.focus_first_button(title_view)


func _input(event: InputEvent) -> void:
	if controls_panel != null and controls_panel.visible:
		if controls_panel.handle_capture_or_nav_input(event):
			return

	if options_panel != null and options_panel.visible:
		if event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B:
			get_viewport().set_input_as_handled()
			_on_close_options_menu()
			return
		if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			var kev: InputEventKey = event as InputEventKey
			var kc: int = kev.keycode if kev.keycode != 0 else kev.physical_keycode
			if kc == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				_on_close_options_menu()
				return

	if world_select_view != null and world_select_view.visible and not world_name_input.has_focus():
		if event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B:
			get_viewport().set_input_as_handled()
			_on_back_to_title()
			return


func _build_main_menu_options_and_controls() -> void:
	if options_panel != null:
		return

	var ow: float = 440.0
	var oh: float = 380.0
	options_panel = ColorRect.new()
	options_panel.name = "MainOptionsPanel"
	options_panel.visible = false
	options_panel.offset_left = (1280.0 - ow) * 0.5
	options_panel.offset_top = (720.0 - oh) * 0.5
	options_panel.offset_right = options_panel.offset_left + ow
	options_panel.offset_bottom = options_panel.offset_top + oh
	options_panel.color = Color(0.07, 0.085, 0.16, 0.97)
	options_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(options_panel)

	var border_col: Color = Color(0.32, 0.78, 1.0, 0.92)
	for br: Rect2 in [
		Rect2(0.0, 0.0, ow, 3.0),
		Rect2(0.0, oh - 3.0, ow, 3.0),
		Rect2(0.0, 0.0, 3.0, oh),
		Rect2(ow - 3.0, 0.0, 3.0, oh)
	]:
		var b_edge: ColorRect = ColorRect.new()
		b_edge.offset_left = br.position.x
		b_edge.offset_top = br.position.y
		b_edge.offset_right = br.end.x
		b_edge.offset_bottom = br.end.y
		b_edge.color = border_col
		b_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		options_panel.add_child(b_edge)

	var opt_title: Label = Label.new()
	opt_title.offset_left = 20.0
	opt_title.offset_top = 24.0
	opt_title.offset_right = ow - 20.0
	opt_title.offset_bottom = 60.0
	opt_title.text = "OPCIONES"
	opt_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	opt_title.add_theme_color_override("font_color", Color(0.90, 0.96, 1.0, 1.0))
	opt_title.add_theme_font_size_override("font_size", 22)
	options_panel.add_child(opt_title)

	fullscreen_opt_btn = Button.new()
	fullscreen_opt_btn.offset_left = 70.0
	fullscreen_opt_btn.offset_top = 86.0
	fullscreen_opt_btn.offset_right = ow - 70.0
	fullscreen_opt_btn.offset_bottom = 134.0
	fullscreen_opt_btn.focus_mode = Control.FOCUS_ALL
	fullscreen_opt_btn.pressed.connect(_on_toggle_fullscreen)
	options_panel.add_child(fullscreen_opt_btn)

	shake_opt_btn = Button.new()
	shake_opt_btn.offset_left = 70.0
	shake_opt_btn.offset_top = 150.0
	shake_opt_btn.offset_right = ow - 70.0
	shake_opt_btn.offset_bottom = 198.0
	shake_opt_btn.focus_mode = Control.FOCUS_ALL
	shake_opt_btn.pressed.connect(_on_toggle_shake)
	options_panel.add_child(shake_opt_btn)

	open_controls_tab_btn = Button.new()
	open_controls_tab_btn.offset_left = 70.0
	open_controls_tab_btn.offset_top = 214.0
	open_controls_tab_btn.offset_right = ow - 70.0
	open_controls_tab_btn.offset_bottom = 262.0
	open_controls_tab_btn.text = "TECLAS / CONTROLES"
	open_controls_tab_btn.focus_mode = Control.FOCUS_ALL
	open_controls_tab_btn.pressed.connect(_on_open_controls_panel)
	options_panel.add_child(open_controls_tab_btn)

	var close_opt_btn: Button = Button.new()
	close_opt_btn.offset_left = 70.0
	close_opt_btn.offset_top = 290.0
	close_opt_btn.offset_right = ow - 70.0
	close_opt_btn.offset_bottom = 338.0
	close_opt_btn.text = "VOLVER"
	close_opt_btn.focus_mode = Control.FOCUS_ALL
	close_opt_btn.pressed.connect(_on_close_options_menu)
	options_panel.add_child(close_opt_btn)

	if CONTROLS_PANEL_SCRIPT != null:
		controls_panel = CONTROLS_PANEL_SCRIPT.new() as ControlsConfigPanel
		controls_panel.name = "MainControlsPanel"
		controls_panel.visible = false
		controls_panel.panel_closed.connect(_on_close_controls_panel)
		add_child(controls_panel)

	_refresh_options_labels()


func _on_open_options_menu() -> void:
	title_view.visible = false
	world_select_view.visible = false
	if controls_panel != null:
		controls_panel.visible = false
	if options_panel != null:
		options_panel.visible = true
	_refresh_options_labels()
	if open_controls_tab_btn != null:
		open_controls_tab_btn.grab_focus.call_deferred()


func _on_close_options_menu() -> void:
	if options_panel != null:
		options_panel.visible = false
	title_view.visible = true
	if controls_menu_btn != null:
		controls_menu_btn.grab_focus.call_deferred()
	else:
		GameState.focus_first_button(title_view)


func _on_open_controls_panel() -> void:
	if options_panel != null:
		options_panel.visible = false
	if controls_panel != null:
		controls_panel.open_panel()


func _on_close_controls_panel() -> void:
	if controls_panel != null:
		controls_panel.visible = false
	if options_panel != null:
		options_panel.visible = true
	if open_controls_tab_btn != null:
		open_controls_tab_btn.grab_focus.call_deferred()


func _on_toggle_fullscreen() -> void:
	var mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	_refresh_options_labels()


func _on_toggle_shake() -> void:
	GameState.camera_shake_enabled = not GameState.camera_shake_enabled
	_refresh_options_labels()


func _refresh_options_labels() -> void:
	if fullscreen_opt_btn != null:
		var is_fs: bool = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		fullscreen_opt_btn.text = "PANTALLA COMPLETA: %s" % ("SÍ" if is_fs else "NO")
	if shake_opt_btn != null:
		shake_opt_btn.text = "SACUDIDA DE CÁMARA: %s" % ("ACTIVA" if GameState.camera_shake_enabled else "DESACTIVADA")


func _on_open_world_select() -> void:
	title_view.visible = false
	world_select_view.visible = true
	_refresh_slots_ui()
	GameState.focus_first_button(world_select_view)


func _on_back_to_title() -> void:
	world_select_view.visible = false
	title_view.visible = true
	GameState.focus_first_button(title_view)


func _on_quick_play() -> void:
	GameState.start_quick_play_session()
	get_tree().change_scene_to_file(GameState.get_scene_path_for_floor(GameState.current_floor))


func _on_quit() -> void:
	get_tree().quit()


func _select_slot(slot_id: int) -> void:
	selected_slot_id = slot_id
	_refresh_slots_ui()


func _refresh_slots_ui() -> void:
	slots_data = GameState.get_all_slots_info()
	var btns: Array[Button] = [slot_0_btn, slot_1_btn, slot_2_btn]

	for i in range(3):
		var info: Dictionary = slots_data[i]
		var prefix: String = ">> " if i == selected_slot_id else "   "
		if bool(info["exists"]):
			btns[i].text = "%s%s   |   Piso %d   |   HP: %d/%d   (%s)" % [
				prefix,
				str(info["world_name"]),
				int(info["current_floor"]),
				int(info["player_hp"]),
				int(info["player_max_hp"]),
				str(info["saved_at"])
			]
		else:
			btns[i].text = "%s[ Ranura Vacía #%d — Lista para Crear Nuevo Mundo ]" % [prefix, i + 1]

	var sel_info: Dictionary = slots_data[selected_slot_id]
	var exists: bool = bool(sel_info["exists"])
	play_selected_btn.disabled = not exists
	delete_slot_btn.disabled = not exists

	if exists:
		selected_info_label.text = "Seleccionado: %s (Piso %d)" % [str(sel_info["world_name"]), int(sel_info["current_floor"])]
	else:
		selected_info_label.text = "Ranura #%d vacía: Escribe un nombre abajo y pulsa 'CREAR NUEVO MUNDO'" % (selected_slot_id + 1)
		if world_name_input.text.strip_edges().is_empty():
			world_name_input.text = "Expedición #%d" % (selected_slot_id + 1)


func _on_play_selected() -> void:
	if GameState.load_world_slot(selected_slot_id):
		get_tree().change_scene_to_file(GameState.get_scene_path_for_floor(GameState.current_floor))


func _on_create_new_world() -> void:
	var custom_name: String = world_name_input.text.strip_edges()
	if custom_name.is_empty():
		custom_name = "Expedición #%d" % (selected_slot_id + 1)
	GameState.start_new_world(selected_slot_id, custom_name)
	get_tree().change_scene_to_file(GameState.get_scene_path_for_floor(GameState.current_floor))


func _on_delete_slot() -> void:
	GameState.delete_world_slot(selected_slot_id)
	_refresh_slots_ui()

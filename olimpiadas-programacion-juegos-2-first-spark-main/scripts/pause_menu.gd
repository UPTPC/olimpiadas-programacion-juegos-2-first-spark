extends CanvasLayer
class_name PauseMenu

## Menú de Pausa con ESC / Start
## - Reanudar Partida, Opciones (Pantalla Completa / Sacudida de Cámara / Teclas y Controles) y Guardar y Salir
## - Submenú tabulado de Teclas y Controles (ControlsConfigPanel) con perfiles independientes y guardado en user://controls_config.cfg
## - Cuando está cerrado, desactiva por completo la captura de ratón para no interferir con los clics en combate

const CONTROLS_PANEL_SCRIPT: GDScript = preload("res://scripts/options_menu.gd")

@onready var root_control: Control = $RootControl
@onready var center_panel: Control = $RootControl/CenterPanel
@onready var main_buttons_box: Control = $RootControl/CenterPanel/MainButtons
@onready var options_box: Control = $RootControl/CenterPanel/OptionsBox
@onready var resume_btn: Button = $RootControl/CenterPanel/MainButtons/ResumeBtn
@onready var options_btn: Button = $RootControl/CenterPanel/MainButtons/OptionsBtn
@onready var save_exit_btn: Button = $RootControl/CenterPanel/MainButtons/SaveExitBtn
@onready var fullscreen_btn: Button = $RootControl/CenterPanel/OptionsBox/FullscreenBtn
@onready var shake_btn: Button = $RootControl/CenterPanel/OptionsBox/ShakeBtn
@onready var controls_btn: Button = get_node_or_null("RootControl/CenterPanel/OptionsBox/ControlsBtn") as Button
@onready var back_options_btn: Button = $RootControl/CenterPanel/OptionsBox/BackOptionsBtn
@onready var info_label: Label = $RootControl/CenterPanel/InfoLabel

var controls_panel: ControlsConfigPanel = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.ensure_keybinds_initialized()
	if resume_btn:
		resume_btn.pressed.connect(_on_resume_pressed)
	if options_btn:
		options_btn.pressed.connect(_on_options_pressed)
	if save_exit_btn:
		save_exit_btn.pressed.connect(_on_save_and_exit_pressed)
	if fullscreen_btn:
		fullscreen_btn.pressed.connect(_on_fullscreen_toggled)
	if shake_btn:
		shake_btn.pressed.connect(_on_shake_toggled)
	if controls_btn:
		controls_btn.pressed.connect(_on_controls_pressed)
	if back_options_btn:
		back_options_btn.pressed.connect(_on_back_from_options)

	_build_controls_panel()
	_set_paused_state(false)


func _build_controls_panel() -> void:
	if root_control == null or controls_panel != null or CONTROLS_PANEL_SCRIPT == null:
		return
	controls_panel = CONTROLS_PANEL_SCRIPT.new() as ControlsConfigPanel
	controls_panel.name = "ControlsPanel"
	controls_panel.visible = false
	controls_panel.panel_closed.connect(_on_back_from_controls)
	root_control.add_child(controls_panel)


func _input(event: InputEvent) -> void:
	if not get_tree().paused:
		return

	if controls_panel != null and controls_panel.visible:
		if controls_panel.handle_capture_or_nav_input(event):
			return

	# Botón Este (B / ○) del mando cierra el submenú de Opciones
	if event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B:
		if options_box != null and options_box.visible:
			get_viewport().set_input_as_handled()
			_on_back_from_options()
			return

	# Navegación limpia hacia atrás con ESC dentro del submenú de Opciones
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kev: InputEventKey = event as InputEventKey
		var kc_nav: int = kev.keycode if kev.keycode != 0 else kev.physical_keycode
		if kc_nav == KEY_ESCAPE and options_box != null and options_box.visible:
			get_viewport().set_input_as_handled()
			_on_back_from_options()
			return


func _unhandled_input(event: InputEvent) -> void:
	if controls_panel != null and controls_panel.visible and controls_panel.is_listening():
		return
	if event.is_action_pressed("pause_game") or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		_set_paused_state(not get_tree().paused)


func _set_paused_state(paused: bool) -> void:
	if controls_panel != null:
		controls_panel.cancel_listening()
		controls_panel.visible = false
	get_tree().paused = paused
	visible = paused
	if root_control:
		root_control.visible = paused
		root_control.mouse_filter = Control.MOUSE_FILTER_STOP if paused else Control.MOUSE_FILTER_IGNORE
	if paused:
		if center_panel:
			center_panel.visible = true
		if main_buttons_box:
			main_buttons_box.visible = true
		if options_box:
			options_box.visible = false
		if info_label:
			info_label.text = "%s  |  Piso %d" % [GameState.active_world_name, GameState.current_floor]
		if save_exit_btn:
			save_exit_btn.text = "SALIR AL MENÚ (BORRAR RÁPIDA)" if GameState.is_quick_play_session else "GUARDAR Y SALIR AL MENÚ"
		_refresh_options_labels()
		_focus_pause_buttons()


func _focus_pause_buttons() -> void:
	var focus_target: Node = self
	if root_control != null:
		focus_target = root_control
	GameState.focus_first_button(focus_target)


func _on_resume_pressed() -> void:
	_set_paused_state(false)


func _on_options_pressed() -> void:
	if main_buttons_box:
		main_buttons_box.visible = false
	if controls_panel:
		controls_panel.visible = false
	if center_panel:
		center_panel.visible = true
	if options_box:
		options_box.visible = true
	_refresh_options_labels()
	_focus_pause_buttons()


func _on_back_from_options() -> void:
	if options_box:
		options_box.visible = false
	if main_buttons_box:
		main_buttons_box.visible = true
	_focus_pause_buttons()


func _on_controls_pressed() -> void:
	if center_panel:
		center_panel.visible = false
	if controls_panel:
		controls_panel.open_panel()


func _on_back_from_controls() -> void:
	if controls_panel:
		controls_panel.visible = false
	if center_panel:
		center_panel.visible = true
	if options_box:
		options_box.visible = true
	if main_buttons_box:
		main_buttons_box.visible = false
	if controls_btn != null:
		controls_btn.grab_focus.call_deferred()
	else:
		_focus_pause_buttons()


func _on_fullscreen_toggled() -> void:
	var mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	_refresh_options_labels()


func _on_shake_toggled() -> void:
	GameState.camera_shake_enabled = not GameState.camera_shake_enabled
	_refresh_options_labels()


func _refresh_options_labels() -> void:
	if resume_btn:
		resume_btn.text = "REANUDAR PARTIDA (%s)" % GameState.get_action_binding_display("pause_game")
	if fullscreen_btn:
		var is_fs: bool = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		fullscreen_btn.text = "PANTALLA COMPLETA: %s" % ("SÍ" if is_fs else "NO")
	if shake_btn:
		shake_btn.text = "SACUDIDA DE CÁMARA: %s" % ("ACTIVA" if GameState.camera_shake_enabled else "DESACTIVADA")


func _on_save_and_exit_pressed() -> void:
	if GameState.is_quick_play_session:
		GameState.discard_quick_play_session()
	else:
		var player: Node = get_tree().get_first_node_in_group("player")
		if player:
			GameState.save_player_state(player)
		GameState.save_current_slot()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

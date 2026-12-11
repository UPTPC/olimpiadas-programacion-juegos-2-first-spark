extends ColorRect
class_name ControlsConfigPanel

## Panel tabulado de Configuración de Controles (accesible desde Pausa -> Opciones y Menú Principal)
## - 3 pestañas superiores alineadas:
##   1. Teclado y Ratón (siempre habilitada; por defecto si no hay mando activo)
##   2. Mando (visible solo si Input.get_connected_joypads().size() > 0; reactiva en vivo a Input.joy_connection_changed)
##   3. Táctil (siempre visible a la derecha, disabled = true en gris con "Próximamente")
## - Aislamiento total por dispositivo y guardado persistente en user://controls_config.cfg

signal panel_closed

enum Tab {
	KEYBOARD_MOUSE = 0,
	GAMEPAD = 1,
	TOUCH = 2
}

const PANEL_W: float = 760.0
const PANEL_H: float = 564.0
const LISTEN_GUARD_DELAY: float = 0.18

var active_tab: int = Tab.KEYBOARD_MOUSE
var listening_action: String = ""
var listening_action_label: String = ""
var listening_tab: int = Tab.KEYBOARD_MOUSE
var listening_delay_timer: float = 0.0
var listening_arm_frame: int = -1

var tab_km_btn: Button = null
var tab_pad_btn: Button = null
var tab_touch_btn: Button = null
var status_label: Label = null

var km_container: Control = null
var km_scroll: ScrollContainer = null
var km_bind_buttons: Dictionary = {}

var pad_container: Control = null
var pad_scroll: ScrollContainer = null
var pad_bind_buttons: Dictionary = {}
var deadzone_value_lbl: Label = null
var deadzone_slider: HSlider = null
var dz_minus_btn: Button = null
var dz_plus_btn: Button = null
var vibration_btn: Button = null

var reset_tab_btn: Button = null
var back_btn: Button = null
var _updating_slider: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.ensure_keybinds_initialized()
	_build_ui()
	if not Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.connect(_on_joy_connection_changed)
	_sync_gamepad_tab_visibility()
	_select_tab(Tab.KEYBOARD_MOUSE, false)


func is_listening() -> bool:
	return not listening_action.is_empty()


func cancel_listening() -> void:
	listening_action = ""
	listening_action_label = ""
	listening_delay_timer = 0.0


func open_panel() -> void:
	cancel_listening()
	visible = true
	_sync_gamepad_tab_visibility()
	var has_pad: bool = Input.get_connected_joypads().size() > 0
	if has_pad and GameState.active_input_device == GameState.DEVICE_GAMEPAD:
		_select_tab(Tab.GAMEPAD, true)
	else:
		_select_tab(Tab.KEYBOARD_MOUSE, true)


func close_panel() -> void:
	cancel_listening()
	visible = false
	panel_closed.emit()


func _process(delta: float) -> void:
	if listening_delay_timer > 0.0:
		listening_delay_timer = maxf(0.0, listening_delay_timer - delta)


func handle_capture_or_nav_input(event: InputEvent) -> bool:
	if not visible:
		return false

	# 1. Modo escucha activa (aislado estrictamente según la pestaña activa)
	if not listening_action.is_empty():
		if listening_delay_timer > 0.0 or Engine.get_process_frames() <= listening_arm_frame:
			# Consumir el propio botón A/Enter/Clic que abrió la captura para que no se auto-registre
			if event is InputEventJoypadButton or event is InputEventKey or event is InputEventMouseButton:
				get_viewport().set_input_as_handled()
			return true

		if listening_tab == Tab.KEYBOARD_MOUSE:
			if event is InputEventKey:
				var kev: InputEventKey = event as InputEventKey
				if not kev.pressed or kev.echo:
					return true
				get_viewport().set_input_as_handled()
				var kc: int = kev.keycode if kev.keycode != 0 else kev.physical_keycode
				if kc == KEY_ESCAPE and listening_action != "pause_game":
					cancel_listening()
					_refresh_ui("Reasignación cancelada.", Color(0.76, 0.86, 0.98, 1.0))
					return true
				_commit_km_rebind(kev)
				return true
			elif event is InputEventMouseButton:
				var mb: InputEventMouseButton = event as InputEventMouseButton
				if not mb.pressed:
					return true
				if (
					mb.button_index == MOUSE_BUTTON_WHEEL_UP
					or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN
					or mb.button_index == MOUSE_BUTTON_WHEEL_LEFT
					or mb.button_index == MOUSE_BUTTON_WHEEL_RIGHT
				):
					return false
				get_viewport().set_input_as_handled()
				_commit_km_rebind(mb)
				return true
			elif event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
				if (event as InputEventJoypadButton).button_index == JOY_BUTTON_B:
					get_viewport().set_input_as_handled()
					cancel_listening()
					_refresh_ui("Reasignación cancelada.", Color(0.76, 0.86, 0.98, 1.0))
				return true
			return false

		elif listening_tab == Tab.GAMEPAD:
			if event is InputEventKey:
				var kev_cancel: InputEventKey = event as InputEventKey
				if kev_cancel.pressed and not kev_cancel.echo:
					var kc_c: int = kev_cancel.keycode if kev_cancel.keycode != 0 else kev_cancel.physical_keycode
					if kc_c == KEY_ESCAPE:
						get_viewport().set_input_as_handled()
						cancel_listening()
						_refresh_ui("Reasignación de mando cancelada.", Color(0.76, 0.86, 0.98, 1.0))
						return true
				return false
			elif event is InputEventJoypadButton:
				var jb: InputEventJoypadButton = event as InputEventJoypadButton
				if not jb.pressed:
					return true
				get_viewport().set_input_as_handled()
				_commit_gamepad_rebind(jb)
				return true
			elif event is InputEventJoypadMotion:
				var jm: InputEventJoypadMotion = event as InputEventJoypadMotion
				if (jm.axis == JOY_AXIS_TRIGGER_LEFT or jm.axis == JOY_AXIS_TRIGGER_RIGHT) and absf(jm.axis_value) > 0.5:
					get_viewport().set_input_as_handled()
					_commit_gamepad_rebind(jm)
					return true
			return false

	# 2. Navegación rápida del menú cuando NO estamos capturando entrada
	if event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
		var btn_idx: JoyButton = (event as InputEventJoypadButton).button_index
		if btn_idx == JOY_BUTTON_B:
			get_viewport().set_input_as_handled()
			close_panel()
			return true
		elif btn_idx == JOY_BUTTON_LEFT_SHOULDER and active_tab == Tab.GAMEPAD:
			get_viewport().set_input_as_handled()
			_select_tab(Tab.KEYBOARD_MOUSE, true)
			return true
		elif btn_idx == JOY_BUTTON_RIGHT_SHOULDER and active_tab == Tab.KEYBOARD_MOUSE and tab_pad_btn != null and tab_pad_btn.visible:
			get_viewport().set_input_as_handled()
			_select_tab(Tab.GAMEPAD, true)
			return true

	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kev_nav: InputEventKey = event as InputEventKey
		var kc_nav: int = kev_nav.keycode if kev_nav.keycode != 0 else kev_nav.physical_keycode
		if kc_nav == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			close_panel()
			return true

	return false


func _on_joy_connection_changed(_device: int, _connected: bool) -> void:
	_sync_gamepad_tab_visibility()


func _sync_gamepad_tab_visibility() -> void:
	var has_pad: bool = Input.get_connected_joypads().size() > 0
	if tab_pad_btn != null:
		tab_pad_btn.visible = has_pad
		tab_pad_btn.disabled = not has_pad
	if not has_pad and active_tab == Tab.GAMEPAD:
		cancel_listening()
		_select_tab(Tab.KEYBOARD_MOUSE, visible)
		_refresh_ui("Mando desconectado — mostrando Teclado y Ratón.", Color(1.0, 0.80, 0.36, 1.0))


func _select_tab(tab_id: int, grab_initial_focus: bool = false) -> void:
	if tab_id == Tab.TOUCH:
		return
	if tab_id == Tab.GAMEPAD and Input.get_connected_joypads().is_empty():
		tab_id = Tab.KEYBOARD_MOUSE

	cancel_listening()
	active_tab = tab_id
	if km_container != null:
		km_container.visible = (active_tab == Tab.KEYBOARD_MOUSE)
	if pad_container != null:
		pad_container.visible = (active_tab == Tab.GAMEPAD)

	_apply_tab_visual_states()
	if active_tab == Tab.KEYBOARD_MOUSE:
		_refresh_ui("Teclado y Ratón: selecciona una acción y pulsa tecla o clic (ESC cancela).", Color(0.74, 0.90, 1.0, 0.96))
		if grab_initial_focus and tab_km_btn != null:
			tab_km_btn.grab_focus.call_deferred()
	else:
		_refresh_ui("Mando: pulsa A/✕ en una acción y luego el nuevo botón o gatillo L2/R2.", Color(0.74, 0.96, 0.88, 0.96))
		if grab_initial_focus and tab_pad_btn != null and tab_pad_btn.visible:
			tab_pad_btn.grab_focus.call_deferred()


func _make_tab_style(bg: Color, border: Color, bottom_w: int = 3) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_top = 2
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_bottom = bottom_w
	sb.corner_radius_top_left = 5
	sb.corner_radius_top_right = 5
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb


func _apply_tab_visual_states() -> void:
	if tab_km_btn != null:
		var km_active: bool = (active_tab == Tab.KEYBOARD_MOUSE)
		var st_km: StyleBoxFlat = _make_tab_style(
			Color(0.14, 0.28, 0.46, 0.98) if km_active else Color(0.08, 0.11, 0.20, 0.92),
			Color(0.32, 0.86, 1.0, 1.0) if km_active else Color(0.24, 0.34, 0.52, 0.75),
			4 if km_active else 2
		)
		tab_km_btn.add_theme_stylebox_override("normal", st_km)
		tab_km_btn.add_theme_stylebox_override("hover", st_km)
		tab_km_btn.add_theme_color_override("font_color", Color(0.95, 0.99, 1.0, 1.0) if km_active else Color(0.70, 0.80, 0.94, 0.92))

	if tab_pad_btn != null:
		var pad_active: bool = (active_tab == Tab.GAMEPAD)
		var st_pad: StyleBoxFlat = _make_tab_style(
			Color(0.12, 0.32, 0.36, 0.98) if pad_active else Color(0.08, 0.11, 0.20, 0.92),
			Color(0.36, 0.96, 0.78, 1.0) if pad_active else Color(0.24, 0.34, 0.52, 0.75),
			4 if pad_active else 2
		)
		tab_pad_btn.add_theme_stylebox_override("normal", st_pad)
		tab_pad_btn.add_theme_stylebox_override("hover", st_pad)
		tab_pad_btn.add_theme_color_override("font_color", Color(0.92, 1.0, 0.96, 1.0) if pad_active else Color(0.70, 0.80, 0.94, 0.92))

	if tab_touch_btn != null:
		var st_dis: StyleBoxFlat = _make_tab_style(
			Color(0.11, 0.12, 0.16, 0.78),
			Color(0.28, 0.30, 0.36, 0.55),
			2
		)
		tab_touch_btn.add_theme_stylebox_override("disabled", st_dis)
		tab_touch_btn.add_theme_stylebox_override("normal", st_dis)
		tab_touch_btn.add_theme_color_override("font_disabled_color", Color(0.54, 0.57, 0.64, 0.82))


func _build_ui() -> void:
	if tab_km_btn != null:
		return

	offset_left = (1280.0 - PANEL_W) * 0.5
	offset_top = (720.0 - PANEL_H) * 0.5
	offset_right = offset_left + PANEL_W
	offset_bottom = offset_top + PANEL_H
	color = Color(0.055, 0.07, 0.14, 0.98)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var border_col: Color = Color(0.24, 0.76, 1.0, 0.95)
	for br: Rect2 in [
		Rect2(0.0, 0.0, PANEL_W, 3.0),
		Rect2(0.0, PANEL_H - 3.0, PANEL_W, 3.0),
		Rect2(0.0, 0.0, 3.0, PANEL_H),
		Rect2(PANEL_W - 3.0, 0.0, 3.0, PANEL_H)
	]:
		var b_edge: ColorRect = ColorRect.new()
		b_edge.offset_left = br.position.x
		b_edge.offset_top = br.position.y
		b_edge.offset_right = br.end.x
		b_edge.offset_bottom = br.end.y
		b_edge.color = border_col
		b_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(b_edge)

	var title_lbl: Label = Label.new()
	title_lbl.offset_left = 20.0
	title_lbl.offset_top = 12.0
	title_lbl.offset_right = PANEL_W - 20.0
	title_lbl.offset_bottom = 40.0
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.text = "TECLAS Y CONTROLES"
	title_lbl.add_theme_color_override("font_color", Color(0.90, 0.97, 1.0, 1.0))
	title_lbl.add_theme_font_size_override("font_size", 20)
	add_child(title_lbl)

	# Barra superior fija con 3 botones de pestaña bien alineados
	var tabs_bar: HBoxContainer = HBoxContainer.new()
	tabs_bar.name = "TabsBar"
	tabs_bar.offset_left = 24.0
	tabs_bar.offset_top = 44.0
	tabs_bar.offset_right = PANEL_W - 24.0
	tabs_bar.offset_bottom = 86.0
	tabs_bar.add_theme_constant_override("separation", 10)
	add_child(tabs_bar)

	tab_km_btn = Button.new()
	tab_km_btn.name = "TabKeyboardMouseBtn"
	tab_km_btn.text = "TECLADO Y RATÓN"
	tab_km_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_km_btn.custom_minimum_size = Vector2(210.0, 40.0)
	tab_km_btn.focus_mode = Control.FOCUS_ALL
	tab_km_btn.add_theme_font_size_override("font_size", 14)
	tab_km_btn.pressed.connect(func() -> void: _select_tab(Tab.KEYBOARD_MOUSE, false))
	tabs_bar.add_child(tab_km_btn)

	tab_pad_btn = Button.new()
	tab_pad_btn.name = "TabGamepadBtn"
	tab_pad_btn.text = "MANDO"
	tab_pad_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_pad_btn.custom_minimum_size = Vector2(210.0, 40.0)
	tab_pad_btn.focus_mode = Control.FOCUS_ALL
	tab_pad_btn.add_theme_font_size_override("font_size", 14)
	tab_pad_btn.pressed.connect(func() -> void: _select_tab(Tab.GAMEPAD, false))
	tabs_bar.add_child(tab_pad_btn)

	tab_touch_btn = Button.new()
	tab_touch_btn.name = "TabTouchBtn"
	tab_touch_btn.text = "TÁCTIL  (Próximamente)"
	tab_touch_btn.tooltip_text = "Próximamente"
	tab_touch_btn.disabled = true
	tab_touch_btn.focus_mode = Control.FOCUS_NONE
	tab_touch_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_touch_btn.custom_minimum_size = Vector2(210.0, 40.0)
	tab_touch_btn.add_theme_font_size_override("font_size", 13)
	tabs_bar.add_child(tab_touch_btn)

	status_label = Label.new()
	status_label.offset_left = 24.0
	status_label.offset_top = 90.0
	status_label.offset_right = PANEL_W - 24.0
	status_label.offset_bottom = 118.0
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.add_theme_color_override("font_color", Color(0.74, 0.90, 1.0, 0.96))
	status_label.add_theme_font_size_override("font_size", 13)
	add_child(status_label)

	_build_km_tab_content()
	_build_gamepad_tab_content()

	# Barra inferior: Restaurar pestaña activa por defecto + Volver
	reset_tab_btn = Button.new()
	reset_tab_btn.name = "RestoreDefaultsBtn"
	reset_tab_btn.text = "RESTAURAR POR DEFECTO"
	reset_tab_btn.offset_left = 24.0
	reset_tab_btn.offset_top = PANEL_H - 54.0
	reset_tab_btn.offset_right = 324.0
	reset_tab_btn.offset_bottom = PANEL_H - 14.0
	reset_tab_btn.focus_mode = Control.FOCUS_ALL
	reset_tab_btn.add_theme_color_override("font_color", Color(1.0, 0.78, 0.34, 1.0))
	reset_tab_btn.add_theme_font_size_override("font_size", 13)
	reset_tab_btn.pressed.connect(_on_restore_active_tab_defaults)
	add_child(reset_tab_btn)

	back_btn = Button.new()
	back_btn.name = "BackBtn"
	back_btn.text = "VOLVER"
	back_btn.offset_left = PANEL_W - 214.0
	back_btn.offset_top = PANEL_H - 54.0
	back_btn.offset_right = PANEL_W - 24.0
	back_btn.offset_bottom = PANEL_H - 14.0
	back_btn.focus_mode = Control.FOCUS_ALL
	back_btn.add_theme_color_override("font_color", Color(0.45, 0.92, 1.0, 1.0))
	back_btn.add_theme_font_size_override("font_size", 14)
	back_btn.pressed.connect(close_panel)
	add_child(back_btn)

	_refresh_ui()


func _build_km_tab_content() -> void:
	km_container = Control.new()
	km_container.name = "KeyboardMouseTabContent"
	km_container.offset_left = 24.0
	km_container.offset_top = 122.0
	km_container.offset_right = PANEL_W - 24.0
	km_container.offset_bottom = PANEL_H - 66.0
	add_child(km_container)

	km_scroll = ScrollContainer.new()
	km_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	km_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	km_scroll.follow_focus = true
	km_container.add_child(km_scroll)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 6)
	km_scroll.add_child(vbox)

	km_bind_buttons.clear()
	for entry: Dictionary in GameState.REBINDABLE_ACTIONS:
		var act_name: String = str(entry["action"])
		var act_label: String = str(entry["label"])

		var row: HBoxContainer = HBoxContainer.new()
		row.custom_minimum_size = Vector2(PANEL_W - 68.0, 36.0)
		row.add_theme_constant_override("separation", 10)
		vbox.add_child(row)

		var name_lbl: Label = Label.new()
		name_lbl.text = act_label
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_lbl.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0, 1.0))
		name_lbl.add_theme_font_size_override("font_size", 14)
		row.add_child(name_lbl)

		var bind_btn: Button = Button.new()
		bind_btn.custom_minimum_size = Vector2(215.0, 32.0)
		bind_btn.focus_mode = Control.FOCUS_ALL
		bind_btn.add_theme_font_size_override("font_size", 13)
		bind_btn.pressed.connect(func() -> void: _start_listening(Tab.KEYBOARD_MOUSE, act_name, act_label))
		row.add_child(bind_btn)
		km_bind_buttons[act_name] = bind_btn

		var row_reset_btn: Button = Button.new()
		row_reset_btn.text = "↺"
		row_reset_btn.tooltip_text = "Restablecer tecla por defecto"
		row_reset_btn.custom_minimum_size = Vector2(36.0, 32.0)
		row_reset_btn.focus_mode = Control.FOCUS_ALL
		row_reset_btn.add_theme_color_override("font_color", Color(0.76, 0.86, 1.0, 0.95))
		row_reset_btn.pressed.connect(func() -> void: _on_reset_single_km(act_name, act_label))
		row.add_child(row_reset_btn)


func _build_gamepad_tab_content() -> void:
	pad_container = Control.new()
	pad_container.name = "GamepadTabContent"
	pad_container.visible = false
	pad_container.offset_left = 24.0
	pad_container.offset_top = 122.0
	pad_container.offset_right = PANEL_W - 24.0
	pad_container.offset_bottom = PANEL_H - 66.0
	add_child(pad_container)

	# Barra rápida superior del mando: Deadzone (0.10 - 0.40) + Vibración (Activada / Desactivada)
	var settings_bar: HBoxContainer = HBoxContainer.new()
	settings_bar.offset_left = 0.0
	settings_bar.offset_top = 0.0
	settings_bar.offset_right = PANEL_W - 48.0
	settings_bar.offset_bottom = 38.0
	settings_bar.add_theme_constant_override("separation", 10)
	pad_container.add_child(settings_bar)

	deadzone_value_lbl = Label.new()
	deadzone_value_lbl.text = "DEADZONE: 0.20"
	deadzone_value_lbl.custom_minimum_size = Vector2(128.0, 34.0)
	deadzone_value_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	deadzone_value_lbl.add_theme_color_override("font_color", Color(0.86, 0.96, 1.0, 1.0))
	deadzone_value_lbl.add_theme_font_size_override("font_size", 13)
	settings_bar.add_child(deadzone_value_lbl)

	dz_minus_btn = Button.new()
	dz_minus_btn.text = "−"
	dz_minus_btn.custom_minimum_size = Vector2(34.0, 32.0)
	dz_minus_btn.focus_mode = Control.FOCUS_ALL
	dz_minus_btn.pressed.connect(func() -> void: _step_deadzone(-0.05))
	settings_bar.add_child(dz_minus_btn)

	deadzone_slider = HSlider.new()
	deadzone_slider.min_value = 0.10
	deadzone_slider.max_value = 0.40
	deadzone_slider.step = 0.05
	deadzone_slider.value = GameState.gamepad_deadzone
	deadzone_slider.custom_minimum_size = Vector2(140.0, 32.0)
	deadzone_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	deadzone_slider.focus_mode = Control.FOCUS_ALL
	deadzone_slider.value_changed.connect(_on_deadzone_slider_changed)
	settings_bar.add_child(deadzone_slider)

	dz_plus_btn = Button.new()
	dz_plus_btn.text = "+"
	dz_plus_btn.custom_minimum_size = Vector2(34.0, 32.0)
	dz_plus_btn.focus_mode = Control.FOCUS_ALL
	dz_plus_btn.pressed.connect(func() -> void: _step_deadzone(0.05))
	settings_bar.add_child(dz_plus_btn)

	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_bar.add_child(spacer)

	vibration_btn = Button.new()
	vibration_btn.custom_minimum_size = Vector2(236.0, 32.0)
	vibration_btn.focus_mode = Control.FOCUS_ALL
	vibration_btn.add_theme_font_size_override("font_size", 13)
	vibration_btn.pressed.connect(_on_toggle_vibration_pressed)
	settings_bar.add_child(vibration_btn)

	var info_sticks_lbl: Label = Label.new()
	info_sticks_lbl.offset_left = 0.0
	info_sticks_lbl.offset_top = 40.0
	info_sticks_lbl.offset_right = PANEL_W - 48.0
	info_sticks_lbl.offset_bottom = 60.0
	info_sticks_lbl.text = "Stick Izq. / Cruceta: Mover   |   Stick Der.: Apuntar habilidades"
	info_sticks_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info_sticks_lbl.add_theme_color_override("font_color", Color(0.62, 0.78, 0.94, 0.88))
	info_sticks_lbl.add_theme_font_size_override("font_size", 12)
	pad_container.add_child(info_sticks_lbl)

	pad_scroll = ScrollContainer.new()
	pad_scroll.offset_left = 0.0
	pad_scroll.offset_top = 64.0
	pad_scroll.offset_right = PANEL_W - 48.0
	pad_scroll.offset_bottom = PANEL_H - 188.0
	pad_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pad_scroll.follow_focus = true
	pad_container.add_child(pad_scroll)

	var vbox_pad: VBoxContainer = VBoxContainer.new()
	vbox_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox_pad.add_theme_constant_override("separation", 6)
	pad_scroll.add_child(vbox_pad)

	pad_bind_buttons.clear()
	for gp_entry: Dictionary in GameState.GAMEPAD_REBINDABLE_ACTIONS:
		var act_name: String = str(gp_entry["action"])
		var act_label: String = str(gp_entry["label"])

		var row: HBoxContainer = HBoxContainer.new()
		row.custom_minimum_size = Vector2(PANEL_W - 68.0, 36.0)
		row.add_theme_constant_override("separation", 10)
		vbox_pad.add_child(row)

		var name_lbl: Label = Label.new()
		name_lbl.text = act_label
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_lbl.add_theme_color_override("font_color", Color(0.92, 0.98, 0.96, 1.0))
		name_lbl.add_theme_font_size_override("font_size", 14)
		row.add_child(name_lbl)

		var bind_btn: Button = Button.new()
		bind_btn.custom_minimum_size = Vector2(215.0, 32.0)
		bind_btn.focus_mode = Control.FOCUS_ALL
		bind_btn.add_theme_font_size_override("font_size", 13)
		bind_btn.pressed.connect(func() -> void: _start_listening(Tab.GAMEPAD, act_name, act_label))
		row.add_child(bind_btn)
		pad_bind_buttons[act_name] = bind_btn

		var row_reset_btn: Button = Button.new()
		row_reset_btn.text = "↺"
		row_reset_btn.tooltip_text = "Restablecer botón de mando por defecto"
		row_reset_btn.custom_minimum_size = Vector2(36.0, 32.0)
		row_reset_btn.focus_mode = Control.FOCUS_ALL
		row_reset_btn.add_theme_color_override("font_color", Color(0.72, 0.96, 0.88, 0.95))
		row_reset_btn.pressed.connect(func() -> void: _on_reset_single_gamepad(act_name, act_label))
		row.add_child(row_reset_btn)


func _start_listening(tab_mode: int, action_name: String, action_label: String) -> void:
	listening_tab = tab_mode
	listening_action = action_name
	listening_action_label = action_label
	listening_delay_timer = LISTEN_GUARD_DELAY
	listening_arm_frame = Engine.get_process_frames() + 1
	if tab_mode == Tab.KEYBOARD_MOUSE:
		_refresh_ui("> Pulsa nueva tecla o clic para '%s'... (ESC cancelar) <" % action_label, Color(1.0, 0.88, 0.24, 1.0))
	else:
		_refresh_ui("> Pulsa botón o gatillo (L2/R2) en el mando para '%s'... (ESC cancelar) <" % action_label, Color(1.0, 0.88, 0.24, 1.0))


func _commit_km_rebind(ev: InputEvent) -> void:
	var target_act: String = listening_action
	var target_lbl: String = listening_action_label
	cancel_listening()
	var res: Dictionary = GameState.set_action_binding_from_event(target_act, ev)
	if not bool(res.get("ok", false)):
		_refresh_ui("No se pudo asignar esa entrada de teclado/ratón.", Color(1.0, 0.45, 0.45, 1.0))
		return
	var new_key_str: String = str(res.get("label", ""))
	var conflicts_arr: Array = res.get("conflicts", []) as Array
	if not conflicts_arr.is_empty():
		var parts: PackedStringArray = PackedStringArray()
		for c_item in conflicts_arr:
			parts.append(str(c_item))
		_refresh_ui("⚠ CONFLICTO: '%s' asignada a '%s' (también en: %s)" % [new_key_str, target_lbl, ", ".join(parts)], Color(1.0, 0.36, 0.36, 1.0))
	else:
		_refresh_ui("✔ '%s' asignada a [%s] (guardado en controls_config.cfg)" % [target_lbl, new_key_str], Color(0.42, 1.0, 0.68, 1.0))
	var focus_btn: Button = km_bind_buttons.get(target_act) as Button
	if focus_btn != null:
		focus_btn.grab_focus.call_deferred()


func _commit_gamepad_rebind(ev: InputEvent) -> void:
	var target_act: String = listening_action
	var target_lbl: String = listening_action_label
	cancel_listening()
	var res: Dictionary = GameState.set_gamepad_binding_from_event(target_act, ev)
	if not bool(res.get("ok", false)):
		_refresh_ui("Pulsa un botón válido del mando o un gatillo L2/R2.", Color(1.0, 0.45, 0.45, 1.0))
		return
	var new_btn_str: String = str(res.get("label", ""))
	var conflicts_arr: Array = res.get("conflicts", []) as Array
	if not conflicts_arr.is_empty():
		var parts: PackedStringArray = PackedStringArray()
		for c_item in conflicts_arr:
			parts.append(str(c_item))
		_refresh_ui("⚠ CONFLICTO MANDO: '%s' en '%s' (también en: %s)" % [new_btn_str, target_lbl, ", ".join(parts)], Color(1.0, 0.36, 0.36, 1.0))
	else:
		_refresh_ui("✔ '%s' asignada a [%s] en Mando (guardado)" % [target_lbl, new_btn_str], Color(0.42, 1.0, 0.68, 1.0))
	var focus_btn: Button = pad_bind_buttons.get(target_act) as Button
	if focus_btn != null:
		focus_btn.grab_focus.call_deferred()


func _on_reset_single_km(action_name: String, action_label: String) -> void:
	cancel_listening()
	GameState.reset_single_keybind_to_default(action_name)
	var disp: String = GameState.get_action_binding_display(action_name)
	_refresh_ui("↺ '%s' restablecida a [%s] (Teclado/Ratón)" % [action_label, disp], Color(0.55, 0.92, 1.0, 1.0))


func _on_reset_single_gamepad(action_name: String, action_label: String) -> void:
	cancel_listening()
	GameState.reset_single_gamepad_bind_to_default(action_name)
	var disp: String = GameState.get_gamepad_binding_display(action_name)
	_refresh_ui("↺ '%s' restablecida a [%s] (Mando)" % [action_label, disp], Color(0.55, 0.96, 0.86, 1.0))


func _on_restore_active_tab_defaults() -> void:
	cancel_listening()
	if active_tab == Tab.GAMEPAD:
		GameState.reset_all_gamepad_binds_to_defaults()
		_refresh_ui("✔ Perfil de Mando restablecido por defecto (sin alterar Teclado y Ratón).", Color(0.42, 1.0, 0.68, 1.0))
	else:
		GameState.reset_all_keybinds_to_defaults()
		_refresh_ui("✔ Perfil de Teclado y Ratón restablecido por defecto (sin alterar Mando).", Color(0.42, 1.0, 0.68, 1.0))


func _step_deadzone(delta_dz: float) -> void:
	GameState.set_gamepad_deadzone(GameState.gamepad_deadzone + delta_dz)
	_refresh_ui("Deadzone ajustada a %.2f" % GameState.gamepad_deadzone, Color(0.62, 0.96, 0.90, 1.0))


func _on_deadzone_slider_changed(val: float) -> void:
	if _updating_slider:
		return
	GameState.set_gamepad_deadzone(val)
	_refresh_ui("Deadzone ajustada a %.2f" % GameState.gamepad_deadzone, Color(0.62, 0.96, 0.90, 1.0))


func _on_toggle_vibration_pressed() -> void:
	var next_val: bool = not GameState.gamepad_vibration_enabled
	GameState.set_gamepad_vibration_enabled(next_val, next_val)
	_refresh_ui("Vibración del mando: %s" % ("ACTIVADA" if next_val else "DESACTIVADA"), Color(0.62, 0.96, 0.90, 1.0))


func _refresh_ui(status_msg: String = "", status_col: Color = Color(0.74, 0.90, 1.0, 0.96)) -> void:
	var km_conflicts: Dictionary = GameState.get_all_binding_conflicts()
	for entry: Dictionary in GameState.REBINDABLE_ACTIONS:
		var act_name: String = str(entry["action"])
		var btn: Button = km_bind_buttons.get(act_name) as Button
		if btn == null:
			continue
		if listening_tab == Tab.KEYBOARD_MOUSE and listening_action == act_name:
			btn.text = "> PULSA TECLA... <"
			btn.add_theme_color_override("font_color", Color(1.0, 0.88, 0.24, 1.0))
		else:
			var key_txt: String = GameState.get_action_binding_display(act_name)
			if km_conflicts.has(act_name):
				btn.text = "⚠ [ %s ]" % key_txt
				btn.add_theme_color_override("font_color", Color(1.0, 0.38, 0.38, 1.0))
			else:
				btn.text = "[ %s ]" % key_txt
				btn.add_theme_color_override("font_color", Color(0.92, 0.97, 1.0, 1.0))

	var pad_conflicts: Dictionary = GameState.get_all_gamepad_binding_conflicts()
	for gp_entry: Dictionary in GameState.GAMEPAD_REBINDABLE_ACTIONS:
		var gp_act: String = str(gp_entry["action"])
		var gp_btn: Button = pad_bind_buttons.get(gp_act) as Button
		if gp_btn == null:
			continue
		if listening_tab == Tab.GAMEPAD and listening_action == gp_act:
			gp_btn.text = "> PULSA BOTÓN... <"
			gp_btn.add_theme_color_override("font_color", Color(1.0, 0.88, 0.24, 1.0))
		else:
			var pad_txt: String = GameState.get_gamepad_binding_display(gp_act)
			if pad_conflicts.has(gp_act):
				gp_btn.text = "⚠ [ %s ]" % pad_txt
				gp_btn.add_theme_color_override("font_color", Color(1.0, 0.38, 0.38, 1.0))
			else:
				gp_btn.text = "[ %s ]" % pad_txt
				gp_btn.add_theme_color_override("font_color", Color(0.90, 1.0, 0.96, 1.0))

	if deadzone_value_lbl != null:
		deadzone_value_lbl.text = "DEADZONE: %.2f" % GameState.gamepad_deadzone
	if deadzone_slider != null:
		_updating_slider = true
		deadzone_slider.value = GameState.gamepad_deadzone
		_updating_slider = false
	if vibration_btn != null:
		var vib_on: bool = GameState.gamepad_vibration_enabled
		vibration_btn.text = "VIBRACIÓN: %s" % ("ACTIVADA" if vib_on else "DESACTIVADA")
		vibration_btn.add_theme_color_override("font_color", Color(0.45, 1.0, 0.72, 1.0) if vib_on else Color(0.85, 0.62, 0.62, 1.0))

	if reset_tab_btn != null:
		reset_tab_btn.text = "RESTAURAR MANDO POR DEFECTO" if active_tab == Tab.GAMEPAD else "RESTAURAR POR DEFECTO"

	if status_label != null and not status_msg.is_empty():
		status_label.text = status_msg
		status_label.add_theme_color_override("font_color", status_col)

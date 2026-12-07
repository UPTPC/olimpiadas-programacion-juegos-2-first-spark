extends CanvasLayer
class_name HUD

## HUD Táctico, Minimapa Continuo y Ventanas del Sistema Estilo Solo Leveling (Fase 8)
## - Escala de Vida de 40 HP (VIDA (RYM): X / 40)
## - Ventana Modal de Regreso del Abismo (Tecla G) con confirmación [ SÍ ] / [ NO ] y coste dinámico según Checkpoint Chill
## - Ventana de Notificación del Sistema al Subir de Piso ([ NOTIFICACIÓN DEL SISTEMA — ABSORCIÓN DE PLASMA ])

const BAR_MAX_WIDTH: float = 240.0
const SKILL_BAR_WIDTH: float = 82.0

const COLOR_START: Color = Color("#FACC15")
const COLOR_CHILL: Color = Color("#38BDF8")
const COLOR_TRAP: Color = Color("#EF4444")
const COLOR_BOSS: Color = Color("#881337")
const COLOR_NORMAL: Color = Color(0.38, 0.45, 0.58, 0.94)
const COLOR_CORRIDOR: Color = Color(0.28, 0.34, 0.46, 0.92)
const COLOR_ELEV1_RIM: Color = Color(0.98, 0.78, 0.30, 0.98)
const COLOR_OVERPASS: Color = Color(0.88, 0.68, 0.28, 0.96)

@export_group("Atajos Configurables de Mapa")
@export var toggle_map_action: StringName = &"toggle_map"
@export var toggle_map_fallback_key: Key = KEY_M

var target_hp_ratio: float = 1.0
var trailing_hp_ratio: float = 1.0
var ability_banner_timer: float = 0.0
var cached_player: Player = null

@onready var health_fill: ColorRect = $MarginContainer/PanelBack/HealthFill
@onready var health_damage_trail: ColorRect = $MarginContainer/PanelBack/HealthDamageTrail
@onready var hp_label: Label = $MarginContainer/PanelBack/HPLabel

@onready var stamina_fill: ColorRect = $MarginContainer/PanelBack/StaminaFill
@onready var stamina_label: Label = $MarginContainer/PanelBack/StaminaLabel

@onready var mananita_fill: ColorRect = $MarginContainer/PanelBack/MananitaFill
@onready var mananita_label: Label = $MarginContainer/PanelBack/MananitaLabel

@onready var skill1_fill: ColorRect = $MarginContainer/PanelBack/Skill1Fill
@onready var skill2_fill: ColorRect = $MarginContainer/PanelBack/Skill2Fill
@onready var skill3_fill: ColorRect = $MarginContainer/PanelBack/Skill3Fill

@onready var key_status_label: Label = $MarginContainer/PanelBack/KeyStatusLabel
@onready var damage_stats_label: Label = get_node_or_null("MarginContainer/PanelBack/DamageStatsLabel") as Label
@onready var room_banner_label: Label = get_node_or_null("RoomBannerLabel") as Label
@onready var ability_unlock_banner: ColorRect = get_node_or_null("AbilityUnlockBanner") as ColorRect
@onready var ability_unlock_label: Label = get_node_or_null("AbilityUnlockBanner/AbilityUnlockLabel") as Label
@onready var map_root: Control = get_node_or_null("MapRoot") as Control
@onready var minimap_canvas: Control = get_node_or_null("MapRoot/MinimapContainer") as Control
@onready var minimap_title: Label = get_node_or_null("MapRoot/MinimapContainer/MinimapTitle") as Label
@onready var debug_reveal_btn: Button = get_node_or_null("MapRoot/DebugRevealBtn") as Button
@onready var status_banner: ColorRect = $StatusBanner
@onready var status_label: Label = $StatusBanner/StatusLabel
@onready var death_regenerate_btn: Button = get_node_or_null("StatusBanner/DeathRegenerateBtn") as Button
@onready var death_main_menu_btn: Button = get_node_or_null("StatusBanner/DeathMainMenuBtn") as Button

@onready var abyss_return_modal: ColorRect = $AbyssReturnModal
@onready var abyss_cost_label: Label = $AbyssReturnModal/AbyssCostLabel
@onready var abyss_yes_btn: Button = $AbyssReturnModal/AbyssYesBtn
@onready var abyss_no_btn: Button = $AbyssReturnModal/AbyssNoBtn

@onready var solo_leveling_modal: ColorRect = $SoloLevelingModal
@onready var sl_subtitle_label: Label = $SoloLevelingModal/SLSubtitleLabel
@onready var sl_stats_label: Label = $SoloLevelingModal/SLStatsLabel
@onready var sl_stamina_highlight_label: Label = get_node_or_null("SoloLevelingModal/SLStaminaHighlightLabel") as Label
@onready var sl_accept_btn: Button = $SoloLevelingModal/SLAcceptBtn

@onready var ability_evolution_modal: ColorRect = get_node_or_null("AbilityEvolutionModal") as ColorRect
@onready var evo_title_label: Label = get_node_or_null("AbilityEvolutionModal/EvoTitleLabel") as Label
@onready var evo_subtitle_label: Label = get_node_or_null("AbilityEvolutionModal/EvoSubtitleLabel") as Label
@onready var evo_desc_label: Label = get_node_or_null("AbilityEvolutionModal/EvoDescLabel") as Label
@onready var evo_continue_btn: Button = get_node_or_null("AbilityEvolutionModal/EvoContinueBtn") as Button

var pending_evolution_modal: bool = false
var pending_evolution_type: String = ""

@onready var debug_floor_modal: ColorRect = $DebugFloorModal
@onready var floor1_btn: Button = $DebugFloorModal/Floor1Btn
@onready var floor2_btn: Button = $DebugFloorModal/Floor2Btn
@onready var floor3_btn: Button = $DebugFloorModal/Floor3Btn
@onready var floor4_btn: Button = $DebugFloorModal/Floor4Btn
@onready var boss1_btn: Button = get_node_or_null("DebugFloorModal/Boss1Btn") as Button
@onready var boss2_btn: Button = get_node_or_null("DebugFloorModal/Boss2Btn") as Button
@onready var boss3_btn: Button = get_node_or_null("DebugFloorModal/Boss3Btn") as Button
@onready var boss4_btn: Button = get_node_or_null("DebugFloorModal/Boss4Btn") as Button
@onready var test_3d_realm_btn: Button = get_node_or_null("DebugFloorModal/Test3DRealmBtn") as Button
@onready var test_combat_arena_btn: Button = get_node_or_null("DebugFloorModal/TestCombatArenaBtn") as Button
@onready var debug_close_btn: Button = $DebugFloorModal/DebugCloseBtn

var is_fracturing_to_3d: bool = false
var fracture_overlay: Control = null
var fracture_progress: float = 0.0

# Menú Debug F4: Simulación idempotente de derrota de jefe de piso y aplicación de mejoras/transición
var debug_boss_sim_modal: ColorRect = null
var boss_sim_current_btn: Button = null
var boss_sim_mode_btn: Button = null
var boss_sim_status_label: Label = null
var boss_sim_advance_floor: bool = false


func _ready() -> void:
	_apply_mouse_filter_ignore_recursive(self)
	_setup_interactive_buttons()
	_build_debug_boss_sim_modal()
	_build_input_device_hint()
	if status_banner:
		status_banner.visible = false
	if abyss_return_modal:
		abyss_return_modal.visible = false
	if solo_leveling_modal:
		solo_leveling_modal.visible = false
	if ability_evolution_modal:
		ability_evolution_modal.visible = false
	if debug_floor_modal:
		debug_floor_modal.visible = false
	if ability_unlock_banner:
		ability_unlock_banner.visible = false
	if minimap_canvas:
		minimap_canvas.clip_contents = true
		if not minimap_canvas.draw.is_connected(_on_minimap_draw):
			minimap_canvas.draw.connect(_on_minimap_draw)
	if not GameState.map_updated.is_connected(_on_map_updated):
		GameState.map_updated.connect(_on_map_updated)
	if not GameState.progression_updated.is_connected(_on_progression_updated):
		GameState.progression_updated.connect(_on_progression_updated)
	_connect_entities.call_deferred()
	_refresh_progression_ui(false)
	_refresh_minimap()


var input_hint_label: Label = null


func _build_input_device_hint() -> void:
	input_hint_label = Label.new()
	input_hint_label.name = "InputDeviceHint"
	input_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	input_hint_label.anchor_left = 1.0
	input_hint_label.anchor_right = 1.0
	input_hint_label.anchor_top = 1.0
	input_hint_label.anchor_bottom = 1.0
	input_hint_label.offset_left = -520.0
	input_hint_label.offset_right = -12.0
	input_hint_label.offset_top = -30.0
	input_hint_label.offset_bottom = -8.0
	input_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	input_hint_label.add_theme_font_size_override("font_size", 12)
	input_hint_label.add_theme_color_override("font_color", Color(0.78, 0.92, 1.0, 0.88))
	input_hint_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	input_hint_label.add_theme_constant_override("outline_size", 4)
	add_child(input_hint_label)
	if not GameState.input_device_changed.is_connected(_on_input_device_changed):
		GameState.input_device_changed.connect(_on_input_device_changed)
	_on_input_device_changed(GameState.active_input_device)


func _on_input_device_changed(device: int) -> void:
	if input_hint_label == null:
		return
	if device == GameState.DEVICE_GAMEPAD:
		input_hint_label.text = "[Mando Conectado]  [A/X] Atacar · [B/○] Dash · [X/□] Destello"
		input_hint_label.visible = true
	elif GameState.gamepad_connected:
		input_hint_label.text = "[Mando Conectado]"
		input_hint_label.visible = true
	else:
		input_hint_label.visible = false


func _setup_interactive_buttons() -> void:
	if debug_reveal_btn:
		debug_reveal_btn.mouse_filter = Control.MOUSE_FILTER_STOP
		debug_reveal_btn.focus_mode = Control.FOCUS_ALL
		if not debug_reveal_btn.pressed.is_connected(_on_debug_reveal_pressed):
			debug_reveal_btn.pressed.connect(_on_debug_reveal_pressed)
	if abyss_yes_btn:
		abyss_yes_btn.mouse_filter = Control.MOUSE_FILTER_STOP
		abyss_yes_btn.focus_mode = Control.FOCUS_ALL
		if not abyss_yes_btn.pressed.is_connected(_on_abyss_yes_pressed):
			abyss_yes_btn.pressed.connect(_on_abyss_yes_pressed)
	if abyss_no_btn:
		abyss_no_btn.mouse_filter = Control.MOUSE_FILTER_STOP
		abyss_no_btn.focus_mode = Control.FOCUS_ALL
		if not abyss_no_btn.pressed.is_connected(_on_abyss_no_pressed):
			abyss_no_btn.pressed.connect(_on_abyss_no_pressed)
	if sl_accept_btn:
		sl_accept_btn.mouse_filter = Control.MOUSE_FILTER_STOP
		sl_accept_btn.focus_mode = Control.FOCUS_ALL
		if not sl_accept_btn.pressed.is_connected(_on_sl_accept_pressed):
			sl_accept_btn.pressed.connect(_on_sl_accept_pressed)
	if evo_continue_btn:
		evo_continue_btn.mouse_filter = Control.MOUSE_FILTER_STOP
		evo_continue_btn.focus_mode = Control.FOCUS_ALL
		if not evo_continue_btn.pressed.is_connected(_on_evo_continue_pressed):
			evo_continue_btn.pressed.connect(_on_evo_continue_pressed)

	var floor_btns: Array[Button] = [floor1_btn, floor2_btn, floor3_btn, floor4_btn]
	for idx in range(floor_btns.size()):
		var btn: Button = floor_btns[idx]
		if btn:
			btn.mouse_filter = Control.MOUSE_FILTER_STOP
			btn.focus_mode = Control.FOCUS_ALL
			var floor_num: int = idx + 1
			btn.pressed.connect(func() -> void: _on_debug_teleport_to_floor(floor_num))

	var boss_btns: Array[Button] = [boss1_btn, boss2_btn, boss3_btn, boss4_btn]
	for idx in range(boss_btns.size()):
		var b_btn: Button = boss_btns[idx]
		if b_btn:
			b_btn.mouse_filter = Control.MOUSE_FILTER_STOP
			b_btn.focus_mode = Control.FOCUS_ALL
			var floor_num: int = idx + 1
			b_btn.pressed.connect(func() -> void: _on_debug_teleport_to_boss(floor_num))

	if test_3d_realm_btn:
		test_3d_realm_btn.mouse_filter = Control.MOUSE_FILTER_STOP
		test_3d_realm_btn.focus_mode = Control.FOCUS_ALL
		if not test_3d_realm_btn.pressed.is_connected(_on_debug_open_3d_realm):
			test_3d_realm_btn.pressed.connect(_on_debug_open_3d_realm)

	if test_combat_arena_btn:
		test_combat_arena_btn.mouse_filter = Control.MOUSE_FILTER_STOP
		test_combat_arena_btn.focus_mode = Control.FOCUS_ALL
		if not test_combat_arena_btn.pressed.is_connected(_on_debug_open_test_combat_arena):
			test_combat_arena_btn.pressed.connect(_on_debug_open_test_combat_arena)

	if debug_close_btn:
		debug_close_btn.mouse_filter = Control.MOUSE_FILTER_STOP
		debug_close_btn.focus_mode = Control.FOCUS_ALL
		if not debug_close_btn.pressed.is_connected(_close_debug_floor_modal):
			debug_close_btn.pressed.connect(_close_debug_floor_modal)

	if death_regenerate_btn:
		death_regenerate_btn.mouse_filter = Control.MOUSE_FILTER_STOP
		death_regenerate_btn.focus_mode = Control.FOCUS_ALL
		if not death_regenerate_btn.pressed.is_connected(_on_death_regenerate_pressed):
			death_regenerate_btn.pressed.connect(_on_death_regenerate_pressed)

	if death_main_menu_btn:
		death_main_menu_btn.mouse_filter = Control.MOUSE_FILTER_STOP
		death_main_menu_btn.focus_mode = Control.FOCUS_ALL
		if not death_main_menu_btn.pressed.is_connected(_on_death_main_menu_pressed):
			death_main_menu_btn.pressed.connect(_on_death_main_menu_pressed)


func _input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B:
		if debug_boss_sim_modal and debug_boss_sim_modal.visible:
			get_viewport().set_input_as_handled()
			_close_debug_boss_sim_modal()
			return
		if debug_floor_modal and debug_floor_modal.visible:
			get_viewport().set_input_as_handled()
			_close_debug_floor_modal()
			return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: int = event.keycode if event.keycode != 0 else event.physical_keycode
		if kc == KEY_F2:
			get_viewport().set_input_as_handled()
			_toggle_debug_floor_modal()
			return
		if kc == KEY_F4:
			get_viewport().set_input_as_handled()
			_toggle_debug_boss_sim_modal()
			return
		if debug_boss_sim_modal and debug_boss_sim_modal.visible and kc == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_close_debug_boss_sim_modal()
			return
		if debug_floor_modal and debug_floor_modal.visible and kc == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_close_debug_floor_modal()
			return


func _toggle_debug_floor_modal() -> void:
	if debug_floor_modal == null:
		return
	if debug_floor_modal.visible:
		_close_debug_floor_modal()
	else:
		_open_debug_floor_modal()


func _open_debug_floor_modal() -> void:
	if debug_floor_modal == null:
		return
	if debug_boss_sim_modal and debug_boss_sim_modal.visible:
		debug_boss_sim_modal.visible = false
	if abyss_return_modal and abyss_return_modal.visible:
		abyss_return_modal.visible = false
	if (solo_leveling_modal and solo_leveling_modal.visible) or (ability_evolution_modal and ability_evolution_modal.visible):
		return
	_refresh_debug_floor_buttons()
	debug_floor_modal.visible = true
	GameState.focus_first_button(debug_floor_modal)
	if cached_player and is_instance_valid(cached_player):
		cached_player.modal_movement_locked = true


func _close_debug_floor_modal() -> void:
	if debug_floor_modal:
		debug_floor_modal.visible = false
	if cached_player and is_instance_valid(cached_player):
		var any_other_modal: bool = (
			(abyss_return_modal != null and abyss_return_modal.visible)
			or (solo_leveling_modal != null and solo_leveling_modal.visible)
			or (ability_evolution_modal != null and ability_evolution_modal.visible)
			or (debug_boss_sim_modal != null and debug_boss_sim_modal.visible)
		)
		cached_player.modal_movement_locked = any_other_modal


func _build_debug_boss_sim_modal() -> void:
	if debug_boss_sim_modal != null and is_instance_valid(debug_boss_sim_modal):
		return
	var panel_w: float = 590.0
	var panel_h: float = 414.0
	debug_boss_sim_modal = ColorRect.new()
	debug_boss_sim_modal.name = "DebugBossSimModal"
	debug_boss_sim_modal.visible = false
	debug_boss_sim_modal.offset_left = 345.0
	debug_boss_sim_modal.offset_top = 152.0
	debug_boss_sim_modal.offset_right = 345.0 + panel_w
	debug_boss_sim_modal.offset_bottom = 152.0 + panel_h
	debug_boss_sim_modal.color = Color(0.045, 0.062, 0.125, 0.95)
	debug_boss_sim_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(debug_boss_sim_modal)

	var border_col: Color = Color(1.0, 0.82, 0.24, 1.0)
	var borders: Array[Rect2] = [
		Rect2(0.0, 0.0, panel_w, 3.0),
		Rect2(0.0, panel_h - 3.0, panel_w, 3.0),
		Rect2(0.0, 0.0, 3.0, panel_h),
		Rect2(panel_w - 3.0, 0.0, 3.0, panel_h)
	]
	for br: Rect2 in borders:
		var b_rect: ColorRect = ColorRect.new()
		b_rect.offset_left = br.position.x
		b_rect.offset_top = br.position.y
		b_rect.offset_right = br.end.x
		b_rect.offset_bottom = br.end.y
		b_rect.color = border_col
		b_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		debug_boss_sim_modal.add_child(b_rect)

	var header: Label = Label.new()
	header.offset_left = 16.0
	header.offset_top = 14.0
	header.offset_right = panel_w - 16.0
	header.offset_bottom = 42.0
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.text = "[ DEBUG F4 — SIMULAR DERROTA DE JEFE Y MEJORAS ]"
	header.add_theme_color_override("font_color", Color(1.0, 0.86, 0.28, 1.0))
	header.add_theme_font_size_override("font_size", 15)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	debug_boss_sim_modal.add_child(header)

	boss_sim_status_label = Label.new()
	boss_sim_status_label.offset_left = 18.0
	boss_sim_status_label.offset_top = 42.0
	boss_sim_status_label.offset_right = panel_w - 18.0
	boss_sim_status_label.offset_bottom = 68.0
	boss_sim_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_sim_status_label.add_theme_color_override("font_color", Color(0.76, 0.92, 1.0, 0.95))
	boss_sim_status_label.add_theme_font_size_override("font_size", 12)
	boss_sim_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	debug_boss_sim_modal.add_child(boss_sim_status_label)

	var y_cur: float = 76.0
	boss_sim_current_btn = _create_boss_sim_btn(
		"⚡ Simular Derrota Jefe del Piso Actual",
		Rect2(28.0, y_cur, panel_w - 56.0, 36.0),
		Color(1.0, 0.90, 0.36, 1.0)
	)
	boss_sim_current_btn.pressed.connect(func() -> void:
		_on_boss_sim_trigger(clampi(GameState.current_floor, 1, 3))
	)
	y_cur += 44.0

	var b_p1: Button = _create_boss_sim_btn(
		"1. Jefe Piso 1 (Rey Gólem -> Piso 2): 60 HP | Filo 16 | Destello 28 + Evo",
		Rect2(28.0, y_cur, panel_w - 56.0, 34.0),
		Color(0.86, 0.92, 1.0, 1.0)
	)
	b_p1.pressed.connect(func() -> void: _on_boss_sim_trigger(1))
	y_cur += 40.0

	var b_p2: Button = _create_boss_sim_btn(
		"2. Jefe Piso 2 (Acuarium -> Piso 3): 90 HP | Filo 24 | Destello 42 | +30% Vel | 150 Est (+50)",
		Rect2(28.0, y_cur, panel_w - 56.0, 34.0),
		Color(0.45, 0.94, 1.0, 1.0)
	)
	b_p2.pressed.connect(func() -> void: _on_boss_sim_trigger(2))
	y_cur += 40.0

	var b_p3: Button = _create_boss_sim_btn(
		"3. Jefa Piso 3 (Céfira — Aire/Viento -> Piso 4): Resonancia de Plasma Piso 4",
		Rect2(28.0, y_cur, panel_w - 56.0, 34.0),
		Color(0.86, 0.68, 1.0, 1.0)
	)
	b_p3.pressed.connect(func() -> void: _on_boss_sim_trigger(3))
	y_cur += 48.0

	boss_sim_mode_btn = _create_boss_sim_btn(
		"Modo: [SOLO APLICAR MEJORAS Y PANTALLAS AQUÍ]",
		Rect2(28.0, y_cur, panel_w - 56.0, 34.0),
		Color(0.42, 1.0, 0.68, 1.0)
	)
	boss_sim_mode_btn.pressed.connect(_on_boss_sim_mode_toggled)
	y_cur += 44.0

	var b_reset: Button = _create_boss_sim_btn(
		"Restablecer a Base Piso 1 (40 HP | 12 | 22 | 100% Estamina)",
		Rect2(28.0, y_cur, panel_w - 56.0, 32.0),
		Color(1.0, 0.66, 0.52, 1.0)
	)
	b_reset.pressed.connect(_on_boss_sim_reset_baseline)
	y_cur += 42.0

	var b_close: Button = _create_boss_sim_btn(
		"[ CERRAR (ESC / F4) ]",
		Rect2(195.0, y_cur, 200.0, 34.0),
		Color(0.74, 0.84, 0.98, 1.0)
	)
	b_close.pressed.connect(_close_debug_boss_sim_modal)


func _create_boss_sim_btn(txt: String, rect: Rect2, font_col: Color) -> Button:
	var btn: Button = Button.new()
	btn.text = txt
	btn.offset_left = rect.position.x
	btn.offset_top = rect.position.y
	btn.offset_right = rect.end.x
	btn.offset_bottom = rect.end.y
	btn.focus_mode = Control.FOCUS_ALL
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_font_size_override("font_size", 12)
	debug_boss_sim_modal.add_child(btn)
	return btn


func _toggle_debug_boss_sim_modal() -> void:
	if debug_boss_sim_modal == null:
		return
	if debug_boss_sim_modal.visible:
		_close_debug_boss_sim_modal()
	else:
		_open_debug_boss_sim_modal()


func _open_debug_boss_sim_modal() -> void:
	if debug_boss_sim_modal == null:
		return
	if debug_floor_modal and debug_floor_modal.visible:
		debug_floor_modal.visible = false
	if abyss_return_modal and abyss_return_modal.visible:
		abyss_return_modal.visible = false
	if (solo_leveling_modal and solo_leveling_modal.visible) or (ability_evolution_modal and ability_evolution_modal.visible):
		return
	_refresh_debug_boss_sim_ui()
	debug_boss_sim_modal.visible = true
	GameState.focus_first_button(debug_boss_sim_modal)
	if cached_player and is_instance_valid(cached_player):
		cached_player.modal_movement_locked = true


func _close_debug_boss_sim_modal() -> void:
	if debug_boss_sim_modal:
		debug_boss_sim_modal.visible = false
	if cached_player and is_instance_valid(cached_player):
		var any_other_modal: bool = (
			(abyss_return_modal != null and abyss_return_modal.visible)
			or (solo_leveling_modal != null and solo_leveling_modal.visible)
			or (ability_evolution_modal != null and ability_evolution_modal.visible)
			or (debug_floor_modal != null and debug_floor_modal.visible)
		)
		cached_player.modal_movement_locked = any_other_modal


func _refresh_debug_boss_sim_ui() -> void:
	var curr_boss_fl: int = clampi(GameState.current_floor, 1, 3)
	if boss_sim_status_label:
		boss_sim_status_label.text = "Piso Actual: %d  |  HP: %d  |  Filo: %d  |  Destello: %d  |  Estamina: %d%% (sin duplicar bonos)" % [
			GameState.current_floor,
			int(round(GameState.player_max_hp)),
			int(round(GameState.player_basic_damage)),
			int(round(GameState.player_black_flash_damage)),
			int(round(GameState.player_max_stamina))
		]
	if boss_sim_current_btn:
		boss_sim_current_btn.text = "⚡ Simular Derrota Jefe Actual (Piso %d -> Piso %d)" % [curr_boss_fl, curr_boss_fl + 1]
	if boss_sim_mode_btn:
		if boss_sim_advance_floor:
			boss_sim_mode_btn.text = "Modo: [APLICAR MEJORAS Y AVANZAR A LA ESCENA DEL SIGUIENTE PISO]"
			boss_sim_mode_btn.add_theme_color_override("font_color", Color(1.0, 0.84, 0.32, 1.0))
		else:
			boss_sim_mode_btn.text = "Modo: [SOLO APLICAR MEJORAS Y MOSTRAR PANTALLAS AQUÍ]"
			boss_sim_mode_btn.add_theme_color_override("font_color", Color(0.42, 1.0, 0.68, 1.0))


func _on_boss_sim_mode_toggled() -> void:
	boss_sim_advance_floor = not boss_sim_advance_floor
	_refresh_debug_boss_sim_ui()


func _on_boss_sim_trigger(defeated_boss_floor: int) -> void:
	_close_debug_boss_sim_modal()
	var res: Dictionary = GameState.simulate_boss_defeat_progression(defeated_boss_floor, cached_player, boss_sim_advance_floor)
	if boss_sim_advance_floor:
		var next_path: String = str(res.get("scene_path", ""))
		if not next_path.is_empty() and ResourceLoader.exists(next_path):
			if cached_player and is_instance_valid(cached_player):
				cached_player.modal_movement_locked = false
			get_tree().paused = false
			get_tree().change_scene_to_file(next_path)
			return
	_show_solo_leveling_notification()


func _on_boss_sim_reset_baseline() -> void:
	GameState.reset_player_to_floor1_baseline(cached_player)
	_refresh_debug_boss_sim_ui()
	_refresh_progression_ui(false)


func _refresh_debug_floor_buttons() -> void:
	var labels: Array[String] = [
		"Piso 1 — Sólido",
		"Piso 2 — Líquido",
		"Piso 3 — Gaseoso",
		"Piso 4 — Plasma"
	]
	var btns: Array[Button] = [floor1_btn, floor2_btn, floor3_btn, floor4_btn]
	for idx in range(btns.size()):
		if btns[idx]:
			var is_curr: bool = (GameState.current_floor == idx + 1)
			btns[idx].text = "%s%s" % [labels[idx], "  [ACTUAL]" if is_curr else ""]
	if test_3d_realm_btn:
		test_3d_realm_btn.visible = ResourceLoader.exists("res://scenes/test_3d_realm.tscn")
	if test_combat_arena_btn:
		test_combat_arena_btn.visible = ResourceLoader.exists("res://scenes/test_combat_arena.tscn")


func _on_debug_teleport_to_floor(floor_num: int) -> void:
	_close_debug_floor_modal()
	if cached_player and is_instance_valid(cached_player):
		cached_player.modal_movement_locked = false
		GameState.save_player_state(cached_player)
	get_tree().paused = false
	var target_scene_path: String = GameState.teleport_to_floor(floor_num, false)
	if ResourceLoader.exists(target_scene_path):
		get_tree().change_scene_to_file(target_scene_path)


func _on_debug_teleport_to_boss(floor_num: int) -> void:
	_close_debug_floor_modal()
	if cached_player and is_instance_valid(cached_player):
		cached_player.modal_movement_locked = false
		GameState.save_player_state(cached_player)
	get_tree().paused = false
	var target_scene_path: String = GameState.teleport_to_floor_boss(floor_num)
	if ResourceLoader.exists(target_scene_path):
		get_tree().change_scene_to_file(target_scene_path)


func _on_debug_open_3d_realm() -> void:
	if is_fracturing_to_3d or not ResourceLoader.exists("res://scenes/test_3d_realm.tscn"):
		return
	is_fracturing_to_3d = true
	_close_debug_floor_modal()

	var current_scene_path: String = ""
	if get_tree() != null and get_tree().current_scene != null:
		current_scene_path = get_tree().current_scene.scene_file_path

	if cached_player and is_instance_valid(cached_player):
		cached_player.modal_movement_locked = true
		cached_player.add_camera_shake(9.0)
	GameState.prepare_3d_realm_entry(cached_player, current_scene_path)
	get_tree().paused = false

	_play_reality_fracture_transition_to_3d()


func _on_debug_open_test_combat_arena() -> void:
	_close_debug_floor_modal()
	if not ResourceLoader.exists("res://scenes/test_combat_arena.tscn"):
		return
	var current_scene_path: String = ""
	if get_tree() != null and get_tree().current_scene != null:
		current_scene_path = get_tree().current_scene.scene_file_path
	if cached_player and is_instance_valid(cached_player):
		cached_player.modal_movement_locked = false
		GameState.save_player_state(cached_player)
	if current_scene_path != "res://scenes/test_combat_arena.tscn" and current_scene_path != "res://scenes/test_3d_realm.tscn":
		GameState.prepare_3d_realm_entry(cached_player, current_scene_path)
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/test_combat_arena.tscn")


func _play_reality_fracture_transition_to_3d() -> void:
	if fracture_overlay != null and is_instance_valid(fracture_overlay):
		fracture_overlay.queue_free()

	fracture_overlay = Control.new()
	fracture_overlay.name = "RealityFractureOverlay"
	fracture_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	fracture_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fracture_overlay.z_index = 200
	fracture_overlay.draw.connect(_on_fracture_overlay_draw)
	add_child(fracture_overlay)

	fracture_progress = 0.0
	var tw: Tween = create_tween()
	tw.tween_method(_set_fracture_progress, 0.0, 1.0, 0.42).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.finished.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/test_3d_realm.tscn")
	)


func _set_fracture_progress(p: float) -> void:
	fracture_progress = clampf(p, 0.0, 1.0)
	if fracture_overlay != null and is_instance_valid(fracture_overlay):
		fracture_overlay.queue_redraw()


func _on_fracture_overlay_draw() -> void:
	if fracture_overlay == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var center: Vector2 = vp * 0.5
	var p: float = fracture_progress

	# Viñeta de plasma oscura + distorsión cromática expansiva
	fracture_overlay.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.06, 0.01, 0.12, 0.18 + 0.80 * p))
	if p > 0.72:
		var flash_a: float = clampf((p - 0.72) / 0.28, 0.0, 1.0)
		fracture_overlay.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.95, 0.18, 0.48, flash_a * 0.55))

	# Grietas fractales rojas y moradas irradiando desde el centro de la pantalla
	var crack_angles: Array[float] = [-2.85, -2.1, -1.35, -0.55, 0.18, 0.92, 1.72, 2.48]
	var max_len: float = vp.length() * 0.65 * clampf(p * 1.35, 0.05, 1.0)
	for idx in range(crack_angles.size()):
		var ang: float = crack_angles[idx]
		var dir: Vector2 = Vector2.from_angle(ang)
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		var p0: Vector2 = center
		var p1: Vector2 = center + dir * (max_len * 0.35) + perp * (sin(float(idx) * 2.3) * 28.0)
		var p2: Vector2 = center + dir * (max_len * 0.70) - perp * (cos(float(idx) * 1.7) * 34.0)
		var p3: Vector2 = center + dir * max_len
		var col: Color = Color(1.0, 0.18, 0.36, 0.95) if (idx % 2 == 0) else Color(0.76, 0.28, 1.0, 0.95)
		var w: float = 2.0 + p * 6.5
		fracture_overlay.draw_line(p0, p1, col, w)
		fracture_overlay.draw_line(p1, p2, col, w * 0.85)
		fracture_overlay.draw_line(p2, p3, col, w * 0.65)
		fracture_overlay.draw_line(p0, p1, Color(1.0, 0.85, 0.95, 0.85), maxf(1.0, w * 0.3))

	# Anillo central de ruptura
	fracture_overlay.draw_arc(center, 40.0 + p * 380.0, 0.0, TAU, 36, Color(0.96, 0.24, 0.58, 0.9 * (1.0 - p * 0.35)), 4.0 + p * 5.0)
	var font: Font = ThemeDB.fallback_font
	if font:
		fracture_overlay.draw_string(
			font,
			Vector2(center.x - 240.0, center.y - 12.0),
			"[ PODER PROHIBIDO — FRACTURA DE REALIDAD ]",
			HORIZONTAL_ALIGNMENT_CENTER,
			480.0,
			18,
			Color(1.0, 0.88, 0.96, clampf(p * 2.2, 0.0, 1.0))
		)


func _is_camera_test_scene() -> bool:
	return get_tree() != null and get_tree().current_scene != null and get_tree().current_scene.name == "CameraZonesTest"


func _is_combat_test_scene() -> bool:
	if get_tree() == null or get_tree().current_scene == null:
		return false
	var sc_name: String = get_tree().current_scene.name
	return sc_name == "TestCombatArena" or sc_name == "ExhibitionGallery"


func set_room_banner(banner_text: String) -> void:
	var lbl: Label = room_banner_label if room_banner_label != null else (get_node_or_null("RoomBannerLabel") as Label)
	if lbl != null:
		lbl.text = banner_text


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: int = event.keycode if event.keycode != 0 else event.physical_keycode
		if ability_evolution_modal and ability_evolution_modal.visible:
			if kc == KEY_ENTER or kc == KEY_KP_ENTER or kc == KEY_SPACE:
				get_viewport().set_input_as_handled()
				_on_evo_continue_pressed()
				return
		if solo_leveling_modal and solo_leveling_modal.visible:
			if kc == KEY_ENTER or kc == KEY_KP_ENTER or kc == KEY_SPACE:
				get_viewport().set_input_as_handled()
				_on_sl_accept_pressed()
				return
		if abyss_return_modal and abyss_return_modal.visible:
			if kc == KEY_ENTER or kc == KEY_KP_ENTER:
				get_viewport().set_input_as_handled()
				_on_abyss_yes_pressed()
				return
			elif kc == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				_on_abyss_no_pressed()
				return
		if InputMap.has_action(toggle_map_action) and event.is_action_pressed(toggle_map_action):
			get_viewport().set_input_as_handled()
			_toggle_map_visibility()
			return
		elif not InputMap.has_action(toggle_map_action) and kc == toggle_map_fallback_key:
			get_viewport().set_input_as_handled()
			_toggle_map_visibility()
			return
		if kc == KEY_F1:
			get_viewport().set_input_as_handled()
			_on_debug_reveal_pressed()


func _toggle_map_visibility() -> void:
	# En el Piso 4 (El Serafín) y en el Mapa de Pruebas el minimapa permanece oculto automáticamente
	if GameState.is_fixed_floor() or _is_combat_test_scene():
		_apply_map_visibility()
		return
	GameState.map_visible_preference = not GameState.map_visible_preference
	_apply_map_visibility()


func _apply_map_visibility() -> void:
	var allow_map: bool = (not GameState.is_fixed_floor()) and (not _is_combat_test_scene()) and GameState.map_visible_preference
	if map_root:
		map_root.visible = allow_map
		map_root.process_mode = Node.PROCESS_MODE_INHERIT if allow_map else Node.PROCESS_MODE_DISABLED
	if minimap_canvas:
		minimap_canvas.visible = allow_map
		if allow_map:
			minimap_canvas.queue_redraw()
	if debug_reveal_btn:
		debug_reveal_btn.visible = allow_map and (not _is_camera_test_scene())
		debug_reveal_btn.disabled = not allow_map


func _on_debug_reveal_pressed() -> void:
	if GameState.is_fixed_floor():
		return
	if not GameState.map_visible_preference:
		GameState.map_visible_preference = true
	GameState.toggle_debug_reveal_map()
	_refresh_minimap()


func _apply_mouse_filter_ignore_recursive(node: Node) -> void:
	if node is Control:
		if node is Button:
			(node as Control).mouse_filter = Control.MOUSE_FILTER_STOP
		else:
			(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_apply_mouse_filter_ignore_recursive(child)


func _connect_entities() -> void:
	var player_node: Node = get_tree().get_first_node_in_group("player")
	if player_node is Player:
		cached_player = player_node as Player
		if not cached_player.health_changed.is_connected(_on_player_health_changed):
			cached_player.health_changed.connect(_on_player_health_changed)
		if not cached_player.stamina_changed.is_connected(_on_player_stamina_changed):
			cached_player.stamina_changed.connect(_on_player_stamina_changed)
		if not cached_player.mananita_changed.is_connected(_on_player_mananita_changed):
			cached_player.mananita_changed.connect(_on_player_mananita_changed)
		if not cached_player.skill_cooldowns_changed.is_connected(_on_skill_cooldowns_changed):
			cached_player.skill_cooldowns_changed.connect(_on_skill_cooldowns_changed)
		if not cached_player.key_status_changed.is_connected(_on_key_status_changed):
			cached_player.key_status_changed.connect(_on_key_status_changed)
		if not cached_player.player_died.is_connected(_on_player_died):
			cached_player.player_died.connect(_on_player_died)
		if not cached_player.abyss_return_modal_requested.is_connected(_on_abyss_return_modal_requested):
			cached_player.abyss_return_modal_requested.connect(_on_abyss_return_modal_requested)

		_on_player_health_changed(cached_player.current_health, cached_player.max_health)
		_on_player_stamina_changed(cached_player.current_stamina, cached_player.max_stamina)
		_on_player_mananita_changed(cached_player.current_mananita, cached_player.max_mananita)
		_on_key_status_changed(cached_player.has_room_key)

		# Fase 8 (Sección 3): Si acabamos de subir de piso, mostrar la Ventana de Notificación del Sistema antes de liberar el movimiento
		if GameState.pending_level_up_notification:
			_show_solo_leveling_notification()


func _on_abyss_return_modal_requested() -> void:
	if (solo_leveling_modal and solo_leveling_modal.visible) or (ability_evolution_modal and ability_evolution_modal.visible):
		return
	if abyss_return_modal == null:
		return
	var has_chill_checkpoint: bool = GameState.has_chill_checkpoint_on_floor()
	if abyss_cost_label:
		if has_chill_checkpoint:
			abyss_cost_label.text = "DESTINO: Última Sala Chill (Santuario Activo)\nCANALIZACIÓN: 2.0 segundos inmóvil (se cancela al recibir daño)\nCOSTE: 50% de Mananita + 50% de Estamina"
		else:
			abyss_cost_label.text = "DESTINO: Sala 0 (Inicio del Piso — Sin Checkpoint Chill activo)\nCANALIZACIÓN: 2.0 segundos inmóvil (se cancela al recibir daño)\nCOSTE: 100% de Mananita + 100% de Estamina + 10.0 HP (5 Corazones)"
	abyss_return_modal.visible = true
	GameState.focus_first_button(abyss_return_modal)
	if cached_player and is_instance_valid(cached_player):
		cached_player.modal_movement_locked = true


func _on_abyss_yes_pressed() -> void:
	if abyss_return_modal:
		abyss_return_modal.visible = false
	if cached_player and is_instance_valid(cached_player):
		cached_player.modal_movement_locked = false
		cached_player.start_abyss_return_channel()



func _on_abyss_no_pressed() -> void:
	if abyss_return_modal:
		abyss_return_modal.visible = false
	if cached_player and is_instance_valid(cached_player):
		cached_player.modal_movement_locked = false


func _show_solo_leveling_notification() -> void:
	if solo_leveling_modal == null:
		return
	var stats: Dictionary = GameState.level_up_stats
	var fl: int = int(stats.get("new_floor", GameState.current_floor))
	var prev_hp: int = int(round(float(stats.get("prev_hp", 40.0))))
	var add_hp: int = int(round(float(stats.get("hp_inc", 20.0))))
	var new_hp: int = int(round(float(stats.get("new_hp", GameState.player_max_hp))))
	var prev_spd: int = int(round(float(stats.get("prev_vel", 240.0))))
	var add_spd: int = int(round(float(stats.get("vel_inc", 15.0))))
	var new_spd: int = int(round(float(stats.get("new_vel", GameState.player_move_speed))))
	var vel_pct: int = int(round(float(stats.get("vel_bonus_pct", 0))))
	var prev_st: int = int(round(float(stats.get("prev_stamina", 100.0))))
	var add_st: int = int(round(float(stats.get("stamina_inc", 0.0))))
	var new_st: int = int(round(float(stats.get("new_stamina", GameState.player_max_stamina))))
	var st_pct: int = int(round(float(stats.get("stamina_bonus_pct", 0))))
	var prev_basic: int = int(round(float(stats.get("prev_basic_dmg", 12.0))))
	var add_basic: int = int(round(float(stats.get("basic_dmg_inc", 4.0))))
	var new_basic: int = int(round(float(stats.get("new_basic_dmg", GameState.player_basic_damage))))
	var prev_bf: int = int(round(float(stats.get("prev_bf_dmg", 22.0))))
	var add_bf: int = int(round(float(stats.get("bf_dmg_inc", 6.0))))
	var new_bf: int = int(round(float(stats.get("new_bf_dmg", GameState.player_black_flash_damage))))
	var prev_dashes: int = int(stats.get("prev_dashes", 2))
	var new_dashes: int = int(stats.get("new_dashes", GameState.player_max_dashes))
	var unlocked_txt: String = str(stats.get("unlocked_ability", ""))

	if sl_subtitle_label:
		sl_subtitle_label.text = "Has purificado al guardián y avanzado al Piso %d. Estadísticas mejoradas:" % fl
	if sl_stats_label:
		var lines: String = (
			"HP Máximo: %d HP -> %d HP (+%d HP)\n" % [prev_hp, new_hp, add_hp]
			+ "Filo de K-Setsúna: %d -> %d de daño (+%d)\n" % [prev_basic, new_basic, add_basic]
			+ "Destello Negro: %d -> %d de daño (+%d)\n" % [prev_bf, new_bf, add_bf]
		)
		if new_dashes > prev_dashes:
			lines += "Max Dashes: %d -> %d\n" % [prev_dashes, new_dashes]
		if vel_pct > 0:
			lines += "Velocidad Base: %d -> %d (+%d | +%d%%)" % [prev_spd, new_spd, add_spd, vel_pct]
		else:
			lines += "Velocidad Base: %d -> %d (+%d)" % [prev_spd, new_spd, add_spd]
		var r2: int = int(stats.get("red_2r_wins", 0))
		var r3: int = int(stats.get("red_3r_wins", 0))
		var r_pct: int = int(stats.get("red_bonus_pct", 0))
		if r2 > 0 or r3 > 0:
			lines += "\nBono Cámaras Rojas (%d×2R, %d×3R [1.25×]): +%d%% extra" % [r2, r3, r_pct]
		sl_stats_label.text = lines

	# Destaque visual de Estamina un poco más abajo con color llamativo (ámbar dorado brillante)
	if sl_stamina_highlight_label:
		if add_st > 0 or st_pct > 0:
			sl_stamina_highlight_label.text = "★ ESTAMINA MÁXIMA: %d -> %d (+%d) ★" % [
				prev_st,
				new_st,
				add_st if add_st > 0 else st_pct
			]
			sl_stamina_highlight_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.16, 1.0))
			sl_stamina_highlight_label.visible = true
		else:
			sl_stamina_highlight_label.visible = false

	# Pantalla aparte tras aceptar la pantalla principal:
	# - Piso 1 -> Piso 2: evolución de Destello Negro
	# - Piso 2 -> Piso 3: evolución de Reflejo del Vacío ([E])
	if fl == 3 or unlocked_txt.begins_with("REFLEJO DEL VACÍO"):
		pending_evolution_type = "void_reflect"
		pending_evolution_modal = true
	elif fl == 2 or unlocked_txt.begins_with("DESTELLO NEGRO"):
		pending_evolution_type = "black_flash"
		pending_evolution_modal = true
	else:
		pending_evolution_type = ""
		pending_evolution_modal = false

	# Ocultar el banner superior para evitar repetir el mismo mensaje arriba y en el centro
	if ability_unlock_banner:
		ability_unlock_banner.visible = false
	ability_banner_timer = 0.0

	_refresh_progression_ui(false)
	if ability_evolution_modal:
		ability_evolution_modal.visible = false
	solo_leveling_modal.visible = true
	GameState.focus_first_button(solo_leveling_modal)
	GameState.gamepad_rumble(0.6, 0.85, 0.18)
	if cached_player and is_instance_valid(cached_player):
		cached_player.modal_movement_locked = true


func _on_sl_accept_pressed() -> void:
	if solo_leveling_modal:
		solo_leveling_modal.visible = false
	if pending_evolution_modal and ability_evolution_modal != null:
		pending_evolution_modal = false
		_show_ability_evolution_screen()
		return
	if ability_evolution_modal:
		ability_evolution_modal.visible = false
	GameState.pending_level_up_notification = false
	if cached_player and is_instance_valid(cached_player):
		cached_player.modal_movement_locked = false


func _show_ability_evolution_screen() -> void:
	if ability_evolution_modal == null:
		GameState.pending_level_up_notification = false
		if cached_player and is_instance_valid(cached_player):
			cached_player.modal_movement_locked = false
		return
	if pending_evolution_type == "void_reflect":
		if evo_title_label:
			evo_title_label.text = "REFLEJO DEL VACÍO EVOLUCIONÓ"
			evo_title_label.add_theme_color_override("font_color", Color(0.32, 0.92, 1.0, 1.0))
		if evo_subtitle_label:
			evo_subtitle_label.text = "El plasma líquido del guardián despertó nuevas propiedades en [E]:"
		if evo_desc_label:
			evo_desc_label.text = (
				"• Onda expansiva de empuje: repele con fuerza controlada (+25%) a los enemigos cercanos (incluidos gólems) para abrir espacio.\n\n"
				+ "• Stun de 1.5s: al terminar el recorrido del empuje, las unidades quedan aturdidas durante 1.5 segundos.\n\n"
				+ "• Factor en jefes (50%) y daño mejorado: empuja a los jefes al 50% de fuerza y aumenta el daño de Reflejo del Vacío."
			)
	else:
		if evo_title_label:
			evo_title_label.text = "DESTELLO NEGRO EVOLUCIONÓ"
			evo_title_label.add_theme_color_override("font_color", Color(0.86, 0.56, 1.0, 1.0))
		if evo_subtitle_label:
			evo_subtitle_label.text = "El plasma del guardián despertó nuevas propiedades en tu habilidad:"
		if evo_desc_label:
			evo_desc_label.text = (
				"• Fuerza de desplazamiento: mejora en la fuerza e impulso de desplazamiento.\n\n"
				+ "• Romper barreras: ahora puedes romper las barreras.\n\n"
				+ "• Empuje: ahora puedes empujar a los enemigos."
			)
	ability_evolution_modal.visible = true
	GameState.focus_first_button(ability_evolution_modal)
	GameState.gamepad_rumble(0.6, 0.85, 0.18)
	if cached_player and is_instance_valid(cached_player):
		cached_player.modal_movement_locked = true


func _on_evo_continue_pressed() -> void:
	if ability_evolution_modal:
		ability_evolution_modal.visible = false
	pending_evolution_modal = false
	pending_evolution_type = ""
	GameState.pending_level_up_notification = false
	if cached_player and is_instance_valid(cached_player):
		cached_player.modal_movement_locked = false


func _on_progression_updated() -> void:
	# Evitar duplicar el banner superior si ya está abierto o pendiente el modal central
	var modal_active: bool = (
		GameState.pending_level_up_notification
		or (solo_leveling_modal != null and solo_leveling_modal.visible)
		or (ability_evolution_modal != null and ability_evolution_modal.visible)
	)
	_refresh_progression_ui(not modal_active)


func _refresh_progression_ui(show_banner_if_notice: bool) -> void:
	var basic_dmg: int = int(round(GameState.player_basic_damage))
	var bf_dmg: int = int(round(GameState.player_black_flash_damage))
	var bf_tag: String = "★" if GameState.black_flash_evolved else ""
	var max_d: int = GameState.player_max_dashes

	if damage_stats_label:
		damage_stats_label.text = "DAÑO: %d  |  DESTELLO: %d%s  |  DASH: %d" % [
			basic_dmg,
			bf_dmg,
			bf_tag,
			max_d
		]
	_on_player_stamina_changed(GameState.player_stamina, GameState.player_max_stamina)

	var modal_active: bool = (
		GameState.pending_level_up_notification
		or (solo_leveling_modal != null and solo_leveling_modal.visible)
		or (ability_evolution_modal != null and ability_evolution_modal.visible)
	)
	if modal_active:
		if ability_unlock_banner:
			ability_unlock_banner.visible = false
		ability_banner_timer = 0.0
		return

	if show_banner_if_notice and not GameState.latest_ability_notice.is_empty() and ability_unlock_banner and ability_unlock_label:
		ability_unlock_label.text = "★ %s  |  DAÑO: %d / %d" % [GameState.latest_ability_notice, basic_dmg, bf_dmg]
		ability_unlock_banner.visible = true
		ability_banner_timer = 5.5


func _process(delta: float) -> void:
	if trailing_hp_ratio > target_hp_ratio:
		trailing_hp_ratio = move_toward(trailing_hp_ratio, target_hp_ratio, 0.45 * delta)
		if health_damage_trail:
			health_damage_trail.size.x = BAR_MAX_WIDTH * trailing_hp_ratio
	if ability_banner_timer > 0.0:
		ability_banner_timer = maxf(0.0, ability_banner_timer - delta)
		if ability_banner_timer <= 0.0 and ability_unlock_banner:
			ability_unlock_banner.visible = false
	if minimap_canvas and map_root != null and map_root.visible and minimap_canvas.visible:
		minimap_canvas.queue_redraw()


func _on_player_health_changed(current_hp: float, max_hp: float) -> void:
	target_hp_ratio = clampf(current_hp / maxf(1.0, max_hp), 0.0, 1.0)
	if health_fill:
		health_fill.size.x = BAR_MAX_WIDTH * target_hp_ratio
	if trailing_hp_ratio < target_hp_ratio:
		trailing_hp_ratio = target_hp_ratio
		if health_damage_trail:
			health_damage_trail.size.x = BAR_MAX_WIDTH * trailing_hp_ratio
	if hp_label:
		if is_equal_approx(current_hp, round(current_hp)):
			hp_label.text = "VIDA (RYM): %d / %d" % [int(round(current_hp)), int(round(max_hp))]
		else:
			hp_label.text = "VIDA (RYM): %.1f / %d" % [current_hp, int(round(max_hp))]


func _on_player_stamina_changed(current_st: float, max_st: float) -> void:
	var ratio: float = clampf(current_st / maxf(1.0, max_st), 0.0, 1.0)
	if stamina_fill:
		stamina_fill.size.x = BAR_MAX_WIDTH * ratio
	if stamina_label:
		stamina_label.text = "ESTAMINA: %d%% / %d%%" % [int(round(current_st)), int(round(max_st))]


func _on_player_mananita_changed(current_mn: float, max_mn: float) -> void:
	var ratio: float = clampf(current_mn / maxf(1.0, max_mn), 0.0, 1.0)
	if mananita_fill:
		mananita_fill.size.x = BAR_MAX_WIDTH * ratio
	if mananita_label:
		mananita_label.text = "MANANITA: %d%% / %d%%" % [int(round(current_mn)), int(round(max_mn))]


func _on_skill_cooldowns_changed(r1: float, r2: float, r3: float) -> void:
	if skill1_fill:
		skill1_fill.size.x = SKILL_BAR_WIDTH * clampf(r1, 0.0, 1.0)
		skill1_fill.color = Color(0.25, 0.55, 1.0, 1.0) if r1 >= 0.99 else Color(0.16, 0.24, 0.48, 0.85)
	if skill2_fill:
		skill2_fill.size.x = SKILL_BAR_WIDTH * clampf(r2, 0.0, 1.0)
		skill2_fill.color = Color(0.22, 0.78, 1.0, 1.0) if r2 >= 0.99 else Color(0.16, 0.32, 0.55, 0.85)
	if skill3_fill:
		skill3_fill.size.x = SKILL_BAR_WIDTH * clampf(r3, 0.0, 1.0)
		skill3_fill.color = Color(0.75, 0.28, 1.0, 1.0) if r3 >= 0.99 else Color(0.38, 0.16, 0.52, 0.85)


func _on_key_status_changed(_has_key: bool) -> void:
	_refresh_minimap()


func _on_map_updated() -> void:
	_refresh_minimap()


func _refresh_minimap() -> void:
	if _is_combat_test_scene():
		_apply_map_visibility()
		if key_status_label:
			key_status_label.text = "MAPA DE PRUEBAS // [F3] SPAWNER"
			key_status_label.modulate = Color(0.38, 1.0, 0.70, 1.0)
		return

	if _is_camera_test_scene():
		if debug_reveal_btn:
			debug_reveal_btn.visible = false
		if minimap_canvas:
			minimap_canvas.visible = true
			minimap_canvas.offset_left = 990.0
			minimap_canvas.offset_bottom = 216.0
		if minimap_title:
			minimap_title.offset_right = (minimap_canvas.size.x - 6.0) if minimap_canvas else 264.0
			minimap_title.text = "TEST CÁMARA // 3 ZONAS"
		if key_status_label:
			key_status_label.text = "1. Fija  ->  2. Túnel (+Zoom)  ->  3. Combate"
			key_status_label.modulate = Color(0.42, 0.95, 0.82, 1.0)
		return

	# Piso 4 (Plasma / El Serafín): ocultar completamente la interfaz del minimapa
	if GameState.is_fixed_floor():
		_apply_map_visibility()
		if key_status_label:
			key_status_label.text = "PISO 4 (PLASMA) — El Serafín"
			key_status_label.modulate = Color(0.90, 0.68, 1.0, 1.0)
		return

	_apply_map_visibility()

	var room_data: Dictionary = GameState.get_current_room_data()
	var dist: int = int(room_data.get("distance", 0))
	var r_type: String = str(room_data.get("room_type", "NORMAL"))
	var r_shape: String = str(room_data.get("room_shape", "SQUARE_LARGE"))
	var total_chambers: int = GameState.dungeon_map.size()

	if debug_reveal_btn:
		if GameState.debug_reveal_map:
			debug_reveal_btn.text = "[TEST: OCULTAR MAPA] (F1)"
			if minimap_canvas:
				minimap_canvas.offset_left = 920.0
				minimap_canvas.offset_bottom = 310.0
			debug_reveal_btn.offset_left = 920.0
			debug_reveal_btn.offset_top = 314.0
			debug_reveal_btn.offset_bottom = 340.0
		else:
			debug_reveal_btn.text = "[TEST: REVELAR MAPA] (F1)"
			if minimap_canvas:
				minimap_canvas.offset_left = 990.0
				minimap_canvas.offset_bottom = 216.0
			debug_reveal_btn.offset_left = 990.0
			debug_reveal_btn.offset_top = 220.0
			debug_reveal_btn.offset_bottom = 246.0

	if minimap_title:
		minimap_title.offset_right = (minimap_canvas.size.x - 6.0) if minimap_canvas else 264.0
		minimap_title.text = "PISO %d (%d Cámaras) // DIST: %d" % [
			GameState.current_floor,
			total_chambers,
			dist
		]

	if key_status_label:
		match r_type:
			"START":
				key_status_label.text = "CÁMARA 0 (INICIO) - [G] Regreso del Abismo"
				key_status_label.modulate = COLOR_START
			"CHILL":
				key_status_label.text = "SALA CHILL - Fuente (100%) y Checkpoint"
				key_status_label.modulate = COLOR_CHILL
			"TRAP":
				key_status_label.text = "SALA TRAMPA - Emboscada de 2 Oleadas"
				key_status_label.modulate = COLOR_TRAP
			"BOSS":
				key_status_label.text = "CÁMARA DEL REY GOLEM (58x58)"
				key_status_label.modulate = Color(1.0, 0.45, 0.58, 1.0)
			_:
				key_status_label.text = "CÁMARA [%s] - Distancia %d" % [r_shape, dist]
				key_status_label.modulate = Color(0.75, 0.88, 1.0, 0.95)


func _on_minimap_draw() -> void:
	if minimap_canvas == null:
		return

	var map_rect: Rect2 = Rect2(Vector2.ZERO, minimap_canvas.size)
	minimap_canvas.draw_rect(map_rect, Color(0.03, 0.04, 0.08, 0.92))
	minimap_canvas.draw_rect(map_rect, Color(0.28, 0.34, 0.50, 0.85), false, 1.5)

	if _is_camera_test_scene():
		_draw_camera_test_minimap()
		return

	if GameState.is_fixed_floor():
		_draw_piso4_fixed_minimap()
		return

	var reveal_all: bool = GameState.debug_reveal_map
	var view_center: Vector2 = Vector2(minimap_canvas.size.x * 0.5, (minimap_canvas.size.y + 20.0) * 0.5)

	var px_per_tile: float = 0.36
	var center_tile_ref: Vector2 = GameState.player_world_pos / GameState.TILE_SIZE

	if reveal_all and not GameState.dungeon_map.is_empty():
		var min_tx: float = 99999.0
		var max_tx: float = -99999.0
		var min_ty: float = 99999.0
		var max_ty: float = -99999.0
		for coords: Vector2i in GameState.dungeon_map.keys():
			var rel: Vector2i = (coords - GameState.START_COORDS) * GameState.MACRO_PITCH_TILES
			min_tx = minf(min_tx, float(rel.x - 32))
			max_tx = maxf(max_tx, float(rel.x + 32))
			min_ty = minf(min_ty, float(rel.y - 32))
			max_ty = maxf(max_ty, float(rel.y + 32))
		center_tile_ref = Vector2((min_tx + max_tx) * 0.5, (min_ty + max_ty) * 0.5)
		var avail_w: float = minimap_canvas.size.x - 20.0
		var avail_h: float = minimap_canvas.size.y - 34.0
		px_per_tile = clampf(minf(avail_w / maxf(1.0, max_tx - min_tx), avail_h / maxf(1.0, max_ty - min_ty)), 0.10, 0.45)

	# 1. Dibujar pasillos físicos a escala real
	for coords: Vector2i in GameState.dungeon_map.keys():
		var room_a: Dictionary = GameState.dungeon_map[coords]
		var conns: Dictionary = room_a["connections"]
		for d_key: String in ["E", "S"]:
			if not bool(conns.get(d_key, false)):
				continue
			var n_coords: Vector2i = coords + (GameState.DIR_VECTORS[d_key] as Vector2i)
			if not GameState.dungeon_map.has(n_coords):
				continue
			var room_b: Dictionary = GameState.dungeon_map[n_coords]
			var show_corr: bool = reveal_all or GameState.is_corridor_discovered(coords, n_coords) or (
				bool(room_a.get("discovered", false)) and bool(room_b.get("discovered", false))
			)
			if not show_corr:
				continue

			var ca: Vector2i = (coords - GameState.START_COORDS) * GameState.MACRO_PITCH_TILES
			var cb: Vector2i = (n_coords - GameState.START_COORDS) * GameState.MACRO_PITCH_TILES
			var sa: Vector2i = room_a.get("size_tiles", Vector2i(18, 18)) as Vector2i
			var sb: Vector2i = room_b.get("size_tiles", Vector2i(18, 18)) as Vector2i
			var corr_tr: Rect2i
			if d_key == "E":
				var xs: int = ca.x + int(sa.x / 2.0) - 1
				var xe: int = cb.x - int(sb.x / 2.0) + 1
				corr_tr = Rect2i(xs, ca.y - 2, maxi(2, xe - xs), 4)
			else:
				var ys: int = ca.y + int(sa.y / 2.0) - 1
				var ye: int = cb.y - int(sb.y / 2.0) + 1
				corr_tr = Rect2i(ca.x - 2, ys, 4, maxi(2, ye - ys))

			var c_pos: Vector2 = view_center + (Vector2(corr_tr.position) - center_tile_ref) * px_per_tile
			var c_size: Vector2 = Vector2(corr_tr.size) * px_per_tile
			minimap_canvas.draw_rect(Rect2(c_pos, c_size), COLOR_CORRIDOR)

	var font: Font = ThemeDB.fallback_font

	# 2. Dibujar siluetas reales de las grutas separadas por elevation_level (primero nivel 0, luego nivel 1 encima)
	for pass_elev in range(2):
		for coords: Vector2i in GameState.dungeon_map.keys():
			var room: Dictionary = GameState.dungeon_map[coords]
			if clampi(int(room.get("elevation_level", 0)), 0, 1) != pass_elev:
				continue
			if not reveal_all and not bool(room.get("discovered", false)):
				continue

			var r_type: String = str(room.get("room_type", "NORMAL"))
			var fill_col: Color = COLOR_NORMAL
			var border_col: Color = COLOR_ELEV1_RIM if pass_elev == 1 else Color(0.65, 0.75, 0.92, 0.90)

			match r_type:
				"START":
					fill_col = COLOR_START
					border_col = Color(1.0, 0.95, 0.65, 1.0)
				"CHILL":
					fill_col = COLOR_CHILL
					border_col = COLOR_ELEV1_RIM if pass_elev == 1 else Color(0.75, 0.96, 1.0, 1.0)
				"TRAP":
					fill_col = COLOR_TRAP
					border_col = COLOR_ELEV1_RIM if pass_elev == 1 else Color(1.0, 0.65, 0.65, 1.0)
				"BOSS":
					fill_col = COLOR_BOSS
					border_col = Color(1.0, 0.35, 0.52, 1.0)
				_:
					if pass_elev == 1:
						fill_col = Color(0.48, 0.44, 0.68, 0.96)

			var tile_rects: Array[Rect2i] = DungeonGenerator.get_room_tile_rects(room)
			for tile_r: Rect2i in tile_rects:
				var r_pos: Vector2 = view_center + (Vector2(tile_r.position) - center_tile_ref) * px_per_tile
				var r_size: Vector2 = Vector2(tile_r.size) * px_per_tile
				if pass_elev == 1:
					minimap_canvas.draw_rect(Rect2(r_pos + Vector2(2.0, 2.5), r_size), Color(0.0, 0.0, 0.0, 0.62))
				var mini_rect: Rect2 = Rect2(r_pos, r_size)
				minimap_canvas.draw_rect(mini_rect, fill_col)
				minimap_canvas.draw_rect(mini_rect, border_col, false, 1.4 if pass_elev == 1 else 1.0)

			if reveal_all and font != null:
				var center_t: Vector2 = Vector2((coords - GameState.START_COORDS) * GameState.MACRO_PITCH_TILES)
				var screen_c: Vector2 = view_center + (center_t - center_tile_ref) * px_per_tile
				var dist_val: int = int(room.get("distance", 0))
				var tag_txt: String = ("%d↑" % dist_val) if pass_elev == 1 else str(dist_val)
				minimap_canvas.draw_string(
					font,
					screen_c + Vector2(-10.0, 3.0),
					tag_txt,
					HORIZONTAL_ALIGNMENT_CENTER,
					20.0,
					8,
					COLOR_ELEV1_RIM if pass_elev == 1 else Color(1.0, 1.0, 1.0, 0.98)
				)

	# 2b. Dibujar pasarelas / puentes elevados superpuestos (overpass_links) encima del nivel 0 con sombra clara
	for ov: Dictionary in GameState.overpass_links:
		var a: Vector2i = ov["from"] as Vector2i
		var b: Vector2i = ov["to"] as Vector2i
		if not GameState.dungeon_map.has(a) or not GameState.dungeon_map.has(b):
			continue
		var show_ov: bool = reveal_all or GameState.is_corridor_discovered(a, b) or (
			bool((GameState.dungeon_map[a] as Dictionary).get("discovered", false))
			and bool((GameState.dungeon_map[b] as Dictionary).get("discovered", false))
		)
		if not show_ov:
			continue
		var ca_t: Vector2 = Vector2((a - GameState.START_COORDS) * GameState.MACRO_PITCH_TILES)
		var cb_t: Vector2 = Vector2((b - GameState.START_COORDS) * GameState.MACRO_PITCH_TILES)
		var p_a: Vector2 = view_center + (ca_t - center_tile_ref) * px_per_tile
		var p_b: Vector2 = view_center + (cb_t - center_tile_ref) * px_per_tile
		minimap_canvas.draw_line(p_a + Vector2(1.5, 2.0), p_b + Vector2(1.5, 2.0), Color(0.0, 0.0, 0.0, 0.78), 5.0)
		minimap_canvas.draw_line(p_a, p_b, COLOR_OVERPASS, 3.0)
		minimap_canvas.draw_line(p_a, p_b, Color(1.0, 0.95, 0.72, 0.9), 1.0)

	# 3. Dibujar la posición exacta de Rym en tiempo real: Punto blanco parpadeante
	var player_tile_pos: Vector2 = GameState.player_world_pos / GameState.TILE_SIZE
	var player_mini_pos: Vector2 = view_center + (player_tile_pos - center_tile_ref) * px_per_tile
	var blink_alpha: float = 0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.012)
	minimap_canvas.draw_circle(player_mini_pos, 3.2, Color(1.0, 1.0, 1.0, blink_alpha))
	minimap_canvas.draw_arc(player_mini_pos, 4.2, 0.0, TAU, 12, Color(0.15, 0.95, 1.0, blink_alpha), 1.2)


func _draw_piso4_fixed_minimap() -> void:
	# Mapa fijo del Piso 4 (Plasma): Pasillo recto desde Y=120..-1280 y Sala del Trono Y=-1280..-2160
	var cx: float = minimap_canvas.size.x * 0.5
	var top_y: float = 28.0
	var bottom_y: float = minimap_canvas.size.y - 14.0
	var scale_y: float = (bottom_y - top_y) / 2280.0
	var scale_x: float = scale_y

	# Sala del Trono (X: -560..560, Y: -2160..-1280)
	var throne_w: float = 1120.0 * scale_x
	var throne_h: float = 880.0 * scale_y
	var throne_rect: Rect2 = Rect2(cx - throne_w * 0.5, top_y, throne_w, throne_h)
	minimap_canvas.draw_rect(throne_rect, Color(0.32, 0.14, 0.44, 0.92))
	minimap_canvas.draw_rect(throne_rect, Color(0.84, 0.52, 1.0, 0.95), false, 1.4)

	# Pasillo largo y recto (X: -128..128, Y: -1280..120)
	var corr_w: float = 256.0 * scale_x
	var corr_h: float = 1400.0 * scale_y
	var corr_rect: Rect2 = Rect2(cx - corr_w * 0.5, top_y + throne_h, corr_w, corr_h)
	minimap_canvas.draw_rect(corr_rect, COLOR_CORRIDOR)
	minimap_canvas.draw_rect(corr_rect, Color(0.68, 0.42, 0.92, 0.85), false, 1.1)

	# Marcador del Trono / El Serafín en (0, -1980)
	var serafin_y: float = top_y + (-1980.0 - (-2160.0)) * scale_y
	minimap_canvas.draw_circle(Vector2(cx, serafin_y), 4.0, Color(0.98, 0.80, 0.22, 0.95))

	# Posición exacta de Rym en tiempo real
	var px: float = cx + GameState.player_world_pos.x * scale_x
	var py: float = top_y + (GameState.player_world_pos.y - (-2160.0)) * scale_y
	var blink_alpha: float = 0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.012)
	minimap_canvas.draw_circle(Vector2(px, py), 3.2, Color(1.0, 1.0, 1.0, blink_alpha))
	minimap_canvas.draw_arc(Vector2(px, py), 4.2, 0.0, TAU, 12, Color(0.15, 0.95, 1.0, blink_alpha), 1.2)


func _draw_camera_test_minimap() -> void:
	# Esquema horizontal de las 3 zonas (X: -420..2500, Y: -330..330)
	var cy: float = (minimap_canvas.size.y + 20.0) * 0.5
	var left_x: float = 16.0
	var avail_w: float = minimap_canvas.size.x - 32.0
	var s: float = avail_w / 2920.0

	var r1: Rect2 = Rect2(left_x, cy - 260.0 * s, 840.0 * s, 520.0 * s)
	var r2: Rect2 = Rect2(left_x + 840.0 * s, cy - 72.0 * s, 920.0 * s, 144.0 * s)
	var r3: Rect2 = Rect2(left_x + 1760.0 * s, cy - 330.0 * s, 1160.0 * s, 660.0 * s)

	minimap_canvas.draw_rect(r1, COLOR_START)
	minimap_canvas.draw_rect(r2, COLOR_CHILL)
	minimap_canvas.draw_rect(r3, COLOR_TRAP)

	var px: float = left_x + (GameState.player_world_pos.x - (-420.0)) * s
	var py: float = cy + GameState.player_world_pos.y * s
	var blink_alpha: float = 0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.012)
	minimap_canvas.draw_circle(Vector2(px, py), 3.2, Color(1.0, 1.0, 1.0, blink_alpha))
	minimap_canvas.draw_arc(Vector2(px, py), 4.2, 0.0, TAU, 12, Color(0.15, 0.95, 1.0, blink_alpha), 1.2)


func _on_player_died() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if status_banner:
		status_banner.color = Color(0.08, 0.03, 0.06, 0.52)
		if status_label:
			status_label.text = ""
			status_label.visible = false
		if death_regenerate_btn:
			death_regenerate_btn.visible = true
		if death_main_menu_btn:
			death_main_menu_btn.visible = true
		status_banner.visible = true
		GameState.focus_first_button(status_banner)


func _on_death_regenerate_pressed() -> void:
	if status_banner:
		status_banner.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameState.reset_run()
	get_tree().reload_current_scene()


func _on_death_main_menu_pressed() -> void:
	if status_banner:
		status_banner.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if GameState.is_quick_play_session:
		GameState.discard_quick_play_session()
	else:
		GameState.save_current_slot()
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

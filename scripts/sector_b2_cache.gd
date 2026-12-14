extends Node2D

## Sector B2 — Cámara Auxiliar de Registro Operativo
## - Acceso rápido con F7 o mediante transición oculta en Piso 2.
## - Muestra en la galería superior los 9 registros nominales con campo de rol editable
##   y soporte individual para textura/sprite PNG debajo de cada nombre.

const META_SAVE_PATH: String = "user://sector_b2_meta.cfg"
const ROOM_HALF_W: float = 820.0
const ROOM_HALF_H: float = 440.0
const WALL_THICKNESS: float = 64.0
const EXIT_NODE_POS: Vector2 = Vector2(0.0, 340.0)

const ROSTER_NAMES: Array[String] = [
	"Junior Gutiérrez",
	"Anthony Querales",
	"Daniel Diaz",
	"Darianys Medina",
	"Francis",
	"José Yustiz",
	"Manuel Negrin",
	"Oswer G",
	"Yandrixon"
]

const DEFAULT_PNG_PATHS: Array[String] = [
	"res://assets/sprites/b2_slots/slot_01.png",
	"res://assets/sprites/b2_slots/slot_02.png",
	"res://assets/sprites/b2_slots/slot_03.png",
	"res://assets/sprites/b2_slots/slot_04.png",
	"res://assets/sprites/b2_slots/slot_05.png",
	"res://assets/sprites/b2_slots/slot_06.png",
	"res://assets/sprites/b2_slots/slot_07.png",
	"res://assets/sprites/b2_slots/slot_08.png",
	"res://assets/sprites/b2_slots/slot_09.png"
]

@export var member_roles: PackedStringArray = PackedStringArray([
	"", "", "", "", "", "", "", "", ""
])
@export var member_textures: Array[Texture2D] = []
@export var member_png_paths: PackedStringArray = PackedStringArray()

var role_inputs: Array[LineEdit] = []
var sprite_nodes: Array[Sprite2D] = []
var placeholder_nodes: Array[Node2D] = []
var exit_beacon: Node2D = null
var exit_grace_timer: float = 0.75
var anim_time: float = 0.0

@onready var chamber_floor: Node2D = $ChamberFloor
@onready var roster_anchor: Node2D = $RosterAnchor
@onready var world_y_sort: Node2D = $WorldYSort
@onready var player: Player = $WorldYSort/Player
@onready var hud: HUD = $HUD


func _ready() -> void:
	GameState.is_room_in_lockdown = false
	_load_saved_roles()
	_build_chamber_bounds_and_floor()
	_build_roster_gallery()
	_build_exit_beacon()

	if player != null:
		player.global_position = Vector2(0.0, 195.0)
		player.set_elevation_level(0)
		player.bind_external_camera_controller(null)
		if player.camera != null:
			player.camera.enabled = true
			player.camera.zoom = Vector2(0.76, 0.76)

	if hud != null:
		var map_root_node: Control = hud.get_node_or_null("MapRoot") as Control
		if map_root_node != null:
			map_root_node.visible = false
		var banner_lbl: Label = hud.get_node_or_null("RoomBannerLabel") as Label
		if banner_lbl != null:
			banner_lbl.text = "SECTOR B2 — CÁMARA AUXILIAR  |  [F7] VOLVER"


func _exit_tree() -> void:
	if player != null and is_instance_valid(player):
		player.modal_movement_locked = false


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	if event is InputEventMouseButton and event.pressed:
		var focused: Control = get_viewport().gui_get_focus_owner()
		if focused is LineEdit:
			var le: LineEdit = focused as LineEdit
			if not le.get_global_rect().has_point((event as InputEventMouseButton).global_position):
				le.release_focus()


func _physics_process(delta: float) -> void:
	anim_time += delta
	if exit_grace_timer > 0.0:
		exit_grace_timer = maxf(0.0, exit_grace_timer - delta)

	# Bloquear movimiento de Rym mientras se edita texto en alguno de los campos de rol
	var editing_role: bool = get_viewport().gui_get_focus_owner() is LineEdit
	if player != null and is_instance_valid(player):
		player.modal_movement_locked = editing_role
		if editing_role:
			player.velocity = Vector2.ZERO

	if exit_beacon != null and is_instance_valid(exit_beacon):
		exit_beacon.queue_redraw()
		if not editing_role and exit_grace_timer <= 0.0 and player != null and is_instance_valid(player):
			if player.global_position.distance_to(EXIT_NODE_POS) <= 52.0:
				GameState.toggle_sector_b2_cache()


func _load_saved_roles() -> void:
	while member_roles.size() < ROSTER_NAMES.size():
		member_roles.append("")
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(META_SAVE_PATH) != OK:
		return
	for i in range(ROSTER_NAMES.size()):
		var key: String = "slot_%02d_role" % (i + 1)
		if cfg.has_section_key("roles", key):
			var saved_val: String = str(cfg.get_value("roles", key, ""))
			if not saved_val.is_empty() or member_roles[i].is_empty():
				member_roles[i] = saved_val


func _save_role_at(idx: int, new_text: String) -> void:
	if idx < 0 or idx >= ROSTER_NAMES.size():
		return
	while member_roles.size() < ROSTER_NAMES.size():
		member_roles.append("")
	member_roles[idx] = new_text
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(META_SAVE_PATH)
	for i in range(ROSTER_NAMES.size()):
		cfg.set_value("roles", "slot_%02d_role" % (i + 1), member_roles[i])
	cfg.save(META_SAVE_PATH)


func _resolve_slot_texture(idx: int) -> Texture2D:
	if idx >= 0 and idx < member_textures.size() and member_textures[idx] != null:
		return member_textures[idx]
	var candidate_path: String = ""
	if idx >= 0 and idx < member_png_paths.size() and not member_png_paths[idx].is_empty():
		candidate_path = member_png_paths[idx]
	elif idx >= 0 and idx < DEFAULT_PNG_PATHS.size():
		candidate_path = DEFAULT_PNG_PATHS[idx]
	if candidate_path.is_empty():
		return null
	if ResourceLoader.exists(candidate_path):
		return load(candidate_path) as Texture2D
	var abs_p: String = ProjectSettings.globalize_path(candidate_path)
	if FileAccess.file_exists(abs_p):
		var img: Image = Image.load_from_file(abs_p)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _build_chamber_bounds_and_floor() -> void:
	if chamber_floor == null:
		return
	var walls_cfg: Array[Dictionary] = [
		{"pos": Vector2(0.0, -ROOM_HALF_H - WALL_THICKNESS * 0.5), "size": Vector2(ROOM_HALF_W * 2.0 + WALL_THICKNESS * 2.0, WALL_THICKNESS)},
		{"pos": Vector2(0.0, ROOM_HALF_H + WALL_THICKNESS * 0.5), "size": Vector2(ROOM_HALF_W * 2.0 + WALL_THICKNESS * 2.0, WALL_THICKNESS)},
		{"pos": Vector2(-ROOM_HALF_W - WALL_THICKNESS * 0.5, 0.0), "size": Vector2(WALL_THICKNESS, ROOM_HALF_H * 2.0)},
		{"pos": Vector2(ROOM_HALF_W + WALL_THICKNESS * 0.5, 0.0), "size": Vector2(WALL_THICKNESS, ROOM_HALF_H * 2.0)}
	]
	for cfg: Dictionary in walls_cfg:
		var wb: StaticBody2D = StaticBody2D.new()
		wb.position = cfg["pos"] as Vector2
		wb.collision_layer = 1
		wb.collision_mask = 1
		var wc: CollisionShape2D = CollisionShape2D.new()
		var wr: RectangleShape2D = RectangleShape2D.new()
		wr.size = cfg["size"] as Vector2
		wc.shape = wr
		wb.add_child(wc)
		chamber_floor.add_child(wb)

	var floor_vis: Node2D = Node2D.new()
	floor_vis.name = "ChamberFloorCanvas"
	floor_vis.z_index = -20
	chamber_floor.add_child(floor_vis)
	floor_vis.draw.connect(func() -> void:
		var full_r: Rect2 = Rect2(Vector2(-ROOM_HALF_W, -ROOM_HALF_H), Vector2(ROOM_HALF_W * 2.0, ROOM_HALF_H * 2.0))
		floor_vis.draw_rect(full_r, Color(0.04, 0.07, 0.13, 1.0))
		# Sutil cuadrícula arquitectónica azul santuario
		var gx: float = -ROOM_HALF_W + 80.0
		while gx < ROOM_HALF_W:
			floor_vis.draw_line(Vector2(gx, -ROOM_HALF_H), Vector2(gx, ROOM_HALF_H), Color(0.10, 0.24, 0.40, 0.36), 1.0)
			gx += 80.0
		var gy: float = -ROOM_HALF_H + 80.0
		while gy < ROOM_HALF_H:
			floor_vis.draw_line(Vector2(-ROOM_HALF_W, gy), Vector2(ROOM_HALF_W, gy), Color(0.10, 0.24, 0.40, 0.36), 1.0)
			gy += 80.0
		# Alfombra luminosa frente a la galería superior
		floor_vis.draw_rect(Rect2(Vector2(-760.0, -315.0), Vector2(1520.0, 310.0)), Color(0.06, 0.14, 0.24, 0.62))
		floor_vis.draw_rect(Rect2(Vector2(-760.0, -315.0), Vector2(1520.0, 310.0)), Color(0.22, 0.74, 0.98, 0.42), false, 2.0)
		floor_vis.draw_rect(full_r, Color("#38BDF8"), false, 5.0)
	)
	floor_vis.queue_redraw()


func _build_roster_gallery() -> void:
	if roster_anchor == null:
		return
	role_inputs.clear()
	sprite_nodes.clear()
	placeholder_nodes.clear()

	var spacing_x: float = 168.0
	var base_y: float = -160.0
	var style_normal: StyleBoxFlat = StyleBoxFlat.new()
	style_normal.bg_color = Color(0.05, 0.10, 0.18, 0.90)
	style_normal.border_width_left = 1
	style_normal.border_width_top = 1
	style_normal.border_width_right = 1
	style_normal.border_width_bottom = 1
	style_normal.border_color = Color(0.26, 0.68, 0.96, 0.55)
	style_normal.corner_radius_top_left = 4
	style_normal.corner_radius_top_right = 4
	style_normal.corner_radius_bottom_left = 4
	style_normal.corner_radius_bottom_right = 4

	var style_focus: StyleBoxFlat = style_normal.duplicate() as StyleBoxFlat
	style_focus.border_color = Color("#FACC15")

	for i in range(ROSTER_NAMES.size()):
		var cx: float = float(i - 4) * spacing_x
		var slot_root: Node2D = Node2D.new()
		slot_root.name = "Slot_%02d" % (i + 1)
		slot_root.position = Vector2(cx, base_y)
		roster_anchor.add_child(slot_root)

		# 1. Nombre arriba
		var name_lbl: Label = Label.new()
		name_lbl.offset_left = -78.0
		name_lbl.offset_top = -132.0
		name_lbl.offset_right = 78.0
		name_lbl.offset_bottom = -106.0
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_size_override("font_size", 13)
		name_lbl.add_theme_color_override("font_color", Color(0.96, 0.92, 0.68, 1.0))
		name_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.08, 0.95))
		name_lbl.add_theme_constant_override("outline_size", 4)
		name_lbl.text = ROSTER_NAMES[i]
		slot_root.add_child(name_lbl)

		# 2. Espacio de texto editable para el rol de cada integrante
		var role_edit: LineEdit = LineEdit.new()
		role_edit.name = "RoleField_%02d" % (i + 1)
		role_edit.offset_left = -74.0
		role_edit.offset_top = -102.0
		role_edit.offset_right = 74.0
		role_edit.offset_bottom = -74.0
		role_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
		role_edit.placeholder_text = "Rol / Cargo..."
		role_edit.text = member_roles[i] if i < member_roles.size() else ""
		role_edit.focus_mode = Control.FOCUS_ALL
		role_edit.add_theme_font_size_override("font_size", 11)
		role_edit.add_theme_color_override("font_color", Color(0.72, 0.94, 1.0, 1.0))
		role_edit.add_theme_color_override("font_placeholder_color", Color(0.45, 0.62, 0.78, 0.72))
		role_edit.add_theme_stylebox_override("normal", style_normal)
		role_edit.add_theme_stylebox_override("focus", style_focus)
		var slot_idx: int = i
		role_edit.text_changed.connect(func(txt: String) -> void:
			_save_role_at(slot_idx, txt)
		)
		role_edit.text_submitted.connect(func(txt: String) -> void:
			_save_role_at(slot_idx, txt)
			role_edit.release_focus()
		)
		slot_root.add_child(role_edit)
		role_inputs.append(role_edit)

		# 3. Marcador / placeholder debajo para colocar el sprite PNG individual
		var tex: Texture2D = _resolve_slot_texture(i)

		var ph_canvas: Node2D = Node2D.new()
		ph_canvas.name = "SpritePlaceholder"
		ph_canvas.position = Vector2(0.0, 22.0)
		ph_canvas.visible = (tex == null)
		slot_root.add_child(ph_canvas)
		var slot_num_str: String = "PNG #%02d" % (i + 1)
		ph_canvas.draw.connect(func() -> void:
			# Pedestal base
			ph_canvas.draw_circle(Vector2(0.0, 56.0), 34.0, Color(0.12, 0.56, 0.86, 0.25))
			ph_canvas.draw_arc(Vector2(0.0, 56.0), 34.0, 0.0, TAU, 28, Color("#38BDF8"), 1.8)
			# Marco del marcador PNG (96 x 116 px)
			var box_r: Rect2 = Rect2(Vector2(-48.0, -58.0), Vector2(96.0, 116.0))
			ph_canvas.draw_rect(box_r, Color(0.05, 0.11, 0.20, 0.78))
			ph_canvas.draw_rect(box_r, Color(0.28, 0.78, 0.98, 0.65), false, 1.6)
			# Silueta guía de personaje + etiqueta del slot PNG
			ph_canvas.draw_circle(Vector2(0.0, -18.0), 14.0, Color(0.32, 0.72, 0.94, 0.28))
			var torso_pts: PackedVector2Array = PackedVector2Array([
				Vector2(-22.0, 34.0),
				Vector2(-18.0, 2.0),
				Vector2(18.0, 2.0),
				Vector2(22.0, 34.0)
			])
			ph_canvas.draw_colored_polygon(torso_pts, Color(0.32, 0.72, 0.94, 0.24))
			var fnt: Font = ThemeDB.fallback_font
			if fnt != null:
				ph_canvas.draw_string(fnt, Vector2(-46.0, 50.0), slot_num_str, HORIZONTAL_ALIGNMENT_CENTER, 92.0, 10, Color(0.56, 0.88, 1.0, 0.85))
		)
		ph_canvas.queue_redraw()
		placeholder_nodes.append(ph_canvas)

		var sp: Sprite2D = Sprite2D.new()
		sp.name = "MemberSprite"
		sp.position = Vector2(0.0, 22.0)
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if tex != null:
			sp.texture = tex
			var t_sz: Vector2 = tex.get_size()
			if t_sz.x > 0.0 and t_sz.y > 0.0:
				var fit_scale: float = minf(96.0 / t_sz.x, 116.0 / t_sz.y)
				if fit_scale < 1.0 or t_sz.y < 64.0:
					sp.scale = Vector2(fit_scale, fit_scale)
		slot_root.add_child(sp)
		sprite_nodes.append(sp)


func _build_exit_beacon() -> void:
	if chamber_floor == null:
		return
	exit_beacon = Node2D.new()
	exit_beacon.name = "ReturnRift"
	exit_beacon.position = EXIT_NODE_POS
	exit_beacon.z_index = -4
	chamber_floor.add_child(exit_beacon)
	exit_beacon.draw.connect(func() -> void:
		var pulse: float = 0.5 + 0.5 * sin(anim_time * 3.4)
		var rad: float = 36.0 + pulse * 4.0
		exit_beacon.draw_circle(Vector2.ZERO, rad, Color(0.14, 0.68, 0.98, 0.28))
		exit_beacon.draw_arc(Vector2.ZERO, rad, 0.0, TAU, 32, Color("#38BDF8"), 2.4)
		var fnt: Font = ThemeDB.fallback_font
		if fnt != null:
			exit_beacon.draw_string(fnt, Vector2(-110.0, -48.0), "RETORNO [F7]", HORIZONTAL_ALIGNMENT_CENTER, 220.0, 11, Color(0.72, 0.94, 1.0, 0.92))
	)
	exit_beacon.queue_redraw()

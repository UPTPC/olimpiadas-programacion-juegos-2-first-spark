extends Node2D
class_name ExhibitionGallery

## Mapa / Sala de Exhibición y Testeo (Atajo F6)
## - Exhibe TODOS los mobs y jefes del juego completamente estáticos y sin IA en sus 8 direcciones
##   (N, NE, E, SE, S, SO, O, NO) para inspeccionar sprites, animaciones y hitboxes con F5.
## - Incluye galerías organizadas para Proyectiles (flechas blancas, flechas tóxicas, lanzas, chorros,
##   flechas de Nyx, olas) y Entidades / Zonas del juego (6 nubes de efecto + nube fusionada, Torbellino,
##   charcos de slime + charco fusionado, charco de petróleo, llave y orbe de curación).
## - Compatible con F5 (hitboxes), Esc (pausa/opciones) y retorno limpio con F6 o botón [VOLVER].

const GALLERY_MIN_X: float = -1260.0
const GALLERY_MAX_X: float = 1260.0
const GALLERY_MIN_Y: float = -760.0
const GALLERY_MAX_Y: float = 6420.0
const WALL_THICKNESS: float = 64.0

const ACARO_SCENE: PackedScene = preload("res://scenes/acaro_escoria.tscn")
const GOLEM_SCENE: PackedScene = preload("res://scenes/golem_solido.tscn")
const ESQUELETO_SCENE: PackedScene = preload("res://scenes/esqueleto_hierro.tscn")
const SLIME_LIQUIDO_SCENE: PackedScene = preload("res://scenes/slime_liquido.tscn")
const PUDDLE_LURKER_SCENE: PackedScene = preload("res://scenes/puddle_lurker.tscn")
const BLUE_LIQUID_MOB_SCENE: PackedScene = preload("res://scenes/blue_liquid_mob.tscn")
const SLOOG_SCENE: PackedScene = preload("res://scenes/sloog.tscn")
const NYX_SCENE: PackedScene = preload("res://scenes/nyx.tscn")
const GUARDIAN_PISO1_SCENE: PackedScene = preload("res://scenes/guardian_piso1.tscn")
const TULPA_PISO2_SCENE: PackedScene = preload("res://scenes/jefe_piso2_tulpa.tscn")
const JEFE_PISO3_AIRE_SCENE: PackedScene = preload("res://scenes/jefe_piso3_aire.tscn")
const EL_SERAFIN_SCENE: PackedScene = preload("res://scenes/el_serafin.tscn")
const AVISPA_AIRE_SCENE: PackedScene = preload("res://scenes/avispa_aire.tscn")
const BURBUJA_PRESURIZADA_SCENE: PackedScene = preload("res://scenes/burbuja_presurizada.tscn")
const LLAVE_SCENE: PackedScene = preload("res://scenes/llave_sala.tscn")
const ORBE_SCENE: PackedScene = preload("res://scenes/orbe_curacion.tscn")

const AIR_WIND_PROJ_SCRIPT: GDScript = preload("res://scripts/air_wind_projectile.gd")
const BLUE_LIQUID_PROJ_SCRIPT: GDScript = preload("res://scripts/blue_liquid_projectile.gd")
const WATER_JET_PROJ_SCRIPT: GDScript = preload("res://scripts/water_jet_projectile.gd")
const TULPA_LANCE_SCRIPT: GDScript = preload("res://scripts/tulpa_water_lance.gd")
const NYX_ARROW_SCRIPT: GDScript = preload("res://scripts/nyx_crystal_arrow.gd")
const TULPA_WAVE_SCRIPT: GDScript = preload("res://scripts/tulpa_water_wave.gd")
const AIR_CLOUD_SCRIPT: GDScript = preload("res://scripts/air_effect_cloud.gd")
const AIR_WHIRLWIND_SCRIPT: GDScript = preload("res://scripts/air_boss_whirlwind.gd")
const SLIME_PUDDLE_SCRIPT: GDScript = preload("res://scripts/slime_puddle.gd")
const OIL_PUDDLE_SCRIPT: GDScript = preload("res://scripts/oil_puddle.gd")

const EIGHT_ANGLES: Array[Dictionary] = [
	{"key": "north", "label": "ARRIBA (N)", "dir": Vector2(0.0, -1.0)},
	{"key": "north_east", "label": "ARR-DER (NE)", "dir": Vector2(0.707107, -0.707107)},
	{"key": "east", "label": "DERECHA (E)", "dir": Vector2(1.0, 0.0)},
	{"key": "south_east", "label": "ABJ-DER (SE)", "dir": Vector2(0.707107, 0.707107)},
	{"key": "south", "label": "ABAJO (S)", "dir": Vector2(0.0, 1.0)},
	{"key": "south_west", "label": "ABJ-IZQ (SO)", "dir": Vector2(-0.707107, 0.707107)},
	{"key": "west", "label": "IZQUIERDA (O)", "dir": Vector2(-1.0, 0.0)},
	{"key": "north_west", "label": "ARR-IZQ (NO)", "dir": Vector2(-0.707107, -0.707107)}
]

const MOB_ROWS: Array[Dictionary] = [
	{"id": "golem", "label": "GÓLEM SÓLIDO", "rank": "Especial"},
	{"id": "acaro", "label": "ÁCARO DE ESCORIA", "rank": "Normal"},
	{"id": "slime_mana", "label": "SLIME DRENAJE MANÁ", "rank": "Normal"},
	{"id": "slime_acid", "label": "SLIME VENENO / ÁCIDO", "rank": "Normal"},
	{"id": "slime_slow", "label": "SLIME VISCOSO", "rank": "Normal"},
	{"id": "mini_slime_mana", "label": "MINI-SLIME DRENAJE", "rank": "Normal"},
	{"id": "mini_slime_acid", "label": "MINI-SLIME VENENO", "rank": "Normal"},
	{"id": "mini_slime_slow", "label": "MINI-SLIME VISCOSO", "rank": "Normal"},
	{"id": "slime_x3", "label": "SLIME MEDIANO VARIANTE x3 (3 MINIS)", "rank": "Normal"},
	{"id": "slime_fusion_2_2", "label": "SLIME FUSIÓN 2+2 (4 MINIS)", "rank": "Normal"},
	{"id": "slime_fusion_3_2", "label": "SLIME FUSIÓN x3+x2 (5 MINIS)", "rank": "Normal"},
	{"id": "slime_fusion_triple", "label": "SLIME FUSIÓN TRIPLE (6 MINIS)", "rank": "Normal"},
	{"id": "giga_slime", "label": "GIGA SLIME (200 HP, SALA 6+)", "rank": "Especial"},
	{"id": "charky", "label": "CHARKY (CHARCOS)", "rank": "Normal"},
	{"id": "lancero", "label": "LANCERO ACÚSTICO (RÁFAGA x4)", "rank": "Normal"},
	{"id": "nyx", "label": "NYX (PISO 1)", "rank": "Raro"},
	{"id": "esqueleto", "label": "ESQUELETO DE HIERRO (P1, SALA 5+)", "rank": "Especial"},
	{"id": "sloog", "label": "SLOOG (PETRÓLEO)", "rank": "Especial"},
	{"id": "avispa_aire", "label": "AVISPA DE AIRE (80 HP | PISO 3)", "rank": "Normal"},
	{"id": "burbuja_4", "label": "BURBUJA PRESURIZADA (4 GOLPES)", "rank": "Normal"},
	{"id": "burbuja_7", "label": "BURBUJA PRESURIZADA (7 GOLPES)", "rank": "Normal"},
	{"id": "rey_golem", "label": "REY GÓLEM (JEFE P1)", "rank": "Épico"},
	{"id": "tulpa_piso2", "label": "ACUARIUM — TULPA (JEFE P2)", "rank": "Épico"},
	{"id": "jefe_piso3_aire", "label": "CÉFIRA — AIRE / VIENTO (JEFA P3)", "rank": "Épico"},
	{"id": "el_serafin", "label": "EL SERAFÍN (JEFE FINAL P4)", "rank": "Final boss"}
]

const COL_START_X: float = -770.0
const COL_STEP_X: float = 220.0
const MOB_START_Y: float = 180.0
const MOB_ROW_STEP_Y: float = 205.0

const PROJECTILES_WING_Y: float = -360.0
const ENTITIES_WING_Y: float = 5700.0

var pose_modes: Array[String] = ["idle", "walk", "attack"]
var current_pose_index: int = 0
var showcase_mobs: Array[Dictionary] = [] # {node, id, dir_vec, dir_key}
var showcase_animated_props: Array[Node2D] = [] # proyectiles y props estáticos para redibujado suave
var section_boxes: Array[Dictionary] = [] # {rect, title, subtitle, color}
var pedestal_marks: Array[Dictionary] = [] # {pos, label, sublabel, radius, color}

var gallery_ui_layer: CanvasLayer = null
var pose_btn: Button = null
var hitbox_btn: Button = null
var anim_clock: float = 0.0

@onready var gallery_floor: Node2D = $GalleryFloor
@onready var world_y_sort: Node2D = $WorldYSort
@onready var player: Player = $WorldYSort/Player
@onready var hud: CanvasLayer = $HUD


func _ready() -> void:
	_build_gallery_walls()
	_configure_player_for_gallery()
	_populate_projectiles_wing()
	_populate_8dir_mobs_wing()
	_populate_entities_wing()
	_build_gallery_toolbar()

	if gallery_floor != null:
		gallery_floor.draw.connect(_on_gallery_floor_draw)
		gallery_floor.queue_redraw()
	if hud != null and hud.has_method("set_room_banner"):
		hud.call("set_room_banner", "SALA DE EXHIBICIÓN Y TESTEO (F6)  |  MOBS EN 8 ÁNGULOS (SIN IA) • PROYECTILES • ENTIDADES  |  F5 HITBOXES")


func _configure_player_for_gallery() -> void:
	if player == null:
		return
	player.position = Vector2(0.0, -70.0)
	player.modal_movement_locked = false
	player.set_elevation_level(0)
	if player.has_method("set_facing"):
		player.call("set_facing", Vector2.DOWN)
	if player.has_method("_show_popup"):
		player.call("_show_popup", "SALA DE EXHIBICIÓN (F6) — F5 PARA HITBOXES", Color(0.45, 0.96, 1.0))


func _build_gallery_walls() -> void:
	var walls: StaticBody2D = StaticBody2D.new()
	walls.name = "GalleryBounds"
	walls.collision_layer = 1
	walls.collision_mask = 1
	add_child(walls)

	var total_w: float = (GALLERY_MAX_X - GALLERY_MIN_X) + WALL_THICKNESS * 2.0
	var total_h: float = (GALLERY_MAX_Y - GALLERY_MIN_Y) + WALL_THICKNESS * 2.0
	var mid_x: float = (GALLERY_MIN_X + GALLERY_MAX_X) * 0.5
	var mid_y: float = (GALLERY_MIN_Y + GALLERY_MAX_Y) * 0.5

	var wall_defs: Array[Dictionary] = [
		{"pos": Vector2(mid_x, GALLERY_MIN_Y - WALL_THICKNESS * 0.5), "size": Vector2(total_w, WALL_THICKNESS)},
		{"pos": Vector2(mid_x, GALLERY_MAX_Y + WALL_THICKNESS * 0.5), "size": Vector2(total_w, WALL_THICKNESS)},
		{"pos": Vector2(GALLERY_MIN_X - WALL_THICKNESS * 0.5, mid_y), "size": Vector2(WALL_THICKNESS, total_h)},
		{"pos": Vector2(GALLERY_MAX_X + WALL_THICKNESS * 0.5, mid_y), "size": Vector2(WALL_THICKNESS, total_h)}
	]
	for wd: Dictionary in wall_defs:
		var cs: CollisionShape2D = CollisionShape2D.new()
		var rect_s: RectangleShape2D = RectangleShape2D.new()
		rect_s.size = wd["size"] as Vector2
		cs.shape = rect_s
		cs.position = wd["pos"] as Vector2
		walls.add_child(cs)


func _populate_8dir_mobs_wing() -> void:
	var wing_top: float = MOB_START_Y - 125.0
	var wing_bot: float = MOB_START_Y + float(MOB_ROWS.size() - 1) * MOB_ROW_STEP_Y + 115.0
	section_boxes.append({
		"rect": Rect2(Vector2(-1140.0, wing_top), Vector2(2280.0, wing_bot - wing_top)),
		"title": "ALA DE MOBS Y JEFES — 8 ÁNGULOS (ESTÁTICOS Y SIN IA)",
		"subtitle": "Columnas: N  •  NE  •  E  •  SE  •  S  •  SO  •  O  •  NO   |   Usa F5 para inspeccionar hitboxes y el botón de Pose para alternar IDLE / WALK / ATTACK",
		"color": Color(0.36, 0.84, 1.0, 0.85)
	})

	for row_idx in range(MOB_ROWS.size()):
		var row_def: Dictionary = MOB_ROWS[row_idx]
		var mob_id: String = str(row_def["id"])
		var mob_label: String = str(row_def["label"])
		var mob_rank: String = str(row_def["rank"])
		var row_y: float = MOB_START_Y + float(row_idx) * MOB_ROW_STEP_Y

		pedestal_marks.append({
			"pos": Vector2(-1010.0, row_y - 16.0),
			"label": mob_label,
			"sublabel": "[%s]" % mob_rank,
			"radius": 0.0,
			"color": Color(0.95, 0.86, 0.55, 0.95)
		})

		for col_idx in range(EIGHT_ANGLES.size()):
			var ang_def: Dictionary = EIGHT_ANGLES[col_idx]
			var dir_key: String = str(ang_def["key"])
			var dir_label: String = str(ang_def["label"])
			var dir_vec: Vector2 = (ang_def["dir"] as Vector2).normalized()
			var spot: Vector2 = Vector2(COL_START_X + float(col_idx) * COL_STEP_X, row_y)

			pedestal_marks.append({
				"pos": spot,
				"label": dir_label if row_idx == 0 else dir_key.to_upper(),
				"sublabel": "",
				"radius": 44.0,
				"color": Color(0.45, 0.72, 0.96, 0.55)
			})

			var mob: Node2D = _instantiate_mob_by_id(mob_id)
			if mob == null:
				continue
			mob.position = spot
			world_y_sort.add_child(mob)
			_freeze_mob_static_in_direction(mob, mob_id, dir_vec, dir_key, pose_modes[current_pose_index])
			showcase_mobs.append({
				"node": mob,
				"id": mob_id,
				"dir_vec": dir_vec,
				"dir_key": dir_key
			})


func _instantiate_mob_by_id(mob_id: String) -> Node2D:
	var mob: Node2D = null
	match mob_id:
		"golem":
			mob = GOLEM_SCENE.instantiate() as Node2D
		"acaro":
			mob = ACARO_SCENE.instantiate() as Node2D
		"slime_mana":
			mob = SLIME_LIQUIDO_SCENE.instantiate() as Node2D
			if mob != null and mob.has_method("configure_slime"):
				mob.call("configure_slime", 0, false, 0)
		"slime_acid":
			mob = SLIME_LIQUIDO_SCENE.instantiate() as Node2D
			if mob != null and mob.has_method("configure_slime"):
				mob.call("configure_slime", 1, false, 0)
		"slime_slow":
			mob = SLIME_LIQUIDO_SCENE.instantiate() as Node2D
			if mob != null and mob.has_method("configure_slime"):
				mob.call("configure_slime", 2, false, 0)
		"mini_slime_mana", "mini_slime_acid", "mini_slime_slow":
			mob = SLIME_LIQUIDO_SCENE.instantiate() as Node2D
			if mob != null and mob.has_method("configure_slime"):
				var mini_var: int = 0 if mob_id == "mini_slime_mana" else (1 if mob_id == "mini_slime_acid" else 2)
				mob.call("configure_slime", mini_var, true, 0)
		"slime_x3":
			mob = SLIME_LIQUIDO_SCENE.instantiate() as Node2D
			if mob != null and mob.has_method("configure_slime"):
				mob.call("configure_slime", 0, false, 0, [], 3)
		"slime_fusion_2_2":
			mob = SLIME_LIQUIDO_SCENE.instantiate() as Node2D
			if mob != null and mob.has_method("configure_slime"):
				mob.call("set_split_memory", [{"variant": 0, "count": 2}, {"variant": 2, "count": 2}])
				mob.call("configure_slime", 0, false, 0, [0, 2])
		"slime_fusion_3_2":
			mob = SLIME_LIQUIDO_SCENE.instantiate() as Node2D
			if mob != null and mob.has_method("configure_slime"):
				mob.call("set_split_memory", [{"variant": 0, "count": 3}, {"variant": 1, "count": 2}])
				mob.call("configure_slime", 0, false, 0, [0, 1])
		"slime_fusion_triple":
			mob = SLIME_LIQUIDO_SCENE.instantiate() as Node2D
			if mob != null and mob.has_method("configure_slime"):
				mob.call("set_split_memory", [{"variant": 0, "count": 2}, {"variant": 1, "count": 2}, {"variant": 2, "count": 2}])
				mob.call("configure_slime", 0, false, 0, [0, 1, 2])
		"giga_slime":
			mob = SLIME_LIQUIDO_SCENE.instantiate() as Node2D
			if mob != null and mob.has_method("configure_giga_slime"):
				mob.call("configure_giga_slime", 2, 0, 1.0)
		"avispa_aire":
			mob = AVISPA_AIRE_SCENE.instantiate() as Node2D
			if mob != null and mob.has_method("configure_wasp"):
				mob.call("configure_wasp", 0, 1.0)
		"burbuja_4", "burbuja_7":
			mob = BURBUJA_PRESURIZADA_SCENE.instantiate() as Node2D
			if mob != null and mob.has_method("configure_bubble"):
				mob.call("configure_bubble", 0, 4 if mob_id == "burbuja_4" else 7)
		"charky":
			mob = PUDDLE_LURKER_SCENE.instantiate() as Node2D
		"lancero":
			mob = BLUE_LIQUID_MOB_SCENE.instantiate() as Node2D
			if mob != null and mob.has_method("configure_mob"):
				mob.call("configure_mob", 0, 1.0)
		"nyx":
			mob = NYX_SCENE.instantiate() as Node2D
			if mob != null and mob.has_method("configure_nyx"):
				mob.call("configure_nyx", 0, 1.0)
		"esqueleto":
			mob = ESQUELETO_SCENE.instantiate() as Node2D
		"sloog":
			mob = SLOOG_SCENE.instantiate() as Node2D
			if mob != null and mob.has_method("configure_sloog"):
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
		"el_serafin":
			mob = EL_SERAFIN_SCENE.instantiate() as Node2D
			if mob != null:
				mob.set("force_exceptional_x3", false)
	return mob


func _freeze_mob_static_in_direction(mob: Node2D, mob_id: String, dir_vec: Vector2, dir_key: String, pose_mode: String) -> void:
	if mob == null or not is_instance_valid(mob):
		return
	# Desactivar completamente toda IA, movimiento y temporizadores autónomos
	mob.set_physics_process(false)
	mob.set_process(false)
	if mob is CharacterBody2D:
		(mob as CharacterBody2D).velocity = Vector2.ZERO
	_stop_timers_recursive(mob)

	# Asegurar visibilidad en mobs que emergen de charcos (Charky)
	if mob.has_method("_set_detectable_and_solid"):
		mob.call("_set_detectable_and_solid", true)

	# Desactivar monitoring en áreas de ataque para que no dañen a Rym durante la inspección
	var atk_hb: Node = mob.get_node_or_null("AttackHitbox")
	if atk_hb is Area2D:
		(atk_hb as Area2D).monitoring = false

	# Fijar la dirección exacta de los 8 ángulos
	mob.set("facing_direction", dir_vec)
	mob.set("facing_dir", dir_vec)
	mob.set("attack_dir", dir_vec)
	if mob.get("patrol_points") != null:
		mob.set("patrol_points", [])

	if mob.has_method("_update_weak_point_transform"):
		mob.call("_update_weak_point_transform")
	if mob.has_method("_update_visuals"):
		mob.call("_update_visuals")
	if mob.has_method("_update_visual_rig"):
		mob.call("_update_visual_rig", 0.0)

	# Para el Gólem Sólido (24 animaciones oficiales en 8 direcciones): reproducir pose elegida en ese ángulo exacto
	if mob_id == "golem":
		var spr = mob.get("golem_8dir_sprite")
		if spr is AnimatedSprite2D and (spr as AnimatedSprite2D).sprite_frames != null:
			var a_spr: AnimatedSprite2D = spr as AnimatedSprite2D
			var anim_name: StringName = StringName("%s_%s" % [pose_mode, dir_key])
			if not a_spr.sprite_frames.has_animation(anim_name):
				anim_name = StringName("idle_%s" % dir_key)
			if a_spr.sprite_frames.has_animation(anim_name):
				a_spr.sprite_frames.set_animation_loop(anim_name, true)
				a_spr.play(anim_name)
				a_spr.speed_scale = 0.85 if pose_mode == "attack" else 1.0
	else:
		# Para el resto de mobs: orientar suavemente sprites/visuales según ángulo X sin mover el nodo
		_orient_generic_mob_visuals(mob, dir_vec, pose_mode)

	mob.queue_redraw()


func _orient_generic_mob_visuals(mob: Node2D, dir_vec: Vector2, pose_mode: String) -> void:
	for child in mob.get_children():
		if child is AnimatedSprite2D:
			var sp: AnimatedSprite2D = child as AnimatedSprite2D
			if absf(dir_vec.x) > 0.15:
				sp.flip_h = dir_vec.x < 0.0
		elif child is Node2D and (child.name == "BodyVisual" or child.name == "VisualRig"):
			var vis_node: Node2D = child as Node2D
			for sub in vis_node.get_children():
				if sub is AnimatedSprite2D:
					var sp2: AnimatedSprite2D = sub as AnimatedSprite2D
					if absf(dir_vec.x) > 0.15:
						sp2.flip_h = dir_vec.x < 0.0
			# Pequeña inclinación sutil para reflejar dirección y pose en mobs procedurales
			var tilt: float = dir_vec.x * (0.14 if pose_mode == "attack" else (0.08 if pose_mode == "walk" else 0.03))
			vis_node.rotation = tilt
			vis_node.position = Vector2(dir_vec.x * 3.0, dir_vec.y * 2.0)


func _stop_timers_recursive(node: Node) -> void:
	for child in node.get_children():
		if child is Timer:
			(child as Timer).stop()
			(child as Timer).paused = true
		_stop_timers_recursive(child)


func _populate_projectiles_wing() -> void:
	section_boxes.append({
		"rect": Rect2(Vector2(-1140.0, PROJECTILES_WING_Y - 270.0), Vector2(2280.0, 420.0)),
		"title": "ALA DE PROYECTILES — MUESTRAS ESTÁTICAS PARA INSPECCIÓN VISUAL Y F5",
		"subtitle": "Proyectiles congelados en posición (sin vuelo libre ni expiración) para revisar sprites, estelas y hitboxes con F5",
		"color": Color(0.98, 0.92, 0.34, 0.88)
	})

	var proj_specs: Array[Dictionary] = [
		{"kind": "air_white_e", "pos": Vector2(-930.0, PROJECTILES_WING_Y - 40.0), "dir": Vector2.RIGHT, "label": "FLECHA BLANCA (E)", "sub": "Céfira — Homing suave"},
		{"kind": "air_white_ne", "pos": Vector2(-690.0, PROJECTILES_WING_Y - 40.0), "dir": Vector2(1.0, -1.0).normalized(), "label": "FLECHA BLANCA (NE)", "sub": "Cortable / Atraíble"},
		{"kind": "air_toxic_e", "pos": Vector2(-450.0, PROJECTILES_WING_Y - 40.0), "dir": Vector2.RIGHT, "label": "FLECHA TÓXICA (E)", "sub": "Céfira — Aplica Veneno"},
		{"kind": "air_toxic_se", "pos": Vector2(-210.0, PROJECTILES_WING_Y - 40.0), "dir": Vector2(1.0, 1.0).normalized(), "label": "FLECHA TÓXICA (SE)", "sub": "Homing suave"},
		{"kind": "blue_liquid", "pos": Vector2(40.0, PROJECTILES_WING_Y - 40.0), "dir": Vector2.RIGHT, "label": "PROY. LÍQUIDO AZUL", "sub": "Lancero Acústico"},
		{"kind": "water_jet", "pos": Vector2(280.0, PROJECTILES_WING_Y - 40.0), "dir": Vector2.RIGHT, "label": "CHORRO DE AGUA", "sub": "Charky"},
		{"kind": "tulpa_lance", "pos": Vector2(530.0, PROJECTILES_WING_Y - 40.0), "dir": Vector2.RIGHT, "label": "LANZA DE AGUA", "sub": "Acuarium (Jefe P2)"},
		{"kind": "nyx_arrow", "pos": Vector2(780.0, PROJECTILES_WING_Y - 40.0), "dir": Vector2.RIGHT, "label": "FLECHA CRISTAL NYX", "sub": "Nyx (Piso 1)"},
		{"kind": "tulpa_wave", "pos": Vector2(1010.0, PROJECTILES_WING_Y - 40.0), "dir": Vector2.DOWN, "label": "OLA DE AGUA", "sub": "Acuarium (Piso 2)"}
	]

	for ps: Dictionary in proj_specs:
		var p_pos: Vector2 = ps["pos"] as Vector2
		var p_dir: Vector2 = ps["dir"] as Vector2
		var p_kind: String = str(ps["kind"])

		pedestal_marks.append({
			"pos": p_pos,
			"label": str(ps["label"]),
			"sublabel": str(ps["sub"]),
			"radius": 46.0,
			"color": Color(0.98, 0.90, 0.32, 0.65)
		})

		var proj_node: Area2D = _spawn_static_projectile(p_kind, p_pos, p_dir)
		if proj_node != null:
			showcase_animated_props.append(proj_node)


func _spawn_static_projectile(kind: String, pos: Vector2, dir: Vector2) -> Area2D:
	var proj: Area2D = Area2D.new()
	proj.position = pos
	match kind:
		"air_white_e", "air_white_ne":
			proj.name = "ExhibitWhiteArrow"
			proj.set_script(AIR_WIND_PROJ_SCRIPT)
			world_y_sort.add_child(proj)
			proj.call("setup_projectile", dir, 6.0, 430.0, 0, null, 0, 0.0, 0.0)
		"air_toxic_e", "air_toxic_se":
			proj.name = "ExhibitToxicArrow"
			proj.set_script(AIR_WIND_PROJ_SCRIPT)
			world_y_sort.add_child(proj)
			proj.call("setup_projectile", dir, 5.5, 405.0, 0, null, 1, 0.0, 0.0)
		"blue_liquid":
			proj.name = "ExhibitBlueLiquidProj"
			proj.set_script(BLUE_LIQUID_PROJ_SCRIPT)
			world_y_sort.add_child(proj)
			proj.call("setup_projectile", dir, 3.0, 330.0, 0, null)
		"water_jet":
			proj.name = "ExhibitWaterJetProj"
			proj.set_script(WATER_JET_PROJ_SCRIPT)
			world_y_sort.add_child(proj)
			proj.call("setup_projectile", dir, 5.0, 430.0, 0, null)
		"tulpa_lance":
			proj.name = "ExhibitTulpaLance"
			proj.set_script(TULPA_LANCE_SCRIPT)
			world_y_sort.add_child(proj)
			proj.call("setup_lance", dir, 6.0, 920.0, 540.0, 0, null, false)
		"nyx_arrow":
			proj.name = "ExhibitNyxArrow"
			proj.set_script(NYX_ARROW_SCRIPT)
			world_y_sort.add_child(proj)
			proj.call("setup_arrow", dir, pos + dir * 240.0, 5.0, 4.0, 460.0, 630.0, 0, null)
		"tulpa_wave":
			proj.name = "ExhibitTulpaWave"
			proj.set_script(TULPA_WAVE_SCRIPT)
			world_y_sort.add_child(proj)
			proj.call("setup_wave", 0, dir, 128.0, 30.0, 220.0, 420.0, 6.0, 220.0, 0, null)
		_:
			proj.queue_free()
			return null

	# Congelar movimiento/expiración manteniendo sus colisiones visibles para F5
	proj.set_physics_process(false)
	proj.set_process(false)
	proj.monitoring = false
	proj.monitorable = true
	proj.rotation = dir.angle()
	proj.queue_redraw()
	return proj


func _populate_entities_wing() -> void:
	section_boxes.append({
		"rect": Rect2(Vector2(-1140.0, ENTITIES_WING_Y - 190.0), Vector2(2280.0, 640.0)),
		"title": "ALA DE ENTIDADES, NUBES DE EFECTO, TORBELLINO Y OBJETOS DEL JUEGO",
		"subtitle": "Muestras permanentes y ordenadas: 6 Nubes de Céfira + Fusión, Torbellino (estático), Charcos de Slime/Petróleo, Llave y Orbe",
		"color": Color(0.68, 0.54, 1.0, 0.88)
	})

	# Fila 1: 7 Nubes de Efecto (6 individuales + 1 nube unificada multi-efecto)
	var cloud_specs: Array[Dictionary] = [
		{"eff": 0, "combo": [], "x": -960.0, "label": "NUBE: HIELO", "sub": "Slow 0s->3s | Congela 2s"},
		{"eff": 1, "combo": [], "x": -650.0, "label": "NUBE: OSCURIDAD", "sub": "1s..6s -> Ceguera 3s"},
		{"eff": 2, "combo": [], "x": -340.0, "label": "NUBE: CANSANCIO", "sub": "-3% Est/s + 2s residual"},
		{"eff": 3, "combo": [], "x": -30.0, "label": "NUBE: DRENAJE", "sub": "Efecto Slime #1"},
		{"eff": 4, "combo": [], "x": 280.0, "label": "NUBE: VENENO", "sub": "Efecto Slime #2"},
		{"eff": 5, "combo": [], "x": 590.0, "label": "NUBE: VISCOSO", "sub": "Efecto Slime #3"},
		{"eff": 0, "combo": [0, 1, 2], "x": 920.0, "label": "NUBE FUSIONADA", "sub": "Hielo + Oscuridad + Cansancio"}
	]
	var row1_y: float = ENTITIES_WING_Y - 55.0
	for cs: Dictionary in cloud_specs:
		var c_pos: Vector2 = Vector2(float(cs["x"]), row1_y)
		pedestal_marks.append({
			"pos": c_pos + Vector2(0.0, 86.0),
			"label": str(cs["label"]),
			"sublabel": str(cs["sub"]),
			"radius": 0.0,
			"color": Color(0.74, 0.90, 1.0, 0.90)
		})
		var cloud: Area2D = Area2D.new()
		cloud.name = "ExhibitAirCloud"
		cloud.set_script(AIR_CLOUD_SCRIPT)
		cloud.position = c_pos
		world_y_sort.add_child(cloud)
		var combo_arr: Array = cs["combo"] as Array
		cloud.call("setup_cloud", int(cs["eff"]), 84.0, 99999.0, 0, Vector2.ZERO, Vector2.ZERO, combo_arr)

	# Fila 2: Torbellino de Céfira (sin arrastrar nubes de exhibición), Charcos de Slime/Petróleo y Objetos
	var row2_y: float = ENTITIES_WING_Y + 145.0

	# Torbellino en modo exhibición (gira visualmente y muestra todos sus rangos en F5 sin mover nubes ni proyectiles)
	var wh_pos: Vector2 = Vector2(-840.0, row2_y)
	pedestal_marks.append({
		"pos": wh_pos + Vector2(0.0, 74.0),
		"label": "TORBELLINO (CÉFIRA)",
		"sublabel": "Rangos visibles en F5 (sin arrastrar exhibición)",
		"radius": 0.0,
		"color": Color(0.45, 0.96, 1.0, 0.95)
	})
	var wh: Area2D = Area2D.new()
	wh.name = "ExhibitWhirlwind"
	wh.set_script(AIR_WHIRLWIND_SCRIPT)
	wh.position = wh_pos
	world_y_sort.add_child(wh)
	wh.call("setup_whirlwind", 160.0, 99999.0, 0, null)
	# Mantener exhibición ordenada sin absorber las nubes de la sala
	wh.set("cloud_pull_radius", 0.0)
	wh.set("cloud_absorb_radius", 56.0)
	wh.set("cloud_pull_speed", 0.0)
	wh.set("projectile_pull_speed", 0.0)
	wh.set("player_pull_min_speed", 65.0)
	wh.set("player_pull_max_speed", 110.0)

	# 4 Charcos de Slime (3 individuales + 1 fusionado) y 1 Charco de Petróleo
	var puddle_specs: Array[Dictionary] = [
		{"type": "slime", "kind": 0, "combo": [0], "x": -460.0, "label": "CHARCO MANÁ"},
		{"type": "slime", "kind": 1, "combo": [1], "x": -240.0, "label": "CHARCO ÁCIDO"},
		{"type": "slime", "kind": 2, "combo": [2], "x": -20.0, "label": "CHARCO VISCOSO"},
		{"type": "slime", "kind": 0, "combo": [0, 1, 2], "x": 220.0, "label": "CHARCO FUSIONADO"},
		{"type": "oil", "kind": 0, "combo": [], "x": 470.0, "label": "CHARCO PETRÓLEO"}
	]
	for pd: Dictionary in puddle_specs:
		var pp: Vector2 = Vector2(float(pd["x"]), row2_y)
		pedestal_marks.append({
			"pos": pp + Vector2(0.0, 68.0),
			"label": str(pd["label"]),
			"sublabel": "",
			"radius": 0.0,
			"color": Color(0.58, 0.96, 0.72, 0.90)
		})
		if str(pd["type"]) == "slime":
			var sp: Area2D = Area2D.new()
			sp.name = "ExhibitSlimePuddle"
			sp.set_script(SLIME_PUDDLE_SCRIPT)
			sp.position = pp
			world_y_sort.add_child(sp)
			sp.call("setup_puddle", int(pd["kind"]), 0, 99999.0, pd["combo"] as Array)
		else:
			var op: Area2D = Area2D.new()
			op.name = "ExhibitOilPuddle"
			op.set_script(OIL_PUDDLE_SCRIPT)
			op.position = pp
			world_y_sort.add_child(op)
			op.call("setup_oil_puddle", 0, 99999.0, 56.0)

	# Fila 3: comparación de charcos — Slime mediano (1.0x) vs Giga Slime (1.4x, +40%)
	var row3_y: float = ENTITIES_WING_Y + 340.0
	var cmp_specs: Array[Dictionary] = [
		{"x": -300.0, "mult": 1.0, "label": "CHARCO SLIME MEDIANO (1.0x)"},
		{"x": 140.0, "mult": 1.4, "label": "CHARCO GIGA SLIME (1.4x = +40%)"}
	]
	for cp: Dictionary in cmp_specs:
		var cp_pos: Vector2 = Vector2(float(cp["x"]), row3_y)
		pedestal_marks.append({
			"pos": cp_pos + Vector2(0.0, 110.0),
			"label": str(cp["label"]),
			"sublabel": "",
			"radius": 0.0,
			"color": Color(0.96, 0.88, 0.50, 0.92)
		})
		var cmp_p: Area2D = Area2D.new()
		cmp_p.name = "ExhibitCompareSlimePuddle"
		cmp_p.set_script(SLIME_PUDDLE_SCRIPT)
		cmp_p.position = cp_pos
		world_y_sort.add_child(cmp_p)
		cmp_p.call("setup_puddle", 2, 0, 99999.0, [2], float(cp["mult"]))

	# Objetos interactivos: Llave de Sala y Orbe de Curación
	var key_pos: Vector2 = Vector2(730.0, row2_y)
	pedestal_marks.append({
		"pos": key_pos,
		"label": "LLAVE DE SALA",
		"sublabel": "Interactivo",
		"radius": 38.0,
		"color": Color(1.0, 0.88, 0.34, 0.85)
	})
	if LLAVE_SCENE != null:
		var k_inst: Node2D = LLAVE_SCENE.instantiate() as Node2D
		if k_inst != null:
			k_inst.position = key_pos
			world_y_sort.add_child(k_inst)
			k_inst.set_physics_process(false)
			if k_inst is Area2D:
				(k_inst as Area2D).monitoring = false

	var orb_pos: Vector2 = Vector2(930.0, row2_y)
	pedestal_marks.append({
		"pos": orb_pos,
		"label": "ORBE DE CURACIÓN",
		"sublabel": "Drop enemigo",
		"radius": 38.0,
		"color": Color(0.36, 1.0, 0.68, 0.85)
	})
	if ORBE_SCENE != null:
		var o_inst: Node2D = ORBE_SCENE.instantiate() as Node2D
		if o_inst != null:
			o_inst.position = orb_pos
			world_y_sort.add_child(o_inst)
			o_inst.set_physics_process(false)
			if o_inst is Area2D:
				(o_inst as Area2D).monitoring = false


func _build_gallery_toolbar() -> void:
	gallery_ui_layer = CanvasLayer.new()
	gallery_ui_layer.name = "GalleryToolbarLayer"
	gallery_ui_layer.layer = 18
	add_child(gallery_ui_layer)

	var bar: ColorRect = ColorRect.new()
	bar.name = "ToolbarPanel"
	bar.color = Color(0.05, 0.08, 0.14, 0.88)
	bar.offset_left = 300.0
	bar.offset_top = 10.0
	bar.offset_right = 1266.0
	bar.offset_bottom = 52.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gallery_ui_layer.add_child(bar)

	var x_cur: float = 8.0
	x_cur = _add_toolbar_btn(bar, "PROYECTILES", x_cur, 108.0, Color(0.98, 0.92, 0.36), func() -> void: _teleport_player(Vector2(0.0, PROJECTILES_WING_Y + 90.0)))
	x_cur = _add_toolbar_btn(bar, "MOBS 8-DIR", x_cur, 104.0, Color(0.45, 0.90, 1.0), func() -> void: _teleport_player(Vector2(0.0, MOB_START_Y - 70.0)))
	x_cur = _add_toolbar_btn(bar, "JEFES 8-DIR", x_cur, 104.0, Color(1.0, 0.66, 0.38), func() -> void: _teleport_player(Vector2(0.0, MOB_START_Y + float(_get_mob_row_index("rey_golem")) * MOB_ROW_STEP_Y - 70.0)))
	x_cur = _add_toolbar_btn(bar, "ENTIDADES", x_cur, 98.0, Color(0.76, 0.64, 1.0), func() -> void: _teleport_player(Vector2(0.0, ENTITIES_WING_Y - 120.0)))

	pose_btn = _create_toolbar_btn(bar, "POSE: IDLE", x_cur, 118.0, Color(0.55, 1.0, 0.72))
	pose_btn.pressed.connect(_on_cycle_pose_pressed)
	x_cur += 126.0

	hitbox_btn = _create_toolbar_btn(bar, "HITBOXES [F5]", x_cur, 128.0, Color(0.42, 0.98, 1.0))
	hitbox_btn.pressed.connect(_on_toggle_hitboxes_btn_pressed)
	x_cur += 136.0

	var back_btn: Button = _create_toolbar_btn(bar, "VOLVER [F6]", x_cur, 118.0, Color(1.0, 0.56, 0.58))
	back_btn.pressed.connect(_on_return_pressed)


func _create_toolbar_btn(parent_node: Control, txt: String, x_pos: float, width_px: float, col: Color) -> Button:
	var btn: Button = Button.new()
	btn.text = txt
	btn.offset_left = x_pos
	btn.offset_top = 6.0
	btn.offset_right = x_pos + width_px
	btn.offset_bottom = 36.0
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.add_theme_font_size_override("font_size", 11)
	btn.add_theme_color_override("font_color", col)
	parent_node.add_child(btn)
	return btn


func _add_toolbar_btn(parent_node: Control, txt: String, x_pos: float, width_px: float, col: Color, cb: Callable) -> float:
	var btn: Button = _create_toolbar_btn(parent_node, txt, x_pos, width_px, col)
	btn.pressed.connect(cb)
	return x_pos + width_px + 8.0


func _get_mob_row_index(mob_id: String) -> int:
	for idx in range(MOB_ROWS.size()):
		if str(MOB_ROWS[idx]["id"]) == mob_id:
			return idx
	return 0


func _teleport_player(target_pos: Vector2) -> void:
	if player != null and is_instance_valid(player):
		player.global_position = target_pos
		player.velocity = Vector2.ZERO


func _on_cycle_pose_pressed() -> void:
	current_pose_index = (current_pose_index + 1) % pose_modes.size()
	var pose_name: String = pose_modes[current_pose_index]
	if pose_btn != null:
		pose_btn.text = "POSE: %s" % pose_name.to_upper()
	for entry: Dictionary in showcase_mobs:
		var m_node: Node2D = entry["node"] as Node2D
		if m_node != null and is_instance_valid(m_node):
			_freeze_mob_static_in_direction(
				m_node,
				str(entry["id"]),
				entry["dir_vec"] as Vector2,
				str(entry["dir_key"]),
				pose_name
			)
	if player != null and is_instance_valid(player):
		player._show_popup("POSE DE EXHIBICIÓN: %s" % pose_name.to_upper(), Color(0.55, 1.0, 0.72))


func _on_toggle_hitboxes_btn_pressed() -> void:
	GameState.toggle_debug_hitboxes()
	if player != null and is_instance_valid(player):
		player._show_popup(
			"[F5] HITBOXES VISIBLES" if GameState.debug_show_hitboxes else "[F5] HITBOXES OCULTAS",
			Color(0.42, 0.98, 1.0)
		)


func _on_return_pressed() -> void:
	GameState.toggle_exhibition_gallery()


func _process(delta: float) -> void:
	anim_clock += delta
	# Mantener pulso visual suave en los proyectiles estáticos sin desplazar su posición
	for p_node in showcase_animated_props:
		if p_node != null and is_instance_valid(p_node):
			if p_node.get("anim_t") != null:
				p_node.set("anim_t", anim_clock)
			p_node.queue_redraw()


func _on_gallery_floor_draw() -> void:
	if gallery_floor == null:
		return
	var floor_rect: Rect2 = Rect2(
		Vector2(GALLERY_MIN_X, GALLERY_MIN_Y),
		Vector2(GALLERY_MAX_X - GALLERY_MIN_X, GALLERY_MAX_Y - GALLERY_MIN_Y)
	)
	gallery_floor.draw_rect(floor_rect, Color(0.065, 0.08, 0.125, 1.0))

	# Cuadrícula métrica limpia de estudio
	var grid_col: Color = Color(0.14, 0.18, 0.26, 0.45)
	var gx: float = GALLERY_MIN_X
	while gx <= GALLERY_MAX_X:
		gallery_floor.draw_line(Vector2(gx, GALLERY_MIN_Y), Vector2(gx, GALLERY_MAX_Y), grid_col, 1.0)
		gx += 110.0
	var gy: float = GALLERY_MIN_Y
	while gy <= GALLERY_MAX_Y:
		gallery_floor.draw_line(Vector2(GALLERY_MIN_X, gy), Vector2(GALLERY_MAX_X, gy), grid_col, 1.0)
		gy += 110.0

	# Marco perimetral del mapa de exhibición
	gallery_floor.draw_rect(floor_rect, Color(0.32, 0.62, 0.88, 0.72), false, 4.0)

	var font: Font = ThemeDB.fallback_font
	for box: Dictionary in section_boxes:
		var r: Rect2 = box["rect"] as Rect2
		var c: Color = box["color"] as Color
		gallery_floor.draw_rect(r, Color(c.r, c.g, c.b, 0.045))
		gallery_floor.draw_rect(r, Color(c.r, c.g, c.b, 0.55), false, 2.5)
		if font:
			gallery_floor.draw_string(font, r.position + Vector2(20.0, 26.0), str(box["title"]), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 40.0, 16, c)
			gallery_floor.draw_string(font, r.position + Vector2(20.0, 46.0), str(box["subtitle"]), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 40.0, 11, Color(0.80, 0.88, 0.96, 0.85))

	# Pedestales y etiquetas de columnas / entidades
	for pm: Dictionary in pedestal_marks:
		var pos: Vector2 = pm["pos"] as Vector2
		var rad: float = float(pm["radius"])
		var col: Color = pm["color"] as Color
		if rad > 1.0:
			gallery_floor.draw_circle(pos, rad, Color(col.r, col.g, col.b, 0.08))
			gallery_floor.draw_arc(pos, rad, 0.0, TAU, 28, Color(col.r, col.g, col.b, 0.45), 1.6)
		if font:
			var lbl: String = str(pm["label"])
			var sub: String = str(pm["sublabel"])
			var lbl_y: float = pos.y + (rad + 18.0 if rad > 1.0 else 0.0)
			if not lbl.is_empty():
				gallery_floor.draw_string(font, Vector2(pos.x - 110.0, lbl_y), lbl, HORIZONTAL_ALIGNMENT_CENTER, 220.0, 11, col)
			if not sub.is_empty():
				gallery_floor.draw_string(font, Vector2(pos.x - 110.0, lbl_y + 14.0), sub, HORIZONTAL_ALIGNMENT_CENTER, 220.0, 9, Color(0.76, 0.84, 0.94, 0.82))

extends Node2D
class_name HitboxDebugOverlay

## Visualizador Global de Hitboxes en Tiempo Real (Atajo F5)
## - Alterna la visualización de TODAS las hitboxes y áreas de daño/colisión activas de la escena:
##   Rym, K-Setsúna, Destello Negro, Reflejo del Vacío, Mirada del Prisma, Gólem Sólido (cristal/cuerpo/ataque),
##   Céfira — Heraldo del Viento, Torbellino (rangos de atracción y unificación), nubes, flechas/proyectiles y muros.
## - Respeta el estado inicial ya configurado (por ejemplo, la hitbox visible del cristal del Gólem Sólido)
##   sin sobrescribir ni romper ajustes propios de los enemigos.

const MAX_NODES_PER_FRAME: int = 4500

var badge_layer: CanvasLayer = null
var badge_panel: ColorRect = null
var badge_label: Label = null


func _ready() -> void:
	name = "HitboxDebugOverlay"
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 4000
	z_as_relative = false
	top_level = true
	_setup_hud_badge()
	_sync_visibility()


func _setup_hud_badge() -> void:
	badge_layer = CanvasLayer.new()
	badge_layer.name = "HitboxDebugBadgeLayer"
	badge_layer.layer = 95
	add_child(badge_layer)

	badge_panel = ColorRect.new()
	badge_panel.name = "HitboxBadgePanel"
	badge_panel.color = Color(0.05, 0.08, 0.14, 0.84)
	badge_panel.offset_left = 14.0
	badge_panel.offset_top = 678.0
	badge_panel.offset_right = 768.0
	badge_panel.offset_bottom = 708.0
	badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_panel.visible = false
	badge_layer.add_child(badge_panel)

	badge_label = Label.new()
	badge_label.name = "HitboxBadgeLabel"
	badge_label.offset_left = 10.0
	badge_label.offset_top = 5.0
	badge_label.offset_right = 746.0
	badge_label.offset_bottom = 26.0
	badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_label.add_theme_font_size_override("font_size", 11)
	badge_label.add_theme_color_override("font_color", Color(0.72, 0.98, 1.0, 0.98))
	badge_label.text = "[F5] HITBOXES: ACTIVAS  |  Cian: Rym/Vórtice  •  Morado: K-Setsúna/Cristal  •  Rojo: Ataques  •  Amarillo: Proyectiles  •  Ámbar: Enemigos"
	badge_panel.add_child(badge_label)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: int = event.keycode if event.keycode != 0 else event.physical_keycode
		if kc == KEY_F5:
			get_viewport().set_input_as_handled()
			GameState.toggle_debug_hitboxes()
			_sync_visibility()
			_notify_player_popup()
			return
		if kc == KEY_F6 and not get_tree().paused:
			get_viewport().set_input_as_handled()
			GameState.toggle_exhibition_gallery()
			return
		if kc == KEY_F7 and not get_tree().paused:
			get_viewport().set_input_as_handled()
			GameState.toggle_sector_b2_cache()
			return


func _notify_player_popup() -> void:
	if get_tree() == null:
		return
	var p_node: Node = get_tree().get_first_node_in_group("player")
	if p_node != null and is_instance_valid(p_node) and p_node.has_method("_show_popup"):
		if GameState.debug_show_hitboxes:
			p_node.call("_show_popup", "[F5] HITBOXES VISIBLES", Color(0.42, 0.98, 1.0))
		else:
			p_node.call("_show_popup", "[F5] HITBOXES OCULTAS", Color(0.78, 0.84, 0.95))


func _sync_visibility() -> void:
	var active: bool = GameState.debug_show_hitboxes
	visible = active
	if badge_panel != null and is_instance_valid(badge_panel):
		badge_panel.visible = active and _is_playable_2d_scene()
	queue_redraw()


func _is_playable_2d_scene() -> bool:
	if get_tree() == null or get_tree().current_scene == null:
		return false
	var sc_name: String = get_tree().current_scene.name
	if sc_name == "MainMenu" or sc_name == "Test3DRealm":
		return false
	return true


func _process(_delta: float) -> void:
	var active: bool = GameState.debug_show_hitboxes
	if visible != active:
		visible = active
	var show_2d: bool = active and _is_playable_2d_scene()
	if badge_panel != null and is_instance_valid(badge_panel):
		badge_panel.visible = show_2d
	if show_2d:
		queue_redraw()


func _draw() -> void:
	if not GameState.debug_show_hitboxes or not _is_playable_2d_scene():
		return
	var root_scene: Node = get_tree().current_scene
	if root_scene == null:
		return

	var visited_count: int = 0
	var stack: Array[Node] = [root_scene]
	while not stack.is_empty() and visited_count < MAX_NODES_PER_FRAME:
		var node: Node = stack.pop_back()
		if node == null or not is_instance_valid(node) or node == self:
			continue
		visited_count += 1

		if node is CollisionShape2D:
			_draw_collision_shape_node(node as CollisionShape2D)
		elif node is CollisionPolygon2D:
			_draw_collision_polygon_node(node as CollisionPolygon2D)

		for child in node.get_children():
			stack.append(child)

	# Áreas de habilidades y rangos lógicos (Rym, Torbellino y Nubes elípticas)
	_draw_player_skill_hitboxes()
	_draw_whirlwind_extra_ranges()
	_draw_air_cloud_ellipses()


func _classify_owner(owner_node: Node) -> Dictionary:
	if owner_node == null:
		return {"stroke": Color(0.8, 0.8, 0.8, 0.65), "fill": Color(0.8, 0.8, 0.8, 0.12), "width": 1.6, "tag": ""}

	if owner_node is Area2D:
		var area: Area2D = owner_node as Area2D
		var area_name: String = area.name
		if area_name == "KsexunaHitbox":
			var is_on: bool = area.monitoring
			return {
				"stroke": Color(0.86, 0.34, 1.0, 0.96 if is_on else 0.42),
				"fill": Color(0.86, 0.34, 1.0, 0.28 if is_on else 0.06),
				"width": 2.4 if is_on else 1.4,
				"tag": "K-SETSÚNA" if is_on else ""
			}
		if area.is_in_group("golem_weak_point"):
			var golem_owner: Node = area.get_parent()
			var wp_vuln: bool = true
			if golem_owner != null and golem_owner.has_method("is_crystal_vulnerable"):
				wp_vuln = bool(golem_owner.call("is_crystal_vulnerable"))
			if wp_vuln:
				return {
					"stroke": Color(0.98, 0.38, 1.0, 0.96),
					"fill": Color(0.92, 0.26, 1.0, 0.26),
					"width": 2.4,
					"tag": "CRISTAL VULNERABLE"
				}
			return {
				"stroke": Color(0.68, 0.66, 0.84, 0.72),
				"fill": Color(0.55, 0.54, 0.72, 0.12),
				"width": 1.6,
				"tag": "CRISTAL INMUNE"
			}
		if area.is_in_group("golem_body_hitbox") or area.is_in_group("boss_hurtbox"):
			return {
				"stroke": Color(1.0, 0.74, 0.22, 0.90),
				"fill": Color(1.0, 0.68, 0.18, 0.14),
				"width": 2.0,
				"tag": "HURTBOX"
			}
		if area.is_in_group("air_whirlwinds"):
			return {
				"stroke": Color(0.24, 0.96, 1.0, 0.90),
				"fill": Color(0.24, 0.96, 1.0, 0.06),
				"width": 2.0,
				"tag": "TORBELLINO"
			}
		if area.is_in_group("air_effect_clouds"):
			return {
				"stroke": Color(0.72, 0.90, 1.0, 0.86),
				"fill": Color(0.60, 0.84, 1.0, 0.10),
				"width": 1.8,
				"tag": "NUBE"
			}
		if (
			area.is_in_group("air_wind_projectiles")
			or area.is_in_group("cuttable_projectiles")
			or area.is_in_group("tulpa_water_lances")
			or area.is_in_group("nyx_crystal_arrows")
			or area.is_in_group("water_jet_projectiles")
		):
			return {
				"stroke": Color(0.96, 1.0, 0.26, 0.96),
				"fill": Color(0.96, 1.0, 0.26, 0.22),
				"width": 2.0,
				"tag": "PROY"
			}
		if area_name == "AttackHitbox" or area.is_in_group("tulpa_passable_waves"):
			var active_atk: bool = area.monitoring
			return {
				"stroke": Color(1.0, 0.24, 0.24, 0.96 if active_atk else 0.45),
				"fill": Color(1.0, 0.22, 0.22, 0.24 if active_atk else 0.06),
				"width": 2.2 if active_atk else 1.4,
				"tag": "ATAQUE" if active_atk else ""
			}
		# Otras zonas de efecto (charcos de slime / petróleo / triggers)
		return {
			"stroke": Color(0.44, 0.96, 0.58, 0.72),
			"fill": Color(0.44, 0.96, 0.58, 0.10),
			"width": 1.6,
			"tag": ""
		}

	if owner_node.is_in_group("player"):
		return {
			"stroke": Color(0.22, 0.94, 1.0, 0.96),
			"fill": Color(0.22, 0.94, 1.0, 0.20),
			"width": 2.2,
			"tag": "RYM"
		}
	if owner_node.is_in_group("boss") or owner_node.is_in_group("final_boss"):
		return {
			"stroke": Color(1.0, 0.52, 0.24, 0.94),
			"fill": Color(1.0, 0.48, 0.20, 0.18),
			"width": 2.2,
			"tag": "JEFE"
		}
	if owner_node.is_in_group("enemies"):
		return {
			"stroke": Color(1.0, 0.74, 0.24, 0.90),
			"fill": Color(1.0, 0.70, 0.20, 0.16),
			"width": 1.8,
			"tag": ""
		}
	if owner_node is StaticBody2D:
		return {
			"stroke": Color(0.68, 0.76, 0.88, 0.24),
			"fill": Color(0.68, 0.76, 0.88, 0.04),
			"width": 1.1,
			"tag": ""
		}
	return {
		"stroke": Color(0.75, 0.85, 0.95, 0.55),
		"fill": Color(0.75, 0.85, 0.95, 0.10),
		"width": 1.4,
		"tag": ""
	}


func _draw_collision_shape_node(col: CollisionShape2D) -> void:
	if col.disabled or col.shape == null or not col.is_visible_in_tree():
		return
	var owner_n: Node = col.get_parent()
	if owner_n is Node2D and not (owner_n as Node2D).is_visible_in_tree():
		return
	if owner_n != null and owner_n.get("is_submerged_hidden") == true:
		return
	# En enemigos con hurtboxes dedicadas (como el Gólem Sólido), la colisión de pies es solo de entorno/paredes, no hitbox de combate
	if owner_n is CharacterBody2D and owner_n.is_in_group("uses_area_hurtbox_only"):
		return

	var style: Dictionary = _classify_owner(owner_n)
	var stroke_c: Color = style["stroke"] as Color
	var fill_c: Color = style["fill"] as Color
	var line_w: float = float(style["width"])
	var tag: String = str(style["tag"])
	var xf: Transform2D = col.global_transform
	var shp: Shape2D = col.shape

	if shp is CircleShape2D:
		var r: float = (shp as CircleShape2D).radius
		var sx: float = xf.x.length()
		var sy: float = xf.y.length()
		var eff_r: float = r * ((sx + sy) * 0.5)
		if eff_r > 0.5:
			draw_circle(xf.origin, eff_r, fill_c)
			draw_arc(xf.origin, eff_r, 0.0, TAU, 28, stroke_c, line_w)
			_draw_tag(xf.origin + Vector2(0.0, -eff_r - 4.0), tag, stroke_c)
	elif shp is RectangleShape2D:
		var half: Vector2 = (shp as RectangleShape2D).size * 0.5
		var pts: PackedVector2Array = PackedVector2Array([
			xf * Vector2(-half.x, -half.y),
			xf * Vector2(half.x, -half.y),
			xf * Vector2(half.x, half.y),
			xf * Vector2(-half.x, half.y)
		])
		draw_colored_polygon(pts, fill_c)
		var loop_pts: PackedVector2Array = pts.duplicate()
		loop_pts.append(pts[0])
		draw_polyline(loop_pts, stroke_c, line_w)
		_draw_tag(xf.origin + Vector2(0.0, -half.y - 6.0), tag, stroke_c)
	elif shp is CapsuleShape2D:
		var cap: CapsuleShape2D = shp as CapsuleShape2D
		var pts_c: PackedVector2Array = _build_capsule_world_polygon(xf, cap.radius, cap.height)
		if pts_c.size() >= 3:
			draw_colored_polygon(pts_c, fill_c)
			var loop_c: PackedVector2Array = pts_c.duplicate()
			loop_c.append(pts_c[0])
			draw_polyline(loop_c, stroke_c, line_w)
			_draw_tag(xf.origin + Vector2(0.0, -cap.height * 0.5 - 6.0), tag, stroke_c)
	elif shp is ConvexPolygonShape2D:
		var raw_pts: PackedVector2Array = (shp as ConvexPolygonShape2D).points
		if raw_pts.size() >= 3:
			var world_pts: PackedVector2Array = PackedVector2Array()
			for p: Vector2 in raw_pts:
				world_pts.append(xf * p)
			draw_colored_polygon(world_pts, fill_c)
			var loop_p: PackedVector2Array = world_pts.duplicate()
			loop_p.append(world_pts[0])
			draw_polyline(loop_p, stroke_c, line_w)
	elif shp is SegmentShape2D:
		var seg: SegmentShape2D = shp as SegmentShape2D
		draw_line(xf * seg.a, xf * seg.b, stroke_c, line_w)


func _draw_collision_polygon_node(col_poly: CollisionPolygon2D) -> void:
	if col_poly.disabled or col_poly.polygon.size() < 3 or not col_poly.is_visible_in_tree():
		return
	var owner_n: Node = col_poly.get_parent()
	var style: Dictionary = _classify_owner(owner_n)
	var stroke_c: Color = style["stroke"] as Color
	var fill_c: Color = style["fill"] as Color
	var line_w: float = float(style["width"])
	var xf: Transform2D = col_poly.global_transform
	var world_pts: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in col_poly.polygon:
		world_pts.append(xf * p)
	draw_colored_polygon(world_pts, fill_c)
	var loop_pts: PackedVector2Array = world_pts.duplicate()
	loop_pts.append(world_pts[0])
	draw_polyline(loop_pts, stroke_c, line_w)


func _build_capsule_world_polygon(xf: Transform2D, radius: float, height: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	var half_cyl: float = maxf(0.0, (height * 0.5) - radius)
	var arc_steps: int = 10
	# Semicírculo superior
	for i in range(arc_steps + 1):
		var a: float = PI + (PI * float(i) / float(arc_steps))
		pts.append(xf * Vector2(cos(a) * radius, -half_cyl + sin(a) * radius))
	# Semicírculo inferior
	for j in range(arc_steps + 1):
		var a2: float = PI * float(j) / float(arc_steps)
		pts.append(xf * Vector2(cos(a2) * radius, half_cyl + sin(a2) * radius))
	return pts


func _draw_player_skill_hitboxes() -> void:
	var p_node: Node = get_tree().get_first_node_in_group("player")
	if p_node == null or not is_instance_valid(p_node) or not (p_node is Node2D):
		return
	var player: Node2D = p_node as Node2D
	if player.get("is_dead") == true:
		return

	var p_pos: Vector2 = player.global_position

	# 1. Reflejo del Vacío (radio de onda expansiva + empuje)
	var s2_rad_v = player.get("skill2_radius")
	var s2_rad: float = float(s2_rad_v) if s2_rad_v != null else 195.0
	var s2_wave_v = player.get("skill2_wave_timer")
	var s2_active: bool = (s2_wave_v != null and float(s2_wave_v) > 0.0)
	var s2_col: Color = Color(0.32, 0.78, 1.0, 0.90 if s2_active else 0.24)
	if s2_active:
		draw_circle(p_pos, s2_rad, Color(0.32, 0.78, 1.0, 0.14))
	draw_arc(p_pos, s2_rad, 0.0, TAU, 44, s2_col, 2.2 if s2_active else 1.2)
	if s2_active:
		_draw_tag(p_pos + Vector2(0.0, -s2_rad - 6.0), "REFLEJO DEL VACÍO", s2_col)

	# 2. Mirada del Prisma (radio +15% = 241.5 px; referencia tenue en reposo y relleno vivo al activar)
	var s3_rad_v = player.get("skill3_radius")
	var s3_rad: float = float(s3_rad_v) if s3_rad_v != null else 241.5
	var ulti_v = player.get("ulti_active_timer")
	var cast_v = player.get("is_casting_prism_gaze")
	var s3_active: bool = (ulti_v != null and float(ulti_v) > 0.0) or (cast_v == true)
	var u_col: Color = Color(0.92, 0.36, 1.0, 0.92 if s3_active else 0.22)
	if s3_active:
		draw_circle(p_pos, s3_rad, Color(0.92, 0.36, 1.0, 0.14))
	draw_arc(p_pos, s3_rad, 0.0, TAU, 48, u_col, 2.4 if s3_active else 1.2)
	if s3_active:
		_draw_tag(p_pos + Vector2(0.0, -s3_rad - 6.0), "MIRADA DEL PRISMA", u_col)

	# 3. Destello Negro (corredor de impacto activo + segmento a altura de cristal)
	var bf_trail_v = player.get("black_flash_trail")
	if bf_trail_v is Dictionary and not (bf_trail_v as Dictionary).is_empty():
		var bf_dict: Dictionary = bf_trail_v as Dictionary
		var p_from: Vector2 = bf_dict["from"] as Vector2
		var p_to: Vector2 = bf_dict["to"] as Vector2
		var bf_col: Color = Color(0.30, 0.68, 1.0, 0.92)
		var seg_vec: Vector2 = p_to - p_from
		if seg_vec.length_squared() > 4.0:
			var perp: Vector2 = Vector2(-seg_vec.y, seg_vec.x).normalized() * 50.0
			var corr_pts: PackedVector2Array = PackedVector2Array([
				p_from + perp, p_to + perp, p_to - perp, p_from - perp
			])
			draw_colored_polygon(corr_pts, Color(0.28, 0.62, 1.0, 0.14))
			var loop_bf: PackedVector2Array = corr_pts.duplicate()
			loop_bf.append(corr_pts[0])
			draw_polyline(loop_bf, bf_col, 2.0)
			# Segmento a altura de hoja/cristal (y - 34)
			draw_line(p_from + Vector2(0.0, -34.0), p_to + Vector2(0.0, -34.0), Color(0.92, 0.45, 1.0, 0.85), 2.0)
			_draw_tag((p_from + p_to) * 0.5 + Vector2(0.0, -56.0), "DESTELLO NEGRO", bf_col)


func _draw_whirlwind_extra_ranges() -> void:
	for node in get_tree().get_nodes_in_group("air_whirlwinds"):
		if not is_instance_valid(node) or not (node is Node2D):
			continue
		var wh: Node2D = node as Node2D
		var pos: Vector2 = wh.global_position
		var cloud_r_v = wh.get("cloud_pull_radius")
		var absorb_r_v = wh.get("cloud_absorb_radius")
		if cloud_r_v != null:
			draw_arc(pos, float(cloud_r_v), 0.0, TAU, 48, Color(0.55, 0.88, 1.0, 0.42), 1.4)
		if absorb_r_v != null:
			var abs_r: float = float(absorb_r_v)
			draw_arc(pos, abs_r, 0.0, TAU, 28, Color(0.95, 0.55, 1.0, 0.85), 2.0)
			_draw_tag(pos + Vector2(0.0, -abs_r - 5.0), "FUSIÓN VÓRTICE", Color(0.95, 0.65, 1.0, 0.92))


func _draw_air_cloud_ellipses() -> void:
	for node in get_tree().get_nodes_in_group("air_effect_clouds"):
		if not is_instance_valid(node) or not (node is Node2D):
			continue
		var cl: Node2D = node as Node2D
		var r_v = cl.get("cloud_radius")
		if r_v == null:
			continue
		var cr: float = float(r_v)
		var rx: float = cr * 1.06
		var ry: float = cr * 0.74
		var pts: PackedVector2Array = PackedVector2Array()
		for i in range(33):
			var a: float = (TAU / 32.0) * float(i)
			pts.append(cl.global_position + Vector2(cos(a) * rx, sin(a) * ry))
		draw_polyline(pts, Color(0.84, 0.96, 1.0, 0.62), 1.4)


func _draw_tag(world_pos: Vector2, text_val: String, col: Color) -> void:
	if text_val.is_empty():
		return
	var font: Font = ThemeDB.fallback_font
	if font:
		draw_string(
			font,
			world_pos + Vector2(-56.0, 0.0),
			text_val,
			HORIZONTAL_ALIGNMENT_CENTER,
			112.0,
			9,
			Color(col.r, col.g, col.b, 0.96)
		)

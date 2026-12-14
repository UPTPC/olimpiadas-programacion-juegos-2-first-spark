extends Node2D
class_name TulpaBossRiver_JefeP2

## Río / Riachuelo perimetral del mapa del Jefe del Piso 2 (Tulpa Hidromorfa)
## - Reemplaza la franja/borde rojo oscuro de la cámara BOSS_58X58 por un cauce de agua claro
##   e integrado al suelo, con orillas limpias, flujo sutil animado y circuito cerrado continuo.
## - Expone utilidades de muestreo y proyección por arco para que Tulpa (y sus clones de Fase 2)
##   puedan recorrer el río mostrando solo su cabecita/puntito y emerger a voluntad.

@export var river_width: float = 68.0
@export var bank_extra_width: float = 16.0
@export var flow_speed: float = 78.0

var center_world: Vector2 = Vector2.ZERO
var loop_points: PackedVector2Array = PackedVector2Array()
var cumulative_lengths: PackedFloat32Array = PackedFloat32Array()
var total_length: float = 0.0
var anim_time: float = 0.0


func _ready() -> void:
	add_to_group("tulpa_boss_river")
	z_index = -9
	if loop_points.is_empty():
		setup_boss_river(global_position)


func setup_boss_river(arena_center_w: Vector2, half_span: float = 742.0, corner_cut: float = 150.0, width_px: float = 68.0) -> void:
	center_world = arena_center_w
	global_position = arena_center_w
	river_width = maxf(42.0, width_px)
	_build_smooth_river_loop(half_span, corner_cut)
	queue_redraw()


func _build_smooth_river_loop(half_span: float, corner_cut: float) -> void:
	# Circuito octogonal suavizado que sigue exactamente el trazo perimetral de BOSS_58X58
	# (donde antes quedaba la franja rojo oscuro), con ligeras ondulaciones naturales de riachuelo.
	var c_in: float = half_span - corner_cut
	var anchors: Array[Vector2] = [
		Vector2(-c_in, -half_span),
		Vector2(c_in, -half_span),
		Vector2(half_span, -c_in),
		Vector2(half_span, c_in),
		Vector2(c_in, half_span),
		Vector2(-c_in, half_span),
		Vector2(-half_span, c_in),
		Vector2(-half_span, -c_in)
	]

	var raw_pts: Array[Vector2] = []
	var n: int = anchors.size()
	for i in range(n):
		var p_prev: Vector2 = anchors[(i - 1 + n) % n]
		var p_curr: Vector2 = anchors[i]
		var p_next: Vector2 = anchors[(i + 1) % n]

		var seg_in: Vector2 = p_curr - p_prev
		var seg_out: Vector2 = p_next - p_curr
		var corner_r: float = minf(76.0, minf(seg_in.length(), seg_out.length()) * 0.28)
		var corner_start: Vector2 = p_curr - seg_in.normalized() * corner_r
		var corner_end: Vector2 = p_curr + seg_out.normalized() * corner_r

		# Curva suave en cada esquina (quad Bezier)
		for k in range(5):
			var t: float = float(k) / 4.0
			var q0: Vector2 = corner_start.lerp(p_curr, t)
			var q1: Vector2 = p_curr.lerp(corner_end, t)
			raw_pts.append(q0.lerp(q1, t))

		# Tramo recto con ondulación orgánica muy sutil para aspecto de riachuelo natural
		var next_in_len: float = seg_out.length()
		var next_corner_r: float = minf(76.0, next_in_len * 0.28)
		var straight_end: Vector2 = p_next - seg_out.normalized() * next_corner_r
		var seg_dir: Vector2 = seg_out.normalized()
		var seg_perp: Vector2 = Vector2(-seg_dir.y, seg_dir.x)
		var subdivs: int = 5 if next_in_len > 600.0 else 2
		for s in range(1, subdivs):
			var ts: float = float(s) / float(subdivs)
			var base_p: Vector2 = corner_end.lerp(straight_end, ts)
			var wave_off: float = sin(ts * PI * 2.0 + float(i) * 1.35) * 12.0
			raw_pts.append(base_p + seg_perp * wave_off)

	loop_points = PackedVector2Array(raw_pts)
	cumulative_lengths = PackedFloat32Array()
	total_length = 0.0
	if loop_points.size() < 3:
		return

	cumulative_lengths.append(0.0)
	for i in range(loop_points.size()):
		var a: Vector2 = loop_points[i]
		var b: Vector2 = loop_points[(i + 1) % loop_points.size()]
		total_length += a.distance_to(b)
		cumulative_lengths.append(total_length)


func _process(delta: float) -> void:
	anim_time += delta
	queue_redraw()


func get_river_total_length() -> float:
	return total_length


func _wrap_dist(dist: float) -> float:
	if total_length <= 0.001:
		return 0.0
	var wrapped: float = fmod(dist, total_length)
	if wrapped < 0.0:
		wrapped += total_length
	return wrapped


func sample_local_point_at_distance(dist: float) -> Vector2:
	if loop_points.size() < 2 or total_length <= 0.001:
		return Vector2.ZERO
	var d: float = _wrap_dist(dist)
	var count: int = loop_points.size()
	for i in range(count):
		var d0: float = cumulative_lengths[i]
		var d1: float = cumulative_lengths[i + 1]
		if d <= d1 or i == count - 1:
			var span: float = maxf(0.0001, d1 - d0)
			var t: float = clampf((d - d0) / span, 0.0, 1.0)
			return loop_points[i].lerp(loop_points[(i + 1) % count], t)
	return loop_points[0]


func sample_point_at_distance(dist: float) -> Vector2:
	return global_position + sample_local_point_at_distance(dist)


func sample_tangent_at_distance(dist: float) -> Vector2:
	if loop_points.size() < 2 or total_length <= 0.001:
		return Vector2.RIGHT
	var p0: Vector2 = sample_local_point_at_distance(dist - 8.0)
	var p1: Vector2 = sample_local_point_at_distance(dist + 8.0)
	var tang: Vector2 = p1 - p0
	return tang.normalized() if tang.length_squared() > 0.0001 else Vector2.RIGHT


func project_world_point(world_pos: Vector2) -> Dictionary:
	if loop_points.size() < 2 or total_length <= 0.001:
		return {
			"point": global_position,
			"dist": 0.0,
			"distance_to_river": world_pos.distance_to(global_position)
		}

	var local_p: Vector2 = world_pos - global_position
	var best_pt: Vector2 = loop_points[0]
	var best_arc: float = 0.0
	var best_d2: float = INF
	var count: int = loop_points.size()

	for i in range(count):
		var a: Vector2 = loop_points[i]
		var b: Vector2 = loop_points[(i + 1) % count]
		var ab: Vector2 = b - a
		var len2: float = ab.length_squared()
		var t: float = 0.0
		if len2 > 0.0001:
			t = clampf((local_p - a).dot(ab) / len2, 0.0, 1.0)
		var proj: Vector2 = a + ab * t
		var d2: float = local_p.distance_squared_to(proj)
		if d2 < best_d2:
			best_d2 = d2
			best_pt = proj
			best_arc = lerpf(cumulative_lengths[i], cumulative_lengths[i + 1], t)

	return {
		"point": global_position + best_pt,
		"dist": _wrap_dist(best_arc),
		"distance_to_river": sqrt(best_d2)
	}


func is_point_near_river(world_pos: Vector2, extra_margin: float = 0.0) -> bool:
	var proj: Dictionary = project_world_point(world_pos)
	var half_total: float = (river_width + bank_extra_width) * 0.5 + maxf(0.0, extra_margin)
	return float(proj["distance_to_river"]) <= half_total


func _draw() -> void:
	if loop_points.size() < 3 or total_length <= 1.0:
		return

	var closed: PackedVector2Array = loop_points.duplicate()
	closed.append(loop_points[0])

	# 1. Orilla húmeda de piedra/tierra integrada limpiamente al piso
	draw_polyline(closed, Color(0.07, 0.13, 0.21, 0.88), river_width + bank_extra_width + 6.0, true)
	draw_polyline(closed, Color(0.11, 0.21, 0.32, 0.92), river_width + bank_extra_width * 0.55, true)

	# 2. Cauce principal de agua cristalina azulada
	draw_polyline(closed, Color(0.06, 0.30, 0.56, 0.95), river_width, true)
	draw_polyline(closed, Color(0.12, 0.48, 0.78, 0.88), river_width * 0.72, true)
	draw_polyline(closed, Color(0.22, 0.66, 0.92, 0.62), river_width * 0.40, true)

	# 3. Bordes limpios de espuma suave en ambos márgenes del riachuelo
	var half_edge: float = river_width * 0.44
	var outer_bank: PackedVector2Array = PackedVector2Array()
	var inner_bank: PackedVector2Array = PackedVector2Array()
	var cnt: int = loop_points.size()
	for i in range(cnt):
		var p_prev: Vector2 = loop_points[(i - 1 + cnt) % cnt]
		var p_curr: Vector2 = loop_points[i]
		var p_next: Vector2 = loop_points[(i + 1) % cnt]
		var tang: Vector2 = (p_next - p_prev).normalized()
		if tang.length_squared() < 0.0001:
			tang = Vector2.RIGHT
		var nrm: Vector2 = Vector2(-tang.y, tang.x)
		outer_bank.append(p_curr + nrm * half_edge)
		inner_bank.append(p_curr - nrm * half_edge)
	outer_bank.append(outer_bank[0])
	inner_bank.append(inner_bank[0])
	draw_polyline(outer_bank, Color(0.58, 0.92, 1.0, 0.42), 2.4, true)
	draw_polyline(inner_bank, Color(0.58, 0.92, 1.0, 0.42), 2.4, true)

	# 4. Flujo sutil animado (líneas de corriente y destellos que recorren el cauce)
	var streak_count: int = 34
	var spacing: float = total_length / float(streak_count)
	var base_scroll: float = fmod(anim_time * flow_speed, total_length)
	for i in range(streak_count):
		var lane_sign: float = -1.0 if (i % 2 == 0) else 1.0
		var lane_off: float = lane_sign * (river_width * (0.14 + 0.08 * float(i % 3)))
		var arc_start: float = base_scroll + float(i) * spacing
		var streak_len: float = 34.0 + 18.0 * sin(anim_time * 2.2 + float(i) * 1.1)
		var p0: Vector2 = sample_local_point_at_distance(arc_start)
		var p1: Vector2 = sample_local_point_at_distance(arc_start + streak_len * 0.5)
		var p2: Vector2 = sample_local_point_at_distance(arc_start + streak_len)
		var t0: Vector2 = sample_tangent_at_distance(arc_start)
		var t1: Vector2 = sample_tangent_at_distance(arc_start + streak_len * 0.5)
		var t2: Vector2 = sample_tangent_at_distance(arc_start + streak_len)
		var n0: Vector2 = Vector2(-t0.y, t0.x)
		var n1: Vector2 = Vector2(-t1.y, t1.x)
		var n2: Vector2 = Vector2(-t2.y, t2.x)
		var alpha_s: float = 0.24 + 0.16 * (0.5 + 0.5 * sin(anim_time * 3.4 + float(i) * 0.9))
		var pts_s: PackedVector2Array = PackedVector2Array([
			p0 + n0 * lane_off,
			p1 + n1 * (lane_off + sin(anim_time * 4.0 + float(i)) * 2.5),
			p2 + n2 * lane_off
		])
		draw_polyline(pts_s, Color(0.72, 0.96, 1.0, alpha_s), 2.4, true)

	# 5. Pequeñas ondulaciones/brillos sutiles sobre la superficie
	var ripple_count: int = 18
	var r_spacing: float = total_length / float(ripple_count)
	var r_scroll: float = fmod(anim_time * (flow_speed * 0.62), total_length)
	for j in range(ripple_count):
		var arc_r: float = r_scroll + float(j) * r_spacing
		var rp: Vector2 = sample_local_point_at_distance(arc_r)
		var rt: Vector2 = sample_tangent_at_distance(arc_r)
		var rn: Vector2 = Vector2(-rt.y, rt.x)
		var lat: float = sin(float(j) * 2.3 + anim_time * 1.5) * (river_width * 0.22)
		var rad: float = 3.2 + 2.0 * (0.5 + 0.5 * sin(anim_time * 4.5 + float(j)))
		draw_circle(rp + rn * lat, rad, Color(0.84, 0.98, 1.0, 0.22))

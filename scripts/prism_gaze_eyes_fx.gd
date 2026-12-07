extends CanvasLayer
class_name PrismGazeEyesFX

## Animación cinematográfica ágil de apertura de dos ojos para Mirada del Prisma:
## - Ojo izquierdo: ROJO carmesí
## - Ojo derecho: AZUL eléctrico
## Se abre rápidamente mediante Tween, emite `eyes_opened` al completarse la apertura
## para ejecutar el estallido de la habilidad, y se autolimpia sin dejar nodos huérfanos.

signal eyes_opened
signal fx_finished

const OPEN_DURATION: float = 0.26
const HOLD_DURATION: float = 0.12
const FADE_DURATION: float = 0.36

var canvas_ctrl: Control = null
var open_amount: float = 0.0
var glare_amount: float = 0.0
var fade_alpha: float = 1.0
var active_tween: Tween = null
var burst_emitted: bool = false


func _ready() -> void:
	name = "PrismGazeEyesFX"
	layer = 14

	canvas_ctrl = Control.new()
	canvas_ctrl.name = "PrismEyesCanvas"
	canvas_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas_ctrl.draw.connect(_on_canvas_draw)
	add_child(canvas_ctrl)

	_start_eye_animation()


func _start_eye_animation() -> void:
	if active_tween != null and active_tween.is_valid():
		active_tween.kill()

	open_amount = 0.0
	glare_amount = 0.0
	fade_alpha = 1.0
	burst_emitted = false

	active_tween = create_tween()
	active_tween.tween_method(_set_open_amount, 0.0, 1.0, OPEN_DURATION).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	active_tween.tween_callback(_trigger_eyes_opened)
	active_tween.tween_method(_set_glare_amount, 1.0, 0.25, HOLD_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	active_tween.tween_method(_set_fade_alpha, 1.0, 0.0, FADE_DURATION).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	active_tween.tween_callback(_finish_and_cleanup)


func _set_open_amount(val: float) -> void:
	open_amount = clampf(val, 0.0, 1.0)
	if canvas_ctrl != null and is_instance_valid(canvas_ctrl):
		canvas_ctrl.queue_redraw()


func _set_glare_amount(val: float) -> void:
	glare_amount = clampf(val, 0.0, 1.0)
	if canvas_ctrl != null and is_instance_valid(canvas_ctrl):
		canvas_ctrl.queue_redraw()


func _set_fade_alpha(val: float) -> void:
	fade_alpha = clampf(val, 0.0, 1.0)
	if canvas_ctrl != null and is_instance_valid(canvas_ctrl):
		canvas_ctrl.queue_redraw()


func _trigger_eyes_opened() -> void:
	if burst_emitted:
		return
	burst_emitted = true
	glare_amount = 1.0
	if canvas_ctrl != null and is_instance_valid(canvas_ctrl):
		canvas_ctrl.queue_redraw()
	eyes_opened.emit()


func _finish_and_cleanup() -> void:
	fx_finished.emit()
	queue_free()


func _exit_tree() -> void:
	if active_tween != null and active_tween.is_valid():
		active_tween.kill()
	active_tween = null


func _on_canvas_draw() -> void:
	if canvas_ctrl == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return

	var a: float = fade_alpha
	if a <= 0.005:
		return

	var center: Vector2 = Vector2(vp.x * 0.5, vp.y * 0.44)
	var eye_spacing: float = clampf(vp.x * 0.145, 130.0, 210.0)
	var eye_half_w: float = clampf(vp.x * 0.095, 84.0, 132.0)
	var eye_max_half_h: float = clampf(vp.y * 0.088, 44.0, 72.0)

	# Franja oscura sutil cinematográfica que enfoca la mirada sin tapar el HUD
	var band_h: float = eye_max_half_h * (2.25 + 0.45 * open_amount)
	canvas_ctrl.draw_rect(
		Rect2(Vector2(0.0, center.y - band_h * 0.5), Vector2(vp.x, band_h)),
		Color(0.03, 0.02, 0.07, 0.44 * a)
	)
	# Bordes luminosos rojo (izquierda) y azul (derecha) de la franja
	canvas_ctrl.draw_line(
		Vector2(0.0, center.y - band_h * 0.5),
		Vector2(vp.x * 0.5, center.y - band_h * 0.5),
		Color(1.0, 0.20, 0.34, 0.65 * a),
		2.2
	)
	canvas_ctrl.draw_line(
		Vector2(vp.x * 0.5, center.y - band_h * 0.5),
		Vector2(vp.x, center.y - band_h * 0.5),
		Color(0.18, 0.64, 1.0, 0.65 * a),
		2.2
	)
	canvas_ctrl.draw_line(
		Vector2(0.0, center.y + band_h * 0.5),
		Vector2(vp.x * 0.5, center.y + band_h * 0.5),
		Color(1.0, 0.20, 0.34, 0.65 * a),
		2.2
	)
	canvas_ctrl.draw_line(
		Vector2(vp.x * 0.5, center.y + band_h * 0.5),
		Vector2(vp.x, center.y + band_h * 0.5),
		Color(0.18, 0.64, 1.0, 0.65 * a),
		2.2
	)

	# Ojo IZQUIERDO: ROJO carmesí
	_draw_prism_eye(
		center + Vector2(-eye_spacing, 0.0),
		eye_half_w,
		eye_max_half_h,
		-1.0,
		Color(1.0, 0.16, 0.30, 1.0),
		Color(1.0, 0.54, 0.62, 1.0),
		a
	)
	# Ojo DERECHO: AZUL eléctrico
	_draw_prism_eye(
		center + Vector2(eye_spacing, 0.0),
		eye_half_w,
		eye_max_half_h,
		1.0,
		Color(0.16, 0.62, 1.0, 1.0),
		Color(0.56, 0.88, 1.0, 1.0),
		a
	)


func _draw_prism_eye(
	eye_center: Vector2,
	half_w: float,
	max_half_h: float,
	side_sign: float,
	main_col: Color,
	bright_col: Color,
	alpha: float
) -> void:
	var open_h: float = maxf(2.0, max_half_h * open_amount)
	var outer_tilt: float = -side_sign * 7.0

	# Aura radiante alrededor del ojo
	canvas_ctrl.draw_circle(
		eye_center,
		half_w * (0.55 + 0.38 * open_amount),
		Color(main_col.r, main_col.g, main_col.b, (0.14 + 0.14 * glare_amount) * alpha)
	)

	# Contorno almendrado del ojo (se abre suavemente desde una hendidura cerrada)
	var steps: int = 16
	var top_pts: PackedVector2Array = PackedVector2Array()
	var bot_pts: PackedVector2Array = PackedVector2Array()
	for i in range(steps + 1):
		var u: float = float(i) / float(steps) # 0..1 de izquierda a derecha
		var nx: float = lerpf(-1.0, 1.0, u)
		var arch: float = sin(u * PI)
		var px: float = eye_center.x + nx * half_w
		var tilt_y: float = nx * outer_tilt
		top_pts.append(Vector2(px, eye_center.y + tilt_y - open_h * pow(arch, 0.82)))
		bot_pts.append(Vector2(px, eye_center.y + tilt_y + open_h * pow(arch, 0.90) * 0.82))

	if open_amount > 0.04:
		var eye_poly: PackedVector2Array = PackedVector2Array()
		for pt: Vector2 in top_pts:
			eye_poly.append(pt)
		for j in range(bot_pts.size() - 1, -1, -1):
			eye_poly.append(bot_pts[j])

		# Esclerótica oscura luminosa
		canvas_ctrl.draw_colored_polygon(eye_poly, Color(0.06, 0.05, 0.11, 0.94 * alpha))

		# Iris prismático recortado suavemente por la apertura actual
		var iris_rx: float = minf(half_w * 0.44, max_half_h * 0.86)
		var iris_ry: float = minf(iris_rx, open_h * 0.82)
		var iris_pts: PackedVector2Array = _build_ellipse_points(eye_center, iris_rx, iris_ry, 28)
		canvas_ctrl.draw_colored_polygon(iris_pts, Color(main_col.r, main_col.g, main_col.b, 0.92 * alpha))

		var inner_iris_pts: PackedVector2Array = _build_ellipse_points(eye_center, iris_rx * 0.66, iris_ry * 0.66, 24)
		canvas_ctrl.draw_colored_polygon(inner_iris_pts, Color(bright_col.r, bright_col.g, bright_col.b, 0.72 * alpha))

		# Pupila vertical afilada en diamante prismático
		var pupil_w: float = iris_rx * 0.26
		var pupil_h: float = iris_ry * 0.78
		var pupil_pts: PackedVector2Array = PackedVector2Array([
			eye_center + Vector2(0.0, -pupil_h),
			eye_center + Vector2(pupil_w, 0.0),
			eye_center + Vector2(0.0, pupil_h),
			eye_center + Vector2(-pupil_w, 0.0)
		])
		canvas_ctrl.draw_colored_polygon(pupil_pts, Color(0.04, 0.02, 0.08, 0.96 * alpha))

		# Destello especular prismático dentro del iris
		if open_amount > 0.25:
			canvas_ctrl.draw_circle(
				eye_center + Vector2(-iris_rx * 0.28, -iris_ry * 0.26),
				maxf(2.5, iris_ry * 0.16),
				Color(1.0, 1.0, 1.0, 0.92 * alpha)
			)

	# Párpados superior e inferior luminosos que se separan al abrirse
	var lid_w: float = lerpf(3.2, 4.4, open_amount)
	canvas_ctrl.draw_polyline(top_pts, Color(bright_col.r, bright_col.g, bright_col.b, 0.96 * alpha), lid_w)
	canvas_ctrl.draw_polyline(bot_pts, Color(main_col.r, main_col.g, main_col.b, 0.88 * alpha), lid_w * 0.72)

	# Destello horizontal prismático en el instante en que los ojos se abren del todo
	if glare_amount > 0.02:
		var flare_len: float = half_w * (1.25 + 0.55 * glare_amount)
		canvas_ctrl.draw_line(
			eye_center + Vector2(-flare_len, 0.0),
			eye_center + Vector2(flare_len, 0.0),
			Color(bright_col.r, bright_col.g, bright_col.b, 0.85 * glare_amount * alpha),
			3.0
		)
		canvas_ctrl.draw_line(
			eye_center + Vector2(0.0, -max_half_h * 1.15 * glare_amount),
			eye_center + Vector2(0.0, max_half_h * 1.15 * glare_amount),
			Color(1.0, 1.0, 1.0, 0.72 * glare_amount * alpha),
			2.0
		)


func _build_ellipse_points(c: Vector2, rx: float, ry: float, segs: int) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(segs):
		var ang: float = (TAU / float(segs)) * float(i)
		pts.append(c + Vector2(cos(ang) * rx, sin(ang) * ry))
	return pts

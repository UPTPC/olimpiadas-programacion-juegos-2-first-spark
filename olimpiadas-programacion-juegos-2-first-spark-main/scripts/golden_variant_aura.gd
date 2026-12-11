extends Node2D
class_name GoldenVariantAura

## Aura y distintivo visual para variantes raras de mobs:
## - 1% Variante x3 (daño x3, velocidad de ataque x3, vida x3)
## - 0.01% Variante Dorada (aspecto/brillo dorado claro, acumulable con x3)

var is_triple: bool = false
var is_golden: bool = false
var anim_t: float = 0.0


func _ready() -> void:
	name = "RareVariantAura"
	z_index = 45
	_apply_parent_tint()


func configure_variant(triple_active: bool, golden_active: bool) -> void:
	is_triple = triple_active
	is_golden = golden_active
	_apply_parent_tint()
	queue_redraw()


func _apply_parent_tint() -> void:
	var p: Node = get_parent()
	if p == null or not is_instance_valid(p):
		return
	if is_golden:
		if p is CanvasItem:
			(p as CanvasItem).self_modulate = Color(1.38, 1.18, 0.42, 1.0)
		var bv: Node = p.get_node_or_null("BodyVisual")
		if bv != null and bv is CanvasItem:
			(bv as CanvasItem).self_modulate = Color(1.42, 1.24, 0.46, 1.0)


func _physics_process(delta: float) -> void:
	anim_t += delta
	var p: Node = get_parent()
	if p == null or not is_instance_valid(p):
		queue_free()
		return
	if is_golden and p is CanvasItem:
		var shimmer: float = 0.5 + 0.5 * sin(anim_t * 5.2)
		(p as CanvasItem).self_modulate = Color(1.28 + 0.20 * shimmer, 1.12 + 0.16 * shimmer, 0.42 + 0.14 * shimmer, 1.0)
	queue_redraw()


func _draw() -> void:
	if is_golden:
		var pulse: float = 0.85 + 0.15 * sin(anim_t * 4.5)
		draw_circle(Vector2(0.0, -16.0), 34.0 * pulse, Color(1.0, 0.86, 0.22, 0.16))
		draw_arc(Vector2(0.0, -16.0), 28.0 * pulse, 0.0, TAU, 28, Color(1.0, 0.90, 0.34, 0.78), 2.0)
		for i in range(5):
			var a: float = anim_t * 2.4 + (TAU / 5.0) * float(i)
			var sp: Vector2 = Vector2(cos(a) * 24.0, -16.0 + sin(a) * 16.0)
			draw_circle(sp, 2.4, Color(1.0, 0.96, 0.58, 0.92))
	elif is_triple:
		var pulse_r: float = 0.88 + 0.12 * sin(anim_t * 5.5)
		draw_arc(Vector2(0.0, -16.0), 24.0 * pulse_r, 0.0, TAU, 24, Color(1.0, 0.34, 0.24, 0.72), 1.8)

	var font: Font = ThemeDB.fallback_font
	if font:
		var badge: String = ""
		var col: Color = Color(1.0, 0.90, 0.36, 0.98)
		if is_golden and is_triple:
			badge = "★ DORADO ×3 ★"
			col = Color(1.0, 0.92, 0.30, 1.0)
		elif is_golden:
			badge = "★ DORADO ★"
			col = Color(1.0, 0.88, 0.34, 1.0)
		elif is_triple:
			badge = "[×3 ÉLITE]"
			col = Color(1.0, 0.42, 0.32, 1.0)
		if not badge.is_empty():
			draw_string(font, Vector2(-72.0, -68.0), badge, HORIZONTAL_ALIGNMENT_CENTER, 144.0, 10, col)

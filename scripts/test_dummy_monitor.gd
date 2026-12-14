extends Node2D
class_name TestDummyMonitor

## Helper visual para enemigos invocados SIN IA en el Mapa de Pruebas:
## - Mantiene al mob estático y pasivo pero actualiza hit_flash_timer y redraw al recibir daño.
## - Dibuja la etiqueta [SIN IA] y la vida numérica exacta para medir daño y rangos.

var display_name: String = ""
var rank_label: String = "Normal"


func _ready() -> void:
	name = "TestDummyMonitor"
	z_index = 40


func configure_monitor(mob_label: String, rank_str: String) -> void:
	display_name = mob_label
	rank_label = rank_str


func _physics_process(delta: float) -> void:
	var p: Node = get_parent()
	if p == null or not is_instance_valid(p):
		queue_free()
		return
	if p is CharacterBody2D:
		(p as CharacterBody2D).velocity = Vector2.ZERO
	var hf = p.get("hit_flash_timer")
	if hf != null and float(hf) > 0.0:
		p.set("hit_flash_timer", maxf(0.0, float(hf) - delta))
	if p is CanvasItem:
		(p as CanvasItem).queue_redraw()
	queue_redraw()


func _draw() -> void:
	var p: Node = get_parent()
	if p == null or not is_instance_valid(p):
		return
	var cur_hp: float = float(p.get("current_health")) if p.get("current_health") != null else 0.0
	var max_hp: float = float(p.get("max_health")) if p.get("max_health") != null else 1.0
	var ratio: float = clampf(cur_hp / maxf(1.0, max_hp), 0.0, 1.0)

	var bar_w: float = 54.0
	var bar_y: float = -66.0
	draw_rect(Rect2(Vector2(-bar_w * 0.5, bar_y), Vector2(bar_w, 5.0)), Color(0.08, 0.08, 0.12, 0.90))
	draw_rect(Rect2(Vector2(-bar_w * 0.5, bar_y), Vector2(bar_w * ratio, 5.0)), Color(0.98, 0.78, 0.24, 0.96))

	var font: Font = ThemeDB.fallback_font
	if font:
		var txt: String = "[SIN IA] %d/%d HP" % [int(ceil(cur_hp)), int(round(max_hp))]
		draw_string(font, Vector2(-74.0, bar_y - 4.0), txt, HORIZONTAL_ALIGNMENT_CENTER, 148.0, 9, Color(1.0, 0.88, 0.42, 0.98))

extends Node2D
class_name OilSlowEffect_MobsP2

## Efecto de ralentización por Petróleo Denso aplicable a TODOS los mobs (duración 4.0s tras salir del charco)

const DEFAULT_DURATION: float = 4.0
const DEFAULT_SPEED_MULT: float = 0.52

var remaining_time: float = DEFAULT_DURATION
var speed_mult: float = DEFAULT_SPEED_MULT
var inside_oil_count: int = 0
var anim_t: float = 0.0
var prev_parent_pos: Vector2 = Vector2.ZERO
var has_prev_pos: bool = false


func _ready() -> void:
	name = "OilSlowEffect_MobsP2"
	z_index = 1
	process_physics_priority = 10
	var p: Node = get_parent()
	if p is Node2D:
		prev_parent_pos = (p as Node2D).global_position
		has_prev_pos = true


func refresh_oil_slow(duration: float = DEFAULT_DURATION, mult: float = DEFAULT_SPEED_MULT, is_inside: bool = true) -> void:
	speed_mult = clampf(mult, 0.25, 0.90)
	remaining_time = maxf(remaining_time, duration)
	if is_inside:
		inside_oil_count = maxi(1, inside_oil_count)


func set_inside_oil(is_inside: bool, duration: float = DEFAULT_DURATION) -> void:
	if is_inside:
		inside_oil_count += 1
		remaining_time = maxf(remaining_time, duration)
	else:
		inside_oil_count = maxi(0, inside_oil_count - 1)
		if inside_oil_count == 0:
			remaining_time = duration


func _physics_process(delta: float) -> void:
	anim_t += delta
	var p: Node = get_parent()
	if p == null or not is_instance_valid(p):
		queue_free()
		return

	if inside_oil_count > 0:
		remaining_time = DEFAULT_DURATION
	else:
		remaining_time -= delta

	if p is CharacterBody2D:
		var cb: CharacterBody2D = p as CharacterBody2D
		if has_prev_pos:
			var disp: Vector2 = cb.global_position - prev_parent_pos
			var disp_len: float = disp.length()
			if disp_len > 0.05 and disp_len < 80.0:
				cb.move_and_collide(-disp * (1.0 - speed_mult))
		cb.velocity *= speed_mult
		prev_parent_pos = cb.global_position
		has_prev_pos = true

	queue_redraw()
	if inside_oil_count <= 0 and remaining_time <= 0.0:
		queue_free()


func _draw() -> void:
	var alpha: float = clampf(remaining_time / 1.0, 0.25, 0.85)
	draw_arc(Vector2(0.0, 2.0), 18.0 + sin(anim_t * 5.0) * 2.0, 0.0, TAU, 16, Color(0.06, 0.04, 0.10, alpha), 2.5)
	draw_circle(Vector2(-10.0, 4.0), 3.0, Color(0.05, 0.04, 0.08, alpha))
	draw_circle(Vector2(11.0, 2.0), 2.6, Color(0.14, 0.10, 0.22, alpha))

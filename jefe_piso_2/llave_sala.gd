extends Area2D
class_name LlaveSala_JefeP2

## Llave de Cámara Sellada / Drop de Guardián
## - Espera pickup_delay (0.5 s) tras aparecer antes de magnetizarse o recogerse para que se aprecie su sprite.

@export var magnet_radius: float = 110.0
@export var magnet_speed: float = 260.0
@export var pickup_delay: float = 0.5

var anim_time: float = 0.0
var delay_timer: float = 0.5

@onready var key_visual: Node2D = $KeyVisual


func _ready() -> void:
	add_to_group("pickups")
	delay_timer = maxf(0.0, pickup_delay)
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	anim_time += delta * 3.8
	if delay_timer > 0.0:
		delay_timer = maxf(0.0, delay_timer - delta)

	if key_visual:
		key_visual.position.y = -18.0 + sin(anim_time) * 5.0

	if delay_timer <= 0.0:
		var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
		if player and player.get("is_dead") != true:
			var dist: float = global_position.distance_to(player.global_position)
			if dist <= magnet_radius:
				var dir: Vector2 = (player.global_position - global_position).normalized()
				global_position += dir * magnet_speed * delta
			if dist <= 26.0:
				_collect(player)

	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if delay_timer > 0.0:
		return
	if body.is_in_group("player"):
		_collect(body)


func _collect(player: Node2D) -> void:
	if not is_instance_valid(player) or player.get("is_dead") == true:
		return
	if player.has_method("collect_room_key"):
		player.call("collect_room_key")
	queue_free()


func _draw() -> void:
	var pulse: float = 0.5 + 0.5 * sin(anim_time * 1.5)
	var y_off: float = -18.0 + sin(anim_time) * 5.0
	draw_circle(Vector2(0.0, y_off), 16.0 + pulse * 4.0, Color(0.98, 0.78, 0.22, 0.22))
	draw_arc(Vector2(0.0, y_off), 14.0 + pulse * 3.0, 0.0, TAU, 24, Color(1.0, 0.85, 0.3, 0.85), 2.0)

	var font: Font = ThemeDB.fallback_font
	if font:
		draw_string(
			font,
			Vector2(-60.0, y_off - 22.0),
			"LLAVE DEL SELLO",
			HORIZONTAL_ALIGNMENT_CENTER,
			120.0,
			11,
			Color(1.0, 0.92, 0.45, 0.95)
		)

extends Area2D
class_name OrbeCuracion_MobsP3

## Orbe de Curación Estricta (Fase 5)
## Regla Anti-Abuso: Cura estrictamente el 50% del daño que ese enemigo específico infligió a Rym:
##   max_heal = enemy.damage_inflicted_to_player * 0.5
## Nunca puede curar más del 50% del daño que ese enemigo quitó.

@export var magnet_radius: float = 135.0
@export var magnet_speed: float = 340.0

var exact_heal_amount: float = 0.0
var float_time: float = 0.0
var spawn_offset_vel: Vector2 = Vector2.ZERO

@onready var orb_visual: Node2D = $OrbVisual


func _ready() -> void:
	add_to_group("pickups")
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	var angle: float = randf() * TAU
	spawn_offset_vel = Vector2.from_angle(angle) * randf_range(35.0, 75.0)


func setup_from_enemy_damage(damage_inflicted_to_player: float) -> void:
	# Fase 8: 50% del daño infligido por el enemigo con recorte del 30% en curación de orbes (x0.70)
	var max_heal: float = maxf(0.0, (damage_inflicted_to_player * 0.5) * 0.70)
	exact_heal_amount = max_heal


func _physics_process(delta: float) -> void:
	if exact_heal_amount <= 0.001:
		queue_free()
		return

	float_time += delta * 4.5
	if orb_visual:
		orb_visual.position.y = -12.0 + sin(float_time) * 4.0

	if spawn_offset_vel.length_squared() > 1.0:
		global_position += spawn_offset_vel * delta
		spawn_offset_vel = spawn_offset_vel.move_toward(Vector2.ZERO, 260.0 * delta)

	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if player and player.get("is_dead") != true:
		var dist: float = global_position.distance_to(player.global_position)
		if dist <= magnet_radius:
			var dir: Vector2 = (player.global_position - global_position).normalized()
			var pull_factor: float = clampf(1.0 - (dist / magnet_radius), 0.25, 1.0)
			global_position += dir * magnet_speed * pull_factor * delta
		if dist <= 22.0:
			_apply_pickup(player)

	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_apply_pickup(body)


func _apply_pickup(player: Node2D) -> void:
	if not is_instance_valid(player) or player.get("is_dead") == true:
		return

	if exact_heal_amount > 0.0 and player.has_method("heal_from_orb"):
		player.call("heal_from_orb", exact_heal_amount)

	queue_free()


func _draw() -> void:
	var pulse: float = 0.5 + 0.5 * sin(float_time * 1.4)
	var y_off: float = -12.0 + sin(float_time) * 4.0
	draw_circle(Vector2(0.0, y_off), 11.0 + pulse * 3.0, Color(0.2, 1.0, 0.65, 0.22))
	draw_arc(Vector2(0.0, y_off), 9.0 + pulse * 2.0, 0.0, TAU, 20, Color(0.35, 1.0, 0.78, 0.75), 1.8)

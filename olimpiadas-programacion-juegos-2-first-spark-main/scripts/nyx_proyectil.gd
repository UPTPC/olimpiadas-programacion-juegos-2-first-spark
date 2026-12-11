extends Area2D
class_name NyxProyectilBase

## Proyectil geométrico de cristal/roca disparado por Nyx (Versión Base Geométrica — Piso 1)
## - Vuela en línea recta a alta velocidad, daña a Rym y puede ser cortado por K-Setsúna.

signal projectile_impacted(inflicted_damage: float)

var travel_dir: Vector2 = Vector2.RIGHT
var speed: float = 460.0
var damage: float = 5.0
var lifetime: float = 2.6
var elevation_level: int = 0
var is_destroyed: bool = false


func setup_projectile(origin: Vector2, dir: Vector2, proj_damage: float = 5.0, proj_speed: float = 460.0, elev: int = 0) -> void:
	global_position = origin
	travel_dir = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	damage = proj_damage
	speed = proj_speed
	elevation_level = elev
	rotation = travel_dir.angle()


func _ready() -> void:
	add_to_group("enemy_projectiles")
	add_to_group("cuttable_projectiles")
	var layer_bit: int = 1 if elevation_level == 0 else 2
	collision_layer = layer_bit
	collision_mask = layer_bit
	z_index = 4 if elevation_level == 0 else 24
	monitoring = true
	monitorable = true

	_build_geometric_visual()
	body_entered.connect(_on_body_entered)


func _build_geometric_visual() -> void:
	var col: CollisionShape2D = CollisionShape2D.new()
	var shape: CircleShape2D = CircleShape2D.new()
	shape.radius = 8.0
	col.shape = shape
	add_child(col)

	var outer_shard: Polygon2D = Polygon2D.new()
	outer_shard.color = Color(0.24, 0.10, 0.42, 0.96)
	outer_shard.polygon = PackedVector2Array([
		Vector2(15.0, 0.0),
		Vector2(-3.0, -7.0),
		Vector2(-13.0, 0.0),
		Vector2(-3.0, 7.0)
	])
	add_child(outer_shard)

	var cyan_core: Polygon2D = Polygon2D.new()
	cyan_core.color = Color(0.22, 0.94, 1.0, 1.0)
	cyan_core.polygon = PackedVector2Array([
		Vector2(10.0, 0.0),
		Vector2(-1.0, -3.5),
		Vector2(-7.0, 0.0),
		Vector2(-1.0, 3.5)
	])
	add_child(cyan_core)


func _physics_process(delta: float) -> void:
	if is_destroyed:
		return
	global_position += travel_dir * speed * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if is_destroyed or body == null:
		return
	if body.is_in_group("enemies"):
		return
	if body.is_in_group("player"):
		var inflicted: float = 0.0
		if body.has_method("take_damage"):
			inflicted = float(body.call("take_damage", damage, global_position))
		projectile_impacted.emit(inflicted)
		is_destroyed = true
		queue_free()
		return
	if body is StaticBody2D:
		is_destroyed = true
		queue_free()


func cut_by_player_attack() -> void:
	if is_destroyed:
		return
	is_destroyed = true
	queue_free()

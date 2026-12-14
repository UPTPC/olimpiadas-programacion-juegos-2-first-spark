extends Area2D
class_name WaterJetProjectile_MobsP2

## Proyectil de Agua a Presión del Mob de los Charcos (Piso 2 — Estado Líquido)
## - Inflige 5.0 de daño al impactar a Rym en su misma elevación.
## - Pensado para esquivarse con desplazamiento lateral o Dash; se destruye al chocar con muros/obstáculos.

@export var speed: float = 430.0
@export var damage: float = 5.0
@export var max_lifetime: float = 2.6
@export var elevation_level: int = 0

var direction: Vector2 = Vector2.RIGHT
var life_timer: float = 2.6
var source_mob: Node2D = null
var anim_t: float = 0.0
var col_shape: CollisionShape2D = null


func _ready() -> void:
	add_to_group("water_jet_projectiles")
	life_timer = max_lifetime
	monitoring = true
	monitorable = false
	collision_layer = 0
	collision_mask = 1 if elevation_level == 0 else 2
	z_index = 24 if elevation_level == 1 else 4

	col_shape = CollisionShape2D.new()
	var c: CircleShape2D = CircleShape2D.new()
	c.radius = 9.0
	col_shape.shape = c
	add_child(col_shape)

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	queue_redraw()


func setup_projectile(dir: Vector2, dmg: float, proj_speed: float, elev: int, shooter: Node2D = null) -> void:
	direction = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	damage = dmg
	speed = proj_speed
	elevation_level = clampi(elev, 0, 1)
	source_mob = shooter
	rotation = direction.angle()
	collision_layer = 0
	collision_mask = 1 if elevation_level == 0 else 2
	z_index = 24 if elevation_level == 1 else 4


func _physics_process(delta: float) -> void:
	anim_t += delta
	life_timer -= delta
	position += direction * speed * delta
	queue_redraw()
	if life_timer <= 0.0:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if body == source_mob:
		return
	if body is Player:
		var p: Player = body as Player
		if p.current_elevation == elevation_level and not p.is_dead:
			var inflicted: float = float(p.call("take_damage", damage, global_position))
			if inflicted > 0.0 and source_mob != null and is_instance_valid(source_mob):
				var prev: float = float(source_mob.get("damage_inflicted_to_player"))
				source_mob.set("damage_inflicted_to_player", prev + inflicted)
			queue_free()
		return
	if body is StaticBody2D:
		queue_free()


func _draw() -> void:
	var pulse: float = 0.85 + 0.15 * sin(anim_t * 28.0)
	# Estela de espuma presurizada
	var tail_pts: PackedVector2Array = PackedVector2Array([
		Vector2(-32.0 * pulse, 0.0),
		Vector2(-6.0, -7.5),
		Vector2(14.0, 0.0),
		Vector2(-6.0, 7.5)
	])
	draw_colored_polygon(tail_pts, Color(0.18, 0.72, 0.98, 0.78))

	# Núcleo blanco-cian de alta presión
	var core_pts: PackedVector2Array = PackedVector2Array([
		Vector2(-18.0, 0.0),
		Vector2(-2.0, -3.6),
		Vector2(15.0, 0.0),
		Vector2(-2.0, 3.6)
	])
	draw_colored_polygon(core_pts, Color(0.86, 0.98, 1.0, 0.96))
	draw_circle(Vector2(-22.0, -4.5), 2.2, Color(0.68, 0.94, 1.0, 0.7))
	draw_circle(Vector2(-26.0, 4.0), 1.8, Color(0.68, 0.94, 1.0, 0.6))

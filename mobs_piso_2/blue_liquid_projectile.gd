extends Area2D
class_name BlueLiquidProjectile_MobsP2

## Proyectil de Ráfaga del Mob de Líquido Azul (Piso 2 — Estado Líquido)
## - Cortable / disipable por los ataques de Rym (K-Setsúna y Destello Negro).
## - Inflige daño al impactar a Rym en su misma elevación y se destruye al chocar con muros/obstáculos.

signal dissipated_by_player(proj: BlueLiquidProjectile_MobsP2)

@export var speed: float = 330.0
@export var damage: float = 3.0
@export var max_lifetime: float = 2.2
@export var elevation_level: int = 0

var direction: Vector2 = Vector2.RIGHT
var life_timer: float = 2.2
var source_mob: Node2D = null
var anim_t: float = 0.0
var is_dissipated: bool = false
var col_shape: CollisionShape2D = null


func _ready() -> void:
	add_to_group("cuttable_projectiles")
	life_timer = max_lifetime
	monitoring = true
	monitorable = true
	var elev_bit: int = 1 if elevation_level == 0 else 2
	collision_layer = elev_bit | 4
	collision_mask = elev_bit
	z_index = 24 if elevation_level == 1 else 4

	col_shape = CollisionShape2D.new()
	var c: CircleShape2D = CircleShape2D.new()
	c.radius = 10.0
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
	var elev_bit: int = 1 if elevation_level == 0 else 2
	collision_layer = elev_bit | 4
	collision_mask = elev_bit
	z_index = 24 if elevation_level == 1 else 4


func cut_by_player_attack() -> void:
	if is_dissipated:
		return
	is_dissipated = true
	dissipated_by_player.emit(self)
	queue_free()


func _physics_process(delta: float) -> void:
	if is_dissipated:
		return
	anim_t += delta
	life_timer -= delta
	position += direction * speed * delta
	queue_redraw()
	if life_timer <= 0.0:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if is_dissipated or body == source_mob:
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
	var pulse: float = 0.88 + 0.12 * sin(anim_t * 24.0)
	var outer: PackedVector2Array = PackedVector2Array([
		Vector2(-18.0 * pulse, 0.0),
		Vector2(-4.0, -7.5),
		Vector2(11.0, 0.0),
		Vector2(-4.0, 7.5)
	])
	draw_colored_polygon(outer, Color(0.14, 0.56, 0.98, 0.86))
	draw_circle(Vector2(2.0, 0.0), 5.0 * pulse, Color(0.72, 0.95, 1.0, 0.96))
	draw_arc(Vector2(0.0, 0.0), 8.5, 0.0, TAU, 14, Color(0.55, 0.88, 1.0, 0.65), 1.4)

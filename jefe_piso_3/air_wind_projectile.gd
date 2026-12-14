extends Area2D
class_name AirWindProjectile_JefeP3

## Proyectil de Flecha de la Jefa del Piso 3 (Aire / Viento)
## - Dos tipos intercalables:
##   * WHITE_NORMAL (0): Flecha blanca normal de viento.
##   * TOXIC (1): Flecha tóxica (aplica veneno temporal a Rym al impactar).
## - Seguimiento parcial/suave: corrige levemente su trayectoria hacia Rym durante los primeros segundos
##   sin ser un teledirigido absoluto (esquivable lateralmente o con Dash).
## - Cortable por K-Setsúna y Destello Negro ("cuttable_projectiles") y atraíble por el Torbellino ("air_wind_projectiles").

enum ArrowKind {
	WHITE_NORMAL = 0,
	TOXIC = 1
}

signal dissipated_by_player(proj: Area2D)

@export var arrow_kind: ArrowKind = ArrowKind.WHITE_NORMAL
@export var speed: float = 410.0
@export var damage: float = 6.0
@export var toxic_poison_duration: float = 2.0
@export var max_lifetime: float = 3.4
@export var partial_homing_turn_rate: float = 1.45 # rad/s: giro suave para medio perseguir sin lock-on absoluto
@export var partial_homing_duration: float = 1.35
@export var elevation_level: int = 0

var direction: Vector2 = Vector2.RIGHT
var life_timer: float = 3.4
var homing_timer: float = 1.35
var source_boss: Node2D = null
var anim_t: float = 0.0
var is_dissipated: bool = false
var col_shape: CollisionShape2D = null
var whirlwind_capture_time: float = 0.0
var pulled_this_frame: bool = false


func _ready() -> void:
	add_to_group("cuttable_projectiles")
	add_to_group("air_wind_projectiles")
	life_timer = max_lifetime
	homing_timer = partial_homing_duration
	monitoring = true
	monitorable = true
	_configure_layers()
	_setup_collision()
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	queue_redraw()


func setup_projectile(
	dir: Vector2,
	dmg: float,
	proj_speed: float,
	elev: int = 0,
	shooter: Node2D = null,
	kind: int = 0,
	homing_turn: float = 1.45,
	homing_dur: float = 1.35
) -> void:
	direction = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	damage = maxf(1.0, dmg)
	speed = maxf(160.0, proj_speed)
	elevation_level = clampi(elev, 0, 1)
	source_boss = shooter
	arrow_kind = clampi(kind, 0, 1) as ArrowKind
	partial_homing_turn_rate = maxf(0.0, homing_turn)
	partial_homing_duration = maxf(0.0, homing_dur)
	homing_timer = partial_homing_duration
	rotation = direction.angle()
	_configure_layers()
	queue_redraw()


func _configure_layers() -> void:
	var elev_bit: int = 1 if elevation_level == 0 else 2
	collision_layer = elev_bit | 4
	collision_mask = elev_bit
	z_index = 24 if elevation_level == 1 else 6


func _setup_collision() -> void:
	if col_shape != null and is_instance_valid(col_shape):
		return
	col_shape = CollisionShape2D.new()
	var c: CircleShape2D = CircleShape2D.new()
	c.radius = 11.0
	col_shape.shape = c
	add_child(col_shape)


func cut_by_player_attack() -> void:
	if is_dissipated:
		return
	is_dissipated = true
	dissipated_by_player.emit(self)
	queue_free()


func apply_whirlwind_pull(vortex_center: Vector2, pull_strength: float, delta: float) -> void:
	if is_dissipated:
		return
	pulled_this_frame = true
	var to_center: Vector2 = vortex_center - global_position
	var dist: float = to_center.length()
	if dist <= 20.0:
		whirlwind_capture_time += delta
		var spin_angle: float = direction.angle() + 9.5 * delta
		direction = Vector2.from_angle(spin_angle)
		rotation = spin_angle
		global_position = global_position.lerp(vortex_center, clampf(delta * 8.0, 0.0, 1.0))
		if whirlwind_capture_time >= 0.42:
			is_dissipated = true
			queue_free()
		return

	var inward: Vector2 = to_center / dist
	var swirl: Vector2 = Vector2(-inward.y, inward.x)
	var target_dir: Vector2 = (inward * 0.82 + swirl * 0.42).normalized()
	direction = direction.lerp(target_dir, clampf(delta * 6.5, 0.0, 1.0)).normalized()
	rotation = direction.angle()
	global_position += inward * (pull_strength * 0.52) * delta


func _apply_partial_homing(delta: float) -> void:
	if pulled_this_frame or homing_timer <= 0.0 or partial_homing_turn_rate <= 0.001:
		return
	homing_timer = maxf(0.0, homing_timer - delta)
	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if player == null or not is_instance_valid(player) or player.get("is_dead") == true:
		return
	if int(player.get("current_elevation")) != elevation_level:
		return
	var target_pt: Vector2 = player.global_position + Vector2(0.0, -18.0)
	var to_target: Vector2 = target_pt - global_position
	var dist: float = to_target.length()
	if dist < 24.0:
		return
	var desired_dir: Vector2 = to_target / dist
	# Solo corrige suavemente si Rym sigue delante (nunca da giros cerrados de 180° tras esquivar)
	if direction.dot(desired_dir) < 0.15:
		return
	var cur_ang: float = direction.angle()
	var tgt_ang: float = desired_dir.angle()
	var new_ang: float = rotate_toward(cur_ang, tgt_ang, partial_homing_turn_rate * delta)
	direction = Vector2.from_angle(new_ang).normalized()


func _physics_process(delta: float) -> void:
	if is_dissipated:
		return
	anim_t += delta
	life_timer -= delta
	_apply_partial_homing(delta)
	pulled_this_frame = false
	global_position += direction * speed * delta
	rotation = direction.angle()
	queue_redraw()
	if life_timer <= 0.0:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if is_dissipated or body == source_boss:
		return
	if body is Player:
		var p: Player = body as Player
		if p.current_elevation == elevation_level and not p.is_dead:
			var inflicted: float = float(p.call("take_damage", damage, global_position))
			if inflicted > 0.0 and source_boss != null and is_instance_valid(source_boss):
				var prev: float = float(source_boss.get("damage_inflicted_to_player"))
				source_boss.set("damage_inflicted_to_player", prev + inflicted)
			if arrow_kind == ArrowKind.TOXIC and not p.is_dead and p.has_method("apply_toxic_arrow_poison"):
				p.call("apply_toxic_arrow_poison", toxic_poison_duration)
			is_dissipated = true
			queue_free()
		return
	if body is StaticBody2D:
		is_dissipated = true
		queue_free()


func _draw() -> void:
	var pulse: float = 0.90 + 0.10 * sin(anim_t * 22.0)
	if arrow_kind == ArrowKind.TOXIC:
		# Flecha tóxica: estela verde ácida, asta oscura y punta dentada venenosa
		draw_line(Vector2(-32.0 * pulse, 0.0), Vector2(-6.0, 0.0), Color(0.32, 0.96, 0.34, 0.45), 5.0)
		draw_line(Vector2(-22.0, 0.0), Vector2(10.0, 0.0), Color(0.18, 0.54, 0.22, 0.96), 2.8)
		# Emplumado tóxico
		var fletch_t: PackedVector2Array = PackedVector2Array([
			Vector2(-24.0, -7.0),
			Vector2(-15.0, 0.0),
			Vector2(-24.0, 7.0),
			Vector2(-19.0, 0.0)
		])
		draw_colored_polygon(fletch_t, Color(0.44, 1.0, 0.36, 0.92))
		# Punta de flecha tóxica
		var head_t: PackedVector2Array = PackedVector2Array([
			Vector2(18.0, 0.0),
			Vector2(5.0, -7.5 * pulse),
			Vector2(8.0, 0.0),
			Vector2(5.0, 7.5 * pulse)
		])
		draw_colored_polygon(head_t, Color(0.46, 1.0, 0.38, 0.98))
		draw_circle(Vector2(-2.0, 5.5 * sin(anim_t * 16.0)), 2.2, Color(0.55, 1.0, 0.45, 0.85))
	else:
		# Flecha blanca normal de viento: estética limpia, afilada y aerodinámica
		draw_line(Vector2(-30.0 * pulse, 0.0), Vector2(-6.0, 0.0), Color(0.86, 0.96, 1.0, 0.42), 4.4)
		draw_line(Vector2(-22.0, 0.0), Vector2(10.0, 0.0), Color(0.95, 0.98, 1.0, 0.98), 2.6)
		# Emplumado blanco aerodinámico
		var fletch_w: PackedVector2Array = PackedVector2Array([
			Vector2(-24.0, -6.5),
			Vector2(-14.0, 0.0),
			Vector2(-24.0, 6.5),
			Vector2(-19.0, 0.0)
		])
		draw_colored_polygon(fletch_w, Color(0.82, 0.95, 1.0, 0.92))
		# Punta de flecha blanca luminosa
		var head_w: PackedVector2Array = PackedVector2Array([
			Vector2(18.0, 0.0),
			Vector2(5.0, -6.8 * pulse),
			Vector2(8.0, 0.0),
			Vector2(5.0, 6.8 * pulse)
		])
		draw_colored_polygon(head_w, Color(1.0, 1.0, 1.0, 0.98))
		draw_arc(Vector2(10.0, 0.0), 6.5, -0.7, 0.7, 8, Color(0.76, 0.96, 1.0, 0.65), 1.6)

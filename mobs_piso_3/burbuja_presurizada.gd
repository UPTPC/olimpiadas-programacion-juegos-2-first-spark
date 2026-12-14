extends CharacterBody2D
class_name BurbujaPresurizada_MobsP3

## Burbuja Presurizada (Piso 3 / Sala 3+)
## - Vida / resistencia variable: entre 4 y 7 golpes (variante aleatoria al aparecer).
## - Recepción de daño estricta de 1 en 1 por golpe válido (ningún golpe le quita más de 1).
## - Rebote rápido entre paredes/límites con tendencia a acercarse a Rym.
## - Explosión grande aleatoria entre el golpe 4 y el golpe 7 al quedarse sin resistencia / poca vida.

signal mob_defeated(mob: CharacterBody2D)
signal bubble_exploded(origin: Vector2, radius: float, hits_taken: int)

const ORBE_SCENE: PackedScene = preload("res://mobs_piso_3/orbe_curacion.tscn")
const MIN_HITS_VARIANT: int = 4
const MAX_HITS_VARIANT: int = 7

@export var entity_rank: String = "Normal"
@export var elevation_level: int = 0
@export var max_hits_variant: int = 5 # Rango oficial: 4..7 (aleatorio al aparecer)
@export var bounce_speed: float = 325.0
@export var contact_damage: float = 4.0
@export var explosion_damage: float = 10.0
@export var explosion_radius: float = 158.0
@export var player_seek_bias: float = 0.36 # Tendencia a rebotar acercándose hacia Rym

var max_health: float = 5.0
var current_health: float = 5.0
var hits_taken: int = 0
var damage_inflicted_to_player: float = 0.0
var move_dir: Vector2 = Vector2.RIGHT
var facing_direction: Vector2 = Vector2.RIGHT
var facing_dir: Vector2 = Vector2.RIGHT
var anim_time: float = 0.0
var hit_flash_timer: float = 0.0
var contact_cd_timer: float = 0.0
var last_hit_frame: int = -1
var is_exploding: bool = false
var explosion_vfx_timer: float = 0.0
var is_configured: bool = false

@onready var body_visual: Node2D = $BodyVisual


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("burbuja_presurizada")
	add_to_group("rank_normal")
	if not is_configured:
		max_hits_variant = randi_range(MIN_HITS_VARIANT, MAX_HITS_VARIANT)
	max_health = float(clampi(max_hits_variant, MIN_HITS_VARIANT, MAX_HITS_VARIANT))
	current_health = max_health
	hits_taken = 0
	var init_ang: float = randf() * TAU
	move_dir = Vector2.from_angle(init_ang)
	facing_direction = move_dir
	facing_dir = move_dir
	queue_redraw()


func configure_bubble(elev: int = 0, forced_hits: int = -1) -> void:
	is_configured = true
	elevation_level = clampi(elev, 0, 1)
	if forced_hits >= MIN_HITS_VARIANT and forced_hits <= MAX_HITS_VARIANT:
		max_hits_variant = forced_hits
	else:
		max_hits_variant = randi_range(MIN_HITS_VARIANT, MAX_HITS_VARIANT)
	max_health = float(max_hits_variant)
	current_health = max_health
	hits_taken = 0
	queue_redraw()


func _physics_process(delta: float) -> void:
	anim_time += delta
	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
	if contact_cd_timer > 0.0:
		contact_cd_timer = maxf(0.0, contact_cd_timer - delta)

	if is_exploding:
		explosion_vfx_timer -= delta
		queue_redraw()
		if explosion_vfx_timer <= 0.0:
			mob_defeated.emit(self)
			queue_free()
		return

	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	var valid_p: bool = (
		player != null
		and is_instance_valid(player)
		and player.get("is_dead") != true
		and int(player.get("current_elevation")) == elevation_level
	)

	# Tendencia suave y constante a curvar hacia Rym mientras rebota rápido
	if valid_p:
		var to_p: Vector2 = (player.global_position - global_position).normalized()
		if to_p.length_squared() > 0.001:
			move_dir = move_dir.lerp(to_p, clampf(delta * 0.85 * player_seek_bias, 0.0, 1.0)).normalized()

	var pressure_ratio: float = clampf(float(hits_taken) / maxf(1.0, max_health), 0.0, 1.0)
	var cur_speed: float = bounce_speed * (1.0 + 0.24 * pressure_ratio)
	velocity = move_dir * cur_speed

	var col: KinematicCollision2D = move_and_collide(velocity * delta)
	if col != null:
		var normal: Vector2 = col.get_normal()
		if normal.length_squared() > 0.001:
			var bounced: Vector2 = move_dir.bounce(normal).normalized()
			# Al rebotar contra pared/límite, inclina el rebote hacia Rym
			if valid_p:
				var to_p_b: Vector2 = (player.global_position - global_position).normalized()
				bounced = bounced.lerp(to_p_b, player_seek_bias).normalized()
			move_dir = bounced

	facing_direction = move_dir
	facing_dir = move_dir

	if valid_p and contact_cd_timer <= 0.0 and global_position.distance_to(player.global_position) <= 30.0:
		if player.has_method("take_damage"):
			var inf: float = float(player.call("take_damage", contact_damage, global_position))
			if inf > 0.0:
				damage_inflicted_to_player += inf
				contact_cd_timer = 0.65
				move_dir = (global_position - player.global_position).normalized()

	queue_redraw()


func is_weak_point_hit_by_area(_attack_area: Area2D) -> bool:
	return false


func apply_repulsion(source_pos: Vector2, _force_mult: float = 1.0) -> void:
	if is_exploding:
		return
	var away: Vector2 = (global_position - source_pos).normalized()
	if away.length_squared() > 0.01:
		move_dir = away


func apply_true_percent_damage(_hp_percent: float, source_pos: Vector2 = Vector2.ZERO) -> void:
	# Regla oficial: incluso ataques porcentuales quitan estrictamente 1 punto por golpe
	take_damage(1.0, source_pos, false, 1.0)


func take_damage(_amount: float, source_pos: Vector2 = Vector2.ZERO, _hit_weak_point: bool = false, _knockback_mult: float = 1.0) -> void:
	if is_exploding or current_health <= 0.0:
		return
	var curr_f: int = Engine.get_physics_frames()
	if curr_f == last_hit_frame:
		return
	last_hit_frame = curr_f

	# Daño estrictamente de 1 en 1 por golpe válido
	hits_taken += 1
	current_health = maxf(0.0, current_health - 1.0)
	hit_flash_timer = 0.14

	if source_pos != Vector2.ZERO:
		var push_d: Vector2 = (global_position - source_pos).normalized()
		if push_d.length_squared() > 0.01:
			move_dir = push_d

	# Explosión grande al alcanzar el límite aleatorio entre el golpe 4 y el golpe 7
	if hits_taken >= max_hits_variant or current_health <= 0.001:
		_trigger_big_explosion()


func _trigger_big_explosion() -> void:
	if is_exploding:
		return
	is_exploding = true
	current_health = 0.0
	explosion_vfx_timer = 0.36
	velocity = Vector2.ZERO
	var cs: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs != null:
		cs.set_deferred("disabled", true)

	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if player != null and is_instance_valid(player):
		if player.get("is_dead") != true and int(player.get("current_elevation")) == elevation_level:
			if global_position.distance_to(player.global_position) <= explosion_radius:
				if player.has_method("take_damage"):
					var inf: float = float(player.call("take_damage", explosion_damage, global_position))
					damage_inflicted_to_player += inf
		if player.has_method("add_camera_shake"):
			player.call("add_camera_shake", 5.5)
		if player.has_method("gain_mananita"):
			player.call("gain_mananita", 7.5)

	if damage_inflicted_to_player > 0.001 and ORBE_SCENE != null and get_parent() != null:
		var orb: OrbeCuracion_MobsP3 = ORBE_SCENE.instantiate() as OrbeCuracion_MobsP3
		if orb != null:
			orb.position = position + Vector2(0.0, -6.0)
			orb.setup_from_enemy_damage(damage_inflicted_to_player)
			get_parent().call_deferred("add_child", orb)

	bubble_exploded.emit(global_position, explosion_radius, hits_taken)
	queue_redraw()


func _draw() -> void:
	if is_exploding:
		var p: float = clampf(1.0 - (explosion_vfx_timer / 0.36), 0.0, 1.0)
		var r_now: float = lerpf(28.0, explosion_radius, p)
		var a_now: float = clampf(1.0 - p, 0.0, 1.0)
		draw_circle(Vector2(0.0, -22.0), r_now, Color(0.55, 0.92, 1.0, 0.28 * a_now))
		draw_arc(Vector2(0.0, -22.0), r_now, 0.0, TAU, 44, Color(1.0, 0.56, 0.88, 0.92 * a_now), 5.0)
		draw_arc(Vector2(0.0, -22.0), r_now * 0.72, 0.0, TAU, 32, Color(0.86, 0.98, 1.0, 0.80 * a_now), 2.8)
		return

	var pressure: float = clampf(float(hits_taken) / maxf(1.0, max_health), 0.0, 1.0)
	var wobble_x: float = 1.0 + 0.07 * sin(anim_time * (8.0 + 12.0 * pressure))
	var wobble_y: float = 1.0 - 0.07 * sin(anim_time * (8.0 + 12.0 * pressure))
	var base_r: float = (22.0 + 6.0 * pressure) * ((wobble_x + wobble_y) * 0.5)
	var center: Vector2 = Vector2(0.0, -22.0)

	# Color presurizado: de perla-cian traslúcido a magenta/ámbar crítico al acercarse a estallar
	var fill_col: Color = Color(0.45, 0.90, 1.0, 0.38).lerp(Color(1.0, 0.38, 0.68, 0.56), pressure)
	var rim_col: Color = Color(0.78, 0.98, 1.0, 0.92).lerp(Color(1.0, 0.72, 0.42, 0.98), pressure)
	if hit_flash_timer > 0.0:
		fill_col = Color(1.0, 1.0, 1.0, 0.75)

	draw_circle(center, base_r, fill_col)
	draw_arc(center, base_r, 0.0, TAU, 32, rim_col, 2.6 + pressure * 1.4)
	# Brillo especular de burbuja
	draw_circle(center + Vector2(-base_r * 0.34, -base_r * 0.34), base_r * 0.22, Color(1.0, 1.0, 1.0, 0.76))
	draw_circle(center + Vector2(base_r * 0.28, base_r * 0.26), base_r * 0.10, Color(0.90, 0.98, 1.0, 0.55))

	# Segmentos individuales de golpes restantes (de 1 en 1, rango 4..7)
	var total_segs: int = maxi(1, max_hits_variant)
	var seg_w: float = 7.0
	var seg_gap: float = 2.0
	var total_w: float = float(total_segs) * seg_w + float(total_segs - 1) * seg_gap
	var sx0: float = -total_w * 0.5
	var sy: float = -54.0
	for i in range(total_segs):
		var filled: bool = i < int(round(current_health))
		var sc: Color = Color(1.0, 0.48, 0.72, 0.95) if (pressure >= 0.65 and filled) else (Color(0.56, 0.96, 1.0, 0.95) if filled else Color(0.14, 0.18, 0.26, 0.78))
		draw_rect(Rect2(Vector2(sx0 + float(i) * (seg_w + seg_gap), sy), Vector2(seg_w, 5.0)), sc)

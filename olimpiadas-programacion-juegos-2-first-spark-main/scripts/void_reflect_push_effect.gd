extends Node2D
class_name VoidReflectPushEffect

## Efecto de empuje controlado + stun (1.5s) de Reflejo del Vacío ([E]):
## - Aplica un empuje radial controlado (+25% = 675 px/s) exclusivamente mediante move_and_slide()
##   del CharacterBody2D objetivo, evitando sacar unidades fuera de los límites del mapa.
## - En jefes aplica exactamente el 50% de la fuerza de empuje respecto a mobs normales/especiales (incluidos gólems).
## - Al finalizar el recorrido del empuje (o detenerse contra un muro), aplica un stun exacto de 1.5 segundos.

enum Phase {
	PUSHING,
	STUNNED
}

const BASE_PUSH_SPEED: float = 675.0 # +25% respecto a 540.0 px/s
const BOSS_PUSH_MULT: float = 0.50
const PUSH_MAX_DURATION: float = 0.26
const PUSH_DECAY_RATE: float = 7.5
const PUSH_STOP_SPEED: float = 34.0
const POST_PUSH_STUN_DURATION: float = 1.50

var target_body: CharacterBody2D = null
var had_physics_enabled: bool = true
var push_dir: Vector2 = Vector2.RIGHT
var current_push_speed: float = 0.0
var phase: Phase = Phase.PUSHING
var phase_timer: float = PUSH_MAX_DURATION
var anim_time: float = 0.0
var restored: bool = false


func setup_push(body: CharacterBody2D, dir: Vector2, is_boss: bool, force_override: float = -1.0) -> void:
	target_body = body
	push_dir = dir.normalized() if dir.length_squared() > 0.0001 else Vector2.RIGHT
	var base_spd: float = force_override if force_override > 0.0 else BASE_PUSH_SPEED
	var mult: float = BOSS_PUSH_MULT if is_boss else 1.0
	current_push_speed = base_spd * mult
	phase = Phase.PUSHING
	phase_timer = PUSH_MAX_DURATION
	anim_time = 0.0
	z_index = 25

	if target_body != null and is_instance_valid(target_body):
		if not restored and target_body.has_meta("_void_reflect_prev_phys"):
			had_physics_enabled = bool(target_body.get_meta("_void_reflect_prev_phys"))
		else:
			had_physics_enabled = target_body.is_physics_processing()
			target_body.set_meta("_void_reflect_prev_phys", had_physics_enabled)
		restored = false
		if target_body.get("knockback_velocity") != null:
			target_body.set("knockback_velocity", Vector2.ZERO)
		target_body.velocity = Vector2.ZERO
		target_body.set_physics_process(false)
	queue_redraw()


func _exit_tree() -> void:
	_restore_target_physics()


func _restore_target_physics() -> void:
	if restored:
		return
	restored = true
	if target_body != null and is_instance_valid(target_body):
		target_body.velocity = Vector2.ZERO
		if target_body.get("knockback_velocity") != null:
			target_body.set("knockback_velocity", Vector2.ZERO)
		if target_body.has_meta("_void_reflect_prev_phys"):
			had_physics_enabled = bool(target_body.get_meta("_void_reflect_prev_phys"))
			target_body.remove_meta("_void_reflect_prev_phys")
		target_body.set_physics_process(had_physics_enabled)


func _physics_process(delta: float) -> void:
	anim_time += delta
	if target_body == null or not is_instance_valid(target_body) or target_body.is_queued_for_deletion():
		queue_free()
		return

	# Si el enemigo murió o entró en animación de muerte, liberar inmediatamente para no bloquear su muerte/drops
	var hp_v = target_body.get("current_health")
	if (hp_v != null and float(hp_v) <= 0.0) or target_body.get("is_dying") == true:
		_restore_target_physics()
		queue_free()
		return

	if phase == Phase.PUSHING:
		phase_timer -= delta
		# Desplazamiento controlado estrictamente mediante move_and_slide() respetando muros y límites del mapa
		var step_spd: float = clampf(current_push_speed, 0.0, BASE_PUSH_SPEED)
		target_body.velocity = push_dir * step_spd
		target_body.move_and_slide()
		var hit_wall: bool = target_body.is_on_wall()
		current_push_speed = move_toward(current_push_speed, 0.0, (current_push_speed * PUSH_DECAY_RATE + 240.0) * delta)
		if hit_wall or current_push_speed <= PUSH_STOP_SPEED or phase_timer <= 0.0:
			target_body.velocity = Vector2.ZERO
			phase = Phase.STUNNED
			phase_timer = POST_PUSH_STUN_DURATION
	else:
		target_body.velocity = Vector2.ZERO
		phase_timer -= delta
		if phase_timer <= 0.0:
			_restore_target_physics()
			queue_free()
			return

	queue_redraw()


func _draw() -> void:
	if phase == Phase.PUSHING:
		var trail_p: Vector2 = -push_dir * 20.0
		draw_line(Vector2(0.0, -16.0), Vector2(0.0, -16.0) + trail_p, Color(0.38, 0.88, 1.0, 0.72), 4.0)
		draw_arc(Vector2(0.0, -16.0), 22.0, 0.0, TAU, 20, Color(0.55, 0.90, 1.0, 0.65), 2.2)
	else:
		# Feedback visual claro del mini-stun de 0.5s al finalizar el empuje
		var stun_ratio: float = clampf(phase_timer / POST_PUSH_STUN_DURATION, 0.0, 1.0)
		var ring_y: float = -48.0
		draw_arc(Vector2(0.0, ring_y), 15.0, 0.0, TAU, 20, Color(0.45, 0.92, 1.0, 0.85 * stun_ratio + 0.15), 2.2)
		for i in range(3):
			var a: float = anim_time * 11.0 + (TAU / 3.0) * float(i)
			var star_p: Vector2 = Vector2(cos(a) * 15.0, ring_y + sin(a) * 5.5)
			draw_circle(star_p, 3.0, Color(0.95, 0.90, 0.35, 0.96))

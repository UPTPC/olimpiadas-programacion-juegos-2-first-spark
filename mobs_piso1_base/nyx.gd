extends CharacterBody2D
class_name NyxBase

## Nyx (Versión Base Geométrica — Piso 1: Estado Sólido)
## - Visual 100% procedural con nodos Polygon2D (silueta ágil romboidal/triangular púrpura oscuro/negro con detalles cian).
## - Tiradora a distancia de alta movilidad: mantiene distancia media (retrocede si Rym se acerca),
##   telegrafía con línea/destello de puntería y dispara proyectiles rápidos de cristal/roca en línea recta.

signal enemy_defeated(enemy: Node2D)

enum State {
	PATRULLA,
	POSICIONAMIENTO,
	APUNTADO,
	RECUPERACION
}

const PROYECTIL_SCRIPT: GDScript = preload("res://mobs_piso1_base/nyx_proyectil.gd")
const ORBE_SCENE_PATH: String = "res://scenes/orbe_curacion.tscn"
const BASE_KNOCKBACK_FORCE: float = 95.0
const NO_SOURCE_POS: Vector2 = Vector2(INF, INF)

@export var entity_rank: String = "Raro"
@export var max_health: float = 46.0
@export var attack_damage: float = 5.0
@export var projectile_speed: float = 460.0
@export var patrol_speed: float = 72.0
@export var move_speed: float = 196.0
@export var retreat_speed: float = 228.0
@export var detection_range: float = 440.0
@export var preferred_min_dist: float = 205.0
@export var preferred_max_dist: float = 330.0
@export var aim_telegraph_duration: float = 0.46
@export var shoot_cooldown: float = 1.45

var current_health: float = 46.0
var elevation_level: int = 0
var current_state: State = State.PATRULLA
var state_timer: float = 0.0
var shoot_cd_timer: float = 0.65
var strafe_flip_timer: float = 1.4
var strafe_sign: float = 1.0
var hover_phase: float = 0.0
var hit_flash_timer: float = 0.0
var damage_inflicted_to_player: float = 0.0

var spawn_origin: Vector2 = Vector2.ZERO
var patrol_target: Vector2 = Vector2.ZERO
var patrol_wait_timer: float = 0.0
var facing_direction: Vector2 = Vector2.DOWN
var facing_dir: Vector2 = Vector2.DOWN
var locked_aim_dir: Vector2 = Vector2.RIGHT
var knockback_velocity: Vector2 = Vector2.ZERO

const NYX_8DIR_BASE_DIR: String = "res://assets/sprites/piso 1/nyx"
const NYX_8DIR_NAMES: Array[String] = [
	"east", "south_east", "south", "south_west",
	"west", "north_west", "north", "north_east"
]

@export_group("Animaciones 8 Direcciones (Nyx)")
@export var use_nyx_8dir_sprites: bool = true
@export var nyx_8dir_scale: Vector2 = Vector2(1.05, 1.05)
@export var nyx_8dir_offset: Vector2 = Vector2(0.0, -22.0)
@export var nyx_walk_fps: float = 10.0
@export var nyx_idle_fps: float = 8.0

@onready var body_visual: Node2D = $BodyVisual
var nyx_8dir_sprite: AnimatedSprite2D = null
@onready var cyan_core: Polygon2D = $BodyVisual/CyanCore
@onready var aim_rig: Node2D = $AimRig
@onready var aim_beam: Polygon2D = $AimRig/AimTelegraphBeam
@onready var aim_flash: Polygon2D = $AimRig/AimMuzzleFlash


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("ranged_enemies")
	add_to_group("rank_raro")
	current_health = max_health
	spawn_origin = global_position
	strafe_sign = 1.0 if randf() < 0.5 else -1.0
	if aim_beam != null:
		aim_beam.visible = false
	if aim_flash != null:
		aim_flash.visible = false
	_pick_new_patrol_point()
	_setup_nyx_8dir_sprite()


func _setup_nyx_8dir_sprite() -> void:
	if not use_nyx_8dir_sprites or body_visual == null:
		return
	var frames: SpriteFrames = SpriteFrames.new()
	var loaded_any: bool = false
	var categories: Array[Dictionary] = [
		{"prefix": "walk", "loop": true, "fps": nyx_walk_fps, "fallback_frames": 8},
		{"prefix": "idle", "loop": true, "fps": nyx_idle_fps, "fallback_frames": 8}
	]

	for cat: Dictionary in categories:
		var prefix: String = str(cat["prefix"])
		var is_loop: bool = bool(cat["loop"])
		var fps_val: float = float(cat["fps"])
		var fallback_n: int = int(cat["fallback_frames"])
		for dir_name: String in NYX_8DIR_NAMES:
			var sheet_path: String = "%s/%s_%s.png" % [NYX_8DIR_BASE_DIR, prefix, dir_name]
			if not ResourceLoader.exists(sheet_path):
				continue
			var tex: Texture2D = load(sheet_path) as Texture2D
			if tex == null:
				continue
			var tex_sz: Vector2 = tex.get_size()
			var frame_count: int = fallback_n
			if tex_sz.y > 1.0:
				frame_count = maxi(1, int(round(tex_sz.x / tex_sz.y)))
			var fw: float = tex_sz.x / float(frame_count)
			var fh: float = tex_sz.y
			var anim_name: StringName = StringName("%s_%s" % [prefix, dir_name])
			frames.add_animation(anim_name)
			frames.set_animation_speed(anim_name, fps_val)
			frames.set_animation_loop(anim_name, is_loop)
			for i in range(frame_count):
				var atlas: AtlasTexture = AtlasTexture.new()
				atlas.atlas = tex
				atlas.region = Rect2(float(i) * fw, 0.0, fw, fh)
				frames.add_frame(anim_name, atlas)
			loaded_any = true

	if not loaded_any:
		return

	nyx_8dir_sprite = AnimatedSprite2D.new()
	nyx_8dir_sprite.name = "Nyx8DirSprite"
	nyx_8dir_sprite.sprite_frames = frames
	nyx_8dir_sprite.centered = true
	nyx_8dir_sprite.position = nyx_8dir_offset
	nyx_8dir_sprite.scale = nyx_8dir_scale
	nyx_8dir_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body_visual.add_child(nyx_8dir_sprite)
	if frames.has_animation(&"idle_south"):
		nyx_8dir_sprite.play(&"idle_south")

	for child in body_visual.get_children():
		if child != nyx_8dir_sprite and child is CanvasItem:
			(child as CanvasItem).visible = false


func _dir_to_8dir_name(dir: Vector2) -> String:
	if dir.length_squared() < 0.0001:
		return "south"
	var sector: int = posmod(int(round(dir.angle() / (PI * 0.25))), 8)
	return NYX_8DIR_NAMES[sector]


func configure_nyx(elev: int, hp_mult: float = 1.0) -> void:
	elevation_level = clampi(elev, 0, 1)
	max_health = round(max_health * maxf(0.5, hp_mult))
	current_health = max_health


func _physics_process(delta: float) -> void:
	if current_health <= 0.0:
		return

	hover_phase += delta * 4.6
	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
	if shoot_cd_timer > 0.0:
		shoot_cd_timer = maxf(0.0, shoot_cd_timer - delta)
	strafe_flip_timer -= delta
	if strafe_flip_timer <= 0.0:
		strafe_flip_timer = randf_range(1.1, 2.1)
		strafe_sign = -strafe_sign

	var target_player: Node2D = _find_active_player()

	match current_state:
		State.PATRULLA:
			_process_patrol(delta, target_player)
		State.POSICIONAMIENTO:
			_process_kiting_movement(delta, target_player)
		State.APUNTADO:
			_process_aim_and_fire(delta, target_player)
		State.RECUPERACION:
			_process_recovery(delta, target_player)

	if knockback_velocity.length_squared() > 1.0:
		velocity += knockback_velocity
		knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, 960.0 * delta)

	move_and_slide()
	if is_on_wall():
		strafe_sign = -strafe_sign
	_update_visuals()
	queue_redraw()


func _find_active_player() -> Node2D:
	var p_node: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if p_node == null or not is_instance_valid(p_node):
		return null
	if p_node.get("is_dead") == true:
		return null
	var p_elev = p_node.get("current_elevation")
	if p_elev != null and int(p_elev) != elevation_level:
		return null
	return p_node


func _set_facing(dir: Vector2) -> void:
	if dir.length_squared() > 0.001:
		facing_direction = dir.normalized()
		facing_dir = facing_direction
		if aim_rig != null:
			aim_rig.rotation = facing_direction.angle()


func _pick_new_patrol_point() -> void:
	var ang: float = randf() * TAU
	var rad: float = randf_range(48.0, 120.0)
	patrol_target = spawn_origin + Vector2.from_angle(ang) * rad
	patrol_wait_timer = randf_range(0.5, 1.1)


func _process_patrol(delta: float, target_player: Node2D) -> void:
	if target_player != null and global_position.distance_to(target_player.global_position) <= detection_range:
		current_state = State.POSICIONAMIENTO
		return

	var to_pt: Vector2 = patrol_target - global_position
	if to_pt.length() <= 12.0:
		velocity = velocity.move_toward(Vector2.ZERO, 620.0 * delta)
		patrol_wait_timer -= delta
		if patrol_wait_timer <= 0.0:
			_pick_new_patrol_point()
	else:
		var dir: Vector2 = to_pt.normalized()
		_set_facing(dir)
		velocity = velocity.move_toward(dir * patrol_speed, 560.0 * delta)


func _process_kiting_movement(delta: float, target_player: Node2D) -> void:
	if target_player == null:
		current_state = State.PATRULLA
		return

	var to_player: Vector2 = target_player.global_position - global_position
	var dist: float = to_player.length()
	if dist > detection_range * 1.45:
		current_state = State.PATRULLA
		return

	var dir_to_p: Vector2 = to_player.normalized() if dist > 1.0 else facing_direction
	_set_facing(dir_to_p)
	var tangent: Vector2 = Vector2(-dir_to_p.y, dir_to_p.x) * strafe_sign

	if dist < preferred_min_dist:
		# Rym está demasiado cerca: retrocede ágilmente con ligero desplazamiento lateral
		var retreat_vec: Vector2 = (-dir_to_p * 0.86 + tangent * 0.50).normalized()
		velocity = velocity.move_toward(retreat_vec * retreat_speed, 980.0 * delta)
	elif dist > preferred_max_dist:
		# Se acerca hasta entrar en distancia media de disparo
		var advance_vec: Vector2 = (dir_to_p * 0.85 + tangent * 0.45).normalized()
		velocity = velocity.move_toward(advance_vec * move_speed, 840.0 * delta)
	else:
		# En banda media ideal: orbita lateralmente
		velocity = velocity.move_toward(tangent * (move_speed * 0.78), 760.0 * delta)

	if shoot_cd_timer <= 0.0 and dist <= detection_range:
		_begin_aim_telegraph(dir_to_p)


func _begin_aim_telegraph(initial_dir: Vector2) -> void:
	current_state = State.APUNTADO
	state_timer = aim_telegraph_duration
	locked_aim_dir = initial_dir.normalized() if initial_dir.length_squared() > 0.001 else facing_direction
	_set_facing(locked_aim_dir)
	if aim_beam != null:
		aim_beam.visible = true
	if aim_flash != null:
		aim_flash.visible = true


func _process_aim_and_fire(delta: float, target_player: Node2D) -> void:
	state_timer -= delta
	velocity = velocity.move_toward(Vector2.ZERO, 1100.0 * delta)

	var prog: float = clampf(1.0 - (state_timer / maxf(0.05, aim_telegraph_duration)), 0.0, 1.0)
	# Sigue suavemente a Rym durante la primera mitad del apuntado y fija la línea justo antes de disparar
	if prog < 0.68 and target_player != null:
		var to_p: Vector2 = target_player.global_position - global_position
		if to_p.length_squared() > 1.0:
			locked_aim_dir = locked_aim_dir.lerp(to_p.normalized(), clampf(10.0 * delta, 0.0, 1.0)).normalized()
			_set_facing(locked_aim_dir)

	if aim_beam != null:
		aim_beam.visible = true
		var flash_pulse: float = 0.5 + 0.5 * sin(prog * 26.0)
		aim_beam.color = Color(0.20, 0.94, 1.0, lerpf(0.28, 0.82, prog)) if prog < 0.72 else Color(0.85, 0.98, 1.0, 0.65 + 0.30 * flash_pulse)
	if aim_flash != null:
		aim_flash.visible = true
		var sc: float = lerpf(0.55, 1.35, prog)
		aim_flash.scale = Vector2(sc, sc)

	if state_timer <= 0.0:
		if aim_beam != null:
			aim_beam.visible = false
		if aim_flash != null:
			aim_flash.visible = false
		_fire_crystal_projectile()
		shoot_cd_timer = shoot_cooldown
		current_state = State.RECUPERACION
		state_timer = 0.28
		# Impulso corto de reposicionamiento hacia atrás tras disparar
		knockback_velocity = -locked_aim_dir * 125.0


func _fire_crystal_projectile() -> void:
	if get_parent() == null or PROYECTIL_SCRIPT == null:
		return
	var proj: Area2D = Area2D.new()
	proj.set_script(PROYECTIL_SCRIPT)
	var muzzle_world: Vector2 = global_position + Vector2(0.0, -22.0) + locked_aim_dir * 20.0
	get_parent().add_child(proj)
	proj.call("setup_projectile", muzzle_world, locked_aim_dir, attack_damage, projectile_speed, elevation_level)
	if proj.has_signal("projectile_impacted"):
		proj.connect("projectile_impacted", _on_projectile_impacted)


func _on_projectile_impacted(inflicted: float) -> void:
	if inflicted > 0.0:
		damage_inflicted_to_player += inflicted


func _process_recovery(delta: float, target_player: Node2D) -> void:
	state_timer -= delta
	if target_player != null:
		var away: Vector2 = (global_position - target_player.global_position).normalized()
		velocity = velocity.move_toward(away * (move_speed * 0.55), 720.0 * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, 720.0 * delta)

	if state_timer <= 0.0:
		current_state = State.POSICIONAMIENTO


func apply_repulsion(source_pos: Vector2, force_mult: float = 1.5) -> void:
	var push_dir: Vector2 = (global_position - source_pos).normalized()
	if push_dir.length_squared() < 0.01:
		push_dir = -facing_direction
	knockback_velocity = push_dir * (BASE_KNOCKBACK_FORCE * force_mult)


func apply_true_percent_damage(hp_percent: float, source_pos: Vector2 = NO_SOURCE_POS) -> void:
	if current_health <= 0.0:
		return
	var dmg: float = max_health * clampf(hp_percent, 0.05, 1.0)
	take_damage(dmg, source_pos, false, 1.0)


func take_damage(amount: float, source_pos: Vector2 = NO_SOURCE_POS, _hit_weak_point: bool = false, knockback_mult: float = 1.0) -> void:
	if current_health <= 0.0:
		return

	current_health = maxf(0.0, current_health - amount)
	hit_flash_timer = 0.14

	if source_pos.is_finite() and knockback_mult > 0.0:
		var push_dir: Vector2 = (global_position - source_pos).normalized()
		if push_dir.length_squared() < 0.01:
			push_dir = -facing_direction
		knockback_velocity = push_dir * (BASE_KNOCKBACK_FORCE * knockback_mult)

	if current_health <= 0.001:
		_handle_death()


func _handle_death() -> void:
	current_health = 0.0
	if aim_beam != null:
		aim_beam.visible = false
	if aim_flash != null:
		aim_flash.visible = false

	var p_node: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if p_node != null and p_node.has_method("gain_mananita"):
		p_node.call("gain_mananita", 9.0)

	if damage_inflicted_to_player > 0.001 and get_parent() != null and ResourceLoader.exists(ORBE_SCENE_PATH):
		var orb_scene: PackedScene = load(ORBE_SCENE_PATH) as PackedScene
		if orb_scene != null:
			var orb: Node2D = orb_scene.instantiate() as Node2D
			if orb != null:
				orb.global_position = global_position
				if orb.has_method("setup_from_enemy_damage"):
					orb.call("setup_from_enemy_damage", damage_inflicted_to_player)
				get_parent().call_deferred("add_child", orb)

	enemy_defeated.emit(self)
	queue_free()


func _update_visuals() -> void:
	if body_visual == null:
		return

	body_visual.position.y = sin(hover_phase) * 3.0
	if hit_flash_timer > 0.0:
		body_visual.modulate = Color(1.6, 1.9, 2.0, 1.0)
	elif current_state == State.APUNTADO:
		body_visual.modulate = Color(1.15, 1.35, 1.45, 1.0)
		if cyan_core != null:
			cyan_core.color = Color(0.68, 1.0, 1.0, 1.0)
	else:
		body_visual.modulate = Color.WHITE

	if nyx_8dir_sprite != null and nyx_8dir_sprite.sprite_frames != null:
		var dir_name: String = _dir_to_8dir_name(facing_direction)
		var is_moving: bool = velocity.length_squared() > 16.0
		var prefix: String = "walk" if is_moving else "idle"
		var target_anim: StringName = StringName("%s_%s" % [prefix, dir_name])
		if nyx_8dir_sprite.sprite_frames.has_animation(target_anim):
			if nyx_8dir_sprite.animation != target_anim or not nyx_8dir_sprite.is_playing():
				nyx_8dir_sprite.play(target_anim)
		if cyan_core != null:
			cyan_core.color = Color(0.18, 0.92, 1.0, 1.0)


func _draw() -> void:
	# Barra de vida flotante
	var bar_w: float = 34.0
	var bar_h: float = 4.0
	var bar_pos: Vector2 = Vector2(-bar_w * 0.5, -60.0)
	var ratio: float = clampf(current_health / maxf(1.0, max_health), 0.0, 1.0)
	draw_rect(Rect2(bar_pos - Vector2(1.0, 1.0), Vector2(bar_w + 2.0, bar_h + 2.0)), Color(0.05, 0.05, 0.08, 0.88))
	draw_rect(Rect2(bar_pos, Vector2(bar_w * ratio, bar_h)), Color(0.22, 0.92, 1.0, 1.0))

extends Node3D
class_name Test3DRealm

## Escena de Prueba 3D — Poder Prohibido (Primera Persona)
## - Arena oscura/corrupta de Plasma con suelo agrietado en rojo y morado, monolitos flotantes y niebla abisal.
## - Controles FPS: WASD para mover, Ratón (MOUSE_MODE_CAPTURED) para mirar, Espacio para Salto/Dash rápido,
##   Clic Izquierdo para corte energético de K-Setsúna, Esc para regresar limpiamente al plano 2D.
## - Objetivo: Núcleo flotante de Plasma / Silueta del Serafín que emite pulsos expansivos y rayos esquivables.
## - Regreso automático tras 15.0 s o al destruir el núcleo, devolviendo MOUSE_MODE_VISIBLE y el estado exacto de Rym.

signal player_hp_changed(current_hp: float, max_hp: float)

const REALITY_DURATION: float = 15.0
const ARENA_RADIUS: float = 21.0
const MOVE_SPEED: float = 9.2
const DASH_IMPULSE: float = 19.5
const DASH_COOLDOWN: float = 0.55
const JUMP_VELOCITY: float = 7.4
const GRAVITY: float = 19.5
const MOUSE_SENSITIVITY: float = 0.0024
const GAMEPAD_DEADZONE: float = 0.20
const GAMEPAD_LOOK_YAW_SPEED: float = 2.65
const GAMEPAD_LOOK_PITCH_SPEED: float = 1.85

const SERAFIN_MODEL_SCALE: float = 3.0
const SERAFIN_FLOAT_BASE_Y: float = 6.4
const SERAFIN_SPINE_BOTTOM_OFFSET: float = -4.6
const SERAFIN_SPINE_TOP_OFFSET: float = 3.4
const SERAFIN_HIT_RADIUS: float = 4.65
const SERAFIN_MELEE_RANGE: float = 9.6
const PULSE_RING_INITIAL_RADIUS: float = 3.6
const PULSE_RING_HIT_BAND: float = 1.15

const KATANA_GLB_PATH: String = "res://assets/models/katana/katana_purpura.glb"
const KATANA_FLAME_SHADER_PATH: String = "res://assets/models/katana/katana_purple_flame.gdshader"
const KATANA_FPS_SCALE: Vector3 = Vector3(1.18, 1.18, 1.18)
const KATANA_FPS_OFFSET: Vector3 = Vector3(0.0, 0.08, 0.0)
const KATANA_FPS_LOCAL_ROT_DEG: Vector3 = Vector3(0.0, -52.0, 0.0)

const CORE_MAX_HP: float = 180.0
const SLASH_COOLDOWN: float = 0.24
const SLASH_WAVE_SPEED: float = 34.0
const SLASH_WAVE_MAX_DIST: float = 28.0
const PULSE_RING_DAMAGE: float = 4.0
const PLASMA_RAY_DAMAGE: float = 6.0
const PLAYER_HIT_INVULN_DURATION: float = 0.45

var reality_timer: float = REALITY_DURATION
var core_hp: float = CORE_MAX_HP
var is_returning_to_2d: bool = false
var entry_fracture: float = 1.0
var exit_fracture: float = 0.0

var pitch_rad: float = 0.0
var dash_cd_timer: float = 0.0
var dash_burst_timer: float = 0.0
var dash_dir_world: Vector3 = Vector3.ZERO
var slash_cd_timer: float = 0.0
var slash_anim_timer: float = 0.0
var slash_side_flip: float = 1.0

var camera_shake: float = 0.0
var hit_vignette_alpha: float = 0.0
var crosshair_hit_timer: float = 0.0
var player_invuln_timer: float = 0.0
var player_hp_flash_timer: float = 0.0
var damage_popup_text: String = ""
var damage_popup_color: Color = Color.WHITE
var damage_popup_timer: float = 0.0

var elapsed_time: float = 0.0
var core_hit_flash: float = 0.0
var hazard_cooldown: float = 1.8
var hazard_cycle: int = 0

var floating_monoliths: Array[Dictionary] = []
var floating_embers: Array[Dictionary] = []
var core_rings: Array[Node3D] = []
var core_light: OmniLight3D = null
var serafin_hurtbox_area: Area3D = null
var slash_arc_mesh: MeshInstance3D = null
var katana_holder: Node3D = null
var katana_flame_light: OmniLight3D = null
var gamepad_rt_held: bool = false
var gamepad_jump_prev: bool = false

var slash_waves: Array[Dictionary] = []
var pulse_rings: Array[Dictionary] = []
var plasma_rays: Array[Dictionary] = []

# Nodos HUD 3D
var timer_label: Label = null
var timer_fill: ColorRect = null
var core_hp_label: Label = null
var core_hp_fill: ColorRect = null
var player_hp_label: Label = null
var player_hp_fill: ColorRect = null
var controls_label: Label = null
var status_banner_label: Label = null
var overlay_canvas: Control = null

@onready var arena_root: Node3D = $ArenaRoot
@onready var player_3d: CharacterBody3D = $Player3D
@onready var camera_pivot: Node3D = $Player3D/CameraPivot
@onready var camera_3d: Camera3D = $Player3D/CameraPivot/Camera3D
@onready var weapon_pivot: Node3D = $Player3D/CameraPivot/Camera3D/WeaponPivot
@onready var serafin_core: Node3D = $SerafinCore
@onready var hazard_root: Node3D = $HazardRoot
@onready var hud_3d: CanvasLayer = $HUD3D


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_build_corrupted_plasma_arena()
	_build_first_person_ksexuna()
	_build_serafin_core_target()
	_build_3d_hud()

	# Orientación inicial mirando hacia el Núcleo del Serafín
	if player_3d:
		player_3d.rotation.y = 0.0
	pitch_rad = 0.05
	if camera_pivot:
		camera_pivot.rotation.x = pitch_rad

	# Disolver rápidamente la fractura de entrada
	entry_fracture = 1.0
	var tw: Tween = create_tween()
	tw.tween_method(_set_entry_fracture, 1.0, 0.0, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _exit_tree() -> void:
	# Garantía absoluta de liberar siempre el puntero al salir de la escena 3D
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _set_entry_fracture(v: float) -> void:
	entry_fracture = clampf(v, 0.0, 1.0)
	if overlay_canvas != null:
		overlay_canvas.queue_redraw()


func _set_exit_fracture(v: float) -> void:
	exit_fracture = clampf(v, 0.0, 1.0)
	if overlay_canvas != null:
		overlay_canvas.queue_redraw()


func _input(event: InputEvent) -> void:
	if is_returning_to_2d:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		var kc: int = event.keycode if event.keycode != 0 else event.physical_keycode
		if kc == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_begin_return_to_2d("REGRESANDO AL PLANO 2D...")
			return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if player_3d:
			player_3d.rotate_y(-mm.relative.x * MOUSE_SENSITIVITY)
		pitch_rad = clampf(pitch_rad - mm.relative.y * MOUSE_SENSITIVITY, deg_to_rad(-72.0), deg_to_rad(72.0))
		if camera_pivot:
			camera_pivot.rotation.x = pitch_rad

	if event is InputEventMouseButton and event.pressed:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_try_perform_ksexuna_slash()


func _unhandled_input(event: InputEvent) -> void:
	if is_returning_to_2d:
		return

	# Acciones de Mando (Gamepad) en 3D:
	# - B / Start -> Salir al 2D
	# - X / RB (Right Shoulder) -> Corte de K-Setsúna
	# - A -> Salto / Dash
	if event is InputEventJoypadButton and event.pressed:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		if jb.button_index == JOY_BUTTON_B or jb.button_index == JOY_BUTTON_START:
			get_viewport().set_input_as_handled()
			_begin_return_to_2d("REGRESANDO AL PLANO 2D...")
			return
		if jb.button_index == JOY_BUTTON_X or jb.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			get_viewport().set_input_as_handled()
			_try_perform_ksexuna_slash()
			return
		if jb.button_index == JOY_BUTTON_A:
			get_viewport().set_input_as_handled()
			_trigger_jump_or_dash(_compute_current_wish_dir())
			return
	elif event is InputEventJoypadMotion:
		var jm: InputEventJoypadMotion = event as InputEventJoypadMotion
		if jm.axis == JOY_AXIS_TRIGGER_RIGHT:
			if jm.axis_value > 0.5 and not gamepad_rt_held:
				gamepad_rt_held = true
				_try_perform_ksexuna_slash()
			elif jm.axis_value < 0.3:
				gamepad_rt_held = false
	elif event is InputEventKey and event.pressed and not event.echo:
		if InputMap.has_action("attack") and event.is_action_pressed("attack"):
			_try_perform_ksexuna_slash()
		elif InputMap.has_action("attack_basic") and event.is_action_pressed("attack_basic"):
			_try_perform_ksexuna_slash()


func _physics_process(delta: float) -> void:
	elapsed_time += delta
	_animate_arena_environment(delta)
	_animate_serafin_core(delta)

	if is_returning_to_2d:
		_update_hud_elements()
		return

	# 1. Temporizador de alteración de realidad (15.0 s -> regreso automático al 2D)
	reality_timer = maxf(0.0, reality_timer - delta)
	if reality_timer <= 0.0:
		_begin_return_to_2d("ALTERACIÓN CONCLUIDA — RESTAURANDO PLANO 2D")
		return

	# 2. Enfriamientos y feedback
	dash_cd_timer = maxf(0.0, dash_cd_timer - delta)
	dash_burst_timer = maxf(0.0, dash_burst_timer - delta)
	slash_cd_timer = maxf(0.0, slash_cd_timer - delta)
	slash_anim_timer = maxf(0.0, slash_anim_timer - delta)
	core_hit_flash = maxf(0.0, core_hit_flash - delta)
	camera_shake = maxf(camera_shake, 0.0)
	camera_shake = maxf(0.0, camera_shake - delta * 18.0)
	hit_vignette_alpha = maxf(0.0, hit_vignette_alpha - delta * 2.4)
	crosshair_hit_timer = maxf(0.0, crosshair_hit_timer - delta)
	player_invuln_timer = maxf(0.0, player_invuln_timer - delta)
	player_hp_flash_timer = maxf(0.0, player_hp_flash_timer - delta)
	damage_popup_timer = maxf(0.0, damage_popup_timer - delta)

	# 3. Cámara con stick derecho + Movimiento en primera persona (WASD / Stick Izq + Salto/Dash)
	_process_gamepad_look(delta)
	_process_player_movement(delta)

	# 4. Animación de K-Setsúna en primera persona + proyectiles de corte
	_update_weapon_animation(delta)
	_update_slash_waves(delta)

	# 5. Pulsos y rayos de energía del Núcleo del Serafín
	_process_core_hazards(delta)

	# 6. Actualizar HUD 3D y retícula
	_update_hud_elements()


func _apply_deadzone_axis(raw_val: float, dz: float = GAMEPAD_DEADZONE) -> float:
	var mag: float = absf(raw_val)
	if mag <= dz:
		return 0.0
	return signf(raw_val) * clampf((mag - dz) / maxf(0.01, 1.0 - dz), 0.0, 1.0)


func _read_gamepad_stick(axis_x: JoyAxis, axis_y: JoyAxis, dz: float = GAMEPAD_DEADZONE) -> Vector2:
	var best: Vector2 = Vector2.ZERO
	for dev_id: int in Input.get_connected_joypads():
		var rx: float = Input.get_joy_axis(dev_id, axis_x)
		var ry: float = Input.get_joy_axis(dev_id, axis_y)
		var v: Vector2 = Vector2(_apply_deadzone_axis(rx, dz), _apply_deadzone_axis(ry, dz))
		if v.length_squared() > best.length_squared():
			best = v
	return best.limit_length(1.0)


func _is_gamepad_button_down(btn: JoyButton) -> bool:
	for dev_id: int in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(dev_id, btn):
			return true
	return false


func _process_gamepad_look(delta: float) -> void:
	if player_3d == null:
		return
	var look_stick: Vector2 = _read_gamepad_stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, GAMEPAD_DEADZONE)
	if look_stick.length_squared() > 0.0001:
		player_3d.rotate_y(-look_stick.x * GAMEPAD_LOOK_YAW_SPEED * delta)
		pitch_rad = clampf(pitch_rad - look_stick.y * GAMEPAD_LOOK_PITCH_SPEED * delta, deg_to_rad(-72.0), deg_to_rad(72.0))
		if camera_pivot:
			camera_pivot.rotation.x = pitch_rad


func _compute_current_wish_dir() -> Vector3:
	if player_3d == null:
		return Vector3.ZERO
	var kb_x: float = 0.0
	var kb_z: float = 0.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT) or _is_gamepad_button_down(JOY_BUTTON_DPAD_RIGHT):
		kb_x += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT) or _is_gamepad_button_down(JOY_BUTTON_DPAD_LEFT):
		kb_x -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) or _is_gamepad_button_down(JOY_BUTTON_DPAD_DOWN):
		kb_z += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) or _is_gamepad_button_down(JOY_BUTTON_DPAD_UP):
		kb_z -= 1.0

	var wish_local: Vector3 = Vector3(kb_x, 0.0, kb_z)
	if wish_local.length_squared() > 0.001:
		wish_local = wish_local.normalized()

	var left_stick: Vector2 = _read_gamepad_stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, GAMEPAD_DEADZONE)
	if left_stick.length_squared() > wish_local.length_squared():
		wish_local = Vector3(left_stick.x, 0.0, left_stick.y)

	var mag: float = clampf(wish_local.length(), 0.0, 1.0)
	if mag <= 0.001:
		return Vector3.ZERO
	var world_dir: Vector3 = (player_3d.global_transform.basis * wish_local.normalized())
	world_dir.y = 0.0
	if world_dir.length_squared() <= 0.001:
		return Vector3.ZERO
	return world_dir.normalized() * mag


func _trigger_jump_or_dash(wish_vec: Vector3) -> void:
	if player_3d == null:
		return
	var flat_dir: Vector3 = wish_vec.normalized() if wish_vec.length_squared() > 0.01 else (-player_3d.global_transform.basis.z)
	flat_dir.y = 0.0
	if flat_dir.length_squared() > 0.001:
		flat_dir = flat_dir.normalized()

	if player_3d.is_on_floor():
		player_3d.velocity.y = JUMP_VELOCITY
		if dash_cd_timer <= 0.0:
			dash_cd_timer = DASH_COOLDOWN
			dash_burst_timer = 0.16
			dash_dir_world = flat_dir
	elif dash_cd_timer <= 0.0:
		dash_cd_timer = DASH_COOLDOWN
		dash_burst_timer = 0.16
		dash_dir_world = flat_dir


func _process_player_movement(delta: float) -> void:
	if player_3d == null:
		return

	var wish_vec: Vector3 = _compute_current_wish_dir()
	var wish_mag: float = clampf(wish_vec.length(), 0.0, 1.0)
	var wish_dir: Vector3 = wish_vec.normalized() if wish_mag > 0.001 else Vector3.ZERO

	# Gravedad
	if not player_3d.is_on_floor():
		player_3d.velocity.y -= GRAVITY * delta
	else:
		if player_3d.velocity.y < 0.0:
			player_3d.velocity.y = 0.0

	# Salto o Dash rápido con Espacio / teclado dash o Botón A del mando
	var kb_jump_held: bool = Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_SHIFT)
	var pad_jump_now: bool = _is_gamepad_button_down(JOY_BUTTON_A)
	var pad_jump_just_pressed: bool = pad_jump_now and not gamepad_jump_prev
	gamepad_jump_prev = pad_jump_now

	if kb_jump_held or pad_jump_just_pressed:
		_trigger_jump_or_dash(wish_dir)

	# Ataque continuo opcional si se mantiene X / RB en mando
	if _is_gamepad_button_down(JOY_BUTTON_X) or _is_gamepad_button_down(JOY_BUTTON_RIGHT_SHOULDER):
		_try_perform_ksexuna_slash()

	if dash_burst_timer > 0.0:
		player_3d.velocity.x = dash_dir_world.x * DASH_IMPULSE
		player_3d.velocity.z = dash_dir_world.z * DASH_IMPULSE
	else:
		var target_vx: float = wish_dir.x * (MOVE_SPEED * wish_mag)
		var target_vz: float = wish_dir.z * (MOVE_SPEED * wish_mag)
		var accel: float = 16.0 if player_3d.is_on_floor() else 7.5
		player_3d.velocity.x = lerpf(player_3d.velocity.x, target_vx, clampf(accel * delta, 0.0, 1.0))
		player_3d.velocity.z = lerpf(player_3d.velocity.z, target_vz, clampf(accel * delta, 0.0, 1.0))

	player_3d.move_and_slide()

	# Mantener dentro del perímetro circular de la arena de Plasma
	var flat_pos: Vector2 = Vector2(player_3d.global_position.x, player_3d.global_position.z)
	if flat_pos.length() > ARENA_RADIUS - 1.0:
		flat_pos = flat_pos.normalized() * (ARENA_RADIUS - 1.0)
		player_3d.global_position.x = flat_pos.x
		player_3d.global_position.z = flat_pos.y

	# FOV dinámico durante Dash + micro sacudida de cámara
	if camera_3d:
		var target_fov: float = 88.0 if dash_burst_timer > 0.0 else 78.0
		camera_3d.fov = lerpf(camera_3d.fov, target_fov, 14.0 * delta)
		if camera_shake > 0.01:
			camera_3d.h_offset = randf_range(-camera_shake, camera_shake) * 0.04
			camera_3d.v_offset = randf_range(-camera_shake, camera_shake) * 0.04
		else:
			camera_3d.h_offset = 0.0
			camera_3d.v_offset = 0.0


func _closest_point_on_serafin_spine(world_pt: Vector3) -> Vector3:
	if serafin_core == null:
		return world_pt
	var c_pos: Vector3 = serafin_core.global_position
	var clamped_y: float = clampf(world_pt.y, c_pos.y + SERAFIN_SPINE_BOTTOM_OFFSET, c_pos.y + SERAFIN_SPINE_TOP_OFFSET)
	return Vector3(c_pos.x, clamped_y, c_pos.z)


func _try_perform_ksexuna_slash() -> void:
	if slash_cd_timer > 0.0 or is_returning_to_2d or camera_3d == null:
		return

	slash_cd_timer = SLASH_COOLDOWN
	slash_anim_timer = 0.19
	slash_side_flip = -slash_side_flip
	camera_shake = maxf(camera_shake, 0.9)
	GameState.gamepad_rumble(0.22, 0.0, 0.07)

	var origin: Vector3 = camera_3d.global_position
	var forward: Vector3 = (-camera_3d.global_transform.basis.z).normalized()

	# 1. Lanzar onda de corte energético de K-Setsúna frente a la cámara
	_spawn_slash_wave(origin + forward * 1.15 - Vector3(0.0, 0.12, 0.0), forward)

	# 2. Comprobación instantánea de impacto cuerpo a cuerpo / corto alcance contra el volumen ×3.0 de El Serafín
	if serafin_core != null and core_hp > 0.0:
		var aim_probe: Vector3 = origin + forward * minf(SERAFIN_MELEE_RANGE, origin.distance_to(serafin_core.global_position))
		var target_pt: Vector3 = _closest_point_on_serafin_spine(aim_probe)
		var to_target: Vector3 = target_pt - origin
		var dist: float = to_target.length()
		if dist <= SERAFIN_MELEE_RANGE and dist > 0.01 and to_target.normalized().dot(forward) >= 0.56:
			_damage_serafin_core(_get_rym_real_damage())


func _get_rym_real_damage() -> float:
	return maxf(12.0, GameState.player_basic_damage)


func _spawn_slash_wave(start_pos: Vector3, dir: Vector3) -> void:
	if hazard_root == null:
		return
	var wave: Node3D = Node3D.new()
	var up_vec: Vector3 = Vector3.RIGHT if absf(dir.dot(Vector3.UP)) > 0.98 else Vector3.UP

	var crescent: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.72
	torus.outer_radius = 0.96
	torus.rings = 16
	torus.ring_segments = 8
	crescent.mesh = torus
	crescent.scale = Vector3(1.65, 0.22, 0.65)

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.45, 0.96, 1.0, 0.92) if not GameState.black_flash_evolved else Color(0.85, 0.35, 1.0, 0.95)
	mat.emission_enabled = true
	mat.emission = mat.albedo_color
	mat.emission_energy_multiplier = 2.6
	crescent.material_override = mat
	wave.add_child(crescent)

	var wave_area: Area3D = Area3D.new()
	wave_area.monitoring = true
	wave_area.monitorable = true
	var wave_col: CollisionShape3D = CollisionShape3D.new()
	var wave_sph: SphereShape3D = SphereShape3D.new()
	wave_sph.radius = 1.65
	wave_col.shape = wave_sph
	wave_area.add_child(wave_col)
	wave.add_child(wave_area)

	hazard_root.add_child(wave)
	wave.look_at_from_position(start_pos, start_pos + dir, up_vec)
	wave.rotate_object_local(Vector3.FORWARD, deg_to_rad(28.0 * slash_side_flip))
	slash_waves.append({
		"node": wave,
		"area": wave_area,
		"dir": dir,
		"traveled": 0.0,
		"hit": false
	})


func _update_slash_waves(delta: float) -> void:
	for i in range(slash_waves.size() - 1, -1, -1):
		var entry: Dictionary = slash_waves[i]
		var w_node: Node3D = entry["node"] as Node3D
		if not is_instance_valid(w_node):
			slash_waves.remove_at(i)
			continue

		var dir: Vector3 = entry["dir"] as Vector3
		var step: float = SLASH_WAVE_SPEED * delta
		w_node.global_position += dir * step
		entry["traveled"] = float(entry["traveled"]) + step

		if not bool(entry["hit"]) and serafin_core != null and core_hp > 0.0:
			var spine_pt: Vector3 = _closest_point_on_serafin_spine(w_node.global_position)
			var w_area: Area3D = entry.get("area") as Area3D
			var area_hit: bool = (
				serafin_hurtbox_area != null
				and is_instance_valid(serafin_hurtbox_area)
				and w_area != null
				and is_instance_valid(w_area)
				and serafin_hurtbox_area.overlaps_area(w_area)
			)
			if area_hit or w_node.global_position.distance_to(spine_pt) <= SERAFIN_HIT_RADIUS:
				entry["hit"] = true
				_damage_serafin_core(_get_rym_real_damage())
				w_node.queue_free()
				slash_waves.remove_at(i)
				continue

		if float(entry["traveled"]) >= SLASH_WAVE_MAX_DIST:
			w_node.queue_free()
			slash_waves.remove_at(i)


func _damage_serafin_core(amount: float) -> void:
	if is_returning_to_2d or core_hp <= 0.0:
		return
	core_hp = maxf(0.0, core_hp - amount)
	core_hit_flash = 0.14
	crosshair_hit_timer = 0.20
	camera_shake = maxf(camera_shake, 1.8)
	GameState.gamepad_rumble(0.45, 0.65, 0.12)
	damage_popup_text = "-%d NÚCLEO" % int(round(amount))
	damage_popup_color = Color(0.42, 0.96, 1.0, 1.0)
	damage_popup_timer = 0.65

	if core_hp <= 0.001:
		core_hp = 0.0
		_begin_return_to_2d("¡NÚCLEO DE PLASMA FRACTURADO! VOLVIENDO AL 2D")


func _update_weapon_animation(delta: float) -> void:
	if weapon_pivot == null:
		return

	var bob: float = 0.0
	if player_3d != null and player_3d.is_on_floor():
		var horiz_spd: float = Vector2(player_3d.velocity.x, player_3d.velocity.z).length()
		if horiz_spd > 0.5:
			bob = sin(elapsed_time * 11.0) * 0.025

	if slash_anim_timer > 0.0:
		var prog: float = clampf(1.0 - (slash_anim_timer / 0.19), 0.0, 1.0)
		var swing_x: float = lerpf(0.46 * slash_side_flip, -0.48 * slash_side_flip, prog)
		var swing_y: float = lerpf(-0.14, -0.42, prog)
		weapon_pivot.position = Vector3(swing_x, swing_y, -0.60 - sin(prog * PI) * 0.22)
		weapon_pivot.rotation = Vector3(
			deg_to_rad(-32.0 - 46.0 * sin(prog * PI)),
			deg_to_rad(34.0 * slash_side_flip - 92.0 * slash_side_flip * prog),
			deg_to_rad(54.0 * slash_side_flip)
		)
		if katana_holder != null:
			katana_holder.rotation = Vector3(
				0.0,
				deg_to_rad(KATANA_FPS_LOCAL_ROT_DEG.y * slash_side_flip),
				0.0
			)
		if katana_flame_light != null:
			katana_flame_light.light_energy = 2.9
		if slash_arc_mesh != null:
			slash_arc_mesh.visible = prog < 0.72
			slash_arc_mesh.rotation.z = deg_to_rad(30.0 * slash_side_flip)
	else:
		var rest_pos: Vector3 = Vector3(0.40, -0.32 + bob, -0.64)
		var rest_rot: Vector3 = Vector3(deg_to_rad(-20.0), deg_to_rad(-10.0), deg_to_rad(13.0))
		weapon_pivot.position = weapon_pivot.position.lerp(rest_pos, 14.0 * delta)
		weapon_pivot.rotation = weapon_pivot.rotation.lerp(rest_rot, 14.0 * delta)
		if katana_holder != null:
			var target_local_rot: Vector3 = Vector3(
				deg_to_rad(KATANA_FPS_LOCAL_ROT_DEG.x),
				deg_to_rad(KATANA_FPS_LOCAL_ROT_DEG.y),
				deg_to_rad(KATANA_FPS_LOCAL_ROT_DEG.z)
			)
			katana_holder.rotation = katana_holder.rotation.lerp(target_local_rot, 14.0 * delta)
		if katana_flame_light != null:
			katana_flame_light.light_energy = 1.65 + sin(elapsed_time * 7.5) * 0.22
		if slash_arc_mesh != null:
			slash_arc_mesh.visible = false


func _process_core_hazards(delta: float) -> void:
	if serafin_core == null or player_3d == null or core_hp <= 0.0:
		return

	hazard_cooldown -= delta
	if hazard_cooldown <= 0.0:
		if hazard_cycle % 2 == 0:
			_spawn_plasma_pulse_ring()
		else:
			_spawn_plasma_lance_ray()
		hazard_cycle += 1
		hazard_cooldown = 2.05

	# Actualizar anillos expansivos de plasma sobre el suelo (se esquivan saltando o con Dash)
	for i in range(pulse_rings.size() - 1, -1, -1):
		var entry: Dictionary = pulse_rings[i]
		var ring_node: MeshInstance3D = entry["node"] as MeshInstance3D
		if not is_instance_valid(ring_node):
			pulse_rings.remove_at(i)
			continue

		var rad: float = float(entry["radius"]) + 11.5 * delta
		entry["radius"] = rad
		ring_node.scale = Vector3(rad, 1.0, rad)

		if not bool(entry["hit_player"]):
			var p_flat: Vector2 = Vector2(player_3d.global_position.x - ring_node.global_position.x, player_3d.global_position.z - ring_node.global_position.z)
			var dist_ring: float = absf(p_flat.length() - rad)
			var player_low: bool = player_3d.global_position.y <= 1.55
			if dist_ring <= PULSE_RING_HIT_BAND and player_low and dash_burst_timer <= 0.0:
				entry["hit_player"] = true
				_on_player_hit_by_plasma_hazard("¡PULSO DE PLASMA! (-%d HP)" % int(round(PULSE_RING_DAMAGE)), PULSE_RING_DAMAGE)

		if rad >= ARENA_RADIUS + 2.5:
			ring_node.queue_free()
			pulse_rings.remove_at(i)

	# Actualizar rayos/lanzas de energía telegrafiados (se esquivan moviéndose lateralmente o con Dash)
	for i in range(plasma_rays.size() - 1, -1, -1):
		var entry: Dictionary = plasma_rays[i]
		var ray_node: MeshInstance3D = entry["node"] as MeshInstance3D
		if not is_instance_valid(ray_node):
			plasma_rays.remove_at(i)
			continue

		var t: float = float(entry["timer"]) - delta
		entry["timer"] = t
		var fired: bool = bool(entry["fired"])

		if not fired and t <= 0.35:
			entry["fired"] = true
			var mat: StandardMaterial3D = ray_node.material_override as StandardMaterial3D
			if mat:
				mat.albedo_color = Color(1.0, 0.24, 0.42, 0.96)
				mat.emission = Color(1.0, 0.20, 0.45)
				mat.emission_energy_multiplier = 3.8
			ray_node.scale = Vector3(0.62, 0.62, 1.0)

			# Comprobar distancia del jugador a la línea del rayo
			var start_p: Vector3 = entry["start"] as Vector3
			var dir_p: Vector3 = entry["dir"] as Vector3
			var to_p: Vector3 = player_3d.global_position - start_p
			var proj: float = clampf(to_p.dot(dir_p), 0.0, 30.0)
			var closest: Vector3 = start_p + dir_p * proj
			if player_3d.global_position.distance_to(closest) <= 1.15 and dash_burst_timer <= 0.0:
				_on_player_hit_by_plasma_hazard("¡RAYO DEL SERAFÍN! (-%d HP)" % int(round(PLASMA_RAY_DAMAGE)), PLASMA_RAY_DAMAGE)

		if t <= 0.0:
			ray_node.queue_free()
			plasma_rays.remove_at(i)


func _spawn_plasma_pulse_ring() -> void:
	if hazard_root == null or serafin_core == null:
		return
	var ring: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.88
	torus.outer_radius = 1.06
	torus.rings = 40
	torus.ring_segments = 10
	ring.mesh = torus
	ring.position = Vector3(serafin_core.global_position.x, 0.28, serafin_core.global_position.z)
	ring.scale = Vector3(PULSE_RING_INITIAL_RADIUS, 1.0, PULSE_RING_INITIAL_RADIUS)

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.16, 0.34, 0.92)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.14, 0.36)
	mat.emission_energy_multiplier = 3.0
	ring.material_override = mat

	hazard_root.add_child(ring)
	pulse_rings.append({
		"node": ring,
		"radius": PULSE_RING_INITIAL_RADIUS,
		"hit_player": false
	})


func _spawn_plasma_lance_ray() -> void:
	if hazard_root == null or serafin_core == null or player_3d == null:
		return
	var start_p: Vector3 = serafin_core.global_position
	var target_p: Vector3 = player_3d.global_position + Vector3(0.0, 0.15, 0.0)
	var dir_p: Vector3 = (target_p - start_p).normalized()
	if dir_p.length_squared() < 0.01:
		dir_p = Vector3.BACK

	var length: float = 30.0
	var mid_pos: Vector3 = start_p + dir_p * (length * 0.5)
	var up_vec: Vector3 = Vector3.RIGHT if absf(dir_p.dot(Vector3.UP)) > 0.98 else Vector3.UP
	var ray: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.22
	cyl.bottom_radius = 0.22
	cyl.height = length
	ray.mesh = cyl

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.84, 0.28, 1.0, 0.55)
	mat.emission_enabled = true
	mat.emission = Color(0.78, 0.22, 1.0)
	mat.emission_energy_multiplier = 2.0
	ray.material_override = mat

	hazard_root.add_child(ray)
	ray.look_at_from_position(mid_pos, start_p + dir_p * length, up_vec)
	ray.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	ray.scale = Vector3(0.26, 0.26, 1.0)
	plasma_rays.append({
		"node": ray,
		"start": start_p,
		"dir": dir_p,
		"timer": 1.05,
		"fired": false
	})


func _on_player_hit_by_plasma_hazard(msg: String, dmg_amount: float = PULSE_RING_DAMAGE) -> void:
	if is_returning_to_2d or player_invuln_timer > 0.0:
		return
	player_invuln_timer = PLAYER_HIT_INVULN_DURATION
	player_hp_flash_timer = 0.24
	hit_vignette_alpha = 0.85
	camera_shake = maxf(camera_shake, 3.2)
	reality_timer = maxf(0.1, reality_timer - 0.6)
	damage_popup_text = msg
	damage_popup_color = Color(1.0, 0.26, 0.38, 1.0)
	damage_popup_timer = 0.85

	# Sincronización directa con la vida real de Rym en GameState
	var rem_hp: float = GameState.apply_external_player_damage(dmg_amount)
	player_hp_changed.emit(rem_hp, GameState.player_max_hp)
	_update_hud_elements()
	if rem_hp <= 0.001:
		GameState.pending_3d_death = true
		_begin_return_to_2d("RYM HA CAÍDO — SINCRONIZANDO CON EL PLANO 2D")


func _begin_return_to_2d(reason_text: String) -> void:
	if is_returning_to_2d:
		return
	is_returning_to_2d = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if status_banner_label:
		status_banner_label.text = reason_text
		status_banner_label.visible = true

	var target_2d_scene: String = GameState.get_return_2d_scene_path()
	var tw: Tween = create_tween()
	tw.tween_method(_set_exit_fracture, 0.0, 1.0, 0.30).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.finished.connect(func() -> void:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_tree().change_scene_to_file(target_2d_scene)
	)


func _build_corrupted_plasma_arena() -> void:
	if arena_root == null:
		return

	# 1. Suelo oscuro corrupto de Plasma + colisionador físico
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var floor_cyl: CylinderMesh = CylinderMesh.new()
	floor_cyl.top_radius = ARENA_RADIUS
	floor_cyl.bottom_radius = ARENA_RADIUS + 1.5
	floor_cyl.height = 1.0
	floor_cyl.radial_segments = 32
	floor_mesh_inst.mesh = floor_cyl
	floor_mesh_inst.position = Vector3(0.0, -0.5, 0.0)

	var floor_mat: StandardMaterial3D = StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.06, 0.03, 0.09, 1.0)
	floor_mat.roughness = 0.82
	floor_mat.metallic = 0.15
	floor_mesh_inst.material_override = floor_mat
	floor_body.add_child(floor_mesh_inst)

	var floor_col: CollisionShape3D = CollisionShape3D.new()
	var floor_shape: CylinderShape3D = CylinderShape3D.new()
	floor_shape.radius = ARENA_RADIUS + 1.0
	floor_shape.height = 1.0
	floor_col.shape = floor_shape
	floor_col.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_col)
	arena_root.add_child(floor_body)

	# 2. Grietas y líneas luminosas rojas y moradas sobre el suelo
	var red_crack_mat: StandardMaterial3D = _make_emissive_mat(Color(1.0, 0.14, 0.32, 0.95), 2.8)
	var purple_crack_mat: StandardMaterial3D = _make_emissive_mat(Color(0.72, 0.22, 1.0, 0.95), 2.4)

	for i in range(12):
		var ang: float = (TAU / 12.0) * float(i)
		var strip: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(0.16, 0.03, ARENA_RADIUS * 1.92)
		strip.mesh = box
		strip.position = Vector3(0.0, 0.02, 0.0)
		strip.rotation.y = ang
		strip.material_override = red_crack_mat if (i % 2 == 0) else purple_crack_mat
		arena_root.add_child(strip)

	# Anillos de energía concéntricos en el suelo
	for ring_r: float in [5.5, 11.5, 17.5, ARENA_RADIUS - 0.3]:
		var floor_ring: MeshInstance3D = MeshInstance3D.new()
		var t_mesh: TorusMesh = TorusMesh.new()
		t_mesh.inner_radius = ring_r - 0.10
		t_mesh.outer_radius = ring_r + 0.10
		t_mesh.rings = 48
		t_mesh.ring_segments = 6
		floor_ring.mesh = t_mesh
		floor_ring.position = Vector3(0.0, 0.03, 0.0)
		floor_ring.scale = Vector3(1.0, 0.15, 1.0)
		floor_ring.material_override = red_crack_mat if ring_r > 15.0 else purple_crack_mat
		arena_root.add_child(floor_ring)

	# 3. 8 Monolitos / Pilares flotantes corruptos alrededor de la arena
	var monolith_mat: StandardMaterial3D = StandardMaterial3D.new()
	monolith_mat.albedo_color = Color(0.11, 0.06, 0.16, 1.0)
	monolith_mat.roughness = 0.65

	for idx in range(8):
		var ang: float = (TAU / 8.0) * float(idx) + 0.38
		var dist: float = ARENA_RADIUS - 2.4
		var base_y: float = 3.8 + float(idx % 3) * 1.4
		var monolith: Node3D = Node3D.new()
		monolith.position = Vector3(cos(ang) * dist, base_y, sin(ang) * dist)
		monolith.rotation.y = -ang

		var pillar: MeshInstance3D = MeshInstance3D.new()
		var p_box: BoxMesh = BoxMesh.new()
		p_box.size = Vector3(1.8, 7.2, 1.8)
		pillar.mesh = p_box
		pillar.material_override = monolith_mat
		monolith.add_child(pillar)

		var rune: MeshInstance3D = MeshInstance3D.new()
		var r_box: BoxMesh = BoxMesh.new()
		r_box.size = Vector3(0.22, 5.8, 1.88)
		rune.mesh = r_box
		rune.material_override = red_crack_mat if (idx % 2 == 0) else purple_crack_mat
		monolith.add_child(rune)

		arena_root.add_child(monolith)
		floating_monoliths.append({
			"node": monolith,
			"base_y": base_y,
			"phase": float(idx) * 0.9
		})

	# 4. Fragmentos / brasas flotantes ascendentes de Plasma
	for idx in range(28):
		var ember: MeshInstance3D = MeshInstance3D.new()
		var e_box: BoxMesh = BoxMesh.new()
		e_box.size = Vector3(0.18, 0.42, 0.18)
		ember.mesh = e_box
		ember.material_override = red_crack_mat if (idx % 2 == 0) else purple_crack_mat
		var rad: float = randf_range(3.5, ARENA_RADIUS - 1.2)
		var ang: float = randf_range(0.0, TAU)
		var start_y: float = randf_range(0.6, 11.0)
		ember.position = Vector3(cos(ang) * rad, start_y, sin(ang) * rad)
		arena_root.add_child(ember)
		floating_embers.append({
			"node": ember,
			"speed": randf_range(0.8, 2.2),
			"rot_speed": randf_range(0.8, 2.6)
		})


func _instantiate_katana_glb_node() -> Node3D:
	if ResourceLoader.exists(KATANA_GLB_PATH):
		var packed: PackedScene = load(KATANA_GLB_PATH) as PackedScene
		if packed != null:
			var inst: Node3D = packed.instantiate() as Node3D
			if inst != null:
				return inst
	# Respaldo directo con GLTFDocument si el editor aún no generó el .import al enfocar ventana
	var abs_glb: String = ProjectSettings.globalize_path(KATANA_GLB_PATH)
	if FileAccess.file_exists(abs_glb):
		var doc: GLTFDocument = GLTFDocument.new()
		var state: GLTFState = GLTFState.new()
		if doc.append_from_file(abs_glb, state) == OK:
			var gen: Node = doc.generate_scene(state)
			if gen is Node3D:
				return gen as Node3D
	return null


func _apply_katana_3d_materials(root_node: Node) -> void:
	var mat_blade: StandardMaterial3D = StandardMaterial3D.new()
	mat_blade.albedo_color = Color(0.10, 0.09, 0.15, 1.0)
	mat_blade.metallic = 0.94
	mat_blade.roughness = 0.16
	mat_blade.emission_enabled = true
	mat_blade.emission = Color(0.42, 0.10, 0.72, 1.0)
	mat_blade.emission_energy_multiplier = 0.55

	var mat_iron: StandardMaterial3D = StandardMaterial3D.new()
	mat_iron.albedo_color = Color(0.07, 0.065, 0.085, 1.0)
	mat_iron.metallic = 0.88
	mat_iron.roughness = 0.26

	var mat_red_acc: StandardMaterial3D = StandardMaterial3D.new()
	mat_red_acc.albedo_color = Color(0.76, 0.05, 0.09, 1.0)
	mat_red_acc.metallic = 0.82
	mat_red_acc.roughness = 0.20
	mat_red_acc.emission_enabled = true
	mat_red_acc.emission = Color(0.50, 0.03, 0.06, 1.0)
	mat_red_acc.emission_energy_multiplier = 0.40

	var mat_ito_red: StandardMaterial3D = StandardMaterial3D.new()
	mat_ito_red.albedo_color = Color(0.68, 0.04, 0.07, 1.0)
	mat_ito_red.roughness = 0.60

	var mat_ito_blk: StandardMaterial3D = StandardMaterial3D.new()
	mat_ito_blk.albedo_color = Color(0.045, 0.045, 0.06, 1.0)
	mat_ito_blk.roughness = 0.58

	var mat_flame: Material = null
	if ResourceLoader.exists(KATANA_FLAME_SHADER_PATH):
		var sh: Shader = load(KATANA_FLAME_SHADER_PATH) as Shader
		if sh != null:
			var sm: ShaderMaterial = ShaderMaterial.new()
			sm.shader = sh
			mat_flame = sm
	if mat_flame == null:
		mat_flame = _make_emissive_mat(Color(0.84, 0.22, 1.0, 0.82), 2.4)

	var mat_core: StandardMaterial3D = _make_emissive_mat(Color(0.96, 0.80, 1.0, 1.0), 2.8)
	_assign_katana_materials_recursive(root_node, mat_blade, mat_iron, mat_red_acc, mat_ito_red, mat_ito_blk, mat_flame, mat_core)


func _assign_katana_materials_recursive(
	node: Node,
	m_blade: Material,
	m_iron: Material,
	m_racc: Material,
	m_ired: Material,
	m_iblk: Material,
	m_flame: Material,
	m_core: Material
) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		var n: String = mi.name
		if n.contains("Flames_Outer"):
			mi.material_override = m_flame
		elif n.contains("Flames_Core") or n.contains("Embers"):
			mi.material_override = m_core
		elif n.contains("Blade"):
			mi.material_override = m_blade
		elif n.contains("Ito_Red"):
			mi.material_override = m_ired
		elif n.contains("Ito_Black") or n.contains("Samegawa"):
			mi.material_override = m_iblk
		elif n.contains("Red") or n.contains("Habaki") or n.contains("Seppa") or n.contains("Menuki"):
			mi.material_override = m_racc
		else:
			mi.material_override = m_iron
	for ch: Node in node.get_children():
		_assign_katana_materials_recursive(ch, m_blade, m_iron, m_racc, m_ired, m_iblk, m_flame, m_core)


func _build_first_person_ksexuna() -> void:
	if weapon_pivot == null:
		return

	# Limpiar cualquier malla previa en el pivote de mano
	for child: Node in weapon_pivot.get_children():
		child.queue_free()

	# Modelo 3D real de K-Setsúna (res://assets/models/katana/katana_purpura.glb)
	# Sustituye por completo al sable procedural de neón anterior
	katana_holder = Node3D.new()
	katana_holder.name = "KSetunaKatana3D"
	katana_holder.position = KATANA_FPS_OFFSET
	katana_holder.rotation_degrees = KATANA_FPS_LOCAL_ROT_DEG
	katana_holder.scale = KATANA_FPS_SCALE
	weapon_pivot.add_child(katana_holder)

	var katana_inst: Node3D = _instantiate_katana_glb_node()
	if katana_inst != null:
		katana_inst.name = "KatanaPurpuraModel"
		_apply_katana_3d_materials(katana_inst)
		katana_holder.add_child(katana_inst)

	# Luz cercana sutil para realzar el metal oscuro, la tsuba carmesí y las llamas púrpura en primera persona
	katana_flame_light = OmniLight3D.new()
	katana_flame_light.name = "KatanaFlameLight"
	katana_flame_light.position = Vector3(-0.08, 0.38, 0.16)
	katana_flame_light.light_color = Color(0.84, 0.26, 1.0, 1.0)
	katana_flame_light.light_energy = 1.65
	katana_flame_light.omni_range = 2.2
	weapon_pivot.add_child(katana_flame_light)

	# Arco energético de corte visible durante el tajo
	slash_arc_mesh = MeshInstance3D.new()
	var arc_t: TorusMesh = TorusMesh.new()
	arc_t.inner_radius = 0.42
	arc_t.outer_radius = 0.56
	arc_t.rings = 18
	arc_t.ring_segments = 6
	slash_arc_mesh.mesh = arc_t
	slash_arc_mesh.position = Vector3(-0.35, 0.16, -0.35)
	slash_arc_mesh.scale = Vector3(1.5, 0.18, 0.55)
	slash_arc_mesh.material_override = _make_emissive_mat(Color(0.86, 0.28, 1.0, 0.88), 3.2)
	slash_arc_mesh.visible = false
	weapon_pivot.add_child(slash_arc_mesh)


func _build_serafin_core_target() -> void:
	if serafin_core == null:
		return

	serafin_core.position.y = SERAFIN_FLOAT_BASE_Y

	# Area3D + CollisionShape3D ampliados proporcionalmente para registrar bien los cortes frente a la escala ×3.0
	serafin_hurtbox_area = Area3D.new()
	serafin_hurtbox_area.name = "SerafinHurtbox3D"
	serafin_hurtbox_area.monitoring = true
	serafin_hurtbox_area.monitorable = true
	var hurt_col: CollisionShape3D = CollisionShape3D.new()
	var hurt_shape: CapsuleShape3D = CapsuleShape3D.new()
	hurt_shape.radius = 4.5
	hurt_shape.height = 10.2
	hurt_col.shape = hurt_shape
	hurt_col.position = Vector3(0.0, -0.6, 0.0)
	serafin_hurtbox_area.add_child(hurt_col)
	serafin_core.add_child(serafin_hurtbox_area)

	# Modelo 3D cósmico de El Serafín escalado ×3.0 (sin esfera roja placeholder)
	var glb_loaded: bool = false
	var serafin_glb_path: String = "res://assets/models/serafin_cosmico.glb"
	if ResourceLoader.exists(serafin_glb_path):
		var glb_scene: PackedScene = load(serafin_glb_path) as PackedScene
		if glb_scene != null:
			var visual_root: Node3D = Node3D.new()
			visual_root.name = "SerafinCosmico3D"
			visual_root.set_script(load("res://scripts/serafin_cosmico_3d.gd"))
			visual_root.set("enable_orbit_camera", false)
			var glb_model: Node3D = glb_scene.instantiate() as Node3D
			if glb_model != null:
				glb_model.name = "SerafinModel"
				visual_root.add_child(glb_model)
				visual_root.scale = Vector3.ONE * SERAFIN_MODEL_SCALE
				visual_root.position = Vector3(0.0, -1.56 * SERAFIN_MODEL_SCALE, 0.0)
				serafin_core.add_child(visual_root)
				glb_loaded = true

	# Silueta espectral fallback únicamente si el GLB no estuviera cargado (sin esfera roja sólida)
	if not glb_loaded:
		var wing_mat: StandardMaterial3D = _make_emissive_mat(Color(0.68, 0.22, 1.0, 0.58), 2.1)
		var wing_configs: Array[Dictionary] = [
			{"pos": Vector3(-2.6, 1.3, -0.4) * SERAFIN_MODEL_SCALE, "rot": Vector3(0.0, 0.25, 0.42)},
			{"pos": Vector3(2.6, 1.3, -0.4) * SERAFIN_MODEL_SCALE, "rot": Vector3(0.0, -0.25, -0.42)},
			{"pos": Vector3(-3.1, 0.1, -0.6) * SERAFIN_MODEL_SCALE, "rot": Vector3(0.0, 0.18, 0.08)},
			{"pos": Vector3(3.1, 0.1, -0.6) * SERAFIN_MODEL_SCALE, "rot": Vector3(0.0, -0.18, -0.08)},
			{"pos": Vector3(-2.3, -1.1, -0.5) * SERAFIN_MODEL_SCALE, "rot": Vector3(0.0, 0.20, -0.35)},
			{"pos": Vector3(2.3, -1.1, -0.5) * SERAFIN_MODEL_SCALE, "rot": Vector3(0.0, -0.20, 0.35)}
		]
		for cfg: Dictionary in wing_configs:
			var wing: MeshInstance3D = MeshInstance3D.new()
			var w_box: BoxMesh = BoxMesh.new()
			w_box.size = Vector3(2.6, 0.42, 0.14) * SERAFIN_MODEL_SCALE
			wing.mesh = w_box
			wing.position = cfg["pos"] as Vector3
			wing.rotation = cfg["rot"] as Vector3
			wing.material_override = wing_mat
			serafin_core.add_child(wing)

		for idx in range(2):
			var ring: MeshInstance3D = MeshInstance3D.new()
			var r_torus: TorusMesh = TorusMesh.new()
			r_torus.inner_radius = (1.85 + float(idx) * 0.45) * SERAFIN_MODEL_SCALE
			r_torus.outer_radius = (1.98 + float(idx) * 0.45) * SERAFIN_MODEL_SCALE
			r_torus.rings = 32
			r_torus.ring_segments = 8
			ring.mesh = r_torus
			ring.material_override = _make_emissive_mat(
				Color(1.0, 0.24, 0.42, 0.85) if idx == 0 else Color(0.76, 0.32, 1.0, 0.85),
				2.6
			)
			serafin_core.add_child(ring)
			core_rings.append(ring)

	core_light = OmniLight3D.new()
	core_light.light_color = Color(0.88, 0.32, 1.0, 1.0)
	core_light.light_energy = 5.2
	core_light.omni_range = 32.0
	serafin_core.add_child(core_light)


func _animate_arena_environment(delta: float) -> void:
	for m_info: Dictionary in floating_monoliths:
		var node: Node3D = m_info["node"] as Node3D
		if is_instance_valid(node):
			node.position.y = float(m_info["base_y"]) + sin(elapsed_time * 1.4 + float(m_info["phase"])) * 0.55

	for e_info: Dictionary in floating_embers:
		var node: Node3D = e_info["node"] as Node3D
		if is_instance_valid(node):
			node.position.y += float(e_info["speed"]) * delta
			node.rotate_y(float(e_info["rot_speed"]) * delta)
			if node.position.y > 12.0:
				node.position.y = 0.4


func _animate_serafin_core(delta: float) -> void:
	if serafin_core == null:
		return
	serafin_core.position.y = SERAFIN_FLOAT_BASE_Y + sin(elapsed_time * 2.1) * 0.45
	serafin_core.position.x = sin(elapsed_time * 0.85) * 2.2

	if core_rings.size() >= 2:
		core_rings[0].rotate_x(1.6 * delta)
		core_rings[0].rotate_y(0.9 * delta)
		core_rings[1].rotate_z(-1.9 * delta)
		core_rings[1].rotate_x(0.8 * delta)

	if core_light != null:
		if core_hit_flash > 0.0:
			core_light.light_color = Color(0.55, 0.98, 1.0, 1.0)
			core_light.light_energy = 8.4
		else:
			var pulse: float = 0.5 + 0.5 * sin(elapsed_time * 4.5)
			core_light.light_color = Color(0.88, 0.28 + 0.10 * pulse, 1.0, 1.0)
			core_light.light_energy = 4.6 + pulse * 1.4


func _build_3d_hud() -> void:
	if hud_3d == null:
		return

	# Panel superior con temporizador de 15.0 s y barra de estabilidad del Núcleo
	var top_panel: ColorRect = ColorRect.new()
	top_panel.offset_left = 340.0
	top_panel.offset_top = 14.0
	top_panel.offset_right = 940.0
	top_panel.offset_bottom = 112.0
	top_panel.color = Color(0.05, 0.02, 0.10, 0.84)
	top_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_3d.add_child(top_panel)

	var title: Label = Label.new()
	title.offset_left = 12.0
	title.offset_top = 6.0
	title.offset_right = 588.0
	title.offset_bottom = 26.0
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", Color(1.0, 0.36, 0.58, 1.0))
	title.text = "[ PODER PROHIBIDO — ALTERACIÓN DE REALIDAD 3D ]"
	top_panel.add_child(title)

	timer_label = Label.new()
	timer_label.offset_left = 18.0
	timer_label.offset_top = 28.0
	timer_label.offset_right = 582.0
	timer_label.offset_bottom = 46.0
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer_label.add_theme_font_size_override("font_size", 12)
	timer_label.add_theme_color_override("font_color", Color(0.92, 0.86, 1.0, 1.0))
	timer_label.text = "ESTABILIDAD DE REALIDAD: 15.0 s"
	top_panel.add_child(timer_label)

	var timer_back: ColorRect = ColorRect.new()
	timer_back.offset_left = 40.0
	timer_back.offset_top = 48.0
	timer_back.offset_right = 560.0
	timer_back.offset_bottom = 58.0
	timer_back.color = Color(0.16, 0.08, 0.22, 1.0)
	top_panel.add_child(timer_back)

	timer_fill = ColorRect.new()
	timer_fill.offset_left = 40.0
	timer_fill.offset_top = 48.0
	timer_fill.offset_right = 560.0
	timer_fill.offset_bottom = 58.0
	timer_fill.color = Color(0.76, 0.28, 1.0, 1.0)
	top_panel.add_child(timer_fill)

	core_hp_label = Label.new()
	core_hp_label.offset_left = 18.0
	core_hp_label.offset_top = 64.0
	core_hp_label.offset_right = 582.0
	core_hp_label.offset_bottom = 82.0
	core_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	core_hp_label.add_theme_font_size_override("font_size", 12)
	core_hp_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.80, 1.0))
	core_hp_label.text = "NÚCLEO DE PLASMA (SERAFÍN): 180 / 180 HP"
	top_panel.add_child(core_hp_label)

	var hp_back: ColorRect = ColorRect.new()
	hp_back.offset_left = 40.0
	hp_back.offset_top = 84.0
	hp_back.offset_right = 560.0
	hp_back.offset_bottom = 94.0
	hp_back.color = Color(0.20, 0.06, 0.12, 1.0)
	top_panel.add_child(hp_back)

	core_hp_fill = ColorRect.new()
	core_hp_fill.offset_left = 40.0
	core_hp_fill.offset_top = 84.0
	core_hp_fill.offset_right = 560.0
	core_hp_fill.offset_bottom = 94.0
	core_hp_fill.color = Color(1.0, 0.18, 0.38, 1.0)
	top_panel.add_child(core_hp_fill)

	# Banner central al salir/destruir núcleo
	status_banner_label = Label.new()
	status_banner_label.offset_left = 240.0
	status_banner_label.offset_top = 310.0
	status_banner_label.offset_right = 1040.0
	status_banner_label.offset_bottom = 360.0
	status_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_banner_label.add_theme_font_size_override("font_size", 22)
	status_banner_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.96, 1.0))
	status_banner_label.visible = false
	hud_3d.add_child(status_banner_label)

	# Barra de vida real de Rym en la parte inferior de la pantalla (sincronizada con la partida actual)
	var bottom_hp_panel: ColorRect = ColorRect.new()
	bottom_hp_panel.name = "BottomPlayerHPPanel"
	bottom_hp_panel.offset_left = 410.0
	bottom_hp_panel.offset_top = 632.0
	bottom_hp_panel.offset_right = 870.0
	bottom_hp_panel.offset_bottom = 680.0
	bottom_hp_panel.color = Color(0.05, 0.02, 0.10, 0.88)
	bottom_hp_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_3d.add_child(bottom_hp_panel)

	var bottom_hp_border: ColorRect = ColorRect.new()
	bottom_hp_border.offset_top = 0.0
	bottom_hp_border.offset_right = 460.0
	bottom_hp_border.offset_bottom = 2.0
	bottom_hp_border.color = Color(0.95, 0.22, 0.38, 0.92)
	bottom_hp_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_hp_panel.add_child(bottom_hp_border)

	player_hp_label = Label.new()
	player_hp_label.offset_left = 14.0
	player_hp_label.offset_top = 4.0
	player_hp_label.offset_right = 446.0
	player_hp_label.offset_bottom = 22.0
	player_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	player_hp_label.add_theme_font_size_override("font_size", 12)
	player_hp_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.92, 1.0))
	player_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_hp_panel.add_child(player_hp_label)

	var p_hp_back: ColorRect = ColorRect.new()
	p_hp_back.offset_left = 20.0
	p_hp_back.offset_top = 26.0
	p_hp_back.offset_right = 440.0
	p_hp_back.offset_bottom = 40.0
	p_hp_back.color = Color(0.20, 0.06, 0.12, 1.0)
	p_hp_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_hp_panel.add_child(p_hp_back)

	player_hp_fill = ColorRect.new()
	player_hp_fill.offset_left = 20.0
	player_hp_fill.offset_top = 26.0
	player_hp_fill.offset_right = 440.0
	player_hp_fill.offset_bottom = 40.0
	player_hp_fill.color = Color(0.94, 0.16, 0.32, 1.0)
	player_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_hp_panel.add_child(player_hp_fill)

	# Controles inferiores (dinámico Teclado/Ratón vs. Mando conectado)
	controls_label = Label.new()
	controls_label.offset_left = 16.0
	controls_label.offset_top = 686.0
	controls_label.offset_right = 1264.0
	controls_label.offset_bottom = 714.0
	controls_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls_label.add_theme_font_size_override("font_size", 12)
	controls_label.add_theme_color_override("font_color", Color(0.84, 0.78, 0.95, 0.92))
	hud_3d.add_child(controls_label)
	_refresh_bottom_controls_help()

	# Capa de dibujo personalizado: retícula, viñeta de impacto y fractura de entrada/salida
	overlay_canvas = Control.new()
	overlay_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_canvas.draw.connect(_on_overlay_canvas_draw)
	hud_3d.add_child(overlay_canvas)


func _refresh_bottom_controls_help() -> void:
	if controls_label == null:
		return
	var dmg_int: int = int(round(_get_rym_real_damage()))
	if Input.get_connected_joypads().size() > 0:
		controls_label.text = "[WASD / Stick Izq] Mover  |  [Ratón / Stick Der] Cámara  |  [Espacio / A] Salto·Dash  |  [Clic Izq / X·RB] Corte K-Setsúna (%d Daño)  |  [ESC / B·Start] Salir al 2D" % dmg_int
	else:
		controls_label.text = "[WASD] Mover  |  [Ratón] Rotar Cámara  |  [Espacio] Salto / Dash  |  [Clic Izq] Corte K-Setsúna (%d Daño)  |  [ESC] Regresar al 2D" % dmg_int


func _update_hud_elements() -> void:
	_refresh_bottom_controls_help()
	if timer_label:
		timer_label.text = "ESTABILIDAD DE REALIDAD: %.1f s" % reality_timer
	if timer_fill:
		timer_fill.size.x = 520.0 * clampf(reality_timer / REALITY_DURATION, 0.0, 1.0)
	if core_hp_label:
		core_hp_label.text = "NÚCLEO DE PLASMA (SERAFÍN): %d / %d HP" % [int(ceil(core_hp)), int(round(CORE_MAX_HP))]
	if core_hp_fill:
		core_hp_fill.size.x = 520.0 * clampf(core_hp / CORE_MAX_HP, 0.0, 1.0)
	var rym_max_hp: float = maxf(1.0, GameState.player_max_hp)
	var rym_cur_hp: float = clampf(GameState.player_hp, 0.0, rym_max_hp)
	if player_hp_label:
		player_hp_label.text = "VIDA DE RYM: %d / %d HP  (SINCRONIZADA)" % [int(ceil(rym_cur_hp)), int(round(rym_max_hp))]
	if player_hp_fill:
		player_hp_fill.size.x = 420.0 * clampf(rym_cur_hp / rym_max_hp, 0.0, 1.0)
		player_hp_fill.color = Color(1.0, 0.56, 0.64, 1.0) if player_hp_flash_timer > 0.0 else Color(0.94, 0.16, 0.32, 1.0)
	if overlay_canvas:
		overlay_canvas.queue_redraw()


func _on_overlay_canvas_draw() -> void:
	if overlay_canvas == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var center: Vector2 = vp * 0.5

	# 1. Retícula central primera persona
	var r_col: Color = Color(0.42, 0.96, 1.0, 0.95) if crosshair_hit_timer > 0.0 else Color(0.96, 0.86, 1.0, 0.78)
	var gap: float = 5.0 if crosshair_hit_timer <= 0.0 else 9.0
	var arm: float = 8.0
	overlay_canvas.draw_line(center + Vector2(-gap - arm, 0.0), center + Vector2(-gap, 0.0), r_col, 2.0)
	overlay_canvas.draw_line(center + Vector2(gap, 0.0), center + Vector2(gap + arm, 0.0), r_col, 2.0)
	overlay_canvas.draw_line(center + Vector2(0.0, -gap - arm), center + Vector2(0.0, -gap), r_col, 2.0)
	overlay_canvas.draw_line(center + Vector2(0.0, gap), center + Vector2(0.0, gap + arm), r_col, 2.0)
	overlay_canvas.draw_circle(center, 2.0, r_col)

	# 2. Popup de daño o aviso de impacto sobre la retícula
	var font: Font = ThemeDB.fallback_font
	if font and damage_popup_timer > 0.0 and not damage_popup_text.is_empty():
		var col: Color = damage_popup_color
		col.a = clampf(damage_popup_timer * 2.0, 0.0, 1.0)
		overlay_canvas.draw_string(
			font,
			Vector2(center.x - 180.0, center.y - 34.0),
			damage_popup_text,
			HORIZONTAL_ALIGNMENT_CENTER,
			360.0,
			15,
			col
		)

	# 3. Viñeta roja al recibir pulso o rayo de plasma
	if hit_vignette_alpha > 0.01:
		var edge_col: Color = Color(1.0, 0.12, 0.28, hit_vignette_alpha * 0.35)
		overlay_canvas.draw_rect(Rect2(Vector2.ZERO, Vector2(vp.x, 42.0)), edge_col)
		overlay_canvas.draw_rect(Rect2(Vector2(0.0, vp.y - 42.0), Vector2(vp.x, 42.0)), edge_col)
		overlay_canvas.draw_rect(Rect2(Vector2.ZERO, Vector2(42.0, vp.y)), edge_col)
		overlay_canvas.draw_rect(Rect2(Vector2(vp.x - 42.0, 0.0), Vector2(42.0, vp.y)), edge_col)

	# 4. Fractura de pantalla al entrar o regresar al plano 2D
	var frac: float = maxf(entry_fracture, exit_fracture)
	if frac > 0.01:
		overlay_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.05, 0.01, 0.10, frac * 0.92))
		var angles: Array[float] = [-2.7, -1.9, -1.0, -0.25, 0.5, 1.35, 2.2, 2.95]
		var reach: float = vp.length() * 0.62 * frac
		for idx in range(angles.size()):
			var d: Vector2 = Vector2.from_angle(angles[idx])
			var c: Color = Color(1.0, 0.20, 0.42, frac) if (idx % 2 == 0) else Color(0.75, 0.28, 1.0, frac)
			overlay_canvas.draw_line(center, center + d * reach, c, 2.0 + frac * 5.0)


func _make_emissive_mat(col: Color, energy: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if col.a < 0.99:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = Color(col.r, col.g, col.b, 1.0)
	mat.emission_energy_multiplier = energy
	return mat

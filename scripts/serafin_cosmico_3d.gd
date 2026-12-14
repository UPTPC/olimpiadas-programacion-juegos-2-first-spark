@tool
extends Node3D

@export var enable_orbit_camera: bool = true
@export var transparent_for_2d: bool = false
@export var animation_speed: float = 1.0

var _yaw: float = 0.24
var _pitch: float = -0.04
var _distance: float = 5.65
var _dragging: bool = false

var _mat_wing: Material
var _mat_nebula: Material
var _mat_cyan: Material
var _mat_tendril: Material
var _mat_core: Material
var _mat_armor: Material
var _mat_crown: Material
var _mat_orb: Material
var _mat_mag: Material
var _mat_ember: Material


func _ready() -> void:
	_build_materials()
	var model := get_node_or_null("SerafinModel")
	if model:
		_apply_materials_recursive(model)
		_play_idle_animation(model)

	if transparent_for_2d:
		_yaw = 0.0
		var env_node := get_node_or_null("WorldEnvironment")
		if env_node:
			env_node.queue_free()

	_update_camera()


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not enable_orbit_camera:
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_distance = clampf(_distance - 0.35, 2.2, 10.0)
			_update_camera()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_distance = clampf(_distance + 0.35, 2.2, 10.0)
			_update_camera()
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_yaw -= mm.relative.x * 0.008
		_pitch = clampf(_pitch - mm.relative.y * 0.006, -0.65, 0.55)
		_update_camera()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not enable_orbit_camera:
		return
	var turn := 0.0
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		turn -= 1.2
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		turn += 1.2
	if absf(turn) > 0.01:
		_yaw += turn * delta
		_update_camera()


func _update_camera() -> void:
	var cam := get_node_or_null("Camera3D") as Camera3D
	if not cam:
		return
	var target := Vector3(0.0, 1.56, 0.0)
	var offset := Vector3(
		sin(_yaw) * cos(_pitch),
		-sin(_pitch),
		cos(_yaw) * cos(_pitch)
	) * _distance
	cam.global_position = target + offset
	cam.look_at(target, Vector3.UP)


## Carga segura de shaders cósmicos: si el archivo no existe devuelve null (se usa fallback StandardMaterial3D emisivo).
func _load_cosmic_shader(path: String) -> Shader:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Shader


## Fallback visual cósmico emisivo cuando falta el shader.
func _make_fallback_emissive_mat(albedo: Color, emission: Color, em: float, alpha: float = 1.0, met: float = 0.2, rough: float = 0.3) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = Color(albedo.r, albedo.g, albedo.b, alpha)
	m.emission_enabled = true
	m.emission = emission
	m.emission_energy_multiplier = em
	m.metallic = met
	m.roughness = rough
	m.rim_enabled = true
	m.rim = 0.85
	m.rim_tint = 0.5
	if alpha < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _make_fresnel_mat(core: Color, mid: Color, edge: Color, em: float, fp: float = 1.6, met: float = 0.2, rough: float = 0.24) -> Material:
	var sh: Shader = _load_cosmic_shader("res://shaders/cosmic_fresnel_energy.gdshader")
	if sh == null:
		return _make_fallback_emissive_mat(mid, edge.lerp(core, 0.35), maxf(0.6, em * 0.8), 1.0, met, rough)
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("core_color", core)
	sm.set_shader_parameter("mid_color", mid)
	sm.set_shader_parameter("edge_color", edge)
	sm.set_shader_parameter("emission_power", em)
	sm.set_shader_parameter("fresnel_power", fp)
	sm.set_shader_parameter("metallic_val", met)
	sm.set_shader_parameter("roughness_val", rough)
	return sm


func _build_materials() -> void:
	var wing_sh: Shader = _load_cosmic_shader("res://shaders/cosmic_wing_plasma.gdshader")
	if wing_sh != null:
		var wing_sm: ShaderMaterial = ShaderMaterial.new()
		wing_sm.shader = wing_sh
		_mat_wing = wing_sm
	else:
		_mat_wing = _make_fallback_emissive_mat(Color(0.55, 0.22, 1.0), Color(0.40, 0.85, 1.0), 1.6, 0.72, 0.0, 0.2)

	var neb_sh: Shader = _load_cosmic_shader("res://shaders/cosmic_nebula_disc.gdshader")
	if neb_sh != null:
		var neb_sm: ShaderMaterial = ShaderMaterial.new()
		neb_sm.shader = neb_sh
		_mat_nebula = neb_sm
	else:
		_mat_nebula = _make_fallback_emissive_mat(Color(0.30, 0.08, 0.60), Color(0.80, 0.30, 1.0), 1.4, 0.55, 0.0, 0.5)

	_mat_core = _make_fresnel_mat(
		Color(0.05, 0.01, 0.13),
		Color(0.14, 0.02, 0.34),
		Color(0.45, 0.08, 0.85),
		0.45, 1.8, 0.25, 0.30
	)
	_mat_tendril = _make_fresnel_mat(
		Color(0.66, 0.86, 1.00),
		Color(0.76, 0.16, 1.00),
		Color(0.08, 0.008, 0.20),
		1.05, 1.4, 0.15, 0.18
	)
	_mat_armor = _make_fresnel_mat(
		Color(0.62, 0.56, 0.82),
		Color(0.26, 0.14, 0.44),
		Color(0.08, 0.03, 0.18),
		0.55, 1.8, 0.90, 0.18
	)
	_mat_crown = _make_fresnel_mat(
		Color(0.82, 0.92, 1.00),
		Color(0.76, 0.28, 1.00),
		Color(0.28, 0.05, 0.56),
		1.8, 1.5, 0.78, 0.16
	)
	_mat_cyan = _make_fresnel_mat(
		Color(0.88, 1.00, 1.00),
		Color(0.10, 0.82, 1.00),
		Color(0.62, 0.12, 1.00),
		2.4, 1.5, 0.05, 0.08
	)
	_mat_orb = _make_fresnel_mat(
		Color(1.00, 0.98, 1.00),
		Color(0.88, 0.42, 1.00),
		Color(0.45, 0.06, 0.92),
		3.4, 1.4, 0.0, 0.08
	)
	_mat_mag = _make_fresnel_mat(
		Color(1.00, 0.82, 0.98),
		Color(0.92, 0.18, 0.90),
		Color(0.42, 0.03, 0.65),
		2.2, 1.5, 0.05, 0.12
	)
	_mat_ember = _make_fresnel_mat(
		Color(1.00, 0.92, 0.72),
		Color(1.00, 0.58, 0.28),
		Color(0.85, 0.22, 0.45),
		3.0, 1.4, 0.0, 0.10
	)


func _pick_material_for_name(n: String) -> Material:
	if n.contains("NebulaDisc"):
		return _mat_nebula
	if n.contains("Embers_Gold"):
		return _mat_ember
	if n.contains("OrbStar") or n.contains("Spinal_Cores") or n.contains("VortexCore") or n.contains("LowerCrystal") or n.contains("Spiral_Base") or (n.contains("VortexSwirls") and not n.contains("Mag") and not n.contains("Cyan")):
		return _mat_orb
	if n.contains("ThreadsMag") or n.contains("OrbDust") or n.contains("Sparks_Magenta") or n.contains("VortexSwirls_Mag") or n.contains("UpperGem"):
		return _mat_mag
	if n.contains("Cyan") or n.contains("Veins") or n.contains("Conduits") or n.contains("Runes") or n.contains("Rim_Top") or n.contains("Rim_Bot") or (n.contains("Spiral") and not n.contains("Base")):
		return _mat_cyan
	if n == "Halo_Crown" or n.begins_with("Halo_Crown_Curve"):
		return _mat_crown
	if n.contains("StrutArmor") or n.contains("OrbBezel") or n.contains("Spinal_Armor") or n.contains("BioArmor") or n.contains("BeakPlate") or n.begins_with("Halo_Ring") or n.begins_with("Head_Horns") or n.begins_with("Staff_"):
		return _mat_armor
	if n.begins_with("Wings_"):
		return _mat_wing
	if n.contains("Body_Core") or n.begins_with("Head_Mask"):
		return _mat_core
	return _mat_tendril


func _apply_materials_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.material_override = _pick_material_for_name(mi.name)
	for child in node.get_children():
		_apply_materials_recursive(child)


func _play_idle_animation(root_node: Node) -> void:
	var ap := _find_anim_player(root_node)
	if not ap:
		return
	ap.speed_scale = animation_speed
	var list := ap.get_animation_list()
	var target_anim := ""
	for anim_name in list:
		if anim_name != "RESET":
			var anim := ap.get_animation(anim_name)
			if anim:
				anim.loop_mode = Animation.LOOP_LINEAR
			if anim_name == "CosmicFloat_Idle" or target_anim == "":
				target_anim = anim_name
	if target_anim != "":
		ap.play(target_anim)


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_anim_player(child)
		if found:
			return found
	return null

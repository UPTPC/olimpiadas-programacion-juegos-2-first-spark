extends CharacterBody2D
class_name ElSerafin

## Jefe Final — El Serafín (Piso 4: Plasma)
## Etapa inicial (Fase 1 Base / Trono):
## - Permanece sentado en el trono al fondo de la sala con apariencia base/corriente leve.
## - Estado actual: presencia pasiva sin atacar ni recibir daño ni ejecutar ataques/fases avanzadas todavía.
## - Estructura de nodos, señales, fases y métodos base preparada para implementar el combate en fases futuras.

signal phase_changed(new_phase: Phase)
signal boss_defeated(boss: ElSerafin)
signal exceptional_variant_activated(boss: ElSerafin, mult: float)
signal boss_summoned(summoned_boss: Node2D, scale_mult: float)

enum Phase {
	FASE_1_TRONO,
	FASE_2_DESPERTAR,
	FASE_3_PLASMA
}

const EXCEPTIONAL_X3_CHANCE: float = 0.000125 # 0.0125% de probabilidad de El Serafín con habilidades x3 e invocaciones x3
const EXCEPTIONAL_SCALE_MULT: float = 3.0
const GUARDIAN_PISO1_SCENE: PackedScene = preload("res://scenes/guardian_piso1.tscn")
const TULPA_PISO2_SCENE: PackedScene = preload("res://scenes/jefe_piso2_tulpa.tscn")
const JEFE_PISO3_AIRE_SCENE: PackedScene = preload("res://scenes/jefe_piso3_aire.tscn")
const REY_GOLEM_DUMMY_SCENE: PackedScene = preload("res://scenes/rey_golem_dummy.tscn")
const SERAFIN_3D_SCRIPT: GDScript = preload("res://scripts/serafin_cosmico_3d.gd")
const SERAFIN_3D_MODEL_PATH: String = "res://assets/models/serafin_cosmico.glb"
const SERAFIN_3D_VIEW_SIZE: Vector2i = Vector2i(360, 400)
const SERAFIN_3D_VIEW_OFFSET: Vector2 = Vector2(-180.0, -300.0)

@export_group("Identidad y Estadísticas Base (Preparadas para Fases Futuras)")
@export var entity_rank: String = "Final boss"
@export var boss_name: String = "EL SERAFÍN"
@export var max_health: float = 1000.0
@export var current_phase: Phase = Phase.FASE_1_TRONO
@export var base_ability_damage: float = 12.0
@export var base_ability_cooldown: float = 2.4
@export var force_exceptional_x3: bool = false

@export_group("Estado de Combate (Fase 1 Pasiva)")
@export var is_combat_active: bool = false
@export var can_attack: bool = false
@export var can_receive_damage: bool = false
@export var is_seated_on_throne: bool = true

var current_health: float = 1000.0
var is_exceptional_x3: bool = false
var ability_scale_multiplier: float = 1.0
var effective_ability_damage: float = 12.0
var effective_ability_cooldown: float = 2.4
var summoned_bosses: Array[Node2D] = []
var facing_direction: Vector2 = Vector2.DOWN
var facing_dir: Vector2 = Vector2.DOWN
var idle_time: float = 0.0
var serafin_3d_container: SubViewportContainer = null

@onready var throne_visual: Node2D = $ThroneVisual
@onready var body_visual: Node2D = $BodyVisual
@onready var wings_left: Polygon2D = $BodyVisual/WingsLeft
@onready var wings_right: Polygon2D = $BodyVisual/WingsRight
@onready var halo_poly: Polygon2D = $BodyVisual/Halo
@onready var core_emblem: Polygon2D = $BodyVisual/CoreEmblem


func _ready() -> void:
	add_to_group("boss")
	add_to_group("final_boss")
	add_to_group("rank_final_boss")
	current_health = max_health
	effective_ability_damage = base_ability_damage
	effective_ability_cooldown = base_ability_cooldown
	velocity = Vector2.ZERO

	# Variante excepcional de El Serafín: 0.0125% de probabilidad de aparecer con habilidades x3 e invocaciones x3
	if force_exceptional_x3 or randf() < EXCEPTIONAL_X3_CHANCE:
		_activate_exceptional_x3_variant()

	# En esta etapa inicial (Fase 1 en el trono) NO entra al grupo "enemies" para que
	# las habilidades de área/básicos de Rym no lo dañen ni lo detecten como objetivo hostil.
	if is_combat_active:
		add_to_group("enemies")

	_setup_serafin_3d_visual()


## Integra el modelo 3D cósmico (serafin_cosmico.glb + serafin_cosmico_3d.gd) mediante un SubViewport 3D transparente
## sobre el trono 2D. Es solo visual: conserva el estado pasivo de FASE_1_TRONO (sin ataques ni daño) y la variante x3.
## Si el modelo no está importado, mantiene la silueta 2D original como fallback.
func _setup_serafin_3d_visual() -> void:
	if serafin_3d_container != null:
		return
	if not ResourceLoader.exists(SERAFIN_3D_MODEL_PATH):
		return
	var packed: PackedScene = load(SERAFIN_3D_MODEL_PATH) as PackedScene
	if packed == null:
		return

	var container: SubViewportContainer = SubViewportContainer.new()
	container.name = "Serafin3DView"
	container.stretch = true
	container.size = Vector2(SERAFIN_3D_VIEW_SIZE)
	container.position = SERAFIN_3D_VIEW_OFFSET
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var vp: SubViewport = SubViewport.new()
	vp.name = "Serafin3DViewport"
	vp.size = SERAFIN_3D_VIEW_SIZE
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS

	var root3d: Node3D = Node3D.new()
	root3d.name = "SerafinCosmico3D"
	root3d.set_script(SERAFIN_3D_SCRIPT)
	root3d.set("enable_orbit_camera", false)
	root3d.set("transparent_for_2d", true)

	var model: Node = packed.instantiate()
	model.name = "SerafinModel"
	root3d.add_child(model)

	var cam: Camera3D = Camera3D.new()
	cam.name = "Camera3D"
	cam.fov = 52.0
	cam.current = true
	root3d.add_child(cam)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.light_color = Color(0.92, 0.80, 1.0)
	sun.light_energy = 1.35
	sun.rotation_degrees = Vector3(-35.0, 25.0, 0.0)
	root3d.add_child(sun)

	var fill_light: OmniLight3D = OmniLight3D.new()
	fill_light.position = Vector3(0.0, 1.8, 3.2)
	fill_light.light_color = Color(0.75, 0.55, 1.0)
	fill_light.light_energy = 1.6
	fill_light.omni_range = 10.0
	root3d.add_child(fill_light)

	vp.add_child(root3d)
	container.add_child(vp)
	add_child(container)
	if body_visual != null:
		move_child(container, body_visual.get_index() + 1)
		body_visual.visible = false
	if is_exceptional_x3:
		container.modulate = Color(1.35, 1.05, 0.55, 1.0)
	serafin_3d_container = container


func _activate_exceptional_x3_variant() -> void:
	if is_exceptional_x3:
		return
	is_exceptional_x3 = true
	if serafin_3d_container != null:
		serafin_3d_container.modulate = Color(1.35, 1.05, 0.55, 1.0)
	ability_scale_multiplier = EXCEPTIONAL_SCALE_MULT
	max_health = round(max_health * EXCEPTIONAL_SCALE_MULT)
	current_health = max_health
	effective_ability_damage = base_ability_damage * EXCEPTIONAL_SCALE_MULT
	effective_ability_cooldown = maxf(0.55, base_ability_cooldown / EXCEPTIONAL_SCALE_MULT)
	add_to_group("serafin_exceptional_x3")
	set_meta("serafin_exceptional_x3", true)
	exceptional_variant_activated.emit(self, ability_scale_multiplier)


## Invoca un jefe de piso (Rey Gólem, Tulpa Piso 2 o Minijefe Piso 3).
## Si El Serafín es la variante excepcional (0.0125%), los jefes invocados reciben escalado x3 seguro.
func summon_floor_boss(boss_scene: PackedScene, spawn_pos: Vector2, arena_center_pos: Vector2 = Vector2.ZERO) -> Node2D:
	if boss_scene == null or get_parent() == null:
		return null
	var summoned: Node2D = boss_scene.instantiate() as Node2D
	if summoned == null:
		return null
	summoned.position = spawn_pos
	if arena_center_pos != Vector2.ZERO:
		summoned.set("arena_center", arena_center_pos)
	get_parent().add_child(summoned)
	if is_exceptional_x3:
		apply_serafin_boss_scaling(summoned, ability_scale_multiplier)
	summoned_bosses.append(summoned)
	boss_summoned.emit(summoned, ability_scale_multiplier)
	return summoned


func summon_all_floor_bosses(arena_center_pos: Vector2) -> Array[Node2D]:
	var created: Array[Node2D] = []
	var offsets: Array[Vector2] = [Vector2(-240.0, 120.0), Vector2(240.0, 120.0), Vector2(0.0, -180.0)]
	var scenes: Array[PackedScene] = [GUARDIAN_PISO1_SCENE, TULPA_PISO2_SCENE, JEFE_PISO3_AIRE_SCENE]
	for i in range(scenes.size()):
		var b: Node2D = summon_floor_boss(scenes[i], arena_center_pos + offsets[i], arena_center_pos)
		if b != null:
			created.append(b)
	return created


func apply_serafin_boss_scaling(boss_node: Node, mult: float = EXCEPTIONAL_SCALE_MULT) -> void:
	if boss_node == null or not is_instance_valid(boss_node) or mult <= 1.01:
		return
	if boss_node.has_method("apply_serafin_x3_boost"):
		boss_node.call("apply_serafin_x3_boost", mult)
		return
	var mh = boss_node.get("max_health")
	if mh != null and float(mh) > 0.0:
		var scaled_mh: float = round(float(mh) * mult)
		boss_node.set("max_health", scaled_mh)
		boss_node.set("current_health", scaled_mh)
	boss_node.set_meta("serafin_boosted_x3", true)


func _physics_process(delta: float) -> void:
	idle_time += delta
	velocity = Vector2.ZERO

	_update_idle_throne_animation()

	if is_combat_active and can_attack:
		_process_combat_placeholder(delta)

	queue_redraw()


func _update_idle_throne_animation() -> void:
	var breath: float = sin(idle_time * 1.9)
	if body_visual:
		body_visual.position.y = breath * 1.6
	if halo_poly:
		halo_poly.position.y = -98.0 + sin(idle_time * 2.4) * 2.2
	if wings_left:
		wings_left.rotation = deg_to_rad(-2.0 + breath * 1.8)
	if wings_right:
		wings_right.rotation = deg_to_rad(2.0 - breath * 1.8)
	if core_emblem:
		var pulse: float = 0.5 + 0.5 * sin(idle_time * 2.8)
		core_emblem.color = Color(0.86, 0.52 + 0.20 * pulse, 1.0, 0.92)


## Hook preparado para futuras fases de combate de El Serafín
func _process_combat_placeholder(_delta: float) -> void:
	pass


## Activa el combate en futuras iteraciones (deshabilitado por defecto en Fase 1 inicial)
func activate_combat() -> void:
	is_combat_active = true
	can_attack = true
	can_receive_damage = true
	if not is_in_group("enemies"):
		add_to_group("enemies")


## Transición de fase preparada para futuras iteraciones
func transition_to_phase(next_phase: Phase) -> void:
	if current_phase == next_phase:
		return
	current_phase = next_phase
	is_seated_on_throne = (current_phase == Phase.FASE_1_TRONO)
	phase_changed.emit(current_phase)


func is_weak_point_hit_by_area(_attack_area: Area2D) -> bool:
	return false


func apply_repulsion(_source_pos: Vector2, _force_mult: float = 1.5) -> void:
	# Inmune en Fase 1 sentado en el trono
	if not is_combat_active or not can_receive_damage:
		return


func apply_true_percent_damage(_hp_percent: float, _source_pos: Vector2 = Vector2.ZERO) -> void:
	# Sin recibir daño todavía en esta etapa inicial
	if not is_combat_active or not can_receive_damage:
		return


func take_damage(_amount: float, _source_pos: Vector2 = Vector2.ZERO, _hit_weak_point: bool = false, _knockback_mult: float = 1.0) -> void:
	# Sin recibir daño todavía en esta etapa inicial
	if not is_combat_active or not can_receive_damage:
		return


func _draw() -> void:
	# Aura serena de corriente leve de plasma en reposo sobre el trono (o aura dorada-carmesí si es variante excepcional x3)
	var pulse: float = 0.5 + 0.5 * sin(idle_time * 2.1)
	var aura_r: float = (78.0 if is_exceptional_x3 else 64.0) + pulse * 4.0
	var aura_fill: Color = Color(1.0, 0.78, 0.24, 0.14 + 0.06 * pulse) if is_exceptional_x3 else Color(0.68, 0.34, 0.98, 0.08 + 0.04 * pulse)
	var aura_ring: Color = Color(1.0, 0.86, 0.30, 0.65 + 0.22 * pulse) if is_exceptional_x3 else Color(0.78, 0.48, 1.0, 0.28 + 0.14 * pulse)
	draw_circle(Vector2(0.0, -34.0), aura_r, aura_fill)
	draw_arc(Vector2(0.0, -34.0), aura_r, 0.0, TAU, 40, aura_ring, 2.6 if is_exceptional_x3 else 1.8)

	# Pequeños arcos sutiles de plasma en reposo alrededor del respaldo del trono
	for i in range(4):
		var a: float = idle_time * 0.55 + (TAU / 4.0) * float(i)
		var spark_pos: Vector2 = Vector2(cos(a) * 52.0, -48.0 + sin(a) * 26.0)
		draw_circle(spark_pos, 2.6 if is_exceptional_x3 else 2.2, Color(1.0, 0.90, 0.38, 0.85) if is_exceptional_x3 else Color(0.62, 0.88, 1.0, 0.45 + 0.3 * pulse))

	# Etiqueta limpia de presencia en la Sala del Trono
	var font: Font = ThemeDB.fallback_font
	if font:
		var title_txt: String = "%s [EXCEPCIONAL ×3] — FASE 1 (TRONO)" % boss_name if is_exceptional_x3 else "%s — FASE 1 (TRONO)" % boss_name
		draw_string(
			font,
			Vector2(-150.0, -138.0),
			title_txt,
			HORIZONTAL_ALIGNMENT_CENTER,
			300.0,
			12,
			Color(1.0, 0.90, 0.40, 0.98) if is_exceptional_x3 else Color(0.92, 0.84, 1.0, 0.92)
		)

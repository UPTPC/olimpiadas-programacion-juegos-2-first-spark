extends CharacterBody2D
class_name ReyGolemDummy_JefeP1

## Placeholder del Rey Golem (Fase 5)
## - 1 HP, inmóvil, con corona dorada real visible en 2.5D
## - Pertenece al grupo "boss" (recibe 18% de su vida máxima con Mirada del Prisma)
## - Al ser golpeado, muere de 1 impacto, otorga +10% Mananita y desbloquea el portal hacia el siguiente Piso.

signal boss_defeated(boss: ReyGolemDummy_JefeP1)

const LLAVE_SCENE: PackedScene = preload("res://jefe_piso_1/llave_sala.tscn")
# [PRUEBA TEMPORAL] Spritesheet extraído de assets/raw_gifs/WhatsApp Video 2026-12-03 at 4.02.39 PM.mp4 (video_1.mp4)
const TEMP_VIDEO1_SHEET_PATH: String = "res://jefe_piso_1/sprites/golem_video1_temp_sheet.png"
const TEMP_VIDEO1_FRAMES: int = 8

@export var entity_rank: String = "Épico"
@export var max_health: float = 1.0

@export_group("PRUEBA TEMPORAL — video_1.mp4")
@export var use_temp_video1_sprite: bool = true
@export var temp_video1_scale: Vector2 = Vector2(0.86, 0.86)
@export var temp_video1_offset: Vector2 = Vector2(0.0, -52.0)
@export var temp_video1_fps: float = 5.5

var current_health: float = 1.0
var arena_center: Vector2 = Vector2.ZERO
var damage_inflicted_to_player: float = 0.0
var facing_direction: Vector2 = Vector2.DOWN
var facing_dir: Vector2 = Vector2.DOWN
var pulse_time: float = 0.0
var temp_video1_sprite: AnimatedSprite2D = null

@onready var body_visual: Node2D = $BodyVisual
@onready var crown_poly: Polygon2D = $BodyVisual/Crown
@onready var core_poly: Polygon2D = $BodyVisual/RoyalCore


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("boss")
	add_to_group("rank_epico")
	current_health = max_health
	velocity = Vector2.ZERO
	_setup_temp_video1_sprite()


func apply_serafin_x3_boost(mult: float = 3.0) -> void:
	max_health = round(max_health * maxf(1.0, mult))
	current_health = max_health
	set_meta("serafin_boosted_x3", true)


## [PRUEBA TEMPORAL] Carga el spritesheet de video_1.mp4 sobre BodyVisual.
## Cambiar use_temp_video1_sprite = false revierte al instante a los polígonos procedurales.
func _setup_temp_video1_sprite() -> void:
	if not use_temp_video1_sprite or body_visual == null:
		return
	var tex: Texture2D = _load_temp_texture(TEMP_VIDEO1_SHEET_PATH)
	if tex == null:
		return
	var frames: SpriteFrames = SpriteFrames.new()
	frames.add_animation(&"loop")
	frames.set_animation_speed(&"loop", temp_video1_fps)
	frames.set_animation_loop(&"loop", true)
	var fw: float = tex.get_size().x / float(maxi(1, TEMP_VIDEO1_FRAMES))
	var fh: float = tex.get_size().y
	for i in range(TEMP_VIDEO1_FRAMES):
		var atlas: AtlasTexture = AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(float(i) * fw, 0.0, fw, fh)
		frames.add_frame(&"loop", atlas)

	temp_video1_sprite = AnimatedSprite2D.new()
	temp_video1_sprite.name = "TempVideo1Sprite"
	temp_video1_sprite.sprite_frames = frames
	temp_video1_sprite.centered = true
	temp_video1_sprite.position = temp_video1_offset
	temp_video1_sprite.scale = temp_video1_scale
	temp_video1_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body_visual.add_child(temp_video1_sprite)
	temp_video1_sprite.play(&"loop")

	for child in body_visual.get_children():
		if child != temp_video1_sprite and child is CanvasItem:
			(child as CanvasItem).visible = false


func _load_temp_texture(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		return load(res_path) as Texture2D
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _physics_process(delta: float) -> void:
	pulse_time += delta * 3.0
	velocity = Vector2.ZERO
	if crown_poly:
		crown_poly.position.y = sin(pulse_time) * 2.0
	if core_poly:
		var p: float = 0.5 + 0.5 * sin(pulse_time * 1.5)
		core_poly.color = Color(1.0, 0.78 + 0.2 * p, 0.22, 1.0)
	queue_redraw()


func is_weak_point_hit_by_area(_attack_area: Area2D) -> bool:
	return true


func apply_repulsion(_source_pos: Vector2, _force_mult: float = 1.5) -> void:
	pass


func apply_true_percent_damage(hp_percent: float, source_pos: Vector2 = Vector2.ZERO) -> void:
	var dmg: float = maxf(0.18, max_health * hp_percent)
	take_damage(dmg, source_pos, true)


func take_damage(_amount: float, _source_pos: Vector2 = Vector2.ZERO, _hit_weak_point: bool = false, _knockback_mult: float = 1.0) -> void:
	if current_health <= 0.0:
		return
	current_health = 0.0

	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if player and player.has_method("gain_mananita"):
		player.call("gain_mananita", 7.5)

	if LLAVE_SCENE != null and get_parent() != null:
		var key_inst: LlaveSala_JefeP1 = LLAVE_SCENE.instantiate() as LlaveSala_JefeP1
		if key_inst:
			var drop_pos: Vector2 = arena_center if arena_center != Vector2.ZERO else global_position
			if player != null and is_instance_valid(player) and drop_pos.distance_to(player.global_position) < 130.0:
				var away_dir: Vector2 = (drop_pos - player.global_position).normalized()
				if away_dir.length_squared() < 0.01:
					away_dir = Vector2.UP
				drop_pos = player.global_position + away_dir * 150.0
			key_inst.global_position = drop_pos
			key_inst.pickup_delay = 0.5
			get_parent().call_deferred("add_child", key_inst)

	boss_defeated.emit(self)
	queue_free()


func _draw() -> void:
	var aura_r: float = 42.0 + sin(pulse_time) * 3.0
	draw_circle(Vector2.ZERO, aura_r, Color(0.95, 0.75, 0.15, 0.14))
	draw_arc(Vector2.ZERO, aura_r, 0.0, TAU, 36, Color(1.0, 0.82, 0.22, 0.75), 2.5)

	var bar_w: float = 130.0
	var bar_h: float = 9.0
	var bar_pos: Vector2 = Vector2(-bar_w * 0.5, -118.0)
	draw_rect(Rect2(bar_pos - Vector2(2, 2), Vector2(bar_w + 4, bar_h + 4)), Color(0.05, 0.04, 0.08, 0.95))
	draw_rect(Rect2(bar_pos, Vector2(bar_w, bar_h)), Color(0.98, 0.76, 0.18, 1.0))

	var font: Font = ThemeDB.fallback_font
	if font:
		draw_string(
			font,
			Vector2(-110.0, -125.0),
			"REY GOLEM (DUMMY) // 1 / 1 HP",
			HORIZONTAL_ALIGNMENT_CENTER,
			220.0,
			12,
			Color(1.0, 0.92, 0.45, 1.0)
		)

extends RefCounted
class_name SerafinShadowFX_JefeP2

## Utilidad compartida de Shader/Visuales para los Shadows (Espejos x3) de El Serafín:
## - Conserva intacto el sprite/rig original de cada jefe aplicando un ShaderMaterial monocromático
##   de plasma saturado de alta intensidad:
##   * Rey Gólem Shadow: Plasma Rojo
##   * Tulpa Hidromorfa Shadow: Plasma Azul / Cian
##   * Céfira Shadow: Plasma Violeta / Magenta

const PLASMA_RED_TINT: Color = Color(1.0, 0.10, 0.20, 1.0)
const PLASMA_RED_CORE: Color = Color(1.0, 0.58, 0.64, 1.0)

const PLASMA_CYAN_TINT: Color = Color(0.06, 0.72, 1.0, 1.0)
const PLASMA_CYAN_CORE: Color = Color(0.68, 0.98, 1.0, 1.0)

const PLASMA_VIOLET_TINT: Color = Color(0.76, 0.12, 1.0, 1.0)
const PLASMA_VIOLET_CORE: Color = Color(0.98, 0.64, 1.0, 1.0)

const PLASMA_SHADER_CODE: String = """
shader_type canvas_item;

uniform vec4 plasma_tint : source_color = vec4(1.0, 0.12, 0.22, 1.0);
uniform vec4 plasma_core : source_color = vec4(1.0, 0.60, 0.68, 1.0);

void fragment() {
	vec4 src = texture(TEXTURE, UV) * COLOR;
	float lum = dot(src.rgb, vec3(0.299, 0.587, 0.114));
	float energized = clamp(pow(max(lum, 0.04), 0.72) * 1.48, 0.0, 1.0);
	vec3 col = mix(plasma_tint.rgb * 0.24, plasma_tint.rgb * 1.38, energized);
	col = mix(col, plasma_core.rgb * 1.25, smoothstep(0.66, 0.98, energized));
	COLOR = vec4(col, src.a);
}
"""


static func create_plasma_material(tint_color: Color, core_color: Color) -> ShaderMaterial:
	var sh: Shader = Shader.new()
	sh.code = PLASMA_SHADER_CODE
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("plasma_tint", tint_color)
	mat.set_shader_parameter("plasma_core", core_color)
	return mat


static func apply_to_visual_rig(rig_root: CanvasItem, tint_color: Color, core_color: Color) -> ShaderMaterial:
	if rig_root == null or not is_instance_valid(rig_root):
		return null
	var mat: ShaderMaterial = create_plasma_material(tint_color, core_color)
	rig_root.material = mat
	_propagate_parent_material_recursive(rig_root)
	return mat


static func _propagate_parent_material_recursive(node: Node) -> void:
	for child in node.get_children():
		if child is CanvasItem:
			(child as CanvasItem).use_parent_material = true
		_propagate_parent_material_recursive(child)

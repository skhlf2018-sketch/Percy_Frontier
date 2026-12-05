class_name StructureKit
extends RefCounted
## 구조물 재질과 조립 도우미(기획서 §23.1): 나무·회벽·돌·지붕·금속판·쇠붙이 재질을 한 번 만들어 나눠 쓴다.
## 재질마다 MeshKit.Builder 하나에 모아 그리므로 마을 전체가 재질 수만큼의 그리기 호출로 끝난다.

const SHADER := preload("res://assets/shaders/structure.gdshader")
const KINDS: Array[StringName] = [&"wood", &"plaster", &"stone", &"roof", &"panel", &"iron"]

static var _materials: Dictionary = {}


static func clear_cache() -> void:
	_materials.clear()
	StructureTextures.clear_cache()


static func material(kind: StringName) -> ShaderMaterial:
	if _materials.has(kind):
		return _materials[kind]
	var m := ShaderMaterial.new()
	m.shader = SHADER
	# 쇠붙이는 잔 녹 구멍(회벽 결을 얕게), 바닥 돌은 돌 쌓기 결을 크게 쓴다.
	var tex: StringName = {&"iron": &"plaster", &"paving": &"stone"}.get(kind, kind)
	m.set_shader_parameter(&"detail", StructureTextures.get_texture(tex))
	match kind:
		&"wood":
			m.set_shader_parameter(&"tile_m", 1.4)
			m.set_shader_parameter(&"normal_depth", 0.85)
			m.set_shader_parameter(&"height_shade", 0.34)
			m.set_shader_parameter(&"roughness_base", 0.82)
			m.set_shader_parameter(&"grime", 0.35)
			m.set_shader_parameter(&"moss", 0.25)
		&"plaster":
			m.set_shader_parameter(&"tile_m", 2.4)
			m.set_shader_parameter(&"normal_depth", 1.0)
			m.set_shader_parameter(&"height_shade", 0.3)
			m.set_shader_parameter(&"roughness_base", 0.9)
			m.set_shader_parameter(&"grime", 0.45)
		&"stone":
			m.set_shader_parameter(&"tile_m", 2.2)
			m.set_shader_parameter(&"normal_depth", 1.3)
			m.set_shader_parameter(&"height_shade", 0.6)
			m.set_shader_parameter(&"roughness_base", 0.86)
			m.set_shader_parameter(&"grime", 0.4)
			m.set_shader_parameter(&"moss", 0.55)
		&"roof":
			m.set_shader_parameter(&"tile_m", 2.6)
			m.set_shader_parameter(&"normal_depth", 1.4)
			m.set_shader_parameter(&"height_shade", 0.6)
			m.set_shader_parameter(&"roughness_base", 0.8)
			m.set_shader_parameter(&"grime", 0.3)
			m.set_shader_parameter(&"moss", 0.45)
		&"panel":
			m.set_shader_parameter(&"tile_m", 3.0)
			m.set_shader_parameter(&"normal_depth", 1.2)
			m.set_shader_parameter(&"height_shade", 0.35)
			m.set_shader_parameter(&"roughness_base", 0.5)
			m.set_shader_parameter(&"metallic_base", 0.55)
			m.set_shader_parameter(&"grime", 0.5)
			m.set_shader_parameter(&"grime_color", Color(0.35, 0.24, 0.16))
		&"paving":
			m.set_shader_parameter(&"tile_m", 3.4)
			m.set_shader_parameter(&"normal_depth", 1.1)
			m.set_shader_parameter(&"height_shade", 0.4)
			m.set_shader_parameter(&"roughness_base", 0.88)
			m.set_shader_parameter(&"grime", 0.5)
			m.set_shader_parameter(&"moss", 0.3)
		&"iron":
			m.set_shader_parameter(&"tile_m", 0.8)
			m.set_shader_parameter(&"normal_depth", 0.8)
			m.set_shader_parameter(&"height_shade", 0.25)
			m.set_shader_parameter(&"roughness_base", 0.55)
			m.set_shader_parameter(&"metallic_base", 0.75)
			m.set_shader_parameter(&"grime", 0.55)
			m.set_shader_parameter(&"grime_color", Color(0.42, 0.24, 0.12))
	_materials[kind] = m
	return m


## 재질별 조립기 묶음. kind로 조립기를 꺼내 쓰고 emit()으로 재질마다 MeshInstance3D 하나씩 만든다.
class Set:
	var builders: Dictionary = {}

	func of(kind: StringName) -> MeshKit.Builder:
		if not builders.has(kind):
			var b := MeshKit.Builder.new()
			b.tangents = true
			b.grain = kind == &"wood" or kind == &"iron"
			b.default_bevel = {&"wood": 0.022, &"stone": 0.035, &"plaster": 0.015, &"iron": 0.008}.get(kind, 0.0)
			builders[kind] = b
		return builders[kind]

	## parent 아래에 재질마다 메시 하나씩 둔다. ground_y는 흙 튐 기준 높이(없으면 -1000).
	func emit(parent: Node3D, prefix: String, ground_y: float = -1000.0) -> Array[MeshInstance3D]:
		var out: Array[MeshInstance3D] = []
		for kind: StringName in StructureKit.KINDS:
			if not builders.has(kind):
				continue
			var mi := MeshInstance3D.new()
			mi.name = "%s_%s" % [prefix, kind]
			mi.mesh = (builders[kind] as MeshKit.Builder).commit()
			mi.material_override = StructureKit.material(kind)
			mi.set_instance_shader_parameter(&"ground_y", ground_y)
			parent.add_child(mi)
			out.append(mi)
		return out

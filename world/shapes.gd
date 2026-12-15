extends RefCounted

static func box(parent: Node3D, pos: Vector3, size: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.8
	if glow:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 0.9
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shape.material = mat
	node.mesh = shape
	parent.add_child(node)
	node.position = pos
	return node

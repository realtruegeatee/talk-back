extends RefCounted

## Small objects people hold. Meshes and materials are shared.

static var meshes := {}


static func attach(skeleton: Skeleton3D, kind: String) -> BoneAttachment3D:
	var hand := BoneAttachment3D.new()
	hand.bone_name = "Fist.R"
	skeleton.add_child(hand)
	var item := MeshInstance3D.new()
	item.mesh = _mesh(kind)
	item.visibility_range_end = 26.0
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hand.add_child(item)
	# Bones point along +Y: from the wrist to the fingers.
	match kind:
		"bag":
			item.position = Vector3(0, 0.30, 0.02)
			hand.bone_name = "Fist.L"
		"baton":
			item.position = Vector3(0, 0.09, 0.02)
			item.rotation = Vector3(PI / 2.0, 0, 0)
			item.visibility_range_end = 0.0
		"taser":
			item.position = Vector3(0, 0.12, 0.03)
			item.visibility_range_end = 0.0
		_:
			item.position = Vector3(0, 0.09, 0.03)
	return hand


static func _mesh(kind: String) -> Mesh:
	if meshes.has(kind):
		return meshes[kind]
	var mesh: PrimitiveMesh
	var material := StandardMaterial3D.new()
	material.roughness = 0.5
	match kind:
		"phone":
			var box := BoxMesh.new()
			box.size = Vector3(0.072, 0.15, 0.009)
			mesh = box
			material.albedo_color = Color(0.03, 0.03, 0.04)
			material.roughness = 0.12
		"cup":
			var cup := CylinderMesh.new()
			cup.top_radius = 0.043
			cup.bottom_radius = 0.031
			cup.height = 0.13
			cup.radial_segments = 14
			mesh = cup
			material.albedo_color = Color(0.86, 0.82, 0.74)
			material.roughness = 0.8
		"paper":
			var sheet := BoxMesh.new()
			sheet.size = Vector3(0.3, 0.38, 0.006)
			mesh = sheet
			material.albedo_color = Color(0.72, 0.7, 0.65)
			material.roughness = 1.0
		"bag":
			var bag := BoxMesh.new()
			bag.size = Vector3(0.14, 0.34, 0.27)
			mesh = bag
			material.albedo_color = Color(0.48, 0.34, 0.21)
			material.roughness = 0.95
		"baton":
			var stick := CylinderMesh.new()
			stick.top_radius = 0.014
			stick.bottom_radius = 0.017
			stick.height = 0.56
			stick.radial_segments = 10
			mesh = stick
			material.albedo_color = Color(0.03, 0.03, 0.035)
		_:
			var grip := BoxMesh.new()
			grip.size = Vector3(0.045, 0.17, 0.13)
			mesh = grip
			material.albedo_color = Color(0.82, 0.66, 0.06)
	mesh.material = material
	meshes[kind] = mesh
	return mesh

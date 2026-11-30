extends SceneTree

var passed := 0
var failed := 0

func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		printerr("FAIL: " + label)

func _init() -> void:
	for id in ["soldier", "worker", "medic", "porter", "leg", "wagon", "ship", "skiff", "wheel", "horse", "horse_leg", "sack", "tent", "tower", "stone", "tree", "grass", "crate", "well", "banner"]:
		var model := FieldAssets.mesh(id)
		check(model != null and model.get_surface_count() > 0, "visible geometry exists for " + id)
		if model == null or model.get_surface_count() == 0:
			continue
		var complete := true
		var metal := false
		for surface in range(model.get_surface_count()):
			var arrays := model.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			complete = complete and not vertices.is_empty() and normals.size() == vertices.size() and colors.size() == vertices.size()
			var material := model.surface_get_material(surface) as StandardMaterial3D
			complete = complete and material != null
			if material != null:
				metal = metal or material.metallic > 0.5
		check(complete and model.get_aabb().size.length() > 0.05, "renderable lit and colored surfaces for " + id)
		if id in ["soldier", "wagon", "ship", "horse", "tent", "tower"]:
			check(metal and model.get_surface_count() > 1, "metal details survive beside other surfaces for " + id)
		check(FieldAssets.mesh(id) == model, "repeated formations reuse built mesh for " + id)
	print("Field model acceptance: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)

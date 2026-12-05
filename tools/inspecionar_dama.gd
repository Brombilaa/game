extends SceneTree
# Lista malhas, shape keys e clipes do modelo da Dama (rodar headless).
func _init() -> void:
	var cena: Node = (load("res://assets/3d/dama/dama_sangue.glb") as PackedScene).instantiate()
	_varrer(cena, 0)
	for ap in cena.find_children("*", "AnimationPlayer", true, false):
		var lista := []
		for n in ap.get_animation_list():
			lista.append("%s(%.1fs)" % [n, ap.get_animation(n).length])
		print("CLIPES ", ap.get_path(), " ", lista.size(), ": ", ", ".join(lista))
	quit()

func _varrer(n: Node, d: int) -> void:
	var extra := ""
	if n is MeshInstance3D:
		var m: Mesh = n.mesh
		var tri := 0
		for s in m.get_surface_count():
			var arr = m.surface_get_arrays(s)
			tri += (arr[Mesh.ARRAY_INDEX].size() if arr[Mesh.ARRAY_INDEX] else arr[Mesh.ARRAY_VERTEX].size()) / 3
		var bs := []
		if m is ArrayMesh:
			for i in m.get_blend_shape_count(): bs.append(m.get_blend_shape_name(i))
		extra = " tri=%d sup=%d shapes=%s mat0=%s" % [tri, m.get_surface_count(), bs, m.surface_get_material(0)]
	elif n is Skeleton3D:
		extra = " ossos=%d" % n.get_bone_count()
	if d < 4 or n is MeshInstance3D:
		print("  ".repeat(d), n.name, " [", n.get_class(), "]", extra)
	for c in n.get_children(): _varrer(c, d + 1)

extends SceneTree
# Mede a inicialização: motor até aqui, carga do menu e carga do parque (load, instantiate, _ready, 1º quadro).
#   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1920x1080 -s tools/medir_boot.gd
func _initialize() -> void:
	_run()

func _t() -> float:
	return Time.get_ticks_usec() / 1000.0

func _run() -> void:
	print("motor até o script: %.0f ms" % _t())
	for cena in ["res://scenes/menu/main_menu.tscn", "res://scenes/exploration/parque.tscn", "res://scenes/exploration/local3d.tscn"]:
		var t0 := _t()
		var ps: PackedScene = load(cena)
		var t1 := _t()
		var n = ps.instantiate()
		var t2 := _t()
		root.add_child(n)
		var t3 := _t()
		await process_frame
		var tq1 := _t()
		await process_frame
		var t4 := _t()
		print("   quadro 1: %.0f ms | quadro 2: %.0f ms | VRAM texturas %.0f MB | memória estática %.0f MB" % [tq1 - t3, t4 - tq1, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0])
		print("%s: load %.0f ms | instantiate %.0f ms | add_child(_ready) %.0f ms | 2 quadros %.0f ms | total %.0f ms" % [cena.get_file(), t1 - t0, t2 - t1, t3 - t2, t4 - t3, t4 - t0])
		var vistos := {}
		_coletar(n, vistos)
		var lista := []
		for k in vistos:
			lista.append([vistos[k], k])
		lista.sort_custom(func(a, b): return a[0] > b[0])
		for i in mini(10, lista.size()):
			print("     %.0f MB %s" % [lista[i][0], lista[i][1]])
		n.queue_free()
		await process_frame
	quit()

func _coletar(n: Node, vistos: Dictionary) -> void:
	if n is MeshInstance3D and n.mesh:
		for i in n.mesh.get_surface_count():
			var m = n.get_active_material(i)
			if m is BaseMaterial3D and m.albedo_texture:
				var t: Texture2D = m.albedo_texture
				vistos[t.resource_path if t.resource_path != "" else str(t)] = t.get_width() * t.get_height() * 4 * 1.33 / 1048576.0
			elif m is ShaderMaterial:
				for pr in m.shader.get_shader_uniform_list():
					var v = m.get_shader_parameter(pr["name"])
					if v is Texture2D:
						vistos[v.resource_path if v.resource_path != "" else str(v)] = v.get_width() * v.get_height() * 4 * 1.33 / 1048576.0
	for c in n.get_children():
		_coletar(c, vistos)

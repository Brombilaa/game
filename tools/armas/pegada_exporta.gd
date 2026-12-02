extends SceneTree
# Exporta (JSON) rest e pose global de cada osso e a arma no espaço do esqueleto. Args: saída
func _t(t: Transform3D) -> Array:
	var b := t.basis
	return [b.x.x, b.x.y, b.x.z, b.y.x, b.y.y, b.y.z, b.z.x, b.z.y, b.z.z, t.origin.x, t.origin.y, t.origin.z]
func _initialize() -> void:
	_run()
func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	Agente3D.refino = 2
	for q in ["fernando3d", "nikolai3d", "miguel3d"]:
		var ag := Agente3D.new(q); root.add_child(ag)
		for i in 3: await process_frame
		var k := 0
		for p in [["pistol_idle", 0.3], ["rifle_fire", 0.12], ["pistol_shoot", 0.6]]:
			Agente3D.relogio_teste = 100000 + k * 5000; k += 1
			ag.pose(p[0], p[1], true); ag.pose(p[0], p[1], true)
			for i in 2: await process_frame
			Agente3D.relogio_teste += 3000
			ag.pose(p[0], p[1], true)
			await process_frame
			var sk: Skeleton3D = ag.esqueleto
			var ossos := {}
			for b in sk.get_bone_count():
				var pai := sk.get_bone_parent(b)
				ossos[sk.get_bone_name(b)] = {"rest": _t(sk.get_bone_global_rest(b)), "pose": _t(sk.get_bone_global_pose(b)), "pai": sk.get_bone_name(pai) if pai >= 0 else ""}
			var arma: Node3D = ag.pistola if p[0] != "rifle_fire" else ag.espingarda
			var filho := arma.get_child(0) as Node3D
			var S := sk.global_transform.affine_inverse() * filho.global_transform
			var d := {"ossos": ossos, "arma": _t(S), "modelo_arma": "pistola_quaternius" if p[0] != "rifle_fire" else "escopeta_quaternius"}
			var fa := FileAccess.open("%s/%s_%s.json" % [out, q, p[0]], FileAccess.WRITE); fa.store_string(JSON.stringify(d)); fa.close()
			print("ok ", q, p[0])
		ag.queue_free()
		await process_frame
	quit()

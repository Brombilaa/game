extends SceneTree
# Capturas do Roberto Ghular 3D (Léo, 01/12): de farda na delegacia (a cena da chegada dele) e de manto na cripta.
# xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1920x1080 -s tools/capturar_roberto.gd -- saida.png delegacia|cripta [morto] [antes]
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var lugar := a[1]
	Missao1.reiniciar()
	Missao1.local = "delegacia_17h" if lugar == "delegacia" else "cripta"
	Missao1.marcar("delegacia17_chegada")  # pula a cena de chegada
	var room = load(Missao1.CENA_LOCAL).instantiate()
	root.add_child(room)
	room.set_process(false)
	for i in 6:
		await process_frame
	var lider: Vector2 = room.player.pos
	if lugar == "delegacia" and not "antes" in a:
		room.npc_fora.erase("ghular")
		room.scenario.npcs["ghular"] = lider + Vector2(70, 60)
		room.cena_virar("ghular", lider)
	elif lugar == "cripta":
		room.luz_dinamica.ligada = true
		var r: Combatant = room.cena_surgir("roberto_ghular", lider + Vector2(110, -40))
		r.perception = 0.0
		if "morto" in a:
			r.pv = 0
	for e in room.enemies:
		e.perception = 0.0
	room.camera.zoom = Vector2(1.4, 1.4)
	room.set_process(true)
	for i in (160 if "morto" in a else 40):
		await process_frame
	root.get_texture().get_image().save_png(a[0])
	print("ok ", a[0])
	quit()

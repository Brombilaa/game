extends SceneTree
# Captura do contorno branco do alvo no parque 3D (mira em inimigo para atacar e em aliado caído para o kit).
# xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1920x1080 --fixed-fps 30 -s tools/capturar_contorno_alvo.gd -- prefixo
func _initialize() -> void:
	var prefixo: String = OS.get_cmdline_user_args()[0]
	print("inicio"); Missao1.reiniciar()
	var room = load(Missao1.CENA_PARQUE).instantiate()
	root.add_child(room)
	for i in 8:
		await process_frame
	print("carregou"); room.party[0].pos = Vector2(1060, 330)
	room.party[1].pos = Vector2(1000, 300)
	room.party[2].pos = Vector2(1010, 370)
	room.player = room.party[0]
	for m in room.party:
		room.follow_paths.erase(m)
		m.pv = 999
		m.max_pv = 999
	var gatilho: Dictionary = room.scenario.triggers_after("arvore_simbolo")[0].duplicate(true)
	gatilho.erase("cutscene_antes")
	room.pista_gatilho = "arvore_simbolo"
	room._run_trigger(gatilho)
	for i in 30:
		await process_frame
	print("combate: ", room.mode, " turnos: ", room.turns != null)
	room.fx.jobs.clear()
	room.busy = false
	room.turns.current = room.party[0]
	room.party[0].pa = 3
	room.player = room.turns.current
	var inimigo: Combatant = null
	for e in room.enemies:
		if e.is_alive():
			inimigo = e
			break
	inimigo.pos = room.player.pos + Vector2(90, 40)
	room.camera.position = room._iso(room.player.pos + Vector2(45, 20))
	room.camera.zoom = Vector2(2.0, 2.0)
	await _mira(room, inimigo.pos, prefixo + "_ataque.png")
	var aliado: Combatant = null
	for m in room.party:
		if m != room.player:
			aliado = m
			break
	aliado.pv = 0
	aliado.pos = room.player.pos + Vector2(-70, 30)
	inimigo.pos = room.player.pos + Vector2(140, 60)
	room.camera.position = room._iso(room.player.pos + Vector2(-35, 15))
	await _mira(room, aliado.pos, prefixo + "_kit.png", 150)
	quit()


func _mira(room, mundo: Vector2, arquivo: String, quadros := 40) -> void:
	var vp: Viewport = room.get_viewport()
	for i in quadros:
		var tela: Vector2 = vp.get_screen_transform() * vp.get_canvas_transform() * room._iso(mundo)
		Input.warp_mouse(tela)
		var ev := InputEventMouseMotion.new()
		ev.position = tela
		ev.global_position = tela
		Input.parse_input_event(ev)
		await process_frame
		room.queue_redraw()
	root.get_texture().get_image().save_png(arquivo)
	print("ok ", arquivo, " alvo=", str(room.get("alvo_mira")))

extends SceneTree
# Captura do contorno branco do alvo (mira em inimigo para atacar e em aliado caído para o kit).
# xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1920x1080 --fixed-fps 30 -s tools/capturar_contorno_alvo.gd -- prefixo
func _initialize() -> void:
	var prefixo: String = OS.get_cmdline_user_args()[0]
	var room = load("res://scenes/exploration/test_room.tscn").instantiate()
	room.rules.rng.seed = 3
	root.add_child(room)
	await process_frame
	room.player.initiative = 9
	room.door_open = true
	room.player.pos = Vector2(650, 360)
	for i in 10:
		await process_frame
	for m in room.party:
		m.pv = 999
		m.max_pv = 999
	for i in 600:
		await process_frame
		if room.turns and room.turns.current == room.player and not room.busy:
			break
	room.enemies[0].pos = room.player.pos + Vector2(110, 0)
	room.camera.position = room._iso(room.player.pos + Vector2(55, 0))
	room.camera.zoom = Vector2(2.2, 2.2)
	await _mira(room, room.enemies[0].pos, prefixo + "_ataque.png")
	var aliado: Combatant = room.party[1]
	aliado.pv = 0
	aliado.pos = room.player.pos + Vector2(-60, 30)
	room.camera.position = room._iso(room.player.pos + Vector2(-30, 15))
	await _mira(room, aliado.pos, prefixo + "_kit.png")
	quit()


func _mira(room, mundo: Vector2, arquivo: String) -> void:
	var vp: Viewport = room.get_viewport()
	for i in 40:
		var tela: Vector2 = vp.get_screen_transform() * vp.get_canvas_transform() * room._iso(mundo)
		Input.warp_mouse(tela)
		var ev := InputEventMouseMotion.new()
		ev.position = tela
		ev.global_position = tela
		Input.parse_input_event(ev)
		await process_frame
		room.queue_redraw()
	root.get_texture().get_image().save_png(arquivo)
	print("ok ", arquivo)

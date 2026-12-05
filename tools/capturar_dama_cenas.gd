extends SceneTree
# Quadros das cenas da Dama com o modelo do Blender, na cripta.
# xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1920x1080 -s tools/capturar_dama_cenas.gd -- \
#   <prefixo> transformacao|morte <tempos separados por vírgula> [A|B|C] [perdidas=laranja,rosa]
# Salva <prefixo>_<n>.png em cada tempo (segundos desde o início da cena). Rodar com --fixed-fps 30: o render por
# software é lento e o relógio do jogo precisa andar por quadro, não pelo tempo real.
var _t := 0.0


func _process(delta: float) -> bool:
	_t += delta
	return false


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var saida := a[0]
	var cena := a[1]
	var tempos := Array(a[2].split(",")).map(func(x: String) -> float: return float(x))
	var estilo := "A"
	var perdidas: Array = []
	for x in a.slice(3):
		if x in ["A", "B", "C"]:
			estilo = x
		elif x.begins_with("perdidas="):
			perdidas = Array(x.substr(9).split(","))
	CenaTransformacao.estilo = estilo
	CenaTransformacao.pular = cena != "transformacao"
	CenaNarrada.pular = true
	Progresso.autosave_ativo = false
	DamaModelo3D.desligado = OS.get_cmdline_user_args().has("sem_modelo")
	Missao1.reiniciar()
	for m in ["cripta_trecho2", "cripta_trecho3", "cripta_trecho4"]:
		Missao1.marcar(m)
	Missao1.local = "cripta"
	var room = load(Missao1.CENA_LOCAL).instantiate()
	root.add_child(room)
	for i in 6:
		await process_frame
	var base := Vector2((31.5 + 8.0) * 64.0, (20.6 - 2.0) * 64.0)
	var offs := [Vector2(0, 0), Vector2(46, 40), Vector2(-46, 50)]
	for i in room.party.size():
		room.party[i].pos = base + offs[i]
	var roberto: Combatant = null
	for e in room.enemies:
		if e.name == "Roberto Ghular":
			roberto = e
		else:
			e.pv = 0
	room._start_combat()
	room.camera.zoom = Vector2(0.8, 0.8)
	room.cam_pan = (room._iso(roberto.pos) - room._iso(room.party[0].pos)) * 0.8
	for i in 20:
		await process_frame
	roberto.pv = 3
	room._show_attack(room.player, roberto, {"ok": true, "hit": true, "damage": 3, "crit": false, "blocked": false})
	Input.warp_mouse(Vector2(1900, 1060))
	var t0 := 0.0
	if cena == "transformacao":
		while room.mode != room.Mode.CUTSCENE:
			await process_frame
		t0 = _t
	else:
		for i in 40:
			await process_frame
		var cd: ChefeDama = room.chefe_dama
		for f in cd.flores:
			if str(f["dados"]["id"]) in perdidas:
				if f["estado"] == "fechada":
					cd._abrir(f, true)
				cd._murchar(f)
		for i in 60:  # as flores perdidas terminam de fechar
			await process_frame
		room.popups.clear()
		room.combat_log.clear()
		var c := CenaMorteDama.new()
		room.add_child(c)
		c.tocar(room, room._dama_modelo())
		t0 = _t
	var n := 0
	for t: float in tempos:
		while _t - t0 < t:
			await process_frame
		var arq := "%s_%02d.png" % [saida, n]
		root.get_texture().get_image().save_png(arq)
		var md = room._dama_modelo()
		print("ok %s %.1f modelo=%s vis=%s anim=%s pos=%s pausado=%s pend=%s cam=%s" % [arq, _t - t0, md != null, md.is_visible_in_tree() if md else false, (str(md.ap.current_animation) + "@" + str(md.ap.current_animation_position)) if md else "", md.global_position if md else Vector3.ZERO, paused, room.transformacao_pendente, room.camera.position])
		n += 1
	quit()

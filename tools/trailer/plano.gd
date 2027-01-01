extends SceneTree
# Planos do trailer de Pacto Carmesim, gravados com o Movie Maker da Godot (vídeo + áudio do jogo).
# xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1920x1080 --fixed-fps 24 --write-movie saida.avi \
#   -s tools/trailer/plano.gd -- <plano> [duracao_segundos]
# --fixed-fps 24: o render por software é lento; cada quadro vale 1/30 s de jogo.
const FPS := 24.0
var plano := ""
var dur := 6.0
var room


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	plano = a[0]
	if a.size() > 1:
		dur = float(a[1])
	Missao1.reiniciar()
	_rodar.call_deferred()


func _marca() -> void:
	print("MARCA %d" % Engine.get_process_frames())


func _quadros(s: float) -> void:
	for i in int(s * FPS):
		await process_frame


func _rodar() -> void:
	await call("_p_" + plano)
	quit()


func _parque() -> void:
	room = load(Missao1.CENA_PARQUE).instantiate()
	root.add_child(room)
	await _quadros(0.3)


# Grupo andando pela praça, câmera seguindo.
func _p_parque_andar() -> void:
	await _parque()
	room.camera.zoom = Vector2(1.5, 1.5)
	await _quadros(0.8)
	_marca()
	room._order_move(Vector2(1000, 420))
	await _quadros(dur)


func _local(id: String, marcas: Array = []) -> void:
	Missao1.local = id
	for m in marcas:
		Missao1.marcar(m)
	Progresso.autosave_ativo = false
	room = load(Missao1.CENA_LOCAL).instantiate()
	root.add_child(room)
	for e in 6:
		await process_frame


# Tenta andar o líder numa direção (mundo, px) até achar caminho livre.
func _andar(dir: Vector2, dist := 400.0) -> void:
	for giro in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.4, 3.1]:
		for f in [1.0, 0.7, 0.4]:
			var alvo: Vector2 = room.player.pos + dir.normalized().rotated(giro) * dist * f
			var p = room.pathfinder.find_path(room.player.pos, alvo, room._obstacles(room.player), room.player.radius)
			if not p.is_empty() and p.size() > 1 and p[p.size() - 1].distance_to(room.player.pos) > dist * 0.3:
				room._order_move(alvo)
				return


func _cegos() -> void:
	for e in room.enemies:
		e.perception = 0.0


# Joga o combate sozinho: o líder ataca o inimigo mais perto (ou se aproxima), grupo imortal.
func _autoplay(segundos: float) -> void:
	var fim := int(segundos * FPS)
	var q := 0
	while q < fim:
		await process_frame
		q += 1
		if room.mode != room.Mode.COMBAT or room.turns == null:
			continue
		if not room._player_ready():
			continue
		for m in room.party:
			m.pv = maxi(m.pv, 8)
		var alvo: Combatant = null
		var d := 1e9
		for e in room.enemies:
			if e.is_alive() and e.pos.distance_to(room.player.pos) < d:
				d = e.pos.distance_to(room.player.pos)
				alvo = e
		if alvo == null:
			continue
		if room.player.pa <= 0:
			room._player_pass()
			continue
		if room._attack_blocker(room.player, alvo) == "":
			room._combat_click(alvo.pos)
		else:
			var rumo: Vector2 = (alvo.pos - room.player.pos).normalized()
			room._combat_click(room.player.pos + rumo * 110.0)
			await _quadros(0.3)
			if room.player.pa > 0 and room._attack_blocker(room.player, alvo) != "":
				room._player_pass()


# Morte do Caio (cena com roteiro) e o primeiro combate do parque.
func _p_parque_combate() -> void:
	await _parque()
	room.party[0].pos = Vector2(1060, 330)
	room.party[1].pos = Vector2(1000, 300)
	room.party[2].pos = Vector2(1010, 370)
	room.player = room.party[0]
	for m in room.party:
		room.follow_paths.erase(m)
		room.facing8[m] = CharacterSheet.Dir.NE
	room.camera.position = room._iso(room.player.pos)
	room.camera.zoom = Vector2(1.5, 1.5)
	await _quadros(1.0)
	var gatilho: Dictionary = room.scenario.triggers_after("arvore_simbolo")[0].duplicate(true)
	gatilho["cutscene_antes"] = "morte_caio"
	room.pista_gatilho = "arvore_simbolo"
	_marca()
	room._run_trigger(gatilho)
	await _quadros(7.0)  # a cena
	await _autoplay(dur)


func _p_delegacia_noite() -> void:
	await _local("delegacia_21h", ["delegacia17_chegada", "delegacia_ghular_21h", "ghular_21h"])
	_cegos()
	room.luz_dinamica.ligada = true
	room.camera.zoom = Vector2(1.4, 1.4)
	await _quadros(0.8)
	_marca()
	_andar(Vector2(1, 0.4))
	await _quadros(dur)


func _p_biblioteca() -> void:
	await _local("biblioteca", ["biblioteca_julia"])
	_cegos()
	room.camera.zoom = Vector2(1.4, 1.4)
	await _quadros(0.8)
	_marca()
	_andar(Vector2(1, 0.4))
	await _quadros(dur)


func _p_fazenda() -> void:
	await _local("fazenda")
	_cegos()
	room.luz_dinamica.ligada = true
	room.camera.zoom = Vector2(1.4, 1.4)
	await _quadros(0.8)
	_marca()
	_andar(Vector2(1, 0.3))
	await _quadros(dur)


func _p_cripta_roberto() -> void:
	await _local("cripta", ["cripta_trecho2", "cripta_trecho3", "cripta_trecho4"])
	var lider: Vector2 = room.player.pos
	room.luz_dinamica.ligada = true
	var r: Combatant = room.cena_surgir("roberto_ghular", lider + Vector2(110, -40))
	r.perception = 0.0
	_cegos()
	room.camera.zoom = Vector2(1.4, 1.4)
	_marca()
	await _quadros(dur)


# Prepara a cripta no salão, no momento do último golpe no Roberto.
func _salao() -> void:
	CenaNarrada.pular = true
	CenaTransformacao.estilo = "A"
	await _local("cripta", ["cripta_trecho2", "cripta_trecho3", "cripta_trecho4"])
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
	await _quadros(0.7)
	roberto.pv = 3
	Input.warp_mouse(Vector2(1900, 1060))


func _p_dama_transformacao() -> void:
	CenaTransformacao.pular = false
	await _salao()
	var roberto: Combatant = null
	for e in room.enemies:
		if e.name == "Roberto Ghular":
			roberto = e
	_marca()
	room._show_attack(room.player, roberto, {"ok": true, "hit": true, "damage": 3, "crit": false, "blocked": false})
	await _quadros(dur)


func _p_dama_morte() -> void:
	CenaTransformacao.pular = true
	await _salao()
	var rob: Combatant = null
	for e in room.enemies:
		if e.name == "Roberto Ghular":
			rob = e
	room._show_attack(room.player, rob, {"ok": true, "hit": true, "damage": 3, "crit": false, "blocked": false})
	await _quadros(3.0)
	var cd: ChefeDama = room.chefe_dama
	for f in cd.flores:
		if f["estado"] == "fechada":
			cd._abrir(f, true)
		cd._murchar(f)
	await _quadros(2.0)
	room.popups.clear()
	room.combat_log.clear()
	_marca()
	var c := CenaMorteDama.new()
	room.add_child(c)
	c.tocar(room, room._dama_modelo())
	await _quadros(dur)


func _p_dama_fim() -> void:
	Cinema.modo_global = Cinema.Modo.FAIXAS
	Missao1.local = "cripta"
	for m in ["cripta_trecho2", "cripta_trecho3", "cripta_trecho4", "dama_surgiu"]:
		Missao1.marcar(m)
	Progresso.autosave_ativo = false
	room = load(Missao1.CENA_LOCAL).instantiate()
	root.add_child(room)
	for i in 6:
		await process_frame
	var dama: Combatant = null
	for e in room.enemies:
		if e.name == "Dama de Sangue":
			dama = e
	var base: Vector2 = dama.pos
	room.party[0].pos = base + Vector2(120, 330)
	room.party[1].pos = base + Vector2(-130, 330)
	room.party[2].pos = base + Vector2(330, 400)
	room.player = room.party[0]
	for m in room.party:
		room.follow_paths.erase(m)
	room.camera.position = room._iso(base + Vector2(100, 200))
	room.camera.zoom = Vector2(1.5, 1.5)
	for e in room.enemies:
		if e != dama:
			e.pv = 0
	dama.pv = int(dama.max_pv * 0.3)
	room._start_combat()
	await _quadros(1.6)
	_marca()
	room.iniciar_fim(dama)
	await _quadros(dur)

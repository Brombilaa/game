extends "res://scripts/exploration/test_room.gd"
# Parque da missão 1: a sala inicial do jogo (Léo, 30/10/2026). Reaproveita tudo da sala de
# teste (grupo, combate, HUD, inventário) e troca só o cenário: o fundo 3D aprovado, as
# colisões, as pistas e o gatilho do combate vêm de `data/cenarios/parque.json` (Scenario).
# O fundo tem projeção própria (48 × 18,13 px por unidade), por isso `_iso` e `_uniso` mudam.
# Pistas: clique no objeto, o grupo anda até perto e o texto aparece; a árvore só depois das
# outras. Depois da árvore, dois Zumbis de Sangue atacam; na vitória toca a cena da morte do Caio (CenaRoteiro,
# data/cenas). Os diálogos dos NPCs ainda não existem.

const SCENARIO_ID := "parque"
const BOUNDS_PAD := 64.0  # espessura das paredes invisíveis na borda do plano
const BIG_PROPS := ["van", "lago", "lago_2", "lago_3", "lago_4", "arvore", "mata_1", "mata_2", "arbusto_4"]  # paredes: bloqueiam também a visão (Léo: van e arbustos atrás da árvore)
const NPC_RADIUS := 14.0
const NPC_NAMES := {"caio": "Caio", "leticia": "Letícia", "tristan": "Tristan", "mark": "Mark", "julia": "Júlia", "medico": "Socorrista", "geraldo": "Geraldo", "ghular": "Ghular"}
# Figuras provisórias. O pessoal do celeiro (Léo, 19/11) tem cores diferentes até ganhar modelo 3D.
const NPC_COLORS := {"caio": Color("#46628a"), "leticia": Color("#885050"), "tristan": Color("#4a4d52"), "mark": Color("#5d5a3a"),
	"julia": Color("#6a4f78"), "medico": Color("#c9c2b0"), "geraldo": Color("#7a766c"),
	"ghular": Color("#3e4c5e")}
var caio3d := IdleSheet.new("caio3d", "caio3d")  # Caio: só a animação de parado (morre no primeiro mapa)

const DOT_RADIUS := 6.0  # bolinha da pista, em px do desenho
const MALHA_MARGEM := 9.0  # folga em volta do contorno da pista, em px da tela de 960x540 (Léo, 15/11: área clicável junto ao contorno e maior)
const DOT_HIT := 14.0  # raio em que o clique na bolinha vale (px do desenho)
const CLUE_NEAR := 260.0  # a bolinha ganha um anel quando o controlado chega perto
const STAND_FACTOR := 0.85  # distância de parada, em fração do raio da pista
const DUSK_TINT := Color(0.95, 0.55, 0.2, 0.1)  # véu do fim de tarde, 17h: sol baixo, laranja nas áreas claras (Léo, 05/11; provisório)
const DUSK_COOL := Color(0.16, 0.14, 0.42, 0.07)  # penumbra fria que escurece e esfria o conjunto (sombras azuladas)
const VOID_COLOR := Color(0.078, 0.07, 0.063)  # além da névoa do fundo estendido
const CAMERA_ZOOM := 1.5  # zoom inicial da câmera (a roda do mouse muda); câmera aproximada: o fundo estendido cobre o que ela mostra (Léo, 30/10)
const VIGNETTE_SIZE := 128  # textura da vinheta, esticada sobre a tela
const VIGNETTE_STRENGTH := 0.4
const FRAME_BG := Color(0.063, 0.043, 0.031, 0.95)
# Cenário 3D ao vivo (Léo, 08/11/2026: migração completa para o parque 3D). O fundo assado e os recortes de
# oclusão ficam só como reserva (USE_WORLD3D = false). A projeção é a mesma: 1 unidade 3D = 64 px do plano.
const USE_WORLD3D := true
const PARQUE3D := preload("res://scenes/exploration/parque3d.tscn")
const P3D := preload("res://scripts/exploration/parque3d.gd")
const PX_UNIT := 67.88  # px do desenho por unidade 3D, nos eixos da câmera (48 / sqrt(0.5))
const NEVOA_FORCA := 0.15  # névoa de distância do protótipo JS (1 = igual). Léo, 08/11: "muito forte e num png forte"; antes 0,6 (modelo C)
const NEVOA_BAIXA := 0.3  # névoa rente ao chão, só até a canela e em fiapos (antes 0,55 até a cintura)
const CARD_LIFT := 0.3  # cartão adiantado na direção da câmera: a sola não afunda no chão (não muda o lugar na tela)

var scenario: Scenario
var backdrop: Texture2D
var extended: Texture2D  # fundo com terreno e lago além do mapa
var occluder_textures := {}  # id -> recorte do fundo
var seen_clues: Array[String] = []
var hover_forcado := ""  # só para capturas
var pista_malhas := {}
var pending_clue := ""
var dialog_layer: CanvasLayer
var dialog_clue := ""
var dialog_paginas: Array = []  # pista com várias imagens (as 7 fichas): o clique vira a página até a última
var dialog_pg := 0
var dialog_base := ""
var dica_pista := DicaPista.new()  # dica falada quando o jogador não acha pista essencial (Léo, 30/11)
var falas: FalasSoltas  # quando o grupo fala sozinho na exploração (Léo, 15/11)
var caixa: CaixaFala  # falas curtas com retrato depois das pistas (Léo, modelo C, 15/11)
var dialog_text: Label
var dialog_image: TextureRect
var vignette: Texture2D
var world3d: Node3D  # parque3d.gd embutido
var luz_dinamica: LuzDinamica  # lanterna do líder e luzes vivas (luz_dinamica.gd)
var cards: Array[MeshInstance3D] = []  # cartões dos personagens no 3D, reaproveitados a cada quadro
var blobs: Array[MeshInstance3D] = []  # sombra de contato sob cada cartão
var cards_used := 0
var agentes := {}  # personagem (Combatant) ou id do NPC -> Agente3D, modelo 3D com esqueleto
var agentes_usados := {}  # personagens com modelo desenhado neste quadro
var drawing_key: Variant = null  # personagem (ou id do NPC) sendo desenhado, para a folha achar o modelo dele


func _ready() -> void:
	if _area_id() == SCENARIO_ID:
		DiarioMiguel.esteve(SCENARIO_ID)  # a página do parque aparece no caderno do Miguel
	pathfinder = _novo_pathfinder()
	scenario = Scenario.load_id(_scenario_id())
	assert(scenario.ok(), "\n".join(scenario.errors))
	for id in scenario.npcs_ocultos:
		npc_fora[id] = true  # entra só quando a cena chama ("entrar")
	room_descanso.load_points(scenario.descansos)  # a Van é o ponto de descanso (Léo, 20/11)
	if scenario.backdrop_path != "":
		backdrop = load(scenario.backdrop_path)
	if scenario.extended_path != "":
		extended = load(scenario.extended_path)
	for o in scenario.occluders:
		occluder_textures[o["id"]] = load(o["arquivo"])
	_load_layout()
	if Missao1.tem("caio_morreu"):  # voltando ao parque depois da cena: o Caio caído e a Letícia em choque
		npc_pose["caio"] = {"anim": "death", "inicio": -100000, "dur": 3.0}
		npc_choque["leticia"] = true
	if USE_WORLD3D:
		world3d = _criar_mundo3d()
		add_child(world3d)
	super()
	var corners := [_iso(Vector2.ZERO), _iso(Vector2(scenario.size.x, 0)), _iso(Vector2(0, scenario.size.y)), _iso(scenario.size)]
	camera.zoom = Vector2(CAMERA_ZOOM, CAMERA_ZOOM)
	if extended:  # a câmera nunca sai da imagem estendida
		var top_left := scenario.extended_pos - scenario.backdrop_origin
		camera.limit_left = int(top_left.x)
		camera.limit_top = int(top_left.y)
		camera.limit_right = int(top_left.x) + extended.get_width()
		camera.limit_bottom = int(top_left.y) + extended.get_height()
	else:
		camera.limit_left = int(corners[2].x) - 16
		camera.limit_right = int(corners[1].x) + 16
		camera.limit_top = int(corners[0].y) - 16
		camera.limit_bottom = int(corners[3].y) + 16
	vignette = _make_vignette()
	_build_dialog()
	caixa = CaixaFala.new()
	add_child(caixa)
	if world3d:
		fx.muzzle_at = _arma3d
		luz_dinamica = LuzDinamica.new()
		luz_dinamica.host = self
		add_child(luz_dinamica)
	fx.chest_px = _chest_px
	var salvo := Progresso.tomar_pendente()
	if not salvo.is_empty():  # veio de Continuar, Carregar ou do Game Over
		Progresso.aplicar(self, salvo)
		_reset_follow_offsets(Vector2.RIGHT)
		camera.position = _iso(player.pos)
	_aquecer_rotas()
	Progresso.autosalvar(self, _area_id(), _place_label())


# Monta já as grades de rota dos tamanhos de personagem do lugar (só os cenários em grade têm o que aquecer).
func _aquecer_rotas() -> void:
	if pathfinder is PathfinderGrade:
		var raios := {}
		for u in party + enemies:
			raios[u.radius] = true
		(pathfinder as PathfinderGrade).aquecer(raios.keys())
	# Malhas e pontos de cada pista: antes eram achados no primeiro quadro em que a pista aparecia (42 ms na fazenda,
	# quando uma pista oculta era liberada) ou no primeiro mouse sobre ela.
	if world3d != null and world3d.has_method("malhas_em"):
		for cid in scenario.clues:
			if not _malhas_pista(cid).is_empty():
				_pontos_pista(cid)


# Id do lugar no save (o mesmo dos dados em data/cenarios).
func _area_id() -> String:
	return SCENARIO_ID


func _step_surface() -> String:
	return "grass"  # o parque é terra e grama


var pista_gatilho := ""  # pista cujo gatilho está rodando agora (o combate que ela dispara a tira do autosave)


# Autosave no início do combate, com o grupo como estava antes dele.
func _start_combat(surprise_side: int = -1) -> void:
	if caixa != null and caixa.ocupada:  # uma fala solta no ar não atravessa o combate
		caixa.parar()
	Progresso.autosalvar(self, _area_id(), _place_label(), pista_gatilho)
	super(surprise_side)


# Game Over volta ao último autosave; sem save utilizável, recomeça o lugar.
func _voltar_ao_save() -> void:
	if not Progresso.carregar(get_tree(), SaveSlots.AUTO):
		super()


# Pontos de extensão para os outros lugares da missão (local3d.gd herda o parque inteiro).
func _scenario_id() -> String:
	return SCENARIO_ID


func _novo_pathfinder() -> Pathfinder:
	return Pathfinder.new()


func _criar_mundo3d() -> Node3D:
	var w := PARQUE3D.instantiate()
	w.embutido = true
	w.nevoa_forca = NEVOA_FORCA
	w.nevoa_baixa = NEVOA_BAIXA
	w.recortes = scenario.recortes
	if OS.get_environment("NEVOA") != "":  # comparação de modelos de névoa: "forca,baixa"
		var v := OS.get_environment("NEVOA").split(",")
		w.nevoa_forca = float(v[0])
		w.nevoa_baixa = float(v[1])
	return w


# Depois do combate da árvore toca a cena `cutscene_depois` do gatilho, se houver, e o grupo segue para a
# delegacia (história #8).
func _on_combat_ended(result: TurnManager.Result) -> void:
	super(result)
	if result != TurnManager.Result.VICTORY:
		return
	var espera := 2.5
	if cena_depois != "" and CenaRoteiro.existe(cena_depois):
		var c := cena_depois
		cena_depois = ""
		if not teste_depois.is_empty():  # restos dos zumbis: passou = a versão completa da cena, falhou = a superficial
			var t := teste_depois
			teste_depois = {}
			await get_tree().create_timer(1.0).timeout
			var r: Dictionary = await _tentar_teste("parque_restos_zumbis", t)
			_show_dialog("", TestePericia.texto(r), "")
			while dialog_layer.visible:
				await get_tree().process_frame
			if not r.get("passou", false) and CenaRoteiro.existe(str(t.get("cena_falha", ""))):
				c = str(t["cena_falha"])
		await get_tree().create_timer(1.0).timeout  # o último golpe termina antes de a cena começar
		await tocar_cena(c)
		espera = 0.0
	if _proximo_apos_vitoria() != "":
		_ir_para(_proximo_apos_vitoria(), "", "O grupo segue para a delegacia.", espera)


func _proximo_apos_vitoria() -> String:
	return Missao1.DEPOIS_DO_PARQUE


var teste_depois := {}  # teste de perícia que decide a versão da cena de depois (restos dos zumbis)
var cena_depois := ""  # cena (data/cenas) que toca quando o combate do gatilho termina em vitória
var cena: CenaRoteiro  # cena com roteiro tocando agora
var npc_pose := {}  # id do NPC -> {"anim", "inicio" (ms), "dur" (s)}: animação pedida pela cena
var npc_dir := {}  # id do NPC -> CharacterSheet.Dir (a cena vira o NPC)
var npc_andando := {}  # id do NPC -> true enquanto a cena o faz andar
var npc_fora := {}  # NPCs que a cena tirou de vez
var npc_choque := {}  # NPCs em choque: tremem no lugar (a Letícia depois da morte do Caio)
var cena_criatura := {}  # criatura -> {"anim", "inicio" (ms), "dur" (s), "laco"}: animação pedida pela cena
var indo_para := ""  # lugar para onde a transição está levando o grupo ("" = nenhuma em andamento)


# Escurece a tela com uma linha de texto e abre o próximo lugar (cena local3d).
func _ir_para(local: String, chegada: String, texto: String, espera := 0.0) -> void:
	if indo_para != "":
		return
	indo_para = local
	for cid in scenario.deducoes(seen_clues):  # o que ficou sem examinar vira dedução do grupo no diário
		Diario.deduzir(_diario_lugar(), cid, str(scenario.clues[cid]["resumo"]))
	busy = true
	path = PackedVector2Array()
	var camada := CanvasLayer.new()
	camada.layer = 90
	add_child(camada)
	var preto := ColorRect.new()
	preto.color = Color(0, 0, 0, 0)
	preto.set_anchors_preset(Control.PRESET_FULL_RECT)
	preto.mouse_filter = Control.MOUSE_FILTER_STOP
	camada.add_child(preto)
	var rotulo := Label.new()
	rotulo.text = texto
	rotulo.set_anchors_preset(Control.PRESET_FULL_RECT)
	rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rotulo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rotulo.add_theme_font_size_override("font_size", 18)
	rotulo.add_theme_color_override("font_color", Color(0.93, 0.89, 0.8, 0.0))
	preto.add_child(rotulo)
	var t := create_tween()
	if espera > 0.0:
		t.tween_interval(espera)
	t.tween_property(preto, "color:a", 1.0, 0.9)
	t.tween_property(rotulo, "theme_override_colors/font_color:a", 1.0, 0.4)
	t.tween_interval(1.1)
	await t.finished
	var ao_parque := local == "parque"  # o bar leva à praça: o parque é a cena própria, sem lugar em Missao1.local
	Missao1.local = "" if ao_parque else local
	Missao1.chegada = chegada
	if is_inside_tree() and get_tree().current_scene == self:
		Scenes.go(get_tree(), Missao1.CENA_PARQUE if ao_parque else Missao1.CENA_LOCAL)


# Paredes e coberturas a partir das colisões do cenário; o grupo começa na entrada.
func _load_layout() -> void:
	var size := scenario.size
	walls.clear()
	walls.append(Rect2(-BOUNDS_PAD, -BOUNDS_PAD, size.x + BOUNDS_PAD * 2.0, BOUNDS_PAD))
	walls.append(Rect2(-BOUNDS_PAD, size.y, size.x + BOUNDS_PAD * 2.0, BOUNDS_PAD))
	walls.append(Rect2(-BOUNDS_PAD, 0, BOUNDS_PAD, size.y))
	walls.append(Rect2(size.x, 0, BOUNDS_PAD, size.y))
	covers.clear()
	for cid in scenario.colliders:
		var rect: Rect2 = scenario.colliders[cid]
		if BIG_PROPS.has(cid):
			walls.append(rect)
		else:
			covers.append(Cover.new(rect, "partial", 20))
	door = Rect2(-1000, -1000, 1, 1)  # não há porta: nada fica escondido
	door_open = true
	enemies.clear()  # os cultistas só aparecem depois da árvore
	for i in party.size():
		party[i].pos = scenario.party_start[i]


# --- Projeção do fundo ----------------------------------------------------------------------

func _iso(p: Vector2) -> Vector2:
	return scenario.to_backdrop(p) - scenario.backdrop_origin


func _uniso(s: Vector2) -> Vector2:
	return scenario.from_backdrop(s + scenario.backdrop_origin)


func _place_label() -> String:
	return "PARQUE"


# Lugar e hora como aparecem no diário de pistas.
func _diario_lugar() -> String:
	return "PARQUE · 16h"


func _enemy_variant(_i: int) -> String:
	return CREATURE_VARIANT  # Zumbi de Sangue no lugar dos cultistas (Léo, 5/11)


# Os NPCs também bloqueiam o caminho.
func _obstacles(mover: Combatant = null, with_units := true) -> Array[Rect2]:
	var out := super(mover, with_units)
	for id in scenario.npcs:
		if npc_fora.has(id) or str(npc_pose.get(id, {}).get("anim", "")) == "death":
			continue  # corpo no chão não bloqueia (a criatura fica em cima do Caio)
		var npc: Vector2 = scenario.npcs[id]
		out.append(Rect2(npc - Vector2(NPC_RADIUS, NPC_RADIUS), Vector2(NPC_RADIUS, NPC_RADIUS) * 2.0))
	return out


# Minimapa: o parque inteiro conta como visto.
func _known_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	out.append(Rect2(Vector2.ZERO, scenario.size))
	return out


# --- Desenho ----------------------------------------------------------------------------------

# Vinheta suave: escurece só as bordas da tela, de forma que o centro fica intacto.
static func _make_vignette() -> Texture2D:
	var img := Image.create(VIGNETTE_SIZE, VIGNETTE_SIZE, false, Image.FORMAT_RGBA8)
	var c := (VIGNETTE_SIZE - 1) * 0.5
	for y in VIGNETTE_SIZE:
		for x in VIGNETTE_SIZE:
			var d := Vector2(x - c, y - c).length() / (c * 1.414)
			var a := smoothstep(0.45, 1.0, d) * VIGNETTE_STRENGTH
			img.set_pixel(x, y, Color(0.05, 0.02, 0.0, a))
	return ImageTexture.create_from_image(img)


func _draw() -> void:
	var _draw_t0 := Time.get_ticks_usec()
	var font := ThemeDB.fallback_font
	var view := get_canvas_transform().affine_inverse() * Rect2(Vector2.ZERO, get_viewport_rect().size)
	if world3d:
		_sync_camera3d()
		cards_used = 0
		agentes_usados.clear()
	else:
		draw_rect(view, VOID_COLOR)  # fora do parque é escuro, não o cinza do render
		if extended:
			draw_texture(extended, scenario.extended_pos - scenario.backdrop_origin)
		draw_texture(backdrop, -scenario.backdrop_origin)
	if mode == Mode.EXPLORATION:
		for e in enemies:
			if e.is_alive():
				_draw_range(e.pos, rules.perception_range(e, player), Color(PlaceholderArt.color("sangue_claro"), 0.35))
	_draw_overwatch()
	if mode == Mode.EXPLORATION:
		room_gear.draw_corpses()  # corpo com saque: brilho dourado no chão
	var items: Array = []
	for u in _drawn_units():
		items.append({"pos": u.pos, "unit": u})
	for npc_id in scenario.npcs:
		items.append({"pos": scenario.npcs[npc_id], "npc": npc_id})
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.pos.x + a.pos.y < b.pos.x + b.pos.y)
	# Oclusão: o recorte de cada objeto é desenhado logo antes do primeiro personagem que está na
	# frente dele (todos os de antes ficam cobertos; os da frente são desenhados depois, por cima).
	var after := {}  # índice do item -> recortes a desenhar depois dele
	for o in ([] if world3d else scenario.occluders):  # no 3D a profundidade já esconde quem está atrás
		var cut := items.size()
		for i in items.size():
			if Scenario.in_front(items[i].pos, o["rect"]):
				cut = i
				break
		if cut > 0:
			after[cut - 1] = after.get(cut - 1, []) + [o]
	for i in items.size():
		if items[i].has("unit"):
			_draw_unit(items[i].unit)
		else:
			_draw_npc(font, items[i].npc)
		for o in after.get(i, []):
			draw_texture(occluder_textures[o["id"]], o["pos"] - scenario.backdrop_origin)
	if world3d:
		_hide_unused_cards()
		for u in agentes:
			agentes[u].visible = agentes_usados.has(u)
	if mode == Mode.EXPLORATION:
		_draw_clue_hints()  # por cima dos recortes: a bolinha da árvore ficava escondida atrás da copa
	if mode != Mode.COMBAT:
		alvo_mira = null  # fora do combate ninguém fica contornado
	if mode == Mode.COMBAT:
		_apagar_destaques()
		_draw_preview(font)
	_draw_fx()
	_draw_san_tint()
	# Véu quente e vinheta cobrem o cenário e os personagens, mas ficam por baixo do HUD.
	if world3d == null:  # no 3D a luz e a névoa vêm da própria cena; o véu e a vinheta ficavam chapados por cima (Léo, 08/11)
		draw_rect(view, DUSK_COOL)
		draw_rect(view, DUSK_TINT)
		draw_texture_rect(vignette, view, false)
	_draw_hud(font)
	for p in popups:
		_draw_popup(font, p)
	_draw_usec = Time.get_ticks_usec() - _draw_t0


# Com a câmera aproximada o HUD é desenhado com a escala inversa ao zoom, para continuar do mesmo
# tamanho na tela: ponto da tela s vira s - origem do canvas, e o zoom devolve o tamanho.
func _hud_to_world() -> Transform2D:
	return Transform2D(0.0, -get_canvas_transform().origin)


# O HUD é desenhado com a escala inversa ao zoom (ver _draw_hud).
func _hud_draw_scale() -> Vector2:
	return Vector2.ONE / camera.zoom.x


# Afastar até o limite em que a câmera ainda cabe na imagem estendida (nunca mostra fora dela).
func _zoom_min() -> float:
	if extended == null:
		return 1.0
	var view := get_viewport_rect().size
	return maxf(1.0, maxf(view.x / extended.get_width(), view.y / extended.get_height()))


func _draw_hud(font: Font) -> void:
	if mode == Mode.CUTSCENE:
		return  # durante a cena com roteiro não há HUD
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE / camera.zoom.x)
	super(font)
	draw_set_transform(Vector2.ZERO)


# --- Parque 3D ----------------------------------------------------------------------------------

# Câmera 3D na mesma vista da Camera2D: o centro da tela cai no mesmo ponto do chão e o zoom vira o tamanho ortográfico.
func _sync_camera3d() -> void:
	var cam: Camera3D = world3d.camera
	var view := get_viewport_rect().size
	var xf := get_canvas_transform()
	var center := scenario.from_backdrop(xf.affine_inverse() * (view * 0.5) + scenario.backdrop_origin)  # sempre no nível do chão
	var target := Vector3(center.x / 64.0, 0.0, center.y / 64.0)
	cam.size = view.y / (xf.get_scale().y * PX_UNIT)
	cam.position = target + _to_camera() * P3D.DIST
	cam.look_at(target, Vector3.UP)


# Altura do piso (em unidades 3D) no ponto `p` da sala. O parque é plano; a cripta tem área elevada (local3d.gd).
func _altura(_p: Vector2) -> float:
	return 0.0


# Direção do chão para a câmera (azimute de 45°, elevação ELEV do parque3d).
func _to_camera() -> Vector3:
	var e: float = P3D.ELEV
	return Vector3(cos(e) * sin(PI / 4.0), sin(e), cos(e) * cos(PI / 4.0))


# Chamado pelas folhas (AnimSheet, IdleSheet, CreatureSheet) no lugar de desenhar no 2D: o quadro vira um
# cartão em pé nos pés do personagem, virado para a câmera, com a altura corrigida pela inclinação da câmera
# (assim ocupa na tela exatamente o mesmo lugar do desenho 2D).
func _sprite3d(tex: Texture2D, src: Rect2, pivot: Vector2, scale: float, flip: bool, pos: Vector2) -> void:
	if cards_used == cards.size():
		_new_card()
	var card := cards[cards_used]
	var blob := blobs[cards_used]
	cards_used += 1
	var cos_e := cos(P3D.ELEV)
	var w := src.size.x * scale / PX_UNIT
	var h := src.size.y * scale / (PX_UNIT * cos_e)
	(card.mesh as QuadMesh).size = Vector2(w, h)
	var m := card.material_override as ShaderMaterial
	var ts := tex.get_size()
	m.set_shader_parameter("folha", tex)
	m.set_shader_parameter("regiao", Vector4(src.position.x / ts.x, src.position.y / ts.y, src.size.x / ts.x, src.size.y / ts.y))
	m.set_shader_parameter("espelhar", flip)
	m.set_shader_parameter("contorno", drawing_key is Combatant and drawing_key == alvo_mira)  # alvo sob a mira
	var g := _uniso(pos)
	var feet := Vector3(g.x / 64.0, _altura(g), g.y / 64.0)
	var right := Vector3(cos(PI / 4.0), 0.0, -sin(PI / 4.0))
	var dx := (src.size.x * 0.5 - pivot.x) * scale / PX_UNIT * (-1.0 if flip else 1.0)
	var dy := (pivot.y - src.size.y * 0.5) * scale / (PX_UNIT * cos_e)
	card.position = feet + _to_camera() * CARD_LIFT + right * dx + Vector3(0.0, dy, 0.0)
	card.visible = true
	blob.position = feet + Vector3(0.0, 0.02, 0.0)
	blob.visible = true


const DIR_TELA := [Vector2(1, 0), Vector2(1, 0.5), Vector2(0, 1), Vector2(-1, 0.5), Vector2(-1, 0), Vector2(-1, -0.5), Vector2(0, -1), Vector2(1, -0.5)]  # CharacterSheet.Dir na tela


func _draw_unit(u: Combatant) -> void:
	drawing_key = u
	super(u)
	drawing_key = null


# Chamado pelo AnimSheet antes de desenhar a folha: se o personagem tem modelo 3D (Agente3D), o modelo faz a pose
# e a folha não é desenhada. A fase (quadro / total) mantém o mesmo tempo das animações do jogo.
func _modelos_3d() -> bool:
	return world3d != null


func _model3d(pasta: String, pos: Vector2, anim: String, fase: float, dir: CharacterSheet.Dir) -> bool:
	if world3d == null or drawing_key == null or not Agente3D.tem_modelo(pasta):
		return false
	var ag: Agente3D = agentes.get(drawing_key)
	if ag == null:
		ag = Agente3D.new(pasta)
		world3d.mundo.add_child(ag)
		agentes[drawing_key] = ag
	var g := _uniso(pos)
	ag.position = Vector3(g.x / 64.0, _altura(g), g.y / 64.0)
	var frente := _uniso(pos + DIR_TELA[dir] * 32.0) - g
	var golpe: Dictionary = golpes.get(drawing_key, {})
	var continua := false  # fase do golpe já vem do relógio (contínua)
	if not golpe.is_empty():
		var t := (Time.get_ticks_msec() - int(golpe["inicio"])) / 1000.0
		var g3: Array = GOLPE_3D[golpe["anim"]]
		var dur: float = golpe["duracao"]
		var f: float = g3[0] * t / golpe["mira"] if t < golpe["mira"] else g3[0] + (t - golpe["mira"]) * g3[2] / dur
		var alvo: Combatant = golpe["alvo"]
		if f >= g3[1] or not (drawing_key as Combatant).is_alive():
			golpes.erase(drawing_key)  # terminou o arremate (ou caiu no meio): volta à pose do jogo
		else:
			anim = golpe["anim"]
			fase = f
			continua = true
			if alvo.pos != (drawing_key as Combatant).pos:
				frente = alvo.pos - (drawing_key as Combatant).pos  # mira exata no alvo, não nas 8 direções
	ag.virar(atan2(frente.x, frente.y))
	# Postura de combate (Léo, 14/11, nível B): em combate, quem está de pistola fica parado e anda com ela em punho.
	# Escopeta e fuzil ainda não têm clipe de parado/andar armado no Mixamo, então seguem como antes.
	ag.postura_combate = mode == Mode.COMBAT and drawing_key is Combatant and str((drawing_key as Combatant).weapon.get("id", "")) == "pistola"
	if drawing_key is Combatant and ag.espada:  # espada na mão só com ela equipada (troca de arma em combate)
		ag.com_espada = str((drawing_key as Combatant).weapon.get("id", "")) == "espada"
	ag.pose(anim, fase, continua)
	ag.contorno(drawing_key is Combatant and drawing_key == alvo_mira)  # alvo sob a mira (ataque ou kit)
	if drawing_key is Combatant:
		ag.clarao(fx.white_alpha(drawing_key))
	agentes_usados[drawing_key] = true
	# Sombra de contato: reaproveita a mancha dos cartões (cartão escondido).
	if cards_used == cards.size():
		_new_card()
	cards[cards_used].visible = false
	blobs[cards_used].position = ag.position + Vector3(0.0, 0.02, 0.0)
	blobs[cards_used].visible = true
	cards_used += 1
	return true


# Golpes com modelo 3D (Léo, 08/11: combate dessincronizado). Antes a animação inteira era espremida na mira e o
# impacto vinha no último quadro, bem depois do tiro que se via. Agora a animação toca na velocidade dela, o impacto
# (dano, clarão, sangue) cai no quadro do disparo e o resto do movimento continua depois, até o fim do arremate.
# Animação -> [fase do disparo, fase em que o arremate termina, velocidade]. Fases medidas pelo movimento da mão
# direita nos clipes do Mixamo (pico de velocidade = golpe ou coice).
const GOLPE_3D := {
	"pistol_shoot": [0.6, 0.85, 1.5],
	"rifle_fire": [0.12, 0.45, 1.0],
	"punch": [0.27, 0.6, 1.0],
	"kick": [0.375, 0.7, 1.0],
	"attack": [0.5, 0.78, 1.33],  # Zumbi de Sangue: o segundo golpe, o mais forte
}
var golpes := {}  # Combatant -> {"anim", "inicio" (ms), "mira" (s), "duracao" (s do clipe), "alvo"}


# Animação de golpe do atacante quando ele tem modelo 3D; "" quando não tem (fica a mira de antes).
func _golpe3d(attacker: Combatant) -> String:
	if world3d == null or not agentes.has(attacker):
		return ""
	if _has_creatures() and enemies.has(attacker):
		return "attack"
	if enemies.has(attacker):
		return ""
	return ATTACK_ANIM.get(str(attacker.weapon.get("id", "")), "")


func _attack_aim(attacker: Combatant) -> float:
	var anim := _golpe3d(attacker)
	if anim == "" or not (agentes[attacker] as Agente3D).player.has_animation(anim):
		return super(attacker)
	var g3: Array = GOLPE_3D[anim]
	return g3[0] * (agentes[attacker] as Agente3D).player.get_animation(anim).length / g3[2]


func _attack_started(attacker: Combatant, target: Combatant, aim: float) -> void:
	var anim := _golpe3d(attacker)
	if anim == "" or not (agentes[attacker] as Agente3D).player.has_animation(anim):
		return
	var g3: Array = GOLPE_3D[anim]
	var dur: float = (agentes[attacker] as Agente3D).player.get_animation(anim).length
	golpes[attacker] = {"anim": anim, "inicio": Time.get_ticks_msec(), "mira": aim, "duracao": dur, "alvo": target}


# Altura do peito dos modelos 3D em px do desenho (medida nas capturas: agente ~78, Zumbi de Sangue ~100).
func _chest_px(u: Combatant) -> float:
	return 100.0 if _has_creatures() and enemies.has(u) else 78.0


func _flash_in_3d(u: Combatant) -> bool:
	return agentes_usados.has(u)


# Onde está a arma (mão direita do modelo) em coordenadas de desenho, para o clarão do tiro sair dela.
func _arma3d(u: Combatant) -> Vector2:
	var ag: Agente3D = agentes.get(u)
	if world3d == null or ag == null or not ag.visible:
		return Vector2.INF
	var mao := ag.boca_arma()
	var cam: Camera3D = world3d.camera
	if cam.is_position_behind(mao):
		return Vector2.INF
	var tela := cam.unproject_position(mao) * (get_viewport_rect().size / Vector2(world3d.mundo.size))
	return get_canvas_transform().affine_inverse() * tela


func _new_card() -> void:
	var card := MeshInstance3D.new()
	card.mesh = QuadMesh.new()
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/3d/shaders/personagem_cartao.gdshader")
	card.material_override = m
	card.rotation.y = PI / 4.0  # de frente para a câmera
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card.extra_cull_margin = 4.0
	world3d.mundo.add_child(card)
	cards.append(card)
	var blob := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.0, 1.0)
	blob.mesh = plane
	blob.material_override = _blob_material()
	blob.rotation.y = PI / 4.0
	blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world3d.mundo.add_child(blob)
	blobs.append(blob)


var _blob_mat: StandardMaterial3D
# Sombra de contato: mancha suave sob os pés (o Compatibility não tem sombra de contato nem decal).
func _blob_material() -> StandardMaterial3D:
	if _blob_mat:
		return _blob_mat
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5).length() / 31.5
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(0, 0, 0, a * a * 0.5))
	_blob_mat = StandardMaterial3D.new()
	_blob_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_blob_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_blob_mat.albedo_texture = ImageTexture.create_from_image(img)
	_blob_mat.disable_receive_shadows = true
	return _blob_mat


func _hide_unused_cards() -> void:
	for i in range(cards_used, cards.size()):
		cards[i].visible = false
		blobs[i].visible = false


# No 3D a sombra vem da mancha de contato embaixo do cartão; a elipse 2D ficaria por cima das árvores.
func _draw_cast_shadow(at: Vector2, height: float, radius: float) -> void:
	if world3d == null:
		super(at, height, radius)


# --- Cenas com roteiro (CenaRoteiro) ----------------------------------------------------------------

# Toca a cena data/cenas/<id>.json: o jogo para (sem HUD, sem clique), a cena conduz câmera e personagens e, no fim,
# o modo volta ao que era.
func tocar_cena(cena_id: String) -> void:
	var antes := mode
	mode = Mode.CUTSCENE
	busy = true
	path = PackedVector2Array()
	moving_unit = null
	follow_paths.clear()
	popups.clear()
	combat_log.clear()
	cena = CenaRoteiro.new()
	add_child(cena)
	cena.iniciar(self, cena_id)
	await cena.terminou
	cena_criatura.clear()
	cena.queue_free()
	cena = null
	mode = antes if antes != Mode.COMBAT else Mode.EXPLORATION
	busy = false
	queue_redraw()


# Conversa por perguntas (data/conversas.json, ex.: o bar): a lista fica na tela até o jogador encerrar. Cada pergunta é
# dita pelo controlado, a resposta toca na caixa de fala e vira entrada do diário (Conversa.registrar). `camada`: a
# camada do painel (a cena de cinema fica acima do jogo, então ela passa uma maior).
func conversa(conversa_id: String, camada := 97) -> void:
	var dados_c := Conversa.carregar(conversa_id)
	if dados_c.is_empty():
		return
	var painel := ConversaPerguntas.new()
	add_child(painel)
	painel.abrir(conversa_id, dados_c)
	painel.layer = camada
	while true:
		var esc: String = await painel.escolheu
		if esc == "":
			break
		var perg := Conversa.pergunta(dados_c, esc)
		var primeira := Conversa.registrar(conversa_id, dados_c, esc, _diario_lugar())
		painel.visible = false
		var falas: Array = [{"quem": player.name.to_lower(), "texto": str(perg["texto"])}]
		falas.append_array(perg.get("respostas", []))
		await caixa.sequencia(falas)
		if primeira:
			audio.play_sfx("clue_found")
		painel.atualizar()
		painel.visible = true
		if not CaixaFala.pular:
			painel.botoes[painel.ids.find(esc)].grab_focus()
	painel.queue_free()


func cena_pos(quem: Variant) -> Vector2:
	return quem.pos if quem is Combatant else scenario.npcs[quem]


func cena_mover(quem: Variant, p: Vector2) -> void:
	if quem is Combatant:
		walk_dist[quem] = walk_dist.get(quem, 0.0) + _iso(quem.pos).distance_to(_iso(p))
		quem.pos = p
	else:
		scenario.npcs[quem] = p


func cena_virar(quem: Variant, para: Vector2) -> void:
	var d := _iso(para) - _iso(cena_pos(quem))
	if d.length() < 0.5:
		return
	if quem is Combatant:
		facing8[quem] = CharacterSheet.dir_from_vector(d)
		facing[quem] = PlaceholderArt.dir_from_vector(d)
	else:
		npc_dir[quem] = CharacterSheet.dir_from_vector(d)


# Andar: no grupo, uma rota de mentira em follow_paths faz o desenho escolher a caminhada (_draw_unit).
func cena_andando(quem: Variant, sim: bool) -> void:
	if quem is Combatant:
		if sim:
			follow_paths[quem] = PackedVector2Array([quem.pos])
		else:
			follow_paths.erase(quem)
	elif sim:
		npc_andando[quem] = true
	else:
		npc_andando.erase(quem)


func cena_anim(quem: Variant, anim: String, dur: float, laco := false) -> void:
	if quem is Combatant and enemies.has(quem) and anim != "death":
		if anim == "":
			cena_criatura.erase(quem)
		else:
			cena_criatura[quem] = {"anim": anim, "inicio": Time.get_ticks_msec(), "dur": maxf(dur, 0.1), "laco": laco}
		return
	if quem is Combatant:
		if anim == "death":
			quem.pv = 0  # cai e fica no chão (a pose de morte do jogo)
		elif anim != "":
			nikolai_clock[quem] = {"anim": anim, "start": Time.get_ticks_msec()}
		return
	if anim == "":
		npc_pose.erase(quem)
	else:
		npc_pose[quem] = {"anim": anim, "inicio": Time.get_ticks_msec(), "dur": maxf(dur, 0.1)}


# Poça de sangue que cresce no chão do mundo 3D.
func cena_poca(p: Vector2, tamanho: float) -> void:
	if world3d == null:
		return
	var q := QuadMesh.new()
	q.size = Vector2(tamanho, tamanho)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.32, 0.015, 0.04, 0.88)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _textura_poca()
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.rotation_degrees = Vector3(-90, 0, 0)
	mi.position = Vector3(p.x / 64.0, _altura(p) + 0.05, p.y / 64.0)
	mi.scale = Vector3(0.1, 0.1, 0.1)
	mi.name = "poca_cena"
	world3d.mundo.add_child(mi)
	create_tween().tween_property(mi, "scale", Vector3.ONE, 3.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


# Mancha redonda de borda irregular (a poça não é um quadrado).
static func _textura_poca() -> Texture2D:
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var ondas: Array[float] = []
	for k in 5:
		ondas.append(rng.randf_range(0.04, 0.09))
	for y in n:
		for x in n:
			var v := Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5) / (n * 0.5)
			var ang := v.angle()
			var borda := 0.78
			for k in ondas.size():
				borda += ondas[k] * sin(ang * (k + 2) + k * 1.7)
			var a := 1.0 - smoothstep(borda - 0.08, borda, v.length())
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


# Animação da Criatura pedida pela cena (ataque, por exemplo); sem pedido, a escolha normal do jogo.
func _draw_creature(u: Combatant, at: Vector2, walking: bool, dist: float) -> void:
	var c: Dictionary = cena_criatura.get(u, {})
	if c.is_empty() or not u.is_alive():
		super(u, at, walking, dist)
		return
	var anim := str(c["anim"])
	var n := creature.frame_count(anim)
	var k := (Time.get_ticks_msec() - int(c["inicio"])) / 1000.0 / float(c["dur"])
	var f := int(k * n) % n if c.get("laco", false) else mini(int(k * n), n - 1)
	creature.draw(self, at, anim, f, facing8.get(u, CharacterSheet.Dir.SW))
	queue_redraw()


func cena_choque(quem: Variant, sim: bool) -> void:
	if quem is Combatant:
		return
	if sim:
		npc_choque[quem] = true
	else:
		npc_choque.erase(quem)


# Salto: o corpo sobe em arco (altura em unidades 3D) enquanto a posição no chão vai até o destino.
func cena_salto(quem: Variant, ate: Vector2, tempo: float, altura: float) -> void:
	var de := cena_pos(quem)
	if quem is Combatant:
		cena_virar(quem, ate)
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		cena_mover(quem, de.lerp(ate, k))
		var ag: Agente3D = agentes.get(quem)
		if ag and ag.modelo:
			ag.modelo.position.y = 4.0 * altura * k * (1.0 - k)
		queue_redraw(), 0.0, 1.0, tempo)
	await tw.finished


# Criatura que só existe na cena (não entra em combate): some quando a cena acaba.
func cena_surgir(tipo: String, p: Vector2) -> Combatant:
	var c: Combatant = cfg.make_enemy(tipo, p)
	enemies.append(c)
	return c


# NPC oculto entra em cena (o delegado Ghular chegando à delegacia).
func cena_entrar(quem: Variant) -> void:
	npc_fora.erase(quem)
	if agentes.has(quem):
		agentes[quem].visible = true


func cena_sumir(quem: Variant) -> void:
	if quem is Combatant:
		enemies.erase(quem)
		if agentes.has(quem):
			agentes[quem].queue_free()
			agentes.erase(quem)
	else:
		npc_fora[quem] = true
		npc_pose.erase(quem)
		if agentes.has(quem):
			agentes[quem].visible = false


# Durante a cena não há HUD, barras de vida nem pausa.
func _draw_health_bar(u: Combatant, at: Vector2) -> void:
	if mode != Mode.CUTSCENE:
		super(u, at)


func can_pause() -> bool:
	return mode != Mode.CUTSCENE and super()


func diario_pode_abrir() -> bool:
	return mode != Mode.CUTSCENE and not dialog_layer.visible and super()


# Objetivos do HUD: os "objetivos" de parque.json, no mesmo formato dos outros lugares (Objectives.from_data).
func _objectives() -> Array[Dictionary]:
	if scenario.objetivos.is_empty():
		return Objectives.build(scenario.clues, seen_clues, mode == Mode.COMBAT)
	return Objectives.from_data(scenario.objetivos, seen_clues, Missao1.tem, mode == Mode.COMBAT)


# Animação da Letícia (Léo, 21/11): parada nos mapas; na cripta, no altar (Laying Nodding) até a luta com a Dama e deitada
# (Sleeping Idle) durante a luta e na cena depois dela. Duração de cada clipe em segundos (leticia.res).
const LETICIA_DURACAO := {"idle": 6.0, "laying_nodding": 2.83, "sleeping_idle": 6.87}


# Roberto Ghular 3D (Léo, 01/12): farda na delegacia, manto na cripta; o mesmo esqueleto e a mesma biblioteca
# (roberto.res, tools/mixamo_biblioteca.gd -- roberto). Duração dos laços em segundos.
const ROBERTO_DURACAO := {"idle": 8.93, "walk": 2.33}
# Fase do golpe na animação de corte (Stabbing): o primeiro golpe da faca.
const ROBERTO_CORTE := 0.3


# Roberto Ghular de manto no combate da cripta: morre e fica no chão, corta durante a mira, anda ou fica parado.
func _draw_roberto3d(u: Combatant, at: Vector2, walking: bool) -> bool:
	if not _modelos_3d() or not Agente3D.tem_modelo("roberto_cultista3d"):
		return false
	var now := Time.get_ticks_msec()
	var anim := "walk" if walking else "idle"
	var fase := fmod(now / 1000.0 / ROBERTO_DURACAO[anim], 1.0)
	if not u.is_alive():
		if nikolai_clock.get(u, {}).get("anim", "") != "death":
			nikolai_clock[u] = {"anim": "death", "start": now}
		anim = "death"
		fase = minf((now - int(nikolai_clock[u]["start"])) / 1000.0 / 4.0, 0.999)  # a queda inteira em 4 s
	else:
		for job in fx.jobs:
			if job["attacker"] == u:
				anim = "attack"
				fase = CombatFx.aim_progress(job) * ROBERTO_CORTE
	return _model3d("roberto_cultista3d", at, anim, fase, facing8.get(u, CharacterSheet.Dir.SW))


func _anim_leticia() -> String:
	if _scenario_id() != "cripta":
		return "idle"
	return "sleeping_idle" if mode == Mode.COMBAT or Missao1.tem("cripta_vencida") else "laying_nodding"


# Caio e a Letícia têm modelo 3D; os outros NPCs ainda são figura provisória (corpo, cabeça e nome).
func _draw_npc(font: Font, npc_id: String) -> void:
	if npc_fora.has(npc_id):
		return
	var at := _iso(scenario.npcs[npc_id])
	_draw_cast_shadow(at, 86.0, 22.0)
	if npc_choque.has(npc_id):  # em choque: treme no lugar
		var t := Time.get_ticks_msec() / 1000.0
		at += Vector2(sin(t * 47.0) * 1.2, sin(t * 31.0) * 0.6)
		queue_redraw()
	if npc_id == "caio":
		drawing_key = npc_id
		var dir: CharacterSheet.Dir = npc_dir.get(npc_id, CharacterSheet.Dir.SE)
		var pose: Dictionary = npc_pose.get(npc_id, {})
		if not pose.is_empty():  # animação pedida pela cena (morte, dano...): toca uma vez e para no fim
			var f := clampf((Time.get_ticks_msec() - int(pose["inicio"])) / 1000.0 / float(pose["dur"]), 0.0, 0.999)
			if not _model3d("caio3d", at, str(pose["anim"]), f, dir):
				caio3d.draw(self, at, caio3d.frame_at(Time.get_ticks_msec()), dir)
		elif npc_andando.has(npc_id) and _model3d("caio3d", at, "walk", 0.0, dir):
			pass
		else:
			caio3d.draw(self, at, caio3d.frame_at(Time.get_ticks_msec()), dir)
		drawing_key = null
		queue_redraw()  # a respiração anima
		return
	if npc_id == "leticia" and _modelos_3d() and Agente3D.tem_modelo("leticia3d"):  # Letícia 3D (Léo, 21/11)
		drawing_key = npc_id
		var anim := _anim_leticia()
		var fase := fmod(Time.get_ticks_msec() / 1000.0 / float(LETICIA_DURACAO[anim]), 1.0)
		var ok := _model3d("leticia3d", at, anim, fase, npc_dir.get(npc_id, CharacterSheet.Dir.SE))
		drawing_key = null
		if ok:
			queue_redraw()  # a respiração anima
			return
	if npc_id == "ghular" and _modelos_3d() and Agente3D.tem_modelo("roberto_policial3d"):  # Roberto de farda (Léo, 01/12)
		drawing_key = npc_id
		var andando: bool = npc_andando.has(npc_id)
		var anim := "walk" if andando else "idle"
		var fase := fmod(Time.get_ticks_msec() / 1000.0 / ROBERTO_DURACAO[anim], 1.0)
		var ok := _model3d("roberto_policial3d", at, anim, fase, npc_dir.get(npc_id, CharacterSheet.Dir.SE))
		drawing_key = null
		if ok:
			queue_redraw()
			return
	draw_rect(Rect2(at + Vector2(-11, -66), Vector2(22, 60)), NPC_COLORS[npc_id])
	draw_rect(Rect2(at + Vector2(-8, -86), Vector2(16, 18)), Color("#d6b292"))
	var name_text: String = NPC_NAMES[npc_id]
	var width := font.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_string_outline(font, at + Vector2(-width * 0.5, -94), name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color(0.05, 0.03, 0.02))
	draw_string(font, at + Vector2(-width * 0.5, -94), name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.93, 0.89, 0.8))


# Brilho dourado sobre as pistas que ainda não foram vistas, quando o controlado está perto.
# Cada pista ainda não vista e já liberada ganha uma bolinha acima do objeto; é nela que se clica.
func _dot_pos(cid: String) -> Vector2:
	var c: Dictionary = scenario.clues[cid]
	return _iso(c.pos) + c.bolinha


func _draw_clue_hints() -> void:
	var available := scenario.available_clues(seen_clues)
	var pulse := 0.65 + 0.35 * sin(Time.get_ticks_msec() / 260.0)
	var hover: String = hover_forcado if hover_forcado != "" else (_clue_under(get_global_mouse_position()) if not _dialogo_aberto() else "")
	if hover == "" and not _dialogo_aberto():
		room_descanso.draw_hint(get_global_mouse_position())
	for cid in scenario.clues:
		if seen_clues.has(cid):
			if pista_malhas.has(cid) and not pista_malhas[cid].is_empty():
				world3d.destacar(cid, pista_malhas[cid], 0.0, 0.0)
			continue
		if _pista_oculta(cid):
			continue
		var at := _dot_pos(cid)
		var locked := not available.has(cid)
		var perto: bool = player.pos.distance_to(scenario.clues[cid].pos) <= CLUE_NEAR
		var ativa: bool = cid == hover
		var malhas := _malhas_pista(cid)
		if malhas.is_empty():
			_pista_bolinha(at, ativa, locked, perto, pulse)  # objetos sem malha própria no cenário mantêm a bolinha
		else:
			_pista_brilho(cid, malhas, at, ativa, locked, perto, pulse)
	queue_redraw()  # o brilho e a bolinha pulsam


func _apagar_destaques() -> void:
	for cid in pista_malhas:
		if not pista_malhas[cid].is_empty():
			world3d.destacar(cid, pista_malhas[cid], 0.0, 0.0)


func _pista_bolinha(at: Vector2, ativa: bool, locked: bool, perto: bool, pulse: float) -> void:
	var radius := DOT_RADIUS + (2.0 if ativa else 0.0)
	# A pista ainda bloqueada (a árvore, antes das outras) fica apagada: clicar só avisa.
	var tint := Color(0.84, 0.68, 0.36) if not locked else Color(0.66, 0.2, 0.2)
	var alpha := 1.0 if ativa else (pulse if not locked else 0.55)
	draw_circle(at, radius + 2.0, Color(0.05, 0.03, 0.02, 0.85))
	draw_circle(at, radius, Color(tint, alpha))
	if not locked and perto:
		draw_arc(at, radius + 5.0, 0.0, TAU, 24, Color(0.84, 0.68, 0.36, 0.5 * pulse), 1.0)


# Malhas 3D do objeto da pista (dados: "destaque": {"estado": "tapete"}, ou "nomes"/"raio"/"mat"/"max", ver Destaque3D). Vazio quando o cenário não é 3D ou a pista não declara.
func _malhas_pista(cid: String) -> Array:
	if not pista_malhas.has(cid):
		var c: Dictionary = scenario.clues[cid]
		var d: Dictionary = c.get("destaque", {})
		pista_malhas[cid] = world3d.malhas_em(Vector3(c.pos.x / 64.0, 0.0, c.pos.y / 64.0), d) if world3d != null and world3d.has_method("malhas_em") and not d.is_empty() else []
	return pista_malhas[cid]


func _rotulo_pista(at: Vector2, texto: String) -> void:
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var r := Rect2(at + Vector2(-w * 0.5 - 8.0, -46.0), Vector2(w + 16.0, 22.0))
	draw_rect(r, Color(0.05, 0.03, 0.02, 0.88))
	draw_rect(r, Color(0.84, 0.68, 0.36), false, 1.0)
	draw_string(font, r.position + Vector2(8.0, 16.0), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.93, 0.89, 0.8))


# Léo (13/11): o objeto respira um brilho dourado; com o mouse em cima o brilho abre, ganha borda branca e o rótulo "Examinar".
# Léo (30/11): o realce é FIXO e mais forte (brilho bem visível e uma borda branca fina sempre ligada, mais forte com o grupo perto)
# para ninguém perder pista em cenário escuro. A pista ainda bloqueada não brilha e o rótulo avisa.
const BRILHO_FIXO := 0.34  # provisório
const BRILHO_FIXO_PERTO := 0.46
const BORDA_FIXA := 0.3
func _pista_brilho(cid: String, malhas: Array, at: Vector2, ativa: bool, locked: bool, perto: bool, pulse: float) -> void:
	var base := 0.0 if locked else (BRILHO_FIXO_PERTO + 0.12 * pulse if perto else BRILHO_FIXO + 0.1 * pulse)
	var borda := 1.0 if ativa else (0.0 if locked else BORDA_FIXA)
	world3d.destacar(cid, malhas, borda, 0.5 if ativa else base, bool(scenario.clues[cid].get("extra", false)))
	if ativa:
		_rotulo_pista(at, "Examinar" if not locked else "Ainda não")


# --- Pistas ---------------------------------------------------------------------------------------

func _order_move(click: Vector2) -> void:
	if _dialogo_aberto():
		return
	pending_clue = ""
	room_descanso.pending = ""
	if room_descanso.click(get_global_mouse_position()):  # a Van: clique abre descansar e preparar rituais (Léo, 20/11)
		return
	var cid := _clue_under(get_global_mouse_position()) if mode == Mode.EXPLORATION else ""
	if cid != "":
		_go_to_clue(cid)
		return
	super(_nearest_free(click) if mode == Mode.EXPLORATION else click)


# Clique em cima de um obstáculo: em vez de ignorar, vai até o ponto livre mais próximo (contorna).
func _nearest_free(click: Vector2) -> Vector2:
	var obstacles := _obstacles(player)
	if pathfinder.find_path(player.pos, click, obstacles, player.radius).size() > 1:
		return click
	for ring in range(1, 26):
		var r := ring * 8.0
		var best := Vector2.INF
		var best_d := INF
		for k in 16:
			var spot := click + Vector2.from_angle(TAU * k / 16.0) * r
			if scenario.size.x < spot.x or scenario.size.y < spot.y or spot.x < 0.0 or spot.y < 0.0:
				continue
			var d := spot.distance_to(player.pos)
			if d < best_d and pathfinder.find_path(player.pos, spot, obstacles, player.radius).size() > 1:
				best = spot
				best_d = d
		if best != Vector2.INF:
			return best
	return click


# `mouse` está em px do desenho (get_global_mouse_position): vale o clique dentro da bolinha.
func _clue_under(mouse: Vector2) -> String:
	var best := ""
	var best_d := INF
	for cid in scenario.clues:
		if seen_clues.has(cid) or _pista_oculta(cid):
			continue
		var d := mouse.distance_to(_dot_pos(cid))
		if d <= DOT_HIT and d < best_d:
			best = cid
			best_d = d
	if best != "":
		return best
	var por_malha := _clue_under_malha(mouse)
	if por_malha != "":
		return por_malha
	# Objetos grandes (a árvore) também respondem ao clique no desenho todo: elipses [cx, cy, rx, ry]
	# em px do desenho, relativas ao pé da pista (Léo, 01/11/2026: clicar "bem na árvore").
	for cid in scenario.clues:
		if seen_clues.has(cid):
			continue
		var base := _iso(scenario.clues[cid].pos)
		for a in scenario.clues[cid].areas:
			var rel := mouse - (base + Vector2(float(a[0]), float(a[1])))
			if (rel.x * rel.x) / (float(a[2]) * float(a[2])) + (rel.y * rel.y) / (float(a[3]) * float(a[3])) <= 1.0:
				return cid
	return ""


# Pistas com malha 3D respondem ao clique no contorno que as destaca: o casco, na tela, dos pontos da malha mais uma folga.
func _clue_under_malha(mouse: Vector2) -> String:
	if world3d == null or world3d.camera == null or world3d.mundo.size.x < 64:  # sem render (testes headless) não há projeção
		return ""
	var tela := get_canvas_transform() * mouse
	var best := ""
	var best_d := INF
	for cid in scenario.clues:
		if seen_clues.has(cid) or _malhas_pista(cid).is_empty():
			continue
		var dec: Dictionary = scenario.clues[cid].get("destaque", {}).get("decalque", {})
		if not dec.is_empty():  # marca pintada no chão: vale o traço do contorno, não o retângulo todo
			if _clique_no_decalque(dec, tela) and best_d > 0.0:
				best = cid
				best_d = 0.0
			continue
		var casco := _casco_pista(cid)
		if casco.is_empty():
			continue
		var d := _dist_casco(tela, casco)
		if d <= MALHA_MARGEM and d < best_d:
			best = cid
			best_d = d
	return best


var _decalque_img := {}  # png -> Image


# O ponto da tela cai no chão (plano do decalque); acerta se há traço do contorno a até ~MALHA_MARGEM px dali.
func _clique_no_decalque(dec: Dictionary, tela: Vector2) -> bool:
	var png := str(dec["png"])
	if not _decalque_img.has(png):
		var tex := load(png) as Texture2D
		_decalque_img[png] = tex.get_image() if tex != null else null
	var img: Image = _decalque_img[png]
	if img == null:
		return false
	var cam: Camera3D = world3d.camera
	var vp := tela * (Vector2(world3d.mundo.size) / get_viewport_rect().size)
	var o := cam.project_ray_origin(vp)
	var n := cam.project_ray_normal(vp)
	var y := float(dec.get("y", 0.03))
	if absf(n.y) < 0.0001:
		return false
	var hit := o + n * ((y - o.y) / n.y)
	var lo: Array = dec["min"]
	var hi: Array = dec["max"]
	var u := (hit.x - float(lo[0])) / (float(hi[0]) - float(lo[0]))
	var v := (hit.z - float(lo[1])) / (float(hi[1]) - float(lo[1]))
	# folga em px da textura: MALHA_MARGEM px de tela ~ metros pela escala da câmera
	var m_por_px := cam.size / float(world3d.mundo.size.y) * (float(world3d.mundo.size.y) / get_viewport_rect().size.y)
	var folga := MALHA_MARGEM * m_por_px
	var rx := int(ceil(folga / (float(hi[0]) - float(lo[0])) * img.get_width()))
	var ry := int(ceil(folga / (float(hi[1]) - float(lo[1])) * img.get_height()))
	var cx := int(u * img.get_width())
	var cy := int(v * img.get_height())
	for dy in range(-ry, ry + 1, 2):
		for dx in range(-rx, rx + 1, 2):
			var px := cx + dx
			var py := cy + dy
			if px >= 0 and py >= 0 and px < img.get_width() and py < img.get_height() and img.get_pixel(px, py).a > 0.2:
				if Vector2(dx / float(maxi(rx, 1)), dy / float(maxi(ry, 1))).length() <= 1.0:
					return true
	return false


var _pista_cascos := {}  # id -> casco na tela; refeito quando a câmera anda
var _pista_cascos_chave: Variant = null


func _casco_pista(cid: String) -> PackedVector2Array:
	var cam: Camera3D = world3d.camera
	var chave: Variant = [cam.global_transform, cam.size, get_canvas_transform()]
	if chave != _pista_cascos_chave:
		_pista_cascos_chave = chave
		_pista_cascos.clear()
	if not _pista_cascos.has(cid):
		_pista_cascos[cid] = _casco(_para_tela(_pontos_pista(cid)))
	return _pista_cascos[cid]


var _pista_pontos := {}  # id -> PackedVector3Array (amostra dos vértices da malha, no mundo 3D)


func _pontos_pista(cid: String) -> PackedVector3Array:
	if _pista_pontos.has(cid):
		return _pista_pontos[cid]
	var out := PackedVector3Array()
	for m in _malhas_pista(cid):
		var mi := m as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var xf := mi.global_transform
		var bb := mi.get_aabb()
		for k in 8:  # os cantos da caixa garantem o contorno mesmo em malhas finas
			out.append(xf * (bb.position + bb.size * Vector3(k & 1, (k >> 1) & 1, (k >> 2) & 1)))
		for sf in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(sf)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var passo := maxi(1, vs.size() / 300)
			for i in range(0, vs.size(), passo):
				out.append(xf * vs[i])
	_pista_pontos[cid] = out
	return out


func _para_tela(pts: PackedVector3Array) -> PackedVector2Array:
	var cam: Camera3D = world3d.camera
	var k := get_viewport_rect().size / Vector2(world3d.mundo.size)
	var out := PackedVector2Array()
	for p in pts:
		if not cam.is_position_behind(p):
			out.append(cam.unproject_position(p) * k)
	return out


func _casco(pts: PackedVector2Array) -> PackedVector2Array:
	return Geometry2D.convex_hull(pts) if pts.size() >= 3 else pts


# 0 dentro do casco; fora, a distância até a borda.
func _dist_casco(p: Vector2, casco: PackedVector2Array) -> float:
	if casco.size() >= 3 and Geometry2D.is_point_in_polygon(p, casco):
		return 0.0
	var best := INF
	for i in casco.size():
		var a := casco[i]
		var b := casco[(i + 1) % casco.size()]
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)))
	return best


# Já está perto: examina. Senão anda até o ponto livre mais próximo do objeto e examina ao chegar.
func _go_to_clue(cid: String) -> void:
	var c: Dictionary = scenario.clues[cid]
	if player.pos.distance_to(c.pos) <= c.raio:
		_inspect(cid)
		return
	var spots: Array[Vector2] = []
	for k in 16:
		spots.append(c.pos + Vector2.from_angle(TAU * k / 16.0) * c.raio * STAND_FACTOR)
	spots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(player.pos) < b.distance_to(player.pos))
	for spot in spots:
		var route := pathfinder.find_path(player.pos, spot, _obstacles(player), player.radius)
		if route.size() > 1:
			pending_clue = cid
			_reset_follow_offsets(spot - player.pos, true)
			_start_move(player, route)
			return


func _process(delta: float) -> void:
	super(delta)
	_falas_soltas(delta)
	if mode != Mode.EXPLORATION:
		pending_clue = ""
	elif pending_clue != "" and path.is_empty() and moving_unit == null:
		var cid := pending_clue
		pending_clue = ""
		_inspect(cid)


# Falas soltas do grupo (Léo, 15/11): só com o jogador livre (sem combate, cena, transição, diálogo ou ação em curso).
func _falas_soltas(delta: float) -> void:
	if falas == null:
		falas = FalasSoltas.new(_area_id())
	var livre := mode == Mode.EXPLORATION and not busy and indo_para == "" and not _dialogo_aberto() \
		and not (diario_panel != null and diario_panel.open)  # com o caderno aberto ninguém fala
	var f := falas.tick(delta, livre, seen_clues)
	if not f.is_empty():
		caixa.sequencia(f["falas"], true)
		return
	var d := dica_pista.tick(delta, livre and not caixa.ocupada, scenario, seen_clues)
	if not d.is_empty():
		caixa.sequencia(d, true)


signal teste_escolhido(escolha: Dictionary)
var menu_teste: CanvasLayer  # a escolha de quem rola o teste de perícia (nulo = fechada)


# Texto da pista com as camadas de teste de perícia (d20), no parque e nos outros lugares. O texto do cenário é o
# superficial (guardado em "texto_base" para não trocar duas vezes). Uma pista tem `teste` (uma camada) ou `testes` (várias,
# da mais fácil à mais difícil): cada camada tem {"id", "pericias", "dt", "completo"}; passou = soma o texto completo e
# segue para a próxima camada; falhou = para aí (uma tentativa por camada, resultado salvo).
func _texto_com_testes(cid: String, c: Dictionary) -> String:
	var camadas: Array = []
	if not c.get("teste", {}).is_empty():
		camadas.append(c["teste"])
	camadas.append_array(c.get("testes", []))
	if camadas.is_empty():
		return str(c["texto"])
	if not c.has("texto_base"):
		c["texto_base"] = c["texto"]
	var base := str(c["texto_base"])
	if camadas.size() == 1:
		var r1: Dictionary = await _tentar_teste("%s_%s" % [Missao1.local, cid], camadas[0])
		return "%s\n\n%s" % [TestePericia.texto(r1), str(camadas[0]["completo"]) if r1.get("passou", false) else base]
	var partes: Array = [base]
	for i in camadas.size():
		var t: Dictionary = camadas[i]
		var r: Dictionary = await _tentar_teste("%s_%s_%s" % [Missao1.local, cid, str(t.get("id", i))], t)
		partes.append(TestePericia.texto(r) + ("\n" + str(t["completo"]) if r.get("passou", false) else ""))
		if not r.get("passou", false):
			break
	return "\n\n".join(partes)


# Rola (uma vez) o teste de `t` ({"pericias": [...], "dt": n}). O jogador escolhe quem rola antes do dado, vendo a DT e o
# bônus de cada agente (Léo, 22/11). Se o teste já foi feito, devolve o resultado salvo sem perguntar.
func _tentar_teste(id: String, t: Dictionary) -> Dictionary:
	var grupo: Array = []
	for u in party:
		grupo.append({"nome": u.name, "atributos": u.atributos, "classe": Ficha.classe_de(rules.cfg.game_data, u.personagem)})
	var pericias: Array = t.get("pericias", [])
	var dt := int(t.get("dt", 12))
	var escolha := {}
	var extra := TestePericia.bonus_pistas(t.get("bonus_se", []))
	if not TestePericia.feito(id) and not grupo.is_empty():
		escolha = await _escolher_quem_rola(pericias, dt, grupo, extra)
	var r := TestePericia.tentar(id, pericias, dt, grupo, _rng_teste(), 0, escolha, extra)
	if TestePericia.animar and r.has("dado") and not r.get("salvo", false):
		await _mostrar_dado(r)
	return r


# A tela do d20 rolando (TelaD20): o jogador vê o dado parar e a conta antes de ler o texto da pista.
func _mostrar_dado(r: Dictionary) -> void:
	busy = true
	var tela := TelaD20.new()
	add_child(tela)
	tela.montar(r)
	await tela.fechada
	busy = false


func _escolher_quem_rola(pericias: Array, dt: int, grupo: Array, extra := {}) -> Dictionary:
	if menu_teste != null:
		return {}
	busy = true
	path = PackedVector2Array()
	moving_unit = null
	menu_teste = CanvasLayer.new()
	menu_teste.layer = 86
	add_child(menu_teste)
	var fundo := ColorRect.new()
	fundo.color = Color(0, 0, 0, 0.62)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fundo.mouse_filter = Control.MOUSE_FILTER_STOP
	menu_teste.add_child(fundo)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	fundo.add_child(centro)
	var caixa := VBoxContainer.new()
	caixa.add_theme_constant_override("separation", 8)
	caixa.custom_minimum_size = Vector2(460, 0)
	centro.add_child(caixa)
	var nomes: Array = []
	for p in pericias:
		nomes.append("%s (%s)" % [TestePericia.PERICIAS[str(p)]["nome"], TestePericia.PERICIAS[str(p)]["atr"]])
	var tit := Label.new()
	tit.text = "Teste de %s · DT %d\nQuem rola o d20?" % [" ou ".join(nomes), dt]
	tit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tit.add_theme_font_size_override("font_size", 20)
	tit.add_theme_color_override("font_color", Color(0.93, 0.89, 0.8))
	caixa.add_child(tit)
	if not extra.get("rotulos", []).is_empty():  # "Você leu a agenda: +2" (valor já somado nos bônus abaixo)
		var dica := Label.new()
		dica.text = "\n".join(extra["rotulos"])
		dica.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dica.add_theme_color_override("font_color", Color(0.78, 0.64, 0.38))
		caixa.add_child(dica)
	for o in TestePericia.opcoes(pericias, grupo):
		var b := Button.new()
		b.text = "%s · %s  (bônus %+d)" % [o["quem"], TestePericia.PERICIAS[o["pericia"]]["nome"], int(o["bonus"]) + int(extra.get("extra", 0))]
		b.custom_minimum_size = Vector2(0, 40)
		b.pressed.connect(func(): teste_escolhido.emit(o))
		caixa.add_child(b)
	var escolha: Dictionary = await teste_escolhido
	menu_teste.queue_free()
	menu_teste = null
	busy = false
	return escolha


func _rng_teste() -> RandomNumberGenerator:
	var g := RandomNumberGenerator.new()
	g.randomize()
	return g



func _inspect(cid: String) -> void:
	var c: Dictionary = scenario.clues[cid]
	if not scenario.available_clues(seen_clues).has(cid):
		_show_dialog("", "Ainda há o que olhar no parque antes disso.", "")
		return
	if _trancada(c):
		_show_dialog("", c.texto_trancado, "")
		return
	c["texto"] = await _texto_com_testes(cid, c)
	_show_dialog(c.inspecao, c.texto, cid)


# Baú ou esconderijo trancado (GDD #19, mesma regra das portas): só abre com a chave achada no cenário, que fica na mochila.
func _trancada(c: Dictionary) -> bool:
	return str(c.get("chave", "")) != "" and inventory.count(str(c["chave"])) <= 0


# Pista que o cenário ainda não revelou (trecho escondido da cripta): sem bolinha e sem clique. A cena do local decide.
func _pista_oculta(_cid: String) -> bool:
	return false


func _show_dialog(image_path: String, text: String, cid: String) -> void:
	dialog_clue = cid
	dialog_text.text = text
	dialog_base = text
	dialog_paginas = []
	dialog_pg = 0
	dialog_image.texture = load(image_path) if image_path != "" and ResourceLoader.exists(image_path) else null
	dialog_image.visible = dialog_image.texture != null
	_ajustar_imagem_dialogo()
	if cid != "" and scenario.clues.has(cid) and scenario.clues[cid].get("inspecoes", []).size() > 1:
		dialog_paginas = scenario.clues[cid]["inspecoes"]
		_pagina_dialogo()
	dialog_layer.visible = true


# Imagem quadrada: caixa de 360x360; ficha ou página (bem mais larga que alta): 600 de largura, na altura da proporção.
func _ajustar_imagem_dialogo() -> void:
	var t := dialog_image.texture
	if t != null and t.get_width() > t.get_height() * 1.2:
		var h := 600.0 * t.get_height() / t.get_width()
		dialog_image.position = Vector2(180, 28 + (360.0 - h) * 0.5)
		dialog_image.size = Vector2(600, h)
	else:
		dialog_image.position = Vector2(300, 28)
		dialog_image.size = Vector2(360, 360)


func _pagina_dialogo() -> void:
	var pg: Dictionary = dialog_paginas[dialog_pg]
	dialog_image.texture = load(str(pg["imagem"]))
	dialog_image.visible = true
	_ajustar_imagem_dialogo()
	dialog_text.text = dialog_base + "\n(%d/%d · clique para %s)" % [dialog_pg + 1, dialog_paginas.size(), "a próxima" if dialog_pg + 1 < dialog_paginas.size() else "fechar"]


# Fecha a caixa de texto. Se era uma pista nova, registra e dispara o que vem depois dela.
func _dialogo_aberto() -> bool:
	return dialog_layer.visible or (caixa != null and caixa.ocupada)


func _close_dialog() -> void:
	dialog_layer.visible = false
	var cid := dialog_clue
	dialog_clue = ""
	if cid == "" or seen_clues.has(cid):
		return
	seen_clues.append(cid)
	Dicas.marcar("examinar")
	audio.play_sfx("clue_found")
	var c: Dictionary = scenario.clues[cid]
	var fichas: Array = c["inspecoes"]
	for i in range(fichas.size() - 1):  # uma entrada do diário por ficha; a última é a da pista (a mais recente)
		Diario.anotar(_diario_lugar(), "%s_%d" % [cid, i + 1], str(fichas[i]["texto"]), str(fichas[i]["imagem"]), str(fichas[i]["titulo"]))
	if not c["sem_diario"]:  # saque simples (geladeira, caixa) não é pista: não entra no diário
		Diario.anotar(_diario_lugar(), cid, c["texto"], c["inspecao"], "", bool(c.get("extra", false)))
	if c["perda_san"] > 0 or c["perturbadora"]:  # pista que perturba: quem leu (o líder) perde SAN
		room_combat._san_report({player: san.clue_read(player, {"perda_san": c["perda_san"]} if c["perda_san"] > 0 else c)}, "lê a pista")
	var achou := collect_items(c["da"])
	var fraq := Fraquezas.ao_examinar(rules.cfg.game_data, cid)  # a pista ensina uma fraqueza ou resistência
	fraq.append_array(Flores.ao_examinar())  # ou a resposta de uma das flores da luta final (anotações Flores)
	if not fraq.is_empty():
		hud.show_notice(((achou + " · ") if achou != "" else "") + "Diário: " + ", ".join(fraq))
	var falas := CaixaFala.falas_da_pista(scenario.id, cid)
	if not falas.is_empty():  # 2 a 4 falas do grupo reagindo à pista, antes do que vem depois dela
		await caixa.sequencia(falas)
	pista_gatilho = cid
	for trigger in scenario.triggers_after(cid):
		_run_trigger(trigger)
	pista_gatilho = ""
	queue_redraw()


func _gear_scarce() -> bool:
	return true  # a missão tem escassez de recursos (sugestão 7)


func _run_trigger(trigger: Dictionary) -> void:
	if trigger["tipo"] != "combate":
		return
	cena_depois = str(trigger.get("cutscene_depois", ""))
	teste_depois = trigger.get("teste_depois", {})
	for spec in trigger["inimigos"]:
		var p: Array = spec["pos"]
		enemies.append(cfg.make_enemy(spec["tipo"], Vector2(p[0], p[1])))
	# Cena antes do combate (Léo, 15/11: a criatura perto da van já começa atacando o Caio pelas costas). Só toca uma
	# vez: depois de carregar o autosave do combate a marca já existe e o combate começa direto.
	var antes := str(trigger.get("cutscene_antes", ""))
	var marca := str(trigger.get("marca_cena", ""))
	if antes != "" and CenaRoteiro.existe(antes) and (marca == "" or not Missao1.tem(marca)):
		var pista := pista_gatilho
		await tocar_cena(antes)
		pista_gatilho = pista  # o autosave do combate ainda não conta a pista como vista
		_start_combat(Combatant.Side.ENEMY)
		pista_gatilho = ""
		return
	_start_combat(Combatant.Side.ENEMY)  # emboscada: os inimigos agem todos primeiro


func _on_dialog_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if dialog_pg + 1 < dialog_paginas.size():
			dialog_pg += 1
			_pagina_dialogo()
			return
		_close_dialog()


# Caixa de texto embaixo e, para a inspeção, a imagem grande no centro da tela (decisão do Léo).
func _build_dialog() -> void:
	dialog_layer = CanvasLayer.new()
	dialog_layer.layer = 25
	dialog_layer.visible = false
	add_child(dialog_layer)
	var catcher := Control.new()
	catcher.set_anchors_preset(Control.PRESET_FULL_RECT)
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	catcher.gui_input.connect(_on_dialog_input)
	dialog_layer.add_child(catcher)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	catcher.add_child(dim)
	dialog_image = TextureRect.new()
	dialog_image.position = Vector2(300, 28)
	dialog_image.size = Vector2(360, 360)
	dialog_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dialog_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dialog_image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	dialog_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	catcher.add_child(dialog_image)
	var panel := PanelContainer.new()
	panel.position = Vector2(180, 410)
	panel.size = Vector2(600, 96)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = FRAME_BG
	style.set_border_width_all(2)
	style.border_color = party_hud.FRAME_OUTER
	style.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", style)
	dialog_text = Label.new()
	dialog_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialog_text.add_theme_font_size_override("font_size", 16)
	dialog_text.add_theme_color_override("font_color", Color(0.93, 0.89, 0.8))
	panel.add_child(dialog_text)
	catcher.add_child(panel)

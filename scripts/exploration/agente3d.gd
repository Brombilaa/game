class_name Agente3D
extends Node3D
# Personagem 3D de verdade dentro do parque (Léo, 08/11/2026: os cartões com as folhas ficavam com menos
# resolução que o cenário). Modelo com esqueleto do Mixamo + a biblioteca de animações (tools/mixamo_biblioteca.gd),
# com o mesmo sombreamento facetado do parque3d. O jogo continua mandando a animação e o quadro como fazia com
# as folhas (AnimSheet): aqui o quadro vira a fase da animação, então o tempo de cada golpe segue igual.

const BIBLIOTECA := "res://assets/3d/animacoes/mixamo.res"
const SHADER := "res://assets/3d/shaders/personagem_facetado.gdshader"
const P3D := preload("res://scripts/exploration/parque3d.gd")
const ALTURA := 2.2  # unidades 3D (herói de 128 px)
# Pés no chão (Léo, 13/11: "pés afundados em todos os cenários"). Os pisos dos cenários ficam de 1 a 3,5 cm acima do
# zero e o personagem pisava no zero; CHAO levanta todos. "pe" no modelo: quanto as animações da biblioteca baixam o
# pé em relação à pose de repouso (Fernando: 7,5 cm, medido pelos ossos do pé em idle e walk).
const CHAO := 0.035
# Modelo de cada folha (pasta do AnimSheet/IdleSheet, "criatura" para a CreatureSheet). Opcionais: boina (correção de
# tom da boina do Nikolai), biblioteca (animações próprias), textura (quando o FBX não traz embutida), altura e giro
# (modelo exportado olhando para trás).
const MODELOS := {
	"nikolai3d": {"modelo": "res://assets/3d/personagens/nikolai.glb", "boina": true, "armas": true},
	"fernando3d": {"modelo": "res://assets/3d/personagens/fernando.fbx", "armas": true, "pe": 0.075},
	# Miguel (Léo, 08/11): Breathing Idle do próprio FBX; as outras animações do Nikolai/Fernando transferidas para o esqueleto dele.
	"miguel3d": {"modelo": "res://assets/3d/personagens/miguel.fbx", "biblioteca": "res://assets/3d/animacoes/miguel.res", "armas": true, "espada": true,
		"bracos": {"origem": BIBLIOTECA, "ossos": ["LeftArm", "RightArm"],
			"anims": ["walk", "run", "crouch_walk", "crouch_idle"], "junto": {"idle": 8.0, "walk": -4.0, "run": -4.0, "crouch_walk": 6.0}}},
	# Caio: remodelado pelo Léo (08/11, versão corrigida v2, só com o idle do Mixamo; as outras animações vêm da biblioteca).
	"caio3d": {"modelo": "res://assets/3d/personagens/caio.fbx", "biblioteca": "res://assets/3d/animacoes/caio.res"},  # versão corrigida v2 (08/11): já de frente, posições na escala dele (caio.res)
	# Letícia (Léo, 21/11): policial da missão 1, 1,65 m (o Fernando tem 1,80 m). Idle próprio, deitada no altar e dormindo
	# (leticia.res, tools/mixamo_biblioteca.gd -- leticia); textura de 1024 px no mesmo acabamento de PC antigo dos outros.
	"leticia3d": {"modelo": "res://assets/3d/personagens/leticia.fbx", "biblioteca": "res://assets/3d/animacoes/leticia.res",
		"textura": "res://assets/3d/personagens/leticia_textura.tga", "altura": 2.017},
	# Roberto Ghular (Léo, 01/12): farda (delegacia) e manto (cripta), riggados no Blender com o mesmo esqueleto;
	# animações sem arma de fogo (roberto.res). Textura de 1024 px no ajuste de cor A.
	"roberto_policial3d": {"modelo": "res://assets/3d/personagens/roberto_policial.fbx", "biblioteca": "res://assets/3d/animacoes/roberto.res",
		"textura": "res://assets/3d/personagens/roberto_policial_textura.png", "altura": 2.2},
	"roberto_cultista3d": {"modelo": "res://assets/3d/personagens/roberto_cultista.fbx", "biblioteca": "res://assets/3d/animacoes/roberto.res",
		"textura": "res://assets/3d/personagens/roberto_cultista_textura.png", "altura": 2.2},
	# Léo, 08/11: Criatura e Caio no mesmo nível do Nikolai e do Fernando. Textura A (aprovada em 05/11); 2,0 m contra 1,8 m dos agentes.
	"criatura": {"modelo": "res://assets/3d/personagens/criatura.fbx", "biblioteca": "res://assets/3d/animacoes/criatura.res",
		"textura": "res://assets/3d/personagens/criatura_textura.png", "altura": 2.45},
}
# Distância (unidades 3D) de um ciclo completo de cada caminhada, medida pelo pé de cada modelo (Léo, 08/11: "algumas
# animações estão rápidas ao caminhar e outras lentas"). O ciclo anda pela distância percorrida no chão, então o pé não
# escorrega e a velocidade é a mesma em qualquer direção (antes contava a distância na tela, que muda com a direção).
const PASSADA := {
	"nikolai3d": {"walk": 1.93, "crouch_walk": 1.54, "pistol_walk": 2.09, "run": 2.15},
	"fernando3d": {"walk": 2.14, "crouch_walk": 1.71, "pistol_walk": 2.32, "run": 2.38},
	"miguel3d": {"walk": 2.23, "crouch_walk": 1.81, "pistol_walk": 2.42, "run": 2.49},
	"caio3d": {"walk": 2.23, "crouch_walk": 1.81, "pistol_walk": 2.42, "run": 2.49},
}
# Animações das folhas que ainda não existem no Mixamo: usam a mais próxima.
const TROCA := {"rifle_walk": "pistol_walk", "pickup": "pickup_object", "opening": "pickup_object", "pistol_aim_prov": "pistol_idle", "reload": "pistol_idle"}

static var relogio_teste := -1  # ms fixos para testes e capturas (-1 = relógio do jogo)
# Nível de refinamento (Léo, 14/11: "refinar animações"; protótipo para escolher). 0 = como estava; 1 = A, transições
# limpas (fase do passo continua, saída viva, giro com a cabeça na frente); 2 = B, A + postura de combate e peso do
# corpo; 3 = C, B + impacto (coice do tiro, reação ao dano, recarga com o corpo todo). Léo, 14/11: "B em tudo".
static var refino := 2
# Fase do ciclo em que o pé esquerdo está o mais à frente (contato), medida nos clipes do Mixamo (Fernando).
const CONTATO := {"walk": 0.271, "run": 0.208, "crouch_walk": 0.25, "pistol_walk": 0.208}
# Fase do disparo/golpe de cada animação (as mesmas do GOLPE_3D do parque) e o tranco de cada uma (graus).
const DISPARO := {"pistol_shoot": [0.6, 5.0], "rifle_fire": [0.12, 9.0], "punch": [0.27, 3.0], "kick": [0.375, 3.0]}
static var _libs := {}  # caminho -> AnimationLibrary, carregada uma vez
var modelo: Node3D
var player: AnimationPlayer  # guarda a biblioteca (duração e laço de cada animação); quem move o esqueleto é a árvore
var atual := ""
# Fluidez (Léo, 08/11: "ainda mais fluidas, estão duras"). O jogo manda a fase em degraus (quadro inteiro da folha,
# 6 a 22 por segundo) e trocava de animação de uma vez. Agora a fase anda contínua entre os degraus e cada troca de
# animação é uma mistura curta das duas (árvore: duas animações com busca de tempo e um Blend2).
const MISTURA := 0.22  # segundos de mistura numa troca de animação
const MISTURA_GOLPE := 0.1  # entrando num golpe: mais curta, para não atrasar o disparo
var arvore: AnimationTree
var _velha := ""  # animação que está saindo (congelada na fase em que estava)
var _fase_velha := 0.0
var _mistura := 1.0  # 0 = só a velha, 1 = só a atual
var _dur_mistura := MISTURA
var _fase := 0.0  # fase contínua desenhada
var _alvo := -1.0  # último degrau recebido
var _passo := 0.0  # tamanho do degrau (fase)
var _ritmo := 0.0  # fase por segundo, medida pelos degraus
var _mudou := 0  # ms da última troca de degrau
var _ultima_pose := -1
var _pasta := ""
var _andado := 0.0  # distância percorrida no chão (unidades 3D), para o ciclo da caminhada
var _ultima_pos := Vector3.INF
var _desvio := randf()  # cada personagem respira fora de sincronia com os outros
var esqueleto: Skeleton3D
var pistola: Node3D  # arma na mão direita (só os agentes; aparece nas animações de pistola)
var espingarda: Node3D  # escopeta/fuzil (animações de rifle)
var espada: Node3D  # espada ritual do Miguel (Léo, 29/11): na mão fora das animações de arma de fogo
var com_espada := false  # a área liga/desliga conforme a arma equipada (começa ligada em quem tem "espada" no MODELOS)
var _mao := -1
var _ultimo_giro := -1
var postura_combate := false  # armado e em combate: parado e andando com a arma em punho (refino >= 2)
var _vel := 0.0  # velocidade no chão (u/s) deste quadro
var _vel_s := 0.0  # a mesma, suavizada (para medir aceleração)
var _vel_saida := 0.0  # velocidade com que a caminhada que sai ainda avança durante a mistura
var _resta_giro := 0.0  # quanto falta para o corpo chegar ao giro pedido (rad)
var _w_giro := 0.0  # velocidade angular do giro (rad/s)
var _lead := 0.0  # a cabeça e o peito saem na frente do giro (rad)
var _inclina := 0.0  # inclinação do tronco pela aceleração (rad, + = para a frente)
var _recuo := 0.0  # tranco do tiro, 1 -> 0
var _recuo_forca := 5.0
var _dano_t := 99.0  # tempo desde a pancada (s)
var _dano_dir := Vector3.ZERO  # empurrão, no espaço do personagem
var _ultima_fase_golpe := -1.0
var _alterna := false  # o primeiro passo alterna de perna a cada partida


static func tem_modelo(pasta: String) -> bool:
	return MODELOS.has(pasta)


func _init(pasta: String) -> void:
	_pasta = pasta
	var info: Dictionary = MODELOS[pasta]
	modelo = (load(info["modelo"]) as PackedScene).instantiate()
	add_child(modelo)
	for a in modelo.find_children("*", "AnimationPlayer", true, false):
		a.free()
	esqueleto = modelo.find_children("*", "Skeleton3D", true, false)[0]
	_mao = esqueleto.find_bone("mixamorig_RightHand")
	var caminho: String = info.get("biblioteca", BIBLIOTECA)
	if not _libs.has(caminho):
		_libs[caminho] = load(caminho)
		if info.has("bracos"):
			_corrigir_bracos(_libs[caminho], info["bracos"], esqueleto)
	player = AnimationPlayer.new()
	esqueleto.get_parent().add_child(player)
	player.root_node = player.get_path_to(esqueleto.get_parent())
	player.add_animation_library("", _libs[caminho])
	player.active = false
	_montar_arvore(_libs[caminho])
	# Altura e pés no chão pela caixa da malha em repouso.
	var caixa := AABB()
	var primeiro := true
	for m in modelo.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		# Transformação até o modelo, somando os pais (o Roberto, exportado do Blender, tem o nó do esqueleto em escala 100).
		var tr := mi.transform
		var pai := mi.get_parent()
		while pai != null and pai != modelo:
			if pai is Node3D:
				tr = (pai as Node3D).transform * tr
			pai = pai.get_parent()
		var b := tr * mi.get_aabb()
		caixa = b if primeiro else caixa.merge(b)
		primeiro = false
	var k: float = info.get("altura", ALTURA) / maxf(caixa.size.y, 0.000001)
	modelo.scale = Vector3.ONE * k
	modelo.position.y = -caixa.position.y * k + CHAO + float(info.get("pe", 0.0))
	modelo.rotation.y = info.get("giro", 0.0)
	_facetar(info.get("boina", false), load(info["textura"]) if info.has("textura") else null)
	if info.get("armas", false):
		_armar(caixa.size.y / 1.8)


# Braços do Miguel (Léo, 13/11: "braços muito separados", depois "muito duro, com os braços muito na frente; têm que
# estar ao lado do corpo"). As animações vêm do Nikolai/Fernando (mixamo.res) e a pose de repouso do esqueleto do
# Miguel é outra, então as mesmas rotações locais deixavam os braços abertos e à frente do tronco. Aqui cada osso de
# `ossos` ganha, nos clipes de `anims` (caminhadas), a diferença entre o idle do próprio Miguel e o idle da biblioteca de
# origem: o braço parte da postura do Miguel e mantém o balanço da animação (vai para a frente e para trás, como no
# Fernando). Pistola, fuzil e golpes ficam como vieram, para as duas mãos continuarem juntas na arma. Feito uma vez, na biblioteca carregada (o arquivo .res não muda).
static func _corrigir_bracos(lib: AnimationLibrary, cfg: Dictionary, sk: Skeleton3D) -> void:
	var ref: Animation = (load(cfg["origem"]) as AnimationLibrary).get_animation("idle")
	var proprio := lib.get_animation("idle")
	var delta := {}
	for o in cfg["ossos"]:
		var caminho := NodePath("Skeleton3D:mixamorig_" + o)
		var tr := ref.find_track(caminho, Animation.TYPE_ROTATION_3D)
		var tp := proprio.find_track(caminho, Animation.TYPE_ROTATION_3D)
		if tr < 0 or tp < 0:
			continue
		delta[String(caminho)] = (proprio.track_get_key_value(tp, 0) as Quaternion) * (ref.track_get_key_value(tr, 0) as Quaternion).inverse()
	# Eixo da frente do corpo visto de cada ombro (osso-pai do braço): girar em torno dele fecha o braço sem levar a mão
	# para a frente nem para trás.
	var eixo := {}
	for lado in ["Left", "Right"]:
		var ombro := sk.get_bone_parent(sk.find_bone("mixamorig_%sArm" % lado))
		eixo[lado] = (sk.get_bone_global_rest(ombro).basis.inverse() * Vector3.FORWARD).normalized()
	var junto: Dictionary = cfg.get("junto", {})
	for nome in lib.get_animation_list():
		var a := lib.get_animation(nome)
		for t in a.get_track_count():
			if a.track_get_type(t) != Animation.TYPE_ROTATION_3D:
				continue
			var p := String(a.track_get_path(t))
			var d: Quaternion = delta.get(p, Quaternion.IDENTITY) if nome in cfg["anims"] else Quaternion.IDENTITY
			# `junto` = graus em torno da frente do corpo (positivo fecha, negativo abre), com o sinal de cada lado. Andar e correr
			# abrem 4° (Léo, 13/11: com 8° fechando, a mão atravessava a perna), sem dobrar o cotovelo.
			var lado := 1.0 if p.ends_with(":mixamorig_LeftArm") else (-1.0 if p.ends_with(":mixamorig_RightArm") else 0.0)
			if lado != 0.0 and junto.has(nome):
				d = Quaternion(eixo["Left" if lado > 0.0 else "Right"], deg_to_rad(float(junto[nome])) * lado) * d
			if d.is_equal_approx(Quaternion.IDENTITY):
				continue
			for k in a.track_get_key_count(t):
				a.track_set_key_value(t, k, d * (a.track_get_key_value(t, k) as Quaternion))


# Mesmo material do Nikolai do parque3d (shader facetado, tons medidos contra o JS); sem boina, os tons da boina ficam neutros.
func _facetar(boina: bool, textura: Texture2D) -> void:
	var sh := load(SHADER) as Shader
	for m in modelo.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s)
			var novo := ShaderMaterial.new()
			novo.shader = sh
			if mat is StandardMaterial3D:
				var st := mat as StandardMaterial3D
				var tex: Texture2D = textura if textura else st.albedo_texture
				novo.set_shader_parameter("textura", tex)
				novo.set_shader_parameter("usa_textura", tex != null)
				novo.set_shader_parameter("cor", (Color.WHITE if textura else st.albedo_color) * P3D.TOM_PERSONAGEM)
			novo.set_shader_parameter("tom_sol", P3D.SOL_PERSONAGEM)
			novo.set_shader_parameter("contraste", P3D.CONTRASTE_PERSONAGEM)
			novo.set_shader_parameter("luz_fria", P3D.LUZ_FRIA_PERSONAGEM)
			var cx := mi.mesh.get_aabb()
			novo.set_shader_parameter("altura_min", cx.position.y)
			novo.set_shader_parameter("altura_max", cx.end.y)
			if boina:
				novo.set_shader_parameter("tom_sol_boina", P3D.SOL_BOINA)
				novo.set_shader_parameter("tom_boina", P3D.TOM_BOINA)
				novo.set_shader_parameter("contraste_boina", P3D.CONTRASTE_BOINA)
			else:
				novo.set_shader_parameter("boina_inicio", 2.0)  # nunca
			mi.set_surface_override_material(s, novo)


# Duas animações (A sai, B entra), cada uma com busca de tempo, misturadas por um Blend2. Avançada à mão (delta 0).
func _montar_arvore(lib: AnimationLibrary) -> void:
	arvore = AnimationTree.new()
	esqueleto.get_parent().add_child(arvore)
	arvore.root_node = arvore.get_path_to(esqueleto.get_parent())
	arvore.add_animation_library("", lib)
	arvore.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var bt := AnimationNodeBlendTree.new()
	for k in ["a", "b"]:
		var an := AnimationNodeAnimation.new()
		an.animation = "idle"
		bt.add_node(k, an)
		bt.add_node("t" + k, AnimationNodeTimeSeek.new())
		bt.connect_node("t" + k, 0, k)
	bt.add_node("mix", AnimationNodeBlend2.new())
	bt.connect_node("mix", 0, "ta")  # "in": a que sai
	bt.connect_node("mix", 1, "tb")  # "blend": a que entra
	bt.connect_node("output", 0, "mix")
	arvore.tree_root = bt
	arvore.active = true


# Põe o corpo na animação `anim`, na fase `fase` (0 a 1) do ciclo. `continua`: a fase já vem contínua (golpes do
# combate, calculados pelo relógio); senão ela chega em degraus de quadro e aqui anda suave entre eles.
func pose(anim: String, fase: float, continua := false) -> void:
	if refino >= 2 and postura_combate:  # armado em combate: arma em punho parado e andando
		anim = {"idle": "pistol_idle", "walk": "pistol_walk"}.get(anim, anim)
	_reloading = anim == "reload"
	_fase_recarga = fase
	anim = TROCA.get(anim, anim)
	if not player.has_animation(anim):
		anim = "idle"
	if not player.has_animation(anim):
		return
	var agora := Time.get_ticks_msec() if relogio_teste < 0 else relogio_teste
	var dt := 0.0 if _ultima_pose < 0 else minf((agora - _ultima_pose) / 1000.0, 0.25)
	_ultima_pose = agora
	var a := player.get_animation(anim)
	var laco := a.loop_mode != Animation.LOOP_NONE
	var golpe := continua  # só os golpes do combate chegam com a fase pronta
	var chao := Vector3(position.x, 0.0, position.z)
	var passo_chao := 0.0
	if _ultima_pos != Vector3.INF:
		passo_chao = minf(chao.distance_to(_ultima_pos), 1.0)  # teleporte (troca de área) não conta
		_andado += passo_chao
	_ultima_pos = chao
	_vel = passo_chao / dt if dt > 0.0 else 0.0
	var passada: Dictionary = PASSADA.get(_pasta, {})
	var mudou := anim != atual
	if refino >= 1 and mudou and passada.has(anim):
		# A fase do passo não pula na troca: de uma caminhada para outra ela segue pelo ponto de contato do pé; saindo
		# do parado, o primeiro passo começa com os pés juntos (contato + 1/4 de ciclo) e alterna a perna.
		var f0: float
		if passada.has(atual) and CONTATO.has(atual) and CONTATO.has(anim):
			f0 = fposmod(_fase - CONTATO[atual] + CONTATO[anim], 1.0)
		else:
			_alterna = not _alterna
			f0 = fposmod(CONTATO.get(anim, 0.25) + (0.25 if _alterna else 0.75), 1.0)
		_andado = f0 * passada[anim]
	var passa_pistola := anim.begins_with("pistol")
	if not continua:
		if passada.has(anim):  # caminhada: pela distância andada
			fase = fposmod(_andado / passada[anim], 1.0)
			continua = true
		elif laco:  # parado em laço (respirar, mira): na velocidade do próprio clipe, não na da folha
			fase = fposmod(agora / 1000.0 / a.length + _desvio, 1.0)
			continua = true
	if mudou:
		if atual != "":
			_velha = atual
			_fase_velha = _fase
			_mistura = 0.0
			_dur_mistura = MISTURA_GOLPE if golpe else MISTURA
			if refino >= 1 and not golpe:
				# Parar leva mais tempo que partir: o corpo assenta; partir é rápido para o passo não atrasar.
				if passada.has(atual) and not passada.has(anim):
					_dur_mistura = 0.34
				elif passada.has(anim) and not passada.has(atual):
					_dur_mistura = 0.16
			_vel_saida = _vel_s if refino >= 1 else 0.0
		atual = anim
		_fase = fase
		_alvo = fase
		_ritmo = 0.0
		_passo = 0.0
		_mudou = agora
	elif continua:
		_fase = fase
	else:
		_suavizar(fase, laco, agora, dt)
	# A animação que sai continua viva durante a mistura (antes congelava e o pé parava de repente).
	if refino >= 1 and _mistura < 1.0 and _velha != "" and player.has_animation(_velha):
		var av := player.get_animation(_velha)
		if passada.has(_velha):
			_vel_saida *= exp(-dt / 0.2)  # o passo vai se esgotando
			_fase_velha += _vel_saida * dt / passada[_velha]
		else:
			_fase_velha += dt / maxf(av.length, 0.01)
		_fase_velha = fposmod(_fase_velha, 1.0) if av.loop_mode != Animation.LOOP_NONE else clampf(_fase_velha, 0.0, 0.999)
	_vel_s = lerpf(_vel_s, _vel, 1.0 - exp(-dt / 0.25)) if dt > 0.0 else _vel_s
	_mistura = minf(_mistura + dt / _dur_mistura, 1.0)
	var velha := _velha if _mistura < 1.0 and _velha != "" else anim
	if pistola:  # sem arma na mão, a animação de tiro parecia um gesto qualquer (Léo, 08/11: "animações estranhas")
		var com_arma := passa_pistola or (refino >= 2 and _mistura < 1.0 and velha.begins_with("pistol"))
		pistola.visible = com_arma
		espingarda.visible = anim.begins_with("rifle")
	if espada:
		espada.visible = com_espada and not passa_pistola and not anim.begins_with("rifle") and not (pistola and pistola.visible)
	var bt := arvore.tree_root as AnimationNodeBlendTree
	(bt.get_node("a") as AnimationNodeAnimation).animation = velha
	(bt.get_node("b") as AnimationNodeAnimation).animation = anim
	arvore.set("parameters/ta/seek_request", _tempo(velha, _fase_velha if velha != anim else _fase))
	arvore.set("parameters/tb/seek_request", _tempo(anim, _fase))
	# Suave nas pontas (smoothstep), para a mistura não começar nem parar de repente.
	arvore.set("parameters/mix/blend_amount", _mistura * _mistura * (3.0 - 2.0 * _mistura))
	arvore.advance(0.0)
	if refino >= 1:
		_extras(anim, fase, dt)
	_ajustar_armas(anim == "punch")


# --- Refinamento por cima da animação (refino >= 1) ---------------------------------------------------------------
# Gira o osso `nome` em torno de um eixo do personagem (X = esquerda, Y = cima, Z = frente), no espaço dele, seja
# qual for a orientação do esqueleto importado.
func _girar(nome: String, eixo: Vector3, rad: float) -> void:
	var i := esqueleto.find_bone("mixamorig_" + nome)
	if i < 0 or absf(rad) < 0.00001:
		return
	var base := (modelo.transform.basis * esqueleto.transform.basis).orthonormalized()
	var r := Quaternion((base.inverse() * eixo).normalized(), rad)
	var pai := esqueleto.get_bone_parent(i)
	var gp := esqueleto.get_bone_global_pose(pai).basis.get_rotation_quaternion() if pai >= 0 else Quaternion.IDENTITY
	esqueleto.set_bone_pose_rotation(i, gp.inverse() * r * gp * esqueleto.get_bone_pose_rotation(i))


func _tronco(frente: float, lado: float, giro: float) -> void:
	# `frente` (+ inclina para a frente), `lado` (+ para a esquerda) e `giro` (+ vira para a esquerda), repartidos pelo tronco.
	for o in [["Spine", 0.25], ["Spine1", 0.35], ["Spine2", 0.4]]:
		_girar(o[0], Vector3.RIGHT, frente * o[1])
		_girar(o[0], Vector3.BACK, -lado * o[1])
		_girar(o[0], Vector3.UP, giro * o[1])


func _extras(anim: String, fase: float, dt: float) -> void:
	# A: a cabeça e o peito saem na frente do giro; o corpo vai atrás.
	_lead = lerpf(_lead, clampf(_resta_giro, -1.1, 1.1) * 0.55, 1.0 - exp(-12.0 * dt)) if dt > 0.0 else _lead
	_girar("Spine2", Vector3.UP, _lead * 0.3)
	_girar("Neck", Vector3.UP, _lead * 0.3)
	_girar("Head", Vector3.UP, _lead * 0.4)
	if refino < 2:
		return
	# B: peso. O tronco inclina com a aceleração (para a frente ao partir, para trás ao parar) e um pouco com a velocidade.
	if dt > 0.0:
		var alvo := clampf((_vel - _vel_s) * 0.052, -0.14, 0.16) + clampf(_vel_s * 0.012, 0.0, 0.04)
		_inclina = lerpf(_inclina, alvo, 1.0 - exp(-14.0 * dt))
	_tronco(_inclina, 0.0, 0.0)
	if refino < 3:
		return
	# C: impacto. Tranco do tiro, pancada recebida e recarga.
	if DISPARO.has(anim):
		var gat: float = DISPARO[anim][0]
		if _ultima_fase_golpe >= 0.0 and _ultima_fase_golpe < gat and fase >= gat:
			_recuo = 1.0
			_recuo_forca = DISPARO[anim][1]
		_ultima_fase_golpe = fase
	else:
		_ultima_fase_golpe = -1.0
	if _recuo > 0.0:
		_recuo = maxf(_recuo - dt / 0.28, 0.0)
		var k := _recuo * _recuo
		_tronco(-deg_to_rad(_recuo_forca) * k, 0.0, 0.0)
		_girar("Head", Vector3.RIGHT, deg_to_rad(_recuo_forca * 0.5) * k)
	if _dano_t < 1.0:
		_dano_t += dt
		var t := _dano_t
		var k := sin(PI * 0.5 * minf(t / 0.1, 1.0)) * exp(-maxf(t - 0.1, 0.0) / 0.22)
		_tronco(_dano_dir.z * 0.34 * k, -_dano_dir.x * 0.34 * k, _dano_dir.x * 0.1 * k)
		_girar("Head", Vector3.RIGHT, _dano_dir.z * 0.3 * k)
		_girar("Head", Vector3.BACK, -_dano_dir.x * 0.3 * k)
	if anim == "pistol_idle" and _reloading:
		_recarga(fase)


var _reloading := false
var _fase_recarga := 0.0


# Pancada: `dir` é o empurrão no mundo (de quem bateu para quem levou).
func levar_dano(dir: Vector3) -> void:
	var d := Vector3(dir.x, 0.0, dir.z).normalized()
	_dano_dir = Basis(Vector3.UP, rotation.y).inverse() * d
	_dano_t = 0.0


# Recarga da pistola (animação "reload"): o corpo fecha sobre a arma, a cabeça olha para ela e a mão esquerda busca o carregador.
func _recarga(_fase: float) -> void:
	var p := _fase_recarga
	var sobe := smoothstep(0.0, 0.18, p) * (1.0 - smoothstep(0.86, 1.0, p))
	_tronco(0.1 * sobe, 0.0, -0.1 * sobe)
	_girar("Head", Vector3.RIGHT, 0.32 * sobe)
	# braço da arma sobe e vem ao peito; esquerdo cruza o corpo, vai ao cinto (0,2 a 0,45), volta e bate no carregador (0,55 a 0,8)
	_girar("RightArm", Vector3.RIGHT, -0.55 * sobe)
	_girar("RightForeArm", Vector3.RIGHT, 0.45 * sobe)
	var cinto := smoothstep(0.18, 0.4, p) * (1.0 - smoothstep(0.45, 0.6, p))
	var bate := smoothstep(0.5, 0.62, p) * (1.0 - smoothstep(0.8, 0.9, p))
	_girar("LeftArm", Vector3.RIGHT, -0.5 * sobe - 0.35 * cinto)
	_girar("LeftArm", Vector3.UP, -0.45 * sobe)
	_girar("LeftForeArm", Vector3.RIGHT, 0.7 * sobe + 0.15 * cinto + 0.1 * sin(p * 60.0) * bate)


func _tempo(anim: String, fase: float) -> float:
	var a := player.get_animation(anim)
	var f := fposmod(fase, 1.0) if a.loop_mode != Animation.LOOP_NONE else clampf(fase, 0.0, 0.999)
	return f * a.length


# Fase contínua a partir dos degraus: anda no ritmo medido entre degraus e é puxada de leve para o meio do degrau
# atual (o quadro inteiro fica, em média, meio degrau atrás do tempo de verdade).
func _suavizar(alvo: float, laco: bool, agora: int, dt: float) -> void:
	if alvo != _alvo:
		var passo := _dif(alvo, _alvo, laco)
		var intervalo := (agora - _mudou) / 1000.0
		if passo > 0.0 and passo < 0.34 and intervalo > 0.0 and intervalo < 1.0:
			var r := passo / intervalo
			_ritmo = r if _ritmo == 0.0 else lerpf(_ritmo, r, 0.5)
			_passo = passo if _passo == 0.0 else lerpf(_passo, passo, 0.5)
		else:
			_ritmo = 0.0  # salto (volta ao início, pausa, outro ritmo): segue o degrau até medir de novo
			_fase = alvo
		_alvo = alvo
		_mudou = agora
	if _ritmo == 0.0:
		_fase = alvo
		return
	# Degrau parado por bem mais que o esperado (fim de animação sem laço, personagem parou): não anda sozinho.
	if (agora - _mudou) / 1000.0 < 1.5 * _passo / _ritmo:
		_fase += _ritmo * dt
	var erro := _dif(alvo + _passo * 0.5, _fase, laco)
	if absf(erro) > maxf(3.0 * _passo, 0.25):
		_fase = alvo
	else:
		_fase += erro * (1.0 - exp(-8.0 * dt))
	_fase = fposmod(_fase, 1.0) if laco else clampf(_fase, 0.0, 0.999)


func _dif(a: float, b: float, laco: bool) -> float:
	var d := a - b
	if laco:
		d = fposmod(d + 0.5, 1.0) - 0.5
	return d


# Gira suavemente para `yaw` (o jogo só tem 8 direções; no 3D a troca seca de direção parecia um salto).
func virar(yaw: float) -> void:
	var agora := Time.get_ticks_msec() if relogio_teste < 0 else relogio_teste
	if _ultimo_giro < 0:
		rotation.y = yaw
	elif refino >= 1:
		# Mola amortecida com velocidade máxima: o giro acelera e freia (antes saía na velocidade máxima no primeiro quadro).
		var dt := minf((agora - _ultimo_giro) / 1000.0, 0.1)
		var passos := maxi(1, ceili(dt / 0.004))
		var h := dt / passos
		for i in passos:
			var resta := angle_difference(rotation.y, yaw)
			_w_giro += (140.0 * resta - 24.0 * _w_giro) * h
			_w_giro = clampf(_w_giro, -9.0, 9.0)
			rotation.y += _w_giro * h
		_resta_giro = angle_difference(rotation.y, yaw)
	else:
		var dt := (agora - _ultimo_giro) / 1000.0
		rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-14.0 * dt))
	_ultimo_giro = agora


# Ponta do cano da arma em uso (ou a mão, sem arma): de onde sai o clarão do tiro.
func boca_arma() -> Vector3:
	if pistola and pistola.visible:
		if pistola.has_meta("modelo"):
			return pistola.global_transform * ((pistola.get_child(0) as Node3D).position + BOCA_PISTOLA)
		return pistola.global_transform * Vector3(0.01, 0.085, 0.25)
	if espingarda and espingarda.visible:
		if espingarda.has_meta("modelo"):
			return espingarda.global_transform * ((espingarda.get_child(0) as Node3D).position + BOCA_ESCOPETA)
		return espingarda.global_transform * Vector3(0.01, 0.09, 0.87)
	return mao_direita()


# Posição da mão direita no mundo.
func mao_direita() -> Vector3:
	if _mao < 0:
		return global_position + Vector3(0, ALTURA * 0.6, 0)
	return (esqueleto.global_transform * esqueleto.get_bone_global_pose(_mao)).origin


# Direção do cano (frente do personagem) e do topo da arma no espaço da mão direita, medidas no quadro do disparo
# das animações do Mixamo (iguais no Nikolai e no Fernando, que têm o mesmo esqueleto).
const CANO_PISTOLA := Vector3(-0.5455, 0.8153, 0.1942)
const TOPO_PISTOLA := Vector3(0.6112, 0.5456, -0.5734)
const CANO_RIFLE := Vector3(-0.0890, 0.9953, 0.0384)
const TOPO_RIFLE := Vector3(0.6924, 0.0895, -0.7159)


# Armas simples (caixas escuras) presas à mão: `metro` é quanto vale 1 m nas unidades do modelo.
func _armar(metro: float) -> void:
	var mao := BoneAttachment3D.new()
	mao.bone_name = "mixamorig_RightHand"
	esqueleto.add_child(mao)
	var aco := StandardMaterial3D.new()
	aco.albedo_color = Color(0.16, 0.16, 0.17)  # um pouco mais claro que a roupa escura, para a arma aparecer
	aco.roughness = 0.45
	aco.metallic = 0.6
	var madeira := StandardMaterial3D.new()
	madeira.albedo_color = Color(0.22, 0.13, 0.07)
	madeira.roughness = 0.8
	# O osso da mão fica no pulso; a palma está ~5 cm à frente e ~3,5 cm acima (medido no Fernando). As mãos dos
	# modelos são grandes, então as armas são ~1,4x o tamanho real para não sumirem dentro dos dedos.
	pistola = _arma(mao, CANO_PISTOLA, TOPO_PISTOLA, metro, [
		[Vector3(0.03, 0.045, 0.26), Vector3(0.01, 0.085, 0.12), aco],  # ferrolho e cano
		[Vector3(0.035, 0.13, 0.05), Vector3(0.01, 0.03, 0.05), aco],  # coronha (na palma)
	], MODELO_PISTOLA, DESLOCA_PISTOLA)
	espingarda = _arma(mao, CANO_RIFLE, TOPO_RIFLE, metro, [
		[Vector3(0.035, 0.035, 0.85), Vector3(0.01, 0.09, 0.45), aco],  # cano
		[Vector3(0.055, 0.07, 0.32), Vector3(0.01, 0.07, 0.25), madeira],  # telha
		[Vector3(0.055, 0.12, 0.4), Vector3(0.01, 0.03, -0.15), madeira],  # coronha
	], MODELO_ESCOPETA, DESLOCA_ESCOPETA)
	_metro = metro
	var indicador := esqueleto.find_bone("mixamorig_RightHandIndex1")
	if indicador >= 0:
		_punho = PUNHO_MIGUEL * (esqueleto.get_bone_rest(indicador).origin.length() / metro / MAO_MIGUEL)
	_pegada = _carregar_pegadas().get(_pasta, {})
	if MODELOS.get(_pasta, {}).get("espada", false):
		espada = _arma(mao, EIXO_PUNHO, Vector3.UP, metro, [], MODELO_ESPADA)
		_pegar_espada()
		com_espada = true


# Modelos 3D das armas (estilo PC antigo, Léo 15/11): metros, origem na empunhadura, cano para +Z. `desloca` leva a empunhadura
# do modelo para a palma da mão do esqueleto (onde ficavam as caixas). Sem o arquivo, volta para as caixas.
const MODELO_PISTOLA := "res://assets/3d/armas/pistola_quaternius.glb"
const MODELO_ESCOPETA := "res://assets/3d/armas/escopeta_quaternius.glb"
const DESLOCA_PISTOLA := Vector3(0.01, 0.035, 0.06)
const DESLOCA_ESCOPETA := Vector3(0.01, 0.05, 0.08)
const MODELO_ESPADA := "res://assets/3d/armas/espada.glb"
# Pegada medida nos ossos da mão (Léo, 29/11: "ajusta 1:1, sem atravessar", depois "ajusta as armas também nos corpos
# de cada um"). No espaço do osso da mão (metros): +y vai do pulso aos nós dos dedos e +x é a palma, para onde os
# dedos fecham. O indicador fechado contorna um vão (PUNHO_MIGUEL, medido no Miguel e escalado pelo tamanho da mão de
# cada um); o cabo atravessa esse vão perpendicular ao plano em que o dedo dobra (EIXO_PUNHO aponta para o lado do
# polegar). Espada: a lâmina sai do lado do polegar e o gume segue o antebraço. Pistola e escopeta: a empunhadura fica
# no vão, o topo da arma do lado do polegar e o cano vai para a frente do personagem (para onde ele mira), então a arma
# não atravessa a mão nem aponta para o chão.
const EIXO_PUNHO := Vector3(0.6, 0.0, -0.8)
const PUNHO_MIGUEL := Vector3(0.017, 0.095, 0.044)
const MAO_MIGUEL := 0.0915  # do pulso ao nó do indicador no Miguel (m); as outras mãos escalam o vão por esta medida
const PUNHO_NA_ESPADA := Vector3(0, 0, 0.025)  # onde o centro do punho fica no cabo (a guarda está em ~0,09)
const EMPUNHADURA_PISTOLA := Vector3(0, -0.035, -0.035)  # meio do cabo da pistola_quaternius (m)
const EMPUNHADURA_ESCOPETA := Vector3(0, 0.01, -0.22)  # pescoço da coronha da escopeta_quaternius, atrás do gatilho
const SOLEIRA_ESCOPETA := Vector3(0, 0.0, -0.39)  # meio da soleira da coronha (ponta de trás)
const OMBRO_FRENTE := 0.07  # a coronha apoia na frente da articulação do ombro (m)
const BOCA_PISTOLA := Vector3(0, 0.05, 0.17)
const BOCA_ESCOPETA := Vector3(0, 0.05, 0.34)
# Na estocada (golpe "punch") o soco cruza o corpo e o punho vem de polegar para cima: a lâmina apontaria para o teto.
# Nela o pulso gira e a lâmina vai reta para a frente do personagem (para o alvo), com o centro do punho parado.
var _metro := 1.0
var _punho := PUNHO_MIGUEL
var _espada_golpe := false
var _osso_mao := -1
var _osso_ombro := -1
# Pegada medida no Blender (Léo, 02/12: "as mãos não estão pegando corretamente na arma"): por personagem e arma, a
# rotação de cada dedo fechado no cabo e a arma presa à mão. Sem entrada, vale o encaixe calculado abaixo.
const PEGADA_ARQ := "res://data/pegada_armas.json"
static var _pegadas := {}
var _pegada := {}


# Prende `arma` à mão com o cano/lâmina em `frente` e o topo para `topo` (espaço da mão), pondo o ponto `pega` da arma
# (metros, espaço da arma) no vão do punho.
func _segurar(arma: Node3D, frente: Vector3, topo: Vector3, pega: Vector3) -> void:
	var z := frente.normalized()
	var x := topo.cross(z).normalized()
	var b := Basis(x, z.cross(x), z)
	arma.transform = Transform3D(b.scaled(Vector3.ONE * _metro), Vector3.ZERO)
	if arma.get_child_count() > 0:
		(arma.get_child(0) as Node3D).position = b.inverse() * _punho - pega


func _pegar_espada(eixo := EIXO_PUNHO, gume := Vector3.UP) -> void:
	if espada:
		_segurar(espada, eixo, gume, PUNHO_NA_ESPADA)


# Base do osso da mão direita no mundo, invertida (para levar direções do mundo ao espaço da mão).
func _mao_inversa() -> Basis:
	if _osso_mao < 0:
		_osso_mao = esqueleto.find_bone("mixamorig_RightHand")
	return (esqueleto.global_transform * esqueleto.get_bone_global_pose(_osso_mao)).basis.orthonormalized().inverse()


# Depois da pose de cada quadro: estocada da espada e armas de fogo apontando para a frente do personagem.
var ultima_correcao_pulso := 0.0  # graus (diagnóstico)
func _ajustar_armas(golpe: bool) -> void:
	var espada_golpe := golpe and espada != null and espada.visible
	var fogo := []
	if pistola and pistola.visible and pistola.has_meta("modelo"):
		fogo.append([pistola, EMPUNHADURA_PISTOLA])
	if espingarda and espingarda.visible and espingarda.has_meta("modelo"):
		fogo.append([espingarda, EMPUNHADURA_ESCOPETA])
	if not espada_golpe and _espada_golpe:
		_espada_golpe = false
		_pegar_espada()
	if espada and espada.visible:
		# Léo, 03/12: "fechar o punho" no cabo da espada (a animação deixa os dedos soltos)
		_fechar_mao("Right", PUNHO_ESPADA_CURVA, PUNHO_ESPADA_POLEGAR)
	if not espada_golpe and fogo.is_empty():
		return
	var hb := _mao_inversa()
	var frente := hb * global_transform.basis.z.normalized()
	if espada_golpe:
		_espada_golpe = true
		_pegar_espada(frente, hb * Vector3.UP)
	for f in fogo:
		var pg: Dictionary = _pegada.get("pistola" if f[0] == pistola else "escopeta", {})
		if not pg.is_empty():
			_pegar_medida(f[0], pg, f[0] == pistola)
			if f[0] == espingarda:
				_escopeta_no_ombro(pg)
			else:
				_mao_esq_na_arma(f[0], APOIO_PISTOLA)
			continue
		var dir := frente
		var ombro := Vector3.INF
		if f[0] == espingarda:
			# coronha no ombro: o cano sai do ombro e passa pelo punho
			ombro = _ombro_na_mao(frente)
			dir = (_punho - ombro).normalized()
		# topo do lado do polegar, sem deixar de ser perpendicular ao cano
		var topo := EIXO_PUNHO.normalized()
		topo = (topo - dir * topo.dot(dir)).normalized()
		_segurar(f[0], dir, topo, f[1])
		if ombro != Vector3.INF and f[0].get_child_count() > 0:
			var b := (f[0] as Node3D).transform.basis.orthonormalized()
			(f[0].get_child(0) as Node3D).position = b.inverse() * ombro - SOLEIRA_ESCOPETA


# Arma presa na mão como no Blender e dedos fechados no cabo.
# Com `mirar`, o pulso gira para o cano apontar para a frente do personagem (a mão de cada animação vem num ângulo).
func _pegar_medida(arma: Node3D, pg: Dictionary, mirar: bool) -> void:
	var a: Array = pg["arma"]
	var b := Basis(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), Vector3(a[6], a[7], a[8]))
	arma.transform = Transform3D(b, Vector3(a[9], a[10], a[11]))
	if mirar and _osso_mao >= 0:
		var gh := esqueleto.get_bone_global_pose(_osso_mao)
		var cano := (gh.basis.orthonormalized() * (b.orthonormalized() * Vector3.BACK)).normalized()
		var frente := (esqueleto.global_transform.basis.orthonormalized().inverse() * global_transform.basis.z).normalized()
		ultima_correcao_pulso = rad_to_deg(cano.angle_to(frente))
		# A correção se reparte entre braço, antebraço e pulso: no tiro a mão sobe uns 60° com o coice e girar
		# só o pulso quebrava a mão (Léo, 03/12: "em algumas animações está estranha").
		for parte in [["mixamorig_RightArm", 0.35], ["mixamorig_RightForeArm", 0.45], ["mixamorig_RightHand", 1.0]]:
			var i := esqueleto.find_bone(parte[0])
			gh = esqueleto.get_bone_global_pose(_osso_mao)
			cano = (gh.basis.orthonormalized() * (b.orthonormalized() * Vector3.BACK)).normalized()
			if i < 0 or cano.dot(frente) > 0.9999:
				continue
			var q := Quaternion.IDENTITY.slerp(Quaternion(cano, frente), parte[1])
			var pai := esqueleto.get_bone_parent(i)
			var gp := esqueleto.get_bone_global_pose(pai).basis.get_rotation_quaternion() if pai >= 0 else Quaternion.IDENTITY
			var gi := esqueleto.get_bone_global_pose(i).basis.get_rotation_quaternion()
			esqueleto.set_bone_pose_rotation(i, gp.inverse() * q * gi)
	if arma.get_child_count() > 0:
		(arma.get_child(0) as Node3D).transform = Transform3D.IDENTITY
	var dedos: Dictionary = pg["dedos"]
	for n in dedos:
		var i := esqueleto.find_bone(n)
		if i >= 0:
			var q: Array = dedos[n]
			esqueleto.set_bone_pose_rotation(i, Quaternion(q[0], q[1], q[2], q[3]))


# Léo, 03/12: "a escopeta está ficando muito abaixo". A animação de tiro segura a arma na altura do peito; aqui os
# braços sobem (IK de dois ossos) até a soleira apoiar na frente do ombro direito, com o cano reto para a frente, e a
# mão esquerda vai para baixo da telha.
const ESCOPETA_LEVE_BAIXO := 0.04  # cano um pouco para baixo (rad), como quem mira
const OMBRO_DENTRO := 0.04  # a soleira fica um pouco para dentro da articulação do ombro (m)
func _escopeta_no_ombro(pg: Dictionary) -> void:
	var a: Array = pg["arma"]
	var R := Transform3D(Basis(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), Vector3(a[6], a[7], a[8])), Vector3(a[9], a[10], a[11]))
	var base := esqueleto.global_transform.basis.orthonormalized().inverse()
	var fw := (base * global_transform.basis.z).normalized()
	var up := (base * Vector3.UP).normalized()
	fw = (fw - up * fw.dot(up)).normalized().rotated(fw.cross(up).normalized(), -ESCOPETA_LEVE_BAIXO)
	var dentro := up.cross(fw).normalized()
	var esc := R.basis.x.length()
	var z := fw
	var x := up.cross(z).normalized()
	var bg := Basis(x, z.cross(x), z).scaled(Vector3.ONE * esc)
	if _osso_ombro < 0:
		_osso_ombro = esqueleto.find_bone("mixamorig_RightArm")
	var apoio := esqueleto.get_bone_global_pose(_osso_ombro).origin + (fw * OMBRO_FRENTE + dentro * OMBRO_DENTRO) * _metro
	var g := Transform3D(bg, apoio - bg * SOLEIRA_ESCOPETA)
	var h := g * R.affine_inverse()
	_ik_braco("Right", h.origin)
	var mi := _osso_mao
	var pai := esqueleto.get_bone_parent(mi)
	var gp := esqueleto.get_bone_global_pose(pai).basis.get_rotation_quaternion()
	esqueleto.set_bone_pose_rotation(mi, gp.inverse() * h.basis.get_rotation_quaternion())
	_mao_esq_na_arma(espingarda, APOIO_ESCOPETA, g)


# Léo, 03/12: "uma das mãos do Fernando nem pega o cabo da escopeta" e "a pistola, as duas mãos têm que segurar".
# Cada apoio diz, no espaço da arma (m): onde fica o centro da palma, para onde a palma olha e para onde vão os dedos;
# depois os dedos fecham em volta (ângulos por falange, em graus).
const APOIO_ESCOPETA := {"palma": Vector3(0.0, -0.018, 0.07), "normal": Vector3(0, 1, 0), "dedos": Vector3(-0.75, 0.0, 0.66),
	"curva": [55.0, 65.0, 45.0], "polegar": [10.0, 20.0, 15.0]}
const APOIO_PISTOLA := {"palma": Vector3(0.034, -0.075, -0.02), "normal": Vector3(-1, 0, 0), "dedos": Vector3(0, -0.32, 0.947),
	"curva": [70.0, 75.0, 50.0], "polegar": [0.0, 10.0, 10.0]}
func _mao_esq_na_arma(arma: Node3D, apoio: Dictionary, g := Transform3D()) -> void:
	var im := esqueleto.find_bone("mixamorig_LeftHand")
	var ii := esqueleto.find_bone("mixamorig_LeftHandIndex1")
	var it := esqueleto.find_bone("mixamorig_LeftHandThumb1")
	if im < 0 or ii < 0 or it < 0 or arma == null:
		return
	if g == Transform3D():
		# arma presa na mão direita: pose global (esqueleto) = mão direita * arma * modelo
		g = esqueleto.get_bone_global_pose(_osso_mao) * arma.transform
		if arma.get_child_count() > 0:
			g = g * (arma.get_child(0) as Node3D).transform
	# eixos da mão esquerda em repouso: dedos (+y), polegar, palma = dedos x polegar
	var fl := esqueleto.get_bone_rest(ii).origin
	var comp := fl.length()
	fl = fl.normalized()
	var tl := esqueleto.get_bone_rest(it).origin
	tl = (tl - fl * tl.dot(fl)).normalized()
	var nl := fl.cross(tl).normalized()
	var gb := g.basis.orthonormalized()
	var N := (gb * (apoio["normal"] as Vector3)).normalized()
	var F := gb * (apoio["dedos"] as Vector3)
	F = (F - N * F.dot(N)).normalized()
	var q := Basis(F, N, F.cross(N)) * Basis(fl, nl, fl.cross(nl)).inverse()
	q = q.orthonormalized()
	# centro da palma: meio caminho até a base dos dedos, na pele (um pouco para o lado da palma)
	var palma_local := fl * comp * 0.55 + nl * 0.012 * _metro
	var alvo := g * (apoio["palma"] as Vector3) - q * palma_local
	_ik_braco("Left", alvo)
	_ik_braco("Left", alvo)
	var pai := esqueleto.get_bone_parent(im)
	var gp := esqueleto.get_bone_global_pose(pai).basis.get_rotation_quaternion()
	esqueleto.set_bone_pose_rotation(im, gp.inverse() * q.get_rotation_quaternion())
	# fecha os dedos em volta: gira cada falange levando o dedo para a palma
	var eixo := F.cross(N).normalized()
	var curva: Array = apoio["curva"]
	for k in 3:
		_dobrar(esqueleto.find_bone("mixamorig_LeftHandIndex%d" % (k + 1)), eixo, curva[k])
	var pol: Array = apoio["polegar"]
	var tg := (q * tl).normalized()
	var eixo_p := tg.cross(N).normalized()
	for k in 3:
		_dobrar(esqueleto.find_bone("mixamorig_LeftHandThumb%d" % (k + 1)), eixo_p, pol[k])


const PUNHO_ESPADA_CURVA := [80.0, 85.0, 60.0]  # graus por falange do indicador (move os 4 dedos)
const PUNHO_ESPADA_POLEGAR := [15.0, 35.0, 30.0]
# Fecha os dedos de `lado` em volta do que está na palma, a partir da pose atual da mão.
func _fechar_mao(lado: String, curva: Array, polegar: Array) -> void:
	var im := esqueleto.find_bone("mixamorig_%sHand" % lado)
	var ii := esqueleto.find_bone("mixamorig_%sHandIndex1" % lado)
	var it := esqueleto.find_bone("mixamorig_%sHandThumb1" % lado)
	if im < 0 or ii < 0 or it < 0:
		return
	var fl := esqueleto.get_bone_rest(ii).origin.normalized()
	var tl := esqueleto.get_bone_rest(it).origin
	tl = (tl - fl * tl.dot(fl)).normalized()
	var nl := tl.cross(fl) if lado == "Right" else fl.cross(tl)
	var gm := esqueleto.get_bone_global_pose(im).basis.orthonormalized()
	var F := (gm * fl).normalized()
	var N := (gm * nl).normalized()
	var T := (gm * tl).normalized()
	for k in 3:
		_dobrar(esqueleto.find_bone("mixamorig_%sHandIndex%d" % [lado, k + 1]), F.cross(N).normalized(), curva[k])
	for k in 3:
		_dobrar(esqueleto.find_bone("mixamorig_%sHandThumb%d" % [lado, k + 1]), T.cross(N).normalized(), polegar[k])


# Zera a pose do osso (volta ao repouso, relativo ao pai) e gira `graus` em torno de `eixo` (espaço do esqueleto).
func _dobrar(i: int, eixo: Vector3, graus: float) -> void:
	if i < 0:
		return
	esqueleto.set_bone_pose_rotation(i, esqueleto.get_bone_rest(i).basis.get_rotation_quaternion())
	if absf(graus) < 0.01:
		return
	var pai := esqueleto.get_bone_parent(i)
	var gp := esqueleto.get_bone_global_pose(pai).basis.get_rotation_quaternion()
	var gi := esqueleto.get_bone_global_pose(i).basis.get_rotation_quaternion()
	esqueleto.set_bone_pose_rotation(i, gp.inverse() * Quaternion(eixo, deg_to_rad(graus)) * gi)


# IK de dois ossos (braço e antebraço) levando o pulso de `lado` até `alvo` (espaço do esqueleto); o cotovelo fica do
# mesmo lado em que a animação o pôs.
func _ik_braco(lado: String, alvo: Vector3) -> void:
	var ib := esqueleto.find_bone("mixamorig_%sArm" % lado)
	var ia := esqueleto.find_bone("mixamorig_%sForeArm" % lado)
	var im := esqueleto.find_bone("mixamorig_%sHand" % lado)
	if ib < 0 or ia < 0 or im < 0:
		return
	var s := esqueleto.get_bone_global_pose(ib).origin
	var e := esqueleto.get_bone_global_pose(ia).origin
	var w := esqueleto.get_bone_global_pose(im).origin
	var la := (e - s).length()
	var lb := (w - e).length()
	var t := alvo - s
	var d := clampf(t.length(), absf(la - lb) + 0.001, (la + lb) * 0.999)
	var u := t.normalized()
	var v := (e - s) - u * (e - s).dot(u)
	if v.length() < 0.00001 * la:
		v = (w - s).cross(u).cross(u)
	v = v.normalized()
	var cos_a := clampf((la * la + d * d - lb * lb) / (2.0 * la * d), -1.0, 1.0)
	var e2 := s + (u * cos_a + v * sqrt(1.0 - cos_a * cos_a)) * la
	_girar_global(ib, (e - s).normalized(), (e2 - s).normalized())
	var e3 := esqueleto.get_bone_global_pose(ia).origin
	var w3 := esqueleto.get_bone_global_pose(im).origin
	_girar_global(ia, (w3 - e3).normalized(), (s + u * d - e3).normalized())


# Gira o osso `i` (no espaço do esqueleto) pelo menor arco que leva `de` em `para`.
func _girar_global(i: int, de: Vector3, para: Vector3) -> void:
	if de.dot(para) > 0.99999:
		return
	var q := Quaternion(de, para)
	var pai := esqueleto.get_bone_parent(i)
	var gp := esqueleto.get_bone_global_pose(pai).basis.get_rotation_quaternion() if pai >= 0 else Quaternion.IDENTITY
	var gi := esqueleto.get_bone_global_pose(i).basis.get_rotation_quaternion()
	esqueleto.set_bone_pose_rotation(i, gp.inverse() * q * gi)


static func _carregar_pegadas() -> Dictionary:
	if _pegadas.is_empty() and FileAccess.file_exists(PEGADA_ARQ):
		var d = JSON.parse_string(FileAccess.get_file_as_string(PEGADA_ARQ))
		_pegadas = d if d is Dictionary else {"_": true}
	return _pegadas


# Ponto onde a coronha apoia (frente do ombro direito), no espaço da mão, em metros.
func _ombro_na_mao(frente: Vector3) -> Vector3:
	if _osso_ombro < 0:
		_osso_ombro = esqueleto.find_bone("mixamorig_RightArm")
	var m := esqueleto.get_bone_global_pose(_osso_mao)
	var o := m.affine_inverse() * esqueleto.get_bone_global_pose(_osso_ombro).origin / _metro
	return o + frente.normalized() * OMBRO_FRENTE


func _arma(mao: Node3D, cano: Vector3, topo: Vector3, metro: float, pecas: Array, modelo_arma := "", desloca := Vector3.ZERO) -> Node3D:
	var arma := Node3D.new()
	var z := cano.normalized()
	var x := topo.cross(z).normalized()
	var y := z.cross(x)
	arma.transform = Transform3D(Basis(x, y, z), Vector3.ZERO)
	arma.scale = Vector3.ONE * metro
	if modelo_arma != "" and ResourceLoader.exists(modelo_arma):
		var cena := load(modelo_arma) as PackedScene
		if cena:
			var inst := cena.instantiate() as Node3D
			inst.position = desloca
			arma.add_child(inst)
			arma.set_meta("modelo", true)
			pecas = []
	for p in pecas:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = p[0]
		m.mesh = b
		m.position = p[1]
		m.material_override = p[2]
		arma.add_child(m)
	arma.visible = false
	mao.add_child(arma)
	return arma


const CONTORNO_ALVO := preload("res://assets/3d/shaders/contorno_alvo.gdshader")
static var _mat_contorno: ShaderMaterial
var _contorno := false
# Contorno branco em volta do corpo inteiro (arma na mão incluída) quando é o alvo sob a mira.
func contorno(ligado: bool) -> void:
	if ligado == _contorno:
		return
	_contorno = ligado
	if _mat_contorno == null:
		_mat_contorno = ShaderMaterial.new()
		_mat_contorno.shader = CONTORNO_ALVO
	for m in find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).material_overlay = _mat_contorno if ligado else null


var _clarao := 0.0
# Pisca branco ao levar o golpe (0 a 1).
func clarao(a: float) -> void:
	if is_equal_approx(a, _clarao):
		return
	_clarao = a
	for m in modelo.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for s in mi.get_surface_override_material_count():
			var mat := mi.get_surface_override_material(s)
			if mat is ShaderMaterial:
				(mat as ShaderMaterial).set_shader_parameter("clarao", a)

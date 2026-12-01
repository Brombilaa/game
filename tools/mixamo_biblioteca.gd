extends SceneTree
# Junta as animações do Mixamo (FBX sem pele, na pasta assets/3d/animacoes/fonte_mx/, fora do Git) numa
# biblioteca só, assets/3d/animacoes/mixamo.res, usada pelos modelos 3D do jogo (Agente3D).
#   godot --headless --path . -s tools/mixamo_biblioteca.gd
# O Zumbi de Sangue tem animações próprias (fonte_criatura/cr_<nome>.fbx, With Skin do Mixamo) e vira
# assets/3d/animacoes/criatura.res com os nomes da CreatureSheet:
#   godot --headless --path . -s tools/mixamo_biblioteca.gd -- criatura
# O Caio foi exportado em metros (os outros em centésimos): as mesmas animações, com as posições na escala dele:
#   godot --headless --path . -s tools/mixamo_biblioteca.gd -- caio
# Os nomes são os mesmos das folhas (AnimSheet.NAMES). O deslocamento horizontal do quadril é zerado
# (o jogo é quem move o personagem); a altura do quadril fica.
const FONTE := "res://assets/3d/animacoes/fonte_mx/mx_%s.fbx"
const SAIDA := "res://assets/3d/animacoes/mixamo.res"
const LACO := ["idle", "walk", "run", "crouch_walk", "crouch_idle", "pistol_idle", "pistol_walk"]
const NOMES := ["idle", "walk", "run", "crouch_walk", "crouch_idle", "pistol_idle", "pistol_walk", "pickup_object",
	"pistol_shoot", "rifle_fire", "punch", "kick", "hit", "death", "getup"]


const FONTE_CRIATURA := "res://assets/3d/animacoes/fonte_criatura/cr_%s.fbx"
const SAIDA_CRIATURA := "res://assets/3d/animacoes/criatura.res"
const NOMES_CRIATURA := ["idle", "transition", "walk", "attack", "death"]
const LACO_CRIATURA := ["idle", "walk"]
const SAIDA_CAIO := "res://assets/3d/animacoes/caio.res"
# Miguel (Léo, 08/11): como o Caio, Breathing Idle do próprio FBX e as outras animações do Nikolai/Fernando, com as
# posições na escala dele (as rotações locais do Mixamo valem para qualquer esqueleto do Mixamo).
#   godot --headless --path . -s tools/mixamo_biblioteca.gd -- miguel
const SAIDA_MIGUEL := "res://assets/3d/animacoes/miguel.res"
const MODELO_MIGUEL := "res://assets/3d/personagens/miguel.fbx"
const MODELO_CAIO := "res://assets/3d/personagens/caio.fbx"
# Letícia (Léo, 21/11): o idle e as poses deitada vêm dos FBX With Skin dela (Standing Idle, Laying Nodding, Sleeping
# Idle; ficam fora do Git, em /mnt/project-files/arte/modelo3d/leticia/anim/); as demais animações são as do
# Nikolai/Fernando (mixamo.res) com as posições na escala do esqueleto dela.
#   godot --headless --path . -s tools/mixamo_biblioteca.gd -- leticia <pasta dos FBX dela>
const SAIDA_LETICIA := "res://assets/3d/animacoes/leticia.res"
const MODELO_LETICIA := "res://assets/3d/personagens/leticia.fbx"
const PROPRIAS_LETICIA := {"idle": "Standing_Idle", "laying_nodding": "Laying_Nodding", "sleeping_idle": "Sleeping_Idle"}


func _animacao_do_fbx(caminho: String) -> Animation:
	var cena: Node = (load(caminho) as PackedScene).instantiate()
	var ap: AnimationPlayer = cena.find_children("*", "AnimationPlayer", true, false)[0]
	var a: Animation = ap.get_animation("mixamo_com").duplicate(true)
	cena.free()
	return a


func _zerar_quadril(a: Animation) -> void:
	for t in a.get_track_count():
		if a.track_get_type(t) == Animation.TYPE_POSITION_3D and String(a.track_get_path(t)).ends_with(":mixamorig_Hips"):
			var p0: Vector3 = a.track_get_key_value(t, 0)
			for k in a.track_get_key_count(t):
				var p: Vector3 = a.track_get_key_value(t, k)
				a.track_set_key_value(t, k, Vector3(p0.x, p.y, p0.z))


func _biblioteca_leticia() -> void:
	var pasta := "res://assets/3d/animacoes/fonte_leticia"
	var args := OS.get_cmdline_user_args()
	if args.size() > 1:
		pasta = args[1]
	var lib := AnimationLibrary.new()
	var base := load(SAIDA) as AnimationLibrary
	var escala := 0.0
	for nome in base.get_animation_list():
		var a: Animation = base.get_animation(nome).duplicate(true)
		if escala == 0.0:
			escala = _escala(MODELO_LETICIA, a)
		for t in a.get_track_count():
			if a.track_get_type(t) == Animation.TYPE_POSITION_3D:
				for k in a.track_get_key_count(t):
					a.track_set_key_value(t, k, (a.track_get_key_value(t, k) as Vector3) * escala)
		lib.add_animation(nome, a)
	for nome in PROPRIAS_LETICIA:
		var fbx: String = pasta.path_join(PROPRIAS_LETICIA[nome] + ".fbx")
		var a := _animacao_do_fbx(fbx)
		a.loop_mode = Animation.LOOP_LINEAR
		_zerar_quadril(a)
		if lib.has_animation(nome):
			lib.remove_animation(nome)
		lib.add_animation(nome, a)
		print("ok   - ", nome, " ", snappedf(a.length, 0.01), " s")
	var err := ResourceSaver.save(lib, SAIDA_LETICIA, ResourceSaver.FLAG_COMPRESS)
	print("salvo " if err == OK else "ERRO ", SAIDA_LETICIA, " escala ", escala)
	quit()


# Altura do quadril em repouso do modelo dividida pela da animação (primeira chave).
func _escala(modelo: String, a: Animation) -> float:
	var cena: Node = (load(modelo) as PackedScene).instantiate()
	var sk: Skeleton3D = cena.find_children("*", "Skeleton3D", true, false)[0]
	var y := sk.get_bone_rest(sk.find_bone("mixamorig_Hips")).origin.y
	cena.free()
	var t := a.find_track(NodePath("Skeleton3D:mixamorig_Hips"), Animation.TYPE_POSITION_3D)
	return y / (a.track_get_key_value(t, 0) as Vector3).y


# Roberto Ghular (Léo, 01/12): farda e manto com o mesmo esqueleto (riggado no Blender, thread "Ajustar e riggar os
# modelos do Roberto"); as animações vêm dentro do próprio FBX (ações do Blender), sem arma de fogo. Uma biblioteca só
# serve as duas versões:
#   godot --headless --path . -s tools/mixamo_biblioteca.gd -- roberto
const SAIDA_ROBERTO := "res://assets/3d/animacoes/roberto.res"
const MODELO_ROBERTO := "res://assets/3d/personagens/roberto_policial.fbx"
const NOMES_ROBERTO := {"idle": "parado", "walk": "andar", "walk_slow": "andar_lento", "run": "correr", "attack": "corte",
	"hit": "dano", "death": "morte", "lying": "deitado", "pickup_object": "pegar"}
const LACO_ROBERTO := ["idle", "walk", "walk_slow", "run", "lying"]


func _biblioteca_roberto() -> void:
	var cena: Node = (load(MODELO_ROBERTO) as PackedScene).instantiate()
	var ap: AnimationPlayer = cena.find_children("*", "AnimationPlayer", true, false)[0]
	var lib := AnimationLibrary.new()
	for nome in NOMES_ROBERTO:
		var origem := ""
		for n in ap.get_animation_list():
			if String(n).ends_with("|" + NOMES_ROBERTO[nome]):
				origem = n
		var a: Animation = ap.get_animation(origem).duplicate(true)
		for t in a.get_track_count():  # "roberto_policial_rig/Skeleton3D:osso" -> "Skeleton3D:osso" (raiz = pai do esqueleto)
			var caminho := String(a.track_get_path(t))
			a.track_set_path(t, NodePath(caminho.substr(caminho.find("Skeleton3D:"))))
		a.loop_mode = Animation.LOOP_LINEAR if nome in LACO_ROBERTO else Animation.LOOP_NONE
		_zerar_quadril(a)
		lib.add_animation(nome, a)
		print("ok   - ", nome, " ", snappedf(a.length, 0.01), " s")
	cena.free()
	var err := ResourceSaver.save(lib, SAIDA_ROBERTO, ResourceSaver.FLAG_COMPRESS)
	print("salvo " if err == OK else "ERRO ", SAIDA_ROBERTO)


func _initialize() -> void:
	if "roberto" in OS.get_cmdline_user_args():
		_biblioteca_roberto()
		quit()
		return
	if "leticia" in OS.get_cmdline_user_args():
		_biblioteca_leticia()
		return
	var criatura := "criatura" in OS.get_cmdline_user_args()
	var miguel := "miguel" in OS.get_cmdline_user_args()
	var caio := "caio" in OS.get_cmdline_user_args() or miguel  # o Miguel segue o mesmo caminho do Caio
	var modelo := MODELO_MIGUEL if miguel else MODELO_CAIO
	var fonte := FONTE_CRIATURA if criatura else FONTE
	var saida := SAIDA_CRIATURA if criatura else (SAIDA_MIGUEL if miguel else (SAIDA_CAIO if caio else SAIDA))
	var escala := 1.0  # posições (quadril) na unidade do esqueleto do modelo
	var laco: Array = LACO_CRIATURA if criatura else LACO
	var lib := AnimationLibrary.new()
	for nome in (NOMES_CRIATURA if criatura else NOMES):
		# Caio e Miguel: o idle vem do próprio FBX (Léo, 08/11: com o idle do Nikolai ficava corcunda e com as mãos para frente,
		# porque a pose de repouso do esqueleto dele é outra). Já está na escala do modelo, então não reescala.
		var proprio: bool = caio and nome == "idle"
		var cena: Node = (load(modelo if proprio else fonte % nome) as PackedScene).instantiate()
		var ap: AnimationPlayer = cena.find_children("*", "AnimationPlayer", true, false)[0]
		var a: Animation = ap.get_animation("mixamo_com").duplicate(true)
		cena.free()
		a.loop_mode = Animation.LOOP_LINEAR if nome in laco else Animation.LOOP_NONE
		for t in a.get_track_count():
			if a.track_get_type(t) == Animation.TYPE_POSITION_3D and String(a.track_get_path(t)).ends_with(":mixamorig_Hips"):
				var p0: Vector3 = a.track_get_key_value(t, 0)
				for k in a.track_get_key_count(t):
					var p: Vector3 = a.track_get_key_value(t, k)
					a.track_set_key_value(t, k, Vector3(p0.x, p.y, p0.z))
		if caio and not proprio:
			if escala == 1.0:
				escala = _escala(modelo, a)
			for t in a.get_track_count():
				if a.track_get_type(t) == Animation.TYPE_POSITION_3D:
					for k in a.track_get_key_count(t):
						a.track_set_key_value(t, k, (a.track_get_key_value(t, k) as Vector3) * escala)
		lib.add_animation(nome, a)
		print("ok   - ", nome, " ", snappedf(a.length, 0.01), " s")
	var err := ResourceSaver.save(lib, saida, ResourceSaver.FLAG_COMPRESS)
	print("salvo " if err == OK else "ERRO ", saida, " escala ", escala)
	quit()

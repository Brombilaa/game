class_name DamaModelo3D
extends Node3D
# Modelo 3D da Dama de Sangue feito no Blender do Léo (aprovado 03/12/2026, versão do jogo com ~100 mil triângulos):
# Roberto Ghular esfolado, de barriga para cima em "formato de banco", com a vinha central (flor de dentes) e as sete
# vinhas com orquídeas saindo do peito. 23 clipes no glb (assets/3d/dama/dama_sangue.glb):
#   idle, idle_fase2, transformacao, fase2, dano, dano_flor, morte (18 s, cutscene final),
#   um ataque por flor (laranja, rosa, roxa, amarela, verde, azul, vermelha), longo (chicote) e cuspe (ácido),
#   perder_flor_<cor> (Léo: a flor perdida FECHA em botão, não é arrancada).
# Shape keys: fechada_<cor> em cada flor_<cor> (1 = botão fechado) e grosso na massa.
# DamaVisual cria este nó na sala; ChefeDama avisa cada golpe, ferida, flor perdida e a fase 2.

const ARQUIVO := "res://assets/3d/dama/dama_sangue.glb"
const CORES := ["laranja", "rosa", "roxa", "amarela", "verde", "azul", "vermelha"]
# Roberto tem 1,8 m no Blender; os heróis têm 2,2 unidades (Agente3D.ALTURA). Provisório do Claude.
const ESCALA := 2.2 / 1.8
static var giro := PI / 4.0  # de frente para a câmera isométrica (azimute 45°)
# Onde cada flor fica no clipe idle (osso flor_<cor>_2, no espaço do glb: x, z). Medido no Godot em 05/12.
const FLOR_XZ := {
	"laranja": Vector2(0.486, 0.176), "rosa": Vector2(-1.332, 0.204), "roxa": Vector2(1.462, 0.211),
	"amarela": Vector2(0.220, 0.128), "verde": Vector2(-1.572, 0.169), "azul": Vector2(-1.311, 0.505),
	"vermelha": Vector2(0.857, 0.282),
}
# Golpe de cada ataque: segundos até o impacto dentro do clipe (provisório do Claude, pelo movimento nos vídeos).
const IMPACTO := {
	"laranja": 1.1, "rosa": 1.2, "roxa": 0.9, "amarela": 1.0, "verde": 1.2, "azul": 1.2, "vermelha": 1.3,
	"longo": 1.1, "cuspe": 1.1,
}
const ESCURECER := 0.55  # flor perdida: botão fechado e apagado

var cena: Node3D
var ap: AnimationPlayer
var flores := {}  # cor -> MeshInstance3D
var fechadas := {}  # cor -> alvo da shape key (0 aberta, 1 fechada)
var _valor := {}  # cor -> valor atual (anima até o alvo)
var _apagadas := {}  # cor -> true quando a flor foi perdida (escurece)
var _base := "idle"
var em_cena := false  # a cena da transformação (ou da morte) está mostrando o modelo


static var desligado := false  # capturas de "antes": as formas provisórias no lugar do modelo


static var _cena_glb: PackedScene
static var _tentou := false


# O glb está no Git LFS: sem o LFS (o teste do CI baixa só os ponteiros) a importação falha e a Dama volta às formas
# provisórias do DamaVisual em vez de quebrar.
static func existe() -> bool:
	if desligado:
		return false
	if not _tentou:
		_tentou = true
		if ResourceLoader.exists(ARQUIVO):
			_cena_glb = load(ARQUIVO) as PackedScene
	return _cena_glb != null


# Deslocamento (px do jogo, 64 por unidade 3D) da flor `cor` a partir do centro da Dama. Vale sem janela (testes).
static func deslocamento_flor(cor: String) -> Vector2:
	var p: Vector2 = FLOR_XZ.get(cor, Vector2.ZERO) * ESCALA
	var x := p.x * cos(giro) + p.y * sin(giro)
	var z := -p.x * sin(giro) + p.y * cos(giro)
	return Vector2(x, z) * 64.0


func _init() -> void:
	name = "DamaModelo3D"
	process_priority = 50  # depois do AnimationPlayer: as flores fechadas continuam fechadas em qualquer clipe
	existe()
	cena = _cena_glb.instantiate()
	add_child(cena)
	cena.scale = Vector3.ONE * ESCALA
	cena.rotation.y = giro
	ap = cena.find_child("AnimationPlayer", true, false)
	for n in ["idle", "idle_fase2"]:
		ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	ap.animation_finished.connect(_ao_terminar)
	for cor in CORES:
		var m: MeshInstance3D = cena.find_child("flor_" + cor, true, false)
		flores[cor] = m
		fechadas[cor] = 0.0
		_valor[cor] = 0.0
	for m in cena.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ap.play("idle")


# Posição no mundo de um osso do esqueleto (ex.: "flor_central_2", "peito", "central_04").
func osso(nome: String) -> Vector3:
	var sk: Skeleton3D = cena.find_child("Skeleton3D", true, false)
	var i := sk.find_bone(nome)
	if i < 0:
		return global_position
	return sk.global_transform * sk.get_bone_global_pose(i).origin


func duracao(clip: String) -> float:
	return ap.get_animation(clip).length if ap.has_animation(clip) else 0.0


# Toca um clipe e volta ao parado da fase quando ele acaba. Devolve a duração.
func tocar(clip: String, mistura := 0.15) -> float:
	if not ap.has_animation(clip):
		return 0.0
	ap.play(clip, mistura)
	return duracao(clip)


func _ao_terminar(clip: String) -> void:
	if clip != _base and clip != "morte":
		ap.play(_base, 0.25)
		_girar(giro)


# Vira o corpo para o alvo do golpe (no máximo 70° para cada lado da frente, para não dar as costas à câmera).
# As flores saem um pouco do anel delas no chão até o golpe acabar. Provisório do Claude.
func mirar(alvo: Vector3) -> void:
	var d := alvo - global_position
	if Vector2(d.x, d.z).length() < 0.05:
		return
	var a := atan2(d.x, d.z)
	_girar(giro + clampf(wrapf(a - giro, -PI, PI), -deg_to_rad(70.0), deg_to_rad(70.0)))


func _girar(alvo: float) -> void:
	if not is_inside_tree():
		cena.rotation.y = alvo
		return
	var tw := create_tween()
	tw.tween_property(cena, "rotation:y", alvo, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func entrar_fase2() -> void:
	_base = "idle_fase2"
	tocar("fase2")


# Flor ainda não aberta (botão) ou perdida (fecha e escurece, com o clipe perder_flor_<cor>).
func fechar_flor(cor: String, perdida: bool, animar := true) -> void:
	if not flores.has(cor):
		return
	fechadas[cor] = 1.0
	if not animar:
		_valor[cor] = 1.0
	if perdida and not _apagadas.has(cor):
		_apagadas[cor] = true
		_apagar(flores[cor])
		if animar:
			tocar("perder_flor_" + cor)


func abrir_flor(cor: String) -> void:
	if flores.has(cor) and not _apagadas.has(cor):
		fechadas[cor] = 0.0


func _apagar(m: MeshInstance3D) -> void:
	var base := m.get_active_material(0)
	if base is StandardMaterial3D:
		var mat := (base as StandardMaterial3D).duplicate() as StandardMaterial3D
		mat.albedo_color = mat.albedo_color.darkened(ESCURECER)
		mat.emission_enabled = false
		m.material_override = mat


func _process(dt: float) -> void:
	var tocando := ap.current_animation
	for cor in CORES:
		var alvo: float = fechadas[cor]
		_valor[cor] = move_toward(float(_valor[cor]), alvo, dt * 1.5)
		if tocando == "perder_flor_" + cor:
			continue  # o próprio clipe fecha a flor
		(flores[cor] as MeshInstance3D).set("blend_shapes/fechada_" + cor, float(_valor[cor]))

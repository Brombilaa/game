class_name CenaMorteDama
extends Node
# Morte da Dama de Sangue em cutscene (Léo, 02/12/2026: "muito mais cinematográfico e longo, como cutscene"; aprovada
# no Blender em 03/12). O clipe "morte" do modelo (18 s) faz o corpo se expandir e contrair, derreter em gosma, gritar
# e sobrar só o corpo desfigurado de Roberto; a cena conduz a câmera em planos, o tremor, o clarão e o sangue, e
# escurece o modelo como gosma. As flores que a Dama já perdeu continuam fechadas (DamaModelo3D força a shape key).
# Depois dela a CenaNarrada toca só o que não é imagem (a última frase e as falas do grupo).
# Filho de local3d.gd, no mesmo molde da CenaTransformacao (câmera conduzida pela cena, faixas do cinema).

static var pular := DisplayServer.get_name() == "headless"

# Planos: [início (s), ponto a enquadrar (osso ou "corpo"), altura extra, zoom a mais sobre o do combate (1.0 = 2x)].
# Provisórios do Claude, seguindo os planos da versão do Blender.
const PLANOS := [
	[0.0, "flor_central_2", 0.0, 1.0],   # 1. a cabeça (flor de dentes) convulsiona
	[2.6, "corpo", 1.6, 0.15],           # 2. a criatura inteira pulsa, expande e contrai
	[6.0, "peito", 0.2, 0.8],            # 3. as vinhas deformam e viram gosma no peito
	[9.0, "flor_central_2", 0.0, 0.6],   # 4. o guincho
	[12.0, "corpo", 1.2, 0.35],          # 5. ela se reduz
	[15.0, "corpo", 0.4, 0.75],          # 6. sobram os restos de Roberto
]
const GRITOS := [9.4, 11.0]
const GOSMA_INICIO := 5.5  # o material escurece e fica molhado daqui até o fim
const GOSMA_FIM := 16.0

var room
var mod: DamaModelo3D
var cinema: Cinema
var _cam_alvo := Vector2.ZERO
var _cam_pos := Vector2.ZERO
var _zoom_base := 1.0
var _zoom := 1.0
var _zoom_alvo := 1.0
var _limites: Array = []
var _materiais: Array[StandardMaterial3D] = []
var _cores: Array[Color] = []
var _ativa := false


func tocar(sala, modelo: DamaModelo3D) -> void:
	room = sala
	mod = modelo
	_ativa = true
	var modo_antes = room.mode
	room.mode = room.Mode.CUTSCENE
	room.busy = true
	room.popups.clear()
	room.audio.stop_music()
	var cam: Camera2D = room.camera
	_zoom_base = cam.zoom.x
	_limites = [cam.limit_left, cam.limit_top, cam.limit_right, cam.limit_bottom]
	cam.limit_left = -100000
	cam.limit_top = -100000
	cam.limit_right = 100000
	cam.limit_bottom = 100000
	_cam_pos = cam.position
	_cam_alvo = cam.position
	_zoom = _zoom_base
	_zoom_alvo = _zoom_base
	_preparar_gosma()
	cinema = Cinema.new()
	room.add_child(cinema)
	mod.em_cena = true
	mod.tocar("morte", 0.2)
	mod.ap.seek(0.0, true)
	mod.ap.pause()
	_plano(PLANOS[0])
	await cinema.entrar(0.8)
	mod.ap.play()
	_relogio = 0.0
	var dura := mod.duracao("morte")
	var p := 1
	var g := 0
	var batida := 0.0
	while _relogio < dura + 0.6:
		var t := _relogio
		if p < PLANOS.size() and t >= float(PLANOS[p][0]):
			_plano(PLANOS[p])
			p += 1
		if g < GRITOS.size() and t >= float(GRITOS[g]):
			room.audio.on_boss_appeared()
			_tremer(12.0, 1.0, 0.3)
			_sangue(_iso3(mod.osso("flor_central_2")), 30, 1.3)
			g += 1
		if t < 9.0 and t >= batida:  # pulsos: expande e contrai
			_tremer(5.0 + t * 0.6, 0.25)
			_sangue(_iso3(mod.osso("peito")), 6)
			batida += 0.9
		_gosma(clampf((t - GOSMA_INICIO) / (GOSMA_FIM - GOSMA_INICIO), 0.0, 1.0))
		if t >= dura - 0.05 and mod.ap.is_playing():  # para no último quadro: os restos ficam no altar
			mod.ap.seek(dura - 0.01, true)
			mod.ap.pause()
		await get_tree().process_frame
	# Fim: devolve a câmera; o modelo fica parado no último quadro (os restos).
	_zoom_alvo = _zoom_base
	await cinema.sair(0.6)
	cinema.queue_free()
	cam.zoom = Vector2(_zoom_base, _zoom_base)
	cam.limit_left = _limites[0]
	cam.limit_top = _limites[1]
	cam.limit_right = _limites[2]
	cam.limit_bottom = _limites[3]
	_ativa = false
	room.mode = modo_antes
	room.busy = false


var _relogio := 0.0  # segundos de cena, pelo delta do jogo (acompanha o clipe mesmo com quadros lentos)


func _plano(pl: Array) -> void:
	var alvo := mod.global_position if str(pl[1]) == "corpo" else mod.osso(str(pl[1]))
	_cam_alvo = _iso3(alvo + Vector3(0, float(pl[2]), 0))
	_zoom_alvo = _zoom_base * (1.0 + float(pl[3]))
	_cam_pos = _cam_pos.lerp(_cam_alvo, 0.85)  # corte quase seco entre planos


func _process(delta: float) -> void:
	if not _ativa or room == null:
		return
	_relogio += delta
	var cam: Camera2D = room.camera
	_cam_pos = _cam_pos.lerp(_cam_alvo, 1.0 - exp(-2.0 * delta))
	cam.position = _cam_pos.round()
	_zoom = lerpf(_zoom, _zoom_alvo * float(Cinema.ZOOM_REL[cinema.modo]) if cinema else _zoom_alvo, 1.0 - exp(-2.0 * delta))
	cam.zoom = Vector2(_zoom, _zoom)
	room.queue_redraw()


func _iso3(p: Vector3) -> Vector2:
	return room._iso(Vector2(p.x * 64.0, p.z * 64.0)) + Vector2(0.0, -p.y * room.PX_ALTURA)


func _tremer(forca: float, tempo: float, flash := 0.0) -> void:
	room.fx.shake_time = tempo
	room.fx.shake_px = forca
	if flash > 0.0:
		room.fx.flash_red = flash
		room.fx.flash_strength = 1.5


func _sangue(ponto: Vector2, qtd: int, forca := 1.0) -> void:
	var rng := RandomNumberGenerator.new()
	for i in qtd:
		room.fx.particles.append({"pos": ponto, "vel": Vector2(rng.randf_range(-90, 90), rng.randf_range(-140, 10)) * forca, "life": 1.0, "max": 1.0, "kind": "blood", "size": rng.randf_range(1.5, 3.5)})


# Gosma: cada material do modelo ganha uma cópia que escurece e fica brilhante (molhada) com o tempo.
# As flores perdidas já têm material próprio (apagado) e entram também.
func _preparar_gosma() -> void:
	for m in mod.cena.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var base := mi.material_override if mi.material_override != null else mi.get_active_material(0)
		if not base is StandardMaterial3D:
			continue
		var copia := (base as StandardMaterial3D).duplicate() as StandardMaterial3D
		mi.material_override = copia
		_materiais.append(copia)
		_cores.append(copia.albedo_color)


func _gosma(k: float) -> void:
	for i in _materiais.size():
		var m := _materiais[i]
		m.albedo_color = _cores[i].lerp(Color(0.16, 0.02, 0.03), k * 0.75)
		m.roughness = lerpf(0.85, 0.25, k)
		m.metallic_specular = lerpf(0.5, 0.9, k)

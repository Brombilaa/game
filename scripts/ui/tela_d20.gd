class_name TelaD20
extends CanvasLayer
# Tela do teste de perícia, modelo C "Ritual de obsidiana" (Léo escolheu em 04/12, a partir de uma referência de Baldur's Gate 3):
# painel em arco com a Classe de Dificuldade, um anel de runas em volta do d20 de obsidiana (números incandescentes), o jogador
# clica para rolar, o dado gira e para exatamente no número sorteado, o anel acende marca a marca e, no resultado, vem o
# impacto (soco no dado, ondas de choque, flash, tremida e brasas). Mostra a conta (bônus e total) e a faixa SUCESSO ou FALHA.
# Termina com `fechada` quando o jogador clica (ou aperta Enter/Espaço) depois do resultado.

signal fechada

const OURO := Color(0.62, 0.46, 0.25)
const VERDE := Color(0.45, 0.86, 0.58)
const VERMELHO := Color(0.93, 0.38, 0.33)
const PAPEL := Color(0.96, 0.86, 0.8)
const RUNA := Color(0.88, 0.45, 0.38)
const ESPERA := 0
const ROLANDO := 1
const PRONTO := 2  # resultado na tela, ainda não dá para fechar
const LIBERADO := 3  # resultado lido, o clique fecha
const ENCERRADA := 4
const PAINEL_TAM := Vector2(340, 500)  # cabe na tela interna de 960x540
const ANEL_TAM := 226.0

var dado: DadoD20
var _r: Dictionary
var _duracao := 2.6
var _fundo: ColorRect
var _cena: Control
var _painel: Control
var _anel: Control
var _fx: Control
var _fichas: HBoxContainer
var _faixa: Label
var _dica: Label
var _dica_caixa: PanelContainer
var _estado := ESPERA
var _cor_anel := RUNA
var _spin := 0.0
var _tempo := 0.0
var _ondas: Array[Dictionary] = []
var _brasas: Array[Dictionary] = []
var _flash := Color(1, 1, 1, 0)
var _tremor := 0.0
var impactos := 0  # quantas vezes o impacto do resultado disparou (os testes conferem)


static func resultado_texto(r: Dictionary) -> String:
	if int(r.get("dado", 0)) == 20:
		return "SUCESSO CRÍTICO"
	if int(r.get("dado", 0)) == 1:
		return "FALHA CRÍTICA"
	return "SUCESSO" if r.get("passou", false) else "FALHA"


# `esperar_clique` falso rola na hora (os testes automáticos usam assim).
func montar(r: Dictionary, duracao := 2.6, esperar_clique := true) -> void:
	_r = r
	_duracao = duracao
	layer = 87
	_fundo = ColorRect.new()
	_fundo.color = Color(0, 0, 0, 0.0)
	_fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fundo.mouse_filter = Control.MOUSE_FILTER_STOP
	_fundo.gui_input.connect(_clique)
	add_child(_fundo)
	_cena = Control.new()  # tudo dentro dele treme no impacto
	_cena.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cena.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fundo.add_child(_cena)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cena.add_child(centro)
	_painel = Control.new()
	_painel.custom_minimum_size = PAINEL_TAM
	_painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_painel.draw.connect(_desenhar_painel)
	centro.add_child(_painel)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_top = 24.0
	col.offset_bottom = -20.0
	col.add_theme_constant_override("separation", 3)
	col.alignment = BoxContainer.ALIGNMENT_BEGIN
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_painel.add_child(col)
	var p: Dictionary = TestePericia.PERICIAS.get(str(r.get("pericia", "")), {"nome": "", "atr": ""})
	col.add_child(_rotulo("%s (%s)" % [p["nome"], p["atr"]], 18, PAPEL))
	col.add_child(_rotulo(str(r.get("quem", "")), 13, Color(0.78, 0.66, 0.6)))
	col.add_child(_rotulo("CLASSE DE DIFICULDADE", 12, Color(0.9, 0.82, 0.72)))
	col.add_child(_rotulo(str(int(r["dt"])), 44, Color(1.0, 0.88, 0.8)))
	var anel_centro := CenterContainer.new()
	anel_centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(anel_centro)
	_anel = Control.new()
	_anel.custom_minimum_size = Vector2(ANEL_TAM, ANEL_TAM)
	_anel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anel.draw.connect(_desenhar_anel)
	anel_centro.add_child(_anel)
	dado = DadoD20.new()
	dado.custom_minimum_size = Vector2.ZERO
	var lado := ANEL_TAM * 0.64
	dado.position = Vector2(ANEL_TAM - lado, ANEL_TAM - lado) * 0.5
	dado.size = Vector2(lado, lado)
	dado.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anel.add_child(dado)
	_fichas = HBoxContainer.new()
	_fichas.alignment = BoxContainer.ALIGNMENT_CENTER
	_fichas.add_theme_constant_override("separation", 14)
	_fichas.modulate.a = 0.0
	_fichas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_fichas)
	_faixa = _rotulo("", 26, PAPEL)
	_faixa.modulate.a = 0.0
	col.add_child(_faixa)
	var folga := Control.new()
	folga.size_flags_vertical = Control.SIZE_EXPAND_FILL
	folga.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(folga)
	var caixa_centro := CenterContainer.new()
	caixa_centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(caixa_centro)
	_dica_caixa = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.09, 0.09)
	sb.border_color = OURO
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(9)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	_dica_caixa.add_theme_stylebox_override("panel", sb)
	_dica_caixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caixa_centro.add_child(_dica_caixa)
	_dica = _rotulo("Clique no dado para rolar", 14, Color(0.93, 0.85, 0.72))
	_dica_caixa.add_child(_dica)
	_fx = Control.new()  # ondas de choque, flash e brasas por cima de tudo
	_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.draw.connect(_desenhar_fx)
	_cena.add_child(_fx)
	var t := create_tween()
	t.tween_property(_fundo, "color:a", 0.8, 0.25)
	dado.parou.connect(_revelar)
	if esperar_clique:
		dado.iniciar_ocioso()
	else:
		_rolar()
	set_process(true)


func _rolar() -> void:
	if _estado != ESPERA:
		return
	_estado = ROLANDO
	var t := create_tween()
	t.tween_property(_dica_caixa, "modulate:a", 0.0, 0.2)
	dado.lancar(int(_r["dado"]), _duracao)


func _rotulo(texto: String, tam: int, cor: Color) -> Label:
	var l := Label.new()
	l.text = texto
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


# Contorno do painel em arco: cantos de cima bem arredondados, os de baixo suaves.
static func _contorno(rect: Rect2, raio_cima: float, raio_baixo: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var cantos := [
		[rect.position + Vector2(raio_cima, raio_cima), raio_cima, PI],
		[Vector2(rect.end.x - raio_cima, rect.position.y + raio_cima), raio_cima, PI * 1.5],
		[Vector2(rect.end.x - raio_baixo, rect.end.y - raio_baixo), raio_baixo, 0.0],
		[Vector2(rect.position.x + raio_baixo, rect.end.y - raio_baixo), raio_baixo, PI * 0.5],
	]
	for cn in cantos:
		for i in 13:
			var a: float = cn[2] + (PI * 0.5) * float(i) / 12.0
			pts.append(cn[0] + Vector2(cos(a), sin(a)) * cn[1])
	return pts


func _desenhar_painel() -> void:
	var rect := Rect2(Vector2.ZERO, _painel.size)
	var forma := _contorno(rect, 60.0, 22.0)
	_painel.draw_colored_polygon(forma, Color(0.055, 0.035, 0.05))
	var c := rect.size * Vector2(0.5, 0.42)
	for i in 7:  # névoa vermelha por trás do dado
		_painel.draw_circle(c, 150.0 - i * 19.0, Color(0.5, 0.1, 0.12, 0.05 + 0.012 * i))
	var dentro := _contorno(rect.grow(-7.0), 54.0, 16.0)
	dentro.append(dentro[0])
	var fora := forma.duplicate()
	fora.append(fora[0])
	_painel.draw_polyline(fora, OURO, 3.0, true)
	_painel.draw_polyline(dentro, Color(OURO.r, OURO.g, OURO.b, 0.55), 1.5, true)


func _desenhar_anel() -> void:
	var c := _anel.size * 0.5
	var raio := ANEL_TAM * 0.5 - 6.0
	var acesos := 20 if _estado >= PRONTO else int(dado.progresso * 20.0) if _estado == ROLANDO else 0
	var cor := _cor_anel
	for i in 6:  # disco escuro com vinheta
		_anel.draw_circle(c, raio * (1.0 - i * 0.04), Color(0, 0, 0, 0.12))
	var brilho := 0.9 if _estado != ESPERA else 0.6 + 0.3 * sin(_tempo * 2.2)
	_anel.draw_arc(c, raio, 0, TAU, 96, Color(cor.r, cor.g, cor.b, brilho), 4.0, true)
	_anel.draw_arc(c, raio + 3.0, 0, TAU, 96, Color(cor.r, cor.g, cor.b, 0.18), 7.0, true)
	_anel.draw_arc(c, raio - 10.0, 0, TAU, 96, Color(cor.r, cor.g, cor.b, 0.38), 1.5, true)
	var dt := int(_r["dt"])
	for i in 20:
		var a := -PI * 0.5 + TAU * float(i) / 20.0
		var dir := Vector2(cos(a), sin(a))
		var eh_dt := i + 1 == dt
		var aceso := i < acesos
		var comp := 20.0 if eh_dt else (13.0 if aceso else 8.0)
		var cm := Color(1.0, 0.94, 0.8, 0.95) if eh_dt else Color(cor.r, cor.g, cor.b, 0.95 if aceso else 0.36)
		_anel.draw_line(c + dir * raio, c + dir * (raio - comp), cm, 4.0 if eh_dt else (3.0 if aceso else 1.6))
	# anel interno de runas que gira devagar; cada runa é um traço com ramos decididos pelo índice
	_anel.draw_set_transform(c, _spin, Vector2.ONE)
	for i in 20:
		var a := TAU * float(i) / 20.0
		var dir := Vector2(cos(a), sin(a))
		var pos := dir * (raio - 28.0)
		var tang := Vector2(-dir.y, dir.x)
		var cr := Color(cor.r, cor.g, cor.b, 0.85 if i < acesos else 0.34)
		var h := (i * 37 + 11) % 8
		_anel.draw_line(pos - dir * 7.0, pos + dir * 7.0, cr, 1.8)
		if h & 1:
			_anel.draw_line(pos + dir * 7.0, pos + dir * 2.0 + tang * 6.0, cr, 1.6)
		if h & 2:
			_anel.draw_line(pos - dir * 7.0, pos - dir * 1.0 - tang * 6.0, cr, 1.6)
		if h & 4:
			_anel.draw_line(pos - tang * 5.0, pos + tang * 5.0, cr, 1.6)
	_anel.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _centro_dado() -> Vector2:
	return dado.global_position + dado.size * 0.5 - _fx.global_position


func _desenhar_fx() -> void:
	for b in _brasas:
		var a := clampf(float(b["v"]) / float(b["m"]) * 1.4, 0.0, 1.0)
		var cb: Color = b["c"]
		_fx.draw_circle(b["p"], float(b["t"]) * 1.6, Color(cb.r, cb.g, cb.b, a * 0.18))
		_fx.draw_circle(b["p"], float(b["t"]), Color(cb.r, cb.g, cb.b, a * 0.9))
	var centro := _centro_dado()
	for o in _ondas:
		var co: Color = o["c"]
		_fx.draw_arc(centro, float(o["r"]), 0, TAU, 80, Color(co.r, co.g, co.b, float(o["a"]) * 0.25), float(o["w"]) * 3.0 * float(o["a"]) + 3.0, true)
		_fx.draw_arc(centro, float(o["r"]), 0, TAU, 80, Color(co.r, co.g, co.b, float(o["a"])), float(o["w"]) * float(o["a"]) + 1.0, true)
	if _flash.a > 0.01:
		_fx.draw_rect(Rect2(Vector2.ZERO, _fx.size), _flash)


func _process(delta: float) -> void:
	_tempo += delta
	_spin += delta * (0.35 if _estado == ROLANDO else 0.12)
	if _estado == ROLANDO:
		_spin += delta * 1.2 * (1.0 - dado.progresso)
	# brasas sempre subindo; nascem na base do painel
	if _fx != null and randf() < delta * 14.0:
		var tam := _fx.size
		_brasas.append({"p": Vector2(randf_range(0.0, tam.x), tam.y + 4.0), "vel": Vector2(randf_range(-10, 10), -randf_range(25, 55)), "v": 4.0, "m": 4.0, "t": randf_range(0.8, 2.0), "c": Color(0.93, 0.28, 0.28)})
	for i in range(_brasas.size() - 1, -1, -1):
		var b: Dictionary = _brasas[i]
		b["p"] = b["p"] + b["vel"] * delta
		b["v"] = float(b["v"]) - delta
		if float(b["v"]) <= 0.0:
			_brasas.remove_at(i)
	for i in range(_ondas.size() - 1, -1, -1):
		var o: Dictionary = _ondas[i]
		if float(o["delay"]) > 0.0:
			o["delay"] = float(o["delay"]) - delta
			continue
		o["r"] = float(o["r"]) + ((float(o["max"]) - float(o["r"])) * 6.0 + 60.0) * delta
		o["a"] = float(o["a"]) - delta * 1.7
		if float(o["a"]) <= 0.0:
			_ondas.remove_at(i)
	_flash.a = maxf(0.0, _flash.a - delta * 2.6)
	if _tremor > 0.2:
		_tremor *= pow(0.004, delta)
		_cena.position = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _tremor
	elif _cena != null:
		_cena.position = Vector2.ZERO
	if _anel != null:
		_anel.queue_redraw()
		_fx.queue_redraw()


func _impacto() -> void:
	impactos += 1
	var d := int(_r["dado"])
	var passou: bool = _r["passou"]
	var critico := d == 20 or d == 1
	var cor := Color(0.55, 0.92, 0.45) if passou else Color(0.95, 0.32, 0.25)
	dado.soco = 1.6 if critico else 1.0
	_tremor = 15.0 if critico else (7.0 if passou else 11.0)
	_flash = Color(1.0, 0.96, 0.82, 0.55 if critico else 0.3) if passou else Color(1.0, 0.25, 0.18, 0.4)
	var base := dado.size.x
	_ondas.append({"r": 8.0, "max": base * (1.6 if critico else 1.15), "a": 1.0, "c": cor, "w": 7.0 if critico else 4.0, "delay": 0.0})
	_ondas.append({"r": 8.0, "max": base * (2.0 if critico else 1.5), "a": 1.0, "c": cor, "w": 3.0, "delay": 0.09})
	if critico:
		_ondas.append({"r": 8.0, "max": base * 2.5, "a": 1.0, "c": Color(1.0, 0.94, 0.78), "w": 2.0, "delay": 0.18})
	var origem := _centro_dado()
	for i in (110 if critico else 55 if passou else 28):
		var ang := randf() * TAU
		var vel := randf_range(40.0, 260.0)
		_brasas.append({"p": origem, "vel": Vector2(cos(ang), sin(ang)) * vel, "v": randf_range(0.5, 1.4), "m": 1.4, "t": randf_range(1.0, 2.8), "c": cor})


func _revelar() -> void:
	_estado = PRONTO
	var passou: bool = _r["passou"]
	_cor_anel = VERDE if passou else VERMELHO
	dado.brilho = Color(_cor_anel.r, _cor_anel.g, _cor_anel.b, 0.9)
	dado.queue_redraw()
	_impacto()
	# só o bônus e o total, sem blocos: o número do dado já está no d20 (Léo, 22/11)
	for texto in ["+ %d" % int(_r["bonus"]), "= %d" % int(_r["total"])]:
		_fichas.add_child(_rotulo(texto, 24, PAPEL))
	for rot in _r.get("rotulos", []):  # pista relacionada examinada: "Você leu a agenda: +2"
		_fichas.add_child(_rotulo(str(rot), 14, Color(0.85, 0.66, 0.4)))
	_faixa.text = resultado_texto(_r)
	_faixa.add_theme_color_override("font_color", _cor_anel)
	_faixa.pivot_offset = _faixa.size * 0.5
	_faixa.scale = Vector2(1.6, 1.6)
	_dica.text = "clique para continuar"
	var t := create_tween().set_parallel(true)
	t.tween_property(_fichas, "modulate:a", 1.0, 0.3)
	t.tween_property(_faixa, "modulate:a", 1.0, 0.2)
	t.tween_property(_faixa, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_dica_caixa, "modulate:a", 1.0, 0.4).set_delay(0.9)
	await get_tree().create_timer(0.5).timeout
	_estado = LIBERADO


func _acao() -> void:
	if _estado == ESPERA:
		_rolar()
	elif _estado == LIBERADO:
		_fechar()


func _clique(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed:
		_acao()


func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and (ev.keycode == KEY_ENTER or ev.keycode == KEY_SPACE or ev.keycode == KEY_KP_ENTER):
		_acao()
		get_viewport().set_input_as_handled()


func _fechar() -> void:
	_estado = ENCERRADA
	fechada.emit()
	queue_free()

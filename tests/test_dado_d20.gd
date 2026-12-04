extends SceneTree
# Teste headless do d20 (Léo, 04/12: "primeiro cai um número aleatório e depois vai para o correto"): o dado nunca
# assenta em outra face antes da certa. A rotação desacelera de forma contínua e chega exatamente na face sorteada.
#   godot --headless --path . -s tests/test_dado_d20.gd

var failures := 0


func _initialize() -> void:
	for valor in [1, 7, 13, 20]:
		_roda(valor)
	print("Falhas: %d" % failures if failures > 0 else "OK: test_dado_d20")
	quit(1 if failures > 0 else 0)


func _roda(valor: int) -> void:
	var d := DadoD20.new()
	d.size = Vector2(240, 240)
	root.add_child(d)
	d.lancar(valor, 2.6)
	var anterior := d.q
	var passo_final := 0.0
	var frames := 0
	while d._rodando and frames < 1000:
		d._process(1.0 / 60.0)
		var ang := anterior.angle_to(d.q) if false else 2.0 * acos(clampf(absf(anterior.dot(d.q)), 0.0, 1.0))
		if frames > 120:  # últimos ~0,6 s: nenhum passo brusco
			passo_final = maxf(passo_final, ang)
		anterior = d.q
		frames += 1
	_check(not d._rodando, "d20 %d: termina" % valor)
	_check(passo_final < 0.15, "d20 %d: sem salto no fim (maior passo %.3f rad)" % [valor, passo_final])
	var frente := (Basis(d.q) * d.normais[d.numeros.find(valor)]).z
	_check(frente > 0.999, "d20 %d: a face sorteada fica virada para a frente (%.4f)" % [valor, frente])
	d.queue_free()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		push_error("FALHOU: " + msg)
		print("FALHOU: " + msg)

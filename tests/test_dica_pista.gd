extends SceneTree
# Teste headless da dica falada para achar pista (Léo, 30/11). Rodar com:
#   godot --headless --path . -s tests/test_dica_pista.gd

var failures := 0


func _init() -> void:
	Missao1.reiniciar()
	for cid in DicaPista.dados()["dicas"]:
		var d: Dictionary = DicaPista.dados()["dicas"][cid]
		_check(CaixaFala.NOMES.has(str(d["quem"])), "%s: personagem conhecido" % cid)
		_check(str(d["texto"]).length() > 0 and str(d["texto"]).length() <= 100, "%s: texto curto" % cid)
	var sc := Scenario.load_id("delegacia_17h")
	_check(sc.ok(), "cenário carrega")
	var dp := DicaPista.new()
	_check(dp.tick(DicaPista.ESPERA * 2.0, false, sc, []).is_empty(), "ocupado: relógio parado")
	_check(dp.tick(DicaPista.ESPERA - 1.0, true, sc, []).is_empty(), "antes da espera: calada")
	var f := dp.tick(2.0, true, sc, [])
	_check(f.size() == 1, "depois da espera: uma dica")
	_check(Missao1.tem(DicaPista.marca_de("ficha_desaparecidos")) or Missao1.tem(DicaPista.marca_de("chaveiro_recepcao")), "a dica vira marca")
	_check(dp.tick(DicaPista.ESPERA - 1.0, true, sc, []).is_empty(), "relógio zera depois da dica")
	# Examinar uma pista nova zera o relógio.
	var dq := DicaPista.new()
	dq.tick(DicaPista.ESPERA - 1.0, true, sc, [])
	_check(dq.tick(5.0, true, sc, ["kit_recepcao"]).is_empty(), "pista nova examinada zera o relógio")
	# Sem essencial pendente, nada a dizer.
	var todas: Array = []
	for cid in sc.clues:
		todas.append(cid)
	Missao1.reiniciar()
	_check(DicaPista.new().tick(DicaPista.ESPERA + 1.0, true, sc, todas).is_empty(), "tudo visto: calada")
	# Cada pista essencial dos cenários tem dica escrita.
	for id in ["parque", "delegacia_17h", "biblioteca", "subsolo", "fazenda"]:
		var s := Scenario.load_id(id)
		for cid in s.clues:
			if s.clues[cid].get("essencial", false):
				_check(DicaPista.dados()["dicas"].has(cid), "%s: dica para a essencial %s" % [id, cid])
	print("FALHAS: %d" % failures if failures > 0 else "OK: dica de pista")
	quit(1 if failures > 0 else 0)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FALHA: " + msg)

extends SceneTree
# Teste headless das anotações Flores do diário (Léo, 01/12/2026): cada flor da Dama é anotada quando alguma pista dela
# entra no diário, uma vez só, o rótulo só existe depois, e os dados batem com flores e cenários. Rodar com:
#   godot --headless --path . -s tests/test_flores.gd

var failures := 0


func _initialize() -> void:
	Missao1.reiniciar()
	_antes()
	_por_pista()
	_dados()
	Missao1.reiniciar()
	print("Falhas: %d" % failures if failures > 0 else "OK: test_flores")
	quit(1 if failures > 0 else 0)


func _antes() -> void:
	for f in ["laranja", "azul", "amarela", "rosa", "roxa", "verde", "vermelha"]:
		_check(not Flores.conhecida(f) and Flores.rotulo(f) == "", "sem pista, %s é desconhecida e sem rótulo" % f)
	_check(Flores.ao_examinar().is_empty(), "diário vazio não anota nada")


func _por_pista() -> void:
	Diario.anotar("DELEGACIA", "ficha_desaparecidos_4", "x")
	var novas := Flores.ao_examinar()
	_check(novas.size() == 1 and Flores.conhecida("laranja") and Flores.rotulo("laranja") == "LÂMINA", "ficha 4 anota a flor laranja")
	_check(not Flores.conhecida("azul"), "as outras seguem desconhecidas")
	_check(Flores.ao_examinar().is_empty(), "não anota duas vezes")
	Diario.anotar("FAZENDA", "prateleira_insumos", "x")
	var f := Flores.ao_examinar()
	_check(f.size() == 2 and Flores.conhecida("rosa") and Flores.conhecida("vermelha"), "a prateleira anota rosa e vermelha")
	var n := 0
	for e in Missao1.diario:
		if e["lugar"] == Flores.LUGAR:
			n += 1
	_check(n == 3, "as anotações ficam no diário, no lugar FLORES (%d)" % n)


func _dados() -> void:
	var d := Flores.dados()
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/dama_sangue.json"))
	for fl in j["flores"]:
		_check(d.has(fl["id"]), "toda flor da luta tem anotação: %s" % fl["id"])
		_check(str(d[fl["id"]]["rotulo"]) != "" and (d[fl["id"]]["pistas"] as Array).size() > 0, "anotação completa: %s" % fl["id"])


func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		printerr("FALHOU: " + msg)

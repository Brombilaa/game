extends SceneTree
# Props CC0 por cima do cenário assado (Cenario3D._props_extras): cada lista `<id>.props.json` só pode apontar
# para glbs que existem em assets/3d/props/, e cada glb precisa ter crédito em CREDITOS.md. Rodar com:
#   godot --headless --path . -s tests/test_props_extras.gd

var failures := 0


func _init() -> void:
	var creditos := FileAccess.get_file_as_string("res://assets/3d/props/CREDITOS.md")
	var listas := 0
	var usados := {}
	for arq in DirAccess.get_files_at("res://assets/3d/missao1/"):
		if not arq.ends_with(".props.json"):
			continue
		listas += 1
		var lista = JSON.parse_string(FileAccess.get_file_as_string("res://assets/3d/missao1/" + arq))
		_check(lista is Array and not lista.is_empty(), "%s é uma lista" % arq)
		for p in lista:
			var g := str(p["glb"])
			usados[g] = true
			_check(ResourceLoader.exists("res://assets/3d/props/%s.glb" % g), "%s: %s existe" % [arq, g])
			_check((p["pos"] as Array).size() == 3, "%s: %s tem posição x y z" % [arq, g])
	_check(listas > 0, "há listas de props (%d)" % listas)
	# Cadeiras e mesas do Poly Haven que substituem móveis do protótipo (campo `modelos` do json do cenário).
	var mapa: Dictionary = load("res://scripts/exploration/cenario3d.gd").get_script_constant_map()["MODELOS"]
	var tipos := {}
	for arq in DirAccess.get_files_at("res://assets/3d/missao1/"):
		if arq.ends_with(".json") and not arq.ends_with(".props.json"):
			var d = JSON.parse_string(FileAccess.get_file_as_string("res://assets/3d/missao1/" + arq))
			for m in d.get("modelos", []):
				tipos[m["tipo"]] = true
				_check(mapa.has(m["tipo"]), "%s: tipo de modelo %s existe em MODELOS" % [arq, m["tipo"]])
	for t in tipos:
		if mapa.has(t):
			usados[mapa[t]["glb"]] = true
	for g in usados:
		_check(creditos.contains("`%s.glb`" % g), "%s tem crédito em CREDITOS.md" % g)
	# Nenhum glb solto sem uso nem crédito.
	for pasta in ["polyhaven", "quaternius"]:
		for arq in DirAccess.get_files_at("res://assets/3d/props/" + pasta + "/"):
			if arq.ends_with(".glb"):
				_check(usados.has(pasta + "/" + arq.get_basename()), "%s/%s é usado por algum cenário" % [pasta, arq])
	print("Falhas: %d" % failures if failures > 0 else "OK: props extras")
	quit(1 if failures > 0 else 0)


func _check(c: bool, msg: String) -> void:
	if not c:
		failures += 1
		print("FAIL: ", msg)

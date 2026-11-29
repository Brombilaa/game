extends SceneTree
# Teste headless das fraquezas e resistências dos inimigos (ciclo de elementos, Léo 29/11): afinidade por elemento, armas
# sempre neutras, multiplicador no tiro, no golpe e no ritual, descoberta por pista e no combate (entra no diário uma vez só), ida e volta no save e
# consistência de data/fraquezas.json com inimigos.json e com as pistas dos cenários. Rodar com:
#   godot --headless --path . -s tests/test_fraquezas.gd

var failures := 0
var cfg: CombatConfig
const NO_WALLS: Array[Rect2] = []


func _initialize() -> void:
	cfg = CombatConfig.load_file()
	Missao1.reiniciar()
	_afinidades()
	_dano_arma()
	_dano_ritual()
	_descoberta()
	_criaturas()
	_dados()
	Missao1.reiniciar()
	print("Falhas: %d" % failures if failures > 0 else "OK: test_fraquezas")
	quit(1 if failures > 0 else 0)


func _afinidades() -> void:
	var gd := cfg.game_data
	# Zumbi e Dama são de Sangue: fracos a Morte, resistem a Conhecimento; Energia e Sangue são neutros.
	for kind in ["criatura_sangue", "dama_sangue"]:
		_check(Fraquezas.afinidade(gd, kind, "morte") == "fraqueza", "%s é fraco a Morte" % kind)
		_check(Fraquezas.afinidade(gd, kind, "conhecimento") == "resistencia", "%s resiste a Conhecimento" % kind)
		_check(Fraquezas.afinidade(gd, kind, "energia") == "" and Fraquezas.afinidade(gd, kind, "sangue") == "", "%s é neutro a Energia e Sangue" % kind)
		for neutro in ["balistico", "corpo_a_corpo", "fogo", "ritual"]:
			_check(Fraquezas.afinidade(gd, kind, neutro) == "", "armas e fogo são sempre neutros: %s/%s" % [kind, neutro])
	for kind in ["cultista", "atirador", "roberto_ghular"]:
		for t in ["morte", "conhecimento", "energia", "sangue", "balistico", "corpo_a_corpo"]:
			_check(Fraquezas.afinidade(gd, kind, t) == "", "humano sem elemento é neutro: %s/%s" % [kind, t])
	_check(Fraquezas.afinidade(gd, "", "morte") == "", "agente não tem afinidade")
	_check(Fraquezas.afinidade(gd, "dama_sangue", "atordoado") == "resistencia", "imunidade a atordoar continua na lista")
	_check(is_equal_approx(Fraquezas.multiplicador("fraqueza"), 1.5) and is_equal_approx(Fraquezas.multiplicador("resistencia"), 0.5), "multiplicadores provisórios")
	_check(is_equal_approx(Fraquezas.multiplicador(""), 1.0), "sem afinidade o dano não muda")
	_check(Fraquezas.titulo(gd, "criatura_sangue", "morte") == "Zumbi de Sangue: golpes de Morte ferem mais", "título da fraqueza")
	_check(Fraquezas.titulo(gd, "criatura_sangue", "conhecimento") == "Zumbi de Sangue: golpes de Conhecimento ferem menos", "título da resistência")


# Tiro fixo de 6: armas são neutras, então na Criatura e no cultista sai 6 (crítico dobra).
func _dano_arma() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var rules := CombatRules.new(cfg, rng)
	var resist := 0
	var normal := 0
	var fraco := 0
	for i in 120:
		var a := cfg.make_agent("fernando", Vector2.ZERO)
		a.weapon = a.weapon.duplicate()
		a.weapon["damage_min"] = 6
		a.weapon["damage_max"] = 6
		a.weapon["base_chance"] = 1.0
		a.weapon["mag_size"] = 0
		a.hit_bonus = 1.0
		a.pa = 3
		var kind: String = ["criatura_sangue", "cultista"][i % 2]
		var t := cfg.make_enemy(kind, Vector2(20, 0))
		t.pv = 100
		t.max_pv = 100
		t.defense = 0.0
		var r := rules.attack(a, t, NO_WALLS, [])
		if not r.hit:
			continue
		var base := 12 if r.crit else 6
		_check(r.tipo_dano == ("corpo_a_corpo" if a.weapon.get("melee", false) else "balistico"), "tipo de dano da arma") if i < 2 else null
		_check(r.afinidade == "" and r.damage == base, "%s leva o dano cheio da arma (%d)" % [kind, r.damage])
		if kind == "criatura_sangue":
			resist += 1
		else:
			normal += 1
	_check(resist > 0 and normal > 0, "acertou os dois alvos")
	# Soco no atirador: neutro, 2 fixo continua 2.
	for i in 40:
		var a := cfg.make_agent("fernando", Vector2.ZERO)
		a.weapon = cfg.weapon("soco")
		a.atributos = {}  # sem bônus de Força no soco
		a.weapon["damage_min"] = 2
		a.weapon["damage_max"] = 2
		a.weapon["base_chance"] = 1.0
		a.hit_bonus = 1.0
		a.pa = 3
		var t := cfg.make_enemy("atirador", Vector2(20, 0))
		t.pv = 100
		t.max_pv = 100
		var r := rules.attack(a, t, NO_WALLS, [])
		if r.hit and not r.crit:
			_check(r.afinidade == "" and r.damage == 2, "soco no atirador é neutro (%d)" % r.damage)
			fraco += 1
	_check(fraco > 0, "soco acertou o atirador")


func _dano_ritual() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var rules := CombatRules.new(cfg, rng)
	var rit := RitualRules.new(cfg, rules, SanRules.new(cfg, rng), rng)
	rit.inventory = Inventory.new(cfg.game_data)  # a Eletrocussão gasta um componente de Energia
	for iid in rit.component_items(rit.element("eletrocussao")):
		rit.inventory.add(iid, 5)
	var m := cfg.make_agent("miguel", Vector2.ZERO, {"VIG": 1, "FOR": 1, "INT": 1, "AGI": 1, "PRE": 1})
	m.max_san = 50
	m.san = 50
	for kind in ["criatura_sangue", "cultista", "atirador"]:
		var t := cfg.make_enemy(kind, Vector2(100, 0))
		t.pv = 200
		t.max_pv = 200
		t.defense = 0.0
		m.pa = 3
		var out := rit.cast(m, "eletrocussao", t, NO_WALLS, [])
		_check(out.ok and out.tipo_dano == "energia", "Eletrocussão é dano de Energia (%s)" % kind)
		# Energia é neutra contra Sangue (e contra humanos): sem fraqueza, dano normal 8-12.
		_check(out.afinidade == "" and out.damage >= 8 and out.damage <= 12, "%s leva o dano normal da Eletrocussão (%d)" % [kind, out.damage])


func _descoberta() -> void:
	Missao1.reiniciar()
	var gd := cfg.game_data
	_check(not Fraquezas.conhecida("criatura_sangue", "morte"), "começa sem saber")
	_check(Fraquezas.ao_examinar(gd, "balanco").is_empty(), "pista sem descoberta não anota nada")
	_check(Fraquezas.ao_examinar(gd, "banco_quebrado").is_empty(), "o banco quebrado não ensina mais a resistência (Léo, 29/11)")
	var novas := Fraquezas.ao_examinar(gd, "mesa_leitura")
	_check(novas == ["Zumbi de Sangue: golpes de Morte ferem mais"], "a mesa de leitura ensina que o Zumbi de Sangue teme a Morte")
	_check(Fraquezas.conhecida("criatura_sangue", "morte"), "fica conhecida")
	var e: Dictionary = Missao1.diario[Missao1.diario.size() - 1]
	_check(e["lugar"] == Fraquezas.LUGAR and e["id"] == "frq_criatura_sangue_morte", "entra no diário em INIMIGOS")
	_check(Fraquezas.ao_examinar(gd, "mesa_leitura").is_empty(), "examinar de novo não repete")
	# No combate: primeira vez anota, depois só mostra o aviso.
	var t := cfg.make_enemy("criatura_sangue", Vector2.ZERO)
	var r := {"afinidade": "resistencia", "tipo_dano": "conhecimento"}
	var f := Fraquezas.ao_acertar(gd, t, r)
	_check(f["popup"] == "RESISTE" and f["nova"], "o primeiro golpe de Conhecimento no Zumbi revela a resistência")
	_check(str(Missao1.diario[Missao1.diario.size() - 1]["texto"]).contains("escorre"), "usa o texto de combate")
	f = Fraquezas.ao_acertar(gd, t, r)
	_check(f["popup"] == "RESISTE" and not f["nova"], "o segundo só mostra o aviso")
	_check(Fraquezas.ao_acertar(gd, t, {"afinidade": "", "tipo_dano": "balistico"})["popup"] == "", "golpe neutro não avisa")
	_check(Fraquezas.ao_acertar(gd, cfg.make_agent("fernando", Vector2.ZERO), r)["popup"] == "", "agente não tem afinidade")
	var n := Missao1.diario.size()
	var salvo := JSON.parse_string(JSON.stringify(Missao1.diario)) as Array
	Missao1.reiniciar()
	Missao1.diario = Diario.ler(salvo)
	_check(Missao1.diario.size() == n and Fraquezas.conhecida("criatura_sangue", "conhecimento") and Fraquezas.conhecida("criatura_sangue", "morte"), "as descobertas voltam do save com o diário")


# Seção CRIATURAS (caderno do Miguel): só entra quem foi visto ou tem descoberta; o que falta vem como não conhecido.
func _criaturas() -> void:
	Missao1.reiniciar()
	var gd := cfg.game_data
	_check(Fraquezas.criaturas(gd).is_empty(), "caderno começa vazio")
	Fraquezas.ver("atirador")
	var cs := Fraquezas.criaturas(gd)
	_check(cs.size() == 1 and cs[0]["kind"] == "atirador" and cs[0]["afinidades"].is_empty(), "visto em combate entra sem nada descoberto (atirador é neutro)")
	Fraquezas.ao_examinar(gd, "mesa_leitura")
	cs = Fraquezas.criaturas(gd)
	_check(cs.size() == 2, "descoberta por pista também faz a criatura entrar")
	for c in cs:
		_check(str(c["nota"]) != "", "nota do Miguel: " + str(c["kind"]))
		if c["kind"] == "criatura_sangue":
			var sabe := 0
			for a in c["afinidades"]:
				sabe += 1 if a["conhecida"] else 0
				_check(str(a["miguel"]) != "", "fala do Miguel em cada descoberta")
			_check(c["afinidades"].size() == 2 and sabe == 1, "Criatura com 1 de 2 anotadas")
	var fichas: Dictionary = Fraquezas.dados()["criaturas"]
	for id in gd.ids("inimigos"):
		_check(fichas.has(id), "todo inimigo tem página no caderno: " + id)


func _dados() -> void:
	var gd := cfg.game_data
	var pistas := {}
	for f in DirAccess.get_files_at("res://data/cenarios"):
		if not f.ends_with(".json"):
			continue
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/cenarios/" + f))
		for c in d.get("pistas", []):
			pistas[c["id"]] = true
	var tipos: Dictionary = Fraquezas.dados()["tipos"]
	var ciclo: Dictionary = Fraquezas.dados()["ciclo"]
	var fracos := {}
	var resistidos := {}
	for el in ciclo:
		fracos[ciclo[el]["fraco_a"]] = true
		resistidos[ciclo[el]["resiste_a"]] = true
		_check(ciclo[ciclo[el]["fraco_a"]]["resiste_a"] == el, "ciclo fechado: quem é forte contra %s resiste a ele" % el)
		_check(tipos.has(el), "nome de texto do elemento: " + el)
	_check(ciclo.size() == 4 and fracos.size() == 4 and resistidos.size() == 4, "o ciclo tem os 4 elementos, cada um fraco e resistente a um")
	var cobertas := {}
	for d in Fraquezas.descobertas():
		var k := "%s/%s" % [d["inimigo"], d["tipo"]]
		_check(not cobertas.has(k), "descoberta única: " + k)
		cobertas[k] = true
		_check(Fraquezas.afinidade(gd, d["inimigo"], d["tipo"]) != "", "a descoberta existe em inimigos.json: " + k)
		_check(str(d["texto"]) != "" and str(d.get("combate", "")) != "", "texto de pista e de combate: " + k)
		for p in d["pistas"]:
			_check(pistas.has(p), "pista existe nos cenários: " + str(p))
	for id in gd.ids("inimigos"):
		var e := gd.get_entry("inimigos", id)
		if e["elemento"] != null:
			_check(ciclo.has(e["elemento"]), "elemento do inimigo está no ciclo: " + id)
			for t in [ciclo[e["elemento"]]["fraco_a"], ciclo[e["elemento"]]["resiste_a"]]:
				_check(cobertas.has("%s/%s" % [id, t]), "toda afinidade do ciclo tem como ser descoberta: %s/%s" % [id, t])
		for tipo in (e["fraquezas"] as Array) + (e["resistencias"] as Array):
			if tipo == "atordoado":
				continue
			_check(tipos.has(tipo), "tipo de dano conhecido: %s/%s" % [id, tipo])
			_check(cobertas.has("%s/%s" % [id, tipo]), "toda afinidade tem como ser descoberta: %s/%s" % [id, tipo])


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FALHOU: " + what)

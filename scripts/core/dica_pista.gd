class_name DicaPista
extends RefCounted
# Dica falada para achar pista (Léo, 30/11/2026): se o jogador fica ESPERA s livre num lugar sem examinar nada novo e ainda
# falta uma pista ESSENCIAL já liberada, um dos agentes fala uma linha apontando a área, sem dizer o objeto. Cada dica toca uma vez
# por jogo (marca "dica_<id>" no save). Só a lógica fica aqui (sem nós), para testar em modo headless.
# Tudo provisório do Claude: o tempo (90 s) e os textos de data/dicas_pistas.json.

const ARQUIVO := "res://data/dicas_pistas.json"
const ESPERA := 90.0

static var _cache: Dictionary = {}

var relogio := 0.0
var _vistas := -1  # quantas pistas o grupo tinha vistas na última chamada


static func dados() -> Dictionary:
	if _cache.is_empty():
		var f := FileAccess.open(ARQUIVO, FileAccess.READ)
		var d: Variant = JSON.parse_string(f.get_as_text()) if f else null
		_cache = d if d is Dictionary else {"dicas": {}}
	return _cache


static func marca_de(id: String) -> String:
	return "dica_" + id


# A pista essencial liberada e ainda não vista que tem dica ainda não dita, ou "".
static func pista_pendente(scenario: Scenario, vistas: Array) -> String:
	var livres := scenario.available_clues(vistas)
	for cid in scenario.clues:
		if not scenario.clues[cid].get("essencial", false) or vistas.has(cid) or not livres.has(cid):
			continue
		if dados()["dicas"].has(cid) and not Missao1.tem(marca_de(cid)):
			return cid
	return ""


# Chamada todo quadro. `livre` = exploração sem combate, diálogo, cena, transição nem fala em curso. Devolve as falas a tocar
# (e marca a dica como dita) ou []. Examinar uma pista nova zera o relógio; sem `livre` ele fica parado.
func tick(delta: float, livre: bool, scenario: Scenario, vistas: Array) -> Array:
	if _vistas != vistas.size():
		_vistas = vistas.size()
		relogio = 0.0
	if not livre:
		return []
	relogio += delta
	if relogio < ESPERA:
		return []
	var cid := pista_pendente(scenario, vistas)
	if cid == "":
		relogio = 0.0
		return []
	Missao1.marcar(marca_de(cid))
	relogio = 0.0
	return [dados()["dicas"][cid]]

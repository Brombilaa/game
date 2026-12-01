class_name Flores
extends RefCounted
# Anotações FLORES do diário (Léo, 01/12/2026): a resposta de cada uma das 7 flores da luta final fica anotada quando
# o grupo acha uma pista dela (fichas dos desaparecidos, páginas do necrotério, prateleira do celeiro). Na luta,
# flor anotada mostra o rótulo da resposta sobre ela, desde o começo (DamaVisual). Os dados ficam em
# data/dama_sangue.json ("diario_flores"); provisórios do Claude. Sem nós de tela, para testar em modo headless.

const ARQUIVO := "res://data/dama_sangue.json"
const LUGAR := "FLORES"

static var _cache: Dictionary = {}


static func dados() -> Dictionary:
	if _cache.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(ARQUIVO))
		if d is Dictionary:
			_cache = d.get("diario_flores", {})
	return _cache


static func _ids() -> Array:
	var out: Array = []
	for k in dados():
		if not str(k).begins_with("_"):
			out.append(str(k))
	return out


static func id_entrada(flor: String) -> String:
	return "flor_" + flor


# O grupo já tem a resposta dessa flor no diário?
static func conhecida(flor: String) -> bool:
	var id := id_entrada(flor)
	for e in Missao1.diario:
		if e["id"] == id:
			return true
	return false


# Rótulo curto da resposta ("FOGO") ou "" se o grupo ainda não descobriu.
static func rotulo(flor: String) -> String:
	if not conhecida(flor):
		return ""
	return str((dados().get(flor, {}) as Dictionary).get("rotulo", ""))


# Depois de examinar uma pista: anota as flores cujas pistas já estão no diário. Devolve os títulos novos (para avisar).
static func ao_examinar() -> Array[String]:
	var out: Array[String] = []
	for flor in _ids():
		var d: Dictionary = dados()[flor]
		if conhecida(flor):
			continue
		for pista in d["pistas"]:
			if _no_diario(str(pista)):
				if Diario.anotar(LUGAR, id_entrada(flor), str(d["texto"]), "", str(d["titulo"])):
					out.append(str(d["titulo"]))
				break
	return out


static func _no_diario(id: String) -> bool:
	for e in Missao1.diario:
		if e["id"] == id:
			return true
	return false

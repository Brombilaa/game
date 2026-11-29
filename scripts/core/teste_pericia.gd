class_name TestePericia
extends RefCounted
# Teste de perícia de investigação (Léo, 20/11, roteiro "REGRAS DO TESTE"): d20 + atributo ligado contra uma DT visível
# (8 fácil, 12 média, 15 difícil). 20 natural passa, 1 natural falha. Passou = informação completa; falhou = superficial.
# Uma tentativa por pista: o resultado fica salvo nas marcas ("teste_<id>_passou" ou "teste_<id>_falhou"), que vão no save.
#
# Perícias do jogo (Léo): Ocultismo, Religião, Tecnologia (INT); Diplomacia, Intuição, Intimidação (PRE, correção de 20/11).
# Cada classe soma +2 numa perícia (Léo, 26/11: "faça a diferença por classe"; o Miguel não pode ser o melhor em tudo):
# Combatente em Intimidação, Especialista em Tecnologia, Ocultista em Ocultismo. Provisório: a perícia de cada classe (Claude).
# Quem rola (Léo, 22/11: "jogador escolhe"): a tela de escolha lista cada agente com a perícia e o bônus antes do dado
# (opcoes). Sem escolha (testes, ou se a tela não abrir), rola o agente de maior bônus (melhor).

const PERICIAS := {
	"ocultismo": {"nome": "Ocultismo", "atr": "INT"},
	"religiao": {"nome": "Religião", "atr": "PRE"},
	"tecnologia": {"nome": "Tecnologia", "atr": "INT"},
	"diplomacia": {"nome": "Diplomacia", "atr": "PRE"},
	"intuicao": {"nome": "Intuição", "atr": "PRE"},
	"intimidacao": {"nome": "Intimidação", "atr": "PRE"},
}
const BONUS_CLASSE := 2
const PERICIA_DA_CLASSE := {"combatente": "intimidacao", "especialista": "tecnologia", "ocultista": "ocultismo"}

# A tela do dado rolando (TelaD20) aparece depois da escolha; os testes automáticos a desligam.
static var animar := true

# Detalhes da rolagem desta sessão (id do teste -> resultado). O que vai no save é só passou/falhou, nas marcas.
static var rolados := {}


static func reiniciar() -> void:
	rolados = {}


# Bônus de quem rola: o atributo ligado à perícia (+2 se a perícia é a da classe dele).
static func bonus(pericia: String, atributos: Dictionary, classe: String) -> int:
	var b := int(atributos.get(str(PERICIAS[pericia]["atr"]), 0))
	if str(PERICIA_DA_CLASSE.get(classe, "")) == pericia:
		b += BONUS_CLASSE
	return b


# Classe de um item do grupo ({"classe"}; "ocultista": true vale como classe ocultista, para quem monta o grupo à mão).
static func _classe(m: Dictionary) -> String:
	if m.has("classe"):
		return str(m["classe"])
	return "ocultista" if bool(m.get("ocultista", false)) else ""


# Opções da tela de escolha: um item por agente e perícia, com o bônus de cada um.
static func opcoes(pericias: Array, grupo: Array) -> Array:
	var out: Array = []
	for m in grupo:
		for p in pericias:
			out.append({"pericia": str(p), "quem": str(m.get("nome", "")), "bonus": bonus(str(p), m.get("atributos", {}), _classe(m))})
	return out


# Quem rola entre `grupo` (lista de {"nome", "atributos", "ocultista"}) e com qual perícia de `pericias`: o maior bônus.
static func melhor(pericias: Array, grupo: Array) -> Dictionary:
	var best := {}
	var best_b := -999
	for p in pericias:
		for m in grupo:
			var b := bonus(str(p), m.get("atributos", {}), _classe(m))
			if b > best_b:
				best_b = b
				best = {"pericia": str(p), "quem": str(m.get("nome", "")), "bonus": b}
	return best


# Bônus por pista já examinada (Léo, 29/11: "o jogador não liga sozinho"; +2 provisório do Claude). `bonus_se` de um teste é uma
# lista de {"pista": id, "rotulo": "Você leu a agenda"}, com "valor" opcional (padrão BONUS_PISTA). Conta a pista examinada em
# qualquer lugar (Missao1.diario); dedução do grupo ("ded_<id>") não vale. O jogo só reconhece o que o jogador já viu.
const BONUS_PISTA := 2


static func bonus_pistas(bonus_se: Array) -> Dictionary:
	var total := 0
	var rotulos: Array = []
	for b in bonus_se:
		var pid := str(b.get("pista", ""))
		for e in Missao1.diario:
			if str(e["id"]) == pid:
				total += int(b.get("valor", BONUS_PISTA))
				rotulos.append("%s: +%d" % [str(b.get("rotulo", "Pista relacionada")), int(b.get("valor", BONUS_PISTA))])
				break
	return {"extra": total, "rotulos": rotulos}


# Uma rolagem (sem guardar). `dado` 0 = sorteia (rng); valor de 1 a 20 = dado já rolado (testes).
static func rolar(pericias: Array, dt: int, grupo: Array, rng: RandomNumberGenerator, dado := 0, escolha := {}, extra := {}) -> Dictionary:
	var m := escolha.duplicate() if not escolha.is_empty() else melhor(pericias, grupo)
	if m.is_empty():
		return {}
	var d := dado if dado > 0 else rng.randi_range(1, 20)
	var ex := int(extra.get("extra", 0))
	m["bonus"] = int(m["bonus"]) + ex
	m["extra"] = ex
	m["rotulos"] = extra.get("rotulos", [])
	var total := d + int(m["bonus"])
	var passou := d == 20 or (d != 1 and total >= dt)
	m.merge({"dado": d, "total": total, "dt": dt, "passou": passou})
	return m


# Já foi rolado (ou falhou/passou num save anterior)?
static func feito(id: String) -> bool:
	return Missao1.tem("teste_%s_passou" % id) or Missao1.tem("teste_%s_falhou" % id)


# Teste de uma pista ou cena: uma tentativa só. Repetir devolve o resultado salvo.
static func tentar(id: String, pericias: Array, dt: int, grupo: Array, rng: RandomNumberGenerator, dado := 0, escolha := {}, extra := {}) -> Dictionary:
	if Missao1.tem("teste_%s_passou" % id) or Missao1.tem("teste_%s_falhou" % id):
		var g: Dictionary = rolados.get(id, {})
		g["passou"] = Missao1.tem("teste_%s_passou" % id)
		g["salvo"] = true
		g["dt"] = dt
		if not g.has("pericia"):
			g["pericia"] = str(pericias[0])
		return g
	var r := rolar(pericias, dt, grupo, rng, dado, escolha, extra)
	if r.is_empty():
		return r
	rolados[id] = r
	Missao1.marcar("teste_%s_%s" % [id, "passou" if r["passou"] else "falhou"])
	return r


# Linha para o jogador, em português, com a DT visível: "Ocultismo (INT) DT 12 · Miguel: d20 14 + 3 = 17. Passou."
static func texto(r: Dictionary) -> String:
	if r.is_empty():
		return ""
	var p: Dictionary = PERICIAS.get(str(r.get("pericia", "")), {"nome": "", "atr": ""})
	var cab := "%s (%s) DT %d" % [p["nome"], p["atr"], int(r.get("dt", 0))]
	if r.has("dado"):
		var nat := ""
		if int(r["dado"]) == 20:
			nat = " (20 natural)"
		elif int(r["dado"]) == 1:
			nat = " (1 natural)"
		var pistas := ""
		if not r.get("rotulos", []).is_empty():
			pistas = " (%s)" % ", ".join(r["rotulos"])
		return "%s · %s: d20 %d + %d%s = %d%s. %s." % [cab, r.get("quem", ""), int(r["dado"]), int(r["bonus"]), pistas, int(r["total"]), nat, "Passou" if r["passou"] else "Falhou"]
	return "%s · resultado salvo: %s." % [cab, "passou" if r["passou"] else "falhou"]

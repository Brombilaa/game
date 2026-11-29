extends RefCounted
# Esquema dos arquivos em data/. Cada tabela é um arquivo JSON: uma lista de entradas com
# "id" único, exceto "regras", que é um objeto só. Detalhes e convenções em data/README.md.
#
# Campo: {"t": tipo, "nulo": aceita null (= PENDENTE), ...}
#   t: "int", "num", "texto", "bool", "faixa" ([min, max]), "tamanho" ([largura, altura]),
#      "lista" (lista de textos/ids), "dict_lista" (lista de objetos livres), "atributos" (FOR/AGI/... -> int ou null).
#   valores: lista de textos aceitos.        ref: tabela onde o id (ou cada id da lista) existe.
#   min / max: limites numéricos.             inteiro: faixa de inteiros.

const TABLES := ["regras", "atributos", "classes", "personagens", "condicoes", "armas", "itens", "inimigos", "arvores", "rituais"]

const PERCENT := {"t": "num", "nulo": true, "min": 0.0, "max": 1.0}
const PA := {"t": "int", "nulo": true, "min": 0}
# Elementos dos componentes de ritual (Léo, 19/11): sangue = fluidos, sangue, órgãos, ferrugem; energia = eletricidade,
# tecnologia, fogo, celulares, fios, baterias; morte = ossos de bichos pequenos, cinzas, relógio quebrado, o tempo;
# conhecimento = ouro, joias, livros, escrituras, tomos antigos.
const ELEMENTOS := ["sangue", "energia", "morte", "conhecimento"]

const FIELDS := {
	"regras": {
		"atrasar_por_rodada": {"t": "int", "nulo": false, "min": 0},
		"turnos_chefe_por_rodada_max": {"t": "int", "nulo": false, "min": 1},
		"custo_recarga_pa": PA,
		"custo_ataque_distancia_pa": PA,
		"custo_mira_pa": PA,
		"bonus_mira_precisao": PERCENT,
		"custo_corpo_a_corpo_pa": PA,
		"dano_corpo_a_corpo": {"t": "faixa", "nulo": true, "inteiro": true},
		"precisao_corpo_a_corpo": PERCENT,
		"custo_usar_item_pa": PA,
		"custo_trocar_arma_pa": PA,
		"custo_reanimar_pa": PA,
		"reanimar_pv_percentual": PERCENT,
		"atributo_inicial": {"t": "int", "nulo": true, "min": 0},
		"atributo_pontos_iniciais": {"t": "int", "nulo": true, "min": 0},
		"atributo_max_inicial": {"t": "int", "nulo": true, "min": 0},
		"inventario_espacos": {"t": "int", "nulo": true, "min": 1},
		"bonus_altura": {"t": "num", "nulo": true, "min": 0.0},
		"pv_ganho_por_nivel_por_vig": {"t": "num", "nulo": true, "min": 0.0},
		"san_ganho_por_nivel_por_pre": {"t": "num", "nulo": true, "min": 0.0},
		"for_dano_por_ponto": {"t": "int", "nulo": true, "min": 0},
		"for_dano_armas": {"t": "lista", "nulo": false, "ref": "armas"},  # armas à distância que também ganham o bônus de FOR
		"int_ritual_por_ponto": {"t": "int", "nulo": true, "min": 0},
		"pre_san_por_ponto": {"t": "int", "nulo": true, "min": 0},
		"descanso_normal_percentual": PERCENT,
		"descanso_completo_percentual": PERCENT,
	},
	"atributos": {
		"id": {"t": "texto", "nulo": false},
		"nome": {"t": "texto", "nulo": false},
		"descricao": {"t": "texto", "nulo": false},
	},
	"classes": {
		"id": {"t": "texto", "nulo": false},
		"nome": {"t": "texto", "nulo": false},
		"pv_base": {"t": "int", "nulo": true, "min": 1},
		"pv_por_nivel": {"t": "int", "nulo": true, "min": 0},  # fixo; o Vigor soma de novo a cada nível
		"san_base": {"t": "int", "nulo": true, "min": 0},
		"san_por_nivel": {"t": "int", "nulo": true, "min": 0},
	},
	"personagens": {
		"id": {"t": "texto", "nulo": false},
		"nome": {"t": "texto", "nulo": false},
		"papel": {"t": "texto", "nulo": false},
		"classe": {"t": "texto", "nulo": true, "ref": "classes"},
		"arma_inicial": {"t": "texto", "nulo": true, "ref": "armas"},
		"arma_secundaria": {"t": "texto", "nulo": true, "ref": "armas"},
		"atributos": {"t": "atributos", "nulo": false},
		"arvores_exclusivas": {"t": "lista", "nulo": false, "ref": "arvores"},
		"morte_roteirizada": {"t": "bool", "nulo": false},
		"trio_final": {"t": "bool", "nulo": false},
	},
	"condicoes": {
		"id": {"t": "texto", "nulo": false},
		"nome": {"t": "texto", "nulo": false},
		"duracao": {"t": "texto", "nulo": true, "valores": ["rodadas", "ate_remocao", "situacional"]},
		"rodadas": {"t": "int", "nulo": true, "min": 1},
		"rodadas_max": {"t": "int", "nulo": true, "min": 1},  # duração sorteada entre rodadas e rodadas_max
		"efeito": {"t": "texto", "nulo": true},
		"dano_por_turno": PERCENT,  # fração do PV máximo perdida no início do turno, por acúmulo
		"acumula": {"t": "bool", "nulo": true},
		"acumulo_max": {"t": "int", "nulo": true, "min": 1},
		"remocao": {"t": "texto", "nulo": true},  # item que remove a condição
		"pula_turno": {"t": "bool", "nulo": false},
		"pa_menos": {"t": "int", "nulo": true, "min": 0},  # PA a menos no turno em que a condição está ativa (confuso, derrubado)
		"imobiliza": {"t": "bool", "nulo": true},  # não anda enquanto durar (preso)
		"dano_fixo": {"t": "int", "nulo": true, "min": 0},  # PV perdidos no início do turno, além do percentual (miasma)
	},
	"armas": {
		"id": {"t": "texto", "nulo": false},
		"nome": {"t": "texto", "nulo": false},
		"tipo": {"t": "texto", "nulo": false, "valores": ["distancia", "corpo_a_corpo"]},
		"arma_longa": {"t": "bool", "nulo": false},
		"dano": {"t": "faixa", "nulo": true, "inteiro": true},
		"custo_pa": PA,
		"bonus_mira": PERCENT,  # por arma; null = vale bonus_mira_precisao de regras
		"precisao_base": PERCENT,
		"alcance_maximo": {"t": "num", "nulo": true, "min": 0.0},
		"distancia_ideal": {"t": "faixa", "nulo": true},
		"carregador": {"t": "int", "nulo": true, "min": 0},
		"reserva_maxima": {"t": "int", "nulo": true, "min": 0},
		"efeitos_criticos": {"t": "lista", "nulo": false, "ref": "condicoes"},
	},
	"itens": {
		"id": {"t": "texto", "nulo": false},
		"nome": {"t": "texto", "nulo": false},
		"categoria": {"t": "texto", "nulo": false, "valores": ["consumivel", "equipamento", "missao", "recurso", "componente"]},
		"consumivel": {"t": "bool", "nulo": false},
		"tamanho": {"t": "tamanho", "nulo": true},
		"pilha_max": {"t": "int", "nulo": true, "min": 1},
		"custo_pa_combate": PA,
		"efeito": {"t": "texto", "nulo": true},
		"valor": {"t": "num", "nulo": true},
		"elemento": {"t": "texto", "nulo": true, "valores": ELEMENTOS},  # componente de ritual: elemento que ele alimenta
	},
	"inimigos": {
		"id": {"t": "texto", "nulo": false},
		"nome": {"t": "texto", "nulo": false},
		"pv": {"t": "int", "nulo": true, "min": 1},
		"pa": {"t": "int", "nulo": true, "min": 0},
		"agi": {"t": "int", "nulo": true, "min": 0},  # AGI define a ordem dos turnos (maior age primeiro)
		"percepcao_px": {"t": "int", "nulo": true, "min": 0},  # alcance de percepção (Léo: 300 cultista, 450 atirador); agachado reduz à metade
		"precisao": {"t": "int", "nulo": true},
		"defesa": PERCENT,  # redução percentual do dano recebido
		"ataques": {"t": "lista", "nulo": false, "ref": "armas"},
		"comportamento": {"t": "texto", "nulo": true},
		"elemento": {"t": "texto", "nulo": true, "valores": ELEMENTOS},  # elemento do inimigo (ciclo em fraquezas.json); null = sem elemento, só neutro (Léo, 29/11)
		"resistencias": {"t": "lista", "nulo": false},
		"fraquezas": {"t": "lista", "nulo": false},
		"chefe": {"t": "bool", "nulo": false},
		"fases": {"t": "dict_lista", "nulo": false},
		"drops": {"t": "dict_lista", "nulo": false},  # itens que larga ao morrer: {item, qtd, chance} (provisório do Claude)
	},
	"rituais": {
		"id": {"t": "texto", "nulo": false},
		"nome": {"t": "texto", "nulo": false},
		"descricao": {"t": "texto", "nulo": false},
		"classe": {"t": "texto", "nulo": false, "ref": "classes"},  # só essa classe conhece o ritual
		"alvo": {"t": "texto", "nulo": false, "valores": ["si", "inimigo", "aliado"]},  # aliado inclui o próprio conjurador
		"tipo": {"t": "texto", "nulo": false, "valores": ["defesa", "dano_arma", "dano", "cura"]},
		"custo_pa": PA,
		"custo_san": {"t": "int", "nulo": true, "min": 0},
		"alcance_m": {"t": "num", "nulo": true, "min": 0.0},  # borda a borda; null = só em si
		"valor": {"t": "num", "nulo": true, "min": 0.0},  # defesa: fração de redução; dano_arma: dano extra por ataque
		"dano": {"t": "faixa", "nulo": true, "inteiro": true},  # tipo dano: sorteio na faixa (+ INT)
		"cura_percentual": PERCENT,  # tipo cura: fração do PV máximo do alvo (+ INT)
		"rodadas": {"t": "int", "nulo": true, "min": 1},  # duração do efeito, em turnos do conjurador
		"chance_atordoar": PERCENT,
		"limpa_ruptura": {"t": "bool", "nulo": false},  # sai da ruptura de SAN (GDD #11: ritual de cura)
		"elemento": {"t": "texto", "nulo": false, "valores": ELEMENTOS},  # que componentes o ritual gasta (Léo, 19/11)
		"componentes": {"t": "int", "nulo": false, "min": 0},  # quantos componentes do elemento cada conjuração gasta
	},
	"arvores": {
		"id": {"t": "texto", "nulo": false},
		"nome": {"t": "texto", "nulo": false},
		"tipo": {"t": "texto", "nulo": false, "valores": ["compartilhada", "exclusiva"]},
		"atributo": {"t": "texto", "nulo": true, "ref": "atributos"},
		"personagem": {"t": "texto", "nulo": true, "ref": "personagens"},
		"habilidades": {"t": "dict_lista", "nulo": false},
	},
}

# Campos opcionais aceitos em qualquer entrada de tabela.
const OPTIONAL := {
	"provisorio": {"t": "bool", "nulo": false},
}

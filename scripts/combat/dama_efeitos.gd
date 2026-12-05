class_name DamaEfeitos
extends RefCounted
# Efeitos dos golpes da Dama de Sangue com o modelo do Blender (05/12/2026), refeitos no Godot com as texturas CC0 da
# Kenney (assets/vfx/kenney, ver CREDITOS.md): no Blender eles eram partículas e materiais do Cycles/Eevee, que não
# vêm no glb. Estilo dark (Léo, 01/12: "o resto ficou muito cartunesco, é um jogo dark"): cores escuras e sujas,
# pouco brilho; o grito são ondas de som (anéis), não névoa. Cada efeito é um cartão virado para a câmera que cresce
# e some, ou uma mancha no chão. Tamanhos, cores e tempos provisórios do Claude.

const K := "res://assets/vfx/kenney/kenney_particle_pack/"
const A := "res://assets/vfx/kenney/kenney_smoke_atlas/"
# Atlas de fumaça: quadros de 256 px em grade (CREDITOS.md).
const GRADE := {"fumaca_preta": 5, "nuvem_branca": 5, "gas_verde": 3, "explosao": 3, "clarao": 3}

const SANGUE := Color(0.58, 0.03, 0.05)
const ACIDO := Color(0.55, 0.72, 0.16)
const ROXO := Color(0.52, 0.24, 0.72)
const LARANJA := Color(0.85, 0.4, 0.08)
const MIASMA := Color(0.3, 0.44, 0.48)
const POEIRA := Color(0.45, 0.38, 0.3)

static var _tex := {}
static var _shader: Shader
# As texturas da Kenney são branco no preto (sem transparência): o brilho vira a transparência e a cor vem do efeito,
# assim dá para fazer efeito escuro (sangue, fumaça) sem somar luz. Os atlas de fumaça já têm transparência.
const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec4 cor : source_color = vec4(1.0);
uniform float alfa = 1.0;
uniform bool luma = true;
uniform int billboard = 0;  // 0 nada, 1 de frente para a câmera, 2 só gira em Y
uniform vec2 uv_escala = vec2(1.0);
uniform vec2 uv_desloca = vec2(0.0);
void vertex() {
	UV = UV * uv_escala + uv_desloca;
	if (billboard == 1) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, length(MODEL_MATRIX[2].xyz), 0), vec4(0, 0, 0, 1));
	} else if (billboard == 2) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0), MODEL_MATRIX[3]);
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, length(MODEL_MATRIX[2].xyz), 0), vec4(0, 0, 0, 1));
	}
}
void fragment() {
	vec4 t = texture(tex, UV);
	float m = luma ? max(t.r, max(t.g, t.b)) * t.a : t.a;
	ALBEDO = luma ? cor.rgb : cor.rgb * t.rgb;
	ALPHA = clamp(m * (luma ? 1.8 : 1.0) * cor.a * alfa, 0.0, 1.0);  // o branco das texturas é suave: reforça
}
"""

var mundo: Node  # o SubViewport do mundo 3D da sala
var arvore: SceneTree


static func criar(m: Node) -> DamaEfeitos:
	var e := DamaEfeitos.new()
	e.mundo = m
	e.arvore = m.get_tree()
	return e


static func _t(caminho: String) -> Texture2D:
	if not _tex.has(caminho):
		_tex[caminho] = load(caminho)
	return _tex[caminho]


# `aditivo`: brilho (olho da laranja, faíscas) é mais forte, com a cor clareada; o resto é mistura normal.
func _mat(tex: Texture2D, cor: Color, aditivo := false, billboard := 0) -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.render_priority = 12  # acima da névoa da cripta (ver DamaVisual._mat_transp)
	m.set_shader_parameter("tex", tex)
	m.set_shader_parameter("cor", cor.lightened(0.25) if aditivo else cor)
	m.set_shader_parameter("luma", not tex.resource_path.contains("smoke_atlas"))
	m.set_shader_parameter("billboard", billboard)
	return m


static func _sumir(tw: Tween, m: ShaderMaterial, vida: float) -> void:
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("alfa", v), 1.0, 0.0, vida)


# Cartão virado para a câmera: cresce de `de` a `ate` (unidades 3D) e some em `vida` s.
func cartao(tex: String, pos: Vector3, cor: Color, de: float, ate: float, vida: float, aditivo := false, sobe := 0.0) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var m := _mat(_t(tex), cor, aditivo, 1)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.scale = Vector3.ONE * de
	mundo.add_child(mi)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * ate, vida).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_sumir(tw, m, vida)
	if sobe != 0.0:
		tw.tween_property(mi, "position:y", pos.y + sobe, vida)
	tw.chain().tween_callback(mi.queue_free)
	return mi


# Atlas animado (fumaça, gás): os quadros passam em `vida` s.
func fumaca(atlas: String, pos: Vector3, cor: Color, tam: float, vida: float, sobe := 0.4) -> void:
	var mi := cartao(A + atlas + ".png", pos, cor, tam * 0.6, tam, vida, false, sobe)
	var n: int = GRADE.get(atlas, 1)
	var m: ShaderMaterial = mi.material_override
	m.set_shader_parameter("uv_escala", Vector2(1.0 / n, 1.0 / n))
	var quadro := func(f: float) -> void:
		var i := mini(int(f), n * n - 1)
		m.set_shader_parameter("uv_desloca", Vector2(float(i % n) / n, float(i / n) / n))
	mi.create_tween().tween_method(quadro, 0.0, float(n * n), vida)


# Mancha no chão (sangue, ácido, queimado) que some devagar.
func mancha(tex: String, pos: Vector3, cor: Color, tam: float, dura := 6.0) -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * tam
	var mi := MeshInstance3D.new()
	mi.mesh = q
	var m := _mat(_t(tex), cor)
	mi.material_override = m
	mi.rotation_degrees = Vector3(-90, randf() * 360.0, 0)
	mi.position = pos + Vector3(0, 0.04, 0)
	mi.scale = Vector3.ONE * 0.3
	mundo.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(dura)
	_sumir(tw, m, 2.0)
	tw.tween_callback(mi.queue_free)


# Anel no chão que abre (onda de choque, onda de som).
func onda(pos: Vector3, cor: Color, ate: float, vida: float, tex := "circle_03.png") -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var mi := MeshInstance3D.new()
	mi.mesh = q
	var m := _mat(_t(K + tex), cor)
	mi.material_override = m
	mi.rotation_degrees = Vector3(-90, 0, 0)
	mi.position = pos + Vector3(0, 0.08, 0)
	mi.scale = Vector3.ONE * 0.3
	mundo.add_child(mi)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * ate, vida).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_sumir(tw, m, vida)
	tw.chain().tween_callback(mi.queue_free)


# Gotas que voam de `pos` (sangue, ácido, lascas).
func gotas(pos: Vector3, cor: Color, qtd: int, forca: float, tex := "circle_01.png", tam := 0.2) -> void:
	for i in qtd:
		var q := QuadMesh.new()
		q.size = Vector2.ONE * tam * randf_range(0.6, 1.4)
		var m := _mat(_t(K + tex), cor, false, 1)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = m
		mi.position = pos
		mundo.add_child(mi)
		var v := Vector3(randf_range(-1, 1), randf_range(0.6, 1.6), randf_range(-1, 1)) * forca
		var vida := randf_range(0.45, 0.8)
		var voo := func(t: float) -> void:
			mi.position = pos + v * t + Vector3(0, -4.9 * t * t, 0)
		var tw := mi.create_tween().set_parallel(true)
		tw.tween_method(voo, 0.0, vida, vida)
		_sumir(tw, m, vida)
		tw.chain().tween_callback(mi.queue_free)


# Projétil (cuspe): vai de `de` até `ate` em arco e chama `chegou`.
func projetil(de: Vector3, ate: Vector3, cor: Color, vida: float, chegou: Callable) -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.45
	var m := _mat(_t(K + "circle_01.png"), cor, false, 1)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mundo.add_child(mi)
	var voo := func(t: float) -> void:
		mi.position = de.lerp(ate, t) + Vector3(0, sin(t * PI) * 1.2, 0)
		if randf() < 0.5:
			gotas(mi.position, cor.darkened(0.2), 1, 0.4)
	var tw := mi.create_tween()
	tw.tween_method(voo, 0.0, 1.0, vida)
	tw.tween_callback(mi.queue_free)
	tw.tween_callback(chegou)


# --- Os golpes ---------------------------------------------------------------------------------------
# `de`: de onde sai (flor ou boca, no mundo); `alvos`: pés de quem foi atingido; `ponto`: centro da área (ou INF).

func golpe(id: String, de: Vector3, alvos: Array[Vector3], ponto: Vector3, raio := 1.5) -> void:
	match id:
		"laranja":  # Visão Macabra: o olho da flor arde e a loucura cai sobre o alvo
			cartao(K + "flare_01.png", de, LARANJA, 0.3, 1.6, 0.6, true)
			for p in alvos:
				cartao(K + "twirl_02.png", p + Vector3(0, 1.6, 0), Color(LARANJA, 0.8), 0.4, 1.4, 0.9, true)
				fumaca("fumaca_preta", p + Vector3(0, 1.2, 0), Color(0.25, 0.12, 0.2, 0.85), 1.6, 1.2)
		"rosa":  # Agarrar e Arremessar: o baque no chão
			for p in alvos:
				onda(p, Color(POEIRA, 0.8), 2.4, 0.5, "circle_04.png")
				gotas(p + Vector3(0, 0.3, 0), POEIRA, 10, 2.2, "dirt_02.png", 0.25)
				gotas(p + Vector3(0, 0.8, 0), SANGUE, 8, 1.8)
		"roxa":  # Grito de Confusão: ondas de som saindo da boca, no ar e no chão
			for k in 4:
				arvore.create_timer(0.14 * k).timeout.connect(func() -> void:
					cartao(K + "circle_03.png", de, Color(ROXO, 0.75), 0.6, 4.0 + k, 0.8)
					onda(Vector3(de.x, ponto.y if ponto != Vector3.INF else 0.0, de.z), Color(ROXO, 0.6), raio * 2.4, 0.9, "circle_02.png"))
		"amarela":  # Espinhos de Sangue: rastros de espinhos e o sangue no alvo
			for p in alvos:
				for k in 5:
					var meio := de.lerp(p + Vector3(0, 1.0, 0), randf_range(0.3, 0.9)) + Vector3(randf_range(-0.3, 0.3), randf_range(-0.2, 0.3), randf_range(-0.3, 0.3))
					cartao(K + "trace_03.png", meio, Color(0.62, 0.05, 0.06, 1.0), 0.6, 1.5, 0.6)
				gotas(p + Vector3(0, 1.0, 0), SANGUE, 18, 2.0)
				mancha(K + "circle_01.png", p, Color(SANGUE, 0.85), 1.2)
		"verde":  # Prisão de Tentáculos: o chão estoura onde ele está
			for p in alvos:
				gotas(p + Vector3(0, 0.2, 0), POEIRA, 12, 2.0, "dirt_01.png", 0.3)
				mancha(K + "scorch_02.png", p, Color(0.1, 0.08, 0.06, 0.9), 2.0)
				onda(p, Color(POEIRA, 0.7), 2.0, 0.5, "circle_04.png")
		"azul":  # Miasma Fétido: nuvem de gás escuro na área
			if ponto != Vector3.INF:
				for k in 6:
					var off := Vector3(randf_range(-1, 1), 0.0, randf_range(-1, 1)) * raio * 0.6
					arvore.create_timer(0.12 * k).timeout.connect(func() -> void:
						fumaca("gas_verde", ponto + off + Vector3(0, 0.6, 0), Color(MIASMA, 0.8), raio * 1.4, 2.2, 0.6))
		"vermelha":  # Chuva de Sangue: gotas caindo na área e poças
			if ponto != Vector3.INF:
				for k in 28:
					var alvo := ponto + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * raio
					arvore.create_timer(randf() * 0.9).timeout.connect(func() -> void:
						_gota_caindo(alvo))
				mancha(K + "circle_01.png", ponto, Color(SANGUE, 0.8), raio * 2.0, 8.0)
		"cuspe":  # Cuspida ácida: a bola de ácido em arco, o respingo e a corrosão no chão
			for p in alvos:
				projetil(de, p + Vector3(0, 0.8, 0), ACIDO, 0.45, func() -> void:
					fumaca("gas_verde", p + Vector3(0, 0.8, 0), Color(ACIDO, 0.85), 1.5, 1.0)
					gotas(p + Vector3(0, 0.8, 0), ACIDO, 14, 2.0)
					cartao(K + "spark_05.png", p + Vector3(0, 0.8, 0), Color(0.7, 0.85, 0.3, 0.8), 0.3, 1.4, 0.3, true)
					mancha(K + "scorch_03.png", p, Color(0.28, 0.36, 0.08, 0.9), 1.6))
		"longo":  # Chicote: o estalo e o corte
			for p in alvos:
				cartao(K + "circle_05.png", p + Vector3(0, 1.0, 0), Color(0.9, 0.85, 0.8, 0.6), 0.3, 2.2, 0.25, true)
				gotas(p + Vector3(0, 1.0, 0), SANGUE, 10, 2.2)
				mancha(K + "scorch_01.png", p, Color(0.15, 0.03, 0.03, 0.85), 1.4)


func _gota_caindo(alvo: Vector3) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(0.06, 0.3)
	var m := _mat(_t(K + "trace_02.png"), Color(SANGUE, 0.9), false, 2)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.position = alvo + Vector3(0, 5.0, 0)
	mundo.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_property(mi, "position:y", alvo.y + 0.1, 0.4).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		gotas(alvo + Vector3(0, 0.1, 0), SANGUE, 3, 0.7, "circle_01.png", 0.08)
		mi.queue_free())

class_name DadoD20
extends Control
# Um d20 de verdade (icosaedro) desenhado em 3D no próprio Control: gira, se embaralha e desacelera até parar com o
# número sorteado virado para o jogador. Sem malha nem câmera: projeção ortogonal, faces com sombreado e o número de cada
# face (faces opostas somam 21, como num dado real). Usado pela TelaD20 (teste de perícia, Léo 22/11: "o dado se embaralhando todo").

signal parou

const PHI := 1.6180339887
const LUZ := Vector3(-0.45, -0.6, 0.66)

var verts: Array[Vector3] = []
var faces: Array[PackedInt32Array] = []
var normais: Array[Vector3] = []
var numeros: PackedInt32Array = PackedInt32Array()  # número de cada face
var q := Quaternion(Vector3(0.3, 0.8, 0.5).normalized(), 0.9)
# Obsidiana (modelo C escolhido pelo Léo, 04/12): corpo quase preto arroxeado, arestas de sangue seco, números incandescentes.
var cor_corpo := Color(0.045, 0.03, 0.055)
var cor_luz := Color(0.36, 0.21, 0.31)
var cor_aresta := Color(0.66, 0.35, 0.34)
var cor_num := Color(1.0, 0.54, 0.38)
var cor_brasa := Color(1.0, 0.35, 0.2)
var brilho := Color(0, 0, 0, 0)  # halo do resultado (verde ou vermelho)

var _t := 0.0
var _dur := 2.6
var _rodando := false
var _alvo := Quaternion.IDENTITY
var _eixo1 := Vector3.UP
var _eixo2 := Vector3.RIGHT
var _giro1 := 0.0
var _giro2 := 0.0
var centros: Array[Vector3] = []  # mapeamento de cada triângulo: centro, vetor "para cima" (vértice 0) e "para a direita" do número
var cimas: Array[Vector3] = []
var direitas: Array[Vector3] = []
var progresso := 0.0  # 0 a 1 durante a rolagem (a TelaD20 acende o anel com isto)
var soco := 0.0  # impacto no resultado: o dado cresce e volta
var ocioso := false  # antes do clique: flutua e gira devagar
var _t_ocioso := 0.0


func _init() -> void:
	_montar()


func _montar() -> void:
	var cru: Array[Vector3] = []
	for a in [-1.0, 1.0]:
		for b in [-1.0, 1.0]:
			cru.append(Vector3(0, a, b * PHI))
			cru.append(Vector3(a, b * PHI, 0))
			cru.append(Vector3(b * PHI, 0, a))
	for v in cru:
		verts.append(v.normalized())
	for i in verts.size():
		for j in range(i + 1, verts.size()):
			for k in range(j + 1, verts.size()):
				var e := 2.0 / sqrt(1.0 + PHI * PHI)
				if absf(verts[i].distance_to(verts[j]) - e) < 0.01 and absf(verts[j].distance_to(verts[k]) - e) < 0.01 and absf(verts[i].distance_to(verts[k]) - e) < 0.01:
					faces.append(PackedInt32Array([i, j, k]))
	for f in faces:
		normais.append(((verts[f[0]] + verts[f[1]] + verts[f[2]]) / 3.0).normalized())
	# mapeamento de cada triângulo (face): onde fica o centro e como o número deve ser orientado
	for i in faces.size():
		var f: PackedInt32Array = faces[i]
		centros.append((verts[f[0]] + verts[f[1]] + verts[f[2]]) / 3.0)
		var v0 := verts[f[0]]
		var cima := (v0 - normais[i] * v0.dot(normais[i])).normalized()
		cimas.append(cima)
		direitas.append(normais[i].cross(cima))
	numeros.resize(faces.size())
	var usado := PackedInt32Array()
	usado.resize(faces.size())
	var n := 1
	for a in faces.size():
		if usado[a] == 1:
			continue
		for b in range(a + 1, faces.size()):
			if usado[b] == 0 and normais[a].dot(normais[b]) < -0.99:
				numeros[a] = n
				numeros[b] = 21 - n
				usado[a] = 1
				usado[b] = 1
				n += 1
				break


# Lança o dado: gira por `duracao` segundos e para com `valor` (1 a 20) virado para a frente.
func lancar(valor: int, duracao := 2.6) -> void:
	_dur = duracao
	_t = 0.0
	_rodando = true
	ocioso = false
	soco = 0.0
	_eixo1 = Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5).normalized()
	_eixo2 = Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5).normalized()
	if _eixo1.length() < 0.5 or _eixo2.length() < 0.5:
		_eixo1 = Vector3(0.3, 0.8, 0.5).normalized()
		_eixo2 = Vector3(-0.7, 0.2, 0.6).normalized()
	_giro1 = PI * (4.0 + randf() * 2.0) * (1.0 if randf() < 0.5 else -1.0)
	_giro2 = PI * (2.5 + randf() * 2.0) * (1.0 if randf() < 0.5 else -1.0)
	var f := numeros.find(clampi(valor, 1, 20))
	_alvo = Quaternion(normais[f], Vector3(0, 0, 1))
	# gira o alvo em torno da frente até a aresta de cima ficar reta: o número fica de pé
	var topo := _alvo * (verts[faces[f][0]] - normais[f] * verts[faces[f][0]].dot(normais[f]))
	var ang := atan2(topo.x, -topo.y)
	_alvo = Quaternion(Vector3(0, 0, 1), -ang) * _alvo
	set_process(true)


func parado(valor: int) -> void:  # mostra direto o resultado, sem animação
	_rodando = false
	var f := numeros.find(clampi(valor, 1, 20))
	q = Quaternion(normais[f], Vector3(0, 0, 1))
	_alvo = q
	queue_redraw()


func iniciar_ocioso() -> void:  # espera o clique: o dado flutua e gira devagar sobre o 1
	ocioso = true
	_t_ocioso = 0.0
	_rodando = false
	set_process(true)


func _process(delta: float) -> void:
	if soco > 0.001:
		soco = maxf(0.0, soco - delta * 2.4)
		queue_redraw()
	if ocioso and not _rodando:
		_t_ocioso += delta
		var base := Quaternion(normais[numeros.find(1)], Vector3(0, 0, 1))
		q = Quaternion(Vector3(0.3, 0.8, 0.5).normalized(), _t_ocioso * 0.45) * base
		queue_redraw()
		return
	if not _rodando:
		return
	_t += delta
	var u := clampf(_t / _dur, 0.0, 1.0)
	progresso = u
	# Trajetória determinística que termina exatamente na face sorteada: dois giros (eixos fixos) que desaceleram juntos
	# até zero sobre o alvo. Nunca assenta numa face aleatória antes de ir para a certa, e não há salto no fim.
	var resto := pow(1.0 - u, 3.0)
	q = (Quaternion(_eixo1, _giro1 * resto) * Quaternion(_eixo2, _giro2 * resto) * _alvo).normalized()
	if u >= 1.0:
		q = _alvo
		_rodando = false
		progresso = 1.0
		queue_redraw()
		parou.emit()
		return
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.44
	var u := clampf(_t / _dur, 0.0, 1.0) if _rodando else 1.0
	var escala := 1.0 + (1.0 - clampf(_t / 0.45, 0.0, 1.0)) * 0.45 if _rodando else 1.0  # entra grande e assenta
	r *= escala * (1.0 + soco * 0.22)
	if ocioso and not _rodando:
		c.y += sin(_t_ocioso * 1.7) * size.y * 0.018
	if brilho.a > 0.0:
		for i in 5:
			draw_circle(c, r * (1.18 + i * 0.07), Color(brilho.r, brilho.g, brilho.b, brilho.a * 0.16 / (i + 1)))
	var b := Basis(q)
	var lista: Array[Dictionary] = []
	for i in faces.size():
		var n := b * normais[i]
		if n.z <= 0.0:
			continue
		var pts := PackedVector2Array()
		var prof := 0.0
		for vi in faces[i]:
			var p := b * verts[vi]
			pts.append(c + Vector2(p.x, p.y) * r)
			prof += p.z
		lista.append({"i": i, "n": n, "pts": pts, "z": prof})
	lista.sort_custom(func(x, y): return x["z"] < y["z"])
	var fonte := ThemeDB.fallback_font
	var luz := LUZ.normalized()
	for it in lista:
		var n: Vector3 = it["n"]
		var claro := clampf(n.dot(luz), 0.0, 1.0)
		var cor := cor_corpo.lerp(cor_luz, claro * 0.55)
		cor = cor.lerp(Color.WHITE, pow(claro, 6.0) * 0.18)  # um brilho de resina no lado da luz
		draw_colored_polygon(it["pts"], cor)
		var contorno: PackedVector2Array = it["pts"].duplicate()
		contorno.append(contorno[0])
		draw_polyline(contorno, Color(cor_aresta.r, cor_aresta.g, cor_aresta.b, 0.35 + 0.4 * claro), maxf(1.2, r * 0.012), true)
		if n.z > 0.25:  # o número fica no centro do triângulo, orientado pelo mapeamento da face
			var fi: int = it["i"]
			var txt := str(numeros[fi])
			var tam := 48
			var k := r * 0.0062 * (0.86 if txt.length() > 1 else 1.0)
			var cima2 := b * cimas[fi]
			var dir2 := b * direitas[fi]
			var cen := b * centros[fi]
			var origem := c + Vector2(cen.x, cen.y) * r
			draw_set_transform_matrix(Transform2D(Vector2(dir2.x, dir2.y) * k, -Vector2(cima2.x, cima2.y) * k, origem))
			var medida := fonte.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam)
			var pos := Vector2(-medida.x * 0.5, tam * 0.36)
			var alfa := clampf(n.z * 1.6, 0.0, 1.0)
			for halo in 3:  # brasa: um halo largo e fraco sob o número
				draw_string_outline(fonte, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 18 - halo * 5, Color(cor_brasa.r, cor_brasa.g, cor_brasa.b, alfa * (0.07 + halo * 0.05)))
			draw_string_outline(fonte, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 5, Color(0.1, 0.02, 0.01, alfa * 0.9))
			draw_string(fonte, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(cor_num.r, cor_num.g, cor_num.b, alfa))
			if txt == "6" or txt == "9":  # como num dado de verdade: sublinhado para não confundir
				draw_rect(Rect2(pos.x + medida.x * 0.12, pos.y + 8.0, medida.x * 0.76, 4.0), Color(cor_num.r, cor_num.g, cor_num.b, alfa))
			draw_set_transform_matrix(Transform2D.IDENTITY)

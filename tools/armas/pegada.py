# Pegada: abre os dedos, encosta o cabo na palma, fecha dedo a dedo até tocar a arma. Saída: render + JSON p/ Godot.
# blender -b -P pegada.py -- quem pose prefixo [estilo]
import sys; sys.path.insert(0, __import__("os").path.dirname(__file__))
import maos, bpy, json, math
from mathutils import Vector, Matrix, Quaternion
from mathutils.bvhtree import BVHTree
a = sys.argv[sys.argv.index("--") + 1:]
quem, pose, pre = a[0], a[1], a[2]
estilo = a[3] if len(a) > 3 else "A"
arm, C, d = maos.carregar(quem, "/tmp/pegada/%s_%s.json" % (quem, pose))
sc = bpy.context.scene; dg = bpy.context.evaluated_depsgraph_get()
W = arm.matrix_world
corpo = max([o for o in sc.objects if o.type == "MESH" and o.find_armature() == arm], key=lambda o: len(o.data.vertices))
arma_objs = [o for o in sc.objects if o.type == "MESH" and o not in [corpo] and o.find_armature() is None]
B = lambda n: maos.osso(arm, n)
def head(n): return W @ B(n).head
def grupo(prefixo, minw=0.4):
    idx = {g.index: g.name for g in corpo.vertex_groups}
    out = {}
    for v in corpo.data.vertices:
        for g in v.groups:
            nm = maos.nome(idx[g.group])
            if nm.startswith(prefixo) and g.weight >= minw:
                out.setdefault(nm, []).append(v.index)
    return out
G = grupo("mixamorig_RightHand")
def bvh_arma():
    dg.update()
    vs, fs = [], []
    for o in arma_objs:
        e = o.evaluated_get(dg); m = e.to_mesh(); mw = o.matrix_world
        base = len(vs); vs += [mw @ v.co for v in m.vertices]; fs += [[base + i for i in p.vertices] for p in m.polygons]
        e.to_mesh_clear()
    return BVHTree.FromPolygons(vs, fs)
def verts(indices):
    dg.update()
    e = corpo.evaluated_get(dg); m = e.to_mesh(); mw = corpo.matrix_world
    r = [mw @ m.vertices[i].co for i in indices]; e.to_mesh_clear(); return r
def penetra(bvh, pts, folga):
    pior = 1e9
    for p in pts:
        loc, nor, i, dist = bvh.find_nearest(p)
        if loc is None: continue
        s = (p - loc).dot(nor)
        sd = dist if s >= 0 else -dist
        pior = min(pior, sd)
    return pior < folga, pior
def girar(n, eixo, ang):
    if estilo == 'orig': return
    pb = B(n); M = W.inverted() @ Matrix.Translation(head(n)) @ Matrix.Rotation(ang, 4, eixo) @ Matrix.Translation(-head(n)) @ W
    pb.matrix = M @ pb.matrix; bpy.context.view_layer.update()
cadeias = {"Index": ["mixamorig_RightHandIndex1", "mixamorig_RightHandIndex2", "mixamorig_RightHandIndex3"],
           "Thumb": ["mixamorig_RightHandThumb1", "mixamorig_RightHandThumb2", "mixamorig_RightHandThumb3"]}
mm = (W.to_scale()[0])  # unidades do mundo por unidade do armature
L = (head("mixamorig_RightHandIndex1") - head("mixamorig_RightHand")).length  # palma ~ 9-13 cm
folga = 0.04 * L
def eixo_curva(c):
    p = [head(n) for n in c] + [W @ B(c[-1]).tail]
    ax = (p[1] - p[0]).cross(p[2] - p[1])
    if ax.length < 1e-6 * L: ax = (p[1] - p[0]).cross(p[3] - p[2])
    return ax.normalized()
eixos = {k: eixo_curva(c) for k, c in cadeias.items()}
# normal da palma: para onde os dedos fecham
f = (head("mixamorig_RightHandIndex1") - head("mixamorig_RightHand")).normalized()
ponta = head("mixamorig_RightHandIndex3")
n_palma = (ponta - head("mixamorig_RightHandIndex1")); n_palma = (n_palma - f * n_palma.dot(f)).normalized()
# 1) abrir: dedos retos na direção da palma (f); polegar abre um pouco
def alinhar(n, prox, alvo_dir):
    dcur = (prox() - head(n))
    q = dcur.rotation_difference(alvo_dir)
    ax, ang = q.to_axis_angle()
    if ang > 1e-4: girar(n, ax, ang)
I = cadeias["Index"]
ultimo = [b for b in arm.pose.bones if maos.nome(b.name) in ("mixamorig_RightHandIndex4",)]
d2 = head(I[2]) - head(I[1])
alinhar(I[0], lambda: head(I[1]), f)
alinhar(I[1], lambda: head(I[2]), f)
if ultimo:
    alinhar(I[2], lambda: W @ ultimo[0].head, f)
curva = f.cross(n_palma).normalized()   # girar + em torno dele leva os dedos para a palma
eixos["Index"] = curva

# 2) orientar a arma pela mão (aperto de mão: cano ao longo dos dedos, cabo atravessando a palma) e encostar na palma
vazio = bpy.data.objects["ARMA"]
import numpy as np
# cabo de cada arma em glTF: centro e eixo (de cima para baixo), medidos na malha
CABO = {"pistola_quaternius": ((0, -0.055, -0.035), (0, -0.947, -0.32)), "escopeta_quaternius": ((0, 0.005, -0.215), (0, -0.55, -0.835))}
cg, eg = CABO[d["modelo_arma"]]
gl = lambda v: Vector((v[0], -v[2], v[1]))
centro_l = gl(cg); g_l = gl(eg).normalized()
b_l = Vector((0, -1, 0)); b_l = (b_l - g_l * b_l.dot(g_l)).normalized()
print("EIXO_CABO_local", tuple(round(x, 3) for x in g_l))
k = eixos["Index"].copy()
if k.dot(head("mixamorig_RightHandThumb1") - head("mixamorig_RightHandIndex1")) > 0: k = -k
fw = (f - k * f.dot(k)).normalized(); K_MAO = k.copy()
Ml = Matrix((g_l, b_l, g_l.cross(b_l))).transposed()
Mw = Matrix((k, fw, k.cross(fw))).transposed()
Rw = Mw @ Ml.inverted()  # local -> mundo (rotação)
esc = vazio.matrix_world.to_scale()[0]
EST = {"A": (0.65, 0.25, 1.0), "B": (0.60, 0.08, 1.0), "C": (0.72, 0.38, 2.5), "D": (0.65, 0.42, 1.0), "E": (0.6, 0.5, 1.0), "aberto": (0.65, 0.25, 1.0), "orig": (0.65, 0.25, 1.0)}[estilo]
folga = folga * EST[2]
alvo_c = head("mixamorig_RightHand") + f * (EST[0] * L) + k * (EST[1] * L)
LONGA = "escopeta" in d["modelo_arma"]
M0 = vazio.matrix_world.copy()
def pos_arma(off):
    if estilo == 'orig': return
    if LONGA:
        vazio.matrix_world = Matrix.Translation(n_palma * off) @ M0
        bpy.context.view_layer.update(); return
    c = alvo_c + n_palma * off
    vazio.matrix_world = Matrix.Translation(c - Rw @ (centro_l * esc)) @ Rw.to_4x4() @ Matrix.Scale(esc, 4)
    bpy.context.view_layer.update()
palma_idx = grupo("mixamorig_RightHand", 0.85).get("mixamorig_RightHand", [])
palma = verts(palma_idx)
off = (0.5 * L) if LONGA else (0.8 * L)
pos_arma(off); bvh = bvh_arma(); dentro, pior = penetra(bvh, palma, folga)
while not dentro and off > -0.5 * L:
    off -= 0.01 * L; pos_arma(off); bvh = bvh_arma(); dentro, pior = penetra(bvh, palma, folga)
off += 0.01 * L; pos_arma(off); bvh = bvh_arma()
print("DESLOC palma", off / L)
_d, _p = penetra(bvh, palma, folga * 3)
for idx, pt in zip(palma_idx, palma):
    loc, nor, i_, dist = bvh.find_nearest(pt)
    if loc is not None and dist < folga * 3:
        print("TOQUE", idx, "ao longo de f", round((pt - head("mixamorig_RightHand")).dot(f) / L, 2), "k", round((pt - head("mixamorig_RightHand")).dot(k) / L, 2), "n", round((pt - head("mixamorig_RightHand")).dot(n_palma) / L, 2)); break
import numpy as _np
_P = _np.array([[(pt - head("mixamorig_RightHand")).dot(f) / L, (pt - head("mixamorig_RightHand")).dot(k) / L, (pt - head("mixamorig_RightHand")).dot(n_palma) / L] for pt in palma])
print("PALMA f", _P[:,0].min().round(2), _P[:,0].max().round(2), "k", _P[:,1].min().round(2), _P[:,1].max().round(2), "n", _P[:,2].min().round(2), _P[:,2].max().round(2))
print("CENTRO_ARMA rel", [round((alvo_c - head("mixamorig_RightHand")).dot(x) / L, 2) for x in (f, k, n_palma)])
print("NPALMA", n_palma, "F", f, "K", k, "EIXO", eixos)
if estilo in ('aberto', 'orig'):
    cadeias_fechar = {}
else:
    cadeias_fechar = cadeias
# 3) fechar: falange por falange, da base para a ponta, até tocar
def filhos_de(n):
    r = []
    for k, c in cadeias.items():
        if n in c: r = c[c.index(n):]
    return [x for x in r]
for k, c in cadeias_fechar.items():
    for n in c:
        vs_idx = grupo(n, 0.6).get(n, [])
        total = 0.0; lim = math.radians(110); passo_a = math.radians(3)
        dentro, pior = penetra(bvh, verts(vs_idx), folga)
        if dentro:
            lim_abre = math.radians(60 if k == "Index" else 15)
            while dentro and total > -lim_abre:
                girar(n, eixos[k], -passo_a); total -= passo_a
                dentro, pior = penetra(bvh, verts(vs_idx), folga)
            if dentro and k == "Thumb":
                girar(n, eixos[k], -total); total = 0.0
        else:
            while total < lim:
                girar(n, eixos[k], passo_a); total += passo_a
                dentro, pior = penetra(bvh, verts(vs_idx), folga)
                if dentro:
                    girar(n, eixos[k], -passo_a); total -= passo_a; break
        print("FECHA", n, round(math.degrees(total)))
# saída p/ Godot: rotação local de cada dedo e arma relativa à mão
Ci = C.inverted(); Cgl = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
def gpose(n):
    pb = B(n)
    return Ci @ pb.matrix @ pb.bone.matrix_local.inverted() @ C @ maos.M(d["ossos"][n]["rest"])
res = {"dedos": {}}
for k, c in cadeias.items():
    for n in c:
        pai = d["ossos"][n]["pai"]
        loc = gpose(pai).inverted() @ gpose(n)
        q = loc.to_quaternion().normalized(); res["dedos"][n] = [q.x, q.y, q.z, q.w]
S = Ci @ W.inverted() @ vazio.matrix_world @ Cgl
R = gpose("mixamorig_RightHand").inverted() @ S
res["arma"] = [R[0][0], R[1][0], R[2][0], R[0][1], R[1][1], R[2][1], R[0][2], R[1][2], R[2][2], R[0][3], R[1][3], R[2][3]]
json.dump(res, open(pre + ".json", "w"))
# render
hm = head("mixamorig_RightHand"); i1 = head("mixamorig_RightHandIndex1")
alvo = hm * 0.4 + i1 * 0.6
co = maos.cena_render(alvo, 0.3)
for kk, v in {"A": Vector((1, -0.3, 0.3)), "B": Vector((-1, -0.3, 0.3)), "C": Vector((0.2, -1, 0.6)), "D": -K_MAO}.items():
    maos.vista(co, alvo, v, "%s_%s.png" % (pre, kk))

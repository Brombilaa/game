# Biblioteca: personagem do jogo na pose exata (JSON do Godot) + arma, no Blender.
import bpy, json, math
import numpy as np
from mathutils import Matrix, Vector, Quaternion
JOGO = __import__("os").environ.get("JOGO", "./") + "assets/3d/"
ARQ = {"fernando3d": "personagens/fernando.fbx", "miguel3d": "personagens/miguel.fbx", "nikolai3d": "personagens/nikolai.glb"}

def M(a):  # Transform3D (Godot, colunas da base + origem) -> Matrix 4x4
    return Matrix(((a[0], a[3], a[6], a[9]), (a[1], a[4], a[7], a[10]), (a[2], a[5], a[8], a[11]), (0, 0, 0, 1)))

def nome(n):
    return n.replace("mixamorig:", "mixamorig_")

def carregar(quem, jpath):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    f = JOGO + ARQ[quem]
    if f.endswith(".fbx"):
        bpy.ops.import_scene.fbx(filepath=f, automatic_bone_orientation=False)
    else:
        bpy.ops.import_scene.gltf(filepath=f)
    sc = bpy.context.scene
    for o in list(sc.objects):
        if o.type == "MESH" and o.name.lower().startswith(("cube", "icosphere")):
            bpy.data.objects.remove(o)
    arm = [o for o in sc.objects if o.type == "ARMATURE"][0]
    for o in sc.objects:
        if o.animation_data: o.animation_data.action = None
    d = json.load(open(jpath))
    ossos = d["ossos"]
    bones = {nome(b.name): b for b in arm.pose.bones}
    comuns = [n for n in ossos if n in bones]
    # similaridade C: espaço do esqueleto Godot -> espaço do objeto armature (Umeyama nas posições de rest)
    P = np.array([[*M(ossos[n]["rest"]).translation] for n in comuns])
    Q = np.array([[*bones[n].bone.head_local] for n in comuns])
    mp, mq = P.mean(0), Q.mean(0); X, Y = P - mp, Q - mq
    U, S, Vt = np.linalg.svd(Y.T @ X)
    Dg = np.diag([1, 1, np.sign(np.linalg.det(U @ Vt))])
    R = U @ Dg @ Vt; s = (S * np.diag(Dg)).sum() / (X ** 2).sum(); t = mq - s * R @ mp
    C = Matrix.Identity(4)
    for i in range(3):
        for j in range(3): C[i][j] = s * R[i, j]
        C[i][3] = t[i]
    erro = np.abs((s * (R @ X.T)).T - Y).max()
    print("AJUSTE erro=", erro, "escala=", s, "ossos=", len(comuns))
    Ci = C.inverted()
    # pose: mesma mudança (rest -> pose) no espaço do armature, osso a osso do pai para os filhos
    def fazer(pb):
        n = nome(pb.name)
        if n in ossos:
            Dm = M(ossos[n]["pose"]) @ M(ossos[n]["rest"]).inverted()
            pb.matrix = C @ Dm @ Ci @ pb.bone.matrix_local
            bpy.context.view_layer.update()
        for c in pb.children: fazer(c)
    for pb in arm.pose.bones:
        if pb.parent is None: fazer(pb)
    # arma: modelo glTF -> esqueleto Godot (S) -> armature (C) -> mundo
    antes = set(sc.objects)
    bpy.ops.import_scene.gltf(filepath=JOGO + "armas/%s.glb" % d["modelo_arma"])
    novos = [o for o in sc.objects if o not in antes]
    vazio = bpy.data.objects.new("ARMA", None); sc.collection.objects.link(vazio)
    for o in novos:
        if o.parent is None: o.parent = vazio
    Cgl = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))  # glTF -> Blender
    vazio.matrix_world = arm.matrix_world @ C @ M(d["arma"]) @ Cgl.inverted()
    bpy.context.view_layer.update()
    # deixa tudo em tamanho real (altura do quadril ~1 m) para câmera e luz
    h = osso(arm, "mixamorig_Hips")
    alt = (arm.matrix_world @ h.matrix).translation.z - min((arm.matrix_world @ b.matrix).translation.z for b in arm.pose.bones)
    f = 0.95 / alt if alt > 0 else 1
    raiz = bpy.data.objects.new("RAIZ", None); sc.collection.objects.link(raiz)
    for o in list(sc.objects):
        if o.parent is None and o is not raiz:
            mw = o.matrix_world.copy(); o.parent = raiz; o.matrix_world = mw
    raiz.scale = (f, f, f)
    bpy.context.view_layer.update()
    print("ESCALA_CENA", f)
    return arm, C, d

def mao(arm, lado="Right"):
    for pb in arm.pose.bones:
        if nome(pb.name) == "mixamorig_%sHand" % lado: return pb

def osso(arm, n):
    for pb in arm.pose.bones:
        if nome(pb.name) == n: return pb

def cena_render(alvo, escala=0.3, res=420, amostras=24):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = amostras; sc.cycles.use_denoising = True
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.16, 0.18, 0.2, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.8
    for loc, en in [((1, -1, 1.5), 120), ((-1.2, 1, 0.5), 70), ((0, 0, -1.5), 25), ((0, -1.6, 0.2), 50)]:
        l = bpy.data.lights.new("l", "AREA"); l.energy = en; l.size = 1.5
        o = bpy.data.objects.new("l", l); sc.collection.objects.link(o); o.location = alvo + Vector(loc)
        o.rotation_euler = (alvo - o.location).to_track_quat("-Z", "Y").to_euler()
    cam = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); sc.camera = co
    cam.type = "ORTHO"; cam.ortho_scale = escala
    sc.render.resolution_x = res; sc.render.resolution_y = res
    return co

def vista(co, alvo, direcao, arquivo, cima=Vector((0, 0, 1))):
    co.location = alvo + direcao.normalized() * 3
    co.rotation_euler = (alvo - co.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.render.filepath = arquivo
    bpy.ops.render.render(write_still=True)

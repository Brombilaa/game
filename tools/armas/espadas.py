# Gera 3 espadas (longa, sabre, ritual) no Blender, assa texturas e exporta GLB.
# Uso: blender -b -P espadas.py -- <saida_dir> [nome] [res]
# Convenção do jogo: metros, origem na empunhadura, lâmina para +Z no glTF.
import bpy, bmesh, math, sys, os
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else "/tmp/claude-0/bl/out")
SO = argv[1] if len(argv) > 1 else None
RES = int(argv[2]) if len(argv) > 2 else 1024
os.makedirs(OUT, exist_ok=True)

def limpar():
    bpy.ops.wm.read_factory_settings(use_empty=True)

# ---------- geometria ----------
def loft(nome, secoes, fechar_base=True, fechar_ponta=True):
    """secoes: lista de (z, [(x,y),...]) com o mesmo número de pontos; liga anéis."""
    me = bpy.data.meshes.new(nome); bm = bmesh.new()
    aneis = []
    for z, pts in secoes:
        aneis.append([bm.verts.new(tuple(q) if len(q) == 3 else (q[0], q[1], z)) for q in pts])
    n = len(aneis[0])
    for a, b in zip(aneis, aneis[1:]):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((a[i], a[j], b[j], b[i]))
    if fechar_base: bm.faces.new(list(reversed(aneis[0])))
    if fechar_ponta: bm.faces.new(aneis[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(nome, me); bpy.context.collection.objects.link(ob)
    return ob

def suave(ob, ang=40):
    for p in ob.data.polygons: p.use_smooth = True
    m = ob.modifiers.new("ang", "EDGE_SPLIT"); m.split_angle = math.radians(ang)

def bisel(ob, w=0.002, seg=2):
    m = ob.modifiers.new("bev", "BEVEL"); m.width = w; m.segments = seg; m.limit_method = "ANGLE"

def subdiv(ob, n=1):
    m = ob.modifiers.new("sub", "SUBSURF"); m.levels = n; m.render_levels = n

def aplicar(ob):
    bpy.context.view_layer.objects.active = ob
    for o in bpy.context.selected_objects: o.select_set(False)
    ob.select_set(True)
    for m in list(ob.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)

def cil(nome, r, z0, z1, n=16, r1=None):
    bpy.ops.mesh.primitive_cylinder_add(vertices=n, radius=r, depth=z1 - z0, location=(0, 0, (z0 + z1) / 2))
    ob = bpy.context.active_object; ob.name = nome
    if r1 is not None:
        for v in ob.data.vertices:
            if v.co.z > 0: v.co.x *= r1 / r; v.co.y *= r1 / r
    return ob

def cabo_espiral(nome, r0, z0, z1, voltas, relevo=0.12, tiras=1, n=48, m=160, barriga=0.06):
    secs = []
    for i in range(m + 1):
        u = i / m; z = z0 + (z1 - z0) * u
        pts = []
        for j in range(n):
            th = j / n * 2 * math.pi
            f = (th / (2 * math.pi) * tiras + u * voltas) % 1.0
            sulco = min(f, 1 - f) * 2  # 0 na emenda, 1 no meio da tira
            rr = r0 * (1 + barriga * math.sin(u * math.pi)) * (1 - relevo * (1 - min(1, sulco * 3.0)) ** 2)
            pts.append((rr * math.cos(th), rr * math.sin(th)))
        secs.append((z, pts))
    ob = loft(nome, secs)
    for p in ob.data.polygons: p.use_smooth = True
    return ob

def curva_tubo(nome, pts, raio, perfil=None, res=12):
    cu = bpy.data.curves.new(nome, "CURVE"); cu.dimensions = "3D"
    sp = cu.splines.new("POLY"); sp.points.add(len(pts) - 1)
    for p, c in zip(sp.points, pts): p.co = (c[0], c[1], c[2], 1)
    cu.bevel_depth = raio; cu.bevel_resolution = 3; cu.use_fill_caps = True
    ob = bpy.data.objects.new(nome, cu); bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    for o in bpy.context.selected_objects: o.select_set(False)
    ob.select_set(True)
    bpy.ops.object.convert(target="MESH")
    return bpy.context.active_object

def helice(nome, r, z0, z1, voltas, raio_fio, fase=0.0, n=24, sentido=1):
    pts = []
    tot = int(voltas * n)
    for i in range(tot + 1):
        t = i / tot; a = fase + sentido * t * voltas * 2 * math.pi
        pts.append((r * math.cos(a), r * math.sin(a), z0 + (z1 - z0) * t))
    return curva_tubo(nome, pts, raio_fio)

# ---------- materiais procedurais ----------
def no(nt, tipo, **kw):
    n = nt.nodes.new(tipo)
    for k, v in kw.items():
        if k.startswith("in_"):
            key = k[3:].replace("_", " ")
            (n.inputs[int(key)] if key.isdigit() else n.inputs[key]).default_value = v
        else: setattr(n, k, v)
    return n

def mat_base(nome):
    m = bpy.data.materials.new(nome); m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    out = no(nt, "ShaderNodeOutputMaterial"); bs = no(nt, "ShaderNodeBsdfPrincipled")
    nt.links.new(bs.outputs[0], out.inputs[0])
    coord = no(nt, "ShaderNodeTexCoord")
    return m, nt, bs, coord

def ramp(nt, entrada, cores):
    r = no(nt, "ShaderNodeValToRGB")
    els = r.color_ramp.elements
    while len(els) > len(cores): els.remove(els[-1])
    while len(els) < len(cores): els.new(0.5)
    for e, (p, c) in zip(els, cores):
        e.position = p; e.color = (c[0], c[1], c[2], 1)
    nt.links.new(entrada, r.inputs[0]); return r

def mistura(nt, a, b, fator, modo="MIX"):
    m = no(nt, "ShaderNodeMix", data_type="RGBA", blend_type=modo)
    for sock, v in ((m.inputs[0], fator), (m.inputs[6], a), (m.inputs[7], b)):
        if isinstance(v, (tuple, list)): sock.default_value = (v[0], v[1], v[2], 1) if sock.type == "RGBA" else v[0]
        elif isinstance(v, float): sock.default_value = v
        else: nt.links.new(v, sock)
    return m.outputs[2]

def bump(nt, bs, altura, forca=0.4, dist=0.002):
    b = no(nt, "ShaderNodeBump", in_Strength=forca, in_Distance=dist)
    nt.links.new(altura, b.inputs["Height"]); nt.links.new(b.outputs[0], bs.inputs["Normal"])

def mat_aco(nome, base=(0.55, 0.56, 0.58), escuro=(0.18, 0.17, 0.16), ferrugem=0.0, riscos=1.0, rugo=(0.22, 0.55), runas=None, runa_cor=(0.25, 0.02, 0.02)):
    m, nt, bs, co = mat_base(nome)
    bs.inputs["Metallic"].default_value = 1.0
    obj = co.outputs["Object"]
    # riscos: ruído muito esticado ao longo da lâmina (Z)
    mp = no(nt, "ShaderNodeMapping", in_Scale=(60, 60, 2)); nt.links.new(obj, mp.inputs[0])
    rs = no(nt, "ShaderNodeTexNoise", in_Scale=6.0, in_Detail=12.0, in_Roughness=0.7); nt.links.new(mp.outputs[0], rs.inputs[0])
    mp2 = no(nt, "ShaderNodeMapping", in_Scale=(2, 2, 300), in_Rotation=(0, 0.25, 0.3)); nt.links.new(obj, mp2.inputs[0])
    rs2 = no(nt, "ShaderNodeTexNoise", in_Scale=4.0, in_Detail=6.0); nt.links.new(mp2.outputs[0], rs2.inputs[0])
    nz = no(nt, "ShaderNodeTexNoise", in_Scale=18.0, in_Detail=10.0, in_Roughness=0.65); nt.links.new(obj, nz.inputs[0])
    man = no(nt, "ShaderNodeTexNoise", in_Scale=7.0, in_Detail=4.0); nt.links.new(obj, man.inputs[0])
    vor = no(nt, "ShaderNodeTexVoronoi", in_Scale=180.0); nt.links.new(obj, vor.inputs[0])
    cor = ramp(nt, rs.outputs[0], [(0.3, [c * 0.8 for c in base]), (0.7, [min(1, c * 1.15) for c in base])]).outputs[0]
    manch = ramp(nt, man.outputs[0], [(0.42, (0, 0, 0)), (0.72, (0.7, 0.7, 0.7))]).outputs[0]
    cor = mistura(nt, cor, escuro, manch, "MIX")
    alt = no(nt, "ShaderNodeMath", operation="MULTIPLY", in_1=0.0)
    pit = ramp(nt, vor.outputs[0], [(0.0, (1, 1, 1)), (0.12, (0, 0, 0))]).outputs[0]
    cor = mistura(nt, cor, [c * 0.45 for c in escuro], pit, "MIX")
    if ferrugem > 0:
        fr = no(nt, "ShaderNodeTexNoise", in_Scale=9.0, in_Detail=12.0, in_Roughness=0.75); nt.links.new(obj, fr.inputs[0])
        frm = ramp(nt, fr.outputs[0], [(0.62 - 0.12 * ferrugem, (0, 0, 0)), (0.7 - 0.1 * ferrugem, (1, 1, 1))]).outputs[0]
        frc = ramp(nt, nz.outputs[0], [(0.3, (0.18, 0.06, 0.02)), (0.7, (0.42, 0.17, 0.05))]).outputs[0]
        cor = mistura(nt, cor, frc, frm, "MIX")
    if runas:
        img = bpy.data.images.load(runas)
        tx = no(nt, "ShaderNodeTexImage", image=img, extension="CLIP")
        uvr = no(nt, "ShaderNodeUVMap", uv_map="RUNAS"); nt.links.new(uvr.outputs[0], tx.inputs[0])
        cor = mistura(nt, cor, runa_cor, tx.outputs["Color"], "MIX")
    nt.links.new(cor, bs.inputs["Base Color"])
    rr = ramp(nt, rs.outputs[0], [(0.3, (rugo[0],) * 3), (0.8, (rugo[1],) * 3)]).outputs[0]
    rr = mistura(nt, rr, (0.75, 0.75, 0.75), manch, "MIX")
    nt.links.new(rr, bs.inputs["Roughness"])
    h = no(nt, "ShaderNodeMath", operation="ADD"); nt.links.new(rs2.outputs[0], h.inputs[0]); nt.links.new(pit, h.inputs[1])
    h2 = no(nt, "ShaderNodeMath", operation="MULTIPLY", in_1=riscos); nt.links.new(h.outputs[0], h2.inputs[0])
    bump(nt, bs, h2.outputs[0], 0.25, 0.0008)
    m["metal"] = 1.0
    return m

def mat_couro(nome, cor=(0.16, 0.08, 0.04), escala=220.0):
    m, nt, bs, co = mat_base(nome)
    obj = co.outputs["Object"]
    vo = no(nt, "ShaderNodeTexVoronoi", in_Scale=escala * 2.5, feature="DISTANCE_TO_EDGE"); nt.links.new(obj, vo.inputs[0])
    nz = no(nt, "ShaderNodeTexNoise", in_Scale=40.0, in_Detail=8.0); nt.links.new(obj, nz.inputs[0])
    gs = no(nt, "ShaderNodeTexNoise", in_Scale=6.0, in_Detail=3.0); nt.links.new(obj, gs.inputs[0])
    c = ramp(nt, nz.outputs[0], [(0.3, [x * 0.6 for x in cor]), (0.7, [min(1, x * 1.5) for x in cor])]).outputs[0]
    gasto = ramp(nt, gs.outputs[0], [(0.55, (0, 0, 0)), (0.75, (1, 1, 1))]).outputs[0]
    c = mistura(nt, c, [min(1, x * 2.2) for x in cor], gasto, "MIX")
    sulco = ramp(nt, vo.outputs["Distance"], [(0.0, (0, 0, 0)), (0.12, (1, 1, 1))]).outputs[0]
    c = mistura(nt, [x * 0.35 for x in cor], c, sulco, "MIX")
    nt.links.new(c, bs.inputs["Base Color"])
    rr = ramp(nt, gs.outputs[0], [(0.4, (0.75,) * 3), (0.8, (0.45,) * 3)]).outputs[0]
    nt.links.new(rr, bs.inputs["Roughness"])
    bump(nt, bs, sulco, 0.3, 0.0004)
    m["metal"] = 0.0
    return m

def mat_latao(nome, cor=(0.62, 0.44, 0.16), patina=0.6):
    m, nt, bs, co = mat_base(nome)
    bs.inputs["Metallic"].default_value = 1.0
    obj = co.outputs["Object"]
    nz = no(nt, "ShaderNodeTexNoise", in_Scale=25.0, in_Detail=10.0, in_Roughness=0.7); nt.links.new(obj, nz.inputs[0])
    pt = no(nt, "ShaderNodeTexNoise", in_Scale=12.0, in_Detail=8.0); nt.links.new(obj, pt.inputs[0])
    c = ramp(nt, nz.outputs[0], [(0.3, [x * 0.75 for x in cor]), (0.7, [min(1, x * 1.2) for x in cor])]).outputs[0]
    pm = ramp(nt, pt.outputs[0], [(0.65 - 0.25 * patina, (0, 0, 0)), (0.72 - 0.2 * patina, (1, 1, 1))]).outputs[0]
    c = mistura(nt, c, (0.12, 0.16, 0.11), pm, "MIX")
    nt.links.new(c, bs.inputs["Base Color"])
    rr = ramp(nt, pm, [(0.0, (0.3,) * 3), (1.0, (0.8,) * 3)]).outputs[0]
    nt.links.new(rr, bs.inputs["Roughness"])
    bump(nt, bs, nz.outputs[0], 0.15, 0.0006)
    m["metal"] = 1.0
    return m

def mat_cordao(nome, cor=(0.35, 0.03, 0.03)):
    m, nt, bs, co = mat_base(nome)
    obj = co.outputs["Object"]
    wv = no(nt, "ShaderNodeTexWave", wave_type="BANDS", bands_direction="Z", in_Scale=260.0, in_Distortion=2.0, in_Detail=4.0); nt.links.new(obj, wv.inputs[0])
    nz = no(nt, "ShaderNodeTexNoise", in_Scale=60.0, in_Detail=6.0); nt.links.new(obj, nz.inputs[0])
    c = ramp(nt, wv.outputs[1], [(0.1, [x * 0.4 for x in cor]), (0.9, [min(1, x * 1.4) for x in cor])]).outputs[0]
    c = mistura(nt, c, [x * 0.5 for x in cor], nz.outputs[0], "MULTIPLY")
    nt.links.new(c, bs.inputs["Base Color"])
    bs.inputs["Roughness"].default_value = 0.85
    bump(nt, bs, wv.outputs[1], 0.7, 0.0008)
    m["metal"] = 0.0
    return m

def mat_madeira(nome, cor=(0.2, 0.09, 0.04)):
    m, nt, bs, co = mat_base(nome)
    obj = co.outputs["Object"]
    mp = no(nt, "ShaderNodeMapping", in_Scale=(30, 30, 1.5)); nt.links.new(obj, mp.inputs[0])
    wv = no(nt, "ShaderNodeTexWave", wave_type="RINGS", in_Scale=6.0, in_Distortion=6.0, in_Detail=6.0); nt.links.new(mp.outputs[0], wv.inputs[0])
    c = ramp(nt, wv.outputs[1], [(0.2, [x * 0.55 for x in cor]), (0.8, [min(1, x * 1.5) for x in cor])]).outputs[0]
    nt.links.new(c, bs.inputs["Base Color"])
    bs.inputs["Roughness"].default_value = 0.55
    bump(nt, bs, wv.outputs[1], 0.3, 0.0008)
    m["metal"] = 0.0
    return m

def dar(ob, mat):
    ob.data.materials.clear(); ob.data.materials.append(mat)

# ---------- espadas ----------
def secao_lamina(w, t, fuller, gume_dir=False, costas=0.0):
    """Seção da lâmina: losango com sulco (fuller) opcional. w meia-largura, t espessura."""
    f = fuller  # 0..1 profundidade do sulco
    pts = [(w, 0), (0.55 * w, 0.5 * t), (0.22 * w, 0.5 * t), (0.12 * w, (0.5 - 0.3 * f) * t), (-0.12 * w, (0.5 - 0.3 * f) * t), (-0.22 * w, 0.5 * t), (-0.55 * w, 0.5 * t), (-w, 0)]
    if gume_dir:  # sabre: costas grossas em -x, gume em +x
        pts = [(w, 0), (0.4 * w, 0.42 * t), (0.0, 0.5 * t), (-0.35 * w, (0.5 - 0.3 * f) * t), (-0.6 * w, (0.5 - 0.3 * f) * t), (-0.75 * w, 0.5 * t), (-w, 0.45 * t), (-w - costas, 0.0)]
    baixo = [(x, -y) for x, y in reversed(pts[1:-1])]
    return pts + baixo

def lamina(nome, L, w0, w1, t, fuller_ate=0.7, ponta=0.12, curva=0.0, ondas=0, amp_onda=0.0, sabre=False, n=40):
    secs = []
    for i in range(n + 1):
        u = i / n; z = u * L
        if u < 1 - ponta / L * 1.0:
            w = w0 + (w1 - w0) * u
        else:
            k = (1 - u) / (ponta / L); w = w1 * max(k, 0.0) ** 0.8
        if ondas: w = w * (1 + amp_onda * math.sin(u * ondas * 2 * math.pi) * min(1, (1 - u) * 4) * min(1, u * 8))
        w = max(w, 0.0006)
        f = 1.0 if u < fuller_ate else max(0.0, 1 - (u - fuller_ate) / 0.08)
        tt = t * (1 - 0.55 * u)
        pts = secao_lamina(w, max(tt, 0.0008), f, gume_dir=sabre, costas=0.0)
        dx = curva * (u ** 2)
        if sabre and u > 1 - ponta / L:  # ponta do sabre sobe para as costas
            dx -= (u - (1 - ponta / L)) / (ponta / L) * w1 * 0.6
        secs.append((z, [(x + dx, y) for x, y in pts]))
    ob = loft(nome, secs, fechar_ponta=True)
    suave(ob, 50)
    return ob

def espada_longa():
    pe = []
    bl = lamina("lamina", 0.84, 0.026, 0.020, 0.008, fuller_ate=0.62, ponta=0.10); pe.append(bl)
    # ricasso (base sem gume)
    # cruzeta: barra quadrada com pontas alargadas e curvadas
    secs = []
    for i in range(21):
        u = i / 20; x = -0.11 + 0.22 * u
        a = 0.008 + 0.006 * (abs(u - 0.5) * 2) ** 3
        zc = 0.012 * (abs(u - 0.5) * 2) ** 2
        secs.append((x, [(zc - a, -a), (zc + a, -a), (zc + a, a), (zc - a, a)]))
    cz = loft("cruzeta", [(x, [(p[1], p[0]) for p in s]) for x, s in secs])  # monta no eixo X depois
    for v in cz.data.vertices:
        x0, y0, z0 = v.co.x, v.co.y, v.co.z
        v.co = Vector((z0, x0, y0 - 0.008))
    cz.data.update(); bisel(cz, 0.0025, 2); subdiv(cz, 1); suave(cz, 60); pe.append(cz)
    # bloco central da cruzeta
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, -0.008)); bc = bpy.context.active_object; bc.name = "bloco"
    bc.scale = (0.034, 0.02, 0.03); bpy.ops.object.transform_apply(scale=True); bisel(bc, 0.003, 3); pe.append(bc)
    # empunhadura: núcleo + couro em espiral
    g = cabo_espiral("cabo", 0.0145, -0.203, -0.026, 9, relevo=0.14); pe.append(g)
    # anel de latão nas pontas do cabo
    for z in (-0.026, -0.203):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.0145, minor_radius=0.0035, location=(0, 0, z)); r = bpy.context.active_object; r.name = "anel"; pe.append(r)
    # pomo "rolha" facetado
    pm = cil("pomo", 0.022, -0.255, -0.21, 8, r1=0.016); bisel(pm, 0.004, 3); pe.append(pm)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.008, location=(0, 0, -0.258)); bt = bpy.context.active_object; bt.name = "botao"; pe.append(bt)
    aco = mat_aco("aco_lamina", base=(0.5, 0.51, 0.53), ferrugem=0.45)
    ferro = mat_aco("ferro_guarda", base=(0.12, 0.12, 0.13), escuro=(0.03, 0.025, 0.02), ferrugem=0.6, rugo=(0.35, 0.7))
    couro = mat_couro("couro", (0.045, 0.02, 0.009))
    lat = mat_latao("latao", patina=0.5)
    for o in pe:
        n = o.name
        dar(o, aco if n == "lamina" else ferro if n in ("cruzeta", "bloco", "pomo", "botao") else couro if n.startswith("tira") or n == "cabo" else lat)
    return pe

def espada_sabre():
    pe = []
    bl = lamina("lamina", 0.80, 0.017, 0.015, 0.009, fuller_ate=0.7, ponta=0.09, curva=0.06, sabre=True); pe.append(bl)
    # guarda em D de latão: concha + arco até o pomo
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.038, depth=0.006, location=(0.0, 0, -0.006)); co = bpy.context.active_object; co.name = "concha"
    co.scale = (1.0, 0.62, 1.0); bpy.ops.object.transform_apply(scale=True)
    for v in co.data.vertices:
        r = math.hypot(v.co.x, v.co.y); v.co.z -= 0.012 * (r / 0.038) ** 2  # côncava
    bisel(co, 0.0015, 2); subdiv(co, 1); pe.append(co)
    arco = [(0.032, 0, -0.01)]
    for i in range(1, 13):
        t = i / 12; a = t * math.pi
        arco.append((0.032 + 0.028 * math.sin(a) * (1 - 0.3 * t), 0, -0.01 - 0.19 * t))
    arco.append((0.006, 0, -0.205))
    ar = curva_tubo("arco", arco, 0.0042); pe.append(ar)
    # quillon curto para o lado de trás, terminando em bolinha
    qu = curva_tubo("quillon", [(-0.03, 0, -0.008), (-0.045, 0, -0.0), (-0.052, 0, 0.012)], 0.0035); pe.append(qu)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.006, location=(-0.052, 0, 0.014)); bq = bpy.context.active_object; bq.name = "bola"; pe.append(bq)
    # cabo de madeira/couro preto com fio de latão torcido
    g = cabo_espiral("cabo", 0.0122, -0.19, -0.02, 11, relevo=0.2, barriga=0.12); pe.append(g)
    hx = helice("fio", 0.0122 * 0.86, -0.19, -0.02, 11, 0.0012, fase=0.0, sentido=-1, n=32)
    for v in hx.data.vertices:  # acompanha a barriga do cabo
        u = (v.co.z + 0.19) / 0.17; k = 1 + 0.12 * math.sin(max(0, min(1, u)) * math.pi)
        v.co.x *= k; v.co.y *= k
    pe.append(hx)
    # costas do cabo (backstrap) e pomo boné
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.016, location=(0.0, 0, -0.205)); pm = bpy.context.active_object; pm.name = "pomo"
    pm.scale = (1.0, 0.75, 0.6); bpy.ops.object.transform_apply(scale=True); pe.append(pm)
    aco = mat_aco("aco_lamina", base=(0.66, 0.67, 0.69), ferrugem=0.05, rugo=(0.15, 0.45))
    lat = mat_latao("latao", cor=(0.66, 0.47, 0.17), patina=0.45)
    cabo = mat_couro("couro_preto", (0.07, 0.055, 0.045), escala=300)
    for o in pe:
        n = o.name
        dar(o, aco if n == "lamina" else cabo if n == "cabo" else lat)
    return pe

def runas_png(caminho, res=1024):
    """Desenha sigilos para gravar no sulco da lâmina ritual."""
    from random import Random
    import struct, zlib
    W, H = 128, 1024
    px = [[0.0] * W for _ in range(H)]
    rnd = Random(7)
    def linha(x0, y0, x1, y1, e=3):
        n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
        for i in range(n + 1):
            x = x0 + (x1 - x0) * i / n; y = y0 + (y1 - y0) * i / n
            for dx in range(-e, e + 1):
                for dy in range(-e, e + 1):
                    xi, yi = int(x + dx), int(y + dy)
                    if 0 <= xi < W and 0 <= yi < H and dx * dx + dy * dy <= e * e: px[yi][xi] = 1.0
    y = 60
    while y < H - 120:
        h = rnd.randint(50, 80); cx = W // 2
        linha(cx, y, cx, y + h)
        for _ in range(rnd.randint(2, 3)):
            a = rnd.uniform(0, h); b = rnd.choice([-1, 1])
            linha(cx, y + a, cx + b * rnd.randint(18, 34), y + a + rnd.randint(-22, 22))
        if rnd.random() < 0.5:
            r = rnd.randint(10, 16); yc = y + h / 2
            for i in range(40):
                t = i / 40 * 2 * math.pi
                linha(cx + r * math.cos(t), yc + r * math.sin(t), cx + r * math.cos(t + 0.16), yc + r * math.sin(t + 0.16), 2)
        y += h + rnd.randint(25, 40)
    raw = b"".join(b"\x00" + bytes(int(v * 255) for v in row) for row in px)
    def chunk(t, d): return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    open(caminho, "wb").write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", W, H, 8, 0, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b""))

def espada_ritual():
    pe = []
    bl = lamina("lamina", 0.82, 0.024, 0.02, 0.008, fuller_ate=0.7, ponta=0.11, ondas=6, amp_onda=0.16); pe.append(bl)
    # UV extra para as runas: x -> u, z -> v (projeção plana sobre o sulco)
    uv = bl.data.uv_layers.new(name="RUNAS")
    for lp in bl.data.loops:
        v = bl.data.vertices[lp.vertex_index].co
        uv.data[lp.index].uv = (0.5 + v.x / 0.012 * 0.5, v.z / 0.82)
    # guarda em crescente (lua) de ferro escuro
    secs = []
    for i in range(25):
        u = i / 24; ang = (u - 0.5) * math.pi * 0.9
        R = 0.075; x = R * math.sin(ang); z = -R * math.cos(ang) + R - 0.004
        a = 0.006 + 0.007 * math.cos(ang) ** 4
        secs.append((x, z, a))
    pts = []
    for x, z, a in secs: pts.append((x, z))
    cz = loft("guarda", [(z, [(x, -a * 0.7, z - a), (x, a * 0.7, z - a), (x, a * 0.7, z + a), (x, -a * 0.7, z + a)]) for x, z, a in secs], True, True)
    bisel(cz, 0.002, 2); subdiv(cz, 1); suave(cz, 60); pe.append(cz)
    # olho central (gema de sangue)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.0085, location=(0, 0.0, -0.004)); gm = bpy.context.active_object; gm.name = "gema"; gm.scale = (1, 1.35, 1); pe.append(gm)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.011, minor_radius=0.0028, location=(0, 0, -0.004), rotation=(math.pi / 2, 0, 0)); ga = bpy.context.active_object; ga.name = "aro"; pe.append(ga)
    # cabo de madeira escura com cordão vermelho cruzado
    g = cil("cabo", 0.0118, -0.2, -0.02, 20, r1=0.0113); subdiv(g, 1); pe.append(g)
    for k in range(2):
        hx = helice("cordao%d" % k, 0.0128, -0.19, -0.03, 5, 0.0024, fase=k * math.pi); pe.append(hx)
        hy = helice("cordaoX%d" % k, 0.0128, -0.03, -0.19, 5, 0.0024, fase=k * math.pi + 0.5); pe.append(hy)
    # pomo em anel
    bpy.ops.mesh.primitive_torus_add(major_radius=0.019, minor_radius=0.0048, location=(0, 0, -0.226), rotation=(math.pi / 2, 0, 0)); pm = bpy.context.active_object; pm.name = "pomo"; pe.append(pm)
    cil("colar", 0.0105, -0.21, -0.198, 12).name = "colar"; pe.append(bpy.data.objects["colar"])
    rp = os.path.join(OUT, "runas.png"); runas_png(rp)
    aco = mat_aco("aco_lamina", base=(0.2, 0.2, 0.22), escuro=(0.05, 0.04, 0.04), ferrugem=0.3, rugo=(0.5, 0.8), runas=rp, runa_cor=(0.55, 0.02, 0.015))
    ferro = mat_aco("ferro_guarda", base=(0.16, 0.15, 0.16), escuro=(0.05, 0.03, 0.03), ferrugem=0.35, rugo=(0.35, 0.65))
    gema = mat_base("gema"); gema[2].inputs["Base Color"].default_value = (0.35, 0.0, 0.01, 1); gema[2].inputs["Roughness"].default_value = 0.08; gema[0]["metal"] = 0.0
    gema[2].inputs["Emission Color"].default_value = (0.5, 0.0, 0.0, 1); gema[2].inputs["Emission Strength"].default_value = 0.6
    mad = mat_madeira("madeira", (0.03, 0.012, 0.007))
    cord = mat_cordao("cordao", (0.16, 0.006, 0.005))
    for o in pe:
        n = o.name
        dar(o, aco if n == "lamina" else gema[0] if n == "gema" else mad if n == "cabo" else cord if n.startswith("cordao") else ferro)
    return pe

# ---------- assar e exportar ----------
def assar(pe, nome, res):
    sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 8
    sc.render.bake.margin = 4
    for o in pe:
        if o.type != "MESH": continue
        aplicar(o)
    # junta peças do mesmo material para assar menos imagens
    grupos = {}
    for o in pe: grupos.setdefault(o.data.materials[0].name, []).append(o)
    finais = []
    for mn, obs in grupos.items():
        for o in bpy.context.selected_objects: o.select_set(False)
        for o in obs: o.select_set(True)
        bpy.context.view_layer.objects.active = obs[0]
        if len(obs) > 1: bpy.ops.object.join()
        ob = bpy.context.active_object; ob.name = mn
        finais.append(ob)
    out = []
    for ob in finais:
        mat = ob.data.materials[0]
        r = res if ob.name.startswith("aco_lamina") else res // 2
        if ob.name == "gema": r = 64
        # UV de bake
        for o in bpy.context.selected_objects: o.select_set(False)
        ob.select_set(True); bpy.context.view_layer.objects.active = ob
        bake_uv = ob.data.uv_layers.new(name="BAKE")
        ob.data.uv_layers.active = bake_uv; bake_uv.active_render = True
        bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.01)
        bpy.ops.object.mode_set(mode="OBJECT")
        nt = mat.node_tree
        imgs = {}
        for tipo in ("DIFFUSE", "ROUGHNESS", "NORMAL"):
            im = bpy.data.images.new("%s_%s_%s" % (nome, ob.name, tipo.lower()), r, r, alpha=False)
            if tipo != "DIFFUSE": im.colorspace_settings.name = "Non-Color"
            tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = im
            for n in nt.nodes: n.select = False
            tn.select = True; nt.nodes.active = tn
            kw = {"type": tipo}
            bsn = [n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"][0]
            met0 = bsn.inputs["Metallic"].default_value
            if tipo == "DIFFUSE":
                sc.render.bake.use_pass_direct = False; sc.render.bake.use_pass_indirect = False; sc.render.bake.use_pass_color = True
                bsn.inputs["Metallic"].default_value = 0.0
            bpy.ops.object.bake(**kw)
            bsn.inputs["Metallic"].default_value = met0
            nt.nodes.remove(tn)
            imgs[tipo] = im
        # material final só com as imagens
        metal = mat.get("metal", 0.0)
        nm = bpy.data.materials.new(ob.name + "_final"); nm.use_nodes = True
        t2 = nm.node_tree; bs = t2.nodes["Principled BSDF"]
        uvn = t2.nodes.new("ShaderNodeUVMap"); uvn.uv_map = "BAKE"
        a = t2.nodes.new("ShaderNodeTexImage"); a.image = imgs["DIFFUSE"]; t2.links.new(uvn.outputs[0], a.inputs[0]); t2.links.new(a.outputs[0], bs.inputs["Base Color"])
        rg = t2.nodes.new("ShaderNodeTexImage"); rg.image = imgs["ROUGHNESS"]; t2.links.new(uvn.outputs[0], rg.inputs[0])
        sep = t2.nodes.new("ShaderNodeSeparateColor"); t2.links.new(rg.outputs[0], sep.inputs[0])
        cmb = t2.nodes.new("ShaderNodeCombineColor")
        cmb.inputs[0].default_value = 0; t2.links.new(sep.outputs[0], cmb.inputs[1]); cmb.inputs[2].default_value = metal
        # glTF espera roughness no G e metal no B de uma imagem: usa a própria roughness como imagem (metal constante)
        t2.links.new(sep.outputs[0], bs.inputs["Roughness"]); bs.inputs["Metallic"].default_value = metal
        nn = t2.nodes.new("ShaderNodeTexImage"); nn.image = imgs["NORMAL"]; t2.links.new(uvn.outputs[0], nn.inputs[0])
        nmap = t2.nodes.new("ShaderNodeNormalMap"); nmap.uv_map = "BAKE"; t2.links.new(nn.outputs[0], nmap.inputs["Color"]); t2.links.new(nmap.outputs[0], bs.inputs["Normal"])
        if ob.name == "gema":
            bs.inputs["Emission Color"].default_value = (0.5, 0.0, 0.0, 1); bs.inputs["Emission Strength"].default_value = 0.6
        ob.data.materials[0] = nm
        # remove outros UVs para exportar só o BAKE
        for u in list(ob.data.uv_layers):
            if u.name != "BAKE": ob.data.uv_layers.remove(u)
        out.append(ob)
    return out

def exportar(obs, caminho):
    raiz = bpy.data.objects.new("espada", None); bpy.context.collection.objects.link(raiz)
    for o in obs: o.parent = raiz
    # lâmina em -Y no Blender = +Z no glTF
    # gume virado para o lado como a espada atual: gira 90° no eixo da lâmina antes
    raiz.matrix_world = Matrix.Translation((0, -0.1, 0)) @ Matrix.Rotation(math.radians(90), 4, "X") @ Matrix.Rotation(math.radians(90), 4, "Z")
    for o in bpy.context.selected_objects: o.select_set(False)
    raiz.select_set(True)
    for o in obs: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=caminho, export_format="GLB", use_selection=True, export_image_format="JPEG", export_image_quality=88, export_apply=True, export_yup=True)

def salvar_blend(caminho):
    bpy.ops.wm.save_as_mainfile(filepath=caminho)

GERAS = {"longa": espada_longa, "sabre": espada_sabre, "ritual": espada_ritual}
for nome, f in GERAS.items():
    if SO and nome != SO: continue
    limpar()
    pe = f()
    salvar_blend(os.path.join(OUT, nome + "_proc.blend"))
    obs = assar(pe, nome, RES)
    exportar(obs, os.path.join(OUT, "espada_%s.glb" % nome))
    salvar_blend(os.path.join(OUT, nome + ".blend"))
    print("OK", nome)

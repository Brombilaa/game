import sys, os
sys.path.insert(0,os.environ.get("CUT_DIR") or os.path.dirname(os.path.abspath(__file__)))
from lib import *; from pose import *
import lib, random
random.seed(11)
K=sys.argv[sys.argv.index("--")+1] if "--" in sys.argv else os.environ.get("CUT_SHOT","1")
SAMPLES=int(os.environ.get("CUT_SAMPLES","40"))
T=os.path.join(lib.CUT,"tex")+os.sep
def img(path,cs="sRGB"):
    i=bpy.data.images.load(path,check_existing=True); i.colorspace_settings.name=cs; return i
def tmat(name,col=(0.5,0.5,0.5),rough=0.6,metal=0.0,cimg=None,himg=None,sc=1.0,bump=0.3,emit=None,es=3,glass=False,rvar=0.15,tint=None):
    m=bpy.data.materials.new(name); m.use_nodes=True; nt=m.node_tree; n=nt.nodes; l=nt.links
    b=n["Principled BSDF"]; b.inputs["Base Color"].default_value=(*col,1); b.inputs["Roughness"].default_value=rough; b.inputs["Metallic"].default_value=metal
    if glass:
        b.inputs["Transmission Weight"].default_value=1; b.inputs["Roughness"].default_value=0.03; return m
    if emit: b.inputs["Emission Color"].default_value=(*emit,1); b.inputs["Emission Strength"].default_value=es
    tc=n.new("ShaderNodeTexCoord"); mp=n.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value=(sc,sc,sc)
    l.new(tc.outputs["Object"],mp.inputs["Vector"])
    if cimg:
        t=n.new("ShaderNodeTexImage"); t.image=img(T+cimg); t.projection="BOX"; t.projection_blend=0.2
        l.new(mp.outputs[0],t.inputs[0])
        if tint:
            mx=n.new("ShaderNodeMix"); mx.data_type="RGBA"; mx.blend_type="MULTIPLY"; mx.inputs["Factor"].default_value=1
            mx.inputs[7].default_value=(*tint,1); l.new(t.outputs[0],mx.inputs[6]); l.new(mx.outputs[2],b.inputs["Base Color"])
        else: l.new(t.outputs[0],b.inputs["Base Color"])
    if himg:
        t2=n.new("ShaderNodeTexImage"); t2.image=img(T+himg,"Non-Color"); t2.projection="BOX"; t2.projection_blend=0.2
        l.new(mp.outputs[0],t2.inputs[0])
        bm=n.new("ShaderNodeBump"); bm.inputs["Strength"].default_value=bump; l.new(t2.outputs[0],bm.inputs["Height"]); l.new(bm.outputs[0],b.inputs["Normal"])
    # variação de rugosidade (uso, gordura, poeira)
    nz=n.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value=4; l.new(mp.outputs[0],nz.inputs["Vector"])
    mr=n.new("ShaderNodeMapRange"); mr.inputs[3].default_value=max(0,rough-rvar); mr.inputs[4].default_value=min(1,rough+rvar)
    l.new(nz.outputs["Fac"],mr.inputs[0]); l.new(mr.outputs[0],b.inputs["Roughness"])
    return m
def bx(name,loc,size,m,w=0.015,seg=3,rot=(0,0,0)):
    bpy.ops.mesh.primitive_cube_add(location=loc,rotation=rot); o=bpy.context.object; o.name=name
    o.scale=(size[0]/2,size[1]/2,size[2]/2); bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    o.data.materials.append(m)
    if w>0:
        md=o.modifiers.new("b","BEVEL"); md.width=min(w,min(size)/2.2); md.segments=seg; md.limit_method="ANGLE"
    return o
# ---------------- materiais
tecido=tmat("tecido",(0.06,0.06,0.065),0.95,cimg=None,himg="tecido_h.png",sc=6,bump=0.25)
painel=tmat("painel",(0.035,0.035,0.04),0.85,himg="tecido_h.png",sc=3,bump=0.2)
estof=tmat("estofado",(0.045,0.042,0.042),0.8,himg="tecido_h.png",sc=8,bump=0.35)
placa=tmat("placa",(0.5,0.5,0.5),0.45,0.85,cimg="placa_c.png",himg="placa_h.png",sc=1.6,bump=0.6)
madeira=tmat("madeira",rough=0.55,cimg="madeira.png",sc=1.2,tint=(0.9,0.85,0.8))
metal=tmat("metal",(0.32,0.32,0.34),0.35,1.0)
metal_esc=tmat("metal_esc",(0.12,0.12,0.13),0.45,0.9)
vermelho=tmat("faixa",(0.22,0.015,0.02),0.6)
case=tmat("case",(0.05,0.05,0.055),0.5,himg="tecido_h.png",sc=2,bump=0.15)
fume=tmat("fume",(0.05,0.05,0.06),glass=True)
led=tmat("led",(1,0.9,0.75),0.4,emit=(1,0.78,0.5),es=3)
cortica=tmat("cortica",rough=0.9,cimg="cortica.png",sc=1)
tela=tmat("tela",(0,0,0),0.2,cimg="tela.png",emit=(0.5,0.6,0.9),es=0.0)
radiop=tmat("radiop",rough=0.4,cimg="radio.png")
kit=tmat("kit",(0.55,0.04,0.04),0.35)
branco=tmat("branco",(0.85,0.85,0.85),0.4)
caneca=tmat("caneca",(0.6,0.6,0.62),0.25,1.0)
# --------------- casca da van (interior fechado)
WID,HT,FL=2.1,1.95,0.5; X=WID/2
YR,YC,YF=-3.4,1.5,3.3        # traseira, divisória da cabine, frente
L=YF-YR; ym=(YR+YF)/2
bx("piso",(0,(YR+YC)/2,FL-0.03),(WID,YC-YR,0.06),placa,0.005)
bx("piso_cab",(0,(YC+YF)/2,FL-0.03),(WID,YF-YC,0.06),painel,0.005)
bx("teto",(0,ym,FL+HT+0.04),(WID,L,0.08),painel,0.01)
for y in [YR+0.25+i*0.62 for i in range(int((YC-YR)/0.62))]:
    bx("arco",(0,y,FL+HT-0.03),(WID-0.04,0.05,0.05),metal_esc,0.008)
for y in(-2.4,-0.6):
    bx("plafon",(0,y,FL+HT-0.02),(0.55,0.22,0.03),led,0.006)
for sx in(-1,1):
    bx("parede",(sx*X,(YR+YC)/2,FL+HT/2),(0.06,YC-YR,HT),painel,0.01)
    for y in [YR+0.5+i*1.0 for i in range(5)]:
        bx("costela",(sx*(X-0.04),y,FL+HT/2),(0.03,0.06,HT-0.1),metal_esc,0.006)
    bx("faixa",(sx*(X-0.035),(YR+YC)/2,FL+1.12),(0.01,YC-YR,0.07),vermelho,0.002)
# portas traseiras com janelinhas fumê
bx("fundo",(0,YR,FL+HT/2),(WID,0.06,HT),painel,0.01)
for sx in(-1,1):
    bx("porta",(sx*0.5,YR+0.035,FL+0.95),(0.96,0.02,1.8),metal_esc,0.01)
    bx("vidro_tr",(sx*0.5,YR+0.05,FL+1.4),(0.6,0.01,0.35),fume,0.002)
    bx("tela_tr",(sx*0.5,YR+0.055,FL+1.4),(0.62,0.008,0.37),tmat("grade",(0.02,0.02,0.02),0.6,himg="placa_h.png",sc=4,bump=0.3),0.002)
bx("macaneta",(0.05,YR+0.06,FL+0.9),(0.04,0.03,0.25),metal,0.005)
# ---------------- banco lateral (+X), 4 lugares, almofadas separadas
BXc=X-0.32; y0=-2.85
for i in range(4):
    y=y0+i*0.62
    bx("assento",(BXc,y+0.31,FL+0.45),(0.52,0.58,0.12),estof,0.035,4)
    bx("encosto",(X-0.09,y+0.31,FL+0.82),(0.1,0.58,0.55),estof,0.035,4)
    bx("cinto",(X-0.03-0.0,y+0.12,FL+0.85),(0.005,0.04,0.6),case,0.0)
bx("banco_base",(BXc,y0+1.24,FL+0.2),(0.5,2.48,0.4),painel,0.01)
for i in range(3): bx("gaveta",(BXc-0.255,y0+0.42+i*0.82,FL+0.2),(0.01,0.7,0.3),metal_esc,0.004); bx("puxador",(BXc-0.27,y0+0.42+i*0.82,FL+0.3),(0.015,0.18,0.02),metal,0.003)
# armários superiores dos dois lados + LED embaixo
for sx in(-1,1):
    ax=sx*(X-0.2)
    bx("armario",(ax,(YR+YC)/2-0.1,FL+HT-0.3),(0.4,YC-YR-0.4,0.4),madeira,0.01)
    for j in range(4):
        yy=YR+0.65+j*1.15
        bx("porta_arm",(ax-sx*0.205,yy,FL+HT-0.3),(0.01,1.08,0.36),madeira,0.006)
        bx("pux",(ax-sx*0.22,yy,FL+HT-0.43),(0.015,0.2,0.02),metal,0.003)
    bx("led_fita",(ax-sx*0.1,(YR+YC)/2-0.1,FL+HT-0.51),(0.03,YC-YR-0.5,0.01),led,0.0)
# ---------------- bancada (-X): rádios, notebook, caneca, kit, cortiça
bx("bancada",(-X+0.3,-0.9,FL+0.78),(0.6,2.6,0.05),madeira,0.008)
bx("bancada_base",(-X+0.3,-0.9,FL+0.38),(0.55,2.5,0.76),painel,0.01)
for i in range(4): bx("gav_b",(-X+0.585,-1.95+i*0.7,FL+0.55),(0.01,0.6,0.22),metal_esc,0.004)
for k,(yy,zz,w,hh) in enumerate([(-0.2,0.94,0.42,0.2),(-0.2,1.15,0.42,0.18),(0.25,0.94,0.3,0.16)]):
    r=bx("radio",(-X+0.22,yy,FL+zz),(0.3,w,hh),case,0.01)
    bx("radio_face",(-X+0.385,yy,FL+zz),(0.01,w*0.92,hh*0.8),radiop,0.0,rot=(0,0,0))
bx("note_base",(-X+0.35,-1.0,FL+0.815),(0.26,0.36,0.02),metal_esc,0.004)
bx("note_tela",(-X+0.24,-1.0,FL+0.95),(0.015,0.36,0.24),metal_esc,0.004,rot=(0,math.radians(-15),0))
bx("note_lcd",(-X+0.25,-1.0,FL+0.95),(0.005,0.33,0.21),tela,0.0,rot=(0,math.radians(-15),0))
tela.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value=2.0
tn=tela.node_tree; tn.links.new(tn.nodes["Image Texture"].outputs[0],tn.nodes["Principled BSDF"].inputs["Emission Color"])
cyl("caneca",(-X+0.45,-0.55,FL+0.86),0.04,0.1,caneca)
bx("kit",(-X+0.12,0.35,FL+1.35),(0.12,0.32,0.24),kit,0.02)
bx("kit_cruz1",(-X+0.185,0.35,FL+1.35),(0.005,0.14,0.04),branco,0.0); bx("kit_cruz2",(-X+0.185,0.35,FL+1.35),(0.005,0.04,0.14),branco,0.0)
bx("cortica",(-X+0.04,-1.2,FL+1.3),(0.02,0.9,0.55),cortica,0.004)
bx("moldura",(-X+0.035,-1.2,FL+1.3),(0.015,0.94,0.59),madeira,0.004)
# cases no chão e em cima dos armários
def hardcase(loc,s):
    bx("case",loc,s,case,0.03,4)
    bx("trava",(loc[0],loc[1]-s[1]/2-0.005,loc[2]+s[2]*0.2),(0.06,0.01,0.03),metal,0.003)
hardcase((-X+0.32,-2.7,FL+0.2),(0.5,0.6,0.38))
hardcase((-X+0.3,-2.7,FL+0.55),(0.42,0.5,0.28))
hardcase((X-0.35,1.05,FL+0.2),(0.45,0.5,0.4))
# ---------------- cabine: divisória parcial, bancos, painel, volante
bx("divisoria",(0.55,YC,FL+0.85),(1.0,0.05,1.7),painel,0.01)
def banco_cab(x):
    bx("ass_cab",(x,YC+0.75,FL+0.42),(0.52,0.52,0.14),estof,0.05,4)
    bx("enc_cab",(x,YC+0.45,FL+0.85),(0.52,0.12,0.75),estof,0.06,4)
    bx("cab_cab",(x,YC+0.43,FL+1.38),(0.3,0.1,0.22),estof,0.04,4)
banco_cab(-0.5); banco_cab(0.5)
bx("painel_cab",(0,YF-0.3,FL+0.55),(WID,0.6,0.5),painel,0.05)
bx("painel_topo",(0,YF-0.42,FL+0.84),(WID-0.1,0.45,0.08),case,0.03)
bx("mostrador",(-0.5,YF-0.66,FL+0.9),(0.45,0.04,0.16),tmat("ms",(0,0,0),0.3,emit=(0.35,0.7,1),es=2),0.008)
WC=Vector((-0.5,YF-0.95,FL+0.92)); WT=math.radians(62)
cyl("coluna",WC+Vector((0,0.18,-0.1)),0.035,0.35,case,rot=(math.radians(-28),0,0))
bpy.ops.mesh.primitive_torus_add(location=WC,major_radius=0.19,minor_radius=0.022,rotation=(WT,0,0)); bpy.context.object.data.materials.append(case)
cyl("cubo_volante",WC,0.06,0.05,case,rot=(WT,0,0))
bx("parabrisa",(0,YF-0.02,FL+1.35),(WID-0.1,0.02,0.8),tmat("pb",(0.2,0.2,0.22),glass=True),0.002)
bx("retrovisor",(0,YF-0.2,FL+HT-0.22),(0.3,0.04,0.08),case,0.012)
for i in range(10):
    a=i/10*2*math.pi
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.011,location=(0.028*math.cos(a),YF-0.2,FL+HT-0.34+0.028*math.sin(a)))
    bpy.context.object.data.materials.append(tmat("mc",random.choice([(0.7,0.1,0.1),(0.9,0.7,0.1),(0.1,0.3,0.7)]),0.3))
for sx in(-1,1):
    bx("parede_cab",(sx*X,(YC+YF)/2,FL+0.55),(0.06,YF-YC,1.1),painel,0.01)
    bx("vidro_cab",(sx*(X+0.01),(YC+YF)/2+0.1,FL+1.35),(0.02,YF-YC-0.4,0.6),fume,0.002)
# ---------------- mundo lá fora (estrada ao entardecer, visto pelo para-brisa)
world((1.0,0.45,0.18),1.2,fog=(0.006,(1,0.5,0.25)))
wn=bpy.context.scene.world.node_tree.nodes; wl=bpy.context.scene.world.node_tree.links
tc=wn.new("ShaderNodeTexCoord"); sp=wn.new("ShaderNodeSeparateXYZ"); rp=wn.new("ShaderNodeValToRGB")
wl.new(tc.outputs["Generated"],sp.inputs[0]); wl.new(sp.outputs["Z"],rp.inputs[0])
e=rp.color_ramp.elements; e[0].position=0.43; e[0].color=(1,0.45,0.18,1); e[1].position=0.75; e[1].color=(0.1,0.13,0.3,1)
wl.new(rp.outputs[0],wn["Background"].inputs[0])
box("chao",(0,0,-0.05),(400,400,0.1),mat("grama",(0.05,0.08,0.035),1))
box("estrada",(0,0,0),(7,400,0.04),mat("asf",(0.05,0.05,0.055),0.4))
lamp=mat("lamp",(1,0.8,0.5),0.5,(1,0.7,0.35),40)
for i in range(1,30):
    y=i*9
    cyl("poste",(-4.5,y,3.0),0.07,6,mat("pole",(0.08,0.08,0.08)))
    bpy.ops.mesh.primitive_uv_sphere_add(location=(-4.5,y,6.1),radius=0.24); bpy.context.object.data.materials.append(lamp)
# ---------------- personagens
def sit(m,lean=0.15): return lambda a: sentar(a,lean=lean,maos=m)
hipz=FL+0.6
char("nikolai",None,(BXc,0,FL),-90,height=1.78,posefn=lambda a: sentar(a,lean=0.05,maos="cruzado",abre=0.0),hips=(BXc+0.06,y0+3*0.62+0.31,hipz))
char("miguel","breathing_idle.fbx",(BXc,0,FL),-90,height=1.76,posefn=sit("coxas",0.22),hips=(BXc+0.06,y0+2*0.62+0.31,hipz))
char("fernando","breathing_idle.fbx",(BXc,0,FL),-90,height=1.92,posefn=sit("coxas",0.12),hips=(BXc+0.06,y0+0*0.62+0.31,hipz+0.02))
# Caio: senta, depois IK das mãos no aro do volante (posição 10h10)
nrm=Vector((0,-math.cos(WT),math.sin(WT)))   # normal do volante apontando ao motorista? (aprox.)
up_w=Vector((0,math.sin(WT),math.cos(WT)))
def caio_post(a):
    for s,sx in(("Left",-1),("Right",1)):
        ang=math.radians(35)
        p=WC+Vector((sx*0.19*math.cos(ang),0,0))+up_w*(0.19*math.sin(ang))
        p=p+Vector((0,-0.035,0))   # punho um pouco atrás do aro
        pole=Vector((sx*0.7,-0.3,-1))
        ik(a,s,p,pole,handdir=(Vector((-sx*0.25,0.6,0.35))))
        segurar(a,s,Vector((0,-0.3,-1)))
    if K=="4":   # Caio vira o rosto para o grupo
        twist(a,"Spine2",-12); twist(a,"Neck",-30); twist(a,"Head",-35)
char("caio","breathing_idle.fbx",(-0.5,0,FL),180,height=1.78,posefn=lambda a: sentar(a,lean=0.04,maos="coxas"),hips=(-0.5,YC+0.62,FL+0.6),postfn=caio_post)
for o in list(bpy.data.objects):
    if o.type=='MESH' and o.name.split('.')[0] in ('Cube','Icosphere'): bpy.data.objects.remove(o)
# ---------------- luz
light("POINT",(0,-2.4,FL+HT-0.15),22,(1,0.75,0.5)); light("POINT",(0,-0.6,FL+HT-0.15),22,(1,0.75,0.5))
light("AREA",(X-0.3,-0.9,FL+HT-0.55),60,(1,0.72,0.45),rot=(0,0,0),size=0.3)
light("AREA",(-X+0.3,-0.9,FL+HT-0.55),60,(1,0.72,0.45),size=0.3)
light("AREA",(0,YF+1.5,FL+1.4),900,(1,0.5,0.2),rot=(math.radians(90),0,0),size=2.0)   # pôr do sol pelo para-brisa
light("POINT",(-0.5,YF-0.7,FL+1.0),25,(0.4,0.75,1))
cam=None
if K=="1": cam=camera((0.0,YC-0.25,FL+1.45),(0.0,YR,FL+0.9),20)                         # visão geral para as portas
if K=="2": cam=camera((-X+0.45,y0+0.5,FL+1.25),(BXc,y0+1.6,FL+0.95),26)                    # banco lateral
if K=="3": cam=camera((0.45,YC+0.9,FL+1.25),(-0.5,YF-0.9,FL+1.0),30)                       # Caio no volante
if K=="4": cam=camera((0.15,YC+1.45,FL+1.35),(-0.5,YC+0.62,FL+1.3),30)                    # Caio vira para trás
cam.data.dof.use_dof=K in("2","3","4"); cam.data.dof.aperture_fstop=2.8
cam.data.dof.focus_distance={"1":3,"2":1.6,"3":1.0,"4":1.2}[K]
lib.EXPO=0.15
os.makedirs(os.path.join(lib.CUT,"out"),exist_ok=True)
render(os.path.join(lib.CUT,"out",f"van_k{K}.png"),1280,720,SAMPLES)

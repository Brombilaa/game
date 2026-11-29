# Renderiza um glb de espada: vista inteira e close do cabo. Uso: blender -b -P render.py -- arquivo.glb saida_prefixo
import bpy, sys, math
from mathutils import Vector
a = sys.argv[sys.argv.index("--") + 1:]
GLB, PRE = a[0], a[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=GLB)
sc = bpy.context.scene
sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 48; sc.cycles.use_denoising = True
sc.render.resolution_x = 1600; sc.render.resolution_y = 500
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
nt = w.node_tree; bg = nt.nodes["Background"]
tc = nt.nodes.new("ShaderNodeTexCoord"); sep = nt.nodes.new("ShaderNodeSeparateXYZ"); nt.links.new(tc.outputs["Generated"], sep.inputs[0])
rp = nt.nodes.new("ShaderNodeValToRGB"); nt.links.new(sep.outputs[2], rp.inputs[0])
rp.color_ramp.elements[0].position = 0.45; rp.color_ramp.elements[0].color = (0.02, 0.02, 0.025, 1)
rp.color_ramp.elements[1].position = 0.62; rp.color_ramp.elements[1].color = (0.9, 0.88, 0.85, 1)
nt.links.new(rp.outputs[0], bg.inputs[0]); bg.inputs[1].default_value = 0.6
sc.render.film_transparent = True
def luz(nome, loc, en, tam=1.0, cor=(1, 0.95, 0.9)):
    l = bpy.data.lights.new(nome, "AREA"); l.energy = en; l.size = tam; l.color = cor
    o = bpy.data.objects.new(nome, l); sc.collection.objects.link(o); o.location = loc
    d = Vector((0, -0.3, 0)) - Vector(loc); o.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
luz("key", (0.6, -0.3, 1.2), 120, 1.2)
luz("rim", (-0.8, -0.6, -0.4), 60, 1.0, (0.7, 0.8, 1.0))
luz("fill", (0.2, -0.4, -1.0), 25, 2.0)
# a lâmina vai para -Y no Blender (glTF +Z); deitada ao longo do eixo X da imagem
cam = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); sc.camera = co
cam.type = "ORTHO"
def render(centro_y, escala, out, rx, ry, ang=0.0):
    sc.render.resolution_x = rx; sc.render.resolution_y = ry
    cam.ortho_scale = escala
    co.location = (math.cos(ang) * 2, centro_y, math.sin(ang) * 2)
    alvo = Vector((0, centro_y, 0))
    co.rotation_euler = (alvo - co.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = out
    bpy.ops.render.render(write_still=True)
render(-0.40, 1.25, PRE + "_inteira.png", 1600, 420, math.radians(25))
render(-0.12, 0.36, PRE + "_cabo.png", 900, 600, math.radians(35))

import bpy, math, mathutils, sys, os
from mathutils import Vector, Euler
CUT=os.environ.get("CUT_DIR") or os.path.dirname(os.path.abspath(__file__))
REPO=os.path.normpath(os.path.join(CUT,"..",".."))
P=os.path.join(REPO,"assets","3d","personagens")+os.sep
ANIM=os.path.join(CUT,"anim")+os.sep
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
def mat(name,col,rough=0.7,emit=None,es=5,metal=0):
    m=bpy.data.materials.new(name); m.use_nodes=True
    b=m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value=(*col,1); b.inputs["Roughness"].default_value=rough; b.inputs["Metallic"].default_value=metal
    if emit:
        b.inputs["Emission Color"].default_value=(*emit,1); b.inputs["Emission Strength"].default_value=es
    return m
def box(name,loc,size,m,rot=(0,0,0)):
    bpy.ops.mesh.primitive_cube_add(location=loc); o=bpy.context.object; o.name=name
    o.scale=(size[0]/2,size[1]/2,size[2]/2); o.rotation_euler=rot; o.data.materials.append(m); return o
def cyl(name,loc,r,d,m,rot=(0,0,0)):
    bpy.ops.mesh.primitive_cylinder_add(location=loc,radius=r,depth=d,vertices=24); o=bpy.context.object; o.name=name
    o.rotation_euler=rot; o.data.materials.append(m); return o
def light(kind,loc,energy,col=(1,1,1),rot=None,size=1.0,spot=None):
    d=bpy.data.lights.new("l",kind); d.energy=energy; d.color=col
    if kind=="AREA": d.size=size
    if kind=="SPOT": d.spot_size=spot or 1.0; d.spot_blend=0.5
    o=bpy.data.objects.new("l",d); bpy.context.collection.objects.link(o); o.location=loc
    if rot: o.rotation_euler=rot
    return o
def look(o,target):
    d=Vector(target)-o.location; o.rotation_euler=d.to_track_quat('-Z','Y').to_euler()
def camera(loc,target,lens=35):
    c=bpy.data.cameras.new("c"); c.lens=lens
    o=bpy.data.objects.new("c",c); bpy.context.collection.objects.link(o); o.location=loc; look(o,target)
    bpy.context.scene.camera=o; return o
def world(col,strength=1.0,fog=None):
    w=bpy.data.worlds.new("w"); w.use_nodes=True; bpy.context.scene.world=w
    bg=w.node_tree.nodes["Background"]; bg.inputs[0].default_value=(*col,1); bg.inputs[1].default_value=strength
    if fog:
        n=w.node_tree.nodes; l=w.node_tree.links
        v=n.new("ShaderNodeVolumeScatter"); v.inputs["Density"].default_value=fog[0]; v.inputs["Color"].default_value=(*fog[1],1)
        l.new(v.outputs[0],n["World Output"].inputs["Volume"])
def char(name,anim,loc,yaw,height=1.75,seated=False,nearest=False,posefn=None,hips=None,postfn=None):
    before=set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=(ANIM+"nikolai_with_skin.fbx" if name=="nikolai" else P+name+".fbx"))
    new=set(bpy.data.objects)-before
    arm=[o for o in new if o.type=="ARMATURE"][0]
    for o in list(new):
        if o.type=="MESH" and o.name.split(".")[0] in ("Cube","Icosphere"): new.discard(o); bpy.data.objects.remove(o)
    meshes=[o for o in new if o.type=="MESH"]
    if anim:
        b2=set(bpy.data.objects); a2=set(bpy.data.actions)
        bpy.ops.import_scene.fbx(filepath=anim if os.path.isabs(anim) else ANIM+anim)
        act=list(set(bpy.data.actions)-a2)[0]
        for o in set(bpy.data.objects)-b2: bpy.data.objects.remove(o)
        arm.animation_data_create(); arm.animation_data.action=act
        bpy.context.scene.frame_set(1)
    bpy.context.view_layer.update()
    dg=bpy.context.evaluated_depsgraph_get()
    mn=Vector((1e9,)*3); mx=Vector((-1e9,)*3)
    for m in meshes:
        e=m.evaluated_get(dg)
        for c in e.bound_box:
            w=e.matrix_world@Vector(c)
            for i in range(3): mn[i]=min(mn[i],w[i]); mx[i]=max(mx[i],w[i])
    h=mx.z-mn.z
    if posefn:
        posefn(arm); seated=False
    if seated:
        if arm.animation_data: arm.animation_data.action=None
        pb=arm.pose.bones
        for s in ("Left","Right"):
            pb[f"mixamorig:{s}UpLeg"].rotation_mode="XYZ"; pb[f"mixamorig:{s}UpLeg"].rotation_euler=(math.radians(90),0,0)
            pb[f"mixamorig:{s}Leg"].rotation_mode="XYZ"; pb[f"mixamorig:{s}Leg"].rotation_euler=(math.radians(-90),0,0)
    bpy.context.view_layer.update()
    root=bpy.data.objects.new("root_"+name,None); bpy.context.collection.objects.link(root)
    for o in [arm]+meshes:
        if o.parent is None: o.parent=root
    s=height/h
    root.scale=(s,s,s)
    # centre feet/seat bottom at loc
    bpy.context.view_layer.update(); dg=bpy.context.evaluated_depsgraph_get(); mn2=1e9
    for m in meshes:
        e=m.evaluated_get(dg)
        for c in e.bound_box: mn2=min(mn2,(e.matrix_world@Vector(c)).z)
    root.location=(loc[0],loc[1],loc[2]-mn2); root.rotation_euler=(0,0,math.radians(yaw))
    if hips:
        bpy.context.view_layer.update()
        hp=arm.matrix_world@arm.pose.bones['mixamorig:Hips'].head
        root.location=root.location+(Vector(hips)-hp)
        bpy.context.view_layer.update()
    if postfn:
        bpy.context.view_layer.update(); postfn(arm)
    if nearest:
        for m in meshes:
            for sl in m.material_slots:
                if sl.material and sl.material.node_tree:
                    for n in sl.material.node_tree.nodes:
                        if n.type=="TEX_IMAGE": n.interpolation="Closest"
    return root,arm
EXPO=0.0
def render(path,w=1280,h=720,samples=40,denoise=True):
    sc=bpy.context.scene; sc.render.engine="CYCLES"; sc.cycles.samples=samples; sc.cycles.device="CPU"
    sc.cycles.use_denoising=denoise
    sc.render.resolution_x=w; sc.render.resolution_y=h; sc.render.resolution_percentage=100
    sc.render.filepath=path; sc.render.image_settings.file_format="PNG"
    sc.view_settings.view_transform="AgX"; sc.view_settings.exposure=EXPO
    bpy.ops.render.render(write_still=True)

def rot(arm,bone,x=0,y=0,z=0):
    pb=arm.pose.bones["mixamorig:"+bone]
    pb.rotation_mode="QUATERNION"
    q=Euler((math.radians(x),math.radians(y),math.radians(z)),"XYZ").to_quaternion()
    pb.rotation_quaternion=pb.rotation_quaternion@q
    bpy.context.view_layer.update()

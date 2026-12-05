import bpy, math
from mathutils import Vector, Matrix
def N(v): v=Vector(v); return v.normalized()
def reset_pose(arm):
    if arm.animation_data: arm.animation_data.action=None
    for pb in arm.pose.bones:
        pb.rotation_mode="QUATERNION"; pb.rotation_quaternion=(1,0,0,0); pb.location=(0,0,0); pb.scale=(1,1,1)
    bpy.context.view_layer.update()
def aim(arm,bone,dirw):
    pb=arm.pose.bones.get("mixamorig:"+bone)
    if pb is None: return
    bpy.context.view_layer.update()
    t=(arm.matrix_world.to_3x3().inverted()@N(dirw)).normalized()
    M=pb.matrix.copy(); d=M.to_3x3().col[1].normalized()
    q=d.rotation_difference(t)
    R=q.to_matrix().to_4x4(); h=M.translation.copy()
    M2=Matrix.Translation(h)@R@Matrix.Translation(-h)@M
    pb.matrix=M2
    bpy.context.view_layer.update()
def twist(arm,bone,deg):
    pb=arm.pose.bones.get("mixamorig:"+bone)
    q=pb.rotation_quaternion.copy()
    from mathutils import Quaternion
    pb.rotation_quaternion=q@Quaternion((0,1,0),math.radians(deg)); bpy.context.view_layer.update()
F=Vector((0,-1,0)); U=Vector((0,0,1)); L=Vector((1,0,0))   # personagem olha para -Y; esquerda dele = +X
def sentar(arm,lean=0.15,maos="coxas",abre=0.12):
    reset_pose(arm)
    aim(arm,"Spine",U+F*lean); aim(arm,"Spine1",U+F*lean*0.6); aim(arm,"Spine2",U+F*lean*0.3)
    aim(arm,"Neck",U+F*0.12); aim(arm,"Head",U+F*0.05)
    for s,sx in(("Left",1),("Right",-1)):
        side=L*sx
        aim(arm,s+"UpLeg",F+side*abre-U*0.05)
        aim(arm,s+"Leg",-U+F*0.18)
        aim(arm,s+"Foot",F*0.85-U*0.5)
        aim(arm,s+"ToeBase",F)
        aim(arm,s+"Shoulder",side*1.0+U*0.05)
        if maos=="coxas":
            aim(arm,s+"Arm",-U*0.9+F*0.32+side*0.18)
            aim(arm,s+"ForeArm",F*0.92-U*0.32-side*0.12)
            hd=F*0.8-U*0.55-side*0.05
        elif maos=="volante":
            aim(arm,s+"Arm",-U*0.45+F*0.85+side*0.15)
            aim(arm,s+"ForeArm",F*0.8+U*0.45-side*0.35)
            hd=F*0.6+U*0.5-side*0.4
        elif maos=="cruzado":
            aim(arm,s+"Arm",-U*0.85+F*0.3+side*0.25)
            aim(arm,s+"ForeArm",F*0.35-side*0.95+U*0.1)
            hd=-side+F*0.2
        aim(arm,s+"Hand",hd)
        for f in("Index","Middle","Ring","Pinky"):
            for k,a in((1,25),(2,50),(3,70)):
                r=math.radians(a); aim(arm,f"{s}Hand{f}{k}",(hd*math.cos(r)-U*math.sin(r)) if maos!="cruzado" else (hd*math.cos(r)+F*math.sin(r)))
        aim(arm,s+"HandThumb1",hd*0.7+F*0.3-side*0.4); aim(arm,s+"HandThumb2",hd*0.7-side*0.5); aim(arm,s+"HandThumb3",hd*0.7-side*0.5)
def wpos(arm,bone,tail=False):
    pb=arm.pose.bones["mixamorig:"+bone]; bpy.context.view_layer.update()
    return arm.matrix_world@(pb.tail if tail else pb.head)
def ik(arm,s,target,pole,handdir=None):
    """braço de 2 ossos: leva o punho (cabeça de Hand) até target (mundo)."""
    sh=wpos(arm,s+"Arm"); el=wpos(arm,s+"ForeArm"); wr=wpos(arm,s+"Hand")
    L1=(el-sh).length; L2=(wr-el).length
    t=Vector(target); dv=t-sh; d=min(dv.length,(L1+L2)*0.995); dn=dv.normalized()
    a=(L1*L1+d*d-L2*L2)/(2*d); h=math.sqrt(max(L1*L1-a*a,0))
    p=Vector(pole); p=(p-dn*p.dot(dn)).normalized()
    elbow=sh+dn*a+p*h
    aim(arm,s+"Arm",elbow-sh); aim(arm,s+"ForeArm",(sh+dn*d)-elbow)
    if handdir is not None: aim(arm,s+"Hand",handdir)
def segurar(arm,s,dirf,curl=(55,75,80)):
    """dedos fechados em volta de um aro: curva cada falange em torno do eixo lateral."""
    hd=(wpos(arm,s+"Hand",True)-wpos(arm,s+"Hand")).normalized()
    for f in("Index","Middle","Ring","Pinky"):
        cur=hd
        for k,a in zip((1,2,3),curl):
            r=math.radians(a); cur=(hd*math.cos(r)+Vector(dirf)*math.sin(r)).normalized() if k==1 else (cur*math.cos(math.radians(30))+Vector(dirf)*math.sin(math.radians(30))+(-hd)*0.0).normalized()
            aim(arm,f"{s}Hand{f}{k}",cur)
            hd2=cur
        # falanges seguintes curvam mais
        aim(arm,f"{s}Hand{f}2",(hd*math.cos(math.radians(curl[0]+curl[1]))+Vector(dirf)*math.sin(math.radians(curl[0]+curl[1]))))
        aim(arm,f"{s}Hand{f}3",(hd*math.cos(math.radians(min(170,curl[0]+curl[1]+curl[2])))+Vector(dirf)*math.sin(math.radians(min(170,curl[0]+curl[1]+curl[2])))))

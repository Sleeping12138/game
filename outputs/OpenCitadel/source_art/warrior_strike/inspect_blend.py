import bpy,numpy as np,sys,math,os
from mathutils import Vector
arm=next(o for o in bpy.data.objects if o.type=='ARMATURE')
body=next(o for o in bpy.data.objects if o.name=="Warrior")
sword=next(o for o in bpy.data.objects if o.name=="RustSword")
sk=arm.pose.bones
def pts(mesh):
    out=np.empty(len(mesh.vertices)*3,dtype=np.float32)
    mesh.vertices.foreach_get("co",out)
    return out.reshape((-1,3))
def xyz(dg,o):
    u=o.evaluated_get(dg)
    data=pts(u.data)
    mat=np.asarray(u.matrix_world)
    return data @ mat[:3,:3].T+mat[:3,3]
labels=[body.vertex_groups[max(v.groups,key=lambda a:a.weight).group].name for v in body.data.vertices]
for mesh in [body,sword]:
    sums=[sum(g.weight for g in v.groups) for v in mesh.data.vertices]
    print("MESH",mesh.name,len(mesh.data.loop_triangles),"triangles",len(sums),"weight range",min(sums),max(sums),"max influences",max(len(v.groups) for v in mesh.data.vertices))
mask=np.array([n not in ('Hand.R','Forearm.R','Weapon.R') for n in labels])
head=np.array([n in ('Head','Neck') for n in labels])
non_hand=np.nonzero(mask)[0]
for clip in ['Guard','Charge','ChargeLoop','Heavy','Spear']:
    arm.animation_data.action=bpy.data.actions[clip]
    dg=bpy.context.evaluated_depsgraph_get()
    minimum=(1.,None,None)
    weightgap=0.
    minground=2.
    handair=1.
    maxrot=(0,'',0)
    prev={}
    minface=(1.,-1)
    knees=(1.,-1)
    skin=np.asarray([tuple(arm.matrix_world.inverted() @ sword.matrix_world @ v.co) for v in sword.data.vertices])
    for f in range(61):
        bpy.context.scene.frame_set(f)
        bodies=xyz(dg,body); blades=xyz(dg,sword)
        j=sk['Weapon.R']
        mat=np.asarray(arm.matrix_world @ j.matrix @ j.bone.matrix_local.inverted())
        weightgap=max(weightgap,float(np.linalg.norm((skin @ mat[:3,:3].T+mat[:3,3])-blades,axis=1).max()))
        actual=np.asarray((arm.matrix_world @ j.matrix).translation)
        tip=np.asarray((arm.matrix_world @ j.matrix).to_3x3().col[1])
        diff=bodies-actual
        dist=np.linalg.norm(diff-np.clip(diff@tip,-.2494,1.20916)[:,None]*tip,axis=1)
        i=non_hand[np.argmin(dist[mask])]
        minimum=min(minimum,(round(float(dist[i]),4),f,labels[i]))
        minface=min(minface,(round(float(dist[head].min()),4),f))
        minground=min(minground,round(float(blades[:,2].min()),4))
        handair=min(handair,round(float(blades[:,2].max()),4))
        for k in sk:
            if k.name in prev:
                a=float(math.degrees(k.rotation_quaternion.rotation_difference(prev[k.name]).angle))
                if a>180:a=360-a
                maxrot=max(maxrot,(round(a,1),k.name,f))
            prev[k.name]=k.rotation_quaternion.copy()
    print("STATS",clip,"gap",weightgap,"ground",minground,"min_other",minimum,"min_face",minface,"maxrot",maxrot)

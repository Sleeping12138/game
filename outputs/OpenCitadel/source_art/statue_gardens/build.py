"""DuskKeep, site details v001. Dimensions in metres. Front is +Y.
In Blender background mode use --python build.py -- OUTDIR [lamp ...]
Shares the slate and moss palette and primitive helpers of the forest statues.
"""
import bpy,bmesh,sys,random
from math import sin,cos,tau,pi,radians
from mathutils import Vector
from pathlib import Path
args=sys.argv[sys.argv.index('--')+1:]
dst=Path(args[0]).resolve()
dst.mkdir(exist_ok=True,parents=True)
S='818E9D'; L='97A1AE'; D='515A6A'; K='292F3E'; B='151D29'
M='839D4B'; H='9BAF52'; G='66803D'; AM='EAA444'; JADE='FFAC43'
W='7BCFD9'; FOAM='C3FBF3'
def rgb(h):
    return [(int(h[i:i+2],16)/255.)**2.2 for i in (0,2,4)]
def mat(title,glow):
    m=bpy.data.materials.new(title)
    m.use_nodes=True
    nodes=m.node_tree.nodes
    ps=nodes.get('Principled BSDF')
    col=nodes.new('ShaderNodeVertexColor')
    col.layer_name='Pigment'
    col.location=(-500,200)
    m.node_tree.links.new(col.outputs['Color'],ps.inputs['Base Color'])
    ps.inputs['Roughness'].default_value=.9
    if glow:
        ps.inputs['Emission Color'].default_value=(*rgb(JADE),1.)
        ps.inputs['Emission Strength'].default_value=1.35
    return m
def surface(rings,c,cap=None,close=True):
    n=len(rings[0]); start=len(verts)
    for r in rings:
        assert len(r)==n
        verts.extend([(-x,y,z) for x,y,z in r])
    def face(f,color):
        faces.append(f); colors.append(color)
    if close:face(tuple(range(start,start+n))[::-1],c if isinstance(c,str) else c[0])
    for j in range(len(rings)-1):
        for i in range(n):
            a=start+n*j+i;b=start+n*j+(i+1)%n
            face((a,b,b+n,a+n),c if isinstance(c,str) else c[j])
    if close:face(tuple(range(len(verts)-n,len(verts))),cap or (c if isinstance(c,str) else c[-1]))
def ring(x,y,z,a,b,n=8,ang=0):
    return [(x+a*sin((i+ang)*tau/n),y+b*cos((i+ang)*tau/n),z) for i in range(n)]
def pot(x,y,rows,c=S,n=8,ang=0,cap=None):
    surface([ring(x+(r[3] if len(r)>3 else 0),y+(r[4] if len(r)>4 else 0),*r[:3],n,ang) for r in rows],c,cap)
def rock(x,y,z,a,b,h,c=S,n=7):
    pot(x,y,[(z-h,.54*a,.54*b),(z-.09*h,a,b),(z+h,.58*a,.58*b)],c,n,.5)
def slab(x,y,z,a,b,h,c=D,chip=.16):
    def rr(z,a,b):
        return [(x+u,y+v,z) for u,v in [(-a+chip,b),(a-chip,b),(a,b-chip),(a,-b+chip),(a-chip,-b),(-a+chip,-b),(-a,-b+chip),(-a,b-chip)]]
    e=min(h*.27,.068,a*.14,b*.14)
    surface([rr(z,a,b),rr(z+h-e,a,b),rr(z+h,a-e,b-e)],[c,S],c)
def plane(poly,y,d,c,bev=.0,side=None,slope=0):
    # front at y, thickness extending away. Sloping planes adapt relief to the carving.
    mx=sum(p[0] for p in poly)/len(poly); mz=sum(p[1] for p in poly)/len(poly)
    def rr(k,j):return [(mx+(x-mx)*k,y+j+(z-mz)*k*slope,mz+(z-mz)*k) for x,z in poly]
    rings=[rr(1,-d),rr(1,-min(d*.46,bev*.3))]
    if bev:rings.append(rr(1-bev,0))
    surface(rings,[side or c,c],c)
def path(pts,c=S,n=6,phase=0):
    # facets along a 3D stroke. Major axis in the design plane
    rows=[]
    for j,p in enumerate(pts):
        co=Vector(p[:3])
        v=Vector(pts[min(j+1,len(pts)-1)][:3])-Vector(pts[max(j-1,0)][:3])
        v.normalize()
        t=Vector((0,1,0)).cross(v)
        if t.length<.001:t=Vector((1,0,0))
        t.normalize()
        f=v.cross(t);a=p[3];b=p[4] if len(p)>4 else a
        rows.append([co+t*(a*sin(tau*(i+phase)/n))+f*(b*cos(tau*(i+phase)/n)) for i in range(n)])
    surface(rows,c)
def lamp():
    # Path light. A low stone lantern with a split roof, aged brass finial
    # and an amber light inside a four-sided cage.
    slab(0,0,0,.33,.30,.132,'4D555E',.09)
    pot(0,0,[(.085,.22,.22),(.26,.15,.15),(.32,.25,.25)],'687982',6,.5)
    slab(0,0,.304,.273,.26,.088,D,.055)
    pot(0,0,[(.38,.199,.2),(.691,.196,.185)],JADE,6,.5)
    for i in (-1,1):
        for j in (-1,1):
            path([(i*.15,j*.158,.37,.039),(i*.155,j*.152,.70,.03)],'473433',4,.5)
    pot(0,0,[(.66,.374,.37),(.716,.368,.37),(.847,.206,.204),(.861,.136,.134)],
        ['413E46','596370','637358'],6,.5)
    pot(0,0,[(.843,.078,.081),(.946,.092,.09),(1.034,.021,.02)],'B5864A',5)
    rock(-.156,.121,.802,.102,.12,.033,M,5)

def bowl():
    # A seed bowl left for the returning guard, with two young leaves.
    pot(0,0,[(0,.176,.176),(.064,.165,.165),(.245,.334,.334),(.266,.309,.309),(.193,.25,.25)],
        ['73513B','AE6846','E3B580','814F3A'],8,.5,'493534')
    pot(0,0,[(.128,.231,.231),(.158,.264,.264)],'E7AD64',8,.5)
    path([(0,0,.176,.027),(.024,.02,.39,.021),(-.014,.008,.558,.014)],'64953A',4)
    for i in [-1,1]:
        h=.435+i*.076
        path([(.002,0,h,.014),(.16*i,.019,h+.063,.07,.11),(.291*i,-.017,h+.184,.006)],'AADB4E',4)
    path([(0,.01,.52,.01),(-.078,0,.646,.061,.034),(-.066,0,.729,.003)],'D8E976',4)

def waystone():
    # A snapped boundary marker and an arrow with a feathered tail.
    plane([(-.239,0),(-.303,.613),(-.239,.959),(.045,.921),(.254,.685),(.228,0)],.163,.416,'687581',.11,'4C5663')
    plane([(-.261,.743),(.046,.624),(-.023,.527),(-.227,.601)],.174,.026,'869A54')
    for dx in [-.12,.043]:
        plane([(dx-.105,.308),(dx-.02,.308),(dx+.09,.423),(dx-.028,.552),(dx-.12,.552),(dx-.013,.423)],.179,.046,'E2C58A')
    rock(-.105,-.059,.921,.167,.147,.064,G,6)
    rock(.202,.115,.077,.221,.174,.077,M,5)
    plane([(-.214,.152),(-.069,.205),(.064,.064),(-.068,.171)],.172,.055,K)

def sword():
    # Old oath sword. Blade below the guard is deliberately short and buried.
    path([(0,0,0,.084,.027),(0,0,.626,.106,.04)],'A3B1B0',4)
    plane([(-.387,.58),(-.342,.712),(-.178,.718),(0,.776),(.319,.711),(.359,.594),
           (.15,.635),(0,.595),(-.187,.65)],.069,.127,'BA8545',.16,'77472C')
    path([(0,0,.64,.064),(0,0,1.079,.061)],'432F3B',6)
    for h in [.77,.97]:pot(0,0,[(h,.074,.074),(h+.035,.071,.071)],'E8B969',6)
    rock(0,0,1.133,.087,.091,.091,'D69954',6)
    rock(0,.055,.677,.105,.061,.097,'804539',5)
    # Faded oath cloth tied beneath the pommel, two frayed points.
    path([(.011,.005,.935,.048),(-.16,.039,.9,.061,.024),(-.385,.03,.753,.054,.022),(-.543,.021,.741,.016)],'CD4B31',4)
    path([(-.023,0,.913,.04),(-.224,.055,.85,.054,.02),(-.327,.098,.524,.036,.02),(-.435,.118,.396,.019)],'A92E2C',4)

def lotus():
    for i in range(9):
        a=tau*i/10
        b=tau*(i+1)/10
        plane_xy=[(0,0,.01),(.37*cos(a),.369*sin(a),.028),(.37*cos(b),.369*sin(b),.028)]
        surface([plane_xy,[(x,y,z+.022) for x,y,z in plane_xy]],'41886E' if i%2 else '56A479')
    for j in range(10):
        phi=tau*.2*j+(j//5)*.64
        d=Vector((cos(phi),sin(phi),0.))
        def pt(r,h,w,v):return (*tuple(d*r+Vector((0,0,h))),w,v)
        a=j<5
        path([pt(.015,.039,.02,.02),pt(.118 if a else .093,.129 if a else .176,.074,.082),pt(.25 if a else .149,.166 if a else .278,.004,.004)],'DA6E8C' if a else 'FFC7C3',4)
    rock(0,0,.184,.08,.08,.06,'FFBF47',5)

def save(name):
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    bm=bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
    # Cull fully buried faces using visibility samples from the surface outwards.
    # Keep exposed silhouettes, bevels, the carved marks and flower petals.
    from mathutils.bvhtree import BVHTree
    bm.normal_update()
    tree=BVHTree.FromBMesh(bm)
    for face in bm.faces: face.material_index=face.index
    axes=[Vector((i,j,k)).normalized() for i in (-1,0,1) for j in (-1,0,1) for k in (-1,0,1) if i or j or k]
    def buried(face):
        if colors[face.index]==JADE:return False
        c=face.calc_center_median()
        directions=[face.normal]+[a for a in axes if a.dot(face.normal)>.02]
        for sample in [c]+[v.co.lerp(c,.015) for v in face.verts]+[e.verts[0].co.lerp(e.verts[1].co,.5).lerp(c,.015) for e in face.edges]:
            origin=sample+face.normal*.0002
            if any(tree.ray_cast(origin,d)[0] is None for d in directions):return False
        return True
    inside=[f for f in bm.faces if buried(f)]
    bmesh.ops.delete(bm,geom=inside,context='FACES')
    colors[:]=[colors[f.material_index] for f in bm.faces]
    for f in bm.faces: f.material_index=0
    bm.to_mesh(mesh);bm.free()
    mesh.materials.append(mat('Patina',False))
    if JADE in colors:mesh.materials.append(mat('Candle',True))
    col=mesh.color_attributes.new(name='Pigment',type='FLOAT_COLOR',domain='CORNER')
    assert len(mesh.polygons)==len(colors)
    for p,hexcode in zip(mesh.polygons,colors):
        p.material_index=int(hexcode==JADE)
        tone=1 if p.material_index else (.92+.16*random.random())*(1+.21*p.normal.z)
        c=[min(1,v*tone) for v in rgb(hexcode)]
        for i in p.loop_indices:col.data[i].color=(*c,1.)
    ob=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(ob)
    ob.select_set(True);bpy.context.view_layer.objects.active=ob
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(dst/(name+'.blend')))
    bpy.ops.export_scene.gltf(filepath=str(dst/(name+'.glb')),use_selection=True,export_format='GLB',
        export_yup=True,export_animations=False,export_cameras=False,export_lights=False,
        export_materials='EXPORT',export_vertex_color='MATERIAL',export_apply=True)
for name in args[1:] or ['bowl','waystone','sword','lotus','lamp']:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    verts=[];faces=[];colors=[]
    random.seed(899)
    globals()[name]()
    save(name)

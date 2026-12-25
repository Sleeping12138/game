"""Blender 5.x: --background --factory-startup --python-exit-code 1 -P build.py -- DIR [owl ...]
The sketches below use screen-right, towards camera, up. Meshes face Blender +Y.
All outlines, rocks, leaf inlays and chips are authored here. No external assets.
"""
import bpy,bmesh,sys,random
from math import sin,cos,tau,pi,radians
from mathutils import Vector
from pathlib import Path
args=sys.argv[sys.argv.index('--')+1:]
dst=Path(args[0]).resolve()
dst.mkdir(exist_ok=True,parents=True)
S='818E9D'; L='97A1AE'; D='515A6A'; K='292F3E'; B='151D29'
M='839D4B'; H='9BAF52'; G='66803D'; AM='EAA444'; JADE='65FFBA'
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
        ps.inputs['Emission Strength'].default_value=1.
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
def emblem(x,y,z,w=.47,tilt=0):
    for s in [-1,1]:
        poly=[(x+w*u*s,z+w*v) for u,v in [(0,-.055),(.22,-.02),(.43,.13),(.52,.40),(.24,.38),(.075,.27),(0,.09)]]
        plane(poly,y+.045*w*tilt,.045,JADE,slope=tilt)
    plane([(x-w*.05,z-.44*w),(x+w*.05,z-.44*w),(x+w*.05,z+.04*w),(x-w*.05,z+.04*w)],y-.20*w*tilt-.003,.035,JADE,slope=tilt)
def lichen(x,y,z,r,t=.6):
    pot(x,y,[(z-.052,r,r*t),(z+.035,r*.78,r*t*.74,.025),(z+.065,r*.34,r*t*.43)],[G,M],6,.32,H)
def shelf(x,y,z,k=1):
    # A short exposed root joins the caps to the plinth, even in profile.
    path([(x+u*k,y-.05*k,z+h*k,r*k) for u,h,r in
          [(-.025,-.036,.09),(-.03,.113,.066),(.024,.215,.055),(-.066,.32,.043)]],
         '725A44',5)
    for a,b,h,r in [(-.05,.03,.115,.13),(.09,0,.22,.14),(-.1,-.02,.32,.17)]:
        rock(x+a*k,y+b*k,z+h*k,r*k,.177*k,.045*k,AM,6)
def owl():
    slab(0,0,0,.7,.59,.26)
    slab(0,0,.22,.415,.38,1.25,S,.09)
    plane([(-.42,.50),(-.19,.73),(.16,.78),(.418,.99),(.13,.82),(-.19,.775)],.388,.07,K)
    emblem(.018,.402,1.075,.48)
    for i in range(2):
        path([(-.25,.23,.78,.075),(-.42,.35,.39,.09),(-.58+i*.39,.48,.25,.075),(-.62+i*.55,.54,.225,.014)],'725A44',5)
    lichen(-.4,.24,.26,.26);shelf(.26,.403,.25,.85)
    # breast and deep overlapping primary feathers
    pot(0,0,[(1.41,.31,.27),(1.84,.52,.405),(2.28,.53,.42),(2.45,.33,.29)],[D,S,D])
    plane([(-.36,2.32),(0,2.44),(.37,2.32),(0,2.02)],.43,.26,L,.21,D)
    for i in range(4):
        z=1.625+i*.173
        end=1.025+i*.241
        plane([(.23,z-.05),(end-.17,z-.04),(end,z+.125),(end+.01,z+.188),(.29,z+.192)],.04+i*.015,.26,[D,S,S,L][i],.086,D)
    path([(.38,-.025,2.34,.04),(.74,-.035,2.365,.083,.14),(1.33,-.035,2.36,.047,.11),(1.59,-.04,2.345,.012)],M,5)
    for i in range(3):
        x=-.49-i*.039;z=1.04+i*.3
        plane([(-.29,z+.37),(x-.21,z),(-.735,z+.51),(-.58,z+.69),(-.34,z+.67)],.223+i*.038,.47,[D,S,S][i],.18,D)
    lichen(-.53,.12,2.305,.20)
    for s in (-1,1):
        for i in range(2):
            x=.182*s+.118*(i-.5)
            path([(x,.17,1.52,.079),(x,.367,1.524,.083),(x,.413,1.41,.045)],L,5)
    pot(0,0,[(2.21,.3,.26),(2.46,.596,.474),(2.79,.556,.453),(2.98,.32,.28)],S,10)
    for s in (-1,1):
        x=s*.245
        def disk(y,z,r):return [(x+r*sin(i*tau/10),y,z+r*cos(i*tau/10)) for i in range(10)]
        surface([disk(.216,2.616,.295),disk(.481,2.616,.294),disk(.56,2.616,.241),disk(.56,2.616,.18),disk(.505,2.616,.145)],[D,S,L,K],B)
        plane([(s*x,z) for x,z in [(.003,2.67),(.532,2.907),(.655,3.112),(.12,2.966),(0,2.9)]],.535,.64,L,.13,D)
    path([(0,.52,2.743,.052),(0,.588,2.58,.115,.123),(0,.643,2.29,.015)],L,5)
    lichen(-.08,.105,2.958,.26,1.1)
def keeper():
    slab(0,0,0,1.04,.80,.235,S,.24)
    pot(0,-.15,[(.2,1,.75),(.52,.948,.712),(.98,.74,.60),(1.5,.574,.51),(1.86,.46,.365)],[D,S,D,S],9)
    for s in [-1,1]:
        plane([(s*x,z) for x,z in [(.22,1.62),(.55,1.55),(.96,.22),(.68,.22),(.53,.41)]],.21,.41,D,.08,K)
        rock(.44*s,.38,.535,.412,.407,.353,S)
        path([(.48*s,.008,1.202,.237),(.693*s,.443,1.04,.25),(.57*s,.765,.981,.174)],S,7)
        rock(.485*s,.85,.993,.179,.155,.136,L,7)
        path([(.55*s,.872,1.036,.073),(.467*s,.954,1.08,.071),(.37*s,.97,1.072,.034)],L,5)
    pot(0,.779,[(.784,.201,.201),(.948,.429,.429),(1.108,.49,.49),(1.119,.388,.388),(1.035,.35,.35)],[D,S,L,D],10,0,K)
    emblem(0,.972,1.297,.508,-.18)
    pot(0,.053,[(1.26,.324,.32),(1.39,.55,.54),(1.875,.636,.61),(2.013,.52,.43)],[D,K,D],10)
    plane([(-.294,1.536),(-.314,1.75),(-.18,1.91),(.166,1.91),(.31,1.755),(.293,1.52),(.09,1.362),(-.09,1.362)],.688,.33,L,.115,D)
    for s in [-1,1]:
        x=s*.119
        plane([(x-.029,1.54),(x-.029,1.71),(x,1.744),(x+.029,1.71),(x+.029,1.54),(x,1.52)],.696,.025,B)
        plane([(s*x,z) for x,z in [(.25,1.872),(.458,1.925),(.716,1.235),(.491,1.27),(.29,1.434)]],.54,.44,D,.145,K)
    cap=ring(0,-.042,1.855,1.29,1.12,13,.4)
    cap=[(x,y,z+.055*sin(i*3.1)+.095*y+.065*x) for i,(x,y,z) in enumerate(cap)]
    surface([[(.76*x,.76*y,z-.067) for x,y,z in cap],cap,
        [(.943*x,.947*y,z+.111) for x,y,z in cap],ring(.051,-.106,2.242,.77,.68,13,.25),
        ring(-.071,-.112,2.417,.4,.37,13,.22),ring(-.123,-.11,2.536,.204,.196,13,.21)],[K,S,S,D,S],M)
    lichen(-.132,-.092,2.50,.296,.94)
    path([(-1.09,.17,2.002,.016),(-.573,.296,2.26,.097,.139),(-.154,.214,2.356,.054,.14),(.35,.328,2.241,.032,.084)],M,6)
    lichen(.467,-.201,2.274,.223,.84)
    lichen(-.791,.527,.227,.231,.8);lichen(.709,.58,.232,.243,.6)
    shelf(-.748,.613,.22,1.1)
def stag():
    slab(0,0,0,1.298,.981,.32,D,.263)
    # swept cape, a broad fan of pleats at the foot
    pot(0,-.215,[(.29,1.34,.876),(.77,1.195,.81),(2.22,.831,.65),(2.627,.47,.419)],[D,D,S],10,.5)
    for s in [-1,1]:
        path([(.549*s,-.374,2.41,.242,.285),(.895*s,-.346,1.42,.181,.373),(1.167*s,-.26,.296,.17,.384)],S,5)
        path([(.227*s,-.545,2.46,.16),(.45*s,-.846,.899,.223),(.637*s,-.844,.294,.199)],D,5)
        rock(.642*s,.397,.815,.445,.519,.545,D,8)
        pot(.631*s,.497,[(.36,.243,.322),(.871,.39,.464),(1.243,.357,.382),(1.437,.19,.192)],[S,S,L],7)
        path([(.66*s,-.05,2.335,.265),(.914*s,.204,1.76,.239),(.684*s,.451,1.662,.2)],K,7)
        path([(.851*s,.334,1.72,.239),(.669*s,.555,1.775,.247),(.28*s,.784,1.97,.152)],S,7)
        path([(.359*s,.72,1.967,.19),(.522*s,.611,1.874,.195)],L,7)
        pot(.735*s,-.067,[(1.977,.491,.56), (2.081,.529,.554), (2.498,.338,.437,-s*.135),(2.61,.16,.264,-s*.209)],[K,S,L],7)
    for s in [-1,1]:
        plane([(x*s,z) for x,z in [(.12,2.415),(.247,2.827),(.58,2.689),(.398,2.212),(0,1.85)]],.51,.557,D,.16,K)
    # planted broad sword
    plane([(0,.278),(-.234,.59),(-.269,1.586),(.269,1.586),(.234,.59)],1.056,.228,S,.094,D)
    plane([(0,.33),(-.043,.592),(-.004,1.607),(.046,.59)],1.073,.056,L)
    emblem(0,1.09,1.298,.374)
    slab(0,.94,1.54,.415,.191,.156,L,.069)
    pot(0,.937,[(1.669,.115,.097),(2.055,.123,.123)],D,7)
    for i in range(2):
        s=1-2*i
        path([(.326*s,.777,1.937+.079*i,.15),(.108*s,1.018,1.986+.126*i,.132),(-.139*s,1.025,1.946+.132*i,.097)],L,7)
    pot(0,.018,[(2.281,.314,.29),(2.53,.475,.436),(2.975,.422,.45),(3.165,.257,.275)],D,8)
    pot(0,.40,[(2.274,.123,.128,0,.294),(2.648,.228,.173,0,.172),(2.94,.416,.283),(3.081,.247,.254)],[S,S,L],6)
    for s in [-1,1]:
        plane([(s*.094,2.773),(.394*s,2.925),(.312*s,2.712),(.135*s,2.606)],.696,.29,K,.1,K,-.37)
        path([(.09*s,.618,2.742,.09),(.365*s,.41,3.082,.12),(.524*s,.264,3.352,.081),(.476*s,.204,3.575,.007)],L,5)
        # branched antlers in raked planes
        path([(.212*s,.118,2.936,.158),(.624*s,.06,3.22,.124),(.998*s,-.025,3.364,.131),(1.30*s,-.174,3.641,.136),(1.284*s,-.287,3.968,.085),(1.115*s,-.321,4.158,.016)],S,6)
        path([(.842*s,.007,3.282,.11),(.728*s,.083,3.638,.081),(.579*s,.09,3.783,.016)],L,5)
        path([(1.109*s,-.11,3.451,.099),(1.036*s,-.144,3.902,.088),(.791*s,-.054,4.214,.071),(.557*s,.055,4.315,.011)],S,5)
    lichen(-.741,-.021,2.479,.269,.8)
    lichen(.631,.547,1.416,.187,.993)
    lichen(.037,.061,3.142,.219,.812)
    lichen(-.984,.554,.322,.26)
    shelf(-.986,.47,.312)
def toad():
    slab(0,-.19,0,1.269,.903,.287,D,.31)
    pot(0,-.217,[(.245,1.128,.813),(.876,1.133,.936),(1.39,1.011,.838),(1.833,.727,.627),(1.957,.424,.38)],[D,S,S,M],10,0,M)
    for x,y,z,r in [(-.344,-.384,1.929,.289),(.272,-.302,1.926,.32),(.03,-.682,1.781,.297),(-.73,-.381,1.647,.224),(.675,-.348,1.669,.21)]:
        rock(x,y,z,r,r,.68*r,S,6)
    for s in [-1,1]:
        rock(.911*s,-.434,.746,.512,.666,.505,S,8)
        lichen(s*.9,-.48,1.216,.246,.85)
        path([(.73*s,.065,1.009,.351),(.945*s,.257,.755,.36),(.875*s,.412,.458,.262)],S,7)
        for i in [-1,0,1]:
            x=s*.873+i*.146
            path([(x,.402,.484,.114),(x,.568,.403,.11),(x+i*.068,.812-.055*abs(i),.307,.042)],L,5)
        rock(.579*s,.467,1.549,.385,.339,.301,S,8)
    # rounded wedge face, the groove sweeps up into a smile
    def smile(z,a,b,rise):
        return [(x,y,h+rise*(abs(x)/a)**2) for x,y,h in ring(0,.407,z,a,b,12)]
    surface([smile(.786,.493,.339,.139),smile(1.044,.918,.625,.263),
        smile(1.151,.828,.547,.21),smile(1.195,.955,.62,.188),smile(1.542,.877,.499,.019),smile(1.839,.551,.361,.008)],[D,K,B,S,S],M)
    for s in [-1,1]:
        x=.573*s
        plane([(x+u,v) for u,v in [(-.218,1.485),(-.134,1.617),(-.036,1.649),(.089,1.631),(.213,1.495),(.042,1.569),(-.09,1.562)]],.911,.27,B,.0,K,-.36)
        lichen(s*.495,.316,1.79,.239,.89)
    emblem(0,.894,1.565,.412,-.527)
    # projecting fountain and actual turquoise water geometry
    rows=[ring(0,.938,z,r,r*.76,12) for z,r in [(0,.675),(.369,.683),(.403,.566),(.28,.534)]]
    for rr in rows[1:3]:
        x,y,z=rr[0];rr[0]=(x,y,z-.083)
    surface(rows,[D,L,S],D)
    pot(0,.938,[(.282,.54,.4),(.354,.565,.429)],'4C9EAF',12)
    path([(0,.906,1.17,.105,.028),(0,1.123,1.086,.106,.04),(0,1.179,.752,.078,.04),(0,1.18,.343,.104,.037)],[W,W,'99E1ED'],6)
    rock(0,1.17,.366,.169,.135,.045,FOAM)
    path([(0,1.312,.351,.084,.015),(0,1.47,.337,.078,.029),(0,1.499,.02,.052,.017)],W,5)
    lichen(-1.14,.151,.298,.194)
def fox():
    slab(0,0,0,.965,.797,.287,D,.228)
    # tail as one swept mass. Keep daylight in the crescent.
    path([(.159,-.366,.487,.201,.232),(.702,-.448,.83,.365,.38),(1.018,-.406,1.398,.419,.418),
        (1.148,-.218,1.915,.334,.337),(1.075,-.116,2.38,.202,.223),(.923,-.022,2.65,.125,.151),(.609,.056,2.812,.012)], [D,S,S,S,L,L],8,.45)
    path([(1.337,-.027,2.191,.01),(1.178,-.055,2.515,.092,.127),(.935,.003,2.737,.053,.115),(.72,.03,2.795,.011)],M,5)
    pot(-.109,-.118,[(.268,.431,.537),(.852,.498,.515),(1.544,.373,.404,-.088,.116),(1.942,.425,.402,-.127,.177),(2.319,.259,.29,-.199,.271)],[S,D,S,S],8)
    for s in [-1,1]:
        rock(-.031+.423*s,-.124,.672,.321,.486,.39,S,7)
        rock(-.01+.492*s,.185,.348,.194,.293,.10,S,6)
        path([(-.228+s*.26,.121,1.825,.206),(-.204+s*.215,.269,1.221,.161),(-.233+s*.18,.405,.371,.121)],S,7)
        slab(-.234+s*.18,.514,.272,.152,.219,.183,S,.062)
    plane([(-.619,1.806),(-.194,2.102),(.221,1.82),(-.248,1.187)],.661,.42,S,.17,D,.172)
    pot(-.225,.098,[(1.669,.539,.52), (2.082,.35,.326),(2.29,.302,.277)],D,7)
    # ears, wedge head, muzzle, eye grooves and jaw
    pot(-.318,.171,[(2.019,.276,.276),(2.257,.583,.542),(2.574,.417,.415),(2.668,.273,.268)],S,7)
    for s in [-1,1]:
        x=-.318+s*.299
        path([(x,.065,2.454,.24,.185),(x+.041*s,.017,2.692,.174,.14),(x+.161*s,.062,3.067,.014,.02)],S,5)
        plane([(x-.128,.0+2.573),(x+.127,2.573),(x+.146*s,2.965)],.166,.086,K,slope=-.19)
    path([(-.306,.316,2.318,.339,.32),(-.548,.619,2.293,.242,.211),(-.867,.836,2.223,.121,.119)],S,7)
    rock(-.857,.861,2.244,.116,.105,.084,K,6)
    plane([(-.497,2.373),(-.283,2.445),(-.078,2.461),(-.287,2.37)],.704,.23,K,0,K,-.36)
    plane([(-.609,2.268),(-.722,2.354),(-.838,2.373),(-.736,2.303)],.548,.256,K)
    lichen(-.328,.13,2.639,.23,.84)
    # forged ring and octagonal lantern
    def disk(y,r,z=1.512):return [(-.843+r*sin((i+.5)*tau/8),y,z+r*cos((i+.5)*tau/8)) for i in range(8)]
    surface([disk(.733,.272),disk(.775,.326),disk(1.016,.326),disk(1.063,.278),disk(1.065,.236),disk(1.016,.215)],[D,S,L,D,K],K)
    emblem(-.843,1.037,1.521,.344)
    slab(-.843,.894,1.811,.126,.127,.091,S,.043)
    def torus(t):
        return [(-.843+(.117+.042*cos(a))*sin(t),.884+.04*sin(a),2.019+(.157+.042*cos(a))*cos(t)) for a in [0,pi/2,pi,3*pi/2]]
    surface([torus(tau*j/10) for j in range(11)],D,close=False)
    shelf(-.634,.376,.282,.85)
    lichen(-.611,.545,.286,.213)
    lichen(.433,-.141,1.025,.153,.9)

def save(name):
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    bm=bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
    # Cull fully buried faces using visibility samples from the surface outwards.
    # Keep exposed silhouettes, bevels, the fountain channel and every engraved leaf.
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
    mesh.materials.append(mat('Slate',False));mesh.materials.append(mat('Sprout',True))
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
for name in args[1:] or ['keeper','owl','stag','toad','fox']:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    verts=[];faces=[];colors=[]
    random.seed(899)
    globals()[name]()
    save(name)

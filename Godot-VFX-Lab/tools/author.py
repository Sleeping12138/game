"""Author standalone Maneki specs in metres, with separate art and budget choices."""
import json
from pathlib import Path
OUT = Path(__file__).resolve().parents[1] / 'vfx'
OUT.mkdir(exist_ok=True)
def curve(*pairs, ease='linear'):
    return dict(curve=pairs,ease=ease)
fade=curve([0,1],[.28,.92],[1,0])
def shape(kind,c,em=1,**opts):
    return dict(nodes=[dict(id='silhouette',op='shape',shape=kind,**opts)],color='#'+c,alpha='silhouette',emission=em)
def layer(name,typ,role,at,life,**kw):
    layers.append(dict(id=name,type=typ,role=role,start=at,life=life,**kw))
def flare(name,c,at,life,size,kind='star',em=1.7,op=fade,rot=21,pos=[0,0,0],**opts):
    layer(name,'sprite','core' if kind!='glow' else 'glow',at,life,position=pos,rotation=[0,0,rot],size=size,opacity=op,material=shape(kind,c,em,**opts))
def ring(name,c,at,life,r,width=.07,op=fade,tilt=[0,0,0],scale=1,y=.045,em=1.5):
    layer(name,'mesh_shell','ground',at,life,mesh=dict(shape='ring',inner=r-width,outer=r),position=[0,y,0],scale=scale,rotation=tilt,opacity=op,
          material=dict(nodes=[dict(id='rim',op='mask',axis='v',start=0,end=1,feather_start=.68,feather_end=.09)],color='#'+c,alpha='rim',emission=em))
def bits(name,at,n,colors,speed,lt,size,kind='spark',**options):
    stream=options.pop('stream',False)
    launch=options.pop('launch',.016)
    k=max(2,round(n*[.53,1,1.48][q]))
    args=dict(id=name,type='burst',role='smoke' if kind=='smoke' else 'sparks',shape=kind,
        seed=17+len(layers)*3,emit_shape='sphere',emit_size=[.11,0,0],radial=1,
        color=[[round(j/(len(colors)-1),3),'#'+s] for j,s in enumerate(colors)],speed=speed,
        lifetime=lt,size=size,stretch=.036 if kind=='spark' else 0,emission=1.9,
        size_over_life=[[0,.56],[.13,1],[.78,.68],[1,.04]],alpha_over_life=[[0,.1],[.1,1],[.64,1],[1,0]])
    if stream: args.update(rate=k,prewarm=True)
    else: args.update(start=at,count=k,life=launch)
    args.update(options)
    if 'ribbon' in args: args.pop('stretch')
    layers.append(args)
def gas(name,at,n,r,c,z=.84):
    bits(name,at,n,c,[.6,1.4],[.41,.74],[z*.65,z],'smoke',emission=.78,gravity=1.6,drag=1.5,launch=.12,
         emit_shape='ring',emit_size=[r,0,0],blend='mix',position=[0,.11,0],
         size_over_life=[[0,.4],[.4,1],[1,1.5]],alpha_over_life=[[0,0],[.19,.68],[.56,.45],[1,0]])
def pillar(name,c,r,h,period,opacity,flame=False):
    nodes=[dict(id='tongues',op='noise',scale=[11 if flame else 19,2],speed=[.12,-.94 if flame else -.3],octaves=2,seed=4),
        dict(id='lift',op='mask',axis='v',start=0,end=1,feather_start=.06,feather_end=.95),
        dict(id='breaks',op='math',fn='multiply',a='lift',b='tongues'),
        dict(id='edge',op='erode',**{'in':'breaks'},amount=.31 if flame else .14,softness=.054 if flame else .13)]
    layer(name,'mesh_shell','core',0,period,mesh=dict(shape='cylinder',radius_bottom=r,radius_top=r*(1.23 if flame else .64),height=h),
          material=dict(nodes=nodes,color='#'+c,alpha='edge',emission=1.1),opacity=opacity)
def write(i,duration,ext=1.8,center=.25):
    spec=dict(format='maneki-vfx/0',name='dusk_%02d_%s_%d'%(i,v.lower(),q),space='3d',duration=duration,
              preview=dict(extent=ext,center=[0,center,0],ground=-.07),layers=layers)
    if i in (5,10): spec['loop']=True
    # Preserve painted bands, threat radius and rarity on the light rig.
    for part in layers:
        if part['type']=='mesh_shell' and i in (2,5,8,10):
            part['material'].update(backing=.86,keep_hue=True)
    colors={}
    def named(x):
        if isinstance(x,dict): return {k:named(c) for k,c in x.items()}
        if isinstance(x,list): return [named(c) for c in x]
        if isinstance(x,str) and x.startswith('#'):
            key=colors.setdefault(x, 'core' if not colors else ('primary' if len(colors)==1 else 'tone'+str(len(colors))))
            return '$'+key
        return x
    spec['layers']=named(layers)
    spec['palette']={k:c for c,k in colors.items()}
    tag=('%02d%s%d'%(i,v,q))
    (OUT/(tag+'.vfx.json')).write_text(json.dumps(spec,indent=2)+'\n')
honey=['fffce5','ffce58','f45a1b']
red=['ffefbc','ff4619','920b24']
violet=['fff0ff','cd80ff','672cad']
for q in range(3):
 for v in 'ABC':
    j='ABC'.index(v)
    layers=[]
    flare('edge_flash','fff4c5',.039,.218,[.37,.66,.85][j],points=4,thickness=.12)
    bits('blade_filings',.058,[4,9,17][j],honey,[1,3.7],[.09,.16],[.033,.064],gravity=-4,launch=.105)
    if j: flare('hot_air','ff9339',0,.26,.84,'glow',.8,thickness=.31)
    if j==2: bits('pinpoints',.1,8,honey,[2,4],[.12,.20],[.04,.071],'diamond',gravity=-6)
    write(1,.33,.85,0)
    layers=[]
    ring('seismic_front','ffb751',0,.53,1.95,[.065,.16,.24][j],scale=curve([0,.08],[.68,.89],[1,1],ease='out'))
    flare('anvil','ffedac',0,.22,[.96,1.6,2.2][j],pos=[0,.19,0],points=6,thickness=.14)
    bits('stone_fire',0,[8,19,33][j],honey,[2.3,5.4],[.19,.48],[.036,.069],emit_shape='ring',emit_size=[.14,0,0],radial=.61,direction=[0,1,0],spread=.25,gravity=-8,drag=1.3)
    if j:
        ring('pressure','fff4ce',.06,.44,1.73,.054,scale=curve([0,.1],[1,1],ease='out'))
        flare('kiln','ff8034',.01,.26,2.3,'glow',1.1,thickness=.36)
    if j==2:
        ring('fault','ff6322',.135,.56,1.66,.12,scale=curve([0,.22],[1,1],ease='out'))
        bits('gold_chips',.08,25,honey,[.9,2.5],[.31,.62],[.052,.113],'diamond',emit_shape='ring',emit_size=[1.17,0,0],direction=[0,1,0],radial=0,spread=.22,gravity=-5)
    write(2,.88,2.3)
    layers=[]
    gas('rot',.08,[6,13,19][j],.23,['a054c2','713899','391653'],[.55,.89,1.04][j])
    bits('cinders',.13,[7,15,22][j],['211331','0a0510'],[.67,2.4],[.34,.81],[.11,.20],'diamond',gravity=-3,emission=.45,blend='mix',launch=.19,
         emit_size=[.33,0,0],position=[0,.23,0])
    bits('souls',.15,[9,19,26][j],violet,[.64,2.3],[.42,.78],[.058,.105],'dot',radial=0,direction=[0,1,0],spread=.28,gravity=.21,launch=.18,turbulence=.29,flicker=.45,emit_size=[.38,0,0])
    if j:
        bits('wisp',.21,7,violet,[.5,1.8],[.41,.72],[.03,.054],'diamond',emit_shape='ring',emit_size=[.58,0,0],radial=0,direction=[0,1,0],orbit=[120,220],ribbon=.16)
    if j==2:
        ring('last_breath','da87ff',.12,.41,1.19,.054,tilt=[32,0,-19],scale=curve([0,.27],[1,1],ease='out'))
        flare('soul_knot','c487ff',.29,.36,1.6,points=4,thickness=.081)
    write(6,1.16,1.66,.42)
 v='B'
 layers=[]
 flare('ivory','fffce4',0,.13,1.15,points=4,thickness=.112)
 flare('filling','ffbd43',0,.16,.67,'glow',1.8,thickness=.63)
 bits('chips',0,14,['fffdda','ffe551','f69d1f'],[2.4,6.5],[.1,.204],[.045,.073],radial=0,direction=[-.707,.21,-.707],spread=.29,drag=2.1,gravity=-4)
 write(3,.23,1.1,0)
 layers=[]
 flare('wound','ff4414',0,.21,2.74,'rays',1.4,points=11,thickness=.105)
 flare('talon','ffb22b',0,.21,1.86,points=5,thickness=.145)
 flare('heart','fff4cc',0,.16,.96,points=4,thickness=.17,rot=-19)
 ring('fracture','ff5328',.007,.27,1.17,.078,tilt=[49,0,-27],scale=curve([0,.12],[1,1],ease='out'))
 bits('shards',.02,22,red,[3.7,8.2],[.13,.30],[.047,.086],drag=3.2,gravity=-3)
 if q: bits('slag',.03,10,red,[2.,5.],[.13,.29],[.055,.107],'diamond',drag=3.5)
 write(4,.35,1.65,0)
 layers=[]
 pillar('mantle','bd0e25',.56,1.46,3.2,.18,True)
 ring('oath','d40c20',0,3.2,.65,.11,.78)
 if q: pillar('fury','f3130a',.48,.78,3.2,.16,True)
 bits('blood',0,25,['ff7525','f91625','990627'],[.78,1.7],[.47,1.14],[.065,.138],'diamond',stream=True,emit_shape='ring',emit_size=[.55,0,0],direction=[0,1,0],radial=0,spread=.083,gravity=.54,turbulence=.26,orbit=[34,85])
 if q: bits('coil',0,5,['ff9c3f','ff311a','9c001c'],[1,1.42],[.61,1.15],[.05,.1],stream=True,emit_shape='ring',emit_size=[.68,0,0],direction=[0,1,0],radial=0,orbit=[112,154],ribbon=.23)
 write(5,3.2,1.38,.87)
 layers=[]
 ring('blight','8a37bf',0,1.15,2.05,.151,curve([0,.62],[.65,1],[.77,1],[1,0]))
 ring('countdown','de86ff',.02,.78,2,.047,curve([0,.2],[.5,.73],[1,1]),scale=curve([0,1],[1,.13],ease='in'))
 gas('venom',.81,18,1.22,['d5eb79','aed957','6aa034'],1.16)
 bits('soil',.8,38,['946c47','3a1c21'],[1.8,4.9],[.38,.7],[.08,.18],'diamond',emit_shape='ring',emit_size=[1.19,0,0],direction=[0,1,0],radial=.18,spread=.21,gravity=-10,launch=.097,emission=.81,blend='mix')
 bits('resin',.82,26,['f4ffbd','d5ff41','9dd438'],[.67,2.4],[.49,.9],[.025,.062],'dot',radial=0,direction=[0,1,0],spread=.22,launch=.44,emit_shape='ring',emit_size=[1.32,0,0])
 write(8,2.4,2.45,.6)
 for v,base,light in [('B','ffb22e','fff6ab'),('A','27aafa','aaefff'),('C','b546fa','ffd3ff')]:
    layers=[]
    pillar('treasure',base,.27,3.37,4,.235)
    pillar('thread',light,.044,3.66,4,.32)
    ring('seal',base,0,4,.7,.083,.76)
    flare('foot',base,0,4,[1.92,.66],'glow',1.4,op=.68,rot=0,thickness=.45,pos=[0,.09,0])
    bits('orbiters',0,10,[light,base],[.34,.88],[.99,2.1],[.056,.104],'diamond',stream=True,emit_shape='ring',emit_size=[.58,0,0],direction=[0,1,0],radial=0,orbit=[98,167],flicker=.48)
    if q: bits('threadlets',0,5,[base,light],[.45,.76],[.72,1.63],[.013,.031],stream=True,emit_shape='ring',emit_size=[.6,0,0],direction=[0,1,0],radial=0,orbit=[156,164],ribbon=.31)
    for k,p in enumerate([[.41,.66,-.25],[-.4,1.15,.17],[.12,1.74,.13]]):
        a=.12+.29*k
        flare('glint_'+str(k),light,0,4,.36,op=curve([0,0],[a-.105,0],[a,1],[a+.12,0],[1,0]),pos=p,points=4,thickness=.107,rot=8)
    write(10,4,2.,1.48)

import bpy, bmesh, math, random, numpy as np
from mathutils import Vector as V, Matrix as M, noise
R=random.Random(7)
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
MATS={}
def hazegroup(col,dens):
    g=bpy.data.node_groups.get('Haze')
    if not g:
        g=bpy.data.node_groups.new('Haze','ShaderNodeTree')
        g.interface.new_socket('S',in_out='INPUT',socket_type='NodeSocketShader')
        g.interface.new_socket('S',in_out='OUTPUT',socket_type='NodeSocketShader')
        n=g.nodes; i=n.new('NodeGroupInput');o=n.new('NodeGroupOutput')
        cd=n.new('ShaderNodeCameraData'); m=n.new('ShaderNodeMath');m.operation='MULTIPLY';m.name='D'
        p=n.new('ShaderNodeMath');p.operation='POWER';p.inputs[0].default_value=math.e
        s=n.new('ShaderNodeMath');s.operation='SUBTRACT';s.inputs[0].default_value=1
        lp=n.new('ShaderNodeLightPath');mm=n.new('ShaderNodeMath');mm.operation='MULTIPLY'
        e=n.new('ShaderNodeEmission');e.name='E';x=n.new('ShaderNodeMixShader')
        L=g.links.new
        L(cd.outputs['View Distance'],m.inputs[0]);L(m.outputs[0],p.inputs[1]);L(p.outputs[0],s.inputs[1])
        L(s.outputs[0],mm.inputs[0]);L(lp.outputs['Is Camera Ray'],mm.inputs[1])
        L(mm.outputs[0],x.inputs[0]);L(i.outputs[0],x.inputs[1]);L(e.outputs[0],x.inputs[2]);L(x.outputs[0],o.inputs[0])
    g.nodes['D'].inputs[1].default_value=-dens; g.nodes['E'].inputs[0].default_value=(*col,1)
    return g
def mat(name,c,c2=None,rough=.9,scale=8,bump=.3,metal=0,attr=None,trans=False,bscale=None,vor=False,info=False):
    if name in MATS: return MATS[name]
    m=bpy.data.materials.new(name); m.use_nodes=True; n=m.node_tree.nodes; L=m.node_tree.links.new
    b=n.get('Principled BSDF'); o=n.get('Material Output')
    b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal
    b.inputs['Specular IOR Level'].default_value=.25
    tc=n.new('ShaderNodeTexCoord'); no=n.new('ShaderNodeTexNoise'); no.inputs['Scale'].default_value=scale; no.inputs['Detail'].default_value=8;no.inputs['Roughness'].default_value=.65
    L(tc.outputs['Object'],no.inputs['Vector'])
    r=n.new('ShaderNodeValToRGB'); r.color_ramp.elements[0].position=.32; r.color_ramp.elements[1].position=.68
    c2=c2 or tuple(x*.55 for x in c)
    r.color_ramp.elements[0].color=(*c2,1); r.color_ramp.elements[1].color=(*c,1); L(no.outputs['Fac'],r.inputs[0])
    col=r.outputs[0]
    if attr:
        a=n.new('ShaderNodeVertexColor'); a.layer_name=attr; mx=n.new('ShaderNodeMixRGB'); mx.blend_type='MULTIPLY'; mx.inputs[0].default_value=1
        L(a.outputs[0],mx.inputs[1]);L(col,mx.inputs[2]);col=mx.outputs[0]
    if info:
        oi=n.new('ShaderNodeObjectInfo'); h=n.new('ShaderNodeHueSaturation'); mr=n.new('ShaderNodeMapRange'); mr.inputs[3].default_value=.65; mr.inputs[4].default_value=1.3
        L(oi.outputs['Random'],mr.inputs[0]);L(mr.outputs[0],h.inputs['Value']);L(col,h.inputs['Color']);col=h.outputs[0]
    L(col,b.inputs['Base Color'])
    bp=n.new('ShaderNodeBump'); bp.inputs['Strength'].default_value=bump; bp.inputs['Distance'].default_value=.03
    if vor:
        v=n.new('ShaderNodeTexVoronoi'); v.feature='DISTANCE_TO_EDGE'; v.inputs['Scale'].default_value=bscale or 3
        mp=n.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(1,1,1.7); L(tc.outputs['Object'],mp.inputs[0]); L(mp.outputs[0],v.inputs['Vector'])
        cr=n.new('ShaderNodeValToRGB'); cr.color_ramp.elements[1].position=.09; cr.color_ramp.elements[0].color=(.45,.42,.38,1); L(v.outputs[0],cr.inputs[0])
        mx=n.new('ShaderNodeMixRGB'); mx.blend_type='MULTIPLY'; mx.inputs[0].default_value=1; L(col,mx.inputs[1]);L(cr.outputs[0],mx.inputs[2]);L(mx.outputs[0],b.inputs['Base Color']); L(cr.outputs[0],bp.inputs['Height'])
    else:
        n2=n.new('ShaderNodeTexNoise'); n2.inputs['Scale'].default_value=bscale or scale*5; n2.inputs['Detail'].default_value=4; L(tc.outputs['Object'],n2.inputs['Vector']); L(n2.outputs['Fac'],bp.inputs['Height'])
    L(bp.outputs[0],b.inputs['Normal'])
    out=b.outputs[0]
    if trans:
        t=n.new('ShaderNodeBsdfTranslucent'); L(col,t.inputs[0]); x=n.new('ShaderNodeMixShader'); x.inputs[0].default_value=.35; L(out,x.inputs[1]);L(t.outputs[0],x.inputs[2]);out=x.outputs[0]
    g=n.new('ShaderNodeGroup'); g.node_tree=hazegroup((.55,.56,.52),.004); L(out,g.inputs[0]); L(g.outputs[0],o.inputs[0])
    MATS[name]=m; return m
def emat(name,c,s):
    m=bpy.data.materials.new(name);m.use_nodes=True;n=m.node_tree.nodes;n.clear();e=n.new('ShaderNodeEmission');e.inputs[0].default_value=(*c,1);e.inputs[1].default_value=s;o=n.new('ShaderNodeOutputMaterial');m.node_tree.links.new(e.outputs[0],o.inputs[0]);return m
def link(o):
    bpy.context.scene.collection.objects.link(o); return o
def fin(bm,name,m,smooth=False,bevel=0):
    if bevel: bmesh.ops.bevel(bm,geom=bm.edges[:],offset=bevel,segments=2,affect='EDGES',clamp_overlap=True)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
    me=bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); me.materials.append(m)
    if smooth: me.shade_smooth()
    return link(bpy.data.objects.new(name,me))
def boxes(name,lst,m,bevel=0):
    """lst of (center,size,rot euler tuple)"""
    bm=bmesh.new()
    for it in lst:
        c,s=it[0],it[1]; r=it[2] if len(it)>2 else (0,0,0)
        from mathutils import Euler
        mt=M.Translation(c)@Euler(r).to_matrix().to_4x4()@M.Diagonal((*s,1))
        bmesh.ops.create_cube(bm,size=1,matrix=mt)
    return fin(bm,name,m,bevel=bevel)
def tube(bm,a,b,r1,r2=None,seg=12):
    a,b=V(a),V(b); d=b-a; r2=r1 if r2 is None else r2
    mt=M.Translation((a+b)/2)@d.to_track_quat('Z','Y').to_matrix().to_4x4()
    bmesh.ops.create_cone(bm,cap_ends=True,segments=seg,radius1=r1,radius2=r2,depth=d.length,matrix=mt)
def tubes(name,lst,m,seg=12):
    bm=bmesh.new()
    for t in lst: tube(bm,*t,seg=seg)
    return fin(bm,name,m,smooth=False)
def cap(bm,a,b,r1,r2):
    t=bmesh.new()
    for p,r in((a,r1),(b,r2)): bmesh.ops.create_icosphere(t,subdivisions=2,radius=r,matrix=M.Translation(p))
    h=bmesh.ops.convex_hull(t,input=t.verts)
    bmesh.ops.delete(t,geom=list({v for v in h['geom_interior'] if isinstance(v,bmesh.types.BMVert)}),context='VERTS')
    me=bpy.data.meshes.new('t');t.to_mesh(me);t.free();bm.from_mesh(me);bpy.data.meshes.remove(me)
def cloth(name,caps,m,vox=.02,disp=.012,nscale=9):
    bm=bmesh.new()
    for c in caps: cap(bm,*c)
    o=fin(bm,name,m)
    r=o.modifiers.new('r','REMESH');r.mode='VOXEL';r.voxel_size=vox;r.use_smooth_shade=True
    s=o.modifiers.new('s','SMOOTH');s.iterations=5
    dg=bpy.context.evaluated_depsgraph_get(); me=bpy.data.meshes.new_from_object(o.evaluated_get(dg)); bpy.data.objects.remove(o)
    if disp:
        for v in me.vertices:
            p=v.co; v.co=v.co+v.normal*disp*(noise.noise(V((p.x*nscale,p.y*nscale,p.z*nscale*1.8)))+.5*noise.noise(p*nscale*2.3))
    me.materials.clear();me.materials.append(m); me.shade_smooth()
    return link(bpy.data.objects.new(name,me))
def join(obs,name):
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs:o.select_set(True)
    bpy.context.view_layer.objects.active=obs[0]; bpy.ops.object.transform_apply(location=True,rotation=True,scale=True); bpy.ops.object.join(); o=bpy.context.object;o.name=name;return o
def inst(o,loc,yaw=0,s=1,tilt=0):
    n=bpy.data.objects.new(o.name+'_i',o.data); n.location=loc;n.rotation_euler=(tilt,0,yaw);n.scale=(s,s,s) if not hasattr(s,'__len__') else s;return link(n)

# ---------- soldiers
POSE={
'aim':dict(pel=(0,0,.93),ch=(0,.05,1.32),neck=(.02,.09,1.5),head=(.05,.15,1.63),sR=(.2,-.01,1.42),sL=(-.17,.12,1.41),eR=(.36,.1,1.2),hR=(.13,.27,1.37),eL=(-.13,.4,1.2),hL=(.07,.62,1.4),kR=(.17,-.08,.5),fR=(.21,-.3,.08),kL=(-.12,.2,.52),fL=(-.13,.22,.08),gun=((.12,.3,1.45),(0,1,0))),
'kneel':dict(pel=(0,-.05,.48),ch=(0,.05,.88),neck=(.02,.1,1.06),head=(.05,.16,1.19),sR=(.2,0,.98),sL=(-.17,.13,.97),eR=(.35,.12,.78),hR=(.13,.28,.94),eL=(-.12,.42,.76),hL=(.07,.63,.96),kR=(.16,.12,.1),fR=(.17,-.33,.09),kL=(-.13,.4,.48),fL=(-.13,.36,.08),gun=((.12,.31,1.01),(0,1,0))),
'ready':dict(pel=(0,0,.95),ch=(0,.02,1.35),neck=(0,.04,1.53),head=(0,.07,1.66),sR=(.2,0,1.45),sL=(-.2,.02,1.45),eR=(.33,-.03,1.18),hR=(.17,.22,1.08),eL=(-.33,.08,1.2),hL=(-.13,.32,1.24),kR=(.13,.04,.52),fR=(.15,-.03,.08),kL=(-.13,.05,.52),fL=(-.17,.03,.08),gun=((.15,.27,1.1),(-.85,.18,.5))),
'run':dict(pel=(0,0,.88),ch=(0,.14,1.25),neck=(0,.22,1.42),head=(0,.28,1.54),sR=(.2,.1,1.35),sL=(-.2,.16,1.35),eR=(.33,.02,1.1),hR=(.18,.32,1.02),eL=(-.32,.24,1.1),hL=(-.12,.45,1.16),kR=(.12,.3,.58),fR=(.12,.12,.2),kL=(-.12,-.02,.46),fL=(-.13,-.4,.18),gun=((.16,.37,1.04),(-.8,.25,.45))),
}
SIDE={'US':dict(j=(.15,.135,.075),t=(.13,.12,.07),h=(.075,.085,.045),w=(.24,.21,.13)),'DE':dict(j=(.105,.125,.11),t=(.11,.12,.115),h=(.06,.068,.066),w=(.045,.04,.035))}
CACHE={}
def gun(kind,o,d):
    o,d=V(o),V(d).normalized(); side=d.cross(V((0,0,1))).normalized(); up=side.cross(d)
    mt=M((( *side,),(*d,),(*up,))).transposed().to_4x4(); mt.translation=o
    wood=mat('wood_gun',(.16,.075,.032),(.07,.03,.015),rough=.55,scale=20); st=mat('steel',(.05,.05,.055),(.02,.02,.022),rough=.4,metal=.8,scale=30)
    long={'rifle':.72,'sniper':.8,'lmg':.8,'smg':.42,'gren':.68}[kind]
    ob=[]
    ob.append(boxes('stk',[((0,-.18,-.045),(.04,.24,.11),(.16,0,0)),((0,-.03,-.03),(.036,.16,.05),(.25,0,0)),((0,.2,-.012),(.042,.4 if kind!='smg' else .15,.045))],wood,.009))
    ob.append(boxes('rcv',[((0,.07,.018),(.036,.22,.042)),((0,.0,-.055),(.012,.05,.02)),((.03,.03,.02),(.03,.012,.012)),((0,long-.04,.045),(.008,.02,.03)),((0,.14,.047),(.02,.03,.018))],st,.004))
    tb=[((0,.15,.015),(0,long,.015),.011)]
    if kind=='sniper': tb+=[((0,-.02,.075),(0,.24,.075),.017),((0,.2,.075),(0,.27,.075),.024),((0,-.05,.075),(0,.0,.075),.021)]
    if kind=='lmg': tb+=[((0,.2,.015),(0,.64,.015),.032),((0,.66,0),(.16,.72,-.27),.008),((0,.66,0),(-.16,.72,-.27),.008)]
    if kind=='gren': tb+=[((0,long,.015),(0,long+.09,.015),.012),((0,long+.09,.015),(0,long+.2,.015),.03,.022)]
    ob.append(tubes('brl',tb,st))
    if kind in('lmg','smg'): ob.append(boxes('mag',[((0,.08,-.1 if kind=='smg' else .1),(.03,.07,.2),(0.12,0,0))],st,.005))
    g=join(ob,'gun'); g.matrix_world=mt; return g
def soldier(side,unit,pose):
    k=(side,unit,pose)
    if k in CACHE:return CACHE[k]
    P={a:(V(b) if a!='gun' else b) for a,b in POSE[pose].items()}; S=SIDE[side]
    J=mat('jkt'+side,S['j'],scale=5,bump=.5,bscale=160); T=mat('trs'+side,S['t'],scale=5,bump=.5,bscale=160)
    H=mat('hlm'+side,S['h'],scale=14,rough=.75,bump=.15); W=mat('web'+side,S['w'],scale=20,bump=.5,bscale=120)
    SK=mat('skin',(.43,.25,.17),(.33,.17,.11),scale=6,rough=.6,bump=.1); BT=mat('boot',(.07,.04,.025),rough=.6,scale=14)
    pel,ch,neck=P['pel'],P['ch'],P['neck']; up=(ch-pel).normalized(); ob=[]
    f=V((0,1,0)); f=(f-up*f.dot(up)).normalized(); rt=f.cross(up)
    sh=lambda a,b,t:a.lerp(b,t)
    ob.append(cloth('jkt',[(pel+rt*.07-up*.04,ch+rt*.09,.135,.13),(pel-rt*.07-up*.04,ch-rt*.09,.135,.13),(ch+up*.08+rt*.06,ch+up*.08-rt*.06,.115,.115),(pel-up*.1+rt*.05,pel-up*.1-rt*.05,.15,.15),
       (P['sR']-rt*.03,P['eR'],.082,.062),(P['eR'],sh(P['eR'],P['hR'],.82),.062,.043),(P['sL']+rt*.03,P['eL'],.082,.062),(P['eL'],sh(P['eL'],P['hL'],.82),.062,.043),(neck-up*.05,neck+up*.0,.085,.068)],J,.016,.016))
    hr,hl=pel+rt*.095-up*.08,pel-rt*.095-up*.08
    ob.append(cloth('trs',[(hr,P['kR'],.105,.075),(hl,P['kL'],.105,.075),(P['kR'],sh(P['kR'],P['fR'],.72),.075,.062),(P['kL'],sh(P['kL'],P['fL'],.72),.075,.062)],T,.016,.016))
    if side=='US': ob.append(cloth('gtr',[(sh(P['k'+a],P['f'+a],.55),sh(P['k'+a],P['f'+a],.9),.066,.055) for a in 'RL'],W,.016,.004))
    bt=[]
    for a in 'RL':
        fo=P['f'+a]; toe=fo+V((0,.17,-.025))
        if (P['k'+a].z<.2) or fo.z>.15: toe=fo+V((0,.05,-.13)) if fo.z>.15 else fo+V((0,.02,-.06))
        bt+=[(fo+V((0,-.03,-.01)),toe,.054,.05),(sh(P['k'+a],fo,.62 if side=='DE' else .85),fo,.066 if side=='DE' else .055,.05)]
    ob.append(cloth('bt',bt,BT,.014,0))
    hd=P['head']
    ob.append(cloth('skin',[(hd+V((0,-.02,.03)),hd+V((0,.02,.01)),.092,.088),(hd+V((0,.045,-.075)),hd+V((0,.03,-.03)),.05,.07),(hd+V((0,.108,.0)),hd+V((0,.125,-.03)),.012,.017),(neck,hd+V((0,-.02,-.05)),.056,.055),
        (P['hR']+V((-.01,0,0)),P['hR']+V((0,.05,.03)),.036,.032),(P['hL'],P['hL']+V((.03,.05,.02)),.036,.03),(sh(P['eR'],P['hR'],.8),P['hR'],.035,.035),(sh(P['eL'],P['hL'],.8),P['hL'],.035,.035)],SK,.009,0))
    dk=mat('eye',(.02,.015,.012),rough=.5)
    ob.append(boxes('eyes',[(hd+V((s*.034,.103,.018)),(.026,.012,.009)) for s in(-1,1)]+[(hd+V((0,.103,-.066)),(.042,.01,.006))],dk))
    ob.append(boxes('strap',[(hd+V((s*.088,.03,-.03)),(.006,.016,.15),(.25,0,s*.1)) for s in(-1,1)],BT))
    # helmet
    bm=bmesh.new(); bmesh.ops.create_uvsphere(bm,u_segments=36,v_segments=20,radius=1)
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if v.co.z<-.02],context='VERTS')
    for v in bm.verts:
        z=v.co.z; ed=max(0,1-z*3.2); a=v.co.y
        if side=='US': fl=1+.13*ed**2; v.co=V((v.co.x*.122*fl,v.co.y*.142*fl,z*.118-(.012*ed)))
        else:
            back=max(0,.35-a); fl=1+(.10+.2*min(1,back))*ed**1.5; v.co=V((v.co.x*.118*fl,v.co.y*.137*fl+.0,z*.115-ed*(.012+.048*min(1,back*1.4))))
    h=fin(bm,'helm',H,True); so=h.modifiers.new('s','SOLIDIFY'); so.thickness=.006
    if pose=='run': h.rotation_euler=(-.15,0,0)
    h.location=hd+V((0,-.002,.055)); bpy.context.view_layer.objects.active=h; h.select_set(True); bpy.ops.object.modifier_apply(modifier='s'); ob.append(h)
    if unit=='sniper' :
        net=mat('scrim',(.12,.14,.05),(.05,.06,.02),scale=30); bm=bmesh.new()
        for i in range(90):
            a=R.uniform(0,6.28);z=R.uniform(.0,1); q=V((math.cos(a)*.13*math.sqrt(1-z*z*.9),math.sin(a)*.15*math.sqrt(1-z*z*.9),z*.12)); 
            bmesh.ops.create_grid(bm,x_segments=1,y_segments=1,size=.016,matrix=M.Translation(hd+V((0,0,.06))+q)@M.Rotation(R.uniform(0,6),4,V((R.random(),R.random(),R.random())).normalized()))
        ob.append(fin(bm,'scr',net))
    # webbing
    B=M((( *rt,),(*f,),(*up,))).transposed(); 
    def loc(x,y,z): return pel+up*(z+.05)+rt*x+f*y
    eu=B.to_euler()
    bm=bmesh.new(); bmesh.ops.create_cone(bm,segments=28,radius1=1,radius2=1,depth=.05,cap_ends=False,matrix=M.Translation(loc(0,0,0))@B.to_4x4()@M.Diagonal((.215,.158,1,1))); be=fin(bm,'belt',W); so=be.modifiers.new('s','SOLIDIFY');so.thickness=.01; bpy.ops.object.select_all(action='DESELECT');bpy.context.view_layer.objects.active=be;be.select_set(True);bpy.ops.object.modifier_apply(modifier='s'); ob.append(be)
    pb=[]
    n=4 if side=='US' else 3
    for s in(-1,1):
        for i in range(n): 
            a=.35+i*.33; pb.append((loc(s*math.sin(a)*.222,math.cos(a)*.172,-.01),(.062,.035,.085),B.to_euler() if 0 else (0,0,-s*a)))
    pk=[]
    if side=='US': pk+=[(loc(0,-.215,.23),(.25,.11,.32),eu),(loc(0,-.275,.31),(.2,.05,.15),eu)]
    else: pk+=[(loc(.0,-.2,-.03),(.26,.09,.2),eu),(loc(.0,-.21,.2),(.2,.09,.16),eu)]
    if unit=='medic': pk+=[(loc(s*.25,.03,-.12),(.09,.22,.2),eu) for s in(-1,1)]
    if unit=='gren': pk+=[(loc(s*.12,.18,.2),(.12,.06,.16),eu) for s in(-1,1)]
    if unit=='lmg': pk+=[(loc(s*.13,.175,.1),(.1,.07,.17),eu) for s in(-1,1)]
    ob.append(boxes('pch',pb+pk,W,.012))
    cs=(mat('can',(.10,.10,.06) if side=='US' else (.05,.05,.045),scale=10))
    ob.append(tubes('cant',[(loc(.17,-.17,-.17),loc(.17,-.17,-.02),.058,.05),(loc(.17,-.17,-.02),loc(.17,-.17,.01),.02),] + ([(loc(-.1,-.24,-.18),loc(-.1,-.24,.02),.055)] if side=='DE' else []),cs,18))
    if side=='US': ob.append(boxes('shv',[(loc(-.0,-.3,.12),(.13,.018,.17),eu)],mat('shovel',(.06,.065,.045),scale=9),.006)); ob.append(tubes('shh',[(loc(0,-.3,.05),loc(0,-.3,-.22),.013)],mat('wood_gun',(.16,.075,.032))))
    # suspenders
    sp=[]
    for s in(-1,1):
        q=[loc(s*.1,.165,.02),loc(s*.105,.175,.25),loc(s*.1,.13,.45),loc(s*.1,.0,.515),loc(s*.1,-.12,.44),loc(s*.08,-.16,.2),loc(s*.06,-.16,.02)]
        sp+=[(q[i],q[i+1],.014) for i in range(6)]
    ob.append(tubes('susp',sp,W,6))
    if unit=='medic':
        wh=mat('white',(.7,.68,.62),(.5,.48,.43),scale=9); rd=mat('red',(.45,.03,.025),(.35,.02,.02))
        a,b=P['sL'],P['eL']; d=(b-a).normalized(); ob.append(tubes('arm',[(a.lerp(b,.35),a.lerp(b,.72),.092,.084)],wh,20))
        ob.append(tubes('armr',[(P['sR'].lerp(P['eR'],.35),P['sR'].lerp(P['eR'],.72),.092,.084)],wh,20))
        for (A,Bb,s) in((P['sL'],P['eL'],-1),):
            mdl=A.lerp(Bb,.53)+V((-.02,.088,0)); ob.append(boxes('x',[(mdl,(.022,.012,.07)),(mdl,(.07,.012,.022))],rd))
        c=hd+V((0,.128,.115)); ob.append(boxes('hx',[(c,(.085,.02,.085),(-.5,0,0))],wh,.004)); c2=c+V((0,.012,.004)); ob.append(boxes('hx2',[(c2,(.02,.02,.066),(-.5,0,0)),(c2,(.066,.02,.02),(-.5,0,0))],rd))
    gk={'rifle':'rifle','lmg':'lmg','medic':None,'sniper':'sniper','gren':'gren'}[unit]
    if gk is None and pose!='ready': gk='smg'
    if gk: ob.append(gun(gk,*P['gun']))
    o=join(ob,'_'.join(k)); o.location=(0,0,-500); CACHE[k]=o; return o
# ---------- world parts
def leafclump(name,m,n=170,size=.13,rad=1):
    bm=bmesh.new()
    for i in range(n):
        d=V((R.gauss(0,1),R.gauss(0,1),R.gauss(0,1))).normalized()*rad*R.uniform(.55,1.05)
        q=M.Translation(d)@V((d.x+R.gauss(0,.5),d.y+R.gauss(0,.5),d.z+R.gauss(0,.5)+.3)).to_track_quat('Z','Y').to_matrix().to_4x4()@M.Rotation(R.uniform(0,6),4,'Z')
        s=size*R.uniform(.6,1.4); vs=[bm.verts.new(q@V(p)) for p in((-s*.5,0,0),(0,-s,.03),(s*.5,0,0),(0,s,.03))]; bm.faces.new(vs)
    o=fin(bm,name,m); o.location=(0,0,-500); return o
def tuft(name,m,n=26,h=.32,sp=.16):
    bm=bmesh.new()
    for i in range(n):
        x,y=R.gauss(0,sp),R.gauss(0,sp);a=R.uniform(0,6.28);l=h*R.uniform(.5,1.2);w=.009;b=V((math.cos(a),math.sin(a),0));pp=b.cross(V((0,0,1)))*w;bd=R.uniform(.1,.5)*l
        p=V((x,y,-.02));q=p+b*bd*.4+V((0,0,l*.6));t=p+b*bd+V((0,0,l))
        v=[bm.verts.new(c) for c in(p-pp,p+pp,q+pp*.8,q-pp*.8,t)]; bm.faces.new(v[:4]);bm.faces.new((v[3],v[2],v[4]))
    o=fin(bm,name,m);o.location=(0,0,-500);return o
def house(x,y,yaw,w=8,d=6,h=4.6,roof='slate',z=0):
    st=mat('stone',(.36,.32,.25),(.23,.2,.155),scale=1.5,vor=True,bscale=2.6,bump=.8)
    rf=mat('slate',(.115,.12,.13),(.055,.06,.065),scale=3,vor=True,bscale=3.4,bump=.6) if roof=='slate' else mat('tile',(.24,.105,.065),(.13,.06,.04),scale=3,vor=True,bscale=3.6,bump=.6)
    dk=mat('dark',(.012,.013,.014),rough=.3); wd=mat('shut'+roof,(.12,.17,.17) if roof=='slate' else (.2,.17,.11),scale=8); tr=mat('trim',(.42,.38,.31),scale=5)
    ob=[]; bm=bmesh.new(); r=d*.5*.95
    pts=[(-w/2,-d/2,0),(w/2,-d/2,0),(w/2,d/2,0),(-w/2,d/2,0),(-w/2,-d/2,h),(w/2,-d/2,h),(w/2,d/2,h),(-w/2,d/2,h),(-w/2,0,h+r),(w/2,0,h+r)]
    v=[bm.verts.new(p) for p in pts]
    for f in((0,1,5,4),(2,3,7,6),(1,2,6,9,5),(3,0,4,8,7)): bm.faces.new([v[i] for i in f])
    ob.append(fin(bm,'w',st))
    L=math.hypot(d/2+.35,r*(d/2+.35)/(d/2)); an=math.atan2(r,d/2)
    ob.append(boxes('r',[((0,s*(d/4+.17),h+r/2-.1),(w+.5,L,.14),(-s*an,0,0)) for s in(-1,1)]+[((0,0,h+r+.05),(w+.5,.22,.14))],rf))
    ob.append(boxes('ch',[((s*(w/2-.5),0,h+r+.4),(.7,.9,1.5)) for s in(-1,1)],st))
    win=[];sh=[];t=[]
    for s in(-1,1):
        for lv in(1.5,3.5):
            for i in range(3):
                X=(i-1)*w*.31
                if lv==1.5 and i==1:
                    win.append(((X,s*d/2,1.05),(1,.12,2.1)));t.append(((X,s*d/2,2.2),(1.3,.2,.22)));continue
                win.append(((X,s*d/2,lv),(.8,.1,1.15)));sh+=[((X+q*.63,s*(d/2+.05),lv),(.42,.06,1.2)) for q in(-1,1)];t+=[((X,s*d/2,lv-.66),(1.05,.26,.12)),((X,s*d/2,lv+.66),(1.05,.16,.14)),((X,s*(d/2+.03),lv),(.05,.1,1.15)),((X,s*(d/2+.03),lv+.15),(.8,.1,.05))]
    for s in(-1,1): win.append(((s*w/2,0,3.6),(.1,.8,1.1))); t.append(((s*w/2,0,2.95),(.24,1.05,.12)))
    ob+= [boxes('wi',win,dk),boxes('sh',sh,wd),boxes('t',t,tr)]
    o=join(ob,'house');o.location=(x,y,z);o.rotation_euler=(0,0,yaw);return o
def ruin(x,y,yaw,w=8,d=6,z=0,seed=1):
    r=random.Random(seed); st=mat('stone2',(.34,.3,.24),(.2,.175,.14),scale=1.2,bump=.7,bscale=9); L=[]
    bw,bh=.55,.3
    def wall(a,b,prof):
        a,b=V(a),V(b);n=int((b-a).length/bw);dr=(b-a).normalized();an=math.atan2(dr.y,dr.x)
        for i in range(n):
            top=prof(i/n)
            for k in range(int(top/bh)):
                if 3<=k<=6 and i%5 in(2,3): continue
                p=a+dr*((i+.5+(k%2)*.5)*bw); L.append(((p.x+r.gauss(0,.012),p.y+r.gauss(0,.012),(k+.5)*bh),(bw*.98,.42,bh*.97),(0,0,an+r.gauss(0,.02))))
    q=lambda f:lambda t:max(.5,f(t)+r.uniform(-.35,.35))
    wall((-w/2,-d/2,0),(w/2,-d/2,0),q(lambda t:4.4-3.6*t)); wall((-w/2,-d/2,0),(-w/2,d/2,0),q(lambda t:4.6+1.6*(1-abs(2*t-1)))); wall((-w/2,d/2,0),(w/2,d/2,0),q(lambda t:4.2-2.4*t*t)); wall((w/2,-d/2,0),(w/2,d/2,0),q(lambda t:.8+1.6*t))
    for i in range(130): 
        s=r.uniform(.12,.5); a,b=r.gauss(w*.28,1.5),r.gauss(-d*.35,1.4); L.append(((a,b,s*.25+max(0,.7-math.hypot(a-w*.28,b+d*.35)*.35)*r.random()),(s,s*.8,s*.6),(r.random()*3,r.random()*3,r.random()*3)))
    o=boxes('ruin',L,st); bmw=boxes('beams',[((-1.5,0,3.9),(.2,d*1.05,.22),(.25,.1,.1)),((0.3,-.3,2.9),(.2,d,.22),(.55,0,-.2)),((1.6,-1,1.2),(.18,4,.2),(.7,.2,.6))],mat('char',(.05,.04,.03),scale=9))
    o=join([o,bmw],'ruin');o.location=(x,y,z);o.rotation_euler=(0,0,yaw);return o
def smoke(name,c,size,cam,seed,dens=.75,col=(.09,.085,.08)):
    m=bpy.data.materials.new(name);m.use_nodes=True;n=m.node_tree.nodes;n.clear();L=m.node_tree.links.new
    tc=n.new('ShaderNodeTexCoord');no=n.new('ShaderNodeTexNoise');no.inputs['Scale'].default_value=2.6;no.inputs['Detail'].default_value=7;mp=n.new('ShaderNodeMapping');mp.inputs['Location'].default_value=(seed*3.1,seed,0)
    L(tc.outputs['Object'],mp.inputs[0]);L(mp.outputs[0],no.inputs['Vector'])
    ln=n.new('ShaderNodeVectorMath');ln.operation='LENGTH';L(tc.outputs['Object'],ln.inputs[0])
    a=n.new('ShaderNodeMath');a.operation='MULTIPLY_ADD';L(no.outputs['Fac'],a.inputs[0]);a.inputs[1].default_value=2.4;a.inputs[2].default_value=-.45
    s=n.new('ShaderNodeMath');s.operation='SUBTRACT';L(a.outputs[0],s.inputs[0]);L(ln.outputs['Value'],s.inputs[1])
    k=n.new('ShaderNodeMath');k.operation='MULTIPLY';k.use_clamp=True;L(s.outputs[0],k.inputs[0]);k.inputs[1].default_value=dens
    e=n.new('ShaderNodeEmission');r=n.new('ShaderNodeValToRGB');r.color_ramp.elements[0].color=(*[x*.5 for x in col],1);r.color_ramp.elements[1].color=(*[x*2.2 for x in col],1);L(no.outputs['Fac'],r.inputs[0]);L(r.outputs[0],e.inputs[0])
    t=n.new('ShaderNodeBsdfTransparent');x=n.new('ShaderNodeMixShader');L(k.outputs[0],x.inputs[0]);L(t.outputs[0],x.inputs[1]);L(e.outputs[0],x.inputs[2]);o=n.new('ShaderNodeOutputMaterial');L(x.outputs[0],o.inputs[0])
    bm=bmesh.new();bmesh.ops.create_grid(bm,x_segments=1,y_segments=1,size=1);ob=fin(bm,name,m);ob.location=c;ob.scale=(size,size,size);ob.rotation_euler=cam.rotation_euler;ob.visible_shadow=False;ob.visible_diffuse=False;return ob
def camera(loc,target,lens):
    c=bpy.data.cameras.new('c');c.lens=lens;c.clip_end=1000;c.clip_start=.02;o=link(bpy.data.objects.new('c',c));o.location=loc;o.rotation_euler=(V(target)-V(loc)).to_track_quat('-Z','Y').to_euler();bpy.context.scene.camera=o;return o
def light(sun=(math.radians(52),0,math.radians(-50)),e=3.2,col=(1,.86,.68),sky=(.50,.55,.60),ss=.75):
    l=bpy.data.lights.new('s','SUN');l.energy=e;l.angle=.03;l.color=col;o=link(bpy.data.objects.new('s',l));o.rotation_euler=sun
    w=bpy.data.worlds.new('w');bpy.context.scene.world=w;w.use_nodes=True;w.node_tree.nodes['Background'].inputs[0].default_value=(*sky,1);w.node_tree.nodes['Background'].inputs[1].default_value=ss
def render(path,w,h,spp):
    s=bpy.context.scene;s.render.engine='CYCLES';s.cycles.device='CPU';s.cycles.samples=spp;s.cycles.use_adaptive_sampling=True;s.cycles.adaptive_threshold=.03;s.cycles.use_denoising=True;s.cycles.max_bounces=4;s.cycles.diffuse_bounces=2;s.cycles.transparent_max_bounces=16
    s.render.resolution_x=w;s.render.resolution_y=h;s.render.resolution_percentage=100;s.view_settings.view_transform='AgX';s.view_settings.exposure=.45
    try:s.view_settings.look='AgX - Medium High Contrast'
    except Exception as x:print(x)
    s.render.image_settings.file_format='PNG';s.render.filepath=path;bpy.ops.render.render(write_still=True)

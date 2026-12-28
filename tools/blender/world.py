import sys;from kit import *
view,q,spp=sys.argv[1],int(sys.argv[2]),int(sys.argv[3]);reset();pot=len(sys.argv)>4
light(e=5,ss=.85,sun=(math.radians(50),0,math.radians(-58)) if view=='ots' else (math.radians(48),0,math.radians(-50)))
MID=[(-34,-20),(-22,-13),(-10,-5),(2,3),(16,12),(34,24)]; NO=[(-34,-20),(-36,-4),(-26,12),(-8,22),(12,27),(34,24)]; SO=[(-34,-20),(-14,-24),(6,-19),(22,-8),(32,8),(34,24)]
def segd(X,Y,pl):
    D=np.full(X.shape,1e9)
    for (a,b),(c,d) in zip(pl,pl[1:]):
        t=np.clip(((X-a)*(c-a)+(Y-b)*(d-b))/((c-a)**2+(d-b)**2),0,1);D=np.minimum(D,np.hypot(X-a-t*(c-a),Y-b-t*(d-b)))
    return D
def rd(x,y): return min(float(segd(np.array(x),np.array(y),p)) for p in(MID,NO,SO))
def bd(x,y): return math.hypot((x+34)/13,(y+20)/10)
n=560;xs=np.linspace(-75,85,n);ys=np.linspace(-60,100,n);X,Y=np.meshgrid(xs,ys)
def nz(s,sd):
    r=np.random.RandomState(sd);import cv2
    return cv2.resize(r.rand(int(160/s)+2,int(160/s)+2).astype('f4'),(n,n),interpolation=cv2.INTER_CUBIC)-.5
N1,N2,N3=nz(9,1),nz(2,2),nz(.8,3)
D=np.minimum(np.minimum(segd(X,Y,MID),segd(X,Y,NO)),segd(X,Y,SO))+N2*1.1+N3*.6
B=np.hypot((X+34)/13,(Y+20)/10)+N1*.35+N2*.15
road=np.clip((2.6-D)/.9,0,1);base=np.clip((1.05-B)/.2,0,1);dirt=np.maximum(road,base)
craters=[(R.uniform(-22,30),R.uniform(-20,26),R.uniform(.7,1.7)) for _ in range(34)]
Z=N1*.5*(1-dirt)+N2*.1-road*.1+N3*.03
rut=np.abs(np.abs(D)-.8)<.25;Z-=rut*.05*road
cr=np.zeros_like(X)
for a,b,r in craters:
    d=np.hypot(X-a,Y-b)/r;Z+=-.4*r*np.clip(1-d*d,0,1)+.14*r*np.exp(-((d-1.1)/.25)**2);cr=np.maximum(cr,np.clip(1.6-d+N3*.5,0,1))
g=np.stack([.17+N1*.09+N2*.04,.20+N1*.05+N2*.05,.062+N1*.02+0*X],-1)
def field(x0,x1,y0,y1,a,c):
    global g,Z
    m=(X>x0)&(X<x1)&(Y>y0)&(Y<y1);U=X*math.cos(a)+Y*math.sin(a);s=np.sin(U*4.2);g[m]=(np.array(c)*(1+.3*s[...,None]))[m];Z=np.where(m,Z+s*.07,Z)
field(-28,-9,-1,9,.3,(.23,.17,.09));field(3,17,-13,-3,1.2,(.30,.25,.10));field(-4,12,12,20,.1,(.27,.23,.09));field(-75,-44,-5,30,.5,(.28,.24,.1));field(-10,30,-52,-29,.2,(.2,.15,.08))
dc=np.array([.27,.205,.13]);dirt2=np.maximum(dirt,cr*.9)[...,None];g=g*(1-dirt2)+dc*(1+N2[...,None]*.45)*dirt2;g*=(1-cr*.35)[...,None]
bm=bpy.data.meshes.new('ter');vv=np.stack([X,Y,Z],-1).reshape(-1,3);i=np.arange(n*n).reshape(n,n);F=np.stack([i[:-1,:-1],i[:-1,1:],i[1:,1:],i[1:,:-1]],-1).reshape(-1,4)
bm.from_pydata(vv.tolist(),[],F.tolist());ca=bm.color_attributes.new('Col','FLOAT_COLOR','POINT');ca.data.foreach_set('color',np.concatenate([np.clip(g,0,1),np.ones((n,n,1))],-1).astype('f4').ravel());bm.shade_smooth()
bm.materials.append(mat('ter',(1.25,1.25,1.2),(.62,.62,.62),scale=1.6,bump=.9,bscale=12,attr='Col'));link(bpy.data.objects.new('ter',bm))
def h(x,y): return float(Z[min(n-1,max(0,int((y+60)/160*(n-1)+.5))),min(n-1,max(0,int((x+75)/160*(n-1)+.5)))])
lm=mat('leaf',(.115,.15,.04),(.055,.08,.022),trans=True,info=True);gm=mat('grass',(.17,.2,.06),(.09,.11,.035),trans=True,info=True);bk=mat('bark',(.10,.075,.05),scale=12)
C=[leafclump('c%d'%i,lm,70 if pot else 300,.2 if pot else .1) for i in range(3)];T=[tuft('t%d'%i,gm) for i in range(3)]
GAP=[]
houses=[(6,10.5,.55,9,6.5,4.8,'slate'),(15.5,5.2,.6,8,6,4.6,'tile'),(23,21,.45,9,6,4.8,'tile'),(1,16.5+8,.2,8,6,4.4,'slate'),(24,8,2.1,8,6,4.6,'slate'),(-19,16.5+9,.4,9,6,4.4,'tile')]
def clear(x,y,m=5): return all(math.hypot(x-a[0],y-a[1])>m+1 for a in houses) and math.hypot(x+1,y-9.5)>5
def hedge(pts,w=.9,ht=1.5,step=.55):
    for (a,b),(c,d) in zip(pts,pts[1:]):
        L=math.hypot(c-a,d-b)
        for k in range(int(L/step)):
            t=k*step/L;x,y=a+(c-a)*t,b+(d-b)*t
            if rd(x,y)<2.9 or bd(x,y)<1.12 or not clear(x,y,4): continue
            for j in range(2): inst(R.choice(C),(x+R.gauss(0,.25),y+R.gauss(0,.25),h(x,y)+R.uniform(.3,ht)),R.uniform(0,6),R.uniform(.55,.95)*w)
            if R.random()<.07: tree(x,y,R.uniform(.6,1))
def tree(x,y,s=1):
    z=h(x,y);ob=tubes('tr',[((0,0,-.2),(.1,.05,2.6),.2,.14),((.1,.05,2.6),(.9,.3,4.4),.12,.05),((.1,.05,2.6),(-.7,-.3,4.6),.11,.05),((.1,.05,2.6),(0,.5,5),.11,.05)],bk);ob.location=(x,y,z);ob.scale=(s,s,s)
    for k in range(17): inst(R.choice(C),(x+R.gauss(0,1.05)*s,y+R.gauss(0,1.05)*s,z+(4.5+R.gauss(0,.9))*s),R.uniform(0,6),R.uniform(.9,1.5)*s)
hedge([(-29,-2),(-29,9.6),(-8,10.5),(-8.4,0),(-27,-9)]);hedge([(2,-2),(18,7),(18.6,-13),(2.4,-14),(2,-2)]);hedge([(-5,11),(13,12.5+5)]);hedge([(-5,11),(-5.5,20),(12,23)]);hedge([(-44,-8),(-43,34),(0,36)]);hedge([(-20,-30),(10,-27),(30,-14),(42,5)]);hedge([(-18,-18),(-3,-10),(-1,-15),(-14,-20)])
for x,y in[(-31,3),(-14,14),(-2,-12),(20,-10),(-40,2),(-16,-28),(9,-25),(-24,20),(12,33),(28,-4),(-12,30),(38,14),(-47,-24)]: tree(x,y,R.uniform(.9,1.3))
for i in range(60):
    x,y=R.uniform(-60,75),R.uniform(38,85);tree(x,y,R.uniform(1.1,1.7))
for a in houses: house(*a,z=h(*a[:2])-.15)
ruin(-1,9.6,.55,8.5,6.2,z=h(-1,9.6)-.1,seed=3);ruin(11.5,19,.1,8,6,z=h(11.5,19)-.1,seed=5)
# church
ch=house(33,31,.5,13,7,6,'slate');st=MATS['stone'];t=boxes('tow',[((0,0,6.5),(4,4,13)),((0,0,13.2),(4.5,4.5,.5))],st);t.location=(26,27.5,0);t.rotation_euler=(0,0,.5)
sp=tubes('sp',[((0,0,13.4),(0,0,20),3,.05)],MATS['slate'],4);sp.location=(26,27.5,0);sp.rotation_euler=(0,0,.5+math.pi/4)
# stone wall lane
def wall(pts,k=4,s=.42):
    L=[];
    for (a,b),(c,d) in zip(pts,pts[1:]):
        l=math.hypot(c-a,d-b);an=math.atan2(d-b,c-a)
        for i in range(int(l/s)):
            t=(i+.5)*s/l;x,y=a+(c-a)*t,b+(d-b)*t;kk=k-(R.random()<.2)-(R.random()<.06)*2
            for j in range(kk): L.append(((x+R.gauss(0,.02),y+R.gauss(0,.02),h(x,y)+j*.25+.08),(s*R.uniform(.85,1.05),.4,.24),(0,R.gauss(0,.03),an+R.gauss(0,.06))))
    boxes('lw',L,mat('stone2',(.36,.32,.25),(.2,.175,.14),scale=1.2,bump=.7,bscale=9),.025)
wall([(-14.5,-10.6),(-7.4,-5.9)]);wall([(-3.5,-3.6),(1.5,-.4)]);wall([(-9.7,-1.7),(-3.5,2.4)]);wall([(3.5,7),(8,10-.6)],3)
sb=mat('bag',(.33,.28,.18),(.22,.185,.12),scale=5,bump=.5,bscale=60)
def bags(x,y,yaw,r=1.6,arc=2.8,k=4):
    L=[]
    for j in range(k):
        m=int(arc*r/.5)
        for i in range(m):
            a=-arc/2+arc*(i+.5*(j%2)+.25)/m+yaw;L.append(((x+math.cos(a)*r,y+math.sin(a)*r,h(x,y)+.1+j*.17),(.27,.52,.19),(R.gauss(0,.04),R.gauss(0,.04),a)))
    boxes('sb',L,sb,.06)
# base
cv=mat('canvas',(.21,.205,.115),(.14,.135,.075),scale=2,bump=.4,bscale=40);ol=mat('olive',(.12,.125,.06),(.075,.08,.04),scale=3,rough=.6);rb=mat('rub',(.025,.025,.025));wo=mat('plank',(.25,.18,.1),(.15,.105,.06),scale=4);gl=mat('dark',(.012,.013,.014),rough=.3)
def tent(x,y,yaw,w=4,l=6.5):
    bm=bmesh.new();hh=2.7;e=1.1
    v=[bm.verts.new(p) for p in[(-w/2,-l/2,0),(-w/2,-l/2,e),(0,-l/2,hh),(w/2,-l/2,e),(w/2,-l/2,0),(-w/2,l/2,0),(-w/2,l/2,e),(0,l/2,hh),(w/2,l/2,e),(w/2,l/2,0)]]
    for f in((0,1,6,5),(1,2,7,6),(2,3,8,7),(3,4,9,8),(0,1,2,3,4),(5,6,7,8,9)):bm.faces.new([v[i] for i in f])
    bmesh.ops.subdivide_edges(bm,edges=bm.edges[:],cuts=5,use_grid_fill=True)
    for p in bm.verts: s=p.co.y/(l/2);p.co.z-=.16*math.cos(s*math.pi*2)*(p.co.z/hh)*.6
    o=fin(bm,'tent',cv,True);d=boxes('td',[((0,-l/2-.01,.95),(1.1,.05,1.9))],gl);rp=tubes('rp',[((s*w/2,k*l/2.2,e),(s*(w/2+1.2),k*l/2.2,0),.015) for s in(-1,1) for k in(-1,-.33,.33,1)],wo,5);o=join([o,d,rp],'tent');o.location=(x,y,h(x,y));o.rotation_euler=(0,0,yaw)
def truck(x,y,yaw):
    p=[boxes('b',[((0,1.9,1.05),(1.5,1.5,.8)),((0,.75,1.35),(1.95,1,1.35)),((0,-1.6,1.0),(2.1,3.7,.25)),((0,2.75,.7),(2,.15,.25))]+[((s*1.0,2.0,1.02),(.42,1.35,.1)) for s in(-1,1)],ol,.05),boxes('g',[((0,1.26,1.72),(1.6,.05,.45)),((0,2.66,1.1),(1,.05,.5))]+[((s*.99,.75,1.7),(.05,.65,.4)) for s in(-1,1)],gl)]
    c=tubes('cv',[((0,.1,1.75),(0,-3.4,1.75),1.05,1.05)],cv,20);c.scale=(1,1,.95);p.append(c);p.append(tubes('wh',[((s*.75,yy,.48),(s*1.08,yy,.48),.48) for s in(-1,1) for yy in(2,-1.2,-2.4)],rb,18))
    st=boxes('star',[((0,-.0,0),(.01,.01,.01))],cv);p.append(st);o=join(p,'truck');o.location=(x,y,h(x,y));o.rotation_euler=(0,0,yaw)
def crates(x,y,n=9,yaw=0):
    boxes('cr',[((x+(i%3)*1.05+R.gauss(0,.05),y+(i//3%2)*.8,h(x,y)+.3+(i//6)*.58),(.95,.65,.55),(0,0,yaw+R.gauss(0,.08))) for i in range(n)],wo,.02)
def drums(x,y,n=6): tubes('dr',[((x+(i%3)*.68,y+(i//3)*.68,h(x,y)),(x+(i%3)*.68,y+(i//3)*.68,h(x,y)+.9),.29) for i in range(n)],ol,16)
tent(-40,-16,.2,5,7.5);tent(-33.5,-13.5,.1);tent(-28,-14.5,-.05);tent(-41,-25,1.4,4,6)
truck(-30.5,-21,-1.0);truck(-26.5,-24.5,-1.3);truck(-21,-12.3,-1.02);crates(-36.5,-22);crates(-35.6,-24.4,6,.2);crates(-24.5,-18.5,6,.4);drums(-31,-27);drums(-24,-27,6)
bags(-20.6,-16.3,.5);bags(-32,-9.2,1.7);bags(-19,-22.5,0)
# radio mast + CP hut
z=0;tubes('mast',[((-37+a,-19+b,0),(-37+a*.2,-19+b*.2,9),.05,.03) for a in(-.7,.7) for b in(-.7,.7)]+[((-37+a*(1-k*.08),-19-.7*(1-k*.08),k),(-37-a*(1-k*.08-.08),-19-.7*(1-k*.08),k+1),.02) for k in range(9) for a in(-.7,.7)]+[((-37,-19,8.5),(-37,-19,11.5),.025)],mat('steel2',(.12,.12,.11),rough=.6),6)
boxes('hut',[((-37,-20.8,1.1),(3.4,2.4,2.2)),((-37,-20.8,2.3),(3.9,2.9,.16),(.08,0,0))],wo,.03)
# flag point mid
def flag(x,y,c): 
    tubes('fp',[((x,y,h(x,y)),(x,y,h(x,y)+5.6),.045)],wo,8);bm=bmesh.new();bmesh.ops.create_grid(bm,x_segments=14,y_segments=6,size=.5)
    for v in bm.verts:
        a=v.co.x+.5;v.co=V((x+a*1.9,y+math.sin(a*7)*.16*a,h(x,y)+5+v.co.y*1.15-a*.15))
    fin(bm,'fl',mat('fl%s'%str(c),c,tuple(k*.7 for k in c),scale=4),True)
flag(3.4,1.0,(.5,.46,.36)) 
# grass
F0=V((-12.2,-8.2,0))
def grass(cnt,cx,cy,r,s0,s1):
    for i in range(cnt):
        a=R.uniform(0,6.28);d=r*math.sqrt(R.random());x,y=cx+d*math.cos(a),cy+d*math.sin(a)
        ix=min(n-1,max(0,int((x+75)/160*(n-1))));iy=min(n-1,max(0,int((y+60)/160*(n-1))))
        if dirt2[iy,ix,0]>.35+R.random()*.3: continue
        inst(R.choice(T),(x,y,Z[iy,ix]),R.uniform(0,6),R.uniform(s0,s1))
grass(0 if pot else 9000,-6,0,36,.7,1.5)
if view=='ots' and not pot: grass(5000,-8,-6,9,.5,1.1)
dirv=V((12,8,0)).normalized();yawl=math.atan2(dirv.y,dirv.x)-math.pi/2
def S(side,u,p,x,y,yaw): return inst(soldier(side,u,p),(x,y,h(x,y)+.0),yaw,1.5 if view=='rts' else 1)
yaw=lambda x,y,a,b:math.atan2(b-y,a-x)-math.pi/2
US=[('rifle','aim',-10.7,-8.9),('lmg','kneel',-8.6,-7.4),('medic','run',-14.3,-8.6),('rifle','kneel',-7.9,-1.2),('gren','aim',-8.9,-2.2),('rifle','run',-15.8,-9.2),('sniper','kneel',-13,1),('rifle','run',-20,-12.8),('rifle','run',-18.6,-10.6),('rifle','ready',-27,-17.6),('gren','ready',-25.6,-17),('rifle','ready',-32,-10.6),('lmg','kneel',-20.4,-16.2),('rifle','kneel',-19,-22.4)]
DE=[('rifle','aim',5.2,4.9),('lmg','kneel',3.6,6.2),('rifle','run',9.2,6.6),('gren','kneel',2.3,3.9),('rifle','run',12.2,9.4),('medic','run',13.4,8.4),('sniper','kneel',9.5,-1.5),('rifle','kneel',5.6,.7)]
if view=='rts':
    for u,p,x,y in US: S('US',u,p,x,y,(yaw(x,y,4,4) if p!='ready' else R.uniform(-3,3)))
    for u,p,x,y in DE: S('DE',u,p,x,y,yaw(x,y,-9,-6))
    hazegroup((.56,.57,.52),.0006)
    tgt=V((-13,-6,0));e=math.radians(50);dist=112
    cam=camera(tgt+V((0,-math.cos(e),math.sin(e)))*dist,tgt,71)
    for i,(x,y,zz,s) in enumerate([(-1,10,5,2.2),(.2,11,7.5,3),(1.8,12.3,10.5,3.8),(3.6,14,14,4.6),(11.5,19.5,6,2.4),(12.8,21,9.5,3.4)]): smoke('sm%d'%i,(x,y,zz),s,cam,i+1,.8)
    for i,(x,y) in enumerate([(-2.6,2.0),(1.2,-1.2),(6,8.4)]): smoke('d%d'%i,(x,y,1.2),1.5,cam,i+9,.9,(.3,.25,.18))
    fm=emat('mf',(1,.62,.2),25)
    for x,y in[(-8.6,-7.4),(3.6,6.2)]: pass
    render('rts.png',1600*q//100,900*q//100,spp)
    import json;from bpy_extras.object_utils import world_to_camera_view as w2c
    pr=lambda x,y,z:[round(c,4) for c in w2c(bpy.context.scene,cam,V((x,y,z)))[:2]]
    json.dump(dict(us=[(u,*pr(x,y,3.2),*pr(x,y,0)) for u,p,x,y in US],de=[(u,*pr(x,y,3.2),*pr(x,y,0)) for u,p,x,y in DE],flag=pr(3.4,1,0),tents=[pr(-40,-16,3),pr(-33.5,-13.5,3),pr(-28,-14.5,3),pr(-37,-19,11)]),open('rts.json','w'))
else:
    P=V((-10.6,-9.0,0));P.z=h(P.x,P.y);A=V((4.6,4.6,0));f=(A-P);f.z=0;f.normalize();rt=V((f.y,-f.x,0));yw=math.atan2(f.y,f.x)-math.pi/2
    inst(soldier('US','rifle','aim'),P,yw)
    at=lambda a,b:(P+f*a+rt*b)
    for u,p,a,b in[('lmg','kneel',3.0,-2.5),('rifle','run',7.5,-1.0),('medic','kneel',9.8,-3.4)]:
        k=at(a,b);S('US',u,p,k.x,k.y,yw)
    for u,p,a,b in[('rifle','aim',17,.15),('rifle','run',21,-1.5),('lmg','kneel',14.5,-2.2),('gren','run',25,-.6)]:
        k=at(a,b);S('DE',u,p,k.x,k.y,yw+math.pi)
    hazegroup((.60,.585,.51),.0085)
    cam=camera(P-f*1.75+rt*.52+V((0,0,1.78)),P+f*14+rt*.95+V((0,0,1.5)),25)
    for i,(a,b,zz,s) in enumerate([(24,-9,5,3),(25,-8,9,4.2),(27,-6,14,5.5),(14,4,.8,1.5),(21,.5,1,2)]):
        k=at(a,b);smoke('sm%d'%i,(k.x,k.y,zz),s,cam,i+1,.7 if i<3 else .5,(.1,.095,.09) if i<3 else (.34,.31,.25))
    # muzzle flash
    k=at(1.05,.12)+V((0,0,1.46));k2=at(14.5-.9,-2.3)+V((0,0,1.0));fm=emat('mf',(1,.6,.2),18)
    bm=bmesh.new()
    for kk,s in((k2,.16),): 
        for j in range(3): cap(bm,kk,kk-f*s*2+V((R.gauss(0,.05),R.gauss(0,.05),R.gauss(0,.05))),s*.5,.01)
    fin(bm,'mf',fm)
    render('potato.png' if pot else 'ots.png',1600*q//100,900*q//100,spp)

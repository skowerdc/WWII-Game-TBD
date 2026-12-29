import styles
styles.LD='/tmp/lay2'
from run import *
from mix import drybrush,streak
import sys
lin=lambda c:np.clip(c,0,None)**2.2
gam=lambda c:np.clip(c,0,None)**(1/2.2)
def film(x): x=np.clip(x,0,None);return np.clip((x*(2.51*x+.03))/(x*(2.43*x+.59)+.14),0,1)
fbm=lambda c,s:nz(c,5,s)
def setup(v):
    o=load(v);rd=lambda k:lin(cv2.imread(f'/tmp/lay2/{v}_{k}.png')[...,::-1].astype('f4')/255)
    o.amb,o.sun,o.fire,o.alb=rd('amb'),rd('sun'),rd('fire'),rd('flat')
    c=o.js['cam'];o.cp=np.array(c[:3],'f4');X,Y,Zb=[np.array(c[i:i+3],'f4') for i in(3,6,9)];t=np.tan(np.deg2rad(c[12]/2))
    u=(xx/W*2-1)*t*W/H;w=-(yy/H*2-1)*t;o.P=o.cp+(u*o.Z)[...,None]*X+(w*o.Z)[...,None]*Y-o.Z[...,None]*Zb;o.pxm=H/(2*t);o.basis=(X,Y,Zb)
    sk=o.C;o.skin=(o.men*((sk[...,0]>sk[...,2]*1.45)&(sk[...,0]>.42)&(sk[...,0]>sk[...,1]*1.18))).astype('f4');return o
def proj(o,p):
    d=np.array(p,'f4')-o.cp;X,Y,Zb=o.basis;z=-d@Zb;return W/2+d@X/z*o.pxm,H/2-d@Y/z*o.pxm,z
# ---------- uniforms: warm khaki against dark slate gray
def uniforms(o,k=1.):
    m={}
    for n in('amb','sun','fire'):
        c=getattr(o,n);l=lum(c)[...,None];keep=(o.skin>.5)[...,None]
        us=(l+(c-l)*.75)*np.array([1.60,1.30,.80],'f4')*(1.15 if o.v=='eye' else 1.6);de=(l+(c-l)*.32)*np.array([.90,1.0,1.03],'f4')*(1.55 if o.v=='eye' else 2.3)+.004
        c=c*(1-o.us[...,None]*k)+us*o.us[...,None]*k;c=np.where((o.de[...,None]>.5)&~keep,c*(1-k)+de*k,c);m[n]=c
    return m
# ---------- blood in world space, so it lies on the stones in perspective
def blood(o):
    m=np.zeros((H,W),'f4');R=np.random.RandomState(4);ground=(o.men<.5)*(o.sky<.5)
    n1=fbm(70,21)
    for k,s,dr in(('d1',.95,(-.2,.5)),('d2',.8,(.4,-.2)),('hit',.55,(1.4,-.9))):
        q=np.array(o.js[k][3:6]);gy=q[1]-(.18 if k!='hit' else 1.05);near=np.abs(o.P[...,1]-gy)<.35
        for i in range(26):
            a=R.uniform(0,6.28);r=0 if i==0 else R.uniform(.5,1.9)*s;ss=s if i==0 else s*R.uniform(.03,.17);cx,cz=q[0]+np.cos(a)*r+dr[0]*.35,q[2]+np.sin(a)*r+dr[1]*.35
            dx,dz=o.P[...,0]-cx,o.P[...,2]-cz;d=np.hypot(dx,dz);an=np.arctan2(dz,dx);e=ss*(1+(.20*np.sin(an*2+a)+.12*np.sin(an*5+a*3)+.09*np.sin(an*9+a)+.05*np.sin(an*17) if i==0 else .12*np.sin(an*2+a)))
            m=np.maximum(m,sm(.02,-.02,d-e)*near*ground)
        body=np.sqrt(((o.P-q)**2).sum(-1));m=np.maximum(m,(body<(.20 if k=='hit' else .24)+.08*n1)*o.men*.9*(np.abs(o.Z-o.js[k][2])<.8))
    return m
def spray(o):
    m=np.zeros((H,W),'f4');mist=m.copy();x,y,z=o.js['hit'][0]*W,o.js['hit'][1]*H,o.js['hit'][2];s=o.pxm/z;R=np.random.RandomState(9)
    for i in range(150):
        a=R.normal(-.45,.42) if i%4 else R.uniform(-3,3);d=R.gamma(2.,.28)*s;px,py=x+np.cos(a)*d,y+np.sin(a)*d+d*d/s*.16;r=max(1.1,s*R.uniform(.004,.028)*(1.4-min(d/s,1.2)));L=r*R.uniform(1,3.5)
        cv2.ellipse(m,((px,py),(L*2,r*2),np.degrees(a)+d/s*18),1.,-1,cv2.LINE_AA)
    d=np.hypot((xx-x-s*.28)*.8,(yy-y+s*.10)*1.25)/s;mist=np.clip(1-d/.55,0,1)**1.3*sm(-.7,1.1,fbm(26,31)+.4);oc=o.Z>z-.6;return m*oc,mist*oc
# ---------- fire
def ramp(t):
    st=[(0,'0b0605'),(.16,'3a0f05'),(.34,'a02a04'),(.52,'f05a02'),(.70,'ff9212'),(.86,'ffc94e'),(1,'fff3c4')];p=np.array([s[0] for s in st]);c=np.array([hx(s[1]) for s in st]);return np.stack([np.interp(t,p,c[:,i]) for i in range(3)],-1).astype('f4')
VOL={k:np.load(f'/tmp/lay2v/{k}.npy') for k in('f1','f2','s1','s2')}
def place(k,cx,by,h,flip=False,rot=0,sq=1.):
    a=VOL[k][:,::-1] if flip else VOL[k];s=h/a.shape[0];M=cv2.getRotationMatrix2D((a.shape[1]/2,a.shape[0]/2),rot,1);M[0]*=s*sq;M[1]*=s;M[0,2]+=cx-a.shape[1]*s*sq/2;M[1,2]+=by-h;return np.clip(cv2.warpAffine(a,M,(W,H),flags=cv2.INTER_CUBIC if s>1 else cv2.INTER_AREA),0,2)
def effects(o):
    e=dict(vol=[],glow=np.zeros((H,W),'f4'),add=np.zeros((H,W,3),'f4'),deb=np.zeros((H,W),'f4'));R=np.random.RandomState(2)
    oc=lambda z,s=.6:np.clip((o.Z-z)/s+.5,0,1)
    x,y,z=proj(o,np.array(o.js['boom'][3:6])-[0,1.1,0]);m=o.pxm/z;tx,ty,tz=proj(o,np.array(o.js['truck'][3:6])-[0,.4,0]);tm=o.pxm/tz
    if o.v=='eye':
        e['vol']+=[('s',place('s2',x+260,y+30,1080),oc(z+14)),('s',place('s1',tx+190,ty-10,980),oc(tz+.4)),('f',place('f2',tx-5,ty+18,tm*2.7,True),oc(tz-.2)),('f',place('f1',x,y+m*.55,m*7.6),oc(z))]
    else:
        e['vol']+=[('s',place('s2',tx+40,ty+20,520,rot=-18),np.ones((H,W),'f4')),('f',place('f2',tx,ty+45,tm*3.,True),np.ones((H,W),'f4')),('f',place('f1',x+15,y+m*2.0,m*6.),oc(z-3))]
    e['c']=(x,y-m*2.4 if o.v=='eye' else y,m,z)
    # chunks and sparks thrown out
    for i in range(170):
        a=R.uniform(-3.3,.15);d=m*R.uniform(1.6,6.5)*(.7+.3*abs(np.sin(a)));px,py=x+np.cos(a)*d,y-m+np.sin(a)*d*.85;r=m*R.uniform(.015,.085)*(1.3-d/m/8)
        if i%5<2: q=np.array([[px+np.cos(t)*r*R.uniform(.6,1.3),py+np.sin(t)*r*R.uniform(.6,1.3)] for t in np.linspace(0,5.2,6)]);cv2.fillPoly(e['deb'],[np.int32(q*16)],1.,cv2.LINE_AA,4)
        else: L=m*R.uniform(.08,.45);cv2.line(e['glow'],(int(px*16),int(py*16)),(int((px-np.cos(a)*L)*16),int((py-np.sin(a)*L)*16)),1.,max(1,int(m*.022)),cv2.LINE_AA,4)
    e['deb']*=oc(z);e['glow']*=oc(z-1)
    fl=np.zeros((H,W),'f4');tr=fl.copy();ks=[k for k in o.js if k[0]=='m' and k[1] in'01'];px=lambda k:(o.js[k][0]*W,o.js[k][1]*H,o.js[k][2]);n=0
    for i,k in enumerate(ks):
        a,b,zz=px(k)
        if not(0<a<W and 0<b<H) or i%3==2 or zz<1: continue
        vis=o.Z[int(np.clip(b,0,H-1)),int(np.clip(a,0,W-1))]>zz-.25
        if o.v=='eye' and not vis: continue
        r=o.pxm/zz*(.24 if o.v=='eye' else .20);d=np.hypot(xx-a,yy-b);an=np.arctan2(yy-b,xx-a);ray=.35+.65*np.abs(np.cos(an*2.5+i))**6;fl=np.maximum(fl,np.clip(1.25-d/(r*ray),0,1.25)*oc(zz-.5));fl=np.maximum(fl,np.exp(-(d/(r*1.6))**2)*.35)
        us=k[1]=='0';t=[q for q in o.js if q.startswith('h1' if us else 'h0') and .5<o.js[q][2]<60]
        if t:
            u,w,_=px(t[(i*2+1)%len(t)]);A,B2=np.array([a,b]),np.array([np.clip(u,-500,W+500),np.clip(w,-300,H+300)]);s0=R.uniform(.15,.5);im=np.zeros((H,W),'f4');cv2.line(im,tuple(int(q*16) for q in A+(B2-A)*s0),tuple(int(q*16) for q in A+(B2-A)*(s0+.22)),1.,2,cv2.LINE_AA,4);tr=np.maximum(tr,im*oc(2.5))
    e['fl'],e['tr']=fl,tr;return e
# ---------- the lit picture
def light(o,A,S,F,sky,fog,smoke=(.10,.55),haze=60,firec=(1.0,.40,.09),k=1.,ex=1.,volf=1.,cloud=.5):
    if not hasattr(o,'un'): o.un=uniforms(o,k);o.bl=blood(o);o.sp=spray(o);o.ef=effects(o)
    A,S=np.array(A,'f4'),np.array(S,'f4');FC=np.array(firec,'f4')
    fl=lum(o.un['fire'])[...,None]*.55+o.un['fire']*.45;x=o.un['amb']*A+o.un['sun']*S+fl*F*FC
    b=o.bl[...,None];wet=.5+.7*sm(.2,1.8,fbm(18,41))[...,None];li=np.clip(lum(o.un['amb']*A+o.un['sun']*S+fl*F)[...,None]/(lum(o.alb)[...,None]+.08),.10,1.2);x=x*(1-b)+(lin(hx('cf0808'))*(.35+li*1.05)*(.42+.68*wet)+np.clip(li-.55,0,1)*sm(1.2,1.9,fbm(40,61))[...,None]*(.16 if o.v=='eye' else 0))*b
    t=np.clip(yy/(H*.42),0,1)[...,None]**.9;cl=fbm(330,51)*.6+cv2.resize(fbm(200,52),(W,H))*.4;g=lum(o.amb)[...,None];sc=lin(hx(sky[0]))*(1-t)+lin(hx(sky[1]))*t;sc=sc*(1+cloud*np.tanh(cl*.8)[...,None]*(.4+.6*(1-t)));sc=sc*(.55+.75*g/g[o.sky>.5].mean() if (o.sky>.5).any() else 1)
    x=np.where(o.sky[...,None]>.5,sc,x)
    cx,cy,m,z=o.ef['c'];d=np.hypot(xx-cx,(yy-cy)*1.1)/m;gl=np.exp(-(d/4.5)**1.3)
    if o.v=='eye': f=(1-np.exp(-np.clip(o.Z-5,0,None)/haze))[...,None]*(1-o.sky[...,None]);x=x*(1-f)+(lin(hx(fog))+gl[...,None]*FC*F*.05)*f*(1-.45*o.men[...,None])
    for kind,V,oc in o.ef['vol']:
        a=(V[...,0]*oc)[...,None];L=np.clip(V[...,1:2],0,None);V=np.clip(V,0,None);h=np.clip(V[...,2:3]/np.maximum(V[...,:1],.05),0,1.5)
        if kind=='s': c=(A*smoke[0]*(.35+.75*L)+S*smoke[1]*.075*L**1.3)+FC*F*.05*gl[...,None]*(.3+L);a=a*np.clip(1-(1-yy/H)*.12,0,1)[...,None]*.97
        else: q=np.clip(h[...,0]*.80+(L[...,0]-.42)*.60-.27,0,1);c=lin(ramp(q))*(1.05+1.1*q[...,None]**2)*volf+A*.03*L
        x=x*(1-a)+c*a
    dm=o.ef['deb'][...,None];x=x*(1-dm*.95)+np.array([.03,.018,.012],'f4')*dm*(1+1.)
    x=x+gl[...,None]*FC*F*.040*(1-.75*o.men[...,None]);x=x+o.ef['glow'][...,None]*lin(hx('ffb040'))*2.2;x=x+(o.ef['fl'][...,None]**1.2)*lin(hx('ffc060'))*3.2+bl(o.ef['fl'],22)[...,None]*FC*.22;x=x+o.ef['tr'][...,None]*lin(hx('ffd890'))*1.6
    s,mi=o.sp;x=x*(1-mi[...,None]*.6)+lin(hx('e01010'))*mi[...,None]*.6*.8;x=x*(1-s[...,None])+lin(hx('e30d0d'))*s[...,None]*1.05
    return gam(film(x*ex))
def hot(o): # where flames, flashes and blood are: keep ink off them
    if not hasattr(o,'hotm'):
        m=np.zeros((H,W),'f4')
        for k,V,oc in o.ef['vol']: m=np.maximum(m,V[...,0]*oc*(1 if k=='f' else .85))
        o.vm=m;f=np.maximum.reduce([V[...,0]*oc for k,V,oc in o.ef['vol'] if k=='f']);o.hotm=np.clip(np.maximum(f,o.ef['fl']*1.5),0,1)
    return o.hotm
def grade(b,sat=1.,con=1.,lift=0.,prot=None):
    l=lum(b)[...,None];red=np.clip((b[...,:1]-np.maximum(b[...,1:2],b[...,2:3])*1.25)*3,0,1);s=sat+(1.12-sat)*red;b=l+(b-l)*s;return np.clip((b-.5)*con+.5+lift,0,1)
def smoothq(b,n,k=.6,it=2,sg=.09,d=9): # simplify into planes but keep gradients partly
    c=b.astype('f4')
    for _ in range(it): c=cv2.bilateralFilter(c,d,sg,6)
    q=quant(c,n);return c*(1-k)+q*k
def detail(c,b,a): d=lum(b)-bl(lum(b),3);return np.clip(c*(1-.18*a)+b*.18*a+(d*a)[...,None],0,1)
def spots(o,b,th,soft=.05,rag=.05): # solid blacks where the picture is truly dark
    l=bl(lum(b),2.2)+(bl(N8,1.5)*rag*.22+hatch(35,11,.5)*rag*.28)*(1-.85*bl(o.men,2));return (1-sm(th-soft,th+soft,l))*(1-.6*o.men*(o.v=='cmd'))
def lines(o,w,tex,dry,wob,far=45): k=ink(o,w*(1 if o.v=='eye' else .55),tex,far=far,wob=wob,dry=dry);return k*(1-.92*hot(o))*(1-.75*(o.vm if hasattr(o,'vm') else 0))
def volink(o): # soft contour inside smoke and flame
    hot(o);m=np.zeros((H,W),'f4')
    for k,V,oc in o.ef['vol']: g=bl(V[...,1],1.4);d=cv2.morphologyEx(g,cv2.MORPH_BLACKHAT,np.ones((9,9)));m=np.maximum(m,sm(.10,.24,d)*V[...,0]*oc*(1. if k=='s' else .55))
    return m
def vg(b,a): return b*(1-a*np.clip(np.hypot((xx-W/2)/W*1.4,(yy-H/2)/H*1.3)-.42,0,1))[...,None]
def r1(o):  # golden hour + brush ink
    b=light(o,(.62,.60,.66),(3.5,2.1,1.02),2.8,('3f5866','e39a55'),'c9935c',(.16,.9),190,ex=1.0);hot(o);b=grade(b,.95,1.18,-.01);c=detail(smoothq(b,8,.45),b,.7);I=hx('140e0c')
    k=lines(o,.95,.15,0,1.3);S=spots(o,b,.13,.035,.10)*(1-o.hotm)*(1-.6*o.vm);dr=drybrush(o);c=over(c,I,S*(.68+.25*dr));c=over(c,I,k*.88);c=over(c,I,volink(o)*.55);return vg(paper(c,'f3e2c4',.045),.3)
def r2(o):  # bleached dust, heavy blacks
    b=light(o,(.95,.92,.84),(3.0,2.65,2.1),2.4,('8f8872','d3c198'),'cbbd9c',(.20,1.0),170,ex=.98,cloud=.6);hot(o);h=np.clip(o.hotm+bl(o.ef['vol'][-1][1][...,2],30)*.5,0,1)[...,None]
    l=lum(b)[...,None];m=np.clip(l+(b-l)*(.38+.35*o.men[...,None]),0,1)*np.array([1.04,1.0,.91],'f4');red=np.clip((b[...,:1]-np.maximum(b[...,1:2],b[...,2:3])*1.5)*4,0,1);b=m*(1-np.maximum(h,red))+b*np.maximum(h,red);b=grade(b,1.,1.30,.0)
    c=detail(smoothq(b,6,.6,3,.10),b,.8);I=hx('12100f');S=spots(o,b,.21,.025,.20)*(1-o.hotm)*(1-.45*o.vm);c=over(c,I,S*.93);c=over(c,I,lines(o,1.2,.13,0,1.7)*.94);c=over(c,I,volink(o)*.75)
    e=dil(o.mene*(bl(S,3)>.55),2)*(o.men>-1);c=over(c,hx('dccba4'),e*.55);return vg(paper(c,'efdfba',.08),.2)
def r3(o):  # painted, overcast steel
    b=light(o,(1.05,1.16,1.30),(1.1,1.05,1.0),3.4,('3d5060','a9b2b2'),'8896a0',(.10,.5),150,ex=.95);hot(o);b=grade(b,1.02,1.22,-.01)
    dt=b.astype('f4');c=kuw(dt,5);c=kuw(c,4);c=detail(c,dt,.45);men=bl(o.men,1.5)[...,None]*(.75 if o.v=='eye' else .85);fine=detail(kuw(dt,2),dt,.7);c=c*(1-men)+fine*men
    h=lum(c)+N3*.03;e=cv2.Sobel(bl(h.astype('f4'),.9),5,1,1,ksize=3);c=np.clip(c*(1+np.clip(e*1.5,-.12,.12))[...,None],0,1);return vg(over(c,hx('1a1c22'),lines(o,.7,.3,0,1.3)*.7),.28)
def r4(o):  # last light, blue dusk
    b=light(o,(.20,.30,.50),(.30,.36,.55),5.2,('0c1626','5a4a52'),'2b3b52',(.16,.6),170,ex=1.2,cloud=.8);hot(o);b=grade(b,1.02,1.14,.0);c=detail(smoothq(b,8,.45),b,.7)
    I=hx('070a11');S=spots(o,b,.115,.03,.05)*(1-o.hotm)*(1-.6*o.vm);c=over(c,I,S*.85);c=over(c,I,lines(o,.9,.16,0,1.1)*.85);c=over(c,I,volink(o)*.5)
    e=dil(o.mene*(bl(S,3)>.5),2);c=over(c,hx('5f7f9c'),e*.6);return vg(c,.3)
Q=[r1,r2,r3,r4]
if __name__=='__main__':
    pick=[int(a) for a in sys.argv[2:]] or[1,2,3,4]
    for v in sys.argv[1].split(','):
        o=setup(v)
        for i in pick: im=np.clip(Q[i-1](o),0,1);cv2.imwrite(f'/opt/lead/comic/real{i}_{v}.png',(im[...,::-1]*255).astype('u1'));print(i,v,flush=True)
        cv2.imwrite(f'/tmp/r_{v}.jpg',np.vstack([np.hstack([cv2.resize(cv2.imread(f'/opt/lead/comic/real{i}_{v}.png'),(960,540),interpolation=3) for i in q]) for q in((1,2),(3,4))]))

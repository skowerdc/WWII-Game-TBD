import cv2,numpy as np,json,sys
from PIL import Image,ImageDraw,ImageFont
def _w(n):
    f=getattr(cv2,n)
    def g(a,*k,**q): return f(a.astype('f4') if getattr(a,'dtype',None)==np.float64 else a,*k,**q)
    setattr(cv2,n,g)
for _n in('GaussianBlur','Sobel','Laplacian','bilateralFilter','cvtColor','blur','remap','dilate','erode','morphologyEx','warpAffine'): _w(_n)
W,H=1920,1080;F='/opt/lead/fonts/'
hx=lambda h:np.array([int(h[i:i+2],16)/255 for i in(0,2,4)],'f4')
yy,xx=np.mgrid[:H,:W].astype('f4')
def nz(n,oct=4,seed=0):
    r=np.random.RandomState(seed);a=np.zeros((H,W),'f4')
    for k in range(oct): a+=cv2.resize(r.rand(int(H/n*2**k)+3,int(W/n*2**k)+3).astype('f4'),(W,H),interpolation=cv2.INTER_CUBIC)/2**k
    return (a-a.mean())/a.std()
N8,N30,N120,N3=nz(8,2,1),nz(30,3,2),nz(120,4,3),nz(3,1,4)
sm=lambda a,b,x:np.clip((x-a)/(b-a),0,1)**2*(3-2*np.clip((x-a)/(b-a),0,1))
bl=lambda a,s:cv2.GaussianBlur(a,(0,0),s)
def over(o,c,m): m=np.clip(m,0,1);return o*(1-m[...,None])+np.asarray(c,'f4')*m[...,None]
def dil(m,k): return cv2.dilate(m.astype('f4'),cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(k,k)))
class V: pass
def load(v):
    o=V();rd=lambda k:cv2.imread(f'/tmp/layers/{v}_{k}.png')[...,::-1].astype('f4')/255
    o.v=v;o.C=rd('flat');lit=rd('lit');o.id=rd('id');d=cv2.imread(f'/tmp/layers/{v}_depth.png')[...,::-1].astype('f4')
    q=d[...,0]+d[...,1]/255
    for _ in range(3): md=cv2.medianBlur(q.astype('f4'),5);q=np.where(np.abs(q-md)>.45,np.where(np.abs(q-md)<1.2,q-np.round(q-md),q),q)
    q=q.astype('f4');raw=np.exp(q/255*np.log(6000.))/10;o.sky=(raw>420).astype('f4');o.Z=np.where(o.sky>.5,6000,raw).astype('f4')
    r=(o.id[...,0]>.97);g=o.id[...,1]*255;o.us=(r&(g<90)).astype('f4');o.de=(r&(g>=90)).astype('f4');o.men=np.maximum(o.us,o.de)
    ll=lit@np.array([.3,.59,.11],'f4');green=((o.C[...,1]>o.C[...,0]*1.04)&(o.men<.5)&(o.sky<.5))
    o.leaf=cv2.morphologyEx(green.astype('f4'),cv2.MORPH_CLOSE,np.ones((5,5)))
    white=ll/ .82; tex=ll/(o.C@np.array([.3,.59,.11],'f4')+.05)/1.35
    isw=(np.abs(lit[...,0]-lit[...,2]*1.2)<.12)&(lit.max(-1)>0); same=(np.abs(lit-o.C).sum(-1)<.10)
    o.L=np.where(o.leaf>.5,np.clip(tex,0,1),np.clip(white,0,1));o.L=np.where(o.sky>.5,1,o.L)
    # edges
    lz=np.log(o.Z);sil=np.zeros((H,W),'f4');cr=np.zeros((H,W),'f4')
    bz=bl(lz,.8);gx=cv2.Sobel(bz,5,1,0,ksize=3);gy=cv2.Sobel(bz,5,0,1,ksize=3)
    lap=np.abs(cv2.Laplacian(bz,5,ksize=3));o.crease=sm(.012,.035,lap)*(1-o.sky)
    gm=np.hypot(gx,gy);o.sil=sm(.25,.6,gm)
    e=np.zeros((H,W),'f4')
    for dx,dy in((1,0),(0,1)):
        M=np.float32([[1,0,dx],[0,1,dy]]);sh=cv2.warpAffine(o.id,M,(W,H),borderMode=1);e=np.maximum(e,(np.abs(sh-o.id).max(-1)>.06))
    sm_=(o.sky>.5)|(o.leaf>.5);e=e*(1-(cv2.erode(sm_.astype('f4'),np.ones((3,3)))));jump=dil((lap>.004)|(gm>.12),5);o.ide=(e*jump).astype('f4')
    me=np.zeros((H,W),'f4')
    for m in(o.us,o.de): me=np.maximum(me,cv2.morphologyEx(m,cv2.MORPH_GRADIENT,np.ones((3,3))))
    o.mene=me
    g=o.C@np.array([.3,.59,.11],'f4');o.g=g
    bh=lambda k:cv2.morphologyEx(g,cv2.MORPH_BLACKHAT,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(k,k)))
    o.tex=np.maximum(bh(7),bh(13))
    if v=='cmd':   # from above, cobbles become a quiet tone instead of a thousand lines
        sat=o.C.max(-1)-o.C.min(-1);gr=((o.men<.5)&(o.leaf<.5)&(sat<.17)&(o.Z>1)).astype('f4');idg=(np.abs(o.id-cv2.medianBlur(o.id.astype('f4'),5)).max(-1)<.02);flat=cv2.morphologyEx((o.tex>.03).astype('f4'),cv2.MORPH_CLOSE,np.ones((9,9)))
        big=bl(gr*(1-dil(o.sil,9)),6)>.8;q=(cv2.erode(big.astype('f4'),np.ones((9,9)))>.5)&(o.L>-1);o.ground=bl(q.astype('f4'),3)
        c2=cv2.bilateralFilter(bl(o.C,7),9,.08,9);o.C=o.C*(1-o.ground[...,None]*.88)+c2*o.ground[...,None]*.88;o.tex=o.tex*(1-o.ground)+o.ground*o.tex*(N120>1.1)*.8
        h=cv2.cvtColor(o.C.astype('f4'),cv2.COLOR_RGB2HSV);w=((h[...,0]>18)&(h[...,0]<48)&(o.men<.5));h[...,1]=np.where(w,np.minimum(h[...,1],.30),h[...,1]);o.C=cv2.cvtColor(h,cv2.COLOR_HSV2RGB)
    o.js=json.load(open(f'/tmp/layers/{v}.json'));return o
def warp(a,amp=1.3,seed=0):
    s=1.0 if seed==0 else -1.0
    return cv2.remap(a,xx+N30*amp*s,yy+N120*amp,cv2.INTER_LINEAR,borderMode=1)
def ink(o,w=1.0,tex=.12,far=60,wob=1.2,dry=0,creases=1):
    """returns 0..1 ink. w = line weight"""
    near=np.clip(6/np.maximum(o.Z,2),.18,1) if o.v=='eye' else np.full((H,W),.45,'f4')
    big=np.maximum(np.maximum(o.sil,o.ide),o.mene)
    a=np.zeros((H,W),'f4')
    for k,lo in((3,.0),(5,.34),(7,.6),(9,.9)):
        k2=max(1,int(round(k*w)));k2+=1-k2%2
        a=np.maximum(a,dil(big>.5,k2)*(near*(1+.35*N120*.4)>=lo))
    c=(o.crease>.45).astype('f4');c=dil(c,3) if w>1.2 else c
    a=np.maximum(a,c*creases*(o.Z<far))
    t=sm(tex,tex*1.7,o.tex)*(o.Z<far*.8)*(1-.7*o.leaf);a=np.maximum(a,t)
    a=warp(bl(a,.7),wob);a=sm(.28,.62,a)
    if dry: a*=sm(-1.9,-.9+dry*.4,N3+.8*N8)
    a*=np.clip(1.5-o.Z/(far*3.2),.25,1);return a*(1-o.sky*.0)
def shadow(o,th=.5,soft=.02,rag=.0,men=.55):
    s=1-sm(th-soft,th+soft,bl(o.L,1.0)+rag*(N8*.06+N3*.05));far=sm(4,8,o.Z) if o.v=='eye' else 1.0
    return s*(1-o.men*far*(1-men))
def halo(o,w=5): return np.clip(dil(o.men,w)-dil(o.men,1),0,1)*(sm(3.5,6,o.Z) if o.v=='eye' else 1)
def flatc(o,s=1.3,v=1.55,k=11):
    c=o.C
    for _ in range(3): c=cv2.bilateralFilter(c,k,.10,7)
    h=cv2.cvtColor(np.clip(c*v,0,1),cv2.COLOR_RGB2HSV);h[...,1]=np.clip(h[...,1]*s,0,1);return cv2.cvtColor(h,cv2.COLOR_HSV2RGB)
def quant(c,n):
    h=cv2.cvtColor(np.clip(c,0,1),cv2.COLOR_RGB2HSV);v=h[...,2]*n;h[...,2]=(np.floor(v)+sm(.42,.58,v%1))/n;return cv2.cvtColor(h,cv2.COLOR_HSV2RGB)
def lum(c):return c@np.array([.3,.59,.11],'f4')
def hatch(ang,sp,wd,wob=1.6):
    a=np.deg2rad(ang);u=(xx*np.cos(a)+yy*np.sin(a))+N30*wob+N120*wob*1.5;t=np.abs((u/sp)%1-.5)*2;return sm(1-wd-.18,1-wd+.18,t)
def dots(ang,sp,val):
    a=np.deg2rad(ang);u=(xx*np.cos(a)+yy*np.sin(a))/sp;w=(-xx*np.sin(a)+yy*np.cos(a))/sp;d=np.hypot(u%1-.5,w%1-.5);r=np.sqrt(np.clip(val,0,1))*.70;return sm(-.07,.07,r-d)
# ---- drawn effects: every blob is (mask, ink, core)
def blobs(bs,seed,soft=1.):
    m=np.zeros((H,W),'f4');ln=m.copy();sh=m.copy();wv=N30*.55+N120*.5+N8*.12
    for x,y,q in bs:
        d=np.hypot(xx-x,(yy-y)*1.08)+wv*q*.11;b=d<q;ln=np.where(b,0,ln);sh=np.where(b,0,sh);m=np.maximum(m,b)
        an=np.arctan2(yy-y,xx-x);wt=np.clip(.55+.75*np.cos(an-1.0),.0,1)          # line swells on the shadow side, breaks on the lit side
        ln=np.maximum(ln,(np.abs(d-q)<np.maximum(.2,q*.05)*wt*1.3)&(wt>.22));sh=np.where(b&(((xx-x)*.55+(yy-y)*.85+wv*q*.12)>q*.30),1,sh)
    ed=dil(m,5)-cv2.erode(m,np.ones((3,3)));return m,np.maximum(ln,ed>.5).astype('f4'),sh*m
def cloud(cx,cy,r,seed,squash=1.,n=17):
    R=np.random.RandomState(seed);bs=[(cx+R.normal(0,.5)*r,cy+R.normal(0,.42)*r*squash,r*R.uniform(.22,.55)) for _ in range(n+8)];bs.sort(key=lambda b:b[1]);return blobs(bs,seed)
def plume(x,y,top,r0,r1,wind,seed,n=34):
    R=np.random.RandomState(seed);bs=[]
    for i in range(n):
        t=(i/(n-1));w=r0+(r1-r0)*t**.8;bs.append((x+wind*t**1.4+R.normal(0,.55)*w,y+(top-y)*t+R.normal(0,.25)*w,w*R.uniform(.45,.95)))
    return blobs(bs[::-1],seed)
def burst(cx,cy,r,seed,n=17,inner=.45):
    R=np.random.RandomState(seed);a=np.sort(np.linspace(0,2*np.pi,2*n,endpoint=False)+R.normal(0,.05,2*n));p=[(cx+np.cos(t)*r*(R.uniform(.75,1.2) if i%2==0 else inner*R.uniform(.85,1.1)),cy+np.sin(t)*r*(R.uniform(.75,1.2) if i%2==0 else inner)) for i,t in enumerate(a)]
    m=np.zeros((H,W),'u1');cv2.fillPoly(m,[np.int32(np.array(p)*16)],255,cv2.LINE_AA,4);return m.astype('f4')/255
def fx(o):
    if hasattr(o,'fx'):return o.fx
    f={};j=o.js;px=lambda k:(j[k][0]*W,j[k][1]*H,j[k][2])
    occ=lambda z:(o.Z>z).astype('f4')
    if o.v=='eye':
        bx,by,bz=1290,430,20.
        f['smoke']=[tuple(q*occ(60) for q in plume(720,450,-120,26,150,150,3)),tuple(q*occ(80) for q in plume(1010,455,120,12,60,90,4,22))]
        f['boom']=[burst(bx,by,290,2,19)*occ(bz),burst(bx,by,195,5,15)*occ(bz)];f['cloud']=tuple(q*occ(bz) for q in cloud(bx,by+30,120,8,.7,18))
    else:
        bx,by=1560,300;f['smoke']=[];f['boom']=[burst(bx,by,215,2,17),burst(bx,by,150,5,15)];f['cloud']=cloud(bx,by-6,105,8,.75,16)
    fl=np.zeros((H,W),'f4');fc=fl.copy();tr=fl.copy()
    ms=[k for k in j if k[0]=='m' and k[1] in'01' and (20 if o.v=='cmd' else 4.5)<j[k][2]<60]
    for i,k in enumerate(ms):
        x,y,z=px(k)
        if not(0<x<W and 0<y<H) or i%3==2: continue
        r=(np.clip(420/z,20,120) if o.v=='eye' else 34);fl=np.maximum(fl,burst(x,y,r,i+20,7,.3)*occ(z-.4));fc=np.maximum(fc,burst(x,y,r*.55,i+40,7,.35)*occ(z-.4))
        us=k[1]=='0';t=[q for q in j if q.startswith('h1' if us else 'h0') and 0<j[q][2]<60];
        if t:
            tx,ty,tz=px(t[i%len(t)]);im=np.zeros((H,W),'u1');a=np.array([x,y]);b=np.array([np.clip(tx,-400,W+400),np.clip(ty,-200,H+200)]);
            for s0,s1 in((.16,.34),(.48,.72)): p0,p1=a+(b-a)*s0,a+(b-a)*s1;cv2.line(im,tuple(int(q*16) for q in p0),tuple(int(q*16) for q in p1),255,3 if o.v=='eye' else 2,cv2.LINE_AA,4)
            tr=np.maximum(tr,im/255.*(occ(4) if o.v=='eye' else 1))
    f['fl'],f['fc'],f['tr']=fl,fc,tr;o.fx=f;return f
def text(img,s,xy,size,font='bangers',fill='ffffff',stroke='000000',sw=6,rot=0,anchor='mm'):
    f=ImageFont.truetype(F+font+'.ttf',size);L=Image.new('RGBA',(W,H));d=ImageDraw.Draw(L);b=d.textbbox((0,0),s,font=f,stroke_width=sw,anchor='lt');t=Image.new('RGBA',(b[2]-b[0]+40,b[3]-b[1]+40));ImageDraw.Draw(t).text((20-b[0],20-b[1]),s,font=f,fill='#'+fill,stroke_width=sw,stroke_fill='#'+stroke,anchor='lt')
    if rot:t=t.rotate(rot,expand=True,resample=Image.BICUBIC)
    x,y=xy;L.paste(t,(int(x-t.width/2) if anchor=='mm' else int(x)-20,int(y-t.height/2) if anchor=='mm' else int(y)-20));a=np.asarray(L).astype('f4')/255;return img*(1-a[...,3:])+a[...,:3]*a[...,3:]
def caption(img,s,x=46,y=40,size=34,font='comic-neue',bg='f6e27a',fg='141414',bd='141414'):
    f=ImageFont.truetype(F+font+'.ttf',size);b=f.getbbox(s);w,h=b[2]-b[0]+36,size+26;i=Image.fromarray((np.clip(img,0,1)*255).astype('u1'));d=ImageDraw.Draw(i);d.rectangle((x,y,x+w,y+h),fill='#'+bg,outline='#'+bd,width=4);d.text((x+18-b[0],y+h/2),s,font=f,fill='#'+fg,anchor='lm');return np.asarray(i).astype('f4')/255
def paper(o,c='efe3c4',amt=.05): return o*(hx(c)*.35+.65)*(1+N3[...,None]*amt*.4+N120[...,None]*amt*.4)
def skyg(a,b,p=1.): t=np.clip(yy/(H*.5),0,1)[...,None]**p;return hx(a)*(1-t)+hx(b)*t
def fxcol(img,o,k,smoke=('8a8f94','5c6166'),boom=('f2622e','ffd23f','fff6cf'),cl=('e8b25a','a8683a'),line=1.,tr='fff2b0',edge=5):
    f=fx(o)
    for m,l,s in f['smoke']: img=over(img,hx(smoke[0]),m);img=over(img,hx(smoke[1]),s);img=over(img,k,l*line)
    b0,b1=f['boom'];img=over(img,k,dil(b0,edge)*line);img=over(img,hx(boom[0]),b0);img=over(img,k,(dil(b1,3)-b1)*line);img=over(img,hx(boom[1]),b1)
    m,l,s=f['cloud'];img=over(img,hx(cl[0]),m);img=over(img,hx(cl[1]),s);img=over(img,k,l*line)
    img=over(img,hx(tr),f['tr']);img=over(img,k,(dil(f['fl'],edge)-f['fl'])*line);img=over(img,hx(boom[1]),f['fl']);img=over(img,hx(boom[2]),f['fc']);return img

import run
from run import *
P=hx('f4eedd');B=hx('0c0c10');RED=hx('c8161d')
def redmen(b,o,a=.92,c='c8161d',th=.4,w=1.):   # enemies: red with their own ink kept
    l=np.clip(.55+lum(flatc(o,1,1.5))*1.0,0,1.15)[...,None]
    return b*(1-(o.de*(ink(o,w,.13)<th)*a)[...,None])+np.clip(hx(c)*l,0,1)*(o.de*(ink(o,w,.13)<th)*a)[...,None]
def blast(o):
    f=fx(o);d=np.hypot(xx-(1290 if o.v=='eye' else 1560),(yy-(430 if o.v=='eye' else 300))*1.15);return np.clip(1-d/(900 if o.v=='eye' else 760),0,1)
def men2(b,o,us,de,a=.75,k=None):  # clear team colour with ink kept
    l=np.clip(.45+lum(flatc(o,1,1.5))*1.3,0,1.35)[...,None];q=(ink(o,.8,.16)<.4)*(sm(3.5,6,o.Z) if o.v=='eye' else 1)
    for m,c in((o.us,us),(o.de,de)): w=(m*q*a)[...,None];b=b*(1-w)+np.clip(hx(c)*l,0,1)*w
    return b
def tone(b,o,s,mul):  # pull ground/walls towards a cooler, quieter colour
    m=((1-o.men)*(1-o.sky))[...,None];l=lum(b)[...,None];return b*(1-m)+np.clip((l+(b-l)*s)*np.array(mul,'f4'),0,1)*m
def calm(b,o,c,a=.75): return over(b,hx(c),o.ground*a*(o.L>.5)) if o.v=='cmd' else b
def streak(ang,ln,seed): 
    a=np.deg2rad(ang);u=xx*np.cos(a)+yy*np.sin(a);w=-xx*np.sin(a)+yy*np.cos(a);R=np.random.RandomState(seed).rand(400,400).astype('f4')
    q=cv2.remap(R,((u/ln)%398).astype('f4'),((w/9+N120*1.2)%398).astype('f4'),cv2.INTER_CUBIC);return (q-.5)*2
def drybrush(o): return sm(-.2,.7,N8*.6+hatch(35,9,.5)*2.0+N3*.35-.2)
def pen(o,t,sp=5.8,ths=((48,.34),(-42,.52),(8,.68)),wob=1.):
    p=np.zeros((H,W),'f4')
    for an,th in ths: p=np.maximum(p,hatch(an,sp,np.clip((t-th)*2.2,0,.6),wob)*(t>th))
    return p
def cine(o,s=1.15,v=1.3,sky=('27495c','f3a35a'),fog='d98a52',th=.42,rag=.4,n=5):
    b=team(quant(flatc(o,s,v),n),o);S=shadow(o,th,.03,rag)*(1-o.sky);w=np.array([1.28,1.02,.70],'f4');c=np.array([.26,.40,.60],'f4')
    b=b*(w*(1-S[...,None])+c*S[...,None]);b=np.where(o.sky[...,None]>.5,skyg(*sky,1.5)+N120[...,None]*.03,b)
    if o.v=='eye': fo=np.clip((o.Z-10)/75,0,.72)*(1-o.sky);b=b*(1-fo[...,None])+hx(fog)*fo[...,None]
    return b,S
def glow(b,o,a=.55,r=60,c='ff7a2a'):
    f=fx(o);return b+bl(f['boom'][0],r)[...,None]*hx(c)*a+bl(f['fl'],14)[...,None]*hx('ffb050')*.6
def vig(b,a=.4): return b*(1-a*np.clip(np.hypot((xx-W/2)/W*1.4,(yy-H/2)/H*1.3)-.4,0,1))[...,None]
def white_edges(b,o,bk,S,c,w=.8): return over(b,c,np.maximum(ink(o,w,.2,wob=1.2)*S*(1-o.sky)*.95,dil(o.mene*(bl(bk,3)>.6),3)*.95))
def A(o):  # 7+8 : black world, only firelight carries colour
    S=shadow(o,.5,.015,.6);g=lum(flatc(o,1,1.5));bk=np.maximum(S,g<.18)*(1-o.sky);bk=np.maximum(bk,ink(o,1.2,.13,wob=1.4)*(1-S))
    L=blast(o);t=np.floor((L**.8+N30*.02)*5)/4;t=np.clip(t,0,1)
    hot=np.where((t<.3)[...,None],hx('53687a'),np.where((t<.55)[...,None],hx('c2703a'),np.where((t<.8)[...,None],hx('f0953f'),hx('ffc262'))))
    b=hot*(.62+.5*quant(np.repeat(g[...,None],3,2),4)[...,:1]);b=np.where(o.us[...,None]*(g[...,None]>0)>.5,b*.45+team(flatc(o,1.2,1.6),o)*.6,b)
    L=L+N120*.02+N30*.022+N8*.006;sk=np.where((L>.62)[...,None],hx('a83a1c'),np.where((L>.40)[...,None],hx('4a2224'),hx('10151d')));b=np.where(o.sky[...,None]>.5,sk,b);b=over(b,B,bk);b=white_edges(b,o,bk,S,hx('7f9fb4'))
    b=redmen(b,o,.95,'d8261f');b=over(b,hx('ffe0b0'),halo(o,4)*.7*(1-o.sky));b=fxcol(b,o,B,smoke=('1a222c','0c0c10'),boom=('ff5a1f','ffc53a','fffbe0'),cl=('5a2418','1a0d0e'))
    for m,l,s in fx(o)['smoke']: b=over(b,hx('6b7f8f'),l*.8)
    b=over(b,hx('ffb45a'),fx(o)['cloud'][1]*.7);return glow(b,o,.35)
def Bm(o):  # 2+7 : rough brush, cinematic colour
    b,S=cine(o,1.2,1.35,rag=1.6,n=4);b=calm(b,o,'a8743f');b=men2(b,o,'93a04a','6f97b8',.7);dr=drybrush(o);I=hx('0d1016')
    b=over(b,I,S*np.where(o.men>.5,np.where(o.Z<5,.55,.25) if o.v=='eye' else .25,.30+.45*dr)*(np.clip(1.25-o.Z/90,.3,1) if o.v=='eye' else .9));b=over(b,hx('ffc985'),halo(o,5)*.65*(1-o.sky))
    k=ink(o,1.6,.10,wob=2.2,dry=.55);b=fxcol(b,o,I,smoke=('2f3c47','141a21'),boom=('ff5a1f','ffc53a','fffbe0'),cl=('8a4226','331a18'),edge=9)
    b=over(b,I,np.maximum(k,(N8>2.75)*(np.hypot(xx-1400,yy-450)<560)*.9)*(1-np.maximum(fx(o)['boom'][0],fx(o)['fl'])*.8));b=glow(b,o,.5);b=over(b,hx('ffd9a0'),o.men*sm(.75,.95,o.L)*.3);b=b+((N8>2.6)*(yy>200))[...,None]*hx('ff9a40')*.8;return vig(paper(b,'f0dcb8',.05))
def Cm(o):  # 4+7 : pen hatching carries the shade, colour washed underneath
    b,S=cine(o,1.05,1.65,sky=('47707f','f6b873'),fog='d5c3a4',rag=.2);b=tone(b,o,.42,(.90,1.0,1.04));b=b*.80+hx('dfe0d2')*.20;b=calm(b,o,'c2c1ad',.7);b=np.where(o.sky[...,None]>.5,skyg('6f8d97','e9d3ae',1.3),b);b=men2(b,o,'8a9a55','5f8fc0',.85);I=hx('17161f');g=lum(flatc(o,1,1.45,7));L=.45+.62*bl(o.L,1);t=1-np.clip(g*L,0,1)
    if o.v=='eye': t=t-np.clip((o.Z-14)/160,0,.22)
    if o.v=='cmd': t=t-o.ground*.10
    p=pen(o,t-o.men*.12,6.2,((48,.42),(-42,.60),(8,.76)))*(1-o.sky);b=over(b,I,p*.85);b=over(b,I,hatch(86,9,np.clip(.40-yy/1100,0,.4),.7)*o.sky*.5)
    b=over(b,hx('ffe2ae'),halo(o,5)*.8*(1-o.sky));b=over(b,I,ink(o,1.05,.10,wob=1.));b=fxcol(b,o,I,smoke=('5a6b75','2c3842'),boom=('f8622a','ffc94a','fffbe0'),cl=('b06238','5a2c20'));f=fx(o)
    for m,l,s in f['smoke']+[f['cloud']]: b=over(b,I,np.maximum(s*hatch(48,6.2,.5,1),m*hatch(48,6.2,.2,1))*.8)
    return vig(paper(glow(b,o,.38),'ece2c8',.07),.25)
def D(o):  # 4+8 : engraved plate with solid black and red
    g=lum(flatc(o,1,1.5,7));S=shadow(o,.46,.02,.4)*(1-o.sky);near=(o.Z<26) if o.v=='eye' else 1.;t=1-np.clip(g*(.5+.55*bl(o.L,1)),0,1)
    if o.v=='eye': t=t-np.clip((o.Z-14)/140,0,.2)
    b=np.ones((H,W,3),'f4')*hx('efe5cc');p=pen(o,t,6.,((48,.36),(-42,.54),(8,.70)))*(1-o.sky);solid=np.maximum(S*near*sm(.42,.6,t),(t>.88))*(1-o.sky)
    b=over(b,B,p*.95);b=over(b,B,solid);b=over(b,B,o.sky*np.maximum(hatch(4,7.5,np.clip(1.02-yy/430,.0,1),2.4),(yy<70+N120*14)))
    b=over(b,hx('efe5cc'),halo(o,9)*.95);b=over(b,B,ink(o,1.05,.10,wob=1.)*(1-solid));b=white_edges(b,o,solid,solid,hx('efe5cc'),.7);b=redmen(b,o,.92,'b81a1c')
    b=fxcol(b,o,B,smoke=('d8ccb0','0c0c10'),boom=('c8161d','efe5cc','ffffff'),cl=('efe5cc','0c0c10'),tr='fffdf4');f=fx(o)
    for m,l,s in f['smoke']+[f['cloud']]: b=over(b,hx('efe5cc'),s*hatch(48,6.,.42,1));b=over(b,B,np.maximum(l,m*(1-s)*hatch(48,6.,.26,1)))
    return paper(b,'ead9b4',.07)
def Em(o):  # 2+8 : brush black on two dusty tones, red
    S=shadow(o,.48,.02,1.8)*(1-o.sky);g=lum(flatc(o,1,1.5));dr=drybrush(o);b=np.where((g<.48)[...,None],hx('b39d74'),np.where((g<.70)[...,None],hx('d6c194'),hx('efe2c0')))
    b=np.where(o.us[...,None]>.5,np.where((g<.42)[...,None],hx('6d7444'),hx('9aa262')),b);b=np.where(o.leaf[...,None]*(1-o.men[...,None])>.5,np.where((g<.5)[...,None],hx('6f7150'),hx('9c9a6c')),b)
    b=np.where(o.sky[...,None]>.5,hx('d9b878')*np.ones_like(b),b);sw=sm(.15,.5,(1-yy/420)+N120*.22+streak(-14,190,5)*.75-.22)*o.sky;b=over(b,B,sw)
    far=np.clip(1.3-o.Z/110,.45,1) if o.v=='eye' else .95;bk=S*np.where(o.men>.5,1,.72+.28*dr)*far;b=over(b,B,bk);b=over(b,hx('efe2c0'),halo(o,6)*.85*(1-o.sky))
    b=over(b,B,ink(o,1.65,.11,wob=2.2,dry=.5)*(1-S*.6));b=white_edges(b,o,bk,S*(o.men>.5),hx('efe2c0'),.7);b=redmen(b,o,.94,'cf1f1c')
    b=fxcol(b,o,B,smoke=('2a2622','0c0c10'),boom=('d3161d','f6e7bd','ffffff'),cl=('1a1614','0c0c10'),edge=9,tr='fff6dc');f=fx(o)
    for m,l,s in f['smoke']+[f['cloud']]: b=over(b,hx('d9c79c'),l*sm(-1.2,.2,N3+N8*.8)*.85)
    b=over(b,B,(N8>2.7)*(np.hypot(xx-1400,yy-450)<620)*.9);return paper(b,'ecd9b0',.06)
def Fm(o):  # all four
    b,S=cine(o,.8,1.55,sky=('2b4450','e8a566'),fog='a58e80',rag=1.2,n=4);g=lum(flatc(o,1,1.45,7));t=1-np.clip(g*(.5+.55*bl(o.L,1)),0,1);I=hx('0c0e13');b=tone(b,o,.5,(.84,.94,1.08));b=calm(b,o,'8f979a',.7);b=np.where(o.sky[...,None]>.5,skyg('1b2b38','c9744a',2.0)+N120[...,None]*.03,b);L=(blast(o)**1.6*(1-o.sky)*(1-o.men))[...,None];b=b*(1+L*np.array([.75,.12,-.45],'f4'));b=men2(b,o,'8d9a52','c9281f',.6)
    if o.v=='eye': t=t-np.clip((o.Z-14)/120,0,.28)
    if o.v=='cmd': t=t-o.ground*.14
    b=over(b,I,pen(o,t,7.,((48,.46),(-42,.66)))*(1-o.sky)*(1-S)*.75);near=np.clip(1.35-o.Z/45,.15,1) if o.v=='eye' else .8;solid=S*near*(.75+.25*drybrush(o));b=over(b,I,solid)
    b=over(b,hx('ffdca6'),halo(o,5)*.75*(1-o.sky));b=over(b,I,ink(o,1.45,.12,wob=1.9,dry=.45)*(1-solid));b=white_edges(b,o,solid,solid,hx('8fa9b5'),.7);b=redmen(b,o,.8,'c9281f')
    b=fxcol(b,o,I,smoke=('33414b','10151b'),boom=('f2501e','ffc53a','fffbe0'),cl=('7a3a24','1c1012'),edge=7);f=fx(o)
    for m,l,s in f['smoke']+[f['cloud']]: b=over(b,I,(m*(1-s))*hatch(48,7,.28,1)*.8)
    b=b+((N8>2.65)*(yy>200))[...,None]*hx('ff9a40')*.7;return vig(paper(glow(b,o,.42),'f0dcb4',.05),.35)
M=dict(A=A,B=Bm,C=Cm,D=D,E=Em,F=Fm)
if __name__=='__main__':
    pick=sys.argv[1:] or list(M)
    for v in('eye','cmd'):
        o=load(v)
        for i in pick: im=np.clip(M[i](o),0,1);cv2.imwrite(f'/opt/lead/comic/mix{i}_{v}.png',(im[...,::-1]*255).astype('u1'));print(i,v,flush=True)

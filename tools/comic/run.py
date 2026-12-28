from styles import *
K=hx('15131a')
def team(b,o,us='6f8f3a',de='4f7fa6',a=.45):
    l=(lum(b)/ .45)[...,None];b=b*(1-o.us[...,None]*a)+np.clip(hx(us)*l,0,1)*o.us[...,None]*a;return b*(1-o.de[...,None]*a)+np.clip(hx(de)*l,0,1)*o.de[...,None]*a
def s1(o):  # four colour newsprint
    k=ink(o,1.0,.13);S=shadow(o,.42)*(1-o.sky);b=quant(flatc(o,1.75,1.75),3);b=team(b,o);b=np.where(o.sky[...,None]>.5,skyg('6fb7d9','f6e6b0'),b)
    b=over(b,hx('d8c79a'),(1-o.men)*(1-o.leaf)*(1-o.sky)*sm(.0,.12,.16-(b.max(-1)-b.min(-1)))*.75)
    b=over(b,b*np.array([.45,.5,.78],'f4'),S*.8);b=fxcol(b,o,K,smoke=('a8b2c4','6b7690'),boom=('e23b26','ffd21e','fff7c9'),cl=('f2a03a','cf5a2a'))
    c=1-np.clip(b,0,1);out=np.ones_like(b)
    for i,(an,col,off) in enumerate(((15,'00a0dc',(2,0)),(75,'e8308a',(-2,1)),(0,'ffe100',(0,-2)))):
        ch=np.roll(c[...,i],off,(1,0));d=dots(an,7.5,np.clip(ch*1.08,0,1));d=np.where(ch>.86,1,d);d=np.where(ch<.05,0,d);out*=1-(1-hx(col))*d[...,None]
    blk=sm(.80,.86,S*(1-lum(b)))*(1-o.sky);out=out*.72+b*.28;img=paper(out,'f2dfae',.07);k=np.maximum(k,blk*0);img=over(img,K,np.roll(k,1,1)*.95)
    img=text(img,'KA-BOOM!',(1330,250) if o.v=='eye' else (1540,190),150 if o.v=='eye' else 105,fill='ffe11e',stroke='15131a',sw=10,rot=8);return caption(img,'NORMANDY, 1944. THE VILLAGE MUST FALL!')
def s2(o):  # rough brush
    k=ink(o,1.55,.10,wob=2.2,dry=.55);S=shadow(o,.45,.03,1.6)*(1-o.sky);b=quant(flatc(o,1.05,1.35),4);b=team(b,o)
    b=np.where(o.sky[...,None]>.5,skyg('c98f56','edc98a')+(N120[...,None]*.025),b)
    b=b*np.array([1.06,.98,.84],'f4');dry=sm(-.2,.7,N8*.6+hatch(35,9,.5)*2.0+N3*.35-.2)
    b=over(b,K,S*np.where(o.men>.5,.93,.55+.35*dry)*np.clip(1.25-o.Z/90,.35,1)) if o.v=='eye' else over(b,K,S*(.62+.3*dry))
    b=over(b,hx('f0c98a'),halo(o,4)*.55*(1-o.sky));b=fxcol(b,o,K,smoke=('6d6258','3a332f'),boom=('d6482a','f5b63a','fff0c0'),cl=('8c5a38','3d2a22'),edge=9)
    spl=(N8>2.75)*(np.hypot(xx-1400,yy-450)<560);b=over(b,K,np.maximum(k,spl*.9));return paper(b,'ecd9b0',.06)
def s3(o):  # british pocket book
    S=shadow(o,.45,.02,.5)*(1-o.sky);g=lum(flatc(o,1,1.5));k=ink(o,.95,.095,wob=.9)
    h1=hatch(52,7,.42,.9);h2=hatch(-38,7,.40,.9);t=np.clip(1-g,0,1);d=S
    p=np.maximum(h1*(t+.35*d>.52),h2*(t+.35*d>.74));p=np.maximum(p,(d>.7)*(t>.42));p*=1-o.sky
    p=np.maximum(p,hatch(4,13,.16,2)*o.sky*(yy<300)*(N120>-.2))
    b=np.ones((H,W,3),'f4')*hx('f4efe2');b=over(b,K,p*np.clip(1.2-o.Z/200,.3,1));b=over(b,hx('f4efe2'),halo(o,9)*.95);b=over(b,K,k*(1-halo(o,9)*(1-dil(o.mene,3))));f=fx(o)
    b=fxcol(b,o,K,smoke=('f4efe2','15131a'),boom=('f4efe2','f4efe2','ffffff'),cl=('f4efe2','15131a'),tr='15131a',edge=5)
    for m,l,s in f['smoke']: b=over(b,hx('f4efe2'),s*(1-h1)*.9);b=over(b,K,l)
    b=over(b,hx('f4efe2'),f['cloud'][2]*(1-h1)*.9);b=over(b,K,f['cloud'][1]);b=over(b,hx('c22a22'),(f['boom'][0]-np.maximum(f['boom'][1],f['cloud'][0]))*(f['boom'][0]>.5))
    b=over(b,hx('c22a22'),o.de*(lum(b)>.5)*.8);return caption(paper(b,'efe8d2',.04),'"Keep moving! That village is ours!"',bg='ffffff')
def s4(o):  # dense pen engraving
    g=lum(flatc(o,1,1.45,7))*.85+.15*(o.g*1.7);L=.45+.62*bl(o.L,1);v=np.clip(g*L,0,1);v=np.where(o.sky>.5,.78+.2*yy/500+N120*.06,v);t=1-v
    vert=hatch(90,5.6,.5,1.0);p=np.zeros((H,W),'f4')
    for an,th in((48,.34),(-42,.50),(8,.64),(80,.76)): p=np.maximum(p,hatch(an,5.6,np.clip((t-th)*2.2,0,.62),1.1)*(t>th))
    p=np.maximum(p,(t>.86)*.96);b=np.ones((H,W,3),'f4')*hx('e9dcbd');k=ink(o,.95,.085,wob=1.0);b=over(b,hx('2a1d16'),np.maximum(p*.9,k));I=hx('2a1d16')
    b=fxcol(b,o,I,smoke=('b9a98a','4d3b2e'),boom=('e9dcbd','f6ecd2','ffffff'),cl=('cdbb98','5a4535'),tr='f8efd6')
    f=fx(o);m=np.maximum.reduce([q[0] for q in f['smoke']]+[f['cloud'][0]]) if f['smoke'] else f['cloud'][0];b=over(b,I,m*hatch(48,5.6,.36,1)*.8);b=over(b,hx('9a3324'),o.de*sm(.25,.6,lum(b))*.7);return paper(b,'e2d2ac',.09)
def s5(o):  # ink wash
    g=lum(flatc(o,1,1.5));S=shadow(o,.45,.10);w=np.clip(g+.08,0,1);w=(np.floor(w*5)+sm(.2,.8,(w*5)%1))/5
    w=np.where(o.sky>.5,.60+.36*np.clip(yy/430,0,1)+N120*.07,w);w=w*(1-S*.62*(1-o.sky));w+=N120*.045+N30*.022;ed=np.abs(cv2.Laplacian(bl(w,2),5,ksize=5));w-=np.clip(ed*.10,0,.12);w=np.clip(w,.03,1)
    if o.v=='eye': w=w+(.80-w)*np.clip((o.Z-9)/70,0,.62)*(1-o.sky)
    b=w[...,None]*hx('f3f0e8')+(1-w[...,None])*hx('1a1c22');k=ink(o,1.25,.12,wob=1.8,dry=.35);b=over(b,hx('101117'),k*.92)
    b=fxcol(b,o,hx('101117'),smoke=('5d6066','2a2c33'),boom=('cfcac0','f6f1e4','ffffff'),cl=('8b8a88','35363c'),line=.55,edge=3);f=fx(o)
    b=over(b,hx('e8862e'),bl(f['boom'][0],26)*.55);b=over(b,hx('ffd58a'),bl(f['fl'],9)*.7);b=over(b,hx('a8432e'),o.de*sm(.12,.5,lum(b))*.6);return paper(b,'f0ece0',.05)
def s6(o):  # clear line
    b=team(flatc(o,1.35,1.72,13),o,a=.3);b=flatc_(b);S=shadow(o,.45)*(1-o.sky)
    grd=(1-o.men)*(1-o.leaf)*(1-o.sky)*sm(0,.12,.17-(b.max(-1)-b.min(-1)));b=over(b,hx('e9d9b4'),grd*.8);b=np.where(o.sky[...,None]>.5,skyg('9fd3e8','eaf3ea'),b)
    b=over(b,b*np.array([.74,.78,.90],'f4'),S);k=ink(o,.62,.17,far=40,wob=.5);kk=dil((np.maximum(np.maximum(o.sil,o.ide),o.mene)>.5),3);k=np.maximum(k,sm(.3,.6,bl(kk,.7)));I=hx('1d1b22')
    b=over(b,I,k);b=fxcol(b,o,I,smoke=('c9ced2','a9b0b8'),boom=('f08a3c','ffe27a','fffbe6'),cl=('f3e6c8','dcc79c'),edge=3);return caption(b,'Meanwhile, in the square...',bg='fff3b8',size=32)
def flatc_(c):
    h=cv2.cvtColor(np.clip(c,0,1),cv2.COLOR_RGB2HSV);v=h[...,2]*4;h[...,2]=(np.floor(v)+sm(.45,.55,v%1))/4*.9+.1;return cv2.cvtColor(h,cv2.COLOR_HSV2RGB)
def s7(o):  # modern cinematic
    b=quant(flatc(o,1.15,1.3),5);b=team(b,o);S=shadow(o,.42,.03,.4)*(1-o.sky);warm=np.array([1.28,1.02,.70],'f4');cool=np.array([.26,.40,.60],'f4')
    b=b*(warm*(1-S[...,None])+cool*S[...,None]);b=np.where(o.sky[...,None]>.5,skyg('27495c','f3a35a',1.5)+N120[...,None]*.03,b)
    if o.v=='eye': fo=np.clip((o.Z-10)/75,0,.72)*(1-o.sky);b=b*(1-fo[...,None])+hx('d98a52')*fo[...,None]
    k=ink(o,1.3,.12,wob=1.2);b=over(b,hx('0d1118'),k*.96);b=over(b,hx('0d1118'),S*o.men*.45);b=over(b,hx('f0c98a'),halo(o,4)*.55*(1-o.sky));b=fxcol(b,o,hx('0d1118'),smoke=('2c3b48','15202a'),boom=('ff5a1f','ffc53a','fffbe0'),cl=('7a3a26','33191a'),line=.8)
    f=fx(o);b=b+bl(f['boom'][0],60)[...,None]*hx('ff7a2a')*.55+bl(f['fl'],14)[...,None]*hx('ffb050')*.6;rim=o.men*sm(.75,.95,o.L);b=over(b,hx('ffd9a0'),rim*.42);b=b+((N8>2.6)*(yy>200))[...,None]*hx('ff9a40')*.8
    vg=1-.45*np.clip(np.hypot((xx-W/2)/W*1.4,(yy-H/2)/H*1.3)-.4,0,1);return b*vg[...,None]
def s8(o):  # noir
    S=shadow(o,.5,.015,.6);g=lum(flatc(o,1,1.5));bk=np.where(o.sky>.5,0,np.maximum(S,(g<.20)));bk=np.maximum(bk,ink(o,1.2,.13,wob=1.4)*(1-S));wl=ink(o,.8,.2,wob=1.2)*S*(1-o.sky)
    b=np.ones((H,W,3),'f4')*hx('f6f3ea');b=over(b,hx('0c0c0f'),np.maximum(bk,o.sky));b=over(b,hx('f6f3ea'),np.maximum(wl*.95,dil(o.mene*(bl(bk,3)>.6),3)*.95))
    b=over(b,hx('c8161d'),o.de*(ink(o,1,.13)<.4)*.95);f=fx(o);b=over(b,hx('c8161d'),o.sky*sm(520,250,np.hypot(xx-1180,(yy-520)*1.0)) if o.v=='eye' else 0*o.sky)
    b=fxcol(b,o,hx('0c0c0f'),smoke=('0c0c0f','0c0c0f'),boom=('d3161d','f6f3ea','ffffff'),cl=('0c0c0f','2a0d10'),line=1,tr='f6f3ea')
    for m,l,s in f['smoke']+[f['cloud']]: b=over(b,hx('f6f3ea'),l*.8)
    arm=o.de*(g>.3)*0;b=over(b,hx('d3161d'),(o.C[...,0]>o.C[...,1]*1.9)*(o.C[...,0]>.3)*o.men);return b
def kuw(c,r):
    k=2*r+1;best=None;bv=None
    g=lum(c)
    for dx,dy in((-r,-r),(0,-r),(-r,0),(0,0)):
        an=(-dx if dx else 0,-dy if dy else 0);mn=cv2.blur(c,(r+1,r+1),anchor=(r if dx else 0,r if dy else 0),borderType=1);m1=cv2.blur(g,(r+1,r+1),anchor=(r if dx else 0,r if dy else 0),borderType=1);v=cv2.blur(g*g,(r+1,r+1),anchor=(r if dx else 0,r if dy else 0),borderType=1)-m1*m1
        if best is None:best,bv=mn,v
        else: w=(v<bv);best=np.where(w[...,None],mn,best);bv=np.where(w,v,bv)
    return best
def s9(o):  # painted cover
    c=team(flatc(o,1.45,1.5,7),o);S=shadow(o,.42,.16)*(1-o.sky);warm=np.array([1.25,1.04,.76],'f4');cool=np.array([.42,.44,.66],'f4');c=c*(warm*(1-S[...,None])+cool*S[...,None])
    c=np.where(o.sky[...,None]>.5,skyg('3f7f94','f7c766',.9)+(N120*.05+N30*.03)[...,None]*np.array([1,.8,.5],'f4'),c)
    if o.v=='eye': fo=np.clip((o.Z-12)/90,0,.55)*(1-o.sky);c=c*(1-fo[...,None])+hx('e6b070')*fo[...,None]
    c=fxcol(np.clip(c,0,1),o,hx('5a2a1c'),smoke=('7a6e72','4a4148'),boom=('ee5a22','ffc83c','fffbe2'),cl=('b5562c','6b2f22'),line=.35,edge=3);f=fx(o);c=c+bl(f['boom'][0],50)[...,None]*hx('ff8a30')*.4
    c=np.clip(c,0,1).astype('f4');c=kuw(c,9);c=kuw(c,6);c=kuw(c,4);h=lum(c)+N3*.028+hatch(28,6,.5,3)*.02;e=cv2.Sobel(bl(h.astype('f4'),.9),5,1,1,ksize=3);c=c*(1+np.clip(e*1.3,-.13,.13))[...,None]
    d=over(c,hx('2a1712'),ink(o,.8,.3,wob=2.4,dry=.2,creases=.4)*.55);return d
def s10(o):  # manga
    g=lum(flatc(o,1,1.6));S=shadow(o,.45,.015,.3)*(1-o.sky);P=hx('faf9f6');I=hx('111114');b=np.ones((H,W,3),'f4')*P;ty=np.clip(1-g,0,1)*(1-o.sky)
    b=over(b,I,dots(45,6.5,.16+.0*g)*(ty>.45)*.9);b=over(b,I,dots(45,6.5,np.full_like(g,.42))*S*(o.men<.5)*.95);b=over(b,I,dots(45,6.5,np.full_like(g,.30))*o.us*(ty>.35)*(1-S));b=over(b,I,dots(45,6.5,np.full_like(g,.62))*o.de*(1-S)*(ty>.3))
    b=over(b,I,S*o.men*np.where(o.Z<5,.97,1.0)*(S>.7) if o.v=='eye' else S*o.men*.8);b=over(b,P,halo(o,7)*.95);b=over(b,I,dots(45,6.5,np.clip(.55-yy/700,0,1))*o.sky);k=ink(o,1.0,.16,far=45,wob=.7);b=over(b,I,k)
    cx,cy=(1050,520) if o.v=='eye' else (900,480);an=np.arctan2(yy-cy,xx-cx);r=np.hypot((xx-cx)/W,(yy-cy)/H*.9);R=np.random.RandomState(3);tab=R.rand(1400).astype('f4');q=tab[((an+np.pi)/(2*np.pi)*1399).astype(int)];sp=(r>.42+q*.30)*(q>.52)
    if o.v=='eye': b=over(b,I,sp*(1-o.men)*.95)
    b=fxcol(b,o,I,smoke=('faf9f6','c9c9cc'),boom=('111114','faf9f6','ffffff'),cl=('faf9f6','a9a9ae'),tr='faf9f6',edge=4)
    b=text(b,'DOOOM',(1330,220) if o.v=='eye' else (1540,190),190 if o.v=='eye' else 120,fill='faf9f6',stroke='111114',sw=12,rot=-9);return b
S=[s1,s2,s3,s4,s5,s6,s7,s8,s9,s10]
if __name__=='__main__':
    pick=[int(a) for a in sys.argv[1:]] or range(1,11)
    for v in('eye','cmd'):
        o=load(v)
        for i in pick: im=np.clip(S[i-1](o),0,1);cv2.imwrite(f'/opt/lead/comic/{i:02d}_{v}.png',(im[...,::-1]*255).astype('u1'));print(i,v,flush=True)

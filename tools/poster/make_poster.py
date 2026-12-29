"""The start screen: a 1940s style recruiting poster. girl.svg is drawn by hand, men/ are cut-outs of the game's own soldiers (tests/poster_men.tscn)."""
import cairosvg,cv2,numpy as np,os
from PIL import Image,ImageDraw,ImageFont
D=os.path.dirname(os.path.abspath(__file__));W,H=2560,1440;F=os.environ.get('POSTER_FONTS','/opt/lead/fonts/')
hx=lambda h:np.array([int(h[i:i+2],16)/255 for i in(0,2,4)],'f4');rs=np.random.RandomState(3)
yy,xx=np.mgrid[:H,:W].astype('f4')
def nz(c,o,s):
    r=np.random.RandomState(s);a=np.zeros((H,W),'f4')
    for k in range(o): a+=cv2.resize(r.rand(int(H/c*2**k)+3,int(W/c*2**k)+3).astype('f4'),(W,H),interpolation=cv2.INTER_CUBIC)/2**k
    return (a-a.mean())/a.std()
def over(o,c,m): m=np.clip(m,0,1)[...,None];return o*(1-m)+np.asarray(c,'f4')*m
def dots(ang,sp,val): a=np.deg2rad(ang);u=(xx*np.cos(a)+yy*np.sin(a))/sp;w=(-xx*np.sin(a)+yy*np.cos(a))/sp;d=np.hypot(u%1-.5,w%1-.5);return np.clip((np.sqrt(np.clip(val,0,1))*.72-d)*9+.5,0,1)
def poly(p): m=np.zeros((H,W),'u1');cv2.fillPoly(m,[np.int32(np.array(p,'f4')*16)],255,cv2.LINE_AA,4);return m.astype('f4')/255
def put(a,x,y,h,flip=False,rot=0):
    a=a.astype('f4')/255;a=a[:,::-1] if flip else a;ys,xs=np.where(a[...,3]>.5);a=a[ys.min():ys.max()+1,xs.min():xs.max()+1];s=h/a.shape[0];w=a.shape[1]*s
    M=cv2.getRotationMatrix2D((a.shape[1]/2,a.shape[0]),rot,s);M[0,2]+=x-a.shape[1]/2;M[1,2]+=y-a.shape[0];o=cv2.warpAffine(a,M,(W,H),flags=cv2.INTER_AREA);return o[...,[2,1,0]],o[...,3]
E=lambda r:cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(r|1,r|1))
CREAM,INK,RED,OL=hx('ecdcb2'),hx('150c0a'),hx('b8201a'),hx('8c7a45')
o=np.ones((H,W,3),'f4')*CREAM
# sun rays behind her, blood red sky on his side
cx,cy=760,640;an=np.arctan2(yy-cy,xx-cx);ray=(np.sin(an*18)>0).astype('f4');o=over(o,hx('e2b65a'),cv2.GaussianBlur(ray,(0,0),1.2)*.80)
split=1330+(yy-H/2)*-.16;right=np.clip((xx-split)/3,0,1);sky=np.ones((H,W,3),'f4')*RED;sky=over(sky,hx('5a0d0c'),dots(40,15,np.clip((xx-1500)/1300+(420-yy)/1500,0,1)));
for x0,ang in((1660,-22),(2050,8),(2420,24)):          # searchlights
    a=np.deg2rad(ang);sky=over(sky,hx('e8a03c'),poly([(x0-14,1100),(x0+14,1100),(x0+np.sin(a)*1300+120,1100-np.cos(a)*1300),(x0+np.sin(a)*1300-120,1100-np.cos(a)*1300)])*.42)
o=o*(1-right[...,None])+sky*right[...,None]
# his banner: iron cross on a torn flag
fx,fy=2240,330;fl=poly([(fx-300,40),(fx+330,20),(fx+330,640),(fx+250,600),(fx+190,690),(fx+90,610),(fx-20,720),(fx-110,630),(fx-210,700),(fx-300,610)]);o=over(o,INK,cv2.dilate(fl,E(17))*right);o=over(o,hx('8f1613'),fl);d=np.hypot(xx-fx,yy-fy);o=over(o,CREAM,np.clip(232-d,0,1));
for w,l,c in((66,176,INK),(46,176,CREAM),(30,166,INK)):
    for v in(0,1): p=[(fx-(w if v else l),fy-(l if v else w)),(fx+(w if v else l),fy-(l if v else w)),(fx+(w if v else l),fy+(l if v else w)),(fx-(w if v else l),fy+(l if v else w))];o=over(o,c,poly(p))
# the enemy looms
def man(o,n,x,y,h,pal,flip=False,rot=0,ink=9,dark=1.,tone=(.16,.34,.60)):
    im=cv2.imread(f'{D}/men/{n}.png',-1);c,a=put(im,x,y,h,flip,rot);L=cv2.GaussianBlur((c@np.array([.3,.59,.11],'f4'))/np.maximum(a,.05),(0,0),h/700)*a;hi=np.percentile(L[a>.9],97);L=np.clip(L/hi,0,1)
    o=over(o,INK,cv2.dilate(a,E(ink)));r=np.zeros((H,W,3),'f4')+pal[0]
    for t,p in zip(tone,pal[1:]): r=over(r,p,np.clip((L-t)*26+.5,0,1))
    g=cv2.GaussianBlur(L,(0,0),1.2);e=np.clip((np.hypot(cv2.Sobel(g,5,1,0),cv2.Sobel(g,5,0,1))-.10)*9,0,1);r=over(r,INK,e*.55);return o*(1-a[...,None])+r*a[...,None],a
o,a1=man(o,'de1',1870,1240,960,[hx('120a0b'),hx('3c1210'),hx('7c1c16'),hx('d8863a')],False,0,15,tone=(.13,.33,.66));o=over(o,INK,dots(40,13,np.clip((yy-820)/420,0,1))*a1*.9)
for p in(((1755,665),(1800,671)),((1905,668),(1950,660))): pass
# smoke and ground
n=nz(260,5,5);gr=np.clip((yy-(1085+n*26+(xx-1300)*.015))/3,0,1)*np.clip((xx-1180)/3,0,1);o=over(o,hx('1d1110'),gr)
o=over(o,hx('e8a03c'),dots(40,13,np.clip(1-(yy-1080)/170,0,1)*.45)*gr)
# GIs charge him
G=[hx('33290f'),hx('7d6d38'),hx('c4ab63'),hx('f6e8b4')]
for a in(('gi2',1500,1300,430,True,3),('gi1',2330,1330,450,True,2),('gi3',2070,1400,520,True,3),('gi3',1690,1425,560,True,2)): o,_=man(o,a[0],a[1],a[2],a[3],G,a[4],a[5],8)
# bombers
for x,y,s in((1560,150,1.),(1700,95,.75),(1475,250,.7),(1820,190,.6)):
    P=lambda q:[(x+a*s,y+b*s) for a,b in q];m=np.maximum(poly(P([(-95,0),(-20,-12),(20,-12),(95,0),(95,9),(20,14),(-20,14),(-95,9)])),np.maximum(poly(P([(-9,-52),(9,-52),(11,56),(-11,56)])),poly(P([(-36,48),(36,48),(36,60),(-36,60)]))))
    for q in(-58,-32,32,58): m=np.maximum(m,poly(P([(q-5,-22),(q+5,-22),(q+5,8),(q-5,8)])))
    o=over(o,INK,m)
# her
png=cairosvg.svg2png(url=D+'/girl.svg',output_width=1700);g=cv2.imdecode(np.frombuffer(png,'u1'),-1);c,a=put(g,610,H-30,1330);oc=np.divide(c,np.maximum(a,.02)[...,None])
o=over(o,CREAM,cv2.dilate(a,E(41)));o=over(o,INK,cv2.dilate(a,E(13)))
sh=dots(52,11,np.clip(.55-(xx-300)/900+(yy-900)/1500,0,1)*.62)*(oc.max(-1)>.25);oc=oc*(1-sh[...,None]*.26);o=o*(1-a[...,None])+oc*a[...,None]
# lettering
I=Image.fromarray((np.clip(o,0,1)*255).astype('u1'));f=lambda n,s:ImageFont.truetype(F+n+'.ttf',s)
def txt(s,x,y,size,fill,st=0,sc='#150c0a',rot=0,anchor='mm',shade=None,font='bangers'):
    global I;L=Image.new('RGBA',(W,H));q=ImageDraw.Draw(L)
    if shade: q.text((x+shade,y+shade),s,font=f(font,size),fill=sc,stroke_width=st,stroke_fill=sc,anchor=anchor)
    q.text((x,y),s,font=f(font,size),fill=fill,stroke_width=st,stroke_fill=sc,anchor=anchor);L=L.rotate(rot,resample=Image.BICUBIC,center=(x,y));I.paste(L,(0,0),L)
txt('I WANT',1125,140,225,'#ecdcb2',14,rot=5,shade=12);txt('YOU',1160,385,325,'#e2281e',16,rot=5,shade=14)
d=ImageDraw.Draw(I);d.polygon([(0,1312),(1330,1284),(1300,1440),(0,1440)],fill='#b8201a',outline='#150c0a');d.line([(0,1312),(1330,1284),(1300,1440)],fill='#150c0a',width=10);d.line([(0,1328),(1306,1301)],fill='#ecdcb2',width=5)
txt('TO TAKE COMMAND AT THE FRONT!',650,1380,100,'#ecdcb2',7,rot=1.2,shade=6)
o=np.asarray(I).astype('f4')/255
# old print: colours a hair out of line, paper grain, folds, worn edges
o=np.stack([np.roll(o[...,0],(1,3),(0,1)),o[...,1],np.roll(o[...,2],(-1,-2),(0,1))],-1);t=nz(700,4,8);n3=nz(5,2,9);o=o*(1+n3[...,None]*.022+t[...,None]*.030);o=o*.955+hx('d9c08a')*.045
for q in(W/3,W*2/3): v=np.exp(-((xx-q-nz(400,2,11)*2)/2.2)**2);o=o*(1-.10*v[...,None])+v[...,None]*.05*np.clip(n3,0,1)[...,None];o*=(1-.05*np.exp(-np.abs(xx-q)/40)*(xx<q))[...,None]
v=np.exp(-((yy-H/2-nz(400,2,12)*2)/2.2)**2);o=o*(1-.10*v[...,None]);wear=np.clip((n3*.5+nz(24,3,14)*.8-2.35)*3,0,1);o=over(o,CREAM,wear*.55)
eg=np.minimum(np.minimum(xx,W-xx),np.minimum(yy,H-yy));o=o*(1-.45*np.exp(-eg/70))[...,None]
o=(np.clip(o,0,1)[...,::-1]*255).astype('u1');cv2.imwrite(D+'/../../ui/art/start/poster.jpg',o,[1,92]);cv2.imwrite('/tmp/poster.jpg',cv2.resize(o,(1600,900),interpolation=cv2.INTER_AREA))

"""Start screen as a 1950s war comic cover. Picture from the running game (tests/cover.tscn -> cover.jpg), lettering and print wear added here."""
import cv2,numpy as np,sys,os
from PIL import Image,ImageDraw,ImageFont
D=os.path.dirname(os.path.abspath(__file__));F=os.environ.get('POSTER_FONTS','/opt/lead/fonts/');W,H=2560,1440
o=cv2.resize(cv2.imread(sys.argv[1]),(W,H),interpolation=cv2.INTER_CUBIC)[...,::-1].astype('f4')/255
yy,xx=np.mgrid[:H,:W].astype('f4');hx=lambda h:np.array([int(h[i:i+2],16)/255 for i in(0,2,4)],'f4')
def nz(c,o_,s):
    r=np.random.RandomState(s);a=np.zeros((H,W),'f4')
    for k in range(o_): a+=cv2.resize(r.rand(int(H/c*2**k)+3,int(W/c*2**k)+3).astype('f4'),(W,H),interpolation=cv2.INTER_CUBIC)/2**k
    return (a-a.mean())/a.std()
def dots(ang,sp,val): a=np.deg2rad(ang);u=(xx*np.cos(a)+yy*np.sin(a))/sp;w=(-xx*np.sin(a)+yy*np.cos(a))/sp;d=np.hypot(u%1-.5,w%1-.5);return np.clip((np.sqrt(np.clip(val,0,1))*.72-d)*7+.5,0,1)
over=lambda a,c,m:a*(1-np.clip(m,0,1)[...,None])+np.asarray(c,'f4')*np.clip(m,0,1)[...,None]
c=o.copy()
for _ in range(3): c=cv2.bilateralFilter(c,9,.09,7)
h=cv2.cvtColor(np.clip(c,0,1),cv2.COLOR_RGB2HSV);v=np.clip((h[...,2]-.03)*1.22,0,1);q=v*6;h[...,2]=np.clip((np.floor(q)+np.clip((q%1-.35)/.3,0,1))/6*.6+v*.4,0,1);h[...,1]=np.clip(h[...,1]*1.22,0,1);c=cv2.cvtColor(h,cv2.COLOR_HSV2RGB);g=c@np.array([.3,.59,.11],'f4')
g1=cv2.GaussianBlur(o@np.array([.3,.59,.11],'f4'),(0,0),1.6);g2=cv2.GaussianBlur(g1,(0,0),2.6);ink=np.clip((g2-g1*1.03-.012)*34,0,1);c=over(c,hx('120a0a'),ink*.92);c=over(c,hx('120a0a'),np.clip((.13-g)*16,0,1))
c=over(c,c*np.array([.62,.55,.60],'f4'),dots(45,10,np.clip((.46-g)*1.7,0,.7)));c=over(c,hx('5b0d12'),np.clip((330-yy)/420,0,1)*.62+dots(45,15,np.clip((520-yy)/420,0,1))*.35)
I=Image.fromarray((np.clip(c,0,1)*255).astype('u1'));f=lambda n,s:ImageFont.truetype(F+n+'.ttf',s)
def txt(s,x,y,size,fill,st=0,sc='#120a0a',rot=0,shade=0,font='bangers',sx=1.):
    global I;L=Image.new('RGBA',(W,H));q=ImageDraw.Draw(L)
    for k in range(shade,0,-2): q.text((x+k,y+k),s,font=f(font,size),fill=sc,stroke_width=st,stroke_fill=sc,anchor='mm')
    q.text((x,y),s,font=f(font,size),fill=fill,stroke_width=st,stroke_fill=sc,anchor='mm');L=L.rotate(rot,resample=Image.BICUBIC,center=(x,y));I.paste(L,(0,0),L)
txt('BOOTS',760,205,400,'#ffd21e',18,rot=3,shade=26);txt('BRASS',1800,205,400,'#e4211b',18,rot=3,shade=26);txt('AND',1283,215,150,'#fff3d2',12,rot=3,shade=12)
d=ImageDraw.Draw(I);R=np.random.RandomState(6);cx,cy=2330,560;p=[(cx+np.cos(t)*r,cy+np.sin(t)*r*.92) for t,r in zip(np.linspace(0,2*np.pi,33)[:-1],[215 if i%2 else 158 for i in range(32)])];d.polygon([(a+10,b+12) for a,b in p],fill='#120a0a');d.polygon(p,fill='#ffd21e',outline='#120a0a');d.line(p+[p[0]],fill='#120a0a',width=9)
txt('THIS IS',cx,cy-62,66,'#120a0a',0,rot=8);txt('WAR!',cx,cy+22,136,'#e4211b',7,rot=8)
d=ImageDraw.Draw(I);d.polygon([(0,1296),(1500,1262),(1462,1440),(0,1440)],fill='#e4211b');d.line([(0,1296),(1500,1262),(1462,1440)],fill='#120a0a',width=12);txt('NO MERCY IN NORMANDY!',720,1362,128,'#fff3d2',9,rot=1.2,shade=10)
o=np.asarray(I).astype('f4')/255;o=np.stack([np.roll(o[...,0],(1,3),(0,1)),o[...,1],np.roll(o[...,2],(-1,-2),(0,1))],-1);n=nz(5,2,9);o=o*(1+n[...,None]*.020+nz(700,4,8)[...,None]*.022);o=o*.95+hx('d9c08a')*.05
for u in(W/3,W*2/3): v=np.exp(-((xx-u-nz(400,2,11)*2)/2.2)**2);o=o*(1-.10*v[...,None])
o=over(o,hx('ecdcb2'),np.clip((n*.5+nz(24,3,14)*.8-2.45)*3,0,1)*.5);e=np.minimum(np.minimum(xx,W-xx),np.minimum(yy,H-yy));o=o*(1-.4*np.exp(-e/60))[...,None]
o=(np.clip(o,0,1)[...,::-1]*255).astype('u1');cv2.imwrite(D+'/../../ui/art/start/poster.jpg',o,[1,92]);cv2.imwrite('/tmp/poster.jpg',cv2.resize(o,(1600,900),interpolation=cv2.INTER_AREA))

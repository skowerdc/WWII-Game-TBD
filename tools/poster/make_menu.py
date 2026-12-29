"""Main menu art: the backdrop (tests/menu_shot.tscn -> menu.jpg) printed like the cover, and the title lettering on its own."""
import cv2,numpy as np,os
from PIL import Image,ImageDraw,ImageFont
D=os.path.dirname(os.path.abspath(__file__));O=D+'/../../ui/art/start/';F=D+'/../../ui/art/fonts/bangers.ttf';W,H=2560,1440
o=cv2.resize(cv2.imread(D+'/menu.jpg'),(W,H),interpolation=cv2.INTER_CUBIC)[...,::-1].astype('f4')/255;yy,xx=np.mgrid[:H,:W].astype('f4');c=o.copy()
for _ in range(3): c=cv2.bilateralFilter(c,9,.09,7)
h=cv2.cvtColor(np.clip(c,0,1),cv2.COLOR_RGB2HSV);v=np.clip((h[...,2]-.05)*1.22,0,1)**1.12;q=v*7;h[...,2]=np.clip((np.floor(q)+np.clip((q%1-.35)/.3,0,1))/7*.5+v*.5,0,1);h[...,1]=np.clip(h[...,1]*1.3,0,1);c=cv2.cvtColor(h,cv2.COLOR_HSV2RGB);g=c@np.array([.3,.59,.11],'f4')
g1=cv2.GaussianBlur(o@np.array([.3,.59,.11],'f4'),(0,0),1.6);g2=cv2.GaussianBlur(g1,(0,0),2.6);k=np.clip((g2-g1*1.03-.012)*30,0,1)[...,None]*.8;c=c*(1-k)+np.array([.07,.035,.05],'f4')*k
a=np.deg2rad(45);u=(xx*np.cos(a)+yy*np.sin(a))/9;w=(-xx*np.sin(a)+yy*np.cos(a))/9;d=np.hypot(u%1-.5,w%1-.5);dots=lambda x:np.clip((np.sqrt(np.clip(x,0,1))*.72-d)*7+.5,0,1)
sh=np.clip((W*.47-xx-(yy-H*.5)*.10)/(W*.40),0,1)**.8;m=np.clip(sh*.80+dots(sh*1.15)*.30*(sh<.98),0,.93)[...,None];c=c*(1-m)+np.array([.055,.030,.045],'f4')*m      # ink closes in from the left in halftone
c=c*(1-dots(np.clip((.34-g)*1.5,0,.55))[...,None]*.35);e=np.minimum(np.minimum(xx,W-xx),np.minimum(yy,H-yy));c*=(1-.45*np.exp(-e/110))[...,None];r=np.random.RandomState(3);c*=1+cv2.GaussianBlur(r.randn(H,W).astype('f4'),(0,0),1.1)[...,None]*.07
cv2.imwrite(O+'menu.jpg',(np.clip(c,0,1)[...,::-1]*255).astype('u1'),[1,92])
# lettering
S=(1500,1000);im=Image.new('RGBA',S);f=lambda s:ImageFont.truetype(F,s)
def word(t,x,y,size,top,bot,sh,rot,st):
    global im
    L=Image.new('RGBA',S);q=ImageDraw.Draw(L)
    for i in range(sh,0,-1): q.text((x+i,y+i),t,font=f(size),fill='#120a0a',stroke_width=st,stroke_fill='#120a0a',anchor='lm')
    q.text((x,y),t,font=f(size),fill='#120a0a',stroke_width=st,stroke_fill='#120a0a',anchor='lm')
    M=Image.new('L',S);ImageDraw.Draw(M).text((x,y),t,font=f(size),fill=255,anchor='lm');Y,X=np.mgrid[:S[1],:S[0]].astype('f4');b=ImageDraw.Draw(M).textbbox((x,y),t,font=f(size),anchor='lm');k=np.clip((Y-b[1])/(b[3]-b[1]),0,1)
    dd=np.hypot(((X+Y)/13)%1-.5,((X-Y)/13)%1-.5);p=np.clip((np.sqrt(np.clip((k-.35)*1.3,0,.9))*.72-dd)*6+.5,0,1)[...,None];col=np.array(top,'f4')*(1-p)+np.array(bot,'f4')*p;shine=((k>.10)&(k<.16))[...,None]*.55;col=col*(1-shine)+255*shine
    L.paste(Image.fromarray(col.astype('u1')),(0,0),M);L=L.rotate(rot,resample=Image.BICUBIC,center=(x,y));im.alpha_composite(L)
word('BOOTS',70,300,470,(255,214,40),(240,120,20),30,4,20);word('BRASS',150,690,470,(236,40,30),(140,10,18),30,4,20);word('AND',1085,392,150,(255,243,210),(225,200,150),14,4,12)
im=im.crop(im.getbbox());print(im.size);im.save(O+'title.png')

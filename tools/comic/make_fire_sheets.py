import numpy as np,cv2,sys
sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__)))
from vol import noise
def march(D,T,k,sh):
    acc=np.zeros(D.shape,'f4');s=np.zeros(D.shape[1:],'f4')
    for y in range(D.shape[0]):
        s=cv2.warpAffine(s,np.float32([[1,0,.3],[0,1,.6]]),(s.shape[1],s.shape[0]));acc[y]=s;s=s*.985+D[y]
    L=np.exp(-acc*sh);tr=np.ones(D.shape[:2],'f4');c=np.zeros_like(tr);h=np.zeros_like(tr)
    for z in range(D.shape[2]): a=1-np.exp(-D[...,z]*k);c+=tr*a*L[...,z];h+=tr*a*T[...,z];tr*=1-a
    al=1-tr;return al,np.clip(c/np.maximum(al,.02),0,1),np.clip(h/np.maximum(al,.02),0,1)
n=(224,224,150);S=n[0]
Y,X,Z=np.meshgrid(*[np.linspace(-s/S,s/S,s,dtype='f4') for s in n],indexing='ij')
N1=noise(n,50,5,9);N2=noise(n,46,5,23)
def pack(al,l,h): 
    o=np.stack([l,h,np.zeros_like(l),al],-1);return cv2.resize(o,(256,256),interpolation=cv2.INTER_AREA)
fr=[]
B=[(0,.05,0,.46),(-.33,.24,.10,.36),(.36,.26,-.05,.34),(.10,-.30,0,.40),(-.20,-.16,.10,.38),(.30,-.06,.06,.35),(-.60,.42,0,.21),(.64,.44,0,.19),(-.05,.42,.08,.30)]
for f in range(16):
    t=f/15.;g=1-(1-t)**3.2;grow=.55+.45*g;d=np.full(n,-9.,'f4');up=.42*(1-g)
    for x,y,z,r in B: 
        lift=1+.25*t;d=np.maximum(d,r*grow*.98-np.sqrt((X-x*grow)**2+(Y-(y*grow*lift+up*.9-.05*t))**2+(Z-z)**2))
    N=N1*(1-t)+N2*t;F=d+N*(.16+.16*g);D=np.clip(F*24,0,1)*np.clip((1.12-t)*1.9,0,1)
    if t>.55: D*=np.clip(1.0-(t-.55)*1.6+N*.8,0,1)
    H=np.clip(1.15-t*1.25+Y*.55*(1-t*.3)-N*(.55+.7*t)+(1-g)*.6,0,1);fr.append(pack(*march(D,H,.42,.13)));print(f,flush=True)
A=np.vstack([np.hstack(fr[i:i+4]) for i in range(0,16,4)]);sv=lambda a,p:cv2.imwrite(p,(np.clip(a[...,[2,1,0,3]],0,1)*255).astype('u1'))
O=__import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'../../assets/textures/');sv(A,O+'fireball.png')
pf=[]
for i in range(4):
    N=noise(n,58,5,40+i*3);R=np.random.RandomState(i);d=np.full(n,-9.,'f4')
    for k in range(7): x,y,z=R.normal(0,.22,3);d=np.maximum(d,R.uniform(.26,.42)-np.sqrt((X-x)**2+(Y-y)**2+(Z-z*.6)**2))
    F=d+N*.24;edge=np.clip(1.12-np.sqrt(X**2+Y**2)*1.12,0,1);pf.append(pack(*march(np.clip(F*7,0,1)*np.clip(edge*3,0,1),np.zeros_like(F),.10,.045)))
P=np.vstack([np.hstack(pf[:2]),np.hstack(pf[2:])]);sv(P,O+'puffs.png')
v=lambda a:np.hstack([cv2.resize(a[...,k],(640,640)) for k in(3,0,1)]);cv2.imwrite('/tmp/fl.jpg',np.vstack([v(A),v(P)])*255)

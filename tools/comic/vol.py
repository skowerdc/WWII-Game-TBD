# raymarched fireball and smoke: saves RGBA-ish fields (alpha, light, heat) to /tmp/lay2v/*.npy
import numpy as np,cv2,os
from scipy.ndimage import zoom,gaussian_filter,map_coordinates
os.makedirs('/tmp/lay2v',exist_ok=True)
from scipy.spatial.transform import Rotation as Ro
def noise(sh,cell,oct,seed,billow=True,gain=.52,ys=1.):
    R=np.random.RandomState(seed);a=np.zeros(sh,'f4');amp=1;tot=0
    gy,gx,gz=[np.arange(q,dtype='f4') for q in sh]
    for k in range(oct):
        c=max(cell/2.03**k,2.5);M=Ro.random(random_state=seed*7+k).as_matrix().astype('f4')/c;n=R.normal(0,.42,(64,64,64)).astype('f4');co=[]
        for r in M:
            q=gy[:,None,None]*r[0]*ys+gx[None,:,None]*r[1]+gz[None,None,:]*r[2]+40;i=np.floor(q);f=q-i;q=i+f*f*(3-2*f);co.append(q%63)
        z=map_coordinates(n,co,order=1,mode='wrap');a+=amp*((np.abs(z)*2.4-.62) if billow else z);tot+=amp;amp*=gain
    return a/tot
def march(D,T,name,k=.35,sun=(-.55,-.8,-.25),shadow=.16):
    # D density [y,x,z], T heat; view along +z, light from up-left-front
    L=np.zeros_like(D);acc=np.zeros(D.shape,'f4')
    # cheap directional shadow: accumulate along y with shear
    s=np.zeros(D.shape[1:],'f4')
    for y in range(D.shape[0]):
        s=cv2.warpAffine(s,np.float32([[1,0,-sun[2]/-sun[1]*1.0],[0,1,-sun[0]/-sun[1]*1.0]]),(s.shape[1],s.shape[0]));acc[y]=s;s=s*.985+D[y]
    L=np.exp(-acc*shadow)
    tr=np.ones(D.shape[:2],'f4');c=np.zeros_like(tr);h=np.zeros_like(tr)
    for z in range(D.shape[2]):
        a=1-np.exp(-D[...,z]*k);c+=tr*a*L[...,z];h+=tr*a*T[...,z];tr*=1-a
    np.save(f'/tmp/lay2v/{name}.npy',np.stack([1-tr,c,h],-1).astype('f4'))
def fireball(name,seed,n=(360,440,300)):
    Y,X,Z=np.meshgrid(*[np.linspace(-1,1,s,dtype='f4') for s in n],indexing='ij');X*=n[1]/n[0];Z*=n[2]/n[0]
    N=noise(n,95,5,seed);d=np.full(n,-9.,'f4');R=np.random.RandomState(seed)
    for (x,y,z,r) in [(0,.30,0,.42),(-.32,.12,.05,.36),(.36,.08,-.05,.38),(.04,-.22,0,.40),(-.55,.42,0,.24),(.62,.42,0,.25),(.22,-.48,.05,.26),(-.22,-.42,0,.24)]:
        d=np.maximum(d,r-np.sqrt((X-x)**2+(Y-y)**2+(Z-z)**2))
    f=d+N*.30;D=np.clip(f*26,0,1)*1.0
    H=np.clip(.55+(Y*.75)-N*1.05+(.35-np.abs(X)*.35),0,1.4)*np.clip(1.15-np.clip(f,0,1)*0,0,1)
    march(D,H,name,k=.5)
def smoke(name,seed,n=(560,340,200)):
    Y,X,Z=np.meshgrid(np.linspace(0,1,n[0],dtype='f4'),np.linspace(-1,1,n[1],dtype='f4'),np.linspace(-1,1,n[2],dtype='f4')*n[2]/n[1],indexing='ij')
    t=1-Y;N=noise(n,80,5,seed);cx=-.55+t**1.3*.75;r=.12+.42*t**.75;f=r-np.sqrt((X-cx)**2+Z**2)+N*(.12+.26*t);D=np.clip(f*18,0,1)*np.clip(1.25-t*.75,0,1);march(D,np.clip(1-t*7,0,1)*.9*np.clip(.6-N,0,1),name,k=.22,shadow=.10)
if __name__=='__main__':
    fireball('f1',5);fireball('f2',12);smoke('s1',3);smoke('s2',8)
    o=[]
    for n in('f1','f2','s1','s2'):
        a=np.load(f'/tmp/lay2v/{n}.npy');o.append(cv2.resize(np.hstack([a[...,0],a[...,1],np.clip(a[...,2],0,1)]),(1300,360)))
    cv2.imwrite('/tmp/v.jpg',np.vstack(o)*255)

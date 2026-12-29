"""Warm olive/khaki Americans against cool slate Germans. Run ONCE after tools/blender/build_soldiers.py has written fresh textures."""
import cv2,numpy as np,sys
D='assets/soldiers/'
for side in('us','de'):
    for part in('soldier','gear'):
        f=f'{D}{side}_{part}_albedo.png';i=cv2.imread(f,-1);a=i[...,:3][...,::-1].astype('f4')/255;x=a**2.2;l=(x@np.array([.3,.59,.11],'f4'))[...,None]
        mx,mn=a.max(-1),a.min(-1);sat=(mx-mn)/(mx+1e-4);r,g,b=a[...,0],a[...,1],a[...,2]
        skin=np.clip((r-g*1.12-.02)*9,0,1)*np.clip((r-.30)*8,0,1);red=np.clip((r-np.maximum(g,b)*1.7)*8,0,1);white=np.clip((l[...,0]-.42)*8,0,1)*np.clip((.22-sat)*12,0,1);brown=np.clip((r-g*1.22)*12,0,1)*np.clip((r-b*1.5)*8,0,1)
        keep=np.clip(skin+red+white+brown*.85,0,1)[...,None]
        if part=='soldier': h,w=l.shape[:2];keep[int(h*.55):int(h*.86),int(w*.335):int(w*.785)]=1
        t=(l+(x-l)*.75)*np.array([1.62,1.30,.74],'f4')*1.25 if side=='us' else (l+(x-l)*.18)*np.array([.93,1.02,1.08],'f4')*1.30+.004
        o=np.clip(x*keep+t*(1-keep),0,1)**(1/2.2);i[...,:3]=(o[...,::-1]*255+.5).astype('u1');cv2.imwrite(f,i)

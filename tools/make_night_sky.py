"""The real sky over Normandy (49.3 N, 0.7 W) on 6 June 1944, 00:30 UT, painted: true star positions, colours and Milky Way.
Star data: d3-celestial (BSD), from the Hipparcos catalogue. Usage: make_night_sky.py <folder with stars.6.json and mw.json>"""
import json,sys,os,numpy as np,cv2
D=sys.argv[1];W,H=4096,1024;lat=np.radians(49.3);jd=2431247.5208;T=(jd-2451545.0);lst=np.radians((280.46062+360.98564737*T-0.7)%360)
def altaz(ra,de):
    h=lst-ra;x=np.sin(lat)*np.sin(de)+np.cos(lat)*np.cos(de)*np.cos(h);alt=np.arcsin(np.clip(x,-1,1));az=np.arctan2(-np.sin(h)*np.cos(de),np.sin(de)*np.cos(lat)-np.cos(de)*np.cos(h)*np.sin(lat));return alt,az%(2*np.pi)
# picture: x = azimuth from north through east, y = 0 straight up, 1 horizon
rs=np.random.RandomState(4)
def fbm(w,h,c,s,o=5):
    r=np.random.RandomState(s);a=np.zeros((h,w),'f4')
    for k in range(o):
        n=r.rand(int(h/c*2**k)+3,int(w/c*2**k)).astype('f4');n=np.hstack([n,n[:,:3]]);z=cv2.resize(n,(int(w*(n.shape[1])/(n.shape[1]-3)),h),interpolation=cv2.INTER_CUBIC)[:,:w];a+=z/2**k
    return (a-a.mean())/a.std()
yy,xx=np.mgrid[:H,:W].astype('f4');alt=(1-yy/H)*np.pi/2;az=xx/W*2*np.pi
# back to RA/Dec for every pixel, to test the Milky Way outlines
de=np.arcsin(np.sin(lat)*np.sin(alt)+np.cos(lat)*np.cos(alt)*np.cos(az));h=np.arctan2(-np.sin(az)*np.cos(alt),np.sin(alt)*np.cos(lat)-np.cos(alt)*np.cos(az)*np.sin(lat));ra=(lst-h)%(2*np.pi)
M=np.zeros((1024,2048),'f4')
for i,ft in enumerate(json.load(open(D+'/mw.json'))['features']):
    m=np.zeros((1024,2048),'u1')
    for poly in ft['geometry']['coordinates']:
        for ring in poly:
            p=np.array(ring,'f8');q=[p[0]]
            for a in p[1:]:
                d=a[0]-q[-1][0];d-=360*round(d/360);q.append(np.array([q[-1][0]+d,a[1]]))
            q=np.array(q);lay=np.zeros_like(m)
            for o in(-360,0,360): t=np.zeros_like(m);cv2.fillPoly(t,[np.int32(np.stack([(q[:,0]+o+180)/360*2048,(90-q[:,1])/180*1024],1))],1);lay|=t
            m^=lay
    M+=m
M=cv2.GaussianBlur(np.hstack([M]*3),(0,0),9)[:,2048:4096]/5
mw=cv2.remap(M.astype('f4'),(((np.degrees(ra)+180)%360)/360*2048).astype('f4'),((90-np.degrees(de))/180*1024).astype('f4'),cv2.INTER_LINEAR,borderMode=cv2.BORDER_WRAP)
n=fbm(W,H,190,1);n2=fbm(W,H,60,2);wash=fbm(W,H,520,3)
b=np.clip(mw*(1+.45*n)+.10*n2*mw,0,1.4);b=.55*b+.45*np.floor(b*7+.5)/7            # painted bands
rift=np.clip(.9-np.abs(n*.6+n2*.4+.2)*2.2,0,1)*np.clip(mw*1.6-.35,0,1)
c=lambda s:np.array([int(s[i:i+2],16)/255 for i in(0,2,4)],'f4')
t=np.clip(yy/H,0,1)[...,None]**1.5;I=c('070d22')*(1-t)+c('1d2c4c')*t;I=I*(1+.16*np.floor(wash*2+.5)[...,None]/2)
I=I+b[...,None]*(c('5f78b4')*.62+c('c9a58a')*.30*np.clip(b-.45,0,1)[...,None]);I=I*(1-.45*rift[...,None])
L=np.zeros((H,W,3),'f4');G=L.copy();cnt=0
def col(bv): return np.array([np.interp(bv,[-.3,0,.4,.8,1.4,1.9],v) for v in([.62,.80,1,1,1,1],[.76,.88,1,.90,.74,.60],[1,1,.96,.72,.50,.36])],'f4')
for ft in json.load(open(D+'/stars.6.json'))['features']:
    m=float(ft['properties']['mag']);bv=float(ft['properties']['bv'] or .5);r,d=np.radians(ft['geometry']['coordinates']);a,z=altaz(r,d)
    if a<.02: continue
    x,y=z/(2*np.pi)*W,(1-a/(np.pi/2))*H;s=1/max(np.cos(a),.05);k=10**(-.4*(m-1.2)*.62);R=.75+1.9*max(0,3.4-m)**.62*.62;cc=col(bv);cnt+=1
    v=min(1.6,.30+k*1.1);ax=(int(max(1,R*s)*16),int(max(1,R)*16))
    for o in(-W,0,W):
        if -40<x+o<W+40: cv2.ellipse(L,(int((x+o)*16),int(y*16)),ax,0,0,360,tuple(float(q*v) for q in cc),-1,cv2.LINE_AA,4)
    if m<2.4:
        for o in(-W,0,W):
            if -90<x+o<W+90: cv2.ellipse(G,(int(x+o),int(y)),(int(R*4*s),int(R*4)),0,0,360,tuple(float(q*.5*v) for q in cc),-1,cv2.LINE_AA)
for _ in range(9000):                                   # dust of faint stars, thicker along the Milky Way
    x,y=rs.randint(0,W),rs.randint(0,H)
    if rs.rand()<.25+1.2*mw[y,x]: L[y,x]+=rs.uniform(.10,.42)
I=I+L+cv2.GaussianBlur(G,(0,0),7)*.9;print(cnt,'real stars above the horizon')
cv2.imwrite(os.path.join(os.path.dirname(os.path.abspath(__file__)),'../assets/textures/night_sky.png'),(np.clip(I,0,1)[...,::-1]*255).astype('u1'));cv2.imwrite('/tmp/ns.jpg',cv2.resize((np.clip(I,0,1)[...,::-1]*255).astype('u1'),(2048,512),interpolation=3))

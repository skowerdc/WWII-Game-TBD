"""Synthesises every sound effect. Run: python3 tools/make_sfx.py"""
import numpy as np, os
from scipy.signal import butter, sosfilt
from scipy.io import wavfile
SR=32000; O=os.path.join(os.path.dirname(__file__),'../assets/sfx'); os.makedirs(O,exist_ok=True)
r=np.random.RandomState(5)
T=lambda s:np.arange(int(SR*s))/SR
def f(x,lo=None,hi=None,o=2):
    if lo: x=sosfilt(butter(o,lo,'high',fs=SR,output='sos'),x)
    if hi: x=sosfilt(butter(o,min(hi,SR/2.1),'low',fs=SR,output='sos'),x)
    return x
nz=lambda n:r.uniform(-1,1,n)
def env(t,a,d): return np.minimum(t/a,1)*np.exp(-np.maximum(t-a,0)/d)
def rev(x,s=.9,mix=.25,hi=2600):
    n=int(SR*s); ir=f(nz(n),180,hi)*np.exp(-np.arange(n)/SR/(s/5)); ir/=np.sqrt((ir**2).sum())
    y=np.convolve(x,ir)[:len(x)+n]; x=np.pad(x,(0,n))[:len(y)]; y=y[:len(x)]; return x*(1-mix)+y*mix*1.4
def save(n,x,g=.95):
    x=np.tanh(x/np.abs(x).max()*1.6); x=x/np.abs(x).max()*g; k=int(SR*.01); x[-k:]*=np.linspace(1,0,k)
    wavfile.write(f'{O}/{n}.wav',SR,(x*32767).astype('<i2'))
def gun(n,crack,body,thump,dec,tail,bright):
    t=T(.55); x=f(nz(len(t)),1500,bright)*env(t,.0004,.012)*crack
    x+=f(nz(len(t)),200,2600)*env(t,.001,dec)*body
    ph=2*np.pi*np.cumsum(55+150*np.exp(-t/.018))/SR; x+=np.sin(ph)*env(t,.001,.07)*thump
    x+=f(nz(len(t)),2500,9000)*env(np.maximum(t-.045,0),.002,.01)*(t>.045)*.12
    save(n,rev(np.tanh(x*2.2),1.3,tail))
gun('shot_rifle',1.6,1.1,1.3,.045,.34,11000); gun('shot_lmg',1.2,1.2,1.1,.032,.24,9000); gun('shot_smg',.9,1.0,.8,.026,.2,7500); gun('shot_sniper',2.0,1.2,1.6,.06,.45,12500); gun('shot_far',.1,1.0,1.2,.09,.7,1800)
t=T(1.8);x=f(nz(len(t)),None,900)*env(t,.002,.28)*1.6+np.sin(2*np.pi*np.cumsum(32+90*np.exp(-t/.06))/SR)*env(t,.002,.4)*1.6+f(nz(len(t)),1200,7000)*env(t,.001,.05)+f(nz(len(t))*(r.rand(len(t))<.01),900,6000)*env(t,.2,.5)*3
save('explosion',rev(np.tanh(x*1.7),1.8,.35,1500))
t=T(1.1);save('ping',sum(a*np.sin(2*np.pi*h*t)*np.exp(-t/d) for h,a,d in((3480,1,.24),(5210,.6,.16),(7350,.3,.09),(2210,.25,.3)))+f(nz(len(t)),3000)*env(t,.001,.008),.45)
def clicks(n,ev,dur,g=.5):
    t=T(dur);x=np.zeros(len(t))
    for at,fr,a,d in ev:
        u=np.maximum(t-at,0)*(t>at);x+=(t>at)*a*(f(nz(len(t)),fr*.5,fr*2)*np.exp(-u/d)*1.5+np.sin(2*np.pi*fr*u)*np.exp(-u/(d*1.6))*.5)
    save(n,x,g)
clicks('reload',[(.05,1500,.6,.012),(.3,900,.8,.02),(.36,2400,.5,.008),(1.0,1100,.9,.02),(1.06,1900,.6,.012),(1.5,1300,1,.018),(1.62,2100,1,.014)],1.9)
clicks('bolt',[(.02,1500,.8,.012),(.14,1000,.8,.016),(.34,1200,.9,.014),(.44,2200,.8,.01)],.6,.4); clicks('dry',[(.0,2600,1,.006)],.12,.35); clicks('clink',[(0,2900,1,.03),(.03,3900,.4,.02)],.25,.4)
clicks('ui_click',[(0,1400,1,.006)],.08,.35); clicks('ui_tab',[(0,700,1,.012),(.05,1300,.8,.008)],.16,.4); clicks('bipod',[(0,900,1,.016),(.09,1700,.8,.01)],.25,.4)
for i in range(4):
    t=T(.2);save(f'step{i}',f(nz(len(t)),90+20*i,900+250*i)*env(t,.006,.03)+.6*f(nz(len(t)),1200,4200)*env(np.maximum(t-.04,0),.01,.025),.35)
for i in range(3):
    t=T(.32);save(f'flesh{i}',f(nz(len(t)),120,1100+200*i)*env(t,.002,.035)*1.4+f(nz(len(t)),500,3200)*(np.sin(2*np.pi*(38+9*i)*t)>0)*env(t,.02,.06)*.5+np.sin(2*np.pi*85*t)*env(t,.002,.04),.7)
t=T(.7);save('gore',f(nz(len(t)),100,1800)*(.4+.6*np.abs(np.sin(2*np.pi*21*t)))*env(t,.004,.13)+np.sin(2*np.pi*70*t)*env(t,.003,.07),.8)
t=T(.22);save('whiz',f(nz(len(t)),1800,6000)*np.exp(-((t-.07)/.03)**2)+np.sin(2*np.pi*np.cumsum(3600-9000*t)/SR)*np.exp(-((t-.07)/.02)**2)*.3,.5)
for n,hi in(('hit_dirt',1500),('hit_stone',6500),('hit_wood',2500)):
    t=T(.25);save(n,f(nz(len(t)),200,hi)*env(t,.001,.025)+np.sin(2*np.pi*hi*.12*t)*env(t,.001,.02),.5)
t=T(.3);save('throw',f(nz(len(t)),500,2600)*np.exp(-((t-.12)/.05)**2),.3); t=T(.5);save('launcher',np.sin(2*np.pi*np.cumsum(70+200*np.exp(-t/.02))/SR)*env(t,.001,.06)*1.4+f(nz(len(t)),200,3500)*env(t,.001,.04))
t=T(.6);save('bandage',f(nz(len(t)),1500,6000)*(np.exp(-((t-.12)/.05)**2)+np.exp(-((t-.34)/.07)**2)),.35); t=T(.7);save('power',f(nz(len(t)),300,1500)*env(t,.15,.12)+sum(np.sin(2*np.pi*h*t)*env(t,.06,.2) for h in(196,294))*.4,.35)
def voice(n,f0,f1,dur,fm,g):
    t=T(dur);p=f0+(f1-f0)*t/dur+6*np.sin(2*np.pi*27*t);ph=np.cumsum(p)/SR;s=2*(ph%1)-1+.35*nz(len(t));y=sum(f(s,a*.86,a*1.16)*b for a,b in fm);save(n,y*env(t,.02,dur*.4),g)
voice('pain0',190,130,.32,((700,1),(1150,.7),(2500,.25)),.5);voice('pain1',165,110,.4,((600,1),(1000,.6),(2400,.2)),.5);voice('death0',200,80,.85,((680,1),(1080,.6),(2400,.2)),.55);voice('death1',150,70,1.0,((560,1),(900,.6),(2300,.2)),.55)
t=T(.42);save('radio',f(nz(len(t)),700,3000)*(.35*(t<.4))+np.sin(2*np.pi*1050*t)*((t>.05)&(t<.11))+np.sin(2*np.pi*1400*t)*((t>.13)&(t<.19)),.35)
t=T(1.4);save('alert',sum(np.sin(2*np.pi*h*t)*env(np.maximum(t-a,0),.03,.3)*(t>a) for h,a in((220,0),(330,.16),(440,.32))),.4); t=T(.6);save('capture',sum(np.sin(2*np.pi*h*t)*env(np.maximum(t-a,0),.01,.18)*(t>a) for h,a in((392,0),(523,.12))),.4)
t=T(.3);save('head',np.sin(2*np.pi*1900*t)*env(t,.001,.05)+f(nz(len(t)),1500)*env(t,.001,.01),.5)
t=T(9);w=f(nz(len(t)),80,500)*(.6+.4*np.sin(2*np.pi*t*2/9))+.25*f(nz(len(t)),1500,3500)*(.5+.5*np.sin(2*np.pi*t*3/9))
for k in range(9):
    a=r.randint(0,len(t)-SR);e=T(1);w[a:a+SR]+=f(nz(SR),30,170)*env(e,.05,.25)*2.2
k=SR//2;w[:k]=w[:k]*np.linspace(0,1,k)+w[-k:]*np.linspace(1,0,k);save('ambience',w[:-k],.5)
t=T(4);e=np.zeros(len(t));ph=np.cumsum(np.full(len(t),46.))/SR;e=(np.abs(2*(ph%1)-1)**5)*1.0+.5*(np.abs(2*((ph*1.5)%1)-1)**4);save('engine',f(e-e.mean(),30,900)+.15*f(nz(len(t)),200,900)*(ph%1),.5)
gun('shot_pistol',1.1,.95,.95,.03,.2,8500)
clicks('draw',[(.02,700,.5,.03),(.12,1700,.8,.012),(.2,2300,.5,.008)],.35,.32)

# weather
def loop(n,w,g):
    k=SR//2;w[:k]=w[:k]*np.linspace(0,1,k)+w[-k:]*np.linspace(1,0,k);save(n,w[:-k],g)
t=T(6);n=len(t);w=.5*f(nz(n),900,7000)+.35*f(nz(n),200,900)
for a in r.randint(0,n-400,2600): w[a:a+160]+=f(nz(160),1800,9000,1)*np.exp(-np.arange(160)/28)*r.uniform(.2,1.1)
loop('rain',w,.45)
t=T(8);n=len(t);g=.45+.3*np.sin(2*np.pi*t/8*2)+.25*np.sin(2*np.pi*t/8*5+1);loop('wind',f(nz(n),90,420)*g+.3*f(nz(n),500,1100)*g**3,.45)
for i in range(2):
    t=T(5.5);n=len(t);x=f(nz(n),25,180)*env(t,.08+.3*i,1.3)*2.4+f(nz(n),180,900)*env(t,.02,.35)*(1.2-i*.7)
    for a in r.uniform(.2,2.6,7): x+=f(nz(n),25,140)*env(np.maximum(t-a,0),.1,.5)*(t>a)*r.uniform(.4,1.2)
    save(f'thunder{i}',rev(x,1.8,.35,700),.95)
t=T(4);n=len(t);w=f(nz(n),60,300)*.7
for a in r.randint(0,n-900,130): w[a:a+500]+=f(nz(500),900,6500,1)*np.exp(-np.arange(500)/r.uniform(20,110))*r.uniform(.3,1.5)
loop('fire_loop',w,.5)

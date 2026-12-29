"""Builds every battle sound from public-domain (CC0) field recordings, then ages it like a 1940s film soundtrack. See assets/sfx/CREDITS.md
Needs clones of buddingmonkey/FreeFirearmsSFXLibrary and karolpiczak/ESC-50 (only the clips marked CC0 are used).
Run: SND=/home/claude python3 tools/make_sfx.py"""
import numpy as np, os, subprocess, glob
from scipy.signal import butter, sosfilt, sosfiltfilt, fftconvolve, resample
from scipy.io import wavfile
SR=32000; H=os.path.dirname(os.path.abspath(__file__)); O=H+'/../assets/sfx'; S=os.environ.get('SND','/home/claude')
FF=S+'/buddingmonkey/freefirearmssfxlibrary/'; EA=S+'/karolpiczak/esc-50/audio/'
r=np.random.RandomState(44); T=lambda s:np.arange(int(SR*s))/SR; nz=lambda n:r.uniform(-1,1,n); USED=set(); C={}
def raw(p):
    if p not in C:
        b=subprocess.run(['ffmpeg','-v','error','-i',p,'-ac','1','-ar',str(SR),'-f','f32le','-'],capture_output=True,check=True).stdout; C[p]=np.frombuffer(b,'f4').astype('f8')
    return C[p]
def esc(k):
    p=glob.glob(EA+k+'-*.wav')[0]; USED.add(os.path.basename(p).rsplit('-',1)[0]); return raw(p)
gun=lambda f:raw(FF+'Prepared SFX/'+f+'.wav'); mst=lambda f:raw(FF+'Master Tracks/'+f+'.wav')
def f(x,lo=None,hi=None,o=2):
    if lo: x=sosfilt(butter(o,lo,'high',fs=SR,output='sos'),x)
    if hi: x=sosfilt(butter(o,min(hi,SR/2.1),'low',fs=SR,output='sos'),x)
    return x
def cut(x,t,d,pre=.004,fade=.25):
    """A slice starting at the attack nearest t."""
    i=int(t*SR); w=np.abs(x[max(0,i-int(.03*SR)):i+int(.07*SR)]); i=max(0,i-int(.03*SR))+int(np.argmax(w>w.max()*.25))-int(pre*SR); i=max(0,i)
    y=x[i:i+int(d*SR)].copy(); y=np.pad(y,(0,int(d*SR)-len(y))); k=int(len(y)*fade); y[-k:]*=np.cos(np.linspace(0,np.pi/2,k))**2; return y/max(1e-9,np.abs(y).max())
def rate(x,k): n=int(len(x)/k); return np.interp(np.arange(n)*k,np.arange(len(x)),x)
def env(t,a,d): return np.minimum(t/a,1)*np.exp(-np.maximum(t-a,0)/d)
def mix(*a):
    n=max(int(at*SR)+len(x) for x,g,at in a); y=np.zeros(n)
    for x,g,at in a: i=int(at*SR); y[i:i+len(x)]+=x*g
    return y
def field(x,s,wet,hi=2200,lo=140):
    """Open country: a few far echoes off woods and walls, then a dark wash."""
    n=int(SR*s); ir=f(nz(n),lo,hi)*np.exp(-np.arange(n)/SR/(s/4.5))*.5
    for d,g in((.09,.5),(.17,.42),(.31,.34),(.48,.22),(.74,.14)):
        i=int(SR*d*r.uniform(.9,1.1)); 
        if i<n-400: ir[i:i+400]+=f(nz(400),200,hi)*np.exp(-np.arange(400)/90)*g*6
    ir/=np.sqrt((ir**2).sum()); y=fftconvolve(x,ir); x=np.pad(x,(0,len(y)-len(x))); k=np.arange(len(y))/SR; return x+y*wet*.42*np.minimum(1,.35+k/.12)
def film(x,drive=1.9,lo=70,hi=7200,bump=.55):
    """Optical film track of the time: no deep bass, no air, a forward middle, and it saturates when it gets loud."""
    x=x/max(1e-9,np.abs(x).max()); x=f(x,lo,hi,2); x=x+f(x,1100,3200,1)*bump; x=x/np.abs(x).max(); x=np.tanh(x*drive+.06)-np.tanh(.06); return f(x,lo*.7,hi*1.1,1)
def save(n,x,g=.95,**k):
    x=film(x,**k); x=x/np.abs(x).max()*g; i=max(1,int(.0015*SR)); x[:i]*=np.linspace(0,1,i); i=min(len(x)//4,int(SR*.03)); x[-i:]*=np.linspace(1,0,i); wavfile.write(f'{O}/{n}.wav',SR,(x*32767).astype('<i2'))
def thump(d,f0,f1,k=.02): t=T(d*4); return np.sin(2*np.pi*np.cumsum(f1+(f0-f1)*np.exp(-t/k))/SR)*env(t,.002,d)
for p in glob.glob(O+'/*.wav'): os.remove(p)
# ---- guns: close microphone for the crack, far microphone for the body, chest thump, then the countryside
def shots(n,near,mid,dur,low,wet,tail,pitch=1.,lp=7200,drive=2.4,body=.8):
    for i,(a,b) in enumerate(zip(near,mid)):
        x=mix((rate(cut(gun(a[0]),a[1],dur*pitch),pitch),1.25,0),(rate(cut(gun(b[0]),b[1],dur*1.2*pitch,fade=.5),pitch*.93),body,.002),(thump(.045 if tail>1 else .016,190,low),.75 if tail>1 else .5,.001))
        save(f'{n}{i}',field(np.tanh(x*1.2),tail,wet) if tail else x,hi=lp,drive=drive)
A='1911/';B='1917/';G='Carl Gustav M45/';M='Mosin Nagant/';U='SKS/';K='AK-47/'
shots('shot_us_rifle',[(B+'B_24P',1.3),(B+'B_24P',6.73),(B+'B_24P',1.3)],[(B+'B_16P',.6),(B+'B_16P',5.97),(M+'M_26P',6.1)],.42,62,.42,1.4)
shots('shot_de_rifle',[(M+'M_21P',1.03),(M+'M_21P',5.01),(M+'M_21P',9.15)],[(M+'M_26P',1.13),(M+'M_26P',6.1),(M+'M_26P',10.74)],.42,70,.45,1.4,1.07)
shots('shot_carbine',[(U+'U_14P',3.57),(U+'U_14P',6.75),(U+'U_14P',10.21)],[(U+'U_19P',2.61),(U+'U_19P',8.01),(U+'U_19P',12.78)],.34,85,.32,1.1,1.1)
shots('shot_sniper',[('Arisaka/E_25P',.52),('Arisaka/E_25P',4.03)],[('Arisaka/E_18P',.38),('Arisaka/E_18P',4.48)],.5,55,.8,2.2,.96)
shots('shot_us_pistol',[(A+'A_42P',.94),(A+'A_42P',5.0)],[(A+'A_34P',1.54),(A+'A_34P',6.65)],.3,95,.45,1.1,.95)
shots('shot_de_pistol',[('Walther PPQ/X_39P',1.4),('Walther PPQ/X_39P',6.44)],[('Walther PPQ/X_31P',1.08),('Walther PPQ/X_31P',5.24)],.28,120,.42,1.0,1.02)
# automatic guns: short single rounds; their echo is a sound of its own, played when the burst ends
shots('shot_bar',[(B+'B_24P',1.3),(K+'C_28P',.61),(K+'C_28P',3.25)],[(B+'B_16P',.6),(K+'C_31P',.33),(B+'B_16P',5.97)],.2,66,.3,.22,.97)
shots('shot_mg42',[(M+'M_21P',1.03),(K+'C_28P',6.02),(M+'M_21P',9.15),(K+'C_28P',9.15)],[(M+'M_26P',1.13),(K+'C_31P',.33),(M+'M_26P',6.1),(K+'C_31P',4.41)],.11,92,.12,.1,1.24,8200,2.9,.6)
shots('shot_grease',[(A+'A_42P',.94),(A+'A_42P',5.0),(G+'G_31P',.31)],[(A+'A_34P',1.54),(G+'G_20P',.34),(A+'A_34P',6.65)],.17,88,.22,.2,.84,5600)
shots('shot_mp40',[(G+'G_31P',.31),(G+'G_31P',3.5),(G+'G_31P',6.72)],[(G+'G_20P',.34),(G+'G_20P',2.25),(G+'G_20P',5.26)],.16,110,.2,.18,1.04,6400)
for i,(a,t) in enumerate(((B+'B_16P',.6),(M+'M_26P',10.74),(K+'C_31P',4.41))):
    save(f'tail{i}',field(cut(gun(a),t,1.0,fade=.8)*.25,2.2,1.3,1500)[int(.05*SR):],.7,hi=3200,drive=1.1)
for i,(a,t) in enumerate(((B+'B_16P',.6),(M+'M_26P',1.13),(M+'M_26P',6.1),('Arisaka/E_18P',.38))): save(f'far{i}',field(f(cut(gun(a),t,.7,fade=.6),90,1500-120*i),2.6,1.5,1100),.8,hi=2400,drive=1.4)
for i,(a,t) in enumerate(((K+'C_31P',.33),(G+'G_20P',2.25))): save(f'farauto{i}',field(f(cut(gun(a),t,.16,fade=.6),110,1700),.35,.8,1200),.7,hi=2600,drive=1.4)
# ---- shells and grenades
def boom(i,far=False):
    sh=[('CD/H_21P',.46),('Model 12/K_22P',.84),('CD/H_21P',3.07)][i%3]; fw=[('2-117615-C',3.36),('2-117616-A',.77),('2-117615-B',.33)][i%3]
    x=mix((rate(cut(gun(sh[0]),sh[1],.6),.42),1.,0),(rate(cut(esc(fw[0]),fw[1],1.6,fade=.7),.55),.9,.004),(thump(.28,120,34,.05),1.2,.002),(f(cut(esc('5-156999-A'),1.18,3.2,fade=.8),40,420),.55,.05))
    if far: return field(f(x,45,520),3.0,1.2,420,50)
    gr=esc('4-117627-A'); deb=np.zeros(int(2.2*SR))
    for _ in range(26):
        g=rate(cut(gr,r.choice([.48,1.48,3.72]),.14,fade=.7),r.uniform(.8,1.9)); a=int(SR*r.triangular(.25,.55,1.9)); deb[a:a+len(g)]+=g[:len(deb)-a]*r.uniform(.05,.3)
    return field(np.tanh(mix((x,1.,0),(deb,.5,0))*1.5)*np.exp(-np.maximum(0,np.arange(max(len(x),len(deb)))/SR-.1)/.8),2.4,.55,1300,60)
for i in range(3): save(f'explosion{i}',boom(i),lo=38,hi=6000,drive=2.6,bump=.3)
for i in range(3): save(f'farboom{i}',boom(i,True),.85,lo=36,hi=900,drive=1.5,bump=0)
save('launcher',field(mix((rate(cut(gun('CD/H_21P'),.46,.4),.7),1.,0),(thump(.07,240,75),1.,0)),1.2,.5),hi=3600)
save('throw',mix((f(nz(int(.3*SR)),500,2400)*np.exp(-((T(.3)-.12)/.05)**2),1.,0),(cut(mst('1911/A_30'),.67,.12),.35,0)),.3,drive=1.2)
save('clink',mix((cut(mst('1911/A_19'),.7,.12),1.,0),(cut(mst('1911/A_30'),.67,.12),.5,.07)),.4)
# ---- handling, from the real mechanisms
b1,b2,b3,b4=[cut(mst('1917/'+k),t,.2) for k,t in(('B_1',.78),('B_3',.5),('B_5',.96),('B_6',.45))]
save('bolt',mix((b1,.7,0),(b2,1.,.12),(b3,1.,.36),(b4,.8,.52)),.5,lo=160,drive=1.4)
clip=cut(mst('SKS/U_0'),1.42,.3); slam=cut(mst('SKS/U_2'),.81,.35); back=cut(mst('SKS/U_1'),.88,.25); magin=cut(mst('AK-47/C_10'),.3,.25); magout=cut(mst('AK-47/C_11'),.3,.25); k2=cut(mst('AK-47/C_2'),.4,.45)
sin=cut(mst('Carl Gustav M45_Swedish K/G_8'),.52,.25); sout=cut(mst('Carl Gustav M45_Swedish K/G_9'),.46,.25); sb=cut(mst('Carl Gustav M45_Swedish K/G_2'),.94,.4)
rnd=[cut(mst('1917/B_0'),t,.16) for t in(.71,3.05,5.46,8.46,10.04)]; pin=cut(mst('1911/A_4'),.9,.25); pout=cut(mst('1911/A_3'),1.15,.25); rack=cut(mst('1911/A_24'),.26,.4); slide=cut(mst('1911/A_9'),.62,.25)
def hand(n,d,*ev): save(n,mix((np.zeros(int(d*SR)),0,0),*[(x,g,t) for x,g,t in ev]),.55,lo=160,drive=1.4)
hand('reload_clip',2.0,(back,.6,.25),(rnd[0],.5,.75),(clip,1.,1.25),(slam,1.1,1.62)); hand('reload_mag',2.3,(sout,.8,.3),(sin,1.,1.45),(sb,.9,1.85)); hand('reload_heavy',2.7,(magout,.9,.35),(magin,1.,1.7),(k2,1.,2.15))
hand('reload_belt',4.3,(k2,.8,.3),(magout,.9,.9),(rnd[1],.6,1.7),(rnd[2],.6,2.0),(rnd[3],.6,2.3),(magin,1.,3.0),(slam,1.,3.4),(sb,1.,3.8)); hand('reload_bolt',2.6,(b1,.7,.1),(b2,1.,.25),*[(q,.8,.65+.24*i) for i,q in enumerate(rnd)],(b3,1.,2.05),(b4,.8,2.25)); hand('reload_pistol',1.5,(pout,.9,.2),(pin,1.,.85),(slide,1.,1.2))
save('dry',cut(mst('1917/B_9'),.44,.14),.4,lo=200); save('draw',mix((cut(mst('1911/A_30'),.67,.14),.6,.02),(rack,.8,.12)),.35,lo=200); save('bipod',mix((magout,.8,0),(back,1.,.1)),.45,lo=160)
save('ui_click',cut(mst('1911/A_30'),.67,.1),.35,lo=250); save('ui_tab',cut(mst('1917/B_6'),.45,.16),.35,lo=200)
t=T(1.0); save('ping',mix((sum(a*np.sin(2*np.pi*h*t)*np.exp(-t/d) for h,a,d in((3120,1,.2),(4710,.55,.13),(6350,.25,.07))),.8,0),(cut(mst('1911/A_19'),.7,.1),.9,0)),.4,hi=7600,drive=1.1)
# ---- men
g1=esc('4-117627-A'); g2=esc('4-218304-B')
for i,(x,t) in enumerate(((g1,.48),(g1,1.48),(g1,3.72),(g2,.72),(g2,1.8),(g2,2.83))): save(f'step{i}',f(cut(x,t,.26,fade=.7),90,2600)+.35*np.pad(thump(.02,130,70),(0,int(.26*SR)))[:int(.26*SR)],.45,hi=3600,drive=1.2)
w1=esc('5-263501-A'); w2=esc('5-263490-A'); W=[int(np.argmax(np.abs(q[k*SR:(k+1)*SR])))/SR+k for q in(w1,w2) for k in(0,1,2)]
for i in range(3): q=[w1,w2,w1][i]; save(f'flesh{i}',mix((rate(cut(q,W[i],.2,fade=.7),.8),1.,0),(thump(.03,170,65),1.1,0)),.75,hi=3800)
save('gore',mix(*[(rate(cut([w1,w2][i%2],W[i],.3,fade=.8),.62+.07*i),1.-.12*i,.09*i) for i in range(5)],(thump(.05,150,55),1.,0)),.8,hi=3400); save('head',mix((cut(mst('1911/A_19'),.7,.12),.8,0),(rate(cut(w1,W[0],.25),.75),1.,.01)),.6)
def groan(n,k,t,d,p,g,drop=.12):
    x=esc(k); y=cut(x,t,d,.02,.6); m=len(y); pos=np.cumsum(np.linspace(p,p-drop,int(m/p)));  y=np.interp(pos[pos<m-1],np.arange(m),y); a=min(len(y),int(.03*SR)); y[:a]*=np.linspace(.2,1,a); save(n,field(f(y,120,3000),.7,.25),g,hi=3600,drive=1.8,bump=.8)
groan('pain0','4-169726-A',.38,.34,.86,.55);groan('pain1','5-209719-A',.09,.3,.8,.55);groan('pain2','4-155650-B',.25,.26,.84,.55);groan('pain3','3-146873-A',.12,.24,.9,.5)
groan('death0','4-169726-A',.38,.6,.7,.6,.25);groan('death1','4-155650-A',.86,.8,.72,.6,.22);groan('death2','4-155650-B',.25,.7,.68,.6,.2);groan('death3','5-209719-A',.09,.5,.66,.6,.22)
# ---- bullets landing and passing
def rico(f0,f1,d,vib): t=T(d); return np.sin(2*np.pi*np.cumsum(f1+(f0-f1)*np.exp(-t/(d*.4))+vib*np.sin(2*np.pi*31*t))/SR)*env(t,.004,d*.3)+.25*f(nz(len(t)),1500,5000)*env(t,.002,d*.12)
for i,(a,b,d,v) in enumerate(((3300,900,.75,60),(2600,1200,.6,110),(4100,1500,.9,40))): save(f'rico{i}',field(rico(a,b,d,v),1.0,.35),.5,hi=6000,drive=1.2)
for i in range(3):
    t=T(.2); save(f'whiz{i}',f(nz(len(t)),1500,6500)*np.exp(-((t-.03)/.008)**2)*1.5+f(nz(len(t)),900+300*i,4200)*np.exp(-((t-.07)/.035)**2)*.6,.6)
save('hit_dirt',mix((cut(g1,1.48,.2,fade=.7),1.,0),(thump(.025,180,80),.9,0)),.5,hi=3000); save('hit_stone',mix((cut(g2,.72,.14,fade=.7),1.,.004),(cut(mst('1911/A_30'),.67,.08),.7,0)),.5); save('hit_wood',mix((cut(mst('1917/B_6'),.45,.12),1.,0),(thump(.03,420,190,.01),1.,0)),.5,hi=3400)
save('bandage',mix((f(cut(esc('5-263490-A'),W[3],.4,fade=.6),900,5000),1.,0),(f(nz(int(.5*SR)),1500,5000)*np.exp(-((T(.5)-.3)/.06)**2),.5,.1)),.35,drive=1.1); save('power',mix((rack,1.,0),(cut(mst('1911/A_30'),.67,.12),.6,.3)),.35)
t=T(.42); save('radio',f(nz(len(t)),700,2600)*.5*(t<.4)+np.sin(2*np.pi*980*t)*((t>.05)&(t<.1))*.7+cut(mst('1911/A_30'),.67,.42)*.8,.35,lo=350,hi=2800)
# ---- weather and the front
def loop(n,x,g,fade=.7,**k): x=film(x,**({'drive':1.1}|k)); m=int(SR*fade); x[:m]=x[:m]*np.sqrt(np.linspace(0,1,m))+x[-m:]*np.sqrt(np.linspace(1,0,m)); x=x[:-m]; x=x/np.abs(x).max()*g; wavfile.write(f'{O}/{n}.wav',SR,(x*32767).astype('<i2'))
loop('rain',esc('4-161127-A')/.9+.5*esc('4-163264-A'),.5); loop('wind',f(esc('5-179496-A'),60,1500)+.5*f(esc('1-29532-A'),80,900),.6); loop('fire_loop',esc('4-164661-A')+.6*esc('4-181563-A'),.6); loop('engine',rate(esc('3-128160-A'),.92),.7,lo=45,hi=3000,drive=1.6)
for i,k in enumerate(('4-161519-A','4-156993-A','5-156999-A')): save(f'thunder{i}',np.pad(f(esc(k),32,2600),(0,SR)),.95,lo=34,hi=2600,drive=1.6,bump=.1)
n=int(38*SR); a=np.tile(f(esc('5-179496-A'),70,700),8)[:n]*.10
def put(x,at,g): i=int(at*SR); a[i:i+len(x)]+=x[:max(0,n-i)]*g
for _ in range(17): put(boom(r.randint(3),True)*1.,r.uniform(0,34),r.uniform(.05,.28))
for _ in range(15): put(field(f(cut(gun(B+'B_16P'),.6,.5,fade=.7),120,900),2.,1.5,700),r.uniform(0,35),r.uniform(.03,.10))
for _ in range(6):
    at=r.uniform(0,33); s=field(f(cut(gun(K+'C_31P'),.33,.12,fade=.6),150,850),.6,1.,700)
    for q in range(r.randint(5,14)): put(s,at+q*.062,.05)
cr=esc('5-214869-A'); put(f(cr,400,3000),6,1.6); put(f(esc('4-156227-A'),400,3000),22,2.0)
loop('ambience',a,.6,1.5,lo=40,hi=3000,bump=.1)
lic=[l.strip() for l in open('/tmp/esc_lic.txt',encoding='utf8',errors='replace')]
with open(O+'/CREDITS.md','w') as q:
    q.write('# Sound sources\nAll sources are public domain (CC0). Thank you to everyone below.\n\n- Guns and gun handling: The Free Firearm Sound Library by Ben Jaszczak and team, CC0 (mirror: github.com/buddingmonkey/FreeFirearmsSFXLibrary)\n- Orchestra: VSCO 2 Community Edition by Versilian Studios, CC0. The music itself was written for this game (tools/make_music.py)\n- Field recordings from freesound.org, as clipped in the ESC-50 data set. Only clips their authors released as CC0:\n')
    for k in sorted(USED):
        l=[x for x in lic if f'[{k}.ogg]' in x]; assert l and '[CC0]' in l[0],(k,l); q.write('  - '+l[0].split('clip derived from ')[1]+'\n')
print(len(glob.glob(O+'/*.wav')),'sounds',sum(os.path.getsize(p) for p in glob.glob(O+'/*.wav'))//1000,'kB')

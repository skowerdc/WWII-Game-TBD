"""The score, written for this game and played by VSCO 2 CE samples (CC0), then aged like a wartime film print. Run: SND=/home/claude python3 tools/make_music.py"""
import numpy as np, os, re, glob, subprocess
from scipy.signal import butter, sosfilt, fftconvolve
SR=32000; H=os.path.dirname(os.path.abspath(__file__)); O=H+'/../assets/music/'; V=os.environ.get('SND','/home/claude')+'/sgossner/vsco-2-ce/'
r=np.random.RandomState(6); N=dict(C=0,D=2,E=4,F=5,G=7,A=9,B=11); CA={}
def load(p):
    if p not in CA: CA[p]=np.frombuffer(subprocess.run(['ffmpeg','-v','error','-i',p,'-ac','1','-ar',str(SR),'-f','f32le','-'],capture_output=True,check=True).stdout,'f4').astype('f8')
    return CA[p]
def f(x,lo=None,hi=None,o=2):
    if lo: x=sosfilt(butter(o,lo,'high',fs=SR,output='sos'),x)
    if hi: x=sosfilt(butter(o,hi,'low',fs=SR,output='sos'),x)
    return x
class Inst:
    def __init__(s,pat,shift=12):
        s.z={}
        for p in sorted(glob.glob(V+glob.escape(pat.split('*')[0])+'*'+'*'.join(pat.split('*')[1:]))):
            m=re.search(r'_([A-G]#?)(\d)_',p)
            if m: s.z[N[m[1][0]]+('#' in m[1])+12*(int(m[2])+1)+shift]=load(p)
        assert s.z,pat
    def note(s,m,d,g=1.,att=.03,rel=.35):
        k=min(s.z,key=lambda q:abs(q-m)); x=s.z[k]; x=x[max(0,int(np.argmax(np.abs(x)>np.abs(x).max()*.03))-300):]; q=2**((m-k)/12); n=int((d+rel)*SR)
        pos=np.arange(n)*q; L=len(x)-1
        if pos[-1]>L: a,b=int(L*.35),int(L*.75); w=b-a; pos=np.where(pos<b,pos,a+w-np.abs((pos-b)%(2*w)-w))   # hold long notes by rocking through the middle
        y=np.interp(pos,np.arange(len(x)),x); y/=max(1e-9,np.abs(y).max()); e=np.ones(n); a=int(att*SR); e[:a]=np.linspace(0,1,a); a=int(rel*SR); e[-a:]=np.cos(np.linspace(0,np.pi/2,a))**2; return y*e*g
I=Inst                     # the library counts octaves one lower than usual, hence the shift of 12
horn=I('Brass/F Horn/sus/*_v2_1.wav'); tbn=I('Brass/Tenor Trombone/sus/*_v2_1.wav'); tbs=I('Brass/Tenor Trombone/stac/*_v4_rr1.wav'); tuba=I('Brass/Tuba/sus/*_v2_rr1_Mid.wav'); trp=I('Brass/Trumpet/sus/*_v3_rr1.wav')
cel=I('Strings/Cello Section/susvib/*_v3_1.wav'); spi=I('Strings/Cello Section/spic/*_v2_RR1.wav'); trc=I('Strings/Cello Section/trem/*_v2_1.wav'); trv=I('Strings/Violin Section/Trem/*_v2.wav'); vln=I('Strings/Violin Section/susVib/*_v2.wav'); bas=I('Strings/Solo Contrabass/SusVib/*_v3_rr1.wav'); trb=I('Strings/Solo Contrabass/Trem/*_v2_rr1.wav')
P='VSCO 1 Percussion/'; one=lambda p:(lambda x:x/np.abs(x).max())(load(V+p)); trim=lambda x:x[max(0,int(np.argmax(np.abs(x)>.05))-60):]
sn=[trim(one(P+'drums/snare/drum3_marching/snare3_'+k+'.wav')) for k in('f_1','f_2','mp_1','p_1','p_2','p_3','pp_1')]; bd=[trim(one(P+'drums/bass/'+k)) for k in('bdrum_ff_1.wav','bdrum_f_1.wav','bdrum_mp_1.wav')]; cy=trim(one(P+'varMetal/Cymbals/clash/crash_hit_ff_loose.wav')); sw=one(P+'varMetal/Cymbals/susp/susp_hit_softmall_roll2_cresc.wav')
tm={}
for i,m in enumerate((41.4,46.6,49.3,51.9,54.5),1): tm[m]=trim(one(f'Percussion/Timpani/Timpani{i}_Hit_v3_rr1_Sum.wav'))      # measured pitches
def timp(m,g=1.): k=min(tm,key=lambda q:abs(q-m)); x=tm[k]; p=2**((m-k)/12); return np.interp(np.arange(int(len(x)/p))*p,np.arange(len(x)),x)*g
class Song:
    def __init__(s,beats,bpm,tail=3.): s.b=60/bpm; s.len=int(beats*s.b*SR); s.x=np.zeros(s.len+int(tail*SR))
    def put(s,beat,y,g=1.): i=max(0,int((beat*s.b+r.uniform(-.008,.008))*SR)); y=y[:max(0,len(s.x)-i)]; s.x[i:i+len(y)]+=y*g
    def line(s,ins,at,notes,g,**k):
        for m,d in notes:
            if m: s.put(at,ins.note(m,d*s.b*.97,g*r.uniform(.92,1.),**k))
            at+=d
    def chord(s,ins,at,ms,d,g,**k):
        for m in ms: s.put(at,ins.note(m,d*s.b,g,**k))
    def roll(s,at,beats,a,b):
        n=int(beats*s.b*19)
        for i in range(n): s.put(at+beats*i/n,sn[3+i%3][:int(.16*SR)],a+(b-a)*i/n)
def hall(x,s=2.3,wet=.55): n=int(SR*s); ir=f(r.normal(size=n),160,3000)*np.exp(-np.arange(n)/SR/(s/6.5)); ir[:int(.018*SR)]=0; ir/=np.sqrt((ir**2).sum()); return np.concatenate([x,np.zeros(n)])+wet*fftconvolve(np.concatenate([x,np.zeros(n)]),ir)[:len(x)+n]
def old(x,hiss=.0035):
    """1940s print: narrow band, squashed, a little wow, hiss and dust."""
    x=x/np.abs(x).max(); x=f(x,85,5200,2); x=x+f(x,900,2600,1)*.5; e=np.sqrt(f(x**2,None,4,1).clip(1e-6)); x=x/(e+.10); x=np.tanh(x/np.abs(x).max()*2.0); n=len(x); t=np.arange(n)/SR; w=4.5*np.sin(2*np.pi*.55*t)+1.2*np.sin(2*np.pi*5.1*t); x=np.interp(np.arange(n)+w,np.arange(n),x)
    x+=f(r.normal(size=n),600,5000)*hiss
    for i in r.randint(0,n-60,int(n/SR*2.2)): x[i:i+40]+=np.exp(-np.arange(40)/7)*r.choice([-1,1])*r.uniform(.01,.06)
    return x
def write(n,s,loop,g=.85):
    x=hall(s.x)
    if loop: L=s.len; y=x[:L].copy(); t=x[L:L*2]; y[:len(t)]+=t; y=np.tile(y,2); y=old(y); k=L//2; y=y[k:k+L]; m=int(.01*SR); 
    else: y=old(x,.002); e=np.where(np.abs(y)>.012)[0][-1]; y=y[:e]; m=int(1.2*SR); y[-m:]*=np.linspace(1,0,m)
    y=y/np.abs(y).max()*g; subprocess.run(['ffmpeg','-y','-v','error','-f','f32le','-ar',str(SR),'-ac','1','-i','-','-c:a','libvorbis','-q:a','4',O+n+'.ogg'],input=y.astype('f4').tobytes(),check=True); print(n,round(len(y)/SR,1),'s')
D,Eb,E_,F_,G_,A_,Bb,C_=62,63,64,65,67,69,70,72
# ---- title: "The Long Road", a slow march in D minor, 24 bars
s=Song(96,74); ch={'d':(38,[50,57,62,65]),'B':(34,[50,58,62,65]),'A':(33,[49,57,61,64]),'g':(31,[50,55,58,62]),'F':(41,[48,57,60,65]),'C':(36,[48,55,60,64])}
prog='dddd'+'ddBAdgAd'+'FCgBdgAd'+'dBgA'
for b,c in enumerate(prog):
    at=b*4; lo,mid=ch[c]; big=12<=b<20; s.put(at,bas.note(lo,4*s.b,.5 if not big else .7)); s.chord(cel,at,mid[:2],4,.20 if b<12 else .32,att=.2); s.put(at,timp(lo+12,.55 if not big else .85)); s.put(at,bd[2 if b<4 else 1],.6 if not big else .9); s.put(at+2,bd[2],.4)
    if b>=4: s.chord(tbn,at,[m-(12 if m>62 else 0) for m in mid[1:3]],4,.13 if not big else .24,att=.12); s.put(at,tuba.note(lo+(12 if lo<34 else 0),3.8*s.b,.28 if not big else .45,att=.08))
    if big: s.chord(trv,at,[m+12 for m in mid[2:]],4,.12,att=.3)
    q=.16 if b<4 else (.24 if not big else .4)       # drum cadence: tap, tap-a-tap, roll into the next bar
    for t,a in((0,1.),(1,.6),(1.5,.45),(1.75,.5),(2,.9),(3,.6)): s.put(at+t,sn[(0 if a>.8 else 2)][:int(.3*SR)],q*a)
    s.roll(at+3.25,.75,q*.25,q*.7)
s.line(horn,16,[(D,2),(A_-12,1),(D,1),(F_,2.5),(E_,.5),(D,1),(D,1.5),(F_,.5),(Bb,2),(A_,3),(0,1),(A_,1.5),(G_,.5),(F_,1),(E_,1),(D,2),(G_,2),(F_,1),(E_,1),(61,2),(D,4)],.55,att=.05)
tune=[(A_,2),(C_,1),(A_,1),(G_,2.5),(F_,.5),(E_,1),(Bb,2),(A_,1),(G_,1),(F_,2),(D,2),(A_,2),(74,2),(Bb,1.5),(A_,.5),(G_,1),(F_,1),(E_,2),(61,1),(E_,1),(D,4)]
s.line(trp,48,tune,.5,att=.04); s.line(horn,48,[(m-12 if m else 0,d) for m,d in tune],.4,att=.05); s.line(vln,48,[(m+12,d) for m,d in tune],.22,att=.1)
s.line(tbn,80,[(50,2),(49,2),(50,4),(55,4),(49,4)],.35,att=.1); s.put(48,cy,.35); s.put(45.5,sw,.3); write('title',s,True)
# ---- waiting: low tremolo, a heartbeat on the timpani, a far horn
s=Song(64,60); 
for b in range(16):
    c=[38,38,39,38,38,36,37,38][b%8]; s.put(b*4,trb.note(c,4*s.b,.35,att=.8,rel=1.2)); s.put(b*4,trc.note(c+12,4*s.b,.16+.08*(b%4==3),att=1.2,rel=1.2)); s.put(b*4,timp(38,.35)); s.put(b*4+.5,timp(38,.22))
    if b%4==2: s.put(b*4,trv.note([74,75,73,74][b//4],7*s.b,.07,att=2.,rel=2.))
    if b%4==3: s.roll(b*4+2,2,.02,.12)
s.line(horn,20,[(50,3),(53,1),(52,4)],.22,att=.3); s.line(horn,44,[(50,2),(51,2),(50,4)],.22,att=.3); s.line(tbn,56,[(38,6)],.2,att=1.); write('tension',s,True)
# ---- battle: driving low strings, brass stabs, snare
s=Song(128,126); 
for b in range(32):
    at=b*4; root=[38,38,38,41,38,38,43,42][(b//2)%8] if b<24 else [34,34,36,36,38,38,37,37][b-24]
    for i in range(8): s.put(at+i*.5,spi.note(root+12+(12 if i in(3,6) else 0)+(1 if i==5 else 0),.18,.42 if i%4 else .62,att=.004,rel=.12))
    s.put(at,bas.note(root,3.6*s.b,.4)); s.put(at,timp(root+12 if root<43 else root,.7)); s.put(at+2.5,timp(root+12 if root<43 else root,.45)); s.put(at,bd[1],.6)
    for t,a in((0,.8),(.5,.35),(.75,.35),(1,.6),(1.5,.35),(2,.8),(2.5,.35),(2.75,.35),(3,.6),(3.5,.45)): s.put(at+t,sn[0 if a>.7 else 2][:int(.2*SR)],.30*a)
    if b%2==1 and b>3: s.chord(tbs,at+1.5,[root+12,root+15 if root!=34 else root+16,root+19],.4,.30,att=.004); s.chord(tbs,at+2.5,[root+12,root+18,root+20],.4,.28,att=.004)
    if b%8==7: s.roll(at+2,2,.05,.35); s.put(at+4,cy,.22)
th=[(50,3),(53,1),(52,2),(50,2),(56,4),(55,4)]
s.line(horn,32,th+[(50,3),(53,1),(57,2),(56,2),(55,6),(0,2)],.48,att=.03); s.line(horn,64,[(m+7 if m else 0,d) for m,d in th]+[(62,4),(61,4),(62,8)],.5,att=.03); s.line(tuba,64,[(38,8),(41,8),(38,8),(37,8)],.4,att=.05); s.line(trp,96,[(65,4),(62,4),(64,4),(60,4),(65,2),(67,2),(69,4),(73,8)],.42,att=.03); write('battle',s,True)
# ---- the ends and the short calls
s=Song(24,92,3); s.roll(0,2,.1,.6)
for at,m,c,d in((2,65,[41,53,57,60],1.5),(3.5,65,[41,53,57,60],.5),(4,72,[41,57,60,65],2),(6,69,[38,53,57,62],1),(7,70,[34,53,58,62],1),(8,72,[41,53,60,65],1.5),(9.5,72,[41,53,60,65],.5),(10,74,[34,58,62,65],2),(12,72,[36,55,60,64],2),(14,77,[41,57,60,65],6)): s.put(at,trp.note(m,d*s.b,.6,att=.02)); s.put(at,horn.note(m-12,d*s.b,.45,att=.02)); s.chord(tbn,at,c[1:],d,.26,att=.02); s.put(at,tuba.note(c[0] if c[0]>34 else c[0]+12,d*s.b,.45,att=.03)); s.put(at,timp(c[0]+12 if c[0]<41 else c[0],.8)); s.put(at,bd[0],.6)
s.put(14,cy,.6); s.roll(14,4,.3,.05); write('victory',s,False)
s=Song(26,58,3)
for at,m,c,d in((0,62,[38,50,57,53],3),(3,60,[36,48,55,52],1),(4,58,[34,50,53,46],3),(7,57,[33,49,52,45],1),(8,55,[31,46,50,43],3),(11,53,[38,45,50,41],1),(12,52,[33,45,49,43],4),(16,50,[38,45,50,41],7)): s.put(at,horn.note(m,d*s.b,.55,att=.08)); s.chord(cel,at,[x for x in c[1:]],d,.28,att=.2); s.put(at,bas.note(c[0],d*s.b,.5)); s.put(at,tuba.note(max(c[0],34),d*s.b,.25,att=.15)); s.put(at,timp(c[0]+12 if c[0]<41 else c[0],.5)); s.put(at,bd[1],.6)
write('defeat',s,False)
def call(n,bpm,ev,drum): 
    s=Song(6,bpm,1.5)
    for at,ins,m,d,g in ev: s.put(at,ins.note(m,d*s.b,g,att=.015))
    for at,x,g in drum: s.put(at,x,g)
    write(n,s,False,.7)
call('taken',120,[(0,trp,65,.4,.5),(.5,trp,65,.4,.5),(1,trp,69,1.6,.6),(0,horn,57,.9,.4),(1,horn,60,1.6,.5),(1,tbn,53,1.6,.4),(1,tuba,41,1.6,.4)],[(0,sn[0],.5),(.5,sn[1],.5),(1,sn[0],.7),(1,timp(41),.7)])
call('lost',90,[(0,horn,57,.9,.55),(1,horn,56,.9,.5),(2,horn,50,1.8,.55),(2,tbn,41,1.8,.4),(2,tuba,38,1.8,.45)],[(0,timp(45),.6),(2,timp(38),.8),(2,bd[0],.6)])
call('alarm',132,[(0,tbs,50,.3,.6),(0,tbs,56,.3,.6),(.5,tbs,50,.3,.6),(.5,tbs,56,.3,.6),(1,tbn,51,1.4,.55),(1,tbn,57,1.4,.55),(1,tuba,39,1.4,.5)],[(0,sn[0],.6),(.5,sn[0],.6),(1,sn[1],.8),(1,timp(39),.9)])

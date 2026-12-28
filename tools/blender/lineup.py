import sys;from kit import *
q=int(sys.argv[1]);reset()
light(sun=(math.radians(50),0,math.radians(-35)),e=5.2,ss=.9)
g=mat('gnd',(.2,.17,.12),(.11,.09,.065),scale=1.3,bump=.8,bscale=14)
bm=bmesh.new();bmesh.ops.create_grid(bm,x_segments=2,y_segments=2,size=40);fin(bm,'g',g)
gm=mat('grass',(.13,.16,.045),(.07,.09,.03),trans=True,info=True);T=tuft('t',gm)
for i in range(500):
    x,y=R.uniform(-9,9),R.uniform(1.0,9);inst(T,(x,y,0),R.uniform(0,6),R.uniform(.6,1.3))
st=mat('stone2',(.34,.3,.24),(.2,.175,.14),scale=1.2,bump=.7,bscale=9)
L=[]
for i in range(44):
    for k in range(5): L.append(((-10+i*.46+(k%2)*.23,2.2+R.gauss(0,.02),k*.25+.12),(.45,.4,.245),(0,0,R.gauss(0,.03))))
boxes('wall',L,st,.02)
lm=mat('leaf',(.10,.13,.035),(.05,.07,.02),trans=True,info=True);C=leafclump('c',lm,420,.075)
for i in range(220): inst(C,(R.uniform(-11,11),R.uniform(3.2,5.2),R.uniform(.3,3.2)),R.uniform(0,6),R.uniform(.5,.9))
us=['rifle','lmg','gren','medic','sniper']
for i,u in enumerate(us): inst(soldier('US',u,'ready'),(-4.1+i*.9,0,0),math.pi+.25+R.uniform(-.1,.1))
for i,u in enumerate(us[::-1]): inst(soldier('DE',u,'ready'),(.5+i*.9,0,0),math.pi-.25+R.uniform(-.1,.1))
hazegroup((.5,.51,.47),.006)
camera((0,-9.8,1.35),(0,0,1.02),37)
render('lineup.png',1600*q//100,700*q//100,int(sys.argv[2]))

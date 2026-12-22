# The twelve districts as poster dioramas (Dec 22, 2026). Each place returns four meshes: what always stands there (m),
# the ground (g), what the regime put up (t: only while it holds the place) and what your people put up (f: once it is free).
# A vertex colour is a role, not a colour: grey = this district's paper (darker = more ink), green = its accent, red = ours,
# blue = theirs. place.gdshader turns roles into the district's inks. Then shoot.gd photographs each one.
#   python3 tools/districts/places.py /tmp/places [id ...]      (needs numpy, trimesh, embreex)
import sys,os;sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *
r=np.random.default_rng(4)
PAPER=np.array([.9,.9,.9]);MID=np.array([.55,.55,.55]);DARK=np.array([.2,.2,.2])   # grey = paper, darker = more ink
ACC=np.array([0,1.,0]);ACD=np.array([0,.55,0]);RED=np.array([1.,0,0]);SLATE=np.array([0,0,1.])
def ball(m,p,R_,c): 
    t=np.linspace(-np.pi/2,np.pi/2,7);lathe(m,np.c_[np.cos(t)*R_,np.sin(t)*R_],p,c,10,g=0)
def b(m,s,p,c,rot=None,ch=.015,em=0): box(m,s,p,c,rot,ch=ch,step=.6,g=0,em=em)
def flag(m,x,y,z,h=1.6,c=None,s=1.0):
    """a flag on a pole, caught mid-wave"""
    c=RED if c is None else c;tube(m,[(x,y,z),(x,y+h*s,z)],.03*s,DARK,6,g=0);a=9;xs=np.linspace(0,1.15*s,a);V=[]
    for q in(0,.7*s): V+=[[x+u,y+h*s-.03-q-.12*u,z+.13*np.sin(u*5/s)*u/s] for u in xs]
    F=[];[F.extend([[i,i+1,a+i+1],[i,a+i+1,a+i]]) for i in range(a-1)];m.add(V,np.tile([0,.2,1.],(2*a,1)),c,0,F,0)
def banner(m,x,y,z,w,h,c,tail=.4):
    """a hanging banner with a swallow tail, top centre at x,y"""
    V=np.array([[x-w/2,y,z],[x+w/2,y,z],[x+w/2,y-h,z],[x,y-h+tail,z],[x-w/2,y-h,z]]);m.add(V,np.tile([0,0,1.],(5,1)),c,0,[[0,3,1],[0,4,3],[1,3,2]],0);tube(m,[(x-w/2-.1,y,z),(x+w/2+.1,y,z)],.05,DARK,6,g=0)
def bunt(m,x0,x1,y,sag,z,n=15):
    tube(m,[(x0+(x1-x0)*i/12,y-sag*np.sin(np.pi*i/12),z) for i in range(13)],.016,DARK,5,g=0)
    for i in range(n):
        t=(i+.5)/n;x=x0+(x1-x0)*t;yy=y-sag*np.sin(np.pi*t);w=(x1-x0)/n*.42;m.add([[x-w,yy,z],[x+w,yy,z],[x,yy-2.3*w,z]],np.tile([0,0,1.],(3,1)),RED if i%2==0 else PAPER,0,[[0,2,1]],0)
def cam(m,x,y,z,sg,s=1.0):
    """one of their cameras on a pole, looking toward sg"""
    tube(m,[(x,0,z),(x,y,z)],.07*s,DARK,8,g=0);tube(m,[(x,y-.1*s,z),(x+sg*.5*s,y+.1*s,z+.15*s)],.045*s,DARK,6,g=0);b(m,(.38*s,.34*s,.8*s),(x+sg*.72*s,y+.02*s,z+.3*s),SLATE,R(16,sg*38,0));b(m,(.25*s,.25*s,.1*s),(x+sg*.97*s,y-.1*s,z+.62*s),RED,R(16,sg*38,0))
def barrier(m,x,z,w=2.2,ry=0):
    Rm=R(0,ry,0);P=lambda p:np.array([x,0,z])+Rm@np.array(p,float)
    for y in(.25,1.05): b(m,(w,.07,.07),P((0,y,0)),SLATE,Rm)
    n=int(w/.2);[b(m,(.035,.8,.035),P((-w/2+(i+.5)*w/n,.65,0)),SLATE,Rm) for i in range(n)];[b(m,(.07,.07,.7),P((q*w*.4,.05,0)),SLATE,Rm) for q in(-1,1)]
def windows(m,x0,x1,y0,y1,z,nx,ny,lit,w=.55,h=.62,sill=True):
    """a grid of windows on a wall facing +z"""
    for i in range(nx):
        for j in range(ny):
            x=x0+(i+.5)*(x1-x0)/nx;y=y0+(j+.5)*(y1-y0)/ny;W=(x1-x0)/nx*w;H=(y1-y0)/ny*h;on=r.random()<lit
            b(m,(W,H,.06),(x,y,z),DARK);b(m,(W*.8,H*.86,.08),(x,y,z),ACC if on else MID*.7,em=.7 if on else 0);b(m,(.03,H,.1),(x,y,z),DARK)
            if sill: b(m,(W*1.2,.06,.14),(x,y-H/2-.03,z+.03),PAPER)
def wave(g,x0,x1,z0,z1,step=.55):
    for k,z in enumerate(np.arange(z0,z1,step)):
        xs=np.arange(x0,x1,.35);y=.02+.03*np.sin(xs*2.1+k*1.7);off=.16*np.sin(xs*1.3+k*2.3);w=.11+.07*np.sin(xs*.9+k)
        V=np.r_[np.c_[xs,y,z+off-w],np.c_[xs,y,z+off+w]];a=len(xs);F=[];[F.extend([[i,i+1,a+i+1],[i,a+i+1,a+i]]) for i in range(a-1)];g.add(V,np.tile([0,1.,0],(2*a,1)),ACC if k%3 else PAPER,0,F,0)
def floor(g,c,x=16,z0=-46,z1=9,step=1.0): grid(g,np.array([-x,0,z0]),np.array([2.*x,0,0]),np.array([0,0,z1-z0]),np.array([0,1.,0]),c,step)
def crate(m,x,y,z,w=.6,c=MID):
    for sx in(-1,1): b(m,(.03,.24,w*.7),(x+sx*w/2,y+.12,z),c);b(m,(w,.08,.03),(x,y+.07,z+sx*w*.35),c);b(m,(w,.08,.03),(x,y+.19,z+sx*w*.35),c)
    b(m,(w,.03,w*.7),(x,y+.02,z),c)
def market():
    m=M();g=M()
    grid(g,np.array([-14,0,-26.]),np.array([28.,0,0]),np.array([0,0,34.]),np.array([0,1.,0]),PAPER,.8)
    for x in np.arange(-13,13,1.4):   # paving lines
        b(g,(.03,.012,32),(x,0,-10),DARK)
    # long tin roof on posts, open in the middle
    a=np.array
    for sg in(-1,1):
        corr(m,a([sg*1.1,6.1,-24.]),a([0,0,30.]),a([sg*5.6,-2.2,0]),a([sg*.36,.93,0]),MID,pitch=.42,depth=.07,g=0,sv=1.2)
        corr(m,a([sg*1.1,6.06,-24.]),a([0,0,30.]),a([sg*5.6,-2.2,0]),a([-sg*.36,-.93,0]),MID,pitch=.42,depth=.07,g=0,sv=1.2)
        for z in np.arange(-22,4,4.4):
            tube(m,[(sg*3.4,0,z),(sg*3.4,5.1,z)],.09,DARK,8,g=0);tube(m,[(sg*3.4,4.2,z),(sg*1.2,6.0,z)],.05,DARK,6,g=0);tube(m,[(sg*3.4,4.2,z),(sg*5.6,4.4,z)],.05,DARK,6,g=0)
        tube(m,[(sg*1.1,6.0,-24),(sg*1.1,6.0,6)],.07,DARK,6,g=0)
    for z in np.arange(-22,4,4.4): tube(m,[(-1.1,6.0,z),(1.1,6.0,z)],.06,DARK,6,g=0)
    # stalls down both sides
    for sg in(-1,1):
        for k,z in enumerate(np.arange(1.2,-20,-3.0)):
            x=sg*3.0;f=ACC if (k+(sg>0))%2==0 else RED
            b(m,(1.3,.08,2.3),(x,.92,z),MID);[b(m,(.07,.9,.07),(x+sx*.55,.45,z+sz*1.05),DARK) for sx in(-1,1) for sz in(-1,1)]
            b(m,(.04,.5,2.3),(x-sg*.64,.66,z),PAPER)
            n=8
            for i in range(n):   # striped awning, sloping to the aisle, with a scalloped edge
                zz=z-1.25+(i+.5)*2.5/n;c=f if i%2==0 else PAPER
                b(m,(1.5,.03,2.5/n),(x-sg*.25,2.45,zz),c,R(0,0,sg*20),ch=.004);tube(m,[(x-sg*.96,2.19-.0,zz),(x-sg*.96,2.0,zz)],[2.5/n/2,2.5/n/2*.55],c,8,g=0)
            for sz in(-1,1): tube(m,[(x+sg*.45,.9,z+sz*1.15),(x+sg*.45,2.72,z+sz*1.15)],.03,DARK,6,g=0);tube(m,[(x-sg*.6,.9,z+sz*1.15),(x-sg*.9,2.2,z+sz*1.15)],.025,DARK,6,g=0)
            for i in range(3):
                zc=z-.75+i*.75;crate(m,x-sg*.1,.96,zc,.62)
                c=[ACC,RED,PAPER,ACD][(i+k)%4]
                for q in range(9): ball(m,(x-sg*.1+(q%3-1)*.17,1.12+.05*(q%2),zc+(q//3-1)*.14),.095,c)
            b(m,(.03,.34,.5),(x-sg*.72,1.32,z+(-.75 if k%2 else .75)),PAPER,R(0,0,sg*8))   # price board
            b(m,(.035,.05,.34),(x-sg*.745,1.38,z+(-.75 if k%2 else .75)),DARK,R(0,0,sg*8));b(m,(.035,.05,.22),(x-sg*.745,1.27,z+(-.75 if k%2 else .75)),RED,R(0,0,sg*8))
    # the big hanging scale
    tube(m,[(0.2,6.0,-2.0),(0.2,4.5,-2.0)],.03,DARK,6,g=0);lathe(m,[(0,-.06),(.46,-.06),(.46,.06),(0,.06)],(.2,4.1,-2.0),PAPER,24,g=0,rot=R(90,0,0));lathe(m,[(.44,-.09),(.52,-.09),(.52,.09),(.44,.09)],(.2,4.1,-2.0),DARK,24,g=0,rot=R(90,0,0))
    b(m,(.05,.36,.02),(.27,4.2,-1.92),RED,R(0,0,-24));tube(m,[(.2,3.6,-2.0),(.2,3.3,-2.0)],.02,DARK,5,g=0)
    for sx in(-1,1): tube(m,[(.2,3.35,-2.0),(.2+sx*.42,2.95,-2.0)],.012,DARK,5,g=0)
    lathe(m,[(0,-.12),(.3,-.1),(.45,0),(.47,0)],(.2,2.95,-2.0),ACC,20,g=0);[ball(m,(.2+dx,2.95,-2.0+dz),.11,RED) for dx,dz in((-.12,0),(.12,.05),(0,-.1),(.02,.14))]
    # bunting and hanging tags
    for z in(-5.5,-10,-14.5):
        for i in range(13):
            t=i/12;x=-3.2+6.4*t;y=4.6-.6*np.sin(np.pi*t);c=[ACC,PAPER,RED][i%3]
            V=np.array([[x-.16,y,z],[x+.16,y,z],[x,y-.36,z]]);m.add(V,np.tile([0,0,1.],(3,1)),c,0,[[0,2,1]],0)
    for i in range(5): crate(m,-1.3+.0*i,.0+.26*(i%3),2.6+.55*(i//3),.6)
    [ball(m,(-1.3+(q%3-1)*.17,.95,2.6+(q//3-1)*.14),.1,ACC) for q in range(9)]
    t=M();f=M();cam(t,4.6,3.9,-1.0,-1);bunt(f,-3.2,3.2,4.9,.4,-2.2);flag(f,-2.6,4.2,1.2,1.5);flag(f,1.9,4.4,-7,1.6)
    return m,g,t,f
def lantern(m,x,y,z,s=1,c=None):
    c=ACC if c is None else c
    lathe(m,[(0,-.30*s),(.12*s,-.30*s),(.24*s,-.16*s),(.27*s,0),(.24*s,.16*s),(.12*s,.30*s),(0,.30*s)],(x,y,z),c,14,g=0)
    m.em[-1][:]=.7
    lathe(m,[(0,.3*s),(.12*s,.3*s),(.12*s,.36*s),(0,.36*s)],(x,y,z),DARK,10,g=0);lathe(m,[(0,-.36*s),(.1*s,-.36*s),(.1*s,-.3*s),(0,-.3*s)],(x,y,z),DARK,10,g=0)
def tall(m,x,z,w,d,h,sg,lean,c):
    Rm=R(0,0,lean);o=np.array([x,0,z]);P=lambda p:o+Rm@np.array(p,float)
    b(m,(w,h,d),P((0,h/2,0)),c,Rm)
    for s2 in(-1,1): b(m,(.12,w*.86,d*1.06),P((s2*w*.26,h+w*.27,0)),DARK,Rm@R(0,0,s2*52))   # gable roof
    b(m,(w*.5,w*.42,d*.98),P((0,h+w*.18,0)),c,Rm@R(0,0,45),ch=.01)
    face=-sg*w/2
    fl=int(h/1.15)
    for j in range(fl):
        for i in range(max(1,int(d/.85))):
            zz=-d/2+(i+.5)*d/max(1,int(d/.85));lit=r.random()<.62;y=.95+j*1.1
            if j==0 and i==0: b(m,(.06,1.5,.62),P((face,.75,zz)),RED,Rm);continue
            b(m,(.05,.74,.5),P((face,y,zz)),DARK,Rm);b(m,(.07,.62,.38),P((face,y,zz)),ACC if lit else MID,Rm,em=.7 if lit else 0);b(m,(.09,.62,.03),P((face,y,zz)),DARK,Rm);b(m,(.09,.03,.38),P((face,y,zz)),DARK,Rm)
            b(m,(.12,.05,.62),P((face-sg*.04,y-.4,zz)),PAPER,Rm)
    for j in range(1,fl): b(m,(.05,.05,d),P((face-sg*.02,.35+j*1.1,0)),DARK,Rm)
def lanternrow():
    m=M();g=M()
    grid(g,np.array([-12,0,-30.]),np.array([24.,0,0]),np.array([0,0,38.]),np.array([0,1.,0]),MID,.8)
    for z in np.arange(-24,6,.62):
        for x in np.arange(-1.9,2.0,.62): b(g,(.55,.05,.52),(x+(.31 if int(round(z/.62))%2 else 0),.0,z),PAPER if r.random()<.6 else MID,ch=.05)
    for sg in(-1,1):
        z=3.6
        for k in range(9):
            d=r.uniform(2.1,2.9);h=r.uniform(4.6,7.4);w=3.2;z-=d;tall(m,sg*(3.9+r.uniform(-.15,.25)),z+d/2,w,d*.97,h,sg,sg*r.uniform(1,4.5),[PAPER,MID,ACD,PAPER][(k+(sg>0))%4])
            if k%2==0:   # hanging signs
                y=2.7;b(m,(.9,.06,.05),(sg*2.0,y+.5,z+.3),DARK);b(m,(.7,.62,.06),(sg*1.75,y+.12,z+.3),[RED,ACC,PAPER][k%3])
    # strings of lanterns across the street
    for k,z in enumerate((2.2,-.6,-3.6,-7,-11,-15)):
        y0=5.0+.25*k;n=7
        pts=[(-2.6+5.2*i/14,y0-1.1*np.sin(np.pi*i/14),z+.5*np.sin(k)) for i in range(15)];tube(m,pts,.014,DARK,5,g=0)
        for i in range(n):
            t=(i+.7)/(n+.4);lantern(m,-2.6+5.2*t,y0-1.1*np.sin(np.pi*t)-.34,z+.5*np.sin(k),.95 if k<3 else 1.1,RED if (i+k)%5==0 else ACC)
    # the university dome at the top of the street
    z=-25;b(m,(8.5,5.5,3),(0,2.7,z),PAPER);[tube(m,[(-3.2+i*1.07,1.0,z+1.9),(-3.2+i*1.07,4.8,z+1.9)],.26,PAPER,12,g=0) for i in range(7)];b(m,(8.0,.6,1.2),(0,5.1,z+1.8),PAPER)
    lathe(m,[(2.9,0),(2.9,1.2),(2.6,2.4),(1.9,3.5),(.9,4.2),(.4,4.4),(.4,5.4),(.1,5.8),(0,6.6)],(0,5.5,z),ACD,24,g=0)
    [b(m,(.12,1.0,.12),(2.95*np.cos(t),6.1,z+2.95*np.sin(t)),DARK) for t in np.linspace(0,np.pi,9)]
    for i in range(4): b(g,(5+i*.6,.2,.6),(0,.1+.2*(3-i),-20+i*.6),PAPER)
    t=M();f=M();cam(t,1.9,3.3,1.2,-1);cam(t,-1.9,3.5,-5,1);bunt(f,-2.3,2.3,3.9,.7,-1.6);banner(f,0,5.2,-22.3,1.4,3.4,RED)
    return m,g,t,f
def villa(m,x,z,s=1):
    b(m,(3.4*s,2.1*s,2.4*s),(x,1.05*s,z),PAPER);[b(m,(3.9*s,.1,1.75*s),(x,2.55*s,z+q*.72*s),ACD,R(q*36,0,0)) for q in(-1,1)];b(m,(3.3*s,1.0*s,1.6*s),(x,2.2*s,z),PAPER)
    b(m,(.62*s,1.2*s,.08),(x,.6*s,z+1.22*s),RED);b(m,(1.1*s,.08,.5*s),(x,1.35*s,z+1.4*s),PAPER);[tube(m,[(x+q*.45*s,0,z+1.6*s),(x+q*.45*s,1.32*s,z+1.6*s)],.05*s,PAPER,8,g=0) for q in(-1,1)]
    for q in(-1.15,1.15): b(m,(.62*s,.7*s,.06),(x+q*s,1.15*s,z+1.22*s),DARK);b(m,(.52*s,.6*s,.08),(x+q*s,1.15*s,z+1.22*s),SLATE*.0+MID);b(m,(.03,.6*s,.1),(x+q*s,1.15*s,z+1.22*s),PAPER)
    b(m,(.36*s,1.2*s,.36*s),(x+1.1*s,3.0*s,z-.3*s),PAPER)
def cone(m,x,z,h): tube(m,[(x,0,z),(x,.4,z)],.07,DARK,6,g=0);lathe(m,[(0,0),(.5,.02),(.42,h*.35),(.24,h*.7),(0,h)],(x,.35,z),ACC,14,g=0)
def brightwater():
    m=M();g=M();t=M();f=M()
    grid(g,np.array([-26,0,-46.]),np.array([52.,0,0]),np.array([0,0,56.]),np.array([0,1.,0]),PAPER,1.2)
    b(g,(5.0,.03,44),(0,.01,-16),MID)
    for z in np.arange(-36,6,1.5): b(g,(.14,.04,.8),(0,.03,z),PAPER)
    for sg in(-1,1):
        b(g,(.25,.12,40),(sg*2.6,.06,-18),PAPER)
        for z in np.arange(-3.4,-34,-3.4): cone(m,sg*3.5,z,2.3)
        for z in np.arange(-6,-34,-6.0): villa(m,sg*7.4,z,1.15)
        # wall and clipped hedge along the front
        b(m,(14,1.35,.5),(sg*10.6,.67,0),PAPER);b(m,(14,.14,.64),(sg*10.6,1.42,0),DARK);b(m,(14,.8,.75),(sg*10.6,1.85,-.7),ACC,ch=.12)
        for i in range(5): ball(m,(sg*(4.8+i*2.6),2.55,-.7),.5,ACC)
        # gate pillar with a lamp ball
        b(m,(1.15,4.0,1.15),(sg*3.2,2.0,0),PAPER,ch=.05);b(m,(1.45,.28,1.45),(sg*3.2,4.1,0),DARK);b(m,(1.3,.35,1.3),(sg*3.2,.17,0),MID);ball(m,(sg*3.2,4.75,0),.48,ACC);m.em[-1][:]=0
        for y in(1.1,1.9,2.7): b(m,(.5,.5,.06),(sg*3.2,y,.6),MID)
        # iron gate, half open
        for i in range(9):
            x=sg*(2.5-.27*i);h=3.5+.7*np.sin(np.pi/2*i/8);tube(m,[(x,.15,.0),(x,h,.0)],.035,DARK,6,g=0);lathe(m,[(.07,0),(0,.24)],(x,h,0),RED if i==8 else DARK,6,g=0)
        for y in(.35,1.7,3.3): b(m,(2.3,.09,.07),(sg*1.35,y,0),DARK)
        cam(t,sg*9.4,5.6,.9,-sg,1.6)
        for z in(-3.4,-10): flag(f,sg*3.5,2.6,z,1.4)
    lathe(m,[(0,-.05),(.62,-.05),(.62,.05),(0,.05)],(0,2.5,.08),PAPER,24,g=0,rot=R(90,0,0));lathe(m,[(.6,-.08),(.7,-.08),(.7,.08),(.6,.08)],(0,2.5,.08),DARK,24,g=0,rot=R(90,0,0))
    [ball(m,(np.cos(t)*.32,2.5+np.sin(t)*.32,.12),.11,ACC) for t in np.linspace(0,2*np.pi,7)[:-1]]
    villa(m,0,-34,1.7);bunt(f,-3.2,3.2,4.5,.5,.2)
    return m,g,t,f
def box20(m,x,y,z,c,l=6.0,ry=0):
    """a freight container, long side along z"""
    Rm=R(0,ry,0);o=np.array([x,y,z]);b(m,(2.3,2.4,l),o+[0,1.25,0],c,Rm,ch=.04)
    for sx in(-1,1):
        for q in np.arange(-l/2+.25,l/2-.1,.42): b(m,(.09,2.1,.16),o+Rm@np.array([sx*1.17,1.25,q]),c*.8,Rm)
    for q in(-.55,.55):
        b(m,(1.02,2.1,.05),o+Rm@np.array([q,1.25,l/2+.02]),c,Rm)
        for s2 in(-.28,.28): b(m,(.05,2.15,.05),o+Rm@np.array([q+s2,1.25,l/2+.08]),DARK,Rm)
def rail_yards():
    m=M();g=M();t=M();f=M();floor(g,MID,20)
    for cx in(-6.2,-2.4,1.4):
        for z in np.arange(-44,8,.75): b(g,(2.3,.08,.26),(cx,.02,z),DARK if r.random()<.75 else MID*.6)
        for s in(-.72,.72): b(g,(.09,.16,54),(cx+s,.1,-18),PAPER)
    # stacks of containers down the right, wagons waiting on the left track
    cs=[ACC,PAPER,MID,ACD,ACC,PAPER]
    for k,z in enumerate(np.arange(-3.5,-34,-6.6)):
        for lv in range([1,2,3,2,3][k%5]): box20(m,5.4+.12*((lv*7+k)%3-1),lv*2.5,z,cs[(k*2+lv)%6])
        box20(m,8.0,0,z-1,cs[(k+3)%6]);box20(m,8.0,2.5,z-1,cs[(k+1)%6])
    for k,z in enumerate(np.arange(-7,-34,-8.2)):
        b(m,(2.5,.3,7.4),(-6.2,.95,z),DARK);[lathe(m,[(0,-.09),(.42,-.09),(.42,.09),(0,.09)],(-6.2+sx*.85,.42,z+q),DARK,14,g=0,rot=R(0,0,90)) for sx in(-1,1) for q in(-2.7,-1.8,1.8,2.7)];box20(m,-6.2,1.05,z,cs[(k*3+1)%6],6.8)
    # the gantry crane astride it all
    for z in(-13.5,-17.5):
        for sg in(-1,1): tube(m,[(sg*4.4-1.2,0,z),(sg*3.7-1.2,10.6,z)],.24,ACD,8,g=0)
        b(m,(13.5,.7,.5),(-.4,10.8,z),ACC)
    for sg in(-1,1): [tube(m,[(sg*4.2-1.2,y,-13.5),(sg*4.0-1.2,y+3.4,-17.5)],.09,DARK,6,g=0) for y in(1.2,5.0)]
    b(m,(1.8,1.2,3.0),(1.0,10.2,-15.5),DARK);b(m,(1.5,.7,.1),(1.0,10.2,-13.95),ACC,em=.7)
    for sx in(-1,1): tube(m,[(1.0+sx*.8,9.6,-15.5),(1.0+sx*.8,7.6,-15.5)],.035,DARK,5,g=0)
    box20(m,1.0,5.1,-15.5,ACC,6.0,90)
    # the dormitories behind, half their windows awake
    for k,(x,w,h) in enumerate(((-16,8,9.5),(-7.4,8,12),(2.0,9,10),(12,9,13))):
        b(m,(w,h,5),(x,h/2,-41),[MID,PAPER][k%2]);windows(m,x-w/2+.3,x+w/2-.3,.8,h-.5,-38.45,6,int(h/1.7),.5,sill=False);b(m,(w*1.04,.3,5.2),(x,h+.1,-41),DARK)
    # lamp mast
    tube(m,[(-3.9,0,-2.5),(-3.9,8.0,-2.5)],.12,DARK,8,g=0);b(m,(2.0,.12,.5),(-3.9,8.0,-2.5),DARK);[b(m,(.6,.3,.45),(-3.9+q,7.8,-2.35),ACC,R(35,0,0),em=.8) for q in(-.7,.7)]
    cam(t,3.4,4.6,-1.4,-1,1.3);barrier(t,-1.6,-3.6,2.6);barrier(t,1.0,-3.9,2.6,8)
    flag(f,5.4,2.5,-1.2,2.4,s=1.4);flag(f,-6.2,3.5,-4.5,2.2,s=1.3);banner(f,1.0,5.1,-12.4,3.6,2.2,RED)
    return m,g,t,f
def harbor_gate():
    m=M();g=M();t=M();f=M()
    grid(g,np.array([-40,-.05,-60.]),np.array([80.,0,0]),np.array([0,0,60.]),np.array([0,1.,0]),ACD,1.5);wave(g,-34,34,-46,-3.2)
    grid(g,np.array([-16,.5,-3.]),np.array([32.,0,0]),np.array([0,0,13.]),np.array([0,1.,0]),PAPER,.9);b(m,(32,.9,.3),(0,.05,-3.0),MID)
    for x in np.arange(-15,16,2.1): b(g,(.03,.02,12),(x,.51,3),DARK)
    # the ferry, bow toward us on the left
    def hull(x,z,L,Wd,h,c,yy=0):
        n=13;s=np.linspace(0,1,n);w=Wd/2*np.where(s<.72,1,np.sqrt(np.clip(1-((s-.72)/.28)**2,0,1)));zz=z-L/2+s*L;V=[];
        for y,sc in((yy-.1,.82),(yy+h*.55,.94),(yy+h,1.04)): V.append(np.c_[x-w*sc,np.full(n,y),zz]);V.append(np.c_[x+w*sc,np.full(n,y),zz])
        for q in(0,1):
            for lo,hi in((0,2),(2,4)):
                A,B=V[lo+q],V[hi+q];sg=-1 if q==0 else 1;F=[];[F.extend([[i,i+1,n+i+1],[i,n+i+1,n+i]]) for i in range(n-1)];N=np.tile([sg,.1,.25],(2*n,1));N[:,2]+=np.r_[s,s]**6*1.6;m.add(np.r_[A,B],N/np.linalg.norm(N,axis=1)[:,None],c if lo==0 else PAPER,0,F,0)
        A,B=V[4],V[5];F=[];[F.extend([[i,i+1,n+i+1],[i,n+i+1,n+i]]) for i in range(n-1)];m.add(np.r_[A,B],np.tile([0,1.,0],(2*n,1)),MID,0,F,0)
    hull(-7.6,-15,20,6.4,2.8,DARK)
    b(m,(5.2,2.0,12),(-7.6,3.8,-16.4),PAPER);b(m,(4.8,1.8,9),(-7.6,5.7,-16.8),PAPER);b(m,(5.6,.16,12.4),(-7.6,4.85,-16.4),DARK);b(m,(5.2,.16,9.4),(-7.6,6.65,-16.8),DARK);b(m,(4.4,1.3,2.2),(-7.6,7.3,-13.4),PAPER);b(m,(4.0,.6,.1),(-7.6,7.5,-12.28),ACC,em=.7)
    for y,z1,n in((3.9,-10.4,7),(5.8,-12.3,6)): [b(m,(.5,.62,.08),(-7.6-2.1+i*4.2/(n-1),y,z1+.03),ACC if (i*3)%4 else DARK,em=.7 if (i*3)%4 else 0) for i in range(n)]
    for y,z0,n in((3.9,-11.4,9),(5.8,-13.2,7)): [b(m,(.08,.62,.6),(-7.6+(2.62 if y<5 else 2.42),y,z0-i*1.15),ACC if (i*5)%3 else DARK,em=.7 if (i*5)%3 else 0) for i in range(n)]
    tube(m,[(-7.6,6.6,-18.5),(-7.6,10.0,-19.0)],[1.1,.95],RED,16,g=0);tube(m,[(-7.6,9.2,-18.87),(-7.6,9.75,-18.95)],1.02,DARK,16,g=0);tube(m,[(-7.6,7.9,-14),(-7.6,11,-14)],.06,DARK,6,g=0)
    # the customs shed and its gate on the quay
    b(m,(8.5,3.6,5.5),(8.6,2.3,-.6),PAPER);corr(m,np.array([4.1,4.2,-3.6]),np.array([9.,0,0]),np.array([0,1.5,3.1]),np.array([0,.9,-.4]),MID,pitch=.45,depth=.07,g=0,sv=1.2);corr(m,np.array([4.1,4.2,2.6]),np.array([9.,0,0]),np.array([0,1.5,-3.1]),np.array([0,.9,.4]),MID,pitch=.45,depth=.07,g=0,sv=1.2)
    b(m,(2.4,2.7,.1),(6.4,1.85,2.18),DARK);[b(m,(2.4,.05,.14),(6.4,.8+i*.4,2.2),MID) for i in range(6)];windows(m,8.2,12.4,1.4,3.6,2.18,3,1,.7)
    b(m,(3.4,.7,.12),(6.4,3.7,2.24),ACC);b(m,(1.2,2.4,1.2),(3.2,1.7,3.0),PAPER);b(m,(1.5,.16,1.5),(3.2,2.98,3.0),DARK);b(m,(.8,.8,.06),(3.2,2.1,3.62),ACC,em=.7)
    # lamp, bollards, rope, gulls
    for x in(-9.5,-5.5,-1.5): lathe(m,[(0,0),(.2,0),(.2,.4),(.32,.5),(.32,.66),(0,.72)],(x,.5,-2.3),DARK,14,g=0)
    tube(m,[(-5.5+1.0*np.cos(a)*0-2.1*i/8,1.0+.9*(i/8)**2-.5*np.sin(np.pi*i/8),-2.3-3.2*i/8) for i,a in enumerate(np.zeros(9))],.05,MID,6,g=0)
    for x,y,z in((-1.5,8.6,-16),(1.4,9.8,-20),(3.8,8.2,-14),(.2,11.2,-24)): [m.add([[x,y,z],[x+q*.9,y+.42,z],[x+q*.5,y+.05,z+.2]],np.tile([0,0,1.],(3,1)),DARK,0,[[0,1,2]],0) for q in(-1,1)]
    for k in range(3): crate(m,-3.6+.7*k,.5+.24*(k%2),1.4,.62)
    # their boom across the way in, and their camera
    b(t,(.3,1.2,.3),(2.3,1.1,3.6),SLATE);[b(t,(.72,.16,.12),(2.0-.72*i,1.62,3.6),SLATE if i%2 else PAPER) for i in range(6)];cam(t,1.0,4.4,-1.4,-1,1.4)
    b(f,(.3,1.2,.3),(2.3,1.1,3.6),DARK);[b(f,(.12,.72,.16),(2.3,1.9+.7*i,3.6),RED if i%2 else PAPER) for i in range(6)];flag(f,-7.6,9.2,-13.9,2.6,s=1.5);bunt(f,-1.6,3.0,5.0,.6,-1.2)
    return m,g,t,f
def foundry_flats():
    m=M();g=M();t=M();f=M();floor(g,MID,20)
    for x in np.arange(-18,19,2.4): b(g,(.05,.02,54),(x,.01,-18),DARK)
    # the sawtooth sheds, their big doors open on the furnaces
    for k in range(5):
        x=-13+k*6.6;b(m,(6.4,6.2,9),(x,3.1,-20),[MID,PAPER][k%2]);V=[[x-3.2,6.2,-15.5],[x+3.2,6.2,-15.5],[x-3.2,9.4,-15.5]];m.add(V,np.tile([0,0,1.],(3,1)),MID,0,[[0,1,2]],0)
        grid(m,np.array([x-3.2,6.2,-15.6]),np.array([0,0,-9.]),np.array([0,3.2,0]),np.array([-1.,0,0]),ACC,1.,em=.7);grid(m,np.array([x+3.2,6.2,-15.4]),np.array([0,0,-9.]),np.array([-6.4,3.2,0]),np.array([.45,.9,0]),DARK,1.)
        b(m,(3.4,4.2,.1),(x,2.1,-15.45),DARK);b(m,(3.0,3.9,.12),(x,1.95,-15.43),ACC,em=.75);[b(m,(.12,3.9,.16),(x+q,1.95,-15.38),DARK) for q in(-.75,0,.75)]
    for k,(x,h) in enumerate(((-10,19),(-3.6,22),(6.2,20))):
        tube(m,[(x,0,-27),(x,h,-27)],[1.5,1.05],ACD if k%2 else MID,18,g=0);[tube(m,[(x,h*q,-27),(x,h*q+.5,-27)],1.52-.45*q,DARK,18,g=0) for q in(.55,.8,.985)]
        for i in range(7): ball(m,(x+.7*i+.3*np.sin(i*2.1),h+1.0+.85*i,-27-.2*i),.9+.34*i,MID if (i+k)%2 else PAPER)
    # the ladle, pouring
    for sg in(-1,1): tube(m,[(sg*4.6-1.6,0,-6.4),(sg*4.6-1.6,8.2,-6.4)],.26,DARK,8,g=0)
    b(m,(10.6,.7,.7),(-1.6,8.3,-6.4),MID);[tube(m,[(-1.6+q,8.0,-6.4),(-1.6+q,6.3,-6.4)],.06,DARK,6,g=0) for q in(-1.35,1.35)]
    lathe(m,[(0,-1.5),(.95,-1.5),(1.15,-1.2),(1.5,1.2),(1.62,1.35),(1.42,1.35),(1.3,1.0)],(-1.6,5.2,-6.4),MID,24,g=0,rot=R(0,0,-24));lathe(m,[(0,.86),(1.3,.86)],(-1.6,5.2,-6.4),ACC,24,g=0,rot=R(0,0,-24));m.em[-1][:]=.9;[lathe(m,[(1.2+.12*q,-.9+q*1.0),(1.36+.12*q,-.9+q*1.0),(1.4+.12*q,-.66+q*1.0),(1.24+.12*q,-.66+q*1.0)],(-1.6,5.2,-6.4),DARK,24,g=0,rot=R(0,0,-24)) for q in(0,1)]
    pts=[(.25,5.6,-6.4),(.62,5.5,-6.4),(.86,4.9,-6.4),(.98,3.4,-6.4),(1.02,1.2,-6.4)];tube(m,pts,[.3,.26,.2,.17,.2],ACC,10,g=0,em=.95)
    b(m,(3.6,1.0,1.7),(1.1,.5,-6.4),DARK);b(m,(3.0,.1,1.1),(1.1,1.0,-6.4),ACC,em=.95);[b(m,(.08+.05*(i%3),)*1*3,(1.02+(.4+.19*i)*np.cos(i*2.4),1.35+.33*((i*5)%7),-6.0+.2*np.sin(i)),ACC,R(0,i*30,45),em=.95) for i in range(22)]
    for x,z in((-6.6,-2.2),(5.2,-3.2),(6.4,-2.4)): [b(m,(1.5,.22,.3),(x+.1*(i%2),.12+.23*i,z+.35*(i%2)),MID if i%2 else PAPER) for i in range(5)]
    cam(t,5.2,5.0,-3.6,-1,1.5);barrier(t,-4.6,-1.4,2.8,10);flag(f,-6.2,8.6,-6.4,2.6,s=1.4);banner(f,-1.6,9.0,-6.0,0.01,.01,RED);bunt(f,-6.0,2.8,7.9,.5,-5.9);banner(f,5.0,8.4,-15.3,2.0,4.0,RED)
    return m,g,t,f
def arch(m,x,y,z,w,h,c,em=0,n=9,dz=.06):
    """a pointed window: straight sides then two arcs"""
    a=np.linspace(0,1,n);L=np.c_[-w/2+w/2*(1-np.cos(a*np.pi/2.6))/(1-np.cos(np.pi/2.6)),h*.55+h*.45*np.sin(a*np.pi/2.6)/np.sin(np.pi/2.6)];P=np.r_[[[-w/2,0]],L,(L*[-1,1])[::-1],[[w/2,0]]];V=np.c_[P[:,0]+x,P[:,1]+y,np.full(len(P),z)];V=np.r_[[[x,y+h*.4,z]],V];k=len(P);m.add(V,np.tile([0,0,1.],(k+1,1)),c,0,[[0,1+(i+1)%k,1+i] for i in range(k)],0,em)
def chapel_hill():
    m=M();g=M();t=M();f=M()
    n=40;xs=np.linspace(-26,26,n);zs=np.linspace(-46,9,n);X,Z=np.meshgrid(xs,zs,indexing='ij');Hh=lambda x,z:5.0/(1+np.exp((z+9.5)*.75))
    Y=Hh(X,Z);V=np.c_[X.ravel(),Y.ravel(),Z.ravel()];dz=(Hh(X,Z+.1)-Y).ravel()/.1;N=np.c_[0*dz,np.ones(n*n),-dz];N/=np.linalg.norm(N,axis=1)[:,None];i=np.arange(n*n).reshape(n,n);q=np.stack([i[:-1,:-1],i[1:,:-1],i[1:,1:],i[:-1,1:]],-1).reshape(-1,4);g.add(V,N,PAPER,0,np.concatenate([q[:,[0,1,2]],q[:,[0,2,3]]]))
    for k in range(20): b(m,(4.6-.05*k,.3,.62),(-2.6,.12+.255*k,-4.6-.52*k),PAPER if k%2 else MID)
    for sg in(-1,1):
        tube(m,[(-2.6+sg*2.6,1.0,-4.4),(-2.6+sg*2.2,6.2,-14.6)],.05,DARK,6,g=0);[tube(m,[(-2.6+sg*(2.6-.02*k),.1+.255*k,-4.5-.52*k),(-2.6+sg*(2.6-.02*k),1.05+.255*k,-4.5-.52*k)],.03,DARK,5,g=0) for k in range(0,20,3)]
    y=5.0;z=-19;x=-2.6
    b(m,(7.2,7.4,3),(x,y+3.7,z),PAPER);V=np.array([[x-3.9,y+7.3,z+1.55],[x+3.9,y+7.3,z+1.55],[x,y+11.8,z+1.55]]);m.add(V,np.tile([0,0,1.],(3,1)),PAPER,0,[[0,1,2]],0);[b(m,(6.1,.28,3.6),(x+s*1.95,y+9.5,z+.1),DARK,R(0,0,-s*49)) for s in(-1,1)]
    arch(m,x,y,z+1.56,2.5,4.2,DARK);arch(m,x,y,z+1.6,2.0,3.7,RED);b(m,(.07,3.6,.1),(x,y+1.8,z+1.62),DARK)
    lathe(m,[(0,-.06),(1.5,-.06),(1.5,.06),(0,.06)],(x,y+6.8,z+1.6),DARK,28,g=0,rot=R(90,0,0));lathe(m,[(0,-.05),(1.28,-.05),(1.28,.05),(0,.05)],(x,y+6.8,z+1.68),ACC,28,g=0,rot=R(90,0,0));m.em[-1][:]=.7
    [b(m,(.07,2.6,.08),(x,y+6.8,z+1.78),DARK,R(0,0,a)) for a in range(0,180,30)];lathe(m,[(.5,-.05),(.6,-.05),(.6,.05),(.5,.05)],(x,y+6.8,z+1.78),DARK,24,g=0,rot=R(90,0,0))
    for sg in(-1,1): arch(m,x+sg*2.5,y+1.6,z+1.56,1.0,3.0,DARK);arch(m,x+sg*2.5,y+1.72,z+1.6,.74,2.7,ACC,.7);b(m,(.5,8.6,.9),(x+sg*3.7,y+4.3,z+1.5),MID)
    b(m,(2.6,15.4,2.6),(x-5.0,y+7.7,z-.5),PAPER);[arch(m,x-5.0,y+q,z+.84,1.1,2.6,DARK) for q in(4.0,11.2)];lathe(m,[(2.0,0),(.05,8.2),(0,8.3)],(x-5.0,y+15.3,z-.5),ACD,4,g=0,rot=R(0,45,0));tube(m,[(x-5,y+23.2,z-.5),(x-5,y+25.4,z-.5)],.07,DARK,6,g=0);b(m,(1.1,.12,.12),(x-5,y+24.6,z-.5),DARK)
    # the hospital the parish built, further along the hill
    b(m,(13,7.0,6),(10.2,y+3.5,-23),MID);windows(m,4.0,16.4,y+.6,y+6.8,-19.95,8,4,.6);b(m,(13.6,.4,6.6),(10.2,y+7.1,-23),DARK);b(m,(3,2.7,1.2),(7.2,y+1.3,-19.6),PAPER);b(m,(2.2,2.0,.1),(7.2,y+1.1,-18.95),ACC,em=.7)
    for px,pz in((-9.8,-8),(3.8,-9.6),(-12.5,-12),(8.5,-11)): h=Hh(px,pz);tube(m,[(px,h,pz),(px+.1,h+2.2,pz)],.13,DARK,6,g=0);[ball(m,(px+.5*np.cos(a),h+2.7+.35*(k%3),pz+.5*np.sin(a)),.8,ACD) for k,a in enumerate(np.linspace(0,6.28,6))]
    # the soup table at the foot of the steps
    b(m,(3.4,.1,1.0),(3.0,.95,-2.6),PAPER);[b(m,(.08,.92,.08),(3.0+q*1.5,.46,-2.6+s*.4),DARK) for q in(-1,1) for s in(-1,1)];[lathe(m,[(0,0),(.32,0),(.34,.5),(.38,.52),(0,.54)],(2.1+.85*k,1.0,-2.6),MID if k%2 else DARK,16,g=0) for k in range(3)]
    cam(t,5.6,5.4,-5.0,-1,1.4);barrier(t,-6.2,-3.0,2.6,-12);flag(f,-7.6,20.3,-19.4,1.0);bunt(f,-6.0,.8,11.0,.8,-17.0);flag(f,.4,.3,-4.2,2.6,s=1.3);flag(f,-5.6,.3,-4.2,2.6,s=1.3)
    return m,g,t,f
def column(m,x,y,z,rad,h,c=PAPER):
    b(m,(rad*2.7,.35,rad*2.7),(x,y+.17,z),c);n=16;th=np.linspace(0,2*np.pi,n*2+1)[:-1];rr=rad*np.where(np.arange(n*2)%2,.9,1.0)
    for k in range(n*2):
        a,bb=th[k],th[(k+1)%(2*n)];ra,rb=rr[k],rr[(k+1)%(2*n)];P0=np.array([x+ra*np.cos(a),y+.35,z+ra*np.sin(a)]);P1=np.array([x+rb*np.cos(bb),y+.35,z+rb*np.sin(bb)]);mid=(a+(bb if k<2*n-1 else bb+2*np.pi))/2;grid(m,P0,P1-P0,np.array([0,h-.9,0]),np.array([np.cos(mid),0,np.sin(mid)]),c if k%2 else c*.7,2.)
    lathe(m,[(rad,0),(rad*1.05,.12),(rad*1.4,.38)],(x,y+h-.6,z),c,20,g=0);b(m,(rad*3,.3,rad*3),(x,y+h-.1,z),c)
def exchange():
    m=M();g=M();t=M();f=M();floor(g,PAPER,22)
    for x in np.arange(-20,21,2.0): b(g,(.03,.02,54),(x,.01,-18),MID)
    for z in np.arange(-40,8,2.0): b(g,(42,.02,.03),(0,.01,z),MID)
    for k in range(7): b(m,(24-.0*k,.3,.7),(-3,.15+.3*k,-7.4-.62*k),PAPER if k%2 else MID)
    b(m,(24,16,6),(-3,10.0,-17.8),MID);[column(m,-12.6+i*3.2,2.1,-12.6,.72,10.5) for i in range(7)]
    b(m,(24,1.7,3.4),(-3,13.4,-13.2),PAPER);b(m,(24.8,.4,4.0),(-3,14.4,-13.2),MID)
    b(m,(23.6,1.0,.12),(-3,13.4,-11.44),DARK)   # the ticker
    r2=np.random.default_rng(9)
    for i in range(52):
        x=-14.4+i*.44;[b(m,(.09,.13,.06),(x+(q%3-1)*.11,13.05+.17*(q//3),-11.34),ACC,em=.8) for q in range(15) if r2.random()<.55]
    V=np.array([[-15.2,14.6,-11.6],[9.2,14.6,-11.6],[-3,20.4,-11.6]]);m.add(V,np.tile([0,0,1.],(3,1)),PAPER,0,[[0,1,2]],0);[b(m,(13.8,.5,1.4),(-3+s*6.2,17.7,-11.9),MID,R(0,0,-s*25.4)) for s in(-1,1)]
    lathe(m,[(0,-.1),(1.6,-.1),(1.6,.1),(0,.1)],(-3,16.6,-11.5),DARK,28,g=0,rot=R(90,0,0));lathe(m,[(0,-.1),(1.35,-.1),(1.35,.1),(0,.1)],(-3,16.6,-11.42),PAPER,28,g=0,rot=R(90,0,0));b(m,(.12,1.1,.06),(-3,17.0,-11.28),DARK);b(m,(.12,.8,.06),(-2.72,16.4,-11.28),RED,R(0,0,55))
    for i in range(6): b(m,(1.7,5.6,.2),(-11+i*3.2,5.0,-14.7),DARK);b(m,(1.4,5.2,.22),(-11+i*3.2,4.9,-14.66),ACC,em=.65)
    for k,(x,w,h) in enumerate(((-21,7,24),(13.6,7,27),(22,8,21),(-30,8,18))):
        b(m,(w,h,7),(x,h/2,-27),[MID,PAPER][k%2]);windows(m,x-w/2+.3,x+w/2-.3,1,h-.6,-23.45,6,int(h/1.5),.45,sill=False)
    [lathe(m,[(0,0),(.5,0),(.5,.09),(0,.09)],(5.2+.18*np.sin(i*2.1)+1.15*(i//9),.1*(i%9),-3.2-.3*(i//9)),ACC if i%3 else ACD,20,g=0) for i in range(24)]   # somebody's petty cash
    cam(t,3.2,5.0,-4.0,-1,1.5);barrier(t,-8.0,-4.8,3.0,6);barrier(t,-4.8,-4.7,3.0,-4);[banner(f,-11+i*6.4,12.4,-11.3,1.7,6.4,RED) for i in range(3)];bunt(f,-9,2.6,6.2,.9,-4.6)
    return m,g,t,f
def van(m,x,z,ry=0,s=1.0,c=None):
    c=SLATE if c is None else c;Rm=R(0,ry,0);P=lambda p:np.array([x,0,z])+Rm@(np.array(p,float)*s);B=lambda sz,p,cc,em=0:b(m,tuple(np.array(sz)*s),P(p),cc,Rm,ch=.05*s,em=em)
    B((2.2,2.0,4.6),(0,1.55,-.5),c);B((2.1,1.1,1.1),(0,1.1,2.25),c);B((1.9,.85,.1),(0,2.05,1.86),DARK);B((2.3,.3,.3),(0,.55,2.85),DARK);B((1.5,.45,.08),(0,1.05,2.83),DARK)
    for q in(-.8,.8): B((.34,.26,.08),(q,1.25,2.84),PAPER,em=.0);B((.5,.22,.4),(q*.75,2.68,1.2),ACC if q<0 else RED,em=0)
    for sx in(-1,1):
        for q in(-1.9,1.5): lathe(m,[(0,-.14*s),(.48*s,-.14*s),(.48*s,.14*s),(0,.14*s)],P((sx*1.02,.48,q)),DARK,16,g=0,rot=Rm@R(0,0,90))
        B((.05,.5,2.6),(sx*1.11,2.0,-.6),DARK);[B((.07,.6,.04),(sx*1.12,2.0,-1.7+.35*i),c) for i in range(7)]
def northgate():
    m=M();g=M();t=M();f=M();floor(g,MID,22)
    for x in np.arange(-19,20,3.2): b(g,(.12,.02,14),(x,.01,-9),PAPER)
    b(g,(44,.02,.12),(0,.01,-2.0),PAPER)
    b(m,(34,17,8),(-1,8.5,-27),PAPER);windows(m,-17.4,15.4,3.4,16.4,-22.95,15,6,.3,w=.72,h=.36,sill=False);b(m,(35,.8,9),(-1,17.3,-27),DARK);b(m,(7,20.5,7),(-10,10.2,-25),MID);windows(m,-13,-7,3,20,-21.45,3,9,.35,w=.7,h=.4,sill=False)
    b(m,(7.5,3.2,2),(4.5,1.6,-22.2),DARK);[b(m,(.8,3.2,2.2),(4.5+q,1.6,-22.0),PAPER) for q in(-3.4,3.4)]
    lathe(m,[(0,-.1),(1.7,-.1),(1.7,.1),(0,.1)],(4.5,11.4,-22.9),DARK,6,g=0,rot=R(90,0,0));lathe(m,[(0,-.1),(1.35,-.1),(1.35,.1),(0,.1)],(4.5,11.4,-22.8),SLATE,6,g=0,rot=R(90,0,0))
    for x in(-15.4,14.2): tube(m,[(x,0,-14),(x,11,-14)],.16,DARK,8,g=0);b(m,(3.0,1.5,.3),(x,11.4,-14),DARK);[b(m,(.6,.5,.1),(x-1+q%3,11.05+.72*(q//3),-13.8),PAPER,em=0) for q in range(6)]
    for i in range(9): van(t,-14.4+3.2*i,-9.5);van(t,-14.4+3.2*i,-16.5)
    van(t,-3.6,-1.4,-52,1.15)
    # freed: the bays stand empty but for two vans with their doors painted
    van(f,-8,-9.5,8,c=PAPER);van(f,4.8,-9.5,-6,c=PAPER);[ball(f,(-2.6+.62*(i%4)+.3*(i//4%2),.28+.42*(i//4),-3.4),.3,SLATE) for i in range(9)];flag(f,-10,20.4,-23,3.4,s=2.0);bunt(f,-15,14,10.4,1.6,-13.6,25);flag(f,2.4,0,-3,3.2,s=1.4)
    for x in np.arange(-19,20,2.6): tube(m,[(x,0,-19.5),(x,3.4,-19.5)],.07,DARK,6,g=0)
    for y in np.arange(.5,3.4,.48): b(m,(39,.03,.03),(0,y,-19.5),DARK)
    return m,g,t,f
def broadcast_hill():
    m=M();g=M();t=M();f=M();n=46;xs=np.linspace(-34,34,n);zs=np.linspace(-52,9,n);X,Z=np.meshgrid(xs,zs,indexing='ij');Hh=lambda x,z:8.5*np.exp(-((x+3)**2+(z+27)**2)/170.)
    Y=Hh(X,Z);e=.1;N=np.c_[-((Hh(X+e,Z)-Y)/e).ravel(),np.ones(n*n),-((Hh(X,Z+e)-Y)/e).ravel()];N/=np.linalg.norm(N,axis=1)[:,None];i=np.arange(n*n).reshape(n,n);q=np.stack([i[:-1,:-1],i[1:,:-1],i[1:,1:],i[:-1,1:]],-1).reshape(-1,4);g.add(np.c_[X.ravel(),Y.ravel(),Z.ravel()],N,PAPER,0,np.concatenate([q[:,[0,1,2]],q[:,[0,2,3]]]))
    # the tower
    cx,cz=-3,-27;y0=8.3;H=25;W=lambda h:3.0*(1-h/H)**1.35+.28;L=np.linspace(0,H,15);C=lambda h,a,s:(cx+a*W(h),y0+h,cz+s*W(h))
    for a in(-1,1):
        for s in(-1,1): tube(m,[C(h,a,s) for h in L],.13,DARK,6,g=0)
    for k in range(14):
        h0,h1=L[k],L[k+1]
        for A,B2 in(((-1,1),(1,1)),((1,1),(1,-1)),((-1,1),(-1,-1)),((-1,-1),(1,-1))): tube(m,[C(h0,*A),C(h1,*B2)],.055,DARK,5,g=0);tube(m,[C(h0,*B2),C(h1,*A)],.055,DARK,5,g=0);tube(m,[C(h1,*A),C(h1,*B2)],.05,DARK,5,g=0)
    tube(m,[(cx,y0+H,cz),(cx,y0+H+6,cz)],[.14,.05],DARK,6,g=0)
    for h in(9,17,25,30.6): ball(m,(cx,y0+h,cz+W(min(h,H))),.42,RED)
    for h,a,s in((12.5,1.5,1),(15.5,1.2,-1),(20,1.0,1),(7,1.9,-1)): lathe(m,[(0,0),(a*.6,.12*a),(a,.42*a)],(cx+s*(W(h)+.35),y0+h,cz+W(h)*.6),PAPER,20,g=0,rot=R(90+0,s*32,0));lathe(m,[(a,.42*a),(a*.6,.09*a),(0,-.03)],(cx+s*(W(h)+.35),y0+h,cz+W(h)*.6),MID,20,g=0,rot=R(90,s*32,0))
    b(m,(9,3.4,4.5),(cx+7.5,Hh(cx+7.5,cz)+1.2,cz+1),MID);windows(m,cx+3.4,cx+11.6,Hh(cx+7.5,cz)+.2,Hh(cx+7.5,cz)+2.8,cz+3.3,6,1,.8,sill=False)
    # the houses in its shadow, every roof with its own aerial
    rr=np.random.default_rng(21)
    for row,(z0,c0) in enumerate(((-4.2,7),(-8.4,9),(-12.6,10))):
        for k in range(c0):
            x=-13+k*26/(c0-1)+rr.uniform(-.5,.5)
            if row==0 and abs(x+.4)<2.4: continue
            w=rr.uniform(2.1,2.8);h=rr.uniform(1.8,2.9);y=Hh(x,z0)-.1;d=2.3;b(m,(w,h,d),(x,y+h/2,z0),[PAPER,MID,ACC,MID][(k+row)%4]);rt=rr.uniform(8,16)*(-1 if k%2 else 1);b(m,(w*1.12,.12,d*1.15),(x,y+h+.16,z0),DARK,R(0,0,rt))
            b(m,(.6,1.3,.06),(x-w*.24,y+.65,z0+d/2+.02),RED if k%3==0 else DARK);b(m,(.7,.6,.06),(x+w*.2,y+1.25,z0+d/2+.02),ACC if (k+row)%2 else DARK,em=.7 if (k+row)%2 else 0)
            ax=x+w*.25;ah=rr.uniform(1.0,1.9);tube(m,[(ax,y+h,z0),(ax,y+h+ah,z0)],.03,DARK,5,g=0);[b(m,(.7-.13*q,.035,.035),(ax,y+h+ah-.14*q,z0),DARK,R(0,25*(-1)**k,0)) for q in range(4)]
    for k in range(3): xs2=np.linspace(-14,14,15);tube(m,[(u,5.6+.5*k-.9*np.sin(np.pi*((u+14)%9.33)/9.33),-5.8-2.2*k) for u in xs2],.02,DARK,4,g=0)
    for x in(-4.7,4.6): tube(m,[(x,0,-5.8),(x,6.0,-5.8)],.09,DARK,7,g=0);b(m,(1.5,.09,.09),(x,5.6,-5.8),DARK)
    cam(t,4.2,4.8,-1.6,-1,1.4);banner(t,cx,y0+12.6,cz+3.1,2.8,9,SLATE,1.0);banner(f,cx,y0+12.6,cz+3.1,3.0,10,RED,1.2);bunt(f,-4.7,4.6,4.9,.8,-5.6);flag(f,3.0,0,-1.6,2.8,s=1.4)
    return m,g,t,f
def kell():
    m=M();g=M();t=M();f=M();floor(g,MID,24)
    for z in np.arange(-10,8,1.6): b(g,(48,.02,.05),(0,.01,z),DARK)
    # the wall
    b(m,(44,9.5,1.6),(0,4.75,-14),PAPER);b(m,(44.4,.5,2.0),(0,9.6,-14),DARK);[b(m,(.06,9.3,.1),(x,4.7,-13.18),MID) for x in np.arange(-21,22,3.0)];[b(m,(44,.05,.1),(0,y,-13.18),MID) for y in(2.4,4.8,7.2)]
    a=np.linspace(0,2*np.pi*34,680);tube(m,np.c_[np.linspace(-21,21,680),10.35+.45*np.sin(a),-14+.45*np.cos(a)],.025,DARK,4,g=0)
    # the gatehouse
    b(m,(8.6,12.4,3.4),(-3,6.2,-13.6),MID);b(m,(9.2,.7,4.0),(-3,12.6,-13.6),DARK);arch(m,-3,0,-11.86,5.2,7.2,DARK);[b(m,(1.0,.8,.1),(-3+q,9.7,-11.86),ACC if q else DARK,em=.7 if q else 0) for q in(-2.6,0,2.6)]
    for sg in(-1,1): b(m,(.9,13.2,.9),(-3+sg*4.3,6.6,-11.9),PAPER)
    # the leaf of the gate: shut under them, thrown open when it's free
    for i in range(10): x=-3-2.2+i*.49;h=5.0+1.5*np.sin(np.pi*(i+.5)/10);tube(t,[(x,0,-11.7),(x,h,-11.7)],.09,SLATE,7,g=0)
    [b(t,(4.8,.2,.16),(-3,y,-11.7),SLATE) for y in(.4,2.6,4.8)];b(t,(.7,.9,.3),(-3,2.6,-11.55),DARK)
    arch(f,-3,0,-11.8,4.9,6.9,ACC,.8)
    for sg in(-1,1):
        for i in range(5): q=.49*i;tube(f,[(-3+sg*2.5+sg*q*.42,0,-11.6+q*.9),(-3+sg*2.5+sg*q*.42,5.6,-11.6+q*.9)],.09,DARK,7,g=0)
    # towers with searchlights
    for x in(-18,12):
        for sx in(-1,1):
            for sz in(-1,1): tube(m,[(x+sx*1.3,0,-15+sz*1.3),(x+sx*.95,12.4,-15+sz*.95)],.14,DARK,6,g=0)
        [tube(m,[(x-1.2*s,y,-13.8),(x+1.2*s,y+3.6,-13.9)],.06,DARK,5,g=0) for y in(1,5,8.6) for s in(-1,1)]
        b(m,(3.6,.3,3.6),(x,12.5,-15),DARK);b(m,(2.7,2.0,2.7),(x,13.7,-15),PAPER);b(m,(2.4,.9,.1),(x,14.0,-13.62),ACC,em=.7);lathe(m,[(2.6,0),(.05,1.4)],(x,14.8,-15),DARK,4,g=0,rot=R(0,45,0))
    # cells behind, the courts across the road
    b(m,(34,18,6),(2,9,-26),MID);windows(m,-14.6,18.6,10.6,17.4,-22.95,22,3,.16,w=.42,h=.4,sill=False);b(m,(35,.6,7),(2,18.2,-26),DARK)
    [b(m,(.5,1.0,.5),(x,.5,-7.2),PAPER) for x in np.arange(-14,15,3.5) if abs(x+3)>2]
    cam(t,3.4,5.2,-6.6,-1,1.5);barrier(t,-7.6,-6.4,3,8);bunt(f,-7.2,1.2,9.0,.9,-11.3);flag(f,-3,12.9,-13.4,3.2,s=1.6);[b(f,(.42,.05,.3),(-6+1.3*i+.4*np.sin(i*3),.04,-4.5+1.2*np.sin(i*5)),PAPER,R(0,i*37,0)) for i in range(9)]
    return m,g,t,f
def continuity_square():
    m=M();g=M();t=M();f=M();floor(g,PAPER,30)
    for x in np.arange(-28,29,2.8): b(g,(.05,.02,54),(x,.01,-18),MID)
    for z in np.arange(-34,8,2.8): b(g,(60,.02,.05),(0,.01,z),MID)
    for k in range(8): b(m,(22+.0*k,.32,.7),(0,.16+.32*k,-19-.66*k),PAPER if k%2 else MID)
    # the ministry: a block with too many windows and one door
    b(m,(46,20,8),(0,10,-30),PAPER);windows(m,-22.6,-7,3.4,18.6,-25.95,9,6,.3,w=.5,h=.62,sill=False);windows(m,7,22.6,3.4,18.6,-25.95,9,6,.3,w=.5,h=.62,sill=False);b(m,(47.4,1.0,9.2),(0,20.4,-30),DARK)
    b(m,(13,23,3.4),(0,11.5,-26.4),MID);[b(m,(1.3,16.5,1.3),(-5.1+i*2.55,10.9,-24.3),PAPER) for i in range(5)];b(m,(14,1.4,4.4),(0,20,-25.6),PAPER);b(m,(12,3.0,3.8),(0,22.3,-25.8),PAPER);b(m,(9.5,1.2,.1),(0,20,-23.36),DARK)
    [b(m,(1.0,.34,.12),(-3.8+q*1.27,20,-23.3),ACC) for q in range(7)];b(m,(1.6,5.6,.2),(0,5.4,-24.55),DARK);[b(m,(1.0,1.4,.14),(-3.8+q*2.55,14.2,-24.6),ACC,em=.75) for q in range(4)]   # the third floor is awake
    lathe(m,[(5.2,0),(5.2,1.4),(4.7,3.6),(3.4,5.5),(1.6,6.7),(.7,7.0),(.7,8.6),(.1,9.4),(0,11)],(0,23.8,-28.5),ACD,26,g=0);[b(m,(.24,1.5,.24),(5.25*np.cos(a),24.5,-28.5+5.25*np.sin(a)),PAPER) for a in np.linspace(0,np.pi,13)]
    # the column in the middle, somebody on top of it
    b(m,(4.2,1.2,4.2),(0,.6,-11.5),MID);b(m,(3.0,1.0,3.0),(0,1.6,-11.5),PAPER);tube(m,[(0,2.0,-11.5),(0,9.0,-11.5)],[.72,.58],PAPER,18,g=0);b(m,(1.8,.35,1.8),(0,9.1,-11.5),DARK)
    lathe(t,[(0,0),(.5,0),(.42,1.0),(.55,1.7),(.25,2.05),(.3,2.4),(0,2.75)],(0,9.3,-11.5),SLATE,14,g=0);tube(t,[(.3,10.8,-11.4),(1.1,12.2,-11.0)],.13,SLATE,7,g=0)
    [tube(f,[(q*.2,9.3,-11.5),(q*.22,10.0,-11.5)],[.2,.15],MID,10,g=0) for q in(-1,1)];flag(f,0,9.4,-11.5,3.4,s=1.5)   # only the boots are left
    for sg in(-1,1):
        for k,z in enumerate((-4.5,-9.5,-14.5,-19.5)):
            x=sg*(7.4+.0*k);tube(m,[(x,0,z),(x,9.4,z)],.13,DARK,8,g=0);ball(m,(x,9.55,z),.24,ACC);tube(m,[(x,8.8,z),(x+sg*-1.9,8.8,z)],.06,DARK,6,g=0);banner(t,x-sg*.98,8.75,z,1.6,5.4,SLATE,.7);banner(f,x-sg*.98,8.75,z,1.6,5.4,RED,.7)
    [barrier(t,x,-6.2,2.6) for x in(-4.6,-1.9,1.9,4.6)];cam(t,5.6,5.6,-2.6,-1,1.5);bunt(f,-7.2,7.2,7.4,1.3,-4.4,23)
    return m,g,t,f
PLACES={'rail_yards':rail_yards,'saltmarket':market,'lantern_row':lanternrow,'harbor_gate':harbor_gate,'foundry_flats':foundry_flats,'chapel_hill':chapel_hill,'brightwater':brightwater,'exchange':exchange,'northgate':northgate,'broadcast_hill':broadcast_hill,'kell':kell,'continuity_square':continuity_square}
if __name__=='__main__':
    out=sys.argv[1];os.makedirs(out,exist_ok=True);want=sys.argv[2:] or list(PLACES)
    for k in want:
        r=np.random.default_rng(4);P=[x for x in PLACES[k]()];N=['world','ground','theirs','free'];C={n:x.cat() for n,x in zip(N,P) if x.v}
        parts={}
        for n in C:   # each state is shaded with what stands in it
            see=[q for q in C if q in('world','ground') or q==n or (n in('world','ground') and False)];off=0;V=[];F=[]
            for q in see: V.append(C[q][0]);F.append(C[q][6]+off);off+=len(C[q][0])
            parts[n]=(*C[n],ao(C[n][0],C[n][1],C[n][6],24,1.5,(np.vstack([v for v,q in zip(V,see) if q!=n]),np.vstack([C[q][6]+sum(len(C[p][0]) for p in see[:i] if p!=n) for i,q in enumerate(see) if q!=n]))))
        save(f'{out}/{k}.glb',parts);print(k,{n:len(C[n][6]) for n in C},flush=True)

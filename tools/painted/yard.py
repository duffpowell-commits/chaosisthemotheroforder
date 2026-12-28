"""Builds the painted Rail Yards yard (mission signal_box) and bakes its lamp light and shade.
    python3 tools/painted/yard.py   -> /tmp/painted/*.bin, ground_light.png, probes.png
then  godot --headless --path . --script tools/painted/pack.gd   -> assets/painted/rail_yards/*.res
Everything is made here in code: no model or picture from anywhere else. The cover stands on the same tiles as the
mission's map in data/missions.json (a rule test holds the two together)."""
import json,os,sys
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import kit
from kit import *
ROOT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..')
MAP=next(m for m in json.load(open(os.path.join(ROOT,'data','missions.json')))['missions'] if m['id']=='signal_box')['map']
DIR='/tmp/painted/'
W=lambda x,y:np.array([x-6.5,0,y-9.0])
RUST=hexc('8a4630');TEAL=hexc('3f6f70');SLATE=hexc('5a6470');OCHRE=hexc('b08a3e');BRICK=hexc('7d4a3a');CONC=hexc('8f8a80');WOOD=hexc('8c6a47');IRON=hexc('3b3d42');CREAM=hexc('d8ccae');RED=hexc('b3261c');TARP=hexc('56624a');BLACK=hexc('1d1c20')
def container(m,x,z,w,d,h,col,open_=False):
    y0=.12;t=.09;fr=col*.72
    for sx in(-1,1):
        for sz in(-1,1): box(m,(t*1.6,h,t*1.6),(x+sx*(w/2-t*.8),y0+h/2-.0,z+sz*(d/2-t*.8)),fr,ch=.025,step=.3)
    for sz in(-1,1):
        for yy in(y0+.07,y0+h-.07): box(m,(w,.14,.12),(x,yy,z+sz*(d/2-.06)),fr,ch=.025,step=.3)
    for sx in(-1,1):
        for yy in(y0+.07,y0+h-.07): box(m,(.12,.14,d),(x+sx*(w/2-.06),yy,z),fr,ch=.025,step=.3)
    a=np.array
    corr(m,a([x-w/2+.1,y0+.1,z+d/2-.05]),a([w-.2,0,0]),a([0,h-.2,0]),a([0,0,1.]),col);corr(m,a([x-w/2+.1,y0+.1,z-d/2+.05]),a([w-.2,0,0]),a([0,h-.2,0]),a([0,0,-1.]),col)
    corr(m,a([x-w/2+.05,y0+.1,z-d/2+.1]),a([0,0,d-.2]),a([0,h-.2,0]),a([-1.,0,0]),col)
    # doors on +x
    box(m,(.06,h-.24,d/2-.09),(x+w/2-.06,y0+h/2,z-d/4+.01),col*1.04,ch=.015);box(m,(.06,h-.24,d/2-.09),(x+w/2-.06,y0+h/2,z+d/4-.01),col*1.0,ch=.015)
    for k in(-.33,-.14,.14,.33): tube(m,[(x+w/2-.005,y0+.12,z+d*k),(x+w/2-.005,y0+h-.12,z+d*k)],.022,CREAM*.6,6);box(m,(.05,.05,.2),(x+w/2+.01,y0+h*.42,z+d*k),CREAM*.6,ch=.01)
    corr(m,a([x-w/2+.08,y0+h-.05,z-d/2+.08]),a([w-.16,0,0]),a([0,0,d-.16]),a([0,1.,0]),col*.95,pitch=.25,depth=.025)
    for sx in(-1,1):
        for sz in(-1,1): box(m,(.2,.12,.2),(x+sx*(w/2-.14),.06,z+sz*(d/2-.14)),IRON,ch=.02)
def crate(m,x,y,z,s,rot=0,c=WOOD):
    Rm=R(0,rot,0);s2=np.array(s)
    box(m,s2*.94,(x,y+s2[1]/2,z),c*.78,Rm,ch=.01)
    for sy in(.08,.5,.92):
        for ax in(0,1):
            L=s2[0] if ax==0 else s2[2]
            for sg in(-1,1):
                off=np.array([0,0,sg*s2[2]/2]) if ax==0 else np.array([sg*s2[0]/2,0,0]);sz=(L,.13,.035) if ax==0 else (.035,.13,L)
                box(m,sz,np.array([x,y+s2[1]*sy,z])+Rm@off,c*rng.uniform(.9,1.12),Rm,ch=.012)
    for sx in(-1,1):
        for sz in(-1,1): box(m,(.09,s2[1],.09),np.array([x,y+s2[1]/2,z])+Rm@np.array([sx*(s2[0]/2-.02),0,sz*(s2[2]/2-.02)]),c*1.05,Rm,ch=.015)
    n=max(3,int(s2[0]/.17))
    for k in range(n): box(m,(s2[0]/n*.93,.03,s2[2]),np.array([x,y+s2[1],z])+Rm@np.array([-s2[0]/2+(k+.5)*s2[0]/n,0,0]),c*rng.uniform(.92,1.15),Rm,ch=.01)
def tarp(m,x,z,w,d,h,c):
    # draped height field over a stack
    a,b=int(w/.07)+1,int(d/.07)+1;xs=np.linspace(-w/2-.12,w/2+.12,a);zs=np.linspace(-d/2-.12,d/2+.12,b);X,Z=np.meshgrid(xs,zs,indexing='ij')
    ex=np.clip((w/2-.04-np.abs(X))/.1,-1,1);ez=np.clip((d/2-.04-np.abs(Z))/.1,-1,1);k=np.minimum(ex,ez);H=np.where(k>0,h,h*np.clip(1+k*1.0,0.06,1));H=H+ .10*np.sin(X*3.1+Z*1.3)*(k>0)+.05*np.sin(X*9+Z*5)*(k>0)-.14*np.exp(-((X-w*.12)**2)/.05)*(k>0)
    P=np.stack([X+x+np.where(np.abs(X)>w/2,.05*np.sin(Z*14),0),H,Z+z+np.where(np.abs(Z)>d/2,.05*np.sin(X*14),0)],-1);du=np.gradient(P,axis=0);dv=np.gradient(P,axis=1);N=np.cross(dv,du);N/=np.linalg.norm(N,axis=-1)[...,None]+1e-9
    i=np.arange(a*b).reshape(a,b);q=np.stack([i[:-1,:-1],i[:-1,1:],i[1:,1:],i[1:,:-1]],-1).reshape(-1,4);F=np.concatenate([q[:,[0,1,2]],q[:,[0,2,3]]]);curv=np.clip(np.abs(np.gradient(N,axis=0)).sum(-1)+np.abs(np.gradient(N,axis=1)).sum(-1),0,1)
    m.add(P.reshape(-1,3),N.reshape(-1,3),c,curv.ravel()*.6,F)
    for k in(-.28,.25): tube(m,[(x+w*k,.1,z+d/2+.1),(x+w*k,h+.05,z+d/2-.05),(x+w*k,h+.07,z-d/2+.05),(x+w*k,.1,z-d/2-.1)],.018,CREAM*.7,6)
def barrel(m,x,z,c,rot=0,y=0,lie=False):
    p=[(0,0),(.27,0),(.285,.03),(.27,.06),(.27,.26),(.29,.29),(.27,.32),(.27,.54),(.29,.57),(.27,.6),(.27,.82),(.285,.86),(.265,.87),(.25,.84),(0,.84)];e=[0,.6,1,0,0,1,0,0,1,0,0,1,.8,0,0]
    lathe(m,p,(x,y,z),c,18,edge=e,rot=R(90,rot,0) if lie else None)
def barrier(m,x,z,rot,c=CONC):
    Rm=R(0,rot,0);prof=[(-.3,0),(.3,0),(.3,.1),(.14,.34),(.09,.86),(-.09,.86),(-.14,.34),(-.3,.1)];L=1.02;t=M()
    for k in range(len(prof)):
        a=np.array(prof[k]);b=np.array(prof[(k+1)%len(prof)]);u=np.array([0,b[1]-a[1],b[0]-a[0]]);n=np.cross(np.array([1.,0,0]),u);n/=np.linalg.norm(n)
        if np.dot(n,np.array([0,(a[1]+b[1])/2-.4,(a[0]+b[0])/2]))<0:n=-n
        grid(t,np.array([-L/2,a[1],a[0]]),np.array([L,0,0]),u,n,c,.12,.25 if k>2 else 0)
    for sg in(-1,1):
        V=np.array([[sg*L/2,p[1],p[0]] for p in prof]+[[sg*L/2,.3,0]]);F=[[8,k,(k+1)%8] if sg<0 else [8,(k+1)%8,k] for k in range(8)];t.add(V,np.tile([sg,0,0],(9,1)),c,.2,F)
    V,N,C,E,G,EM,F=t.cat();
    C=C*(.92+.12*(V[:,1:2]>.5))
    m.add(V@Rm.T+np.array([x,0,z]),N@Rm.T,C,E,F)
def lampmast(m,x,z,h,ax,az,cold=False):
    box(m,(.34,.3,.34),(x,.15,z),CONC,ch=.04);tube(m,[(x,.2,z),(x,h,z)],[.075,.05],IRON,8);d=np.array([ax,0,az],float);tube(m,[(x,h-.1,z),tuple(np.array([x,h+.2,z])+d*.5),tuple(np.array([x,h+.18,z])+d*1.1)],.035,IRON,6)
    box(m,(.42,.12,.42),np.array([x,h+.16,z])+d*1.2,IRON,ch=.03);box(m,(.32,.05,.32),np.array([x,h+.08,z])+d*1.2,hexc('dfe9ff') if cold else hexc('ffc877'),ch=.01,em=1)
def yard():
    kit.rng=np.random.default_rng(7);globals()['rng']=kit.rng;m=M();a=np.array
    # rails: two tracks through the yard, flush in the ground
    for cx in(-3.0,4.0):
        for k in range(44): box(m,(1.9,.07,.24),(cx,-.0,-22+k*.62),WOOD*.55*rng.uniform(.8,1.15),R(0,rng.uniform(-2,2),0),ch=.02,step=.4)
        for sx in(-.55,.55): box(m,(.07,.09,30),(cx+sx,.055,-9),hexc('7b7f86'),ch=.02,step=.5)
    # full cover
    def c2(x0,x1,y0,y1): p=(W(x0,y0)+W(x1,y1))/2;return p[0],p[2],x1-x0+1,y1-y0+1
    x,z,w,d=c2(9,10,6,7);container(m,x,z,w-.06,d-.06,2.35,RUST)
    x,z,w,d=c2(2,3,8,9);container(m,x,z,w-.06,d-.06,2.35,TEAL)
    x,z,w,d=c2(2,3,1,1);container(m,x,z,w-.06,d-.04,2.3,OCHRE*.85)
    x,z,w,d=c2(10,11,1,1);container(m,x,z,w-.06,d-.04,2.3,SLATE)
    x,z,w,d=c2(1,2,4,4);tarp(m,x,z,1.75,.85,1.75,TARP)
    x,z,w,d=c2(6,7,12,12)   # crate stack, front
    crate(m,x-.47,0,z,(.92,.9,.9),3);crate(m,x+.5,0,z+.02,(.9,.86,.88),-4);crate(m,x-.05,.92,z-.02,(1.0,.8,.8),7);crate(m,x+.62,.88,z+.05,(.5,.45,.5),24)
    # high ground: loading platforms
    for xs,yy in((range(8,11),4),(range(6,8),10)):
        x0=W(xs[0],yy)[0]-.5;x1=W(xs[-1],yy)[0]+.5;zz=W(0,yy)[2];n=int((x1-x0)/.25)
        for k in range(n): box(m,((x1-x0)/n*.94,.07,1.0),(x0+(k+.5)*(x1-x0)/n,.865,zz),WOOD*rng.uniform(.78,1.08),ch=.012,step=.3)
        for zz2 in(zz-.45,zz+.45): box(m,(x1-x0,.16,.08),((x0+x1)/2,.75,zz2),IRON*1.3,ch=.015)
        for k in range(len(xs)+1):
            for zz2 in(zz-.42,zz+.42): box(m,(.1,.75,.1),(x0+.08+k*(x1-x0-.16)/len(xs),.37,zz2),IRON*1.3,ch=.015)
        for k in range(len(xs)):
            tube(m,[(x0+.1+k,.1,zz+.42),(x0+.9+k,.7,zz+.42)],.02,IRON*1.2,6)
        tube(m,[(x0+.05,.9,zz-.46),(x0+.05,1.75,zz-.46),(x1-.05,1.75,zz-.46),(x1-.05,.9,zz-.46)],.028,OCHRE,8);tube(m,[(x0+.05,1.32,zz-.46),(x1-.05,1.32,zz-.46)],.022,OCHRE,6)
        for s in range(3): box(m,(.6,.06,.22),(x1-.4,.22+.24*s,zz+1.0-.2*s),IRON*1.5,ch=.012)
    # half cover
    n=0
    for y in range(14):
        for x in range(14):
            if MAP[y][x]!='h':continue
            p=W(x,y);n+=1
            if n%3==0: barrier(m,p[0],p[2],90 if (x+y)%2==0 else 0)
            elif n%3==1:
                barrel(m,p[0]-.22,p[2]+.08,[TEAL*.9,RED*.85,OCHRE*.9][n%2]);barrel(m,p[0]+.26,p[2]-.16,SLATE);
                if n%2: barrel(m,p[0]+.2,p[2]+.36,RUST,40,.28,True)
            else:
                for k in range(5): 
                    for s in range(5): box(m,(.96,.025,.15),(p[0],.05+k*.16+.07,p[2]-.4+s*.2),WOOD*rng.uniform(.75,1.05),R(0,k*3-6,0),ch=.008,step=.5)
                    for s in(-.42,0,.42): box(m,(.09,.1,.9),(p[0]+s,.05+k*.16,p[2]),WOOD*.7,R(0,k*3-6,0),ch=.01,step=.5)
                crate(m,p[0]-.1,.87,p[2],(.5,.36,.45),18)
    # junction box
    p=W(0,8);box(m,(.6,1.25,.42),(p[0]-.1,.68,p[2]),hexc('5f6d5e'),ch=.03);box(m,(.5,1.05,.03),(p[0]-.1,.7,p[2]+.215),hexc('6d7c6a'),ch=.015);box(m,(.16,.16,.02),(p[0]-.1,.98,p[2]+.24),OCHRE*1.1,R(0,0,45),ch=.01);tube(m,[(p[0]-.1,1.3,p[2]),(p[0]-.1,2.3,p[2]),(-7.4,3.2,p[2])],.035,IRON,6)
    # signal box: brick base, glazed timber cabin, roof, aerial
    p=W(7,1);bx,bz=p[0],p[2]-.35
    box(m,(1.5,1.5,1.5),(bx,.75,bz),BRICK,ch=.03,step=.2)
    for k in range(9): box(m,(1.52,.012,1.52),(bx,.16*k+.12,bz),BRICK*.55,ch=.004,step=.4)
    box(m,(.5,1.05,.05),(bx+.3,.55,bz+.76),hexc('2f4a4a'),ch=.015);box(m,(1.75,.1,1.75),(bx,1.55,bz),CREAM*.8,ch=.02)
    for sx in(-.8,.8):
        for sz in(-.8,.8): box(m,(.1,1.2,.1),(bx+sx,2.2,bz+sz),CREAM*.85,ch=.015)
    for sz in(-.8,.8): box(m,(1.6,.4,.06),(bx,1.8,bz+sz),hexc('9a2f22'),ch=.015);box(m,(1.45,.62,.03),(bx,2.32,bz+sz),hexc('ffc06a'),ch=.01,em=.75)
    for sx in(-.8,.8): box(m,(.06,.4,1.6),(bx+sx,1.8,bz),hexc('9a2f22'),ch=.015);box(m,(.03,.62,1.45),(bx+sx,2.32,bz),hexc('ffc06a'),ch=.01,em=.75)
    for k in(-.4,0,.4):
        for sz in(-.82,.82): box(m,(.05,.64,.05),(bx+k,2.32,bz+sz),CREAM*.8,ch=.01)
        for sx in(-.82,.82): box(m,(.05,.64,.05),(bx+sx,2.32,bz+k),CREAM*.8,ch=.01)
    for sg in(-1,1): box(m,(1.12,.07,2.1),(bx+sg*.5,2.98,bz),hexc('4b4f57'),R(0,0,-sg*24),ch=.02)
    tube(m,[(bx,3.2,bz-.5),(bx,5.3,bz-.5)],[.035,.02],IRON*1.4,6)
    for k in range(4): tube(m,[(bx-.42+.07*k,4.0+k*.32,bz-.5),(bx+.42-.07*k,4.0+k*.32,bz-.5)],.014,IRON*1.4,5)
    box(m,(.09,.09,.09),(bx,5.35,bz-.5),hexc('ff4030'),ch=.02,em=1)
    for s in range(7): box(m,(.55,.05,.2),(bx+1.1,.2+.2*s,bz+.7-.2*s),IRON*1.5,ch=.012)
    # west side: brick warehouse with a loading door, windows, pipes, posters' boards
    wx=-7.35
    box(m,(1.6,7.5,30),(wx-.8,3.75,-10),BRICK*.86,ch=.05,step=.5)
    for k in range(7):
        z0=3.0-k*4.1
        box(m,(.28,7.3,.5),(wx+.06,3.65,z0),BRICK*.98,ch=.03,step=.4)
        for r_ in range(2):
            zc=z0-2.05;yc=4.2+r_*2.2;lit=rng.random()<.42;box(m,(.08,1.35,1.5),(wx+.02,yc,zc),hexc('ffb760')*(1 if lit else .0)+hexc('1c2830')*(0 if lit else 1),ch=.01,em=.55 if lit else 0)
            for q in(-.5,0,.5): box(m,(.06,1.4,.06),(wx+.08,yc,zc+q*1.4*.5),IRON,ch=.01)
            for q in(-.35,.1,.45): box(m,(.06,.05,1.55),(wx+.08,yc+q,zc),IRON,ch=.01)
            box(m,(.22,.12,1.8),(wx+.08,yc-.78,zc),CONC,ch=.02)
        if k%2==0:
            corr(m,a([wx+.06,.1,z0-3.4]),a([0,0,2.7]),a([0,2.7,0]),a([1.,0,0]),hexc('6b7a78'),pitch=.16,depth=.03);box(m,(.3,.3,3.0),(wx+.12,2.95,z0-2.05),IRON*1.3,ch=.03)
        else: tube(m,[(wx+.16,0,z0-.8),(wx+.16,7,z0-.8)],.07,IRON*1.5,8);tube(m,[(wx+.16,1.6,z0-.8),(wx+.16,1.6,z0-3.1),(wx+.16,.2,z0-3.1)],.05,IRON*1.5,8)
    # east: low wall + fence, wagon behind
    ex=7.45;box(m,(.35,.7,30),(ex,.35,-10),CONC*.9,ch=.05,step=.5)
    for k in range(16): tube(m,[(ex,.6,4-k*1.9),(ex,2.4,4-k*1.9),(ex-.25,2.75,4-k*1.9)],.035,IRON*1.5,6)
    for yy in(.9,1.6,2.35): tube(m,[(ex,yy,4.5),(ex,yy,-25)],.014,IRON*1.6,5,sub=1.5)
    for k,(zc,c) in enumerate(((-1.5,hexc('6a3b2c')),(-9.5,hexc('44545a')),(-17.5,hexc('7a6238')))):
        container(m,10.1,zc,2.6,7.2,2.7,c);box(m,(2.4,.3,7.4),(10.1,.05,zc),IRON,ch=.03)
    # north: the street beyond the gate
    box(m,(5.2,6.2,3),(-3.4,3.1,-19.5),hexc('54606a'),ch=.06,step=.5);box(m,(4.2,8.6,3),(2.0,4.3,-21),hexc('5e4b45'),ch=.06,step=.5);box(m,(5,5.4,3),(6.8,2.7,-20),hexc('4c5560'),ch=.06,step=.5)
    for (x0,y0,zf,nx,ny) in((-5.6,1.6,-17.95,5,3),(.3,1.6,-19.45,4,5),(4.7,1.4,-18.45,5,3)):
        for i in range(nx):
            for j in range(ny):
                lit=rng.random()<.45;box(m,(.55,.8,.05),(x0+i*.95,y0+j*1.45,zf),hexc('ffbd6e') if lit else hexc('1b242c'),ch=.01,em=.6 if lit else 0)
    lampmast(m,-6.4,1.2,4.6,1,0);lampmast(m,-6.4,-6.6,4.6,1,0);lampmast(m,6.6,-4.4,5.2,-1,0,True)
    # sleepers pile, cable drums, bins
    for k in range(6): box(m,(2.0,.18,.22),(5.9,.1+.19*(k//3),-11.6+.24*(k%3)),WOOD*.6,R(0,84+k,0),ch=.03)
    return m
# ---- light: four groups, so the game can dim the north lamps (Lights out) without a second bake
WARM_S=[dict(pos=(-5.2,4.55,1.2),to=(-2.7,0,1.7),cone=58,reach=12,power=2.6,size=.10)]
WARM_N=[dict(pos=(-5.2,4.55,-6.6),to=(-2.7,0,-6.0),cone=58,reach=12,power=2.3,size=.10),dict(pos=(.5,2.55,-6.75),to=None,cone=None,reach=6.0,power=1.5,size=.22)]
COLD_N=[dict(pos=(5.4,5.1,-4.4),to=(1.8,0,-2.8),cone=50,reach=14,power=2.6,size=.08)]
MOON=[dict(dir=(-.45,-.78,-.43),power=1.0,size=.02)]
GROUPS=[WARM_S,WARM_N,COLD_N,MOON]
GX0,GZ0,GW,GD=-9.0,-24.0,20.0,32.0     # the patch of ground the baked picture covers (metres)
CAMS=[np.array([tx+3.0*z,13.6*z,tz+9.7*z]) for tx in(-2.2,3.2) for tz in(-5.2,1.2) for z in(.45,1.05)]   # every place the fight's camera goes
def seen(V,N,F):
    """drop the triangles no fight camera can see"""
    c=V[F].mean(1);n=N[F].mean(1);k=np.zeros(len(F),bool)
    for p in CAMS: k|=((p-c)*n).sum(1)>0
    F=F[k];u,inv=np.unique(F,return_inverse=True);return u,inv.reshape(F.shape)
def dump(name,V,N,C,E,G,EM,F,A,L):
    # quantised to what the game's vertex format holds
    b=lambda x:np.clip(np.rint(np.asarray(x)*255),0,255).astype(np.uint8)
    with open(f'{DIR}{name}.bin','wb') as f:
        f.write(json.dumps({"v":len(V),"i":int(F.size),"map":MAP}).encode()+b'\n')
        f.write(V.astype(np.float32).tobytes());f.write(N.astype(np.float32).tobytes())
        f.write(b(np.c_[C,EM]).tobytes());f.write(b(np.c_[A,E,G,L[3]]).tobytes());f.write(np.c_[L[0],L[1]].astype(np.float32).tobytes());f.write(np.c_[L[2],L[2]*0].astype(np.float32).tobytes())
        f.write(F.astype(np.int32).tobytes())
    print(name,len(V),'verts',F.size//3,'tris')
def build(tier):
    kit.LOW=tier=='low';m=yard();V,N,C,E,G,EM,F=m.cat()
    # every tile the rules call cover has something standing on it, and every open tile is clear at the middle (lamps and wires hang above 3.4)
    for y in range(14):
        for x in range(14):
            p=W(x,y);k=(np.abs(V[:,0]-p[0])<.42)&(np.abs(V[:,2]-p[2])<.42)&(V[:,1]<3.4);top=V[k][:,1].max() if k.any() else 0;t=MAP[y][x]
            want={'.':(0,.25),'h':(.55,1.5),'F':(1.5,3.0),'G':(.8,2.0),'B':(2.0,9),'J':(1.0,4),'~':(0,9)}[t]
            assert want[0]<=top<=want[1] or (t=='.' and _over(V[k])),(tier,x,y,t,top)
    gq=(np.array([[-9,-.012,-26],[14,-.012,-26],[14,-.012,8],[-9,-.012,8]],float),np.array([[0,2,1],[0,3,2]]))
    I=caster([(V,F),gq]);u,F2=seen(V,N,F);V,N,C,E,G,EM=[x[u] for x in(V,N,C,E,G,EM)]
    A=ao(I,V,N,24 if tier=='low' else 32,1.5);L=[sum(lit(I,V,N,l,8) for l in g) for g in GROUPS];dump('yard_'+tier,V,N,C,E,G,EM,F2,A,L);return I
def _over(V): return len(V)==0 or V[:,1].min()>-9   # wires, booms and rails may cross an open tile
def pictures(I):
    from PIL import Image
    w,h=640,1024;xs=GX0+(np.arange(w)+.5)*GW/w;zs=GZ0+(np.arange(h)+.5)*GD/h;X,Z=np.meshgrid(xs,zs);P=np.stack([X.ravel(),np.full(X.size,.004),Z.ravel()],1);N=np.tile([0,1.,0],(len(P),1))
    L=[sum(lit(I,P,N,l,14) for l in g) for g in GROUPS];A=ao(I,P,N,40,1.8);q=lambda a:np.clip(np.rint(np.clip(a/1.6,0,1)**.5*255),0,255).astype(np.uint8).reshape(h,w)
    Image.fromarray(np.stack([q(L[0]),q(L[1]),q(L[2])],-1)).save(DIR+'ground_lamps.png')
    Image.fromarray(np.stack([q(L[3]),(A*255).astype(np.uint8).reshape(h,w),q(L[3])*0],-1)).save(DIR+'ground_shade.png')
    # what reaches a person standing on each half tile (chest height, 0.5 m apart): how much of each group isn't blocked
    n=29;g=np.arange(n)*.5-7.0;gz=np.arange(n)*.5-9.5;X,Z=np.meshgrid(g,gz);out=[]
    P=np.stack([X.ravel(),np.full(X.size,1.35),Z.ravel()],1)
    for grp in GROUPS:
        acc=np.zeros(len(P))
        for l in grp:
            d=np.tile(-np.array(l['dir'],float),(len(P),1)) if 'dir' in l else np.array(l['pos'],float)-P;d/=np.linalg.norm(d,axis=1)[:,None];acc+=lit(I,P,d,{**l,'size':l['size']*2.5},16)
        out.append(q(acc).reshape(-1) if 0 else np.clip(np.rint(np.clip(acc/2.6,0,1)*255),0,255).astype(np.uint8).reshape(n,n))
    Image.fromarray(np.stack(out,-1),'RGBA').save(DIR+'probes_rgba.png');json.dump({"n":n,"x0":-7.0,"z0":-9.5,"step":.5,"scale":2.6,"rows":np.stack(out,-1).reshape(-1).tolist()},open(DIR+'probes.json','w'))
if __name__=='__main__':
    os.makedirs(DIR,exist_ok=True)
    I=build('high');pictures(I);build('low')

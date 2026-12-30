"""The other fights' yards, painted the way yard.py paints the first one (docs/painted-look.md).
    python3 tools/painted/places.py permit_office [quick]   -> /tmp/painted/permit_office/*
then  godot --headless --path . --script tools/painted/pack.gd -- permit_office   -> assets/painted/permit_office, data/painted_permit_office.json
Each place stands on its mission's own map in data/missions.json. Everything is made here in code."""
import json,os,sys,math
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import kit,yard as Y
from kit import *
from yard import W,RUST,TEAL,SLATE,OCHRE,BRICK,CONC,WOOD,IRON,CREAM,RED,TARP,BLACK,crate,barrel,barrier,tarp,lampmast
a_=np.array;GOLD=hexc('d59a2f');STONE=hexc('a89f8c');PLUM=hexc('5f4557');WARMGLASS=hexc('ffb760');LANTERN=hexc('ff9a3c');GREEN=hexc('4d6b45');NIGHTGLASS=hexc('1c2830');STEEL=hexc('8d949c');NAVY=hexc('33425c')
rnd=lambda:kit.rng
def u(a,b): return kit.rng.uniform(a,b)
def lamp(p,power,reach,size=.12,to=None,cone=None): return dict(pos=p,to=to,cone=cone,reach=reach,power=power,size=size)

# ---------- things more than one place uses ----------
FONT={'P':'1110 1001 1110 1000 1000','E':'111 100 110 100 111','R':'1110 1001 1110 1010 1001','M':'10001 11011 10101 10001 10001','I':'1 1 1 1 1','T':'111 010 010 010 010','S':'0111 1000 0110 0001 1110','O':'0110 1001 1001 1001 0110','F':'111 100 110 100 100','C':'0111 1000 1000 1000 0111','D':'1110 1001 1001 1001 1110','N':'1001 1101 1011 1001 1001','L':'100 100 100 100 111','B':'1110 1001 1110 1001 1110','A':'0110 1001 1111 1001 1001','U':'1001 1001 1001 1001 0110','K':'1001 1010 1100 1010 1001','Y':'101 101 010 010 010',' ':'00 00 00 00 00','H':'1001 1001 1111 1001 1001','G':'0111 1000 1011 1001 0111','V':'101 101 101 101 010','W':'10001 10001 10101 11011 10001','X':'101 101 010 101 101','2':'111 001 111 100 111','4':'101 101 111 001 001'}
def sign(m,text,x,y,z,h,c,em=0):
    """block letters standing off a wall that faces south; x is the middle"""
    s=h/5;cells=[FONT[t].split() for t in text];w=sum(len(r[0])+1 for r in cells)-1;px=x-w*s/2
    for r in cells:
        for j,row in enumerate(r):
            k=0
            while k<len(row):
                if row[k]=='1':
                    n=1
                    while k+n<len(row) and row[k+n]=='1': n+=1
                    box(m,(n*s,s*1.02,.06),(px+(k+n/2)*s,y+(4-j)*s+s/2,z),c,ch=0,em=em);k+=n
                else: k+=1
        px+=(len(r[0])+1)*s
def awning(m,x,zb,zf,w,yb,yf,cols,n=8,drop=.2):
    """striped cloth from the back rail down to the front one"""
    L=math.hypot(zf-zb,yb-yf);an=math.degrees(math.atan2(yb-yf,zf-zb))
    for k in range(n):
        c=cols[k%len(cols)];xx=x-w/2+(k+.5)*w/n
        box(m,(w/n*.985,.035,L),(xx,(yb+yf)/2,(zb+zf)/2),c*u(.92,1.06),R(an,0,0),ch=.008,step=.35)
        box(m,(w/n*.96,drop*u(.85,1.1),.03),(xx,yf-drop/2,zf+.01),c*.92,ch=0)
def pile(m,x,y,z,w,d,cols,n,s=.12):
    """fruit, onions, fish heads: small tumbled lumps in a heap"""
    for k in range(int(n*(.24 if kit.LOW else 1))):
        px,pz=u(-w/2,w/2),u(-d/2,d/2);hh=.5*s+.10*(1-abs(2*px/w))*(1-abs(2*pz/d));c=cols[kit.rng.integers(len(cols))]
        box(m,(s,s,s),(x+px,y+hh,z+pz),c*u(.8,1.15),R(u(0,90),u(0,90),u(0,90)),ch=0)
def tray(m,x,y,z,w,d,c,fill,n=10,tilt=0,s=.12):
    Rm=R(tilt,0,0);p=a_([x,y,z]);box(m,(w,.03,d),p+Rm@a_([0,.015,0]),c*.8,Rm,ch=0)
    for sz in(-1,1): box(m,(w,.14,.03),p+Rm@a_([0,.08,sz*d/2]),c*u(.9,1.1),Rm,ch=0)
    for sx in(-1,1): box(m,(.03,.14,d),p+Rm@a_([sx*w/2,.08,0]),c*u(.9,1.1),Rm,ch=0)
    pile(m,x,y+.06,z,w*.8,d*.75,fill,n,s)
def stall(m,x,z,cols,goods,shut=False):
    """a market stall on two by two tiles: boarded back and sides (it hides people), a counter to the south, striped cloth over it"""
    wd=WOOD*u(.8,.95)
    for k in range(9): box(m,(.2,1.95,.05),(x-.84+k*.21,1.0,z-.86),wd*u(.8,1.1),ch=.01,step=.6)
    for sx in(-1,1):
        for k in range(6): box(m,(.05,1.5,.26),(x+sx*.9,.76,z-.72+k*.27),wd*u(.8,1.1),ch=.01,step=.6)
        for zz,hh in((-.88,2.75),(.62,2.28)): box(m,(.08,hh,.08),(x+sx*.9,hh/2,z+zz),wd*.8,ch=.012,step=.6)
    box(m,(1.78,.07,.72),(x,.9,z+.52),wd*1.12,ch=.015)
    for k in range(8): box(m,(.215,.84,.05),(x-.77+k*.22,.44,z+.86),(cols[k%2]*.75+wd*.25)*u(.85,1.05),ch=.01,step=.6)
    box(m,(1.7,.55,.8),(x,.28,z-.3),wd*.55,ch=.02);box(m,(1.72,.06,.4),(x,1.45,z-.62),wd*.9,ch=.01)
    pile(m,x,1.5,z-.62,1.5,.25,goods,14,.13)
    for k in range(3): tray(m,x-.58+k*.58,.95,z+.55,.52,.52,wd*1.1,[goods[k%len(goods)]],16,12,.13)
    awning(m,x,z-.98,z+.60,2.02,2.78,2.22,cols)
    box(m,(.1,.12,.1),(x,2.12,z+.3),hexc('ffd08a'),ch=0,em=1)
def fishcrates(m,x,z,n=3):
    for k in range(n):
        yy=.02+k*.27;r=R(0,u(-7,7),0)
        for sz in(-1,1): box(m,(.8,.2,.04),a_([x,yy+.12,z])+r@a_([0,0,sz*.3]),WOOD*u(.8,1.1),r,ch=0)
        for sx in(-1,1): box(m,(.04,.22,.62),a_([x,yy+.12,z])+r@a_([sx*.4,0,0]),WOOD*u(.8,1.1),r,ch=0)
        box(m,(.76,.14,.56),(x,yy+.09,z),hexc('9fb2bc') if k==n-1 else WOOD*.4,r,ch=0)
    for k in range(5 if kit.LOW else 9): box(m,(.34,.035,.09),(x+u(-.2,.2),.02+(n-1)*.27+.185,z+u(-.2,.2)),hexc('a9b9c4')*u(.7,1.1),R(u(-8,8),u(0,180),0),ch=0)
def sacks(m,x,z,c=hexc('8f7c52')):
    for (dx,dz,y,r) in((-.24,.02,0,8),(.25,-.05,0,-14),(0,.0,.3,30),(-.02,.03,.58,-6)):
        box(m,(.52,.3,.62),(x+dx,y+.15,z+dz),c*u(.85,1.08),R(0,r,u(-5,5)),ch=.11,step=.2)
def trestle(m,x,z,w,goods):
    box(m,(w,.06,.8),(x,.78,z),WOOD*1.05,ch=.012)
    for sx in(-1,1):
        for sz in(-1,1): box(m,(.06,.8,.06),(x+sx*(w/2-.18),.39,z+sz*.28),WOOD*.8,R(sz*12,0,0),ch=0)
    n=int(w/.48)
    for k in range(n): tray(m,x-w/2+(k+.5)*w/n,.81,z,w/n*.9,.62,WOOD*1.1,[goods[k%len(goods)]],14,0,.13)
def deck(m,x0,x1,z0,z1,rail=True):
    """high ground: a timber platform"""
    n=int((x1-x0)/.25)
    for k in range(n): box(m,((x1-x0)/n*.94,.07,z1-z0),(x0+(k+.5)*(x1-x0)/n,.865,(z0+z1)/2),WOOD*u(.78,1.08),ch=.012,step=.4)
    for zz in(z0+.05,z1-.05): box(m,(x1-x0,.16,.08),((x0+x1)/2,.75,zz),WOOD*.6,ch=.015)
    for xx in np.linspace(x0+.08,x1-.08,3):
        for zz in np.linspace(z0+.08,z1-.08,3): box(m,(.11,.75,.11),(xx,.37,zz),WOOD*.6,ch=.015)
    for k in range(8): box(m,((x1-x0)/8*.9,.55,.03),(x0+(k+.5)*(x1-x0)/8,.36,z1-.03),WOOD*u(.55,.75),ch=0)
    if rail:
        tube(m,[(x0+.05,.9,z0+.04),(x0+.05,1.8,z0+.04),(x1-.05,1.8,z0+.04),(x1-.05,.9,z0+.04)],.03,OCHRE*.9,8);tube(m,[(x0+.05,1.35,z0+.04),(x1-.05,1.35,z0+.04)],.022,OCHRE*.9,6)
    for sx in(-.22,.22): tube(m,[(x1-.45+sx,.02,z1+.1),(x1-.45+sx,.9,z1+.02)],.03,WOOD*.9,6)
    for s in range(3): box(m,(.44,.05,.06),(x1-.45,.2+.24*s,z1+.07),WOOD,ch=0)
def slab(m,prof,x,z,w,c,edge=.35,step=.5):
    """a side view (z, y) pushed out to width w: car bodies. prof runs round the outside"""
    n=len(prof);t=M()
    for k in range(n):
        a=a_(prof[k],float);b=a_(prof[(k+1)%n],float);d=a_([0,b[1]-a[1],b[0]-a[0]]);nn=np.cross(a_([1.,0,0]),d);nn/=np.linalg.norm(nn)+1e-9;ce=a_(prof,float).mean(0)
        if np.dot(nn,a_([0,(a[1]+b[1])/2-ce[1],(a[0]+b[0])/2-ce[0]]))<0: nn=-nn
        grid(t,a_([-w/2,a[1],a[0]]),a_([w,0,0]),d,nn,c,step*(2 if kit.LOW else 1),edge if np.linalg.norm(d)<.3 else .06)
    ce=a_(prof,float).mean(0)
    for sg in(-1,1):
        V=a_([[sg*w/2,q[1],q[0]] for q in prof]+[[sg*w/2,ce[1],ce[0]]]);t.add(V,np.tile([sg,0,0],(n+1,1)),c*.97,np.r_[np.full(n,.4),0],[[n,k,(k+1)%n] for k in range(n)])
    V,N,C,E,G,EM,F=t.cat();m.add(V+a_([x,0,z]),N,C,E,F)
def van(m,x,z,c,stripe,wide=1.66):
    """a parked van, nose to the south, on two by two tiles"""
    body=[(-.96,.34),(-.98,1.7),(-.88,1.86),(-.2,1.92),(.30,1.88),(.42,1.78),(.70,1.20),(.94,1.08),(1.0,.92),(1.0,.36)]
    slab(m,body,x,z,wide,c);n=R(26,0,0)
    box(m,(wide*.84,.56,.03),(x,1.50,z+.575),NIGHTGLASS*1.7,R(-25.5,0,0),ch=0,step=.4)
    for sx in(-1,1):
        box(m,(.03,.42,.42),(x+sx*wide/2,1.45,z+.20),NIGHTGLASS*1.7,ch=0);box(m,(.03,.42,.02),(x+sx*(wide/2+.005),1.1,z-.08),c*.45,ch=0);box(m,(.03,.17,1.86),(x+sx*(wide/2+.004),.92,z),stripe,ch=0,step=.6)
        for zz in(-.60,.62):
            tube(m,[(x+sx*(wide/2-.14),.28,z+zz),(x+sx*(wide/2+.03),.28,z+zz)],.28,BLACK,16,edge=.2);tube(m,[(x+sx*(wide/2+.03),.28,z+zz),(x+sx*(wide/2+.055),.28,z+zz)],.13,STEEL*.75,10)
        box(m,(.05,.1,.16),(x+sx*(wide/2+.07),1.28,z+.48),BLACK,ch=0);box(m,(.26,.14,.05),(x+sx*wide*.33,.82,z+1.0),hexc('f1ead0'),ch=0)
    box(m,(wide*.98,.13,.1),(x,.42,z+1.0),IRON*1.5,ch=.02);box(m,(wide*.44,.14,.03),(x,.74,z+1.005),IRON,ch=0);box(m,(.36,.1,.03),(x,.57,z+1.03),CREAM,ch=0)
    for k in range(4): box(m,(wide*.86,.02,.05),(x,1.925,z-.7+k*.24),c*.75,ch=0)
def bulbs(m,p,q,n,sag=.5,c=hexc('ffcf86'),r=.055,lanterns=False):
    """a line of bulbs or paper lanterns between two points"""
    p=a_(p,float);q=a_(q,float);t=np.linspace(0,1,9 if not kit.LOW else 5);P=p+(q-p)*t[:,None];P[:,1]-=sag*4*t*(1-t);tube(m,P,.012,BLACK,4,cap=False,sub=3)
    for k in range(n):
        f=(k+.5)/n;z=p+(q-p)*f;z[1]-=sag*4*f*(1-f)
        if lanterns: paper(m,z-a_([0,.24,0]),u(.17,.23),[LANTERN,LANTERN,hexc('ff7a34'),hexc('ffb84d')][k%4])
        else: box(m,(r*1.6,r*2,r*1.6),z-a_([0,r,0]),c,ch=0,em=1)
def paper(m,p,r,c):
    e=.95*r/.2;lathe(m,[(.06*e,-r*1.1),(r*.8,-r*.7),(r,0),(r*.8,r*.7),(.06*e,r*1.1)],tuple(p),c);m.em[-1][:]=.85
    for sg in(-1,1): box(m,(r*.7,.04,r*.7),a_(p)+a_([0,sg*r*1.12,0]),BLACK,ch=0)
def windows(m,x0,y0,zf,nx,ny,dx,dy,w=.6,h=.95,chance=.4,frame=CREAM*.7):
    for i in range(nx):
        for j in range(ny):
            on=kit.rng.random()<chance;x=x0+i*dx;y=y0+j*dy
            box(m,(w+.14,h+.14,.05),(x,y,zf),frame,ch=0);box(m,(w,h,.05),(x,y,zf+.02),WARMGLASS if on else NIGHTGLASS,ch=0,em=.6 if on else 0)
            box(m,(.04,h,.03),(x,y,zf+.05),frame*.7,ch=0);box(m,(w,.04,.03),(x,y+.1,zf+.05),frame*.7,ch=0);box(m,(w+.3,.09,.16),(x,y-h/2-.1,zf+.05),frame,ch=0)
def junction(m):
    p=W(*next((x,y) for y in range(14) for x in range(14) if Y.MAP[y][x]=='J'))
    box(m,(.6,1.25,.42),(p[0]-.1,.68,p[2]),hexc('5f6d5e'),ch=.03);box(m,(.5,1.05,.03),(p[0]-.1,.7,p[2]+.215),hexc('6d7c6a'),ch=.015);box(m,(.16,.16,.02),(p[0]-.1,.98,p[2]+.24),OCHRE*1.1,R(0,0,45),ch=.01);tube(m,[(p[0]-.1,1.3,p[2]),(p[0]-.1,2.3,p[2]),(-7.4,3.2,p[2])],.035,IRON,6)
def masts(m):   # the lamps stand where the first yard's do, their feet off the map
    lampmast(m,-7.05,1.2,4.6,1.54,0);lampmast(m,-7.05,-6.6,4.6,1.54,0);lampmast(m,7.12,-4.4,5.2,-1.43,0,True)
def mid(x0,x1,y0,y1): p=(W(x0,y0)+W(x1,y1))/2;return p[0],p[2]

# ---------- Saltmarket: the Permit Office ----------
SALT=[hexc('c8402c'),GOLD,GREEN*1.3,hexc('d8772f'),hexc('b9b18e')]
def permit_office():
    m=M()
    # stalls, a fish van and a stack of ice chests are the full cover
    stall(m,*mid(1,2,1,2),[GOLD,CREAM],[SALT[1],SALT[3]]);stall(m,*mid(10,11,1,2),[RED,CREAM],[SALT[2],SALT[0],SALT[4]]);stall(m,*mid(5,6,5,6),[TEAL,CREAM],[SALT[0],SALT[1],SALT[2]])
    van(m,*mid(11,12,9,10),CREAM*.92,TEAL*.9)
    x,z=mid(3,3,10,11)
    for k,(zz,c) in enumerate(((-.48,TEAL*1.1),(.46,hexc('9aa7a6')))):
        for j in range(2): box(m,(.88,.78,.86),(x+u(-.02,.02),.42+j*.83,z+zz),c*u(.85,1.05),R(0,u(-3,3),0),ch=.05);box(m,(.92,.09,.9),(x,.84+j*.83,z+zz),c*1.15,ch=.03)
        for sx in(-.2,.2): box(m,(.1,.1,.04),(x+sx,1.4,z+zz+.45),IRON*1.5,ch=0)
    # half cover
    p=W(5,2);fishcrates(m,p[0],p[2]);p=W(5,3);sacks(m,p[0],p[2])
    p=W(2,4);barrel(m,p[0]-.2,p[2]+.1,WOOD*.95);barrel(m,p[0]+.28,p[2]-.14,WOOD*.8);p=W(2,5);crate(m,p[0],0,p[2],(.86,.7,.8),5);pile(m,p[0],.72,p[2],.6,.55,[SALT[1]],22,.14)
    x,z=mid(9,10,4,4);trestle(m,x,z,1.9,SALT);p=W(10,6);fishcrates(m,p[0],p[2],3)
    x,z=mid(1,2,8,8);trestle(m,x,z,1.85,[SALT[3],SALT[2],SALT[0]]);p=W(6,11);sacks(m,p[0],p[2],hexc('857350'));p=W(9,12);crate(m,p[0]-.05,0,p[2],(.84,.62,.8),-8);crate(m,p[0]+.05,.64,p[2]-.03,(.5,.3,.46),20)
    a=W(7,8);b=W(8,9);deck(m,a[0]-.5,b[0]+.5,a[2]-.5,b[2]+.5)
    p=W(7,8);tube(m,[(p[0]-.3,.9,p[2]-.3),(p[0]-.3,1.9,p[2]-.3)],.04,IRON*1.4,8);box(m,(.8,.05,.05),(p[0]-.1,1.88,p[2]-.3),IRON*1.5,ch=0);lathe(m,[(0,0),(.17,.0),(.2,.05),(.17,.1),(0,.1)],(p[0]+.2,1.5,p[2]-.3),CREAM,rot=R(90,0,0))
    junction(m)
    # the records window: a booth on the front of the office
    p=W(6,0);bx,bz=p[0],p[2]-.1
    box(m,(1.1,2.3,.86),(bx,1.15,bz-.06),STONE*.95,ch=.04);box(m,(1.3,.14,1.05),(bx,2.36,bz-.02),STONE*1.15,ch=.03);box(m,(.8,.72,.05),(bx,1.42,bz+.38),hexc('ffc06a'),ch=0,em=.85)
    for k in(-.27,0,.27): box(m,(.035,.74,.05),(bx+k,1.42,bz+.41),IRON,ch=0)
    box(m,(.95,.07,.28),(bx,1.0,bz+.46),WOOD*1.1,ch=.012);sign(m,'RECORDS',bx,2.46,bz+.42,.24,GOLD,.5)
    # the Permit Office itself, across the north side
    box(m,(15.6,6.6,3),(.3,3.3,-11.6),STONE*.72,ch=.06,step=.6);box(m,(15.9,.28,3.3),(.3,6.7,-11.6),STONE*.95,ch=.05,step=.8);box(m,(15.8,.9,.16),(.3,.45,-10.06),STONE*.5,ch=.03,step=.7)
    for k in range(9): box(m,(.34,6.4,.16),(-7.2+k*1.87,3.2,-10.04),STONE*.85,ch=.03,step=.6)
    windows(m,-6.25,2.2,-10.08,4,1,1.87,1,.72,1.25,.6);windows(m,3.1,2.2,-10.08,3,1,1.87,1,.72,1.25,.3);windows(m,-6.25,5.2,-10.08,8,1,1.87,1,.72,1.05,.35)
    box(m,(5.2,.95,.12),(-.5,3.85,-10.0),hexc('24303f'),ch=.02);sign(m,'PERMITS',-.5,3.99,-9.92,.66,CREAM,.35)
    for sx in(-3.9,2.9): box(m,(.75,2.6,.05),(sx,4.6,-9.98),NAVY,ch=0,step=.5);box(m,(.42,.42,.03),(sx,5.1,-9.94),CREAM*.9,R(0,0,45),ch=0)
    # west: the market hall under its tin roof, open to the yard
    box(m,(.4,6.4,30),(-10.9,3.2,-10),BRICK*.7,ch=.05,step=.8)
    for k in range(7):
        z0=4.0-k*4.1;corr(m,a_([-10.8,6.3,z0-4.05]),a_([0,0,4.05]),a_([3.75,-1.75,0]),a_([.42,.9,0]),(hexc('6f7f80') if k%2 else hexc('75604f'))*u(.9,1.05),pitch=.24,depth=.04,sv=.8)
        tube(m,[(-7.25,0,z0-.1),(-7.25,4.5,z0-.1)],[.1,.075],TEAL*.75,10);tube(m,[(-7.25,3.6,z0-.1),(-7.25,4.35,z0+.65)],.04,TEAL*.75,6);tube(m,[(-7.25,3.6,z0-.1),(-7.25,4.35,z0-.85)],.04,TEAL*.75,6);box(m,(.5,.35,.5),(-7.25,.17,z0-.1),CONC,ch=.05)
        zc=z0-2.1;on=k%3!=1;c=[GOLD,RED,TEAL][k%3];box(m,(1.0,.95,2.6),(-8.7,.48,zc),WOOD*.6,ch=.02,step=.5)
        for j in range(3): tray(m,-8.55,.96,zc-.8+j*.8,.8,.62,WOOD,[SALT[(k+j)%5]],12,0,.15)
        for j in range(6): box(m,(.9,.035,.44),(-9.3,2.5,zc-1.1+j*.44),(c if j%2 else CREAM)*.9,R(0,0,-14),ch=0)
        if on: box(m,(.12,.14,.12),(-8.3,3.0,zc),hexc('ffd08a'),ch=0,em=1);tube(m,[(-8.3,3.07,zc),(-8.3,5.0,zc)],.012,BLACK,4,cap=False)
    box(m,(.14,.3,30),(-7.2,4.52,-10),TEAL*.7,ch=.03,step=.8)
    bulbs(m,(-7.0,4.3,3.6),(-7.0,4.3,-4.4),9,.35);bulbs(m,(-7.0,4.3,-4.4),(-3.6,4.4,-9.7),6,.5);bulbs(m,(1.6,4.8,-9.7),(7.3,4.4,-6.8),6,.4)
    # bunting along the front of the hall
    for k in range(16): box(m,(.02,.26,.2),(-6.98,3.75-.12*math.sin(k*.8),2.6-k*.52),[RED,GOLD,CREAM,TEAL][k%4],R(45,0,0),ch=0)
    # east: the kerb, a railing, handcarts and what the vans brought
    ex=7.35;box(m,(.4,.34,30),(ex,.17,-10),CONC*.8,ch=.05,step=.6)
    for k in range(12): tube(m,[(ex,.3,4-k*2.4),(ex,1.15,4-k*2.4)],.05,IRON*1.4,8);lathe(m,[(0,.0),(.08,.03),(.08,.1),(0,.15)],(ex,1.12,4-k*2.4),IRON*1.6)
    for k in range(11): tube(m,[(ex,1.0,4-k*2.4),(ex,.72,2.8-k*2.4),(ex,1.0,1.6-k*2.4)],.018,IRON*1.6,5,sub=1.5)
    for (x,z,r) in((9.3,1.4,12),(9.6,-7.5,-20)):
        Rm=R(0,r,0);box(m,(1.2,.1,2.0),(x,.7,z),WOOD,Rm,ch=.02)
        for sx in(-1,1): box(m,(.05,.3,2.0),a_([x,.88,z])+Rm@a_([sx*.6,0,0]),WOOD*.9,Rm,ch=0);tube(m,[tuple(a_([x,.42,z])+Rm@a_([sx*.68,0,-.3])),tuple(a_([x,.42,z])+Rm@a_([sx*.76,0,-.3]))],.42,WOOD*.6,14)
        pile(m,x,.78,z,.9,1.5,[SALT[1],SALT[3]],70,.14)
    van(m,10.0,-3.0,TEAL*.8,CREAM);tarp(m,9.9,-12.5,2.4,3.2,1.5,TARP);fishcrates(m,8.6,-5.2,4);fishcrates(m,8.7,-4.3,2)
    # painted bay lines on the stones, and the drain
    for (x0,x1,z0,z1) in((-6.2,-3.8,-8.7,-6.3),(2.8,5.2,-8.7,-6.3),(-2.2,.2,-4.7,-2.3)):
        for zz in(z0,z1): box(m,(x1-x0,.012,.07),((x0+x1)/2,.004,zz),CREAM*.75,ch=0,step=.6)
        for xx in(x0,x1): box(m,(.07,.012,z1-z0),(xx,.004,(z0+z1)/2),CREAM*.75,ch=0,step=.6)
    for k in range(14): box(m,(.22,.02,.9),(-3.05,.002,4.0-k*1.0),IRON*1.1,ch=0)
    masts(m)
    return m

# ---------- Lantern Row: the march to the clock tower ----------
def leaves(m,p,r,n):
    """a clipped bush: a dark heart, and leaves set on it"""
    r=a_(r,float);lathe(m,[(0,-r[1]*.9),(r[0]*.7,-r[1]*.6),(r[0]*.86,0),(r[0]*.7,r[1]*.6),(0,r[1]*.9)],p,GREEN*.45)
    for k in range(int(n*(.30 if kit.LOW else 1))):
        d=kit.rng.normal(size=3);d[1]=abs(d[1])*.9-.25*(k%2);d/=np.linalg.norm(d);q=a_(p)+d*r*.92;s=u(.13,.21)*(1.6 if kit.LOW else 1);e=np.cross(d,[.3,1,.2]);e/=np.linalg.norm(e);f=np.cross(d,e);an=u(0,6.28);e,f=e*np.cos(an)+f*np.sin(an),f*np.cos(an)-e*np.sin(an);g=d*.45*s
        V=a_([q-e*s*.55-g,q+f*s*.5,q+e*s*.9+g,q-f*s*.5]);c=GREEN*(.62+.75*max(d[1],0)+u(-.1,.2));m.add(V,np.tile(d,(4,1)),c,.0,[[0,1,2],[0,2,3]])
def planter(m,x,z):
    """clipped trees in stone boxes: they stand either side of the road"""
    box(m,(1.86,.72,1.86),(x,.36,z),STONE*.85,ch=.06,step=.4);box(m,(1.96,.12,1.96),(x,.74,z),STONE*1.05,ch=.04,step=.5);box(m,(1.6,.06,1.6),(x,.79,z),hexc('2c231c'),ch=0)
    for (dx,dz) in((-.42,-.42),(.42,-.42),(-.42,.42),(.42,.42)):
        tube(m,[(x+dx,.8,z+dz),(x+dx*1.02,1.35,z+dz)],.06,WOOD*.6,6)
        leaves(m,(x+dx,1.8,z+dz),(.46,.62,.46),60)
def kiosk(m,x,z,c,trim,word,lanterns=True):
    box(m,(1.7,1.05,1.6),(x,.53,z-.05),c,ch=.03);box(m,(1.7,2.2,.08),(x,1.1,z-.82),c*.85,ch=.02)
    for sx in(-1,1): box(m,(.08,2.35,.08),(x+sx*.82,1.17,z+.7),trim,ch=.012);box(m,(.06,2.1,1.0),(x+sx*.83,1.05,z-.35),c*.9,ch=.02)
    box(m,(1.86,.08,.5),(x,1.1,z+.72),WOOD*1.15,ch=.015);box(m,(1.5,.7,.05),(x,1.62,z-.4),WARMGLASS,ch=0,em=.55)
    for sg in(-1,1): box(m,(2.0,.07,1.0),(x,2.62,z-.1+sg*.44),trim*.9,R(sg*22,0,0),ch=.015)
    for k in range(9): box(m,(.035,.05,1.14),(x-.92+k*.23,2.67,z+.4),trim*.65,R(22,0,0),ch=0)
    box(m,(1.5,.34,.05),(x,2.28,z+.9),hexc('241b1b'),ch=0);sign(m,word,x,2.17,z+.94,.22,GOLD,.6)
    if lanterns:
        for sx in(-.78,.78): paper(m,(x+sx,1.95,z+.95),.15,LANTERN)
    for k in range(4): lathe(m,[(0,0),(.09,.0),(.13,.09),(.12,.1),(0,.07)],(x-.6+k*.4,1.15,z+.75),CREAM*u(.8,1))
def crowdbar(m,x,z,rot):
    """steel crowd barriers, the sort police stand behind"""
    Rm=R(0,rot,0);w=lambda *p:tuple(a_([x,0,z])+Rm@a_(p,float))
    for dz in(-.14,.14):
        tube(m,[w(-.48,.12,dz),w(-.48,1.08,dz),w(.48,1.08,dz),w(.48,.12,dz)],.03,STEEL,8);tube(m,[w(-.48,.3,dz),w(.48,.3,dz)],.022,STEEL,6)
        for k in (range(0,6,2) if kit.LOW and kit.COARSE else range(6)): tube(m,[w(-.36+k*.145,.3,dz),w(-.36+k*.145,1.08,dz)],.013,STEEL*.9,5,cap=False,sub=2)
    box(m,(.62,.3,.02),w(0,.78,.18),NAVY*1.1,Rm,ch=0)
    for sx in(-.42,.42): box(m,(.07,.05,.7),w(sx,.05,0),STEEL*.8,Rm,ch=0)
def lantern_march():
    m=M()
    # full cover: a noodle bar, a bookstall, planted trees by the road, a police van, a bar's booth
    kiosk(m,*mid(1,2,1,2),hexc('7a2f2a'),GOLD*.85,'BOOKS',False);kiosk(m,*mid(11,12,1,2),hexc('2f5a57'),RED,'NOODLE' if 0 else 'BAO' if 0 else 'SOUP' if 0 else 'BAR')
    planter(m,*mid(4,5,4,5));planter(m,*mid(8,9,4,5));van(m,*mid(1,2,8,9),NAVY*1.15,CREAM);x,z=mid(1,2,8,9);box(m,(1.2,.14,.22),(x,2.0,z-.1),IRON,ch=0)
    for sx,c in((-.4,hexc('6aa8ff')),(.4,hexc('6aa8ff'))): box(m,(.32,.13,.2),(x+sx,2.1,z-.1),c,ch=0,em=1)
    kiosk(m,*mid(11,12,8,9),hexc('6b4a2f'),hexc('8a4630'),'TEA')
    x,z=mid(1,2,1,2)
    for k in range(3):
        for j in range(5): box(m,(.12,.3,.22),(x-.7+j*.16+k*.55,1.3,z+.72),[RED,TEAL,GOLD,CREAM,PLUM][(j+k)%5]*u(.8,1.1),ch=0)
    # half cover
    for (x,y,r) in((5,2,0),(2,7,90),(9,11,8)): p=W(x,y);crowdbar(m,p[0],p[2],r)
    for (x,y) in((1,4),(11,7)):   # a bench round a lamp post's planter
        p=W(x,y);box(m,(.96,.5,.5),(p[0],.25,p[2]-.12),STONE*.8,ch=.04);box(m,(.98,.07,.62),(p[0],.55,p[2]-.02),WOOD*1.05,ch=.02)
        leaves(m,(p[0],.78,p[2]-.2),(.42,.22,.2),30)
    p=W(12,4)   # cafe tables stacked for the night
    for k in range(3): lathe(m,[(0,0),(.4,0),(.42,.03),(.4,.06),(0,.06)],(p[0]+u(-.04,.04),.3+k*.3,p[2]),WOOD*u(.8,1.15));tube(m,[(p[0],.02+k*.3,p[2]),(p[0],.3+k*.3,p[2])],.05,IRON*1.3,6)
    p=W(5,9)   # a print-shop pallet: the names, in bundles
    for k in range(4): box(m,(.94,.03,.17),(p[0],.1,p[2]-.36+k*.24),WOOD*.9,ch=0)
    for (dx,dz,h) in((-.22,-.2,.55),(.24,-.18,.7),(-.2,.24,.65),(.25,.25,.42)):
        box(m,(.42,h,.4),(p[0]+dx,.12+h/2,p[2]+dz),CREAM*u(.85,1.0),R(0,u(-5,5),0),ch=.01)
        box(m,(.05,h+.02,.42),(p[0]+dx,.12+h/2,p[2]+dz),RED*.9,ch=0)
    p=W(4,11);crate(m,p[0],0,p[2],(.84,.66,.7),10);box(m,(.5,.8,.04),(p[0]+.0,1.0,p[2]+.1),CREAM*.95,R(-12,10,0),ch=0);box(m,(.34,.08,.02),(p[0]+.02,1.12,p[2]+.14),RED,R(-12,10,0),ch=0);box(m,(.34,.06,.02),(p[0]+.02,.98,p[2]+.17),BLACK,R(-12,10,0),ch=0)
    junction(m)
    # the road they walk: kerbs, worn crossing stripes
    for sx in(-1.75,.75): box(m,(.16,.06,30),(sx,.02,-10),STONE*.75,ch=.02,step=.6)
    for zc in(2.0,-7.6):
        for k in range(5): box(m,(.3,.012,1.5),(-1.35+k*.44,.004,zc),CREAM*.7,ch=0,step=.4)
    # west: a terrace of tall student houses, shops below, lights above
    wx=-7.35;cols=[PLUM,BRICK*.95,hexc('4f4a63'),hexc('6d4d3c')]
    for k in range(5):
        z1=4.6-k*5.0;zc=z1-2.5;c=cols[k%4];h=[7.6,8.4,7.2,8.0,7.6][k]
        box(m,(2.2,h,4.94),(wx-1.1,h/2,zc),c*.9,ch=.05,step=.55);box(m,(.3,.22,5.0),(wx+.1,h-.1,zc),STONE*.8,ch=.03,step=.7);box(m,(.2,.14,4.96),(wx+.06,3.05,zc),STONE*.7,ch=.02,step=.7)
        for r_ in range(2):
            for q in(-1.5,0,1.5):
                on=kit.rng.random()<.62;yc=4.1+r_*1.95;box(m,(.07,1.3,.86),(wx+.01,yc,zc+q),STONE*.75,ch=0);box(m,(.07,1.14,.7),(wx+.03,yc,zc+q),WARMGLASS if on else NIGHTGLASS,ch=0,em=.6 if on else 0);box(m,(.05,1.14,.05),(wx+.07,yc,zc+q),c*.5,ch=0);box(m,(.05,.05,.7),(wx+.07,yc+.15,zc+q),c*.5,ch=0);box(m,(.2,.09,1.0),(wx+.08,yc-.72,zc+q),STONE*.8,ch=0)
        box(m,(.08,2.1,2.4),(wx+.02,1.35,zc-.9),hexc('ffb45c') if k%2==0 else NIGHTGLASS,ch=0,em=.5 if k%2==0 else 0);box(m,(.1,2.3,.9),(wx+.03,1.15,zc+1.4),[RED*.6,TEAL*.7,hexc('3a4a35'),GOLD*.5][k%4],ch=.02)
        for q in range(4): box(m,(.12,2.1,.06),(wx+.06,1.35,zc-2.1+q*.8),WOOD*.6,ch=0)
        for j in range(7): box(m,(.95,.035,.38),(wx+.5,2.72,zc-2.05+j*.38),([RED,CREAM] if k%2 else [GOLD,PLUM*1.1])[j%2],R(0,0,-22),ch=0)
        box(m,(.05,2.3,.8),(wx+.16,5.0,z1-.15),RED*.95,ch=0,step=.4)
        if k<4: paper(m,(wx+.75,2.95,zc+1.4),.2,LANTERN)
    # north: the union's steps, its columns and the clock tower at the end of the road
    for k in range(4): box(m,(9.4-k*.5,.2,.5),(-.5,.1+.2*k,-11.0-k*.45),STONE*(.8+.05*k),ch=.03,step=.6)
    box(m,(9,5.2,2.6),(-.5,3.3,-15.2),STONE*.62,ch=.05,step=.6);box(m,(9.4,.6,3.6),(-.5,5.7,-14.4),STONE*.9,ch=.05,step=.6)
    for k in range(6): xx=-4.4+k*1.56;tube(m,[(xx,.8,-13.0),(xx,5.3,-13.0)],[.27,.22],STONE*.95,14);box(m,(.66,.22,.66),(xx,5.35,-13.0),STONE,ch=.03);box(m,(.66,.2,.66),(xx,.88,-13.0),STONE*.9,ch=.03)
    for k in range(5): box(m,(.8,2.3,.05),(-3.62+k*1.56,2.2,-13.88),WARMGLASS if k!=1 else NIGHTGLASS,ch=0,em=.6 if k!=1 else 0)
    box(m,(2.3,10.2,2.3),(-.5,5.1,-15.6),STONE*.8,ch=.05,step=.6);box(m,(2.6,.3,2.6),(-.5,10.2,-15.6),STONE,ch=.04)
    for sg in(-1,1): box(m,(2.6,.1,1.8),(-.5,10.95,-15.6+sg*.72),hexc('4d6a63'),R(sg*40,0,0),ch=.02)
    tube(m,[(-.5,8.7,-14.40),(-.5,8.7,-14.36)],.86,hexc('ffe2a4'),20);m.em[-1][:]=.8;m.em[-2][:]=.8;m.em[-3][:]=.8
    box(m,(.07,.6,.03),(-.5,8.95,-14.3),BLACK,ch=0);box(m,(.5,.07,.03),(-.28,8.7,-14.3),BLACK,ch=0)
    for (bx,w,h,c) in((-6.6,2.6,5.4,BRICK*.8),(6.6,4.6,5.0,PLUM*.95)):
        box(m,(w,h,3),(bx,h/2,-13.6),c,ch=.05,step=.6);windows(m,bx-w/2+.7,1.9,-12.08,int(w/1.1),2,1.1,1.7,.55,.9,.5)
    # east: the bars' side, kept low: rails, a tram shelter's roofline, parked bicycles
    ex=7.4;box(m,(.35,.5,30),(ex,.25,-10),STONE*.6,ch=.05,step=.6)
    for k in range(18): tube(m,[(ex,.45,4-k*1.6),(ex,1.35,4-k*1.6)],.03,IRON*1.6,6)
    for yy in(.75,1.3): tube(m,[(ex,yy,4.5),(ex,yy,-25)],.022,IRON*1.7,5,sub=2)
    for k,(zc,c) in enumerate(((-1.0,hexc('3e5f5a')),(-8.6,hexc('7b3a2c')),(-15.5,PLUM))):
        box(m,(2.6,2.3,4.6),(10.3,1.15,zc),c*.8,ch=.05,step=.5)
        for j in range(9): box(m,(1.1,.04,.5),(8.75,2.05,zc-2.1+j*.52),([c*1.1,CREAM])[j%2],R(0,0,18),ch=0)
        for q in(-1.3,0,1.3): box(m,(.06,1.0,.95),(8.98,1.2,zc+q),WARMGLASS,ch=0,em=.5)
    for zc in(-5.0,-12.2):
        for j in range(3):
            for s in(-.34,.34): tube(m,[(8.2+j*.32,.33,zc+s-.02),(8.24+j*.32,.33,zc+s+.0)],.32,BLACK*1.3,14)
            tube(m,[(8.22+j*.32,.33,zc-.34),(8.22+j*.32,.75,zc-.1),(8.22+j*.32,.72,zc+.28),(8.22+j*.32,.33,zc+.34)],.022,[RED,TEAL,GOLD][j],5)
    # the lanterns: over the shops, over the stalls, never over a tile somebody walks on for long
    for k,(p,q,n) in enumerate((((-7.1,5.6,3.6),(-7.1,5.4,-4.6),7),((-7.1,5.4,-4.6),(-6.6,5.2,-11.5),5),((-6.8,5.0,-9.9),(-.5,5.6,-11.6),6),((-.5,5.6,-11.6),(7.2,4.2,-9.9),7),((7.35,3.6,-9.6),(7.35,3.4,-2.2),6),((7.35,3.4,-2.2),(7.35,3.6,4.2),5))): bulbs(m,p,q,n,.6,lanterns=True)
    for z in(-9.6,-2.2,4.2): tube(m,[(7.35,0,z),(7.35,3.7,z)],[.06,.045],IRON*1.3,8)
    masts(m)
    return m

def marchers(word='NAMES'):
    """the head of the march: a knot of students with paper lanterns behind a banner. It moves up the road, so it brings its own light"""
    m=M();r=np.random.default_rng(4);kit.rng=r
    lathe(m,[(0,.012),(.62,.012),(.74,.006)],(0,0,.06),BLACK*.35)
    spots=[(-.42,-.36),(-.14,-.42),(.14,-.42),(.42,-.36),(-.52,-.04),(-.22,-.08),(.08,-.10),(.36,-.05),(-.38,.24),(-.06,.22),(.24,.26),(.52,.20),(-.2,.52),(.12,.54)]
    coats=[RED,NAVY*1.3,hexc('7b6a4d'),TEAL*.9,PLUM*1.2,OCHRE*.9,hexc('6b7078')];skins=[hexc('d9a884'),hexc('8a5a3c'),hexc('c08a62'),hexc('e3bb99'),hexc('5e3d2b')]
    for k,(x,z) in enumerate(spots[:11] if kit.LOW else spots):
        h=r.uniform(.94,1.06);c=coats[k%7]*r.uniform(.85,1.1);f=skins[(k*3)%5];lean=r.uniform(-.03,.03)
        for sx in(-.055,.055): tube(m,[(x+sx,.02,z+(.05 if sx>0 else -.06)),(x+sx*.8,.62*h,z)],[.05,.065],hexc('2b2d36'),6,cap=False)
        lathe(m,[(.15,.56*h),(.155,.7*h),(.13,.95*h),(.16,1.2*h),(.12,1.3*h),(.05,1.35*h)],(x+lean,0,z),c,edge=[.6,0,0,.3,0,0])
        lathe(m,[(0,1.33*h),(.07,1.36*h),(.095,1.45*h),(.09,1.53*h),(0,1.60*h)],(x+lean,0,z-.01),f)
        hat=[RED*.9,hexc('3a2a20'),hexc('1f1d22'),GOLD*.8,hexc('5a3a22')][k%5];lathe(m,[(.1,1.47*h),(.108,1.52*h),(.08,1.6*h),(0,1.63*h)],(x+lean,0,z+.012),hat)
        if k<4: tube(m,[(x+.13,1.2*h,z),(x+.12,.98,z-.14),(x+.08,1.05,z-.26)],[.05,.04,.035],c*.9,6)
        else:
            sx=.13 if k%2 else -.13;tube(m,[(x+sx,1.22*h,z),(x+sx*1.5,1.42*h,z-.05),(x+sx*1.4,1.62*h,z-.1)],[.05,.042,.035],c*.9,6)
            if k%3!=1: tube(m,[(x+sx*1.4,1.55*h,z-.1),(x+sx*1.6,2.05*h,z-.14)],.012,WOOD*.8,4,cap=False);paper(m,(x+sx*1.6,1.94*h,z-.14),.105,[LANTERN,hexc('ffb84d')][k%2])
    box(m,(1.16,.42,.025),(0,.98,-.70),CREAM,ch=0,step=.25);box(m,(1.18,.05,.03),(0,1.17,-.70),RED,ch=0);t=M();sign(t,word,0,.84,.0,.26 if len(word)<6 else .17,RED*.9)
    V,N,C,E,G,EM,F=t.cat()
    for flip in(1,-1): m.add(V*a_([flip,1,flip])+a_([0,0,-.70-flip*-.02]),N*a_([flip,1,flip]),C,E,F)
    for sx in(-.57,.57): tube(m,[(sx,.75,-.70),(sx,1.32,-.70)],.018,WOOD,6)
    # The front banner faces where they're going, so from where you look the crowd hides it. The people at the back hold the same word
    # over their heads, leaning toward you: it covers heads of the crowd, never the road ahead, where a policeman may stand.
    b=M();box(b,(1.48,.46,.03),(0,0,0),CREAM*1.05,ch=0,step=.25,em=.3);box(b,(1.48,.07,.04),(0,.2,.004),RED,ch=0,em=.2);sign(b,word,0,-.17,.02,.28 if len(word)<6 else .185,BLACK*.5)
    V,N,C,E,G,EM,F=b.cat();Q=R(-46,0,0);m.add(V@Q.T+a_([0,1.74,.62]),N@Q.T,C,E,F,G,EM)
    for sx in(-.71,.71): tube(m,[(sx*.7,1.0,.6),(sx,1.52,.8),(sx,1.95,.42)],.02,WOOD,6)
    return m
def pack_marchers(word='NAMES'):
    for tier in('high','low'):
        kit.LOW=tier=='low';m=marchers(word);V,N,C,E,G,EM,F=m.cat();I=caster([(V,F),(a_([[-3,-.01,-3],[3,-.01,-3],[3,-.01,3],[-3,-.01,3]],float),a_([[0,2,1],[0,3,2]]))]);A=ao(I,V,N,24,.7)
        glow=sum(np.clip((d*N).sum(1),0,1)*w for d,w in((a_([0,.86,.5]),.85),(a_([-.7,.6,-.4]),.35)))   # their own lanterns, from above and behind
        Y.dump('march_'+tier,V,N,C,E,G,EM,F,A,[glow*(.35+.65*A),glow*0,glow*0,np.clip(N[:,1]*.5+.3,0,1)*A])

# ---------- Harbor Gate: the picket across the customs gate ----------
def fire(m,x,z):
    """an oil drum with holes punched in it and wood burning on top: a picket's fire"""
    barrel(m,x,z,RUST*.7)
    for k in range(7):
        t=k*2.4;box(m,(.05,.05,.03),(x+.285*math.cos(t),.28+.18*(k%3),z+.285*math.sin(t)),hexc('ff8a2c'),R(0,-math.degrees(t)+90,0),ch=0,em=1)
    for k in range(6): box(m,(.09,.5,.09),(x+u(-.1,.1),.9,z+u(-.1,.1)),WOOD*.35,R(u(-50,50),u(0,180),u(-40,40)),ch=0)
    lathe(m,[(.20,.84),(.17,1.0),(.09,1.18),(0,1.36)],(x,0,z),hexc('ff9a35'));m.em[-1][:]=1
    lathe(m,[(.11,.86),(.09,1.02),(0,1.2)],(x+.05,0,z+.09),hexc('ffd27a'));m.em[-1][:]=1
def placard(m,x,y,z,word,rot=0,lean=-44,c=CREAM,ink=BLACK*.5,s=.16,w=None):
    """a sign on a stick, propped up so the people who hold the line can read it"""
    b=M();w=w or .2+s*.94*len(word);box(b,(w,s*2.1,.03),(0,0,0),c*1.05,ch=0,step=.4,em=.32);box(b,(w,s*.22,.035),(0,s*.95,.003),RED,ch=0,em=.2);sign(b,word,0,-s*.62,.02,s,ink)
    tube(b,[(0,-s,-.03),(0,-.75,-.03)],.02,WOOD,5);V,N,C,E,G,EM,F=b.cat();Q=R(0,rot,0)@R(lean,0,0);m.add(V@Q.T+a_([x,y,z]),N@Q.T,C,E,F,G,EM)
def truck(m,x,z,c,load,w=2.0):
    """a lorry waiting to come through, nose and lamps to the south"""
    box(m,(w,1.15,1.25),(x,1.25,z-.75),c,ch=.09);box(m,(w*.96,.75,1.0),(x,2.15,z-.85),c*.95,ch=.12);box(m,(w*.86,.56,.05),(x,2.16,z-.33),NIGHTGLASS*1.6,ch=0,step=.5)
    box(m,(w*1.02,.26,.16),(x,.62,z-.08),IRON*1.5,ch=.03);box(m,(w*.5,.42,.04),(x,1.18,z-.11),IRON*.9,ch=0)
    for k in range(4): box(m,(w*.5,.035,.03),(x,1.04+k*.1,z-.085),STEEL*.7,ch=0)
    for sx in(-1,1):
        lathe(m,[(0,.05),(.15,.04),(.19,0)],(x+sx*w*.36,1.05,z-.12),hexc('fff0c4'),rot=R(90,0,0));m.em[-1][:]=1
        for zz in(-.8,-3.0,-4.0): tube(m,[(x+sx*(w/2-.22),.46,z+zz),(x+sx*(w/2+.02),.46,z+zz)],.46,BLACK,16,edge=.2)
        box(m,(.06,.34,.2),(x+sx*(w/2+.1),2.05,z-.4),BLACK,ch=0)
    box(m,(w,.18,3.9),(x,.95,z-3.35),IRON,ch=.02,step=.6);corr(m,a_([x-w/2,1.05,z-1.45]),a_([w,0,0]),a_([0,1.9,0]),a_([0,0,1.]),load);box(m,(w,1.9,3.8),(x,2.0,z-3.4),load,ch=.03,step=.6)
def bollard(m,x,z,rope=None):
    lathe(m,[(0,0),(.26,0),(.27,.06),(.17,.12),(.16,.42),(.25,.5),(.25,.58),(.12,.63),(0,.64)],(x,0,z),IRON*1.5,edge=[0,.5,.8,.2,.2,1,.6,.3,0])
    if rope is not None:
        for k in range(3): tube(m,[(x+.2*math.cos(t),.18+k*.07,z+.2*math.sin(t)) for t in np.linspace(0,6.28,9)],.035,WOOD*1.1,5,cap=False)
        tube(m,[(x,.3,z),tuple((a_([x,.3,z])+a_(rope))/2-a_([0,.35,0])),rope],.035,WOOD*1.1,5,sub=1)
def coil(m,x,z,c=WOOD*1.1,r=.40,n=5):
    for k in range(n): tube(m,[(x+(r-.02*(k%2))*math.cos(t),.06+k*.115,z+(r-.02*(k%2))*math.sin(t)) for t in np.linspace(0,6.28,11)],.062,c*u(.85,1.1),6,cap=False)
def drum(m,x,z,c,wrap=hexc('4a4038')):
    """a cable drum standing on its end, as tall as a man"""
    lathe(m,[(0,0),(.86,0),(.88,.04),(.88,.12),(.70,.13),(.76,.2),(.76,1.42),(.70,1.48),(.88,1.49),(.88,1.6),(.84,1.63),(.16,1.63),(.15,1.5),(0,1.5)],(x,0,z),[c]*4+[wrap]*4+[c]*4+[BLACK]*2,edge=[0,.2,1,.8,.3,.2,.2,.3,.8,1,.4,.3,0,0])
    for k in range(8): box(m,(.012,.02,.66),a_([x,1.635,z])+R(0,k*45,0)@a_([0,0,.5]),c*.45,R(0,k*45,0),ch=0)
    for k in range(6): box(m,(.09,.03,.09),a_([x,1.64,z])+R(0,22+k*60,0)@a_([0,0,.42]),IRON*1.6,R(0,22+k*60,0),ch=0)
    for k in range(7): tube(m,[(x+.775*math.cos(t),.26+k*.165,z+.775*math.sin(t)) for t in np.linspace(0,6.28,13)],.05,wrap*(1.25 if k%2 else .85),5,cap=False)
HULL=hexc('23272e')
def customs_gate():
    m=M()
    # full cover: a container, a covered stack of coffee, the customs van, cable drums, and two walls of crates at the south
    container(m,*mid(2,3,1,2),1.86,1.86,2.15,TEAL);tarp(m,*mid(10,11,1,2),1.72,1.72,1.75,TARP)
    x,z=mid(0,1,6,7);van(m,x,z,hexc('47536a'),CREAM);box(m,(1.1,.13,.2),(x,2.0,z-.1),IRON,ch=0);box(m,(.8,.14,.18),(x,2.1,z-.1),GOLD,ch=0,em=.7)
    x,z=mid(12,13,6,7);drum(m,x,z,WOOD*1.05)
    x,z=mid(1,2,11,11)
    for sx in(-.47,.47):
        for j in range(2): crate(m,x+sx+u(-.02,.02),j*.83,z,(.9,.82,.86),u(-3,3),WOOD*u(.85,1.1))
    x,z=mid(11,12,11,11)
    for k,sx in enumerate((-.47,.47)):
        for j in range(6): box(m,(.88,.26,.84),(x+sx,.16+j*.275,z),[hexc('8f7c52'),hexc('857350')][k]*u(.85,1.08),R(0,u(-4,4),0),ch=.09,step=.3)
    box(m,(1.9,.1,.9),(x,.05,z),WOOD*.6,ch=0)
    # half cover: the barrier the trucks stopped at, drums, rope, sacks, the fire everybody stands round
    x,z=mid(6,7,3,3);barrier(m,x-.5,z,0);barrier(m,x+.5,z,0)
    for k in range(4): box(m,(.24,.2,.02),(x-.75+k*.5,.62,z+.135),RED,R(-14,0,0),ch=0)
    p=W(1,5);barrel(m,p[0]-.2,p[2]+.1,TEAL*.95);barrel(m,p[0]+.27,p[2]-.15,OCHRE*.95);p=W(12,5);coil(m,p[0],p[2])
    p=W(2,9);sacks(m,p[0],p[2]);p=W(9,9);crate(m,p[0],0,p[2],(.88,.62,.8),6);pile(m,p[0],.64,p[2],.6,.5,[hexc('a9b9c4'),hexc('9fb2bc')],20,.13)
    p=W(3,12);fire(m,p[0],p[2]);p=W(10,12);crate(m,p[0],0,p[2],(.84,.66,.8),-8);placard(m,p[0]-.03,1.02,p[2]+.12,'STRIKE',4)
    # the loading platform the strike is run from
    a=W(5,9);b=W(6,10);deck(m,a[0]-.5,b[0]+.5,a[2]-.5,b[2]+.5);x=(a[0]+b[0])/2
    b_=M();box(b_,(1.86,.46,.03),(0,0,0),CREAM*1.05,ch=0,step=.25,em=.32);box(b_,(1.86,.06,.035),(0,.2,.003),RED,ch=0,em=.2);sign(b_,'DOCK OUT',0,-.16,.02,.27,BLACK*.5)
    V,N,C,E,G,EM,F=b_.cat();Q=R(-42,0,0);m.add(V@Q.T+a_([x,1.62,a[2]-.36]),N@Q.T,C,E,F,G,EM)
    box(m,(.34,.5,.3),(a[0]-.22,1.15,a[2]-.18),IRON*1.3,R(0,14,0),ch=.03);box(m,(.26,.3,.02),(a[0]-.18,1.2,a[2]-.02),STEEL*.8,R(0,14,0),ch=0);box(m,(.46,.3,.34),(b[0]+.2,1.05,a[2]-.15),WOOD*.9,R(0,-12,0),ch=0)
    junction(m)
    # the road in, and the line somebody has painted right across it
    for sx in(-1.75,.75): box(m,(.16,.06,30),(sx,.02,-10),STONE*.7,ch=.02,step=.6)
    for k in range(12): box(m,(.46,.012,.12),(-2.75+k*.5,.004,-1.42),CREAM*.8,R(0,-38,0),ch=0)
    # north: the gate. Customs house to the west, a hut to the east, the pole up between them, and the lorries that can't get through
    truck(m,-.5,-10.6,hexc('7a4a35'),OCHRE*.85);truck(m,-.5,-16.6,TEAL*.8,RUST*.95)
    box(m,(5.4,5.6,3.2),(-5.0,2.8,-11.9),BRICK*.9,ch=.06,step=.55);box(m,(5.7,.26,3.5),(-5.0,5.7,-11.9),STONE*.8,ch=.05,step=.7);box(m,(5.5,.5,.14),(-5.0,.25,-10.26),STONE*.6,ch=.03,step=.7)
    windows(m,-7.0,1.75,-10.28,4,1,1.32,1,.66,1.15,.75);windows(m,-7.0,4.55,-10.28,4,1,1.32,1,.66,.9,.35)
    box(m,(4.3,.78,.12),(-4.95,3.18,-10.2),hexc('24303f'),ch=.02);sign(m,'CUSTOMS',-4.95,2.92,-10.12,.52,CREAM,.35)
    box(m,(1.5,2.5,1.5),(2.0,1.25,-10.9),STONE*.85,ch=.04);box(m,(1.8,.14,1.8),(2.0,2.56,-10.9),TEAL*.8,ch=.03);box(m,(1.1,.8,.05),(2.0,1.6,-10.13),WARMGLASS,ch=0,em=.8);box(m,(.05,.8,1.0),(1.23,1.6,-10.9),WARMGLASS,ch=0,em=.8)
    for k in(-.28,.28): box(m,(.05,.8,.04),(2.0+k,1.6,-10.1),STONE*.5,ch=0)
    box(m,(.3,1.1,.3),(1.05,.55,-9.95),RED*.8,ch=.03)
    for k in range(8): d=a_([-.28,.42,0]);q=a_([1.05,1.0,-9.95])+d*(k+.5);box(m,(.11,.5,.08),q,[RED,CREAM][k%2],R(0,0,33.7),ch=0)
    box(m,(6.4,4.4,3),(6.6,2.2,-12.6),hexc('5c6f73')*.8,ch=.05,step=.6);windows(m,4.3,1.7,-11.08,4,1,1.45,1,.7,1.0,.4)
    corr(m,a_([3.3,4.45,-14.2]),a_([6.6,0,0]),a_([0,.5,3.2]),a_([0,1,-.1]),RUST*.75,pitch=.25,depth=.03,sv=.8)
    # west: the long transit shed, its doors numbered, two of them open and lit
    wx=-7.45;box(m,(3.2,5.0,30),(wx-1.6,2.5,-10),BRICK*.72,ch=.05,step=.8);corr(m,a_([wx-3.3,6.3,4.8]),a_([0,0,-30]),a_([3.75,-1.2,0]),a_([.3,.95,0]),hexc('6b777a')*.8,pitch=.3,depth=.04,sv=1.0)
    for k in range(6):
        zc=2.2-k*4.6;on=k%2==0;box(m,(.12,3.1,2.9),(wx+.02,1.55,zc),STONE*.6,ch=0,step=.6);box(m,(.1,2.8,2.5),(wx+.06,1.4,zc),hexc('d98a3e') if on else TEAL*.55,ch=0,step=.6,em=.30 if on else 0)
        if on:
            for j in range(3): box(m,(.08,.8,.7),(wx+.1,.4+(j%2)*.8,zc-.7+j*.62),WOOD*.8,ch=0)
        else:
            for j in range(6): box(m,(.03,2.8,.03),(wx+.12,1.4,zc-1.0+j*.4),TEAL*.3,ch=0)
        box(m,(.05,.62,.62),(wx+.1,3.62,zc),CREAM*.8,ch=0)
        for j in range(k%3+1): box(m,(.04,.36,.08),(wx+.14,3.62,zc-.16+j*.16),hexc('24303f'),ch=0)
    # east: the edge of the quay, a ship tied up along it with her deck lights on, and the crane over the gate
    ex=7.35;box(m,(.5,.3,30),(ex,.15,-10),STONE*.75,ch=.05,step=.6)
    for k in range(13): box(m,(.12,.02,.5),(ex+.02,.31,3.6-k*2.2),GOLD*.8,ch=0)
    box(m,(8,.02,34),(11.8,.012,-11),hexc('0e1a22'),ch=0,step=.8)
    for k in range(26): box(m,(u(.5,1.6),.012,.05),(u(8.0,8.9),.03,u(-24,4)),hexc('2c4250')*u(.7,1.3),R(0,u(-12,12),0),ch=0)
    hx=9.3;box(m,(.3,2.7,25),(hx+.15,1.35,-10),HULL,ch=.05,step=.6);box(m,(.32,.5,25),(hx+.13,.25,-10),RUST*.9,ch=0,step=.7);box(m,(.36,.16,25.1),(hx+.14,2.72,-10),CREAM*.8,ch=.02,step=.8)
    box(m,(5,.1,25),(hx+2.7,2.5,-10),hexc('5a4433')*.8,ch=0,step=.8)
    for k in range(11): lathe(m,[(0,.02),(.13,.02),(.16,0)],(hx-.01,1.75,1.4-k*2.2),WARMGLASS if k%3 else NIGHTGLASS,rot=R(0,0,90));m.em[-1][:]=.8 if k%3 else 0
    for k in range(15): tube(m,[(hx+.15,2.75,2.2-k*1.75),(hx+.15,3.45,2.2-k*1.75)],.025,CREAM*.8,5,cap=False)
    for yy in(3.1,3.44): tube(m,[(hx+.15,yy,2.3),(hx+.15,yy,-22.4)],.018,CREAM*.8,4,sub=2,cap=False)
    box(m,(3.4,2.4,4.2),(hx+2.4,3.7,-15.5),CREAM*.7,ch=.05,step=.6)
    for q in(-1.3,0,1.3): box(m,(.06,.8,.8),(hx+.68,4.0,-15.5+q),WARMGLASS,ch=0,em=.6)
    for k in range(3): n_=len(m.v);container(m,hx+1.6,-1.5-k*3.1,1.7,2.7,1.3,[RUST,OCHRE*.9,SLATE][k]);m.v[n_:]=[v+a_([0,2.5,0]) for v in m.v[n_:]]
    for (zc,to) in((1.2,(hx+.1,2.6,2.6)),(-3.6,(hx+.1,2.6,-1.6)),(-8.6,(hx+.1,2.6,-6.8))): bollard(m,8.02,zc,to)
    cx=4.9;cz=-16.5
    for (sx,sz) in((-1.7,-1.6),(1.7,-1.6),(-1.7,1.6),(1.7,1.6)): tube(m,[(cx+sx,0,cz+sz),(cx+sx*.55,7.2,cz+sz*.5)],[.17,.12],OCHRE*.85,8)
    for yy in(3.0,5.6): box(m,(3.0-yy*.12,.14,.14),(cx,yy,cz+1.1-yy*.04),OCHRE*.8,ch=0)
    box(m,(2.4,1.5,2.2),(cx,8.0,cz),OCHRE*.9,ch=.05);box(m,(1.4,.7,.05),(cx,8.1,cz+1.12),WARMGLASS,ch=0,em=.7);tube(m,[(cx,8.4,cz),(cx+3.8,11.6,cz+3.6)],.12,OCHRE*.85,7);tube(m,[(cx+3.8,11.5,cz+3.6),(cx+3.8,5.0,cz+3.6)],.02,BLACK,4,cap=False)
    masts(m)
    return m

# ---------- Foundry Flats: the picket at the gate ----------
COKE=hexc('26262b');HOT=hexc('ff7a26')
def ladle(m,x,z):
    """a pouring ladle set down in its cradle: as big as a small car, cold inside"""
    lathe(m,[(0,.30),(.62,.30),(.70,.42),(.80,1.55),(.88,1.60),(.88,1.72),(.76,1.72),(.70,1.45),(0,1.40)],(x,0,z),[IRON*1.5]*4+[RUST*1.05]*3+[COKE]*2,edge=[0,.3,.6,.3,.9,1,.5,.2,0])
    lathe(m,[(.77,.95),(.83,.97),(.84,1.12),(.79,1.14)],(x,0,z),RUST*.9,edge=[.6,1,1,.6])
    for sx in(-1,1):
        tube(m,[(x+sx*.78,1.04,z),(x+sx*.98,1.04,z)],.12,STEEL*.8,10);box(m,(.14,1.0,.5),(x+sx*.92,.5,z),OCHRE*.8,ch=.03);box(m,(.2,.12,1.3),(x+sx*.92,.06,z),OCHRE*.7,ch=.02)
def heap(m,x,z,w,d,h,c,n,s=.2):
    """a heap of coke or slag against nothing: lumps on a mound"""
    lathe(m,[(1.0,0),(.8,.35),(.45,.8),(.12,1.0),(0,1.02)],(0,0,0),c*.8);k=len(m.v)-1;m.v[k]=m.v[k]*a_([w/2,h*.92,d/2])+a_([x,0,z])
    for _ in range(int(n*(.35 if kit.LOW else 1))):
        t=u(0,6.28);q=u(.0,.95)**.7;px=x+q*w/2*math.cos(t);pz=z+q*d/2*math.sin(t);box(m,(s*u(.7,1.3),s,s),(px,h*.9*(1-q)+.04,pz),c*u(.7,1.35),R(u(0,90),u(0,90),u(0,90)),ch=0)
def pipes(m,x0,x1,z,h,c):
    """pipes racked on their sides, long ways across: iron posts either end hold them"""
    xs=x1-x0;xm=(x0+x1)/2;n=0
    for row in range(5):
        for k in range(4-(row%2)):
            tube(m,[(x0+u(.02,.12),.24+row*.29,z-.45+(k+.5*(row%2))*.30),(x1-u(.02,.12),.24+row*.29,z-.45+(k+.5*(row%2))*.30)],.145,c*u(.75,1.2),9,edge=.12,sub=.25)
            for xx in(x0+.05,x1-.05): tube(m,[(xx-.01,.24+row*.29,z-.45+(k+.5*(row%2))*.30),(xx+.01,.24+row*.29,z-.45+(k+.5*(row%2))*.30)],.10,BLACK,8)
    for xx in np.linspace(x0+.4,x1-.4,3):
        for sz in(-.52,.52): box(m,(.09,h,.09),(xx,h/2,z+sz*.9),OCHRE*.75,ch=.012,step=.6)
        box(m,(.1,.1,1.0),(xx,.05,z),OCHRE*.6,ch=0)
def ingots(m,x,z,w,n,c=STEEL):
    """pigs of iron stacked crosswise"""
    for j in range(n):
        for k in range(5):
            f=(k-2)*.2
            if j%2: box(m,(w*.96,.17,.16),(x,.1+j*.185,z+f*.95),c*u(.65,1.05),R(0,u(-2,2),0),ch=.03,step=.6)
            else:
                for q in range(max(1,int(round(w/.92)))): box(m,(.16,.17,.88),(x-w/2+.46+q*.92+f*.95,.1+j*.185,z),c*u(.65,1.05),R(0,u(-2,2),0),ch=.03,step=.6)
def foundry_gate():
    m=M()
    # full cover: pipe racks to the north, a ladle either side, stacked iron, mould boxes, two walls at the south
    pipes(m,W(2,1)[0]-.48,W(5,1)[0]+.48,W(2,1)[2],1.75,hexc('86654c'));pipes(m,W(8,1)[0]-.48,W(11,1)[0]+.48,W(8,1)[2],1.75,SLATE)
    ladle(m,*mid(0,1,3,4));ladle(m,*mid(12,13,3,4))
    for col,c in((3,hexc('7d6a55')),(10,hexc('6f6257'))):
        x,z=mid(col,col,6,7)
        for sz in(-.48,.48):
            for j in range(3): box(m,(.88,.5,.88),(x+u(-.02,.02),.27+j*.52,z+sz),c*u(.8,1.1),R(0,u(-3,3),0),ch=.04,step=.5);box(m,(.92,.07,.92),(x,.27+j*.52+.24,z+sz),hexc('77604f'),ch=.012,step=.6)
            for sx in(-.46,.46): box(m,(.05,.12,.3),(x+sx,1.2,z+sz),IRON*1.5,ch=0)
    x,z=mid(0,1,11,11);ingots(m,x,z,1.86,9);x,z=mid(12,13,11,11);ingots(m,x,z,1.86,9,hexc('7d6353'))
    # half cover: the barrow and coke, drums, and the picket's two fires
    x,z=mid(6,7,3,3);barrier(m,x-.5,z,0);barrier(m,x+.5,z,0)
    for k in range(4): box(m,(.24,.2,.02),(x-.75+k*.5,.62,z+.135),GOLD,R(-14,0,0),ch=0)
    p=W(1,9);heap(m,p[0],p[2],.95,.95,.9,COKE*1.6,46,.17);p=W(12,9);barrel(m,p[0]-.2,p[2]+.1,TEAL*.95);barrel(m,p[0]+.27,p[2]-.15,RUST*1.1)
    p=W(4,12);fire(m,p[0],p[2]);p=W(9,12);crate(m,p[0],0,p[2],(.84,.66,.8),-8);placard(m,p[0]-.03,1.05,p[2]+.08,'STRIKE',4)
    # the flat wagon the shift committee stands on
    a=W(6,7);b=W(7,8);deck(m,a[0]-.5,b[0]+.5,a[2]-.5,b[2]+.5);x=(a[0]+b[0])/2
    b_=M();box(b_,(1.86,.46,.03),(0,0,0),CREAM*1.05,ch=0,step=.25,em=.32);box(b_,(1.86,.06,.035),(0,.2,.003),RED,ch=0,em=.2);sign(b_,'SHIFT OUT',0,-.145,.02,.23,BLACK*.5)
    V,N,C,E,G,EM,F=b_.cat();Q=R(-42,0,0);m.add(V@Q.T+a_([x,1.62,a[2]-.36]),N@Q.T,C,E,F,G,EM)
    box(m,(.34,.5,.3),(a[0]-.22,1.15,a[2]-.18),IRON*1.3,R(0,14,0),ch=.03);box(m,(.26,.3,.02),(a[0]-.18,1.2,a[2]-.02),STEEL*.8,R(0,14,0),ch=0)
    junction(m)
    # the works railway, let into the stones, and the painted line at the gate
    for sx in(-1.35,.35):
        for q in(-.36,.36): box(m,(.07,.05,30),(sx+q,.012,-10),STEEL*.75,ch=0,step=.7)
    for k in range(15): box(m,(.42,.012,.12),(-2.75+k*.5*.8,.004,1.62),CREAM*.8,R(0,-38,0),ch=0)
    # north: the casting hall. One great arched door stands open on the furnaces, going cold behind it
    hz=-10.35;box(m,(4.7,7.4,3),(-5.35,3.7,hz-1.5),BRICK*.8,ch=.06,step=.6);box(m,(4.7,7.4,3),(4.35,3.7,hz-1.5),BRICK*.8,ch=.06,step=.6);box(m,(5.0,2.6,3),(-.5,6.1,hz-1.5),BRICK*.8,ch=.03,step=.6)
    for sx in(-1,1): box(m,(.36,4.9,.3),(-.5+sx*2.6,2.45,hz+.06),STONE*.75,ch=.04,step=.6)
    for k in range(7): t=math.pi*(k+.5)/7;box(m,(1.12,.36,.3),(-.5+2.45*math.cos(t),4.55+.75*math.sin(t),hz+.06),STONE*.8,R(0,0,math.degrees(math.atan2(.75*math.cos(t),-2.45*math.sin(t)))),ch=.03)
    box(m,(5.2,5.2,.1),(-.5,2.6,hz-3.4),hexc('5b2413'),ch=0,step=.6,em=.25)
    for sx in(-1.45,.45): box(m,(1.35,2.0,1.0),(sx,1.0,hz-2.8),IRON*1.1,ch=.05);box(m,(.8,.9,.06),(sx,1.1,hz-2.28),HOT,ch=0,em=.95);box(m,(.98,.12,.1),(sx,1.62,hz-2.26),RUST,ch=0);box(m,(1.3,.012,3.2),(sx,.006,hz-.8),hexc('7a2d12'),ch=0,step=.5,em=.22)
    box(m,(5.6,.92,.14),(-.5,6.1,hz+.06),hexc('241c1a'),ch=.02);sign(m,'FOUNDRY',-.5,5.78,hz+.15,.62,CREAM,.4)
    windows(m,-7.0,2.3,hz+.0,3,2,1.45,2.5,.95,1.7,.45,IRON*1.6);windows(m,2.95,2.3,hz+.0,3,2,1.45,2.5,.95,1.7,.3,IRON*1.6)
    for k in range(5): x=-7.6+k*3.55;box(m,(3.5,.12,2.4),(x+.3,8.0,hz-1.3),SLATE*.7,R(0,0,20),ch=.02,step=.8);box(m,(.1,1.15,2.4),(x-1.35,7.95,hz-1.3),WARMGLASS if k%2 else NIGHTGLASS,ch=0,em=.35 if k%2 else 0)
    for (x,z,h) in((-5.6,-15.2,12.5),(3.4,-15.8,13.5),(7.0,-14.8,11.0)): tube(m,[(x,0,z),(x,h,z)],[1.05,.7],BRICK*.75,16,sub=1.2);tube(m,[(x,h-.5,z),(x,h,z)],.82,STONE*.6,16)
    # west: the coke store, a conveyor over it, its bins open to the yard
    wx=-7.35;box(m,(.5,5.4,30),(wx-3.4,2.7,-10),BRICK*.6,ch=.05,step=.8)
    for k in range(7):
        z1=4.4-k*4.2;box(m,(3.3,2.3,.34),(wx-1.6,1.15,z1),CONC*.75,ch=.05,step=.6);zc=z1-2.1
        if k<6: heap(m,wx-1.8,zc,3.0,3.5,1.9,[COKE*1.5,hexc('6a4632'),COKE*1.3][k%3],60,.3);box(m,(.1,.5,.9),(wx+.02,.25,zc-1.2),OCHRE*.7,ch=0)
        tube(m,[(wx-.05,0,z1),(wx-.05,4.6,z1)],[.12,.1],IRON*1.5,8)
    box(m,(1.5,.3,30),(wx-1.3,4.75,-10),IRON*1.3,ch=.03,step=.8);corr(m,a_([wx-2.2,5.7,4.6]),a_([0,0,-29.5]),a_([2.0,-.35,0]),a_([.17,.98,0]),RUST*.85,pitch=.3,depth=.04,sv=1.0)
    for k in range(5): box(m,(.12,.12,.12),(wx-.35,4.45,2.2-k*4.6),hexc('ffd08a'),ch=0,em=1)
    # east: the siding. A string of slag pots on wagons, one of them still glowing, and the yard engine
    ex=7.4;box(m,(.35,.3,30),(ex,.15,-10),STONE*.6,ch=.05,step=.6)
    for q in(-.62,.62): box(m,(.09,.12,34),(9.6+q,.08,-10),STEEL*.7,ch=0,step=.8)
    for k in range(22): box(m,(2.0,.07,.3),(9.6,.03,4-k*1.45),WOOD*.4,ch=0,step=.8)
    for k in range(4):
        z=1.6-k*3.5;box(m,(1.9,.22,2.7),(9.6,.72,z),IRON*1.3,ch=.03,step=.6)
        for sz in(-.85,.85):
            for q in(-.72,.72): tube(m,[(9.6+q-.06,.38,z+sz),(9.6+q+.06,.38,z+sz)],.36,IRON,12)
        lathe(m,[(0,.85),(.45,.85),(.85,1.5),(.95,1.95),(.95,2.05),(.84,2.05),(.78,1.85),(0,1.8)],(9.6,0,z),[RUST*.8]*6+[HOT if k==1 else COKE*1.4]*2,edge=[0,.3,.3,.8,1,.6,0,0])
        if k==1: m.em[-1][-2*(11 if kit.LOW else 17):]=.9
    z=-13.6;box(m,(1.9,1.5,4.4),(9.6,1.6,z),TEAL*.75,ch=.08,step=.5);box(m,(2.0,1.5,1.6),(9.6,2.9,z-1.1),TEAL*.85,ch=.06);box(m,(2.2,.12,1.9),(9.6,3.7,z-1.1),IRON,ch=.03);box(m,(1.5,.6,.05),(9.6,3.05,z-.28),WARMGLASS,ch=0,em=.6);tube(m,[(9.6,2.3,z+1.3),(9.6,3.4,z+1.3)],[.2,.24],IRON,10);box(m,(1.92,.3,.06),(9.6,1.0,z+2.22),GOLD,ch=0)
    masts(m)
    return m

# ---------- Chapel Hill: St. Brannock's ----------
# ---------- things the last seven use ----------
def candles(m,x,y,z,n):
    for k in range(n):
        q=0 if n==1 else (k-(n-1)/2)*.16;h=u(.08,.18);tube(m,[(x+q,y,z+q*.4),(x+q,y+h,z+q*.4)],.032,CREAM*1.05,6);box(m,(.045,.09,.045),(x+q,y+h+.05,z+q*.4),hexc('ffc56a'),R(0,45,0),ch=0,em=1)
def hall(m):
    """the reading hall: bookcases up the west wall, brass lamps between them, and a red runner to the plaque"""
    for k in range(6):
        z=-9.6+k*2.5;box(m,(.7,4.2,2.2),(-8.35,2.1,z),WOOD*.62,ch=.03,step=.6);box(m,(.86,.18,2.4),(-8.32,4.28,z),WOOD*.8,ch=.03,step=.6)
        for j in range(6):
            box(m,(.06,.05,2.1),(-7.98,.32+j*.66,z),WOOD*.95,ch=0)
            for q in range(3 if kit.LOW else 7): h=u(.36,.52);w=1.96/(3 if kit.LOW else 7);box(m,(.09,h,w*.9),(-7.99,.36+j*.66+h/2,z-.98+(q+.5)*w),[PLUM,TEAL,BRICK,OCHRE*.8,STONE*.7,GREEN][kit.rng.integers(6)]*u(.65,1),ch=0)
        if k<5: tube(m,[(-7.95,2.7,z+1.25),(-7.6,2.85,z+1.25)],.03,GOLD,6);lathe(m,[(.05,.16),(.17,0),(0,0)],(-7.55,2.78,z+1.25),hexc('ffcf86'));m.em[-1][:]=.95
    box(m,(1.7,.014,11.6),(-.5,.005,-2.0),RED*.62,ch=0,step=.5)
    for sx in(-.78,.78): box(m,(.07,.018,11.6),(-.5+sx,.006,-2.0),GOLD*.8,ch=0,step=.6)
def desk(m,x,z):
    """a reading desk with a green lamp left on"""
    box(m,(.92,.07,.72),(x,.76,z),WOOD*1.05,ch=.015)
    for sx in(-.34,.34): box(m,(.2,.72,.62),(x+sx,.37,z),WOOD*.75,ch=.01);box(m,(.08,.03,.02),(x+sx,.55,z+.32),GOLD,ch=0)
    tube(m,[(x-.22,.8,z-.1),(x-.22,1.12,z-.1)],.018,GOLD,6);lathe(m,[(0,.12),(.06,.12),(.17,0),(.14,-.01),(0,.02)],(x-.22,1.08,z-.1),hexc('3f8a5c'));m.em[-1][:]=.55;box(m,(.13,.02,.13),(x-.22,1.07,z-.1),hexc('ffe2a0'),ch=0,em=1)
    box(m,(.34,.05,.26),(x+.16,.82,z+.06),CREAM*.95,R(0,u(-14,14),0),ch=0);box(m,(.3,.05,.22),(x+.18,.87,z+.04),[PLUM,BRICK,TEAL][kit.rng.integers(3)],R(0,u(-20,20),0),ch=0)
def riotvan(m,x,z,lit=False):
    van(m,x,z,NAVY*1.08,CREAM*.88);box(m,(1.2,.1,.2),(x,2.02,z-.1),IRON,ch=0)
    for sx,c in((-.36,hexc('5f9dff')),(.36,hexc('5f9dff'))): box(m,(.42,.13,.18),(x+sx,2.11,z-.1),c if lit else c*.35,ch=0,em=.95 if lit else 0)
    for k in range(5): box(m,(.03,.4,.03),(x-.6+k*.3,1.5,z+.98),IRON*1.3,ch=0)
def screen(m,x,y,z,w,h):
    """a monitor: the bars, the anchor, or snow"""
    kind=kit.rng.integers(3)
    if kind==0:
        for j,c in enumerate(('d9d4c4','c9a63c','3f9a96','6c9a4a','9a4f86','b3352c')): box(m,(w/6,h*.92,.03),(x-w/2+(j+.5)*w/6,y,z),hexc(c),ch=0,em=.55)
    elif kind==1:
        box(m,(w,h*.92,.03),(x,y,z),hexc('27466e'),ch=0,em=.55);lathe(m,[(0,0),(w*.17,.02),(w*.17,.03),(0,.03)],(x,y+h*.1,z),hexc('d9a884'),rot=R(90,0,0),seg=10);m.em[-1][:]=.55;box(m,(w*.62,h*.26,.02),(x,y-h*.28,z+.02),hexc('20242e'),ch=0,em=.4);box(m,(w*.96,h*.12,.02),(x,y-h*.38,z+.03),RED,ch=0,em=.6)
    else: box(m,(w,h*.92,.03),(x,y,z),hexc('7f97a8'),ch=0,em=.42)
def studio(m):
    """Continuity News 24: the wall of screens, the desk they read it from, and the lights hung over it"""
    box(m,(19,1.0,.3),(0,5.3,-11.4),NAVY*.8,ch=.02,step=.6);sign(m,'CONTINUITY NEWS 24',0,5.0,-11.2,.56,CREAM,.55)
    for i in range(7):
        for j in range(3): box(m,(1.72,1.18,.12),(-5.4+i*1.8,1.35+j*1.26,-11.42),BLACK*1.2,ch=.02,step=.8);screen(m,-5.4+i*1.8,1.35+j*1.26,-11.33,1.58,1.08)
    box(m,(4.6,.86,.7),(-.5,.43,-10.45),NAVY,ch=.04,step=.5);box(m,(4.9,.08,.9),(-.5,.9,-10.42),STEEL,ch=.02,step=.6);box(m,(4.3,.1,.03),(-.5,.62,-10.08),RED,ch=0,em=.75)
    for sx in(-6.9,6.4): box(m,(1.3,.5,.14),(sx,4.3,-11.25),hexc('2a1514'),ch=.02);sign(m,'ON AIR',sx,4.17,-11.16,.25,hexc('ff5040'),1)
    tube(m,[(-7.2,5.4,-9.9),(6.8,5.4,-9.9)],.06,IRON*1.6,6,sub=1.2)
    for k in range(6): x=-5.8+k*2.2;tube(m,[(x,5.35,-9.9),(x,5.1,-9.9)],.03,IRON,5);box(m,(.36,.3,.42),(x,4.95,-9.95),BLACK*1.3,R(28,0,0),ch=.02);box(m,(.28,.22,.03),(x,4.84,-10.16),hexc('fff1cf'),R(28,0,0),ch=0,em=1)
def camera(m,x,z,rot):
    """a studio camera on its pedestal"""
    Rm=R(0,180+rot,0);w=lambda *p:tuple(a_([x,0,z])+Rm@a_(p,float))
    lathe(m,[(.42,0),(.42,.14),(.3,.2),(.12,.26),(.1,.85),(0,.85)],(x,0,z),SLATE*.9);box(m,(.4,.34,.62),w(0,1.05,0),CREAM*.55,Rm,ch=.03);box(m,(.26,.24,.24),w(0,1.05,.4),BLACK,Rm,ch=.02);box(m,(.2,.18,.02),w(0,1.05,.53),hexc('6f8fae'),Rm,ch=0,em=.3);box(m,(.07,.07,.07),w(.12,1.27,.2),hexc('ff4a38'),Rm,ch=0,em=1);box(m,(.3,.22,.03),w(0,1.12,-.34),hexc('9fc0d8'),Rm,ch=0,em=.6)
def wire(m,a,b,y,at,along_z=False):
    """a coil of razor wire along the top of something"""
    n=max(2,int((b-a)*(1.1 if kit.LOW else 2.4)));p=[]
    for k in range(n*4+1): t=k*math.pi/2;q=a+(b-a)*k/(n*4);r=.17;p.append((at+r*math.cos(t),y+r*math.sin(t),q) if along_z else (q,y+r*math.sin(t),at+r*math.cos(t)))
    tube(m,p,.014,STEEL*1.1,4,cap=False,sub=3)
def tower(m,x,z):
    for sx in(-.8,.8):
        for sz in(-.8,.8): tube(m,[(x+sx,0,z+sz),(x+sx*.85,5.6,z+sz*.85)],.09,IRON*1.4,6)
    box(m,(2.3,.16,2.3),(x,5.65,z),CONC*.7,ch=.02);box(m,(2.1,.8,2.1),(x,6.1,z),SLATE*.8,ch=.03);box(m,(1.96,.62,1.96),(x,6.8,z),WARMGLASS,ch=0,em=.55);box(m,(2.5,.16,2.5),(x,7.2,z),IRON,ch=.03)
    for sx in(-.98,0,.98): box(m,(.07,.62,.07),(x+sx,6.8,z+.98),IRON,ch=0)
    lathe(m,[(0,.0),(.3,.04),(.34,.3),(0,.32)],(x,5.95,z+1.2),hexc('eaf4ff'),rot=R(70,0,0));m.em[-1][:]=1
def person(m,x,z,k,lift=0):
    """somebody in a crowd: coat, face, hat, and one in two holds a lantern up"""
    h=u(.94,1.06);c=[RED,NAVY*1.3,hexc('7b6a4d'),TEAL*.9,PLUM*1.2,OCHRE*.9,hexc('6b7078')][k%7]*u(.8,1.05);f=[hexc('d9a884'),hexc('8a5a3c'),hexc('c08a62'),hexc('e3bb99'),hexc('5e3d2b')][(k*3)%5];n=7 if kit.LOW else 12
    lathe(m,[(.13,lift),(.16,lift+.7*h),(.13,lift+.95*h),(.17,lift+1.2*h),(.05,lift+1.35*h)],(x,0,z),c,seg=n);lathe(m,[(0,lift+1.33*h),(.095,lift+1.44*h),(0,lift+1.6*h)],(x,0,z),f,seg=n);lathe(m,[(.108,lift+1.5*h),(.08,lift+1.6*h),(0,lift+1.63*h)],(x,0,z),[RED*.9,hexc('3a2a20'),hexc('1f1d22'),GOLD*.8][k%4],seg=n)
    if k%2: tube(m,[(x+.14,lift+1.2*h,z),(x+.24,lift+1.62*h,z-.04)],[.045,.035],c*.9,5);paper(m,(x+.25,lift+1.86*h,z-.05),.11,[LANTERN,hexc('ffb84d')][k%4//2])
def watching(m):
    """the city, along both sides of the road: they came out to see it"""
    for sx in(-1,1):
        for k in range(9 if kit.LOW else 16): person(m,sx*u(8.05,9.2),3.6-k*(1.45 if kit.LOW else .82)+u(-.2,.2),k+(3 if sx>0 else 0),.1)
    b=M();box(b,(2.3,.5,.04),(0,0,0),CREAM*1.05,ch=0,step=.4,em=.35);sign(b,'THE WHOLE CITY',0,-.12,.03,.2,RED*.9);V,N,C,E,G,EM,F=b.cat();Q=R(0,62,0)@R(-30,0,0);m.add(V@Q.T+a_([-8.0,2.5,-2.2]),N@Q.T,C,E,F,G,EM)

def sanctuary():
    m=M()
    enamel=hexc('537a76')
    # The two wards meet above the admissions window.
    box(m,(17,6,3),(0,3,-11.35),BRICK*.87,step=.6)
    for y in (.35,3.05,5.95):
        box(m,(17.3,.24,3.4),(0,y,-11.35),STONE*.84,step=.65)
    for x in (-7.55,1.45):
        windows(m,x,1.8,-9.83,5,2,1.4,2.7,.77,1.42,.55)
    box(m,(2.54,6.6,.32),(-.5,3.3,-9.73),STONE,step=.45)
    for w,h in ((1.36,.42),(.42,1.36)):
        box(m,(w,h,.09),(-.5,5.62,-9.52),WARMGLASS,ch=0,em=.7)
    box(m,(4.9,.76,.19),(-.5,3.65,-9.54),BLACK)
    sign(m,'RECORDS',-.5,3.42,-9.41,.45,CREAM,.28)
    x,_,z=W(6,0)
    sign(m,'ST BRANNOCK',-.5,4.62,-9.5,.5,CREAM,.3)
    box(m,(.95,2.45,.51),(x,1.225,z-.2),enamel)
    box(m,(.8,.93,.045),(x,1.52,z+.07),WARMGLASS,ch=0,em=.68)
    box(m,(.98,.12,.94),(x,2.48,z),CREAM)
    box(m,(.98,.09,.44),(x,1,z+.21),WOOD)
    for y,c in ((1.09,PLUM),(1.18,OCHRE)):
        box(m,(.4,.085,.28),(x-.14,y,z+.25),c,R(0,u(-8,8),0),ch=.01)
    # Mobile ward screens, with a folded canvas roof and a curtain down the front.
    for i,(a,b) in enumerate(((2,1),(10,1),(0,6),(11,6),(3,9))):
        x,z=mid(a,a+1,b,b+1)
        c=(enamel,SLATE,TARP)[i%3]
        box(m,(1.8,1.7,1.74),(x,.99,z),c*.78,step=.38)
        for dx in (-.89,.89):
            for dz in (-.88,.88):
                box(m,(.07,2,.07),(x+dx,1,z+dz),STEEL,ch=0)
        for k in range(7):
            # somebody is awake in there: the curtain glows, brighter toward the middle
            g=1-abs(k-3)/7;box(m,(.238,1.62,.07),(x+(k-3)*.24,1,z+.88),(c*(1-.42*g)+WARMGLASS*.42*g)*(1 if k%2 else .84),ch=0,em=.34*g)
        box(m,(1.05,.23,1.85),(x,1.99,z),c*.72)
        for s in (-1,1):
            box(m,(1.01,.08,1.95),(x+s*.48,2.04,z),CREAM*.85,R(0,0,-s*16))
        box(m,(1.94,.15,1.93),(x,1.86,z),c)
        box(m,(.38,.38,.04),(x-.52,1.44,z+.93),CREAM,ch=0)
        for w,h in ((.24,.08),(.08,.24)):
            box(m,(w,h,.03),(x-.52,1.44,z+.956),enamel,ch=0)
    # Linen trolleys with folded blankets and brass drawer pulls.
    for b,row in enumerate(Y.MAP):
        for a,t in enumerate(row):
            if t!='h': continue
            x,_,z=W(a,b)
            box(m,(.82,.64,.7),(x,.4,z),enamel*.82,ch=.04)
            for dy in (.26,.53):
                box(m,(.74,.23,.04),(x,dy,z+.36),STEEL)
                box(m,(.21,.045,.05),(x,dy,z+.4),OCHRE,ch=0)
            for k,c in enumerate((CREAM,STONE,CREAM)):
                box(m,(.66,.092,.52),(x,.766+k*.092,z),c,R(0,u(-7,7),0))
    for a,b in ((4,4),(8,10)):
        x,_,z=W(a,b)
        deck(m,x-.5,x+1.5,z-.5,z+1.5)
    for side in (-1,1):
        box(m,(1.4,1.25,14),(side*8.4,.625,-2.5),BRICK*.74,step=.7)
        for z in (-8,-4,0,4):
            box(m,(.78,2.4,.78),(side*8,1.2,z),STONE*.7,step=.5)
            box(m,(.9,.14,.9),(side*8,2.43,z),STONE)
            candles(m,side*8,2.5,z,3)
        for z in (-6,-2,2):   # names on the wall, and flowers under them
            box(m,(.05,.62,1.7),(side*7.68,.78,z),STONE*1.05,ch=.01)
            for j in range(4): box(m,(.03,.04,u(.7,1.4)),(side*7.64,.98-j*.13,z),BLACK*1.4,ch=0)
            pile(m,side*7.5,0,z,.2,1.5,[RED,CREAM,GOLD],10,.1)
        box(m,(.09,.018,13),(side*1.2,.003,-2.5),STONE*.68,step=.65,ch=0)
    junction(m)
    masts(m)
    return m


# ---------- Brightwater: the pool house ----------
def garden_party():
    m=M()
    # A tiled lap pool and villa beyond the north edge of the playable terrace.
    box(m,(18,5.6,3),(0,2.8,-15.5),STONE*.86,step=.7)
    windows(m,-7.5,1.56,-13.98,11,2,1.5,2.65,.94,1.67,.6)
    for x in (-6,-1.5,3,7.5):
        awning(m,x,-13.9,-12.9,3.9,3,2.56,[TEAL,CREAM])
    box(m,(13,.06,2.7),(-.5,.03,-11.2),hexc('3f9aa0'),step=.6,em=.42)
    for z in (-12.62,-9.78):
        box(m,(13.5,.15,.23),(-.5,.075,z),CREAM,step=.55)
    for x in (-7.12,6.12):
        box(m,(.23,.15,2.8),(x,.075,-11.2),CREAM)
    for k in range(14):
        box(m,(u(.28,.85),.01,.045),(u(-6,5),.064,u(-12.4,-10)),hexc('a9e2df'),ch=0,em=.6)
    # Three solid bays and two returns surround the camera console.
    x,z=mid(9,11,1,2)
    box(m,(2.9,2.22,.94),(x,1.11,z-.5),STONE)
    for s in (-1,1):
        box(m,(.94,2.22,.98),(x+s,1.11,z+.45),STONE)
        box(m,(.73,1.55,.05),(x+s,1.21,z+.95),TEAL,ch=0)
        for k in range(6):
            box(m,(.68,.068,.05),(x+s,.65+k*.23,z+.985),TEAL*.76,ch=0)
    box(m,(2.97,.16,1.98),(x,2.22,z),BRICK)
    box(m,(2.87,.32,.09),(x,2.46,z-.91),BRICK)
    awning(m,x,z-.96,z+.96,2.94,2.66,2.32,[OCHRE,CREAM],9)
    x,_,z=W(10,2)
    box(m,(.95,2.1,.59),(x,1.05,z-.16),IRON)
    for s in (-1,1):
        for y in (1.25,1.64):
            box(m,(.39,.31,.055),(x+s*.218,y,z+.15),STEEL*.88,ch=0,em=.28)
            box(m,(.34,.05,.02),(x+s*.218,y-.09,z+.184),NIGHTGLASS,ch=0)
    box(m,(.9,.085,.4),(x,.96,z+.23),BLACK)
    # Striped cabanas, topiary and a narrow hedge.
    for a,b in ((2,3),(10,7),(1,10)):
        x,z=mid(a,a+1,b,b+1)
        if a==10:
            planter(m,x,z)
            continue
        box(m,(1.8,1.91,1.78),(x,.955,z),TEAL*.75)
        box(m,(1.82,.41,.1),(x,2.10,z-.89),TEAL)
        box(m,(.8,1.5,.05),(x,.95,z+.9),WARMGLASS*.9,ch=0,em=.5)
        for q in(-.62,.62): paper(m,(x+q,1.72,z+1.02),.12,LANTERN)
        awning(m,x,z-.95,z+.94,1.94,2.32,1.95,[TEAL,CREAM])
        for s in (-1,1):
            box(m,(.42,1.75,.06),(x+s*.67,.945,z+.91),CREAM*.9)
            box(m,(.45,.11,.07),(x+s*.67,.89,z+.92),OCHRE)
    for b in (10,11):
        x,_,z=W(7,b)
        box(m,(.9,.54,.96),(x,.27,z),STONE)
        box(m,(.76,1.28,.95),(x,1.13,z),GREEN*.69,ch=.09)
        leaves(m,(x,1.67,z),(.34,.28,.35),46)
    # Linen cocktail tables, amber bottles and plates.
    for b,row in enumerate(Y.MAP):
        for a,t in enumerate(row):
            if t!='h': continue
            x,_,z=W(a,b)
            lathe(m,[(.39,0),(.34,.58),(.45,.72),(0,.72)],(x,0,z),CREAM*.88)
            lathe(m,[(.055,0),(.055,.19),(.025,.22),(.025,.31),(0,.31)],(x-.16,.72,z),OCHRE*.7)
            lathe(m,[(.11,0),(.15,.03),(0,.03)],(x+.12,.72,z+.08),STONE*1.12)
            candles(m,x+.02,.72,z-.18,1)
            for q in(-.2,.24): lathe(m,[(.045,0),(.012,.02),(.012,.1),(.05,.13),(.045,.24),(0,.2)],(x+q,.72,z+.24),hexc('c9d6d8'))
    x,_,z=W(6,5)
    deck(m,x-.5,x+1.5,z-.5,z+1.5,False)
    for s in (-1,1):
        x=s*7.84
        box(m,(.13,3.3,.13),(x,1.65,-13),WOOD)
        for z in (-9,-5,-1,3):
            box(m,(.13,3.3,.13),(x,1.65,z),WOOD)
            bulbs(m,(x,3.27,z),(x,3.27,z-4),7,.42)
            box(m,(.83,.58,3.6),(x,.29,z-2),STONE*.7,step=.5)
            for dz in (-.62,-1.54,-2.46,-3.38):
                leaves(m,(x,.94,z+dz),(.49,.62,.46),48)
    junction(m)
    masts(m)
    return m

# ---------- Harbor Exchange through Continuity Square ----------
def _final_frame(wall,height):
    """North elevation and side parapets. Leave the approach from the south open."""
    m=M()
    box(m,(19,height,3),(0,height/2,-13),wall,ch=.05,step=.65)
    for h in (.34,height-.16):
        box(m,(19.4,.32,3.4),(0,h,-13),STONE*.78,ch=.04,step=.7)
    for side in (-1,1):
        x=side*7.6
        box(m,(.48,.66,16),(x,.33,-3.5),wall*.88,ch=.04,step=.6)
        for z in range(-11,5,3):
            box(m,(.58,1.35,.58),(x,.675,z),wall,ch=.04,step=.45)
            box(m,(.67,.13,.67),(x,1.39,z),STONE*.82,ch=.02)
        for y in (.86,1.18):
            tube(m,[(x,y,-11),(x,y,4)],.034,IRON*1.4,6,sub=1)
    junction(m)
    masts(m)
    return m

def _final_tiles(mark):
    for row,line in enumerate(Y.MAP):
        for col,tile in enumerate(line):
            if tile==mark:
                x,_,z=W(col,row)
                yield x,z

def _final_platform(m,left,top,width,depth):
    x,_,z=W(left,top)
    deck(m,x-.5,x+width-.5,z-.5,z+depth-.5,rail=False)

def _final_station(m,label,c):
    """A single work tile with a raised nameboard behind the counter."""
    (x,z),=_final_tiles('B')
    box(m,(.86,2.35,.14),(x,1.175,z-.34),c,ch=.025,step=.42)
    box(m,(.91,.92,.66),(x,.46,z),c*.8,ch=.03)
    box(m,(.96,.08,.82),(x,.96,z),WOOD,ch=.015)
    box(m,(.78,.62,.08),(x,1.42,z-.2),NIGHTGLASS,ch=.02)
    for k in range(4):
        box(m,(.54-.06*k,.04,.02),(x-.03*k,1.58-.1*k,z-.15),CREAM,ch=0,em=.35)
    box(m,(.56,.04,.2),(x,1.04,z+.15),STEEL,R(10,0,0),ch=.01)
    box(m,(.84,.3,.04),(x,2.1,z-.245),BLACK,ch=.01)
    sign(m,label,x,2.02,z-.2,.16,CREAM,.25)

def _final_cases(m,c):
    for x,z in _final_tiles('h'):
        box(m,(.84,.69,.7),(x,.35,z),c*u(.8,1.05),ch=.035)
        box(m,(.88,.1,.74),(x,.74,z),IRON*1.4,ch=.02)
        for dx in (-.28,.28):
            box(m,(.07,.17,.05),(x+dx,.65,z+.37),STEEL,ch=.008)
        box(m,(.25,.06,.03),(x,.46,z+.36),CREAM*.85,ch=0)

def ledger_room():
    m=_final_frame(STONE*.68,5.8)
    windows(m,-8,4.3,-11.48,11,1,1.6,1,.85,1.42,.32)
    box(m,(6.4,.74,.12),(0,3.3,-11.3),hexc('1f2b27'),ch=.02);sign(m,'EXCHANGE',0,3.08,-11.22,.46,GOLD,.4)
    hall(m)
    for x in (-8,-4,0,4,8):
        box(m,(3.72,2.7,.25),(x,1.5,-11.38),WOOD*.55,ch=.03,step=.55)
        for dx in (-1.6,1.6):
            box(m,(.13,2.8,.18),(x+dx,1.5,-11.2),WOOD,ch=.02)
    # Server racks at the plaque, files bound in cloth on the archive shelves.
    for x,z in _final_tiles('F'):
        server=z==-8 and abs(x+.5)==1
        c=IRON if server else WOOD*.82
        box(m,(.94,1.94,.84),(x,.97,z),c,ch=.03,step=.42)
        for k in range(4):
            y=.28+.45*k
            box(m,(.84,.39,.04),(x,y,z+.42),NIGHTGLASS,ch=0)
            if server:
                for j in range(3):
                    box(m,(.66,.06,.03),(x,y-.1+j*.1,z+.45),SLATE,ch=0)
                box(m,(.05,.05,.02),(x+.25,y,z+.47),CREAM,ch=0,em=.5)
            else:
                for j in range(5):
                    h=u(.24,.36)
                    box(m,(.14,h,.06),(x-.31+.155*j,y-.18+h/2,z+.45),
                        (PLUM,TEAL,BRICK,OCHRE,STONE)[(j+k)%5]*u(.75,1),ch=0)
    _final_station(m,'BOOK',OCHRE)
    box(m,(.58,.17,.04),(-.5,.65,-7.65),GOLD,ch=.015)
    for x,z in _final_tiles('h'): desk(m,x,z)
    for left in (0,12): _final_platform(m,left,5,2,2)
    return m

def motor_pool():
    m=_final_frame(BRICK*.8,5.2)
    for x in (-6,-2,2,6):
        box(m,(3.55,3.35,.14),(x,1.68,-11.44),SLATE,ch=.03,step=.55)
        for k in range(11):
            box(m,(3.48,.045,.05),(x,.2+k*.3,-11.35),IRON*1.25,ch=0,step=.7)
        windows(m,x-1,4.14,-11.48,3,1,1,1,.75,.51,.15)
        for dx in (-1.75,1.75):
            box(m,(.1,.018,1.8),(x+dx,.002,-10.45),OCHRE*.85,ch=0)
    for x in (-4,0,4):   # a lamp over the doors, every second pier
        tube(m,[(x,3.7,-11.4),(x,3.75,-10.9),(x,3.55,-10.65)],.035,IRON*1.5,6);lathe(m,[(.05,.16),(.24,0),(.2,-.02),(0,-.01)],(x,3.42,-10.65),IRON*1.4);box(m,(.2,.05,.2),(x,3.38,-10.65),hexc('ffd08a'),ch=0,em=1)
    for col in (0,3.5,9.5,13):   # the bays are painted on the ground, and years of oil are in them
        for row in (1.5,8.5): box(m,(.09,.012,2.3),(col-6.5,.004,row-9),OCHRE*.9,ch=0,step=.6)
    sign(m,'NORTHGATE',0,4.55,-11.4,.42,CREAM,.3)
    for row in (1,8):
        for col in ((2,10) if row==1 else (1,11)): riotvan(m,*mid(col,col+1,row,row+1),lit=row==1)
    # The narrow bays hold paired steel tool lockers.
    for x,z in _final_tiles('F'):
        if z not in (-5,3): continue
        box(m,(.96,1.78,.83),(x,.89,z),TEAL*.8,ch=.03,step=.43)
        box(m,(.84,1.66,.04),(x,.89,z+.42),TEAL*u(.86,1.13),ch=.015,step=.4)
        for k in range(3):
            box(m,(.6,.04,.02),(x,1.36+k*.09,z+.45),IRON,ch=0)
        box(m,(.06,.25,.04),(x-.29,.84,z+.45),STEEL,ch=.01)
    for x,z in _final_tiles('h'): barrel(m,x,z,RUST if x<0 else OCHRE*.86)
    for x in (-9.4,9.4):
        for z in (-8,-4,0): van(m,x,z,SLATE,CREAM*.78)
    _final_station(m,'POOL',IRON)
    _final_platform(m,6,7,2,2)
    return m

def dead_air():
    m=_final_frame(SLATE*.8,5.6)
    studio(m)
    for x,z in _final_tiles('F'):
        box(m,(.95,1.85,.8),(x,.93,z),IRON*1.2,ch=.035,step=.45)
        for y in (.55,1.36):
            box(m,(.83,.69,.08),(x,y,z+.4),BLACK,ch=.025)
            screen(m,x,y,z+.45,.73,.56)
    _final_station(m,'AIR',NAVY)
    for x,z in _final_tiles('h'): camera(m,x,z,u(-30,30))
    for col,row in ((4,4),(10,8)): _final_platform(m,col,row,2,2)
    return m

def kell_gate():
    m=_final_frame(CONC*.7,6.3)
    for x in (-8,-6,-4,4,6,8):
        windows(m,x,1.95,-11.48,1,2,1,2.45,.88,1.25,.15)
        for dx in (-.32,-.16,0,.16,.32):
            tube(m,[(x+dx,1.2,-11.38),(x+dx,5.1,-11.38)],.027,IRON,6)
    box(m,(5,4,.25),(0,2,-11.38),NIGHTGLASS,ch=.03,step=.6)
    for k in range(17):
        box(m,(.085,4,.12),(-2.4+k*.3,2,-11.2),STEEL*.72,ch=.01,step=.6)
    for y in (.5,2,3.6): box(m,(5,.15,.12),(0,y,-11.1),IRON,ch=.02,step=.6)
    sign(m,'KELL',0,4.65,-11.43,.64,CREAM,.5)
    for sx in (-1,1): tower(m,sx*7.6,-11.3)
    wire(m,-6.4,6.4,6.45,-11.7)
    for sx in (-1,1): wire(m,-9.6,3.6,1.62,sx*7.6,True)
    for x,z in _final_tiles('F'):
        box(m,(.98,1.95,.95),(x,.98,z),CONC*u(.62,.83),ch=.025,step=.44)
        box(m,(.99,.14,.98),(x,2,z),STONE*.89,ch=.02)
        box(m,(.97,.18,.04),(x,1.45,z+.47),NAVY,ch=0)
        for j in range(4): box(m,(.13,.2,.03),(x-.38+j*.25,.24,z+.475),GOLD*.8 if j%2 else BLACK,R(0,0,-24),ch=0)
        wire(m,x-.5,x+.5,2.2,z)
    for x,z in _final_tiles('h'): barrier(m,x,z,0)
    _final_station(m,'LOCK',SLATE)
    _final_platform(m,5,5,4,1)
    for left in (2,10): _final_platform(m,left,10,2,2)
    return m

def the_square():
    m=_final_frame(STONE*.76,7.4)
    # Keep the ministry steps beyond the last playable row.
    for k in range(5):
        h=.18*(k+1)
        box(m,(13-.3*k,h,.37),(0,h/2,-9.8-.37*k),STONE*(.8+.035*k),ch=.02,step=.6)
    for x in (-6,-4,-2,0,2,4,6):
        box(m,(1.48,4,.08),(x,2.9,-11.48),NIGHTGLASS,ch=.02,step=.55)
        box(m,(1.46,.14,.06),(x,4.2,-11.41),OCHRE*.85,ch=0)
    for x in range(-7,8,2):
        tube(m,[(x,.9,-11.05),(x,6.1,-11.05)],[.32,.24],STONE,14)
        for y in (.99,6.05): box(m,(.8,.24,.8),(x,y,-11.05),STONE,ch=.04)
    box(m,(15.6,.52,1.22),(0,6.36,-11.14),STONE*.92,ch=.05,step=.6)
    for x in (-5,5):
        box(m,(1.1,4.6,.05),(x,3.8,-10.85),NAVY,ch=.01,step=.5)
        box(m,(.55,.55,.03),(x,5.14,-10.8),CREAM*.83,R(0,0,45),ch=0)
    for left in (1,11):
        planter(m,*mid(left,left+1,1,2))
        riotvan(m,*mid(left,left+1,9,10),lit=True)
    planter(m,*mid(5,6,6,7))
    for x,z in _final_tiles('h'): crowdbar(m,x,z,0)
    for left in (0,11): _final_platform(m,left,4,3,1)
    watching(m)
    for x in (-3.8,3.8):
        box(m,(.19,.055,14),(x,.018,-2.5),STONE*.7,ch=.015,step=.5)
    return m

S,N,C,MOON=Y.WARM_S,Y.WARM_N[:1],Y.COLD_N,Y.MOON
PLACES={
 'permit_office':(permit_office,[S+[lamp((-1.0,1.95,-2.4),1.9,3.4),lamp((3.2,2.2,1.3),1.3,4.0)],N+[lamp((-.5,1.6,-8.2),1.9,5.0,.2),lamp((-5.0,1.95,-6.4),1.7,3.4),lamp((4.0,1.95,-6.4),1.7,3.4)],C,MOON]),
 'lantern_march':(lantern_march,[S+[lamp((5.0,2.0,1.1),1.8,4.4,.2),lamp((-6.5,2.4,3.4),1.4,4.5,.25)],N+[lamp((-.5,4.4,-9.8),2.0,8.0,.4),lamp((5.0,2.0,-5.9),1.8,4.2,.2),lamp((-5.0,2.0,-5.9),1.4,3.6,.2)],C,MOON]),
 'customs_shed':(customs_gate,[S+[lamp((-3.5,1.35,3.0),2.4,5.0,.22),lamp((-1.22,1.05,-10.5),3.0,11,.12,(-1.4,0,-3.0),22),lamp((.22,1.05,-10.5),3.0,11,.12,(.6,0,-3.0),22),lamp((11.2,4.6,-1.5),1.9,6.5,.3)],N+[lamp((11.2,4.6,-9.5),1.9,6.5,.3),lamp((2.0,1.7,-9.9),1.5,4.6,.25),lamp((-5.0,1.8,-9.9),1.7,4.8,.4)],C,MOON]),
 'foundry_gate':(foundry_gate,[S+[lamp((-2.5,1.35,3.0),2.4,5.0,.22),lamp((9.0,2.6,-1.9),1.2,3.6,.4)],N+[lamp((-1.45,1.2,-12.3),2.6,8.5,.3),lamp((.45,1.2,-12.3),2.6,8.5,.3),lamp((-7.4,4.3,-2.4),1.6,4.6,.15),lamp((-7.4,4.3,-7.0),1.6,4.6,.15)],C,MOON]),
 'sanctuary':(sanctuary,[S+[lamp((-6.0,1.3,-1.1),1.7,3.8,.25),lamp((5.0,1.3,-1.1),1.7,3.8,.25),lamp((-3.0,1.3,1.9),1.7,3.8,.25)],N+[lamp((-.5,2.0,-8.1),2.2,6.5,.25),lamp((-4.0,1.3,-6.1),1.7,3.8,.25),lamp((4.0,1.3,-6.1),1.7,3.8,.25)],C,MOON]),
 'garden_party':(garden_party,[S+[lamp((-5.0,1.8,3.0),1.9,4.6,.25),lamp((6.4,2.7,1.0),1.7,7,.5)],N+[lamp((3.5,1.8,-6.0),2.1,5.2,.25),lamp((-4.0,1.8,-4.0),1.8,4.2,.25),lamp((-7.0,2.7,-7.0),1.5,6,.5)],C+[lamp((-3.5,.35,-10.0),1.5,5.5,.5),lamp((2.5,.35,-10.0),1.5,5.5,.5)],MOON]),
 'ledger_room':(ledger_room,[S+[lamp((-4.72,1.45,-1.0),1.5,3.6,.2),lamp((4.28,1.45,-1.0),1.5,3.6,.2),lamp((-.2,1.45,2.9),1.6,4.0,.2),lamp((-7.2,2.7,.4),1.6,6.5,.25)],N+[lamp((-.5,2.1,-7.1),2.2,6.0,.25),lamp((-1.72,1.45,-6.0),1.4,3.4,.2),lamp((2.28,1.45,-6.0),1.4,3.4,.2),lamp((-7.2,2.7,-7.1),1.6,6.5,.25)],C,MOON]),
 'motor_pool':(motor_pool,[S+[lamp((6.8,4.2,2.0),2.0,9,.2)],N+[lamp((-4.0,3.3,-10.5),2.2,8.5,.2),lamp((0,3.3,-10.5),2.2,8.5,.2),lamp((4.0,3.3,-10.5),2.2,8.5,.2)],C,MOON]),
 'dead_air':(dead_air,[S,N,C+[lamp((-.5,4.6,-9.8),2.6,10,.5),lamp((-5.0,3.0,-10.6),1.6,7,.6),lamp((4.5,3.0,-10.6),1.6,7,.6)],MOON]),
 'kell_gate':(kell_gate,[S,N+[lamp((-1.5,2.0,-7.1),2.0,5.2,.25)],C+[lamp((-7.6,5.9,-9.9),3.6,20,.12,(-2.0,0,-2.0),17),lamp((7.6,5.9,-9.9),3.6,20,.12,(2.0,0,1.0),17)],MOON]),
 'the_square':(the_square,[S+[lamp((-7.7,2.2,-.5),1.8,6.0,.4),lamp((7.7,2.2,.5),1.8,6.0,.4)],N+[lamp((-4.0,1.7,-10.4),2.2,8,.4),lamp((4.0,1.7,-10.4),2.2,8,.4),lamp((0,1.9,-10.2),2.0,8,.4)],C,MOON]),
}
if __name__=='__main__':
    me=sys.argv[1];quick='quick' in sys.argv;Y.MAP=next(q for q in json.load(open(os.path.join(Y.ROOT,'data','missions.json')))['missions'] if q['id']==me)['map']
    Y.DIR=f'/tmp/painted/{me}/';os.makedirs(Y.DIR,exist_ok=True);make,Y.GROUPS=PLACES[me]
    kit.COARSE=me in ('garden_party','kell_gate','the_square')
    def built():
        kit.rng=np.random.default_rng(7);m=make();V=np.concatenate(m.v)
        for y in range(14):          # nothing at the height of a person on an open tile
            for x in range(14):
                if Y.MAP[y][x]!='.': continue
                p=W(x,y);k=(np.abs(V[:,0]-p[0])<.33)&(np.abs(V[:,2]-p[2])<.33)&(V[:,1]>.25)&(V[:,1]<2.4)
                assert not k.any(),('something stands on an open tile',me,x,y,V[k][:3])
        return m
    Y.yard=built;I=Y.build('high');Y.pictures(I);Y.build('low')
    if me in ('lantern_march','the_square'): pack_marchers('NAMES' if me=='lantern_march' else 'EVERYONE')

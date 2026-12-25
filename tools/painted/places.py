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
FONT={'P':'1110 1001 1110 1000 1000','E':'111 100 110 100 111','R':'1110 1001 1110 1010 1001','M':'10001 11011 10101 10001 10001','I':'1 1 1 1 1','T':'111 010 010 010 010','S':'0111 1000 0110 0001 1110','O':'0110 1001 1001 1001 0110','F':'111 100 110 100 100','C':'0111 1000 1000 1000 0111','D':'1110 1001 1001 1001 1110','N':'1001 1101 1011 1001 1001','L':'100 100 100 100 111','B':'1110 1001 1110 1001 1110','A':'0110 1001 1111 1001 1001','U':'1001 1001 1001 1001 0110','K':'1001 1010 1100 1010 1001','Y':'101 101 010 010 010',' ':'00 00 00 00 00'}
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
        for k in range(6): tube(m,[w(-.36+k*.145,.3,dz),w(-.36+k*.145,1.08,dz)],.013,STEEL*.9,5,cap=False,sub=2)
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

# ---------- Saltmarket by night: Plate Row, from the print works to the canal (the short game's second job) ----------
def roll(m,x,y,z,r,L,rot=0):
    """a roll of newsprint on its side"""
    Rm=R(0,rot,0);d=Rm@a_([L/2,0,0]);c=CREAM*u(.86,1.0)
    tube(m,[tuple(a_([x,y+r,z])-d),tuple(a_([x,y+r,z])+d)],r,c,26,edge=.25,sub=.5)
    for sg in(-1,1): tube(m,[tuple(a_([x,y+r,z])+d*sg*1.0),tuple(a_([x,y+r,z])+d*sg*1.012)],r*.24,WOOD*.7,12)
    for f in(-.55,.55): tube(m,[tuple(a_([x,y+r,z])+d*(f-.03)),tuple(a_([x,y+r,z])+d*(f+.03))],r*1.008,WOOD*.95,26)
def bundles(m,x,z,n,rot=0):
    """tomorrow's paper, tied and stacked"""
    k=0
    while k<n:
        yy=(k//4)*.22;dx,dz=[(-.24,-.2),(.24,-.2),(-.24,.2),(.24,.2)][k%4];Rm=R(0,rot+u(-5,5),0);p=a_([x,yy+.11,z])+Rm@a_([dx,0,dz])
        box(m,(.44,.2,.36),p,CREAM*u(.8,1.0),Rm,ch=.012);box(m,(.05,.21,.37),p,WOOD*.7,Rm,ch=0);box(m,(.45,.21,.04),p,WOOD*.7,Rm,ch=0);k+=1
def barge(m,x0,x1,z,c,cabin=True):
    """a canal boat, moored: it lies on the water and everybody can see over it"""
    w=.78;L=x1-x0;xc=(x0+x1)/2
    for sz in(-1,1):
        box(m,(L-.9,.42,.09),(xc,.2,z+sz*w),c,ch=.02,step=.5);box(m,(L-.7,.07,.14),(xc,.44,z+sz*w),c*1.35,ch=.02,step=.6)
    for sg in(-1,1):
        for sz in(-1,1): tube(m,[(xc+sg*(L/2-.47),.22,z+sz*w),(xc+sg*(L/2-.12),.24,z+sz*.42),(xc+sg*L/2,.3,z)],.13,c*.95,8)
        box(m,(.9,.06,w*1.5),(xc+sg*(L/2-.62),.36,z),WOOD*.8,ch=0,step=.5);lathe(m,[(0,0),(.05,0),(.05,.22),(.09,.24),(.09,.3),(0,.3)],(xc+sg*(L/2-.55),.38,z),IRON*1.6)
    box(m,(L-1.4,.05,w*1.8),(xc,.12,z),WOOD*.4,ch=0,step=.6)
    if cabin:
        box(m,(L*.5,.62,1.1),(xc-.2,.62,z),c*.8,ch=.04,step=.4);box(m,(L*.53,.06,1.24),(xc-.2,.96,z),CREAM*.62,ch=.03,step=.5)
        for k in range(4): box(m,(.3,.22,.03),(xc-.2-L*.19+k*L*.127,.68,z+.56),WARMGLASS if k!=2 else NIGHTGLASS,ch=0,em=.7 if k!=2 else 0)
        tube(m,[(xc+L*.14,.98,z-.2),(xc+L*.14,1.35,z-.2)],.06,IRON*1.3,8)
    else:
        for k in range(5): crate(m,x0+.95+k*(L-1.9)/4.2,.14,z+u(-.12,.12),(.62,.44+.12*(k%2),.7),u(-9,9))
def housefront(m,x,z,w,d,h,c,nx,ny,facing='s',shop=None):
    """a brick house with lit windows; facing s (its front to us) or e (the west side of the street)"""
    if facing=='s':
        box(m,(w,h,d),(x,h/2,z),c,ch=.05,step=.55);zf=z+d/2;box(m,(w+.25,.22,d+.2),(x,h+.02,z),STONE*.75,ch=.03,step=.7);box(m,(w+.06,.12,.12),(x,2.9,zf+.03),STONE*.7,ch=.02,step=.7)
        windows(m,x-(nx-1)*.62,3.75,zf+.01,nx,ny,1.24,1.75,.62,1.05,.5,STONE*.75)
    else:
        box(m,(d,h,w),(x,h/2,z),c,ch=.05,step=.55);xf=x+d/2;box(m,(d+.25,.22,w+.1),(x,h+.02,z),STONE*.75,ch=.03,step=.7);box(m,(.14,.13,w),(xf+.03,2.95,z),STONE*.7,ch=.02,step=.7)
        for j in range(ny):
            for q in range(nx):
                zz=z-(nx-1)*.62+q*1.24;yy=3.95+j*1.75;on=kit.rng.random()<.5
                box(m,(.06,1.2,.8),(xf+.01,yy,zz),STONE*.75,ch=0);box(m,(.06,1.04,.64),(xf+.03,yy,zz),WARMGLASS if on else NIGHTGLASS,ch=0,em=.6 if on else 0);box(m,(.05,1.04,.05),(xf+.07,yy,zz),c*.5,ch=0);box(m,(.18,.09,.95),(xf+.07,yy-.64,zz),STONE*.8,ch=0)
        if shop is not None:
            box(m,(.08,1.7,w*.62),(xf+.02,1.45,z-w*.12),shop,ch=0,em=.45 if shop is WARMGLASS else 0,step=.7)
            for q in range(4): box(m,(.12,1.75,.07),(xf+.05,1.45,z-w*.12+(q-1.5)*w*.2),WOOD*.6,ch=0)
            box(m,(.1,2.2,.8),(xf+.02,1.1,z+w*.34),TEAL*.7,ch=.02)
def plate_row():
    m=M()
    # what stands on the street. North bank: newsprint, the paper's van, a shut stall, a tea stall
    x,z=mid(0,1,0,1)
    for (dy,dz) in((0,-.46),(0,.46),(.80,0)): roll(m,x,dy,z+dz,.46,1.82,u(-2,2))
    for sg in(-1,1): box(m,(.3,.14,.2),(x+sg*.6,.07,z+.98),WOOD*.8,R(0,0,0),ch=.02)
    van(m,*mid(11,12,0,1),hexc('c9c2ab')*.9,RED);x,z=mid(11,12,0,1);box(m,(1.1,.3,.05),(x,1.2,z+1.02),RED,ch=0)
    stall(m,*mid(4,5,3,4),[RED,CREAM],[SALT[0],SALT[3],SALT[2]]);kiosk(m,*mid(11,12,4,5),hexc('2f5a57'),GOLD*.85,'TEA')
    p=W(4,1);bundles(m,p[0],p[2],15,6);p=W(10,2);bundles(m,p[0]-.02,p[2],12,-8);p=W(1,3);roll(m,p[0],0,p[2],.41,.92,64);p=W(9,4);fishcrates(m,p[0],p[2],3)
    p=W(1,5);barrel(m,p[0]-.2,p[2]+.1,TEAL*.9);barrel(m,p[0]+.26,p[2]-.14,OCHRE*.9)
    # south bank: a fish stall, ice chests, crates, a loading deck
    stall(m,*mid(5,6,9,10),[TEAL,CREAM],[hexc('9fb2bc'),SALT[1],hexc('a9b9c4')])
    x,z=mid(0,1,10,11);tarp(m,x,z,1.72,1.72,1.7,TARP)
    a=W(9,10);b=W(10,11);deck(m,a[0]-.5,b[0]+.5,a[2]-.5,b[2]+.5)
    p=W(1,8);crate(m,p[0],0,p[2],(.86,.7,.8),7);p=W(7,8);fishcrates(m,p[0],p[2],3);p=W(12,9);barrel(m,p[0]-.2,p[2]-.12,SLATE);barrel(m,p[0]+.24,p[2]+.12,RED*.8);p=W(3,11);sacks(m,p[0],p[2])
    p=W(7,12);crate(m,p[0]-.04,0,p[2],(.84,.6,.78),-9);crate(m,p[0]+.08,.62,p[2],(.5,.3,.44),18);p=W(12,12);sacks(m,p[0],p[2],hexc('857350'))
    # the canal: stone lips, mooring posts, a timber bridge and a lock gate you can walk along
    zN,zS=-3.5,-1.5
    for zz,sg in((zN,-1),(zS,1)):
        for (x0,x1) in((-22,-4.05),(-1.95,2.95),(4.05,22)):
            n=max(1,int((x1-x0)/1.1))
            for k in range(n): box(m,((x1-x0)/n*.97,.13,.30),(x0+(k+.5)*(x1-x0)/n,.055,zz+sg*.02),STONE*u(.66,.84),ch=.03,step=.5)
    for x in(-6.2,-1.3,2.2,4.8,6.6): lathe(m,[(0,0),(.1,0),(.085,.3),(.13,.36),(.13,.44),(0,.47)],(x,.1,zN+.06),IRON*1.5,edge=[0,0,0,.6,.8,0])
    for x in(-6.4,.4,5.6): lathe(m,[(0,0),(.1,0),(.085,.3),(.13,.36),(.13,.44),(0,.47)],(x,.1,zS-.06),IRON*1.5,edge=[0,0,0,.6,.8,0])
    for k in range(15): box(m,(2.06,.06,.146),(-3.0,.05,zN-.05+(k+.5)*.14),WOOD*u(.72,1.05),R(0,u(-1,1),0),ch=.012,step=.5)
    for x in(-4.04,-1.96):
        box(m,(.14,.16,2.5),(x,.08,-2.5),WOOD*.6,ch=.02,step=.5);tube(m,[(x,.95,zN),(x,.95,zS)],.045,WOOD*1.05,8);tube(m,[(x,.55,zN),(x,.55,zS)],.03,WOOD*.9,6)
        for zz in(zN+.08,-2.5,zS-.08): box(m,(.11,1.0,.11),(x,.5,zz),WOOD*.95,ch=.02);box(m,(.15,.05,.15),(x,1.02,zz),WOOD*1.1,ch=.01)
    paper(m,(-4.10,1.3,zS-.10),.16,LANTERN);tube(m,[(-4.04,1.02,zS-.08),(-4.04,1.14,zS-.08)],.02,IRON,5)
    for k in range(4): box(m,(.23,.07,2.2),(3.11+k*.26,.07,-2.5),WOOD*u(.7,1.0),ch=.012,step=.5)
    box(m,(.16,.34,2.3),(2.95,.1,-2.5),TEAL*.7,ch=.03,step=.5);tube(m,[(4.06,.1,zN),(4.06,.92,zN),(4.06,.92,zS),(4.06,.1,zS)],.032,OCHRE,8)
    tube(m,[(4.06,.52,zN),(4.06,.52,zS)],.024,OCHRE,6)
    for zz,sg in((zN+.10,-1),(zS-.10,1)): tube(m,[(2.62,.1,zz),(2.62,.72,zz)],.05,IRON*1.5,8);tube(m,[(2.62,.74,zz-.2),(2.62,.74,zz+.2)],.028,IRON*1.7,6);tube(m,[(2.44,.74,zz),(2.80,.74,zz)],.028,IRON*1.7,6)
    barge(m,-1.75,1.35,-2.62,hexc('7a2f2a'));barge(m,5.0,10.4,-2.7,hexc('2f5a57'),False);barge(m,-13.4,-8.2,-2.5,hexc('46506b'))
    # north: the print works, its presses still warm, and the street the police come down
    box(m,(7.0,7.4,4),(-4.6,3.7,-12.7),BRICK*.74,ch=.05,step=.6);box(m,(7.3,.28,4.2),(-4.6,7.45,-12.7),STONE*.85,ch=.04,step=.7);box(m,(7.05,.7,.1),(-4.6,.35,-10.67),STONE*.5,ch=.03,step=.7)
    for k in range(5): box(m,(.3,7.1,.14),(-7.95+k*1.68,3.6,-10.66),BRICK*.95,ch=.03,step=.6)
    for k in range(4):
        x=-7.11+k*1.68;on=k!=3
        if k==2: box(m,(1.1,2.3,.07),(x,1.2,-10.66),hexc('ffc56e'),ch=0,em=.8);box(m,(1.35,.14,.3),(x,2.46,-10.6),STONE,ch=.03);box(m,(1.5,.1,.5),(x,.06,-10.4),STONE*.8,ch=.03)
        else:
            box(m,(1.2,1.7,.07),(x,1.75,-10.66),WARMGLASS if on else NIGHTGLASS,ch=0,em=.6 if on else 0,step=.6)
            for q in(-.3,0,.3): box(m,(.045,1.7,.05),(x+q,1.75,-10.61),IRON,ch=0)
            box(m,(1.2,.045,.05),(x,1.9,-10.61),IRON,ch=0)
        for j in range(2): box(m,(1.0,1.15,.06),(x,4.7+j*1.7,-10.66),WARMGLASS if (k+j)%3==0 else NIGHTGLASS,ch=0,em=.5 if (k+j)%3==0 else 0);box(m,(1.2,.1,.2),(x,4.05+j*1.7,-10.6),STONE*.8,ch=0);box(m,(.05,1.15,.05),(x,4.7+j*1.7,-10.62),IRON,ch=0)
    box(m,(5.4,.86,.14),(-4.6,3.38,-10.6),hexc('24303f'),ch=.02);sign(m,'PRINT ROOM' if 0 else 'PRESS',-4.6,3.10,-10.5,.58,CREAM,.5)
    housefront(m,5.6,-12.6,4.6,4,6.4,PLUM*.95,3,2);box(m,(1.5,1.6,.07),(4.6,1.35,-10.57),NIGHTGLASS,ch=0);box(m,(.9,2.2,.08),(6.5,1.1,-10.57),TEAL*.65,ch=.02)
    for (x,z) in((.4,-13.2),(2.2,-14.6)):
        van(m,x,z,NAVY*1.1,CREAM*.8)
        for sx,c in((-.42,hexc('6aa8ff')),(.42,hexc('ff5a48'))): box(m,(.32,.14,.22),(x+sx,2.06,z-.1),c,ch=0,em=1)
        for sx in(-.55,.55): box(m,(.28,.16,.04),(x+sx,.82,z+1.03),hexc('fff0c8'),ch=0,em=1)
    # west: a terrace that stops at the water and starts again
    cols=[hexc('6d4d3c'),TEAL*.62,BRICK*.85,PLUM*.9]
    for k,(zc,w,h) in enumerate(((2.6,3.9,7.2),(-6.0,4.7,7.8))): housefront(m,-8.55,zc,w,2.4,h,cols[k],3,2,'e',WARMGLASS if k else NIGHTGLASS)
    for k in range(9): box(m,(.95,.035,.38),(-6.95,2.72,-7.7+k*.38),([RED,CREAM])[k%2],R(0,0,-22),ch=0)
    housefront(m,-13.5,-6.5,6,6,8.6,hexc('4f4a63'),3,2,'e');housefront(m,-13.5,3.0,5,6,8.2,BRICK*.6,3,2,'e')
    # washing across the end of the canal, bulbs over the stalls
    bulbs(m,(-7.2,4.2,-4.2),(-7.2,4.1,-.4),5,.35);bulbs(m,(-7.1,4.4,-8.4),(-2.0,4.9,-10.5),6,.5);bulbs(m,(7.3,3.6,-9.4),(7.3,3.5,-4.2),6,.4,lanterns=True)
    # east: kept low. A kerb, a rail along the quay, sheds
    ex=7.4
    for (z0,z1) in((-24,-3.7),(-1.3,6)):
        box(m,(.35,.42,z1-z0),(ex,.2,(z0+z1)/2),STONE*.6,ch=.05,step=.6);n=int((z1-z0)/1.6)
        for k in range(n+1): tube(m,[(ex,.4,z0+k*(z1-z0)/n),(ex,1.2,z0+k*(z1-z0)/n)],.03,IRON*1.6,6)
        for yy in(.75,1.17): tube(m,[(ex,yy,z0),(ex,yy,z1)],.022,IRON*1.7,5,sub=2)
    box(m,(3.4,2.2,4.4),(10.4,1.1,-7.2),TEAL*.55,ch=.05,step=.5);box(m,(3.7,.1,4.7),(10.4,2.27,-7.2),SLATE*.8,R(0,0,-5),ch=.03,step=.6);box(m,(3.0,2.0,4.0),(10.2,1.0,2.4),BRICK*.6,ch=.05,step=.5);box(m,(3.3,.1,4.3),(10.2,2.07,2.4),SLATE*.7,R(0,0,-5),ch=.03,step=.6)
    for zc in(-6.4,-8.0): box(m,(.06,.9,.9),(8.67,1.25,zc),WARMGLASS,ch=0,em=.5)
    for z in(-9.4,-4.2): tube(m,[(7.3,0,z),(7.3,3.6,z)],[.06,.045],IRON*1.3,8)
    masts(m)
    return m

def marchers():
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
    box(m,(1.16,.42,.025),(0,.98,-.70),CREAM,ch=0,step=.25);box(m,(1.18,.05,.03),(0,1.17,-.70),RED,ch=0);t=M();sign(t,'NAMES',0,.84,.0,.26,RED*.9)
    V,N,C,E,G,EM,F=t.cat()
    for flip in(1,-1): m.add(V*a_([flip,1,flip])+a_([0,0,-.70-flip*-.02]),N*a_([flip,1,flip]),C,E,F)
    for sx in(-.57,.57): tube(m,[(sx,.75,-.70),(sx,1.32,-.70)],.018,WOOD,6)
    # The front banner faces where they're going, so from where you look the crowd hides it. The people at the back hold the same word
    # over their heads, leaning toward you: it covers heads of the crowd, never the road ahead, where a policeman may stand.
    b=M();box(b,(1.48,.46,.03),(0,0,0),CREAM*1.05,ch=0,step=.25,em=.3);box(b,(1.48,.07,.04),(0,.2,.004),RED,ch=0,em=.2);sign(b,'NAMES',0,-.17,.02,.28,BLACK*.5)
    V,N,C,E,G,EM,F=b.cat();Q=R(-46,0,0);m.add(V@Q.T+a_([0,1.74,.62]),N@Q.T,C,E,F,G,EM)
    for sx in(-.71,.71): tube(m,[(sx*.7,1.0,.6),(sx,1.52,.8),(sx,1.95,.42)],.02,WOOD,6)
    return m
def pack_marchers():
    for tier in('high','low'):
        kit.LOW=tier=='low';m=marchers();V,N,C,E,G,EM,F=m.cat();I=caster([(V,F),(a_([[-3,-.01,-3],[3,-.01,-3],[3,-.01,3],[-3,-.01,3]],float),a_([[0,2,1],[0,3,2]]))]);A=ao(I,V,N,24,.7)
        glow=sum(np.clip((d*N).sum(1),0,1)*w for d,w in((a_([0,.86,.5]),.85),(a_([-.7,.6,-.4]),.35)))   # their own lanterns, from above and behind
        Y.dump('march_'+tier,V,N,C,E,G,EM,F,A,[glow*(.35+.65*A),glow*0,glow*0,np.clip(N[:,1]*.5+.3,0,1)*A])

S,N,C,MOON=Y.WARM_S,Y.WARM_N[:1],Y.COLD_N,Y.MOON
PLACES={
 'permit_office':(permit_office,[S+[lamp((-1.0,1.95,-2.4),1.9,3.4),lamp((3.2,2.2,1.3),1.3,4.0)],N+[lamp((-.5,1.6,-8.2),1.9,5.0,.2),lamp((-5.0,1.95,-6.4),1.7,3.4),lamp((4.0,1.95,-6.4),1.7,3.4)],C,MOON]),
 'plate_row':(plate_row,[S+[lamp((-1.0,1.95,.3),1.8,3.6),lamp((-4.0,1.3,-1.3),1.0,3.2,.1)],N+[lamp((-3.75,1.9,-10.2),2.6,6.5,.35),lamp((-2.0,1.95,-5.7),1.7,3.4),lamp((5.0,2.0,-4.0),1.6,3.8,.2),lamp((.4,1.0,-11.6),2.2,7.0,.15,(.4,0,-7.0),50)],C,MOON]),
 'lantern_march':(lantern_march,[S+[lamp((5.0,2.0,1.1),1.8,4.4,.2),lamp((-6.5,2.4,3.4),1.4,4.5,.25)],N+[lamp((-.5,4.4,-9.8),2.0,8.0,.4),lamp((5.0,2.0,-5.9),1.8,4.2,.2),lamp((-5.0,2.0,-5.9),1.4,3.6,.2)],C,MOON]),
}
if __name__=='__main__':
    me=sys.argv[1];quick='quick' in sys.argv;Y.MAP=next(q for f in('missions','jam') for q in json.load(open(os.path.join(Y.ROOT,'data',f+'.json')))['missions'] if q['id']==me)['map']
    Y.DIR=f'/tmp/painted/{me}/';os.makedirs(Y.DIR,exist_ok=True);make,Y.GROUPS=PLACES[me]
    def built():
        kit.rng=np.random.default_rng(7);m=make();V=np.concatenate(m.v)
        for y in range(14):          # nothing at the height of a person on an open tile
            for x in range(14):
                if Y.MAP[y][x]!='.': continue
                p=W(x,y);k=(np.abs(V[:,0]-p[0])<.33)&(np.abs(V[:,2]-p[2])<.33)&(V[:,1]>.25)&(V[:,1]<2.4)
                assert not k.any(),('something stands on an open tile',me,x,y,V[k][:3])
        return m
    Y.yard=built;I=Y.build('high');Y.pictures(I);Y.build('low')
    if me=='lantern_march': pack_marchers()

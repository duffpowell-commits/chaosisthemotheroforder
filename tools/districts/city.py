# Port Varga from above, for the city map (Dec 22, 2026; from the Dec 21 mockup Duff picked the poster look on).
# One mesh per district (its landmark and the streets nearest it), one per district's flags, and the land.
#   python3 tools/districts/city.py /tmp/places
import sys,os,json;H_=os.path.dirname(os.path.abspath(__file__));sys.path.insert(0,H_)
from kit import *
D={d['id']:d for d in json.load(open(H_+'/../../data/city.json'))['districts']}
P={k:np.array([(d['pos'][0]-.5)*25,0,(d['pos'][1]-.5)*17]) for k,d in D.items()}
CR=hexc('c9b894');BR=hexc('9a6a50');SL=hexc('74808a');RF=hexc('6b4a3e');DK=hexc('4a4d52');WD=hexc('8a6a4a');GR=hexc('6f7d58');RD=hexc('b3261c')
r=np.random.default_rng(12)
def shore(x,z): return z*0.0+ (x- (9.6+1.3*np.sin(z*.45)+.5*np.sin(z*1.3)))          # >0 = water (east)
def hill(x,z):
    h=0
    for k,a,s in(('chapel_hill',.75,2.4),('broadcast_hill',1.15,2.6),('brightwater',.45,3.2)): h=h+a*np.exp(-((x-P[k][0])**2+(z-P[k][2])**2)/s**2)
    return h
def H(x,z): return hill(x,z)
def win(m,x,y,z,w,h,d,n,lit,sides=(0,1)):
    # rows of small lit windows on the +z and +x faces
    for sd in sides:
        L=w if sd==0 else d;c=max(1,int(L/.16));f=max(1,int((h-.12)/.17))
        for i in range(c):
            for j in range(f):
                if r.random()>lit: continue
                yy=y+.12+j*.17;t=-L/2+(i+.5)*L/c
                p=(x+t,yy,z+d/2+.004) if sd==0 else (x+w/2+.004,yy,z+t);s=(.075,.09,.012) if sd==0 else (.012,.09,.075);box(m,s,p,hexc('ffbf6e'),ch=.002,step=1,g=0,em=.8)
def house(m,x,z,w,d,h,c,rf,rot=0,lit=.3):
    y=H(x,z);box(m,(w,h+.3,d),(x,y+h/2-.15,z),c,R(0,rot,0),ch=.015,step=.3,g=0)
    if rf is not None:
        for sg in(-1,1): box(m,(w*1.08,.035,d*.62),np.array([x,y+h+.075,z])+R(0,rot,0)@np.array([0,0,sg*d*.25]),rf,R(0,rot,0)@R(sg*33,0,0),ch=.01,step=.4,g=0)
        box(m,(w*.96,.14,d*.5),(x,y+h+.03,z),c,R(0,rot,0),ch=.01,step=.4,g=0)
        if r.random()<.5: box(m,(.06,.22,.06),(x+w*.25,y+h+.2,z),BR*.8,ch=.01,g=0)
    else: box(m,(w*1.04,.05,d*1.04),(x,y+h+.02,z),c*.7,R(0,rot,0),ch=.01,step=.4,g=0)
    if rot==0: win(m,x,y,z,w,h,d,1,lit)
def tree(m,x,z,s=.2):
    y=H(x,z);tube(m,[(x,y,z),(x,y+s,z)],.02,WD*.7,5,g=0);lathe(m,[(0,0),(s*.55,s*.25),(s*.6,s*.7),(s*.35,s*1.15),(0,s*1.35)],(x,y+s*.6,z),GR*r.uniform(.75,1.1),8,g=0)
def flag(m,x,y,z,h,c=RD):
    tube(m,[(x,y,z),(x,y+h,z)],.018,DK,5,g=0);a=8;xs=np.linspace(0,.55,a);V=[];
    for t in(0,.3):
        for q in xs: V.append([x+q,y+h-.02-t,z+.05*np.sin(q*11)*q*2])
    F=[]; 
    for i in range(a-1): F+=[[i,i+1,a+i+1],[i,a+i+1,a+i]]
    m.add(V,np.tile([0,.2,1.],(2*a,1)),c,0,F,0)
def lm(k,free):
    m=M();x,_,z=P[k];lit={'free':.8,'open':.38,'shut':.14}[free];b=lambda s,p,c,**q: box(m,s,(x+p[0],H(x,z)+p[1],z+p[2]),c,ch=q.pop('ch',.02),step=.35,g=0,**q)
    if k=='rail_yards':
        for i in range(3): 
            for s in(-.09,.09): b((3.8,.03,.03),(0,.02,.5+i*.36+s),DK*1.4)
        cs=[hexc(c) for c in('8a4630','3f6f70','b08a3e','5a6470')]
        for i in range(8): b((.52,.24,.24),(-1.5+ (i%4)*.62,.13+.25*(i//4)*(1 if i%3 else 0),1.75+.05*(i%2)),cs[i%4])
        for cx in(-.9,.9):
            for sx in(-.3,.3): b((.07,1.5,.07),(cx+sx,.75,-.35),RD*.9); b((.07,1.5,.07),(cx+sx,.75,.15),RD*.9)
            b((.75,.1,.62),(cx,1.5,-.1),RD*.9);b((.09,.1,2.2),(cx,1.62,.35),RD*.9);tube(m,[(x+cx,1.6,z+1.1),(x+cx,.75,z+1.1)],.012,DK,4,g=0)
        for i in range(4): house(m,x-1.7+i*.95,z-1.2,.78,.5,.62,BR,RF,lit=lit)
    elif k=='saltmarket':
        for i in range(4): 
            for sg in(-1,1): b((.62,.04,1.05),(-.95+i*.64+sg*.0,.78+.0*i,sg*.42),SL*1.1,rot=R(sg*20,0,0))
        b((2.6,.55,1.7),(0,.28,0),CR*.9);win(m,x,0,z,2.6,.55,1.7,1,lit)
        for i in range(11): c=[RD,CR,hexc('c08a3a'),hexc('3f6f70')][i%4];q=(-1.6+(i%6)*.62,.2,1.3+.42*(i//6));b((.4,.16,.26),q,WD);b((.46,.03,.34),(q[0],.36,q[2]),c,rot=R(14,0,0))
    elif k=='lantern_row':
        b((1.5,.75,.9),(0,.37,-.2),CR);win(m,x,H(x,z-.2),z-.2,1.5,.75,.9,1,lit);lathe(m,[(.42,0),(.42,.18),(.36,.36),(.2,.52),(.05,.6),(.05,.78),(0,.8)],(x,H(x,z)+.76,z-.2),hexc('5f8a80'),14,g=0)
        for i in range(5): b((.07,.6,.07),(-.5+i*.25,.32,.32),CR*1.1)
        b((1.25,.1,.2),(0,.67,.32),CR*1.05)
        for i in range(7): house(m,x-1.55+i*.52,z+1.1+.04*(i%2),.44,.5,r.uniform(.5,.95),[BR,CR,hexc('7a86a0'),hexc('a8784a')][i%4],RF,lit=lit)
    elif k=='harbor_gate':
        b((1.7,.5,.8),(-.4,.25,0),CR*1.02);win(m,x-.4,0,z,1.7,.5,.8,1,lit);b((.35,1.15,.35),(-1.0,.57,-.3),CR);b((.42,.12,.42),(-1.0,1.2,-.3),hexc('5f8a80'));
        for i in range(3): b((2.6,.07,.3),(1.8,.02,-1.1+i*1.0),WD*.9)
        for (bx,bz,L) in((2.5,-.55,1.5),(2.2,.5,1.0)):
            b((L,.2,.36),(bx,.02,bz),hexc('d8d4c8'),ch=.06);b((L*.6,.16,.26),(bx,.2,bz),CR*1.1);b((.13,.24,.13),(bx-.1,.38,bz),RD)
        for i in range(3): house(m,x-1.6+i*.6,z+1.05,.5,.5,.5,SL,RF,lit=lit)
    elif k=='foundry_flats':
        for i in range(3): b((1.0,.55,.85),(-1.2+i*1.15,.27,0),BR*.9);win(m,x-1.2+i*1.15,0,z,1.0,.55,.85,1,lit); lathe(m,[(.15,0),(.11,1.3),(.13,1.35),(.13,1.42),(.09,1.42)],(x-1.45+i*1.15,.5,z-.2),BR*.75,10,g=0); [b((.3,.05,.88),(-1.52+i*1.15+q*.3,.62,0),SL,rot=R(0,0,28)) for q in range(3)]
    elif k=='chapel_hill':
        b((.62,.7,1.25),(-.5,.35,0),CR*1.05);b((.46,.46,1.24),(-.5,.7,0),CR*.8,rot=R(0,0,45));b((.5,.5,1.2),(-.5,.7,0),RF,rot=R(0,0,45));b((.36,1.35,.36),(-.5,.67,.72),CR*1.05);lathe(m,[(.27,0),(.02,1.0),(0,1.0)],(x-.5,H(x,z)+1.35,z+.72),DK,8,g=0)
        b((1.25,.85,.6),(.75,.42,-.2),hexc('d8d6cc'));win(m,x+.75,H(x,z),z-.2,1.25,.85,.6,1,lit);b((.3,.08,.02),(.75,.7,.115),RD);b((.08,.3,.02),(.75,.7,.115),RD)
    elif k=='brightwater':
        for i in range(6): 
            a=i*1.05;house(m,x+1.25*np.cos(a),z+1.0*np.sin(a),.62,.45,.34,hexc('d9d2c0'),hexc('5b6b62'),lit=lit)
        for i in range(26): tree(m,x+r.uniform(-1.9,1.9),z+r.uniform(-1.6,1.6),r.uniform(.14,.24))
        for i in range(20): a=i/20*2*np.pi;b((.36,.14,.05),(2.1*np.cos(a),.07,1.8*np.sin(a)),CR*.8,rot=R(0,90-np.degrees(a),0))
    elif k=='exchange':
        b((1.5,.7,.9),(0,.35,.5),CR*1.1);[b((.08,.6,.08),(-.62+i*.25,.36,1.02),CR*1.2) for i in range(6)];b((1.55,.1,.25),(0,.7,1.0),CR*1.1);[b((.8,.05,.28),(sg*.37,.86,1.0),CR*1.05,rot=R(0,0,-sg*18)) for sg in(-1,1)]
        for (dx,h) in((-1.1,1.7),(-.35,2.3),(.45,1.95),(1.15,1.5)): b((.55,h,.55),(dx,h/2,-.55),hexc('7f93a6'));win(m,x+dx,0,z-.55,.55,h,.55,1,lit*1.6)
    elif k=='northgate':
        b((1.9,1.0,.8),(0,.5,-.3),SL*.8);win(m,x,0,z-.3,1.9,1.0,.8,1,lit);b((.5,1.55,.5),(-.95,.77,-.3),SL*.7);[b((.32,.16,.17),(-.8+.42*(i%5),.09,.5+.34*(i//5)),hexc('34445c')) for i in range(10)]
    elif k=='broadcast_hill':
        for a in range(4): tube(m,[(x+.38*np.cos(a*1.57+.78),H(x,z),z+.38*np.sin(a*1.57+.78)),(x+.1*np.cos(a*1.57+.78),H(x,z)+2.2,z+.1*np.sin(a*1.57+.78)),(x,H(x,z)+3.3,z)],[.045,.03,.018],RD*.85,5,g=0)
        for i in range(6): s=.36-.045*i;b((s*1.5,.03,s*1.5),(0,.35+i*.36,0),RD*.85)
        lathe(m,[(0,0),(.3,.03),(.33,.16),(.2,.24),(0,.24)],(x,H(x,z)+2.2,z),hexc('d8d4c8'),14,g=0);b((.07,.07,.07),(0,3.35,0),hexc('ff4030'),em=1.)
        b((1.3,.5,.7),(1.25,.25,.5),CR*.9);win(m,x+1.25,H(x,z),z+.5,1.3,.5,.7,1,lit)
        for i in range(5): house(m,x-1.5+.1*i,z-.9+i*.55,.45,.4,.34,BR*.9,RF,lit=lit)
    elif k=='kell':
        for (px,pz,w,d) in((0,-1.0,2.4,.12),(0,1.0,2.4,.12),(-1.2,0,.12,2.0),(1.2,0,.12,2.0)): b((w,.62,d),(px,.31,pz),CR*.7)
        for sx in(-1.2,1.2):
            for sz in(-1,1): b((.24,1.0,.24),(sx,.5,sz),CR*.75);b((.36,.1,.36),(sx,1.03,sz),DK)
        for i in range(3): b((.34,.72,1.4),(-.65+i*.62,.36,0),CR*.62);win(m,x-.65+i*.62,0,z,.34,.72,1.4,1,.25)
    elif k=='continuity_square':
        b((2.0,1.05,.7),(0,.52,-.75),CR*1.15);win(m,x,0,z-.75,2.0,1.05,.7,1,lit*2);b((.7,1.5,.75),(0,.75,-.75),CR*1.15);lathe(m,[(.34,0),(.34,.1),(.28,.3),(.12,.45),(.03,.5),(.03,.75),(0,.75)],(x,1.5,z-.75),hexc('5f8a80'),14,g=0);b((2.4,.03,1.3),(0,.02,.45),hexc('b7ad98'))
        [b((.07,.7,.07),(-1.05+i*.42,.35,1.05),DK) for i in range(6)];b((.2,.3,.2),(0,.15,.45),CR);b((.1,.4,.1),(0,.5,.45),hexc('4f6f66'))
    return m
def flags(k):
    m=M();x,_,z=P[k]
    for q in((-1.5,-.5),(1.7,-.7),(.1,1.35)): flag(m,x+q[0],H(x+q[0],z+q[1]),z+q[1],1.5 if q[1]<0 else 1.0)
    return m
def filler():
    out={k:M() for k in D};xs=np.arange(-14.5,10.4,.72);zs=np.arange(-10.2,10.0,.72)
    for x in xs:
        for z in zs:
            x1=x+r.uniform(-.1,.1);z1=z+r.uniform(-.1,.1)
            if shore(x1,z1)>-.55: continue
            ds={k:np.hypot((x1-p[0])/1.0,(z1-p[2])/.85) for k,p in P.items()};k=min(ds,key=ds.get)
            if ds[k]<2.15 or r.random()<.16: continue
            # canal
            if abs(z1-(-1.55+1.1*np.sin(x1*.35)))<.5: continue
            if abs((x1*1.0+7.5)%5.2-2.6)<.28 or abs((z1+10)%4.4-2.2)<.22: continue
            st=k;c=[BR,CR*.85,SL,hexc('a07a56'),hexc('8c8578')][r.integers(5)]*r.uniform(.8,1.05)
            if r.random()<.1: tree(out[st],x1,z1,.22);continue
            house(out[st],x1,z1,r.uniform(.4,.66),r.uniform(.38,.6),r.uniform(.24,.62)*(1.9 if r.random()<.09 else 1),c,RF*r.uniform(.8,1.2) if r.random()<.7 else None,lit=.22)
    return out
def land():
    m=M();xs=np.arange(-18,18.01,.16);zs=np.arange(-13,13.01,.16);X,Z=np.meshgrid(xs,zs,indexing='ij');s=shore(X,Z);Y=hill(X,Z)
    can=np.exp(-((Z-(-1.55+1.1*np.sin(X*.35)))/.3)**4)*(s<0);Y=np.where(s>0,np.clip(-.45*np.clip(s*2.5,0,1),-.45,0),Y)-can*.3
    PP=np.stack([X,Y,Z],-1);du=np.gradient(PP,axis=0);dv=np.gradient(PP,axis=1);N=np.cross(dv,du);N/=np.linalg.norm(N,axis=-1)[...,None]
    a,b=X.shape;i=np.arange(a*b).reshape(a,b);q=np.stack([i[:-1,:-1],i[:-1,1:],i[1:,1:],i[1:,:-1]],-1).reshape(-1,4)
    C=np.tile(hexc('8d8471'),(a*b,1)).reshape(a,b,3);road=(np.abs((X+7.5)%5.2-2.6)<.2)|(np.abs((Z+10)%4.4-2.2)<.15);C[road]=hexc('6a6660');C[(Y<-.08)]=hexc('2f5560');C[Y>.35]=hexc('7e8160')
    m.add(PP.reshape(-1,3),N.reshape(-1,3),C.reshape(-1,3),0,np.concatenate([q[:,[0,1,2]],q[:,[0,2,3]]]),0);return m
if __name__=='__main__':
    ms={'d_'+k:lm(k,'open') for k in D};f=filler();ms.update({'f_'+k:v for k,v in f.items() if v.v});ms.update({'flag_'+k:flags(k) for k in D});ms['land']=land()
    cats={k:v.cat() for k,v in ms.items()};off=0;VV=[];FF=[];NN=[]
    for k,c in cats.items(): VV.append(c[0]);NN.append(c[1]);FF.append(c[6]+off);off+=len(c[0])
    A=ao(np.concatenate(VV),np.concatenate(NN),np.concatenate(FF),20,.9);o=0;parts={}
    for k,c in cats.items(): parts[k]=(*c,A[o:o+len(c[0])]);o+=len(c[0])
    os.makedirs(sys.argv[1],exist_ok=True);save(sys.argv[1]+'/city.glb',parts);print('city',sum(len(f) for f in FF))

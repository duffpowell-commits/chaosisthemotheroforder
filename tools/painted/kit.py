"""Mesh kit for the painted yards: chamfered boxes, tubes, corrugated sheets, each vertex carrying its paint
(colour, worn edge, grime, glow), and the bakes (ambient shade and lamp light) done with rays.c.
Used by yard.py and places.py. pip: numpy pillow. Needs gcc."""
import ctypes,os,subprocess,tempfile
import numpy as np
rng=np.random.default_rng(7)
COARSE=False  # busy LOW yards: coarser planar lighting grids and square edges at the same extents
LOW=False   # set by yard.py: the light build for old phones
def hexc(h): h=h.lstrip('#'); return np.array([int(h[i:i+2],16)/255 for i in (0,2,4)])
def lin(c): c=np.asarray(c,float); return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
class M:
    """verts, normals, base colour (srgb), edge wear, grime scale, emission"""
    def __init__(s): s.v=[];s.n=[];s.c=[];s.e=[];s.g=[];s.em=[];s.f=[];s.k=0
    def add(s,v,n,c,e,f,g=1.0,em=0.0):
        v=np.asarray(v,float);m=len(v);c=np.asarray(c,float)
        if c.ndim==1:c=np.tile(c,(m,1))
        s.v.append(v);s.n.append(np.asarray(n,float));s.c.append(c);s.e.append(np.broadcast_to(e,(m,)).astype(float));s.g.append(np.full(m,g));s.em.append(np.full(m,em));s.f.append(np.asarray(f)+s.k);s.k+=m
    def cat(s):
        V,N,C,E,G,EM,F=[np.concatenate(x) for x in (s.v,s.n,s.c,s.e,s.g,s.em,s.f)]
        fn=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]);bad=(fn*N[F].sum(1)).sum(1)<0;F=F.copy();F[bad]=F[bad][:,::-1];return [V,N,C,E,G,EM,F]
def R(ax=0,ay=0,az=0):
    ax,ay,az=np.radians([ax,ay,az]);cx,sx,cy,sy,cz,sz=np.cos(ax),np.sin(ax),np.cos(ay),np.sin(ay),np.cos(az),np.sin(az)
    return np.array([[cy,0,sy],[0,1,0],[-sy,0,cy]])@np.array([[1,0,0],[0,cx,-sx],[0,sx,cx]])@np.array([[cz,-sz,0],[sz,cz,0],[0,0,1]])
def grid(m,o,u,v,n,c,step,edge=0,g=1,em=0,jit=0):
    lu,lv=np.linalg.norm(u),np.linalg.norm(v);a=max(1,int(np.ceil(lu/step)));b=max(1,int(np.ceil(lv/step)))
    s,t=np.meshgrid(np.linspace(0,1,a+1),np.linspace(0,1,b+1),indexing='ij');s=s.ravel();t=t.ravel()
    P=o+s[:,None]*u+t[:,None]*v
    i=np.arange((a+1)*(b+1)).reshape(a+1,b+1);q=np.stack([i[:-1,:-1],i[1:,:-1],i[1:,1:],i[:-1,1:]],-1).reshape(-1,4)
    F=np.concatenate([q[:,[0,1,2]],q[:,[0,2,3]]])
    if np.dot(np.cross(u,v),n)<0:F=F[:,::-1]
    m.add(P,np.tile(n/np.linalg.norm(n),(len(P),1)),c,edge,F,g,em)
def box(m,size,pos,c,rot=None,ch=.02,step=.25,g=1,em=0,wob=0,skip=()):
    """chamfered box centred at pos"""
    step*=(6.0 if COARSE else 3.2) if LOW else 1.9
    small=(LOW and COARSE) or max(size)<(.8 if LOW else .32) or min(size)<(.09 if LOW else .04)
    s=np.array(size,float)/2;ch=0.0 if small else min(ch,s.min()*.45);Rm=np.eye(3) if rot is None else rot;pos=np.array(pos,float)
    t=M();i=s-ch
    for ax in range(3):
        a,b=[(1,2),(2,0),(0,1)][ax]
        for sg in (-1,1):
            n=np.zeros(3);n[ax]=sg
            if (ax,sg) in skip: continue
            o=np.zeros(3);o[ax]=sg*s[ax];o[a]=-i[a];o[b]=-i[b];u=np.zeros(3);u[a]=2*i[a];v=np.zeros(3);v[b]=2*i[b]
            # Keep cover tops sampled within each tile for lighting and the map check.
            top=LOW and COARSE and ax==1 and sg==1 and abs(pos[0])<7 and -9.5<pos[2]<4
            grid(t,o,u,v,n,c,min(step,.76) if top else step,0,g,em)
    if small:   # too small to show a worn edge: a plain box, tinted as if half worn
        V,N,C,E,G,EM,F=t.cat();m.add(V@Rm.T+pos,N@Rm.T,C,.25,F,g,em);return
    for ax in range(3):   # edges along ax
        a,b=[(1,2),(2,0),(0,1)][ax]
        for sa in (-1,1):
            for sb in (-1,1):
                n=np.zeros(3);n[a]=sa;n[b]=sb;o=np.zeros(3);o[ax]=-i[ax];o[a]=sa*s[a];o[b]=sb*i[b];u=np.zeros(3);u[ax]=2*i[ax];v=np.zeros(3);v[a]=-sa*ch;v[b]=sb*ch
                grid(t,o,u,v,n,c,step,1.0,g,em)
    for sx in (-1,1) if not LOW else ():
        for sy in (-1,1):
            for sz in (-1,1):
                S=np.array([sx,sy,sz]);P=np.array([[s[0],i[1],i[2]],[i[0],s[1],i[2]],[i[0],i[1],s[2]]])*S;F=[[0,1,2]] if sx*sy*sz>0 else [[0,2,1]]
                t.add(P,np.tile(S/3**.5,(3,1)),c,1.0,F,g,em)
    V,N,C,E,G,EM,F=t.cat()
    m.add(V@Rm.T+pos,N@Rm.T,C,E,F,g,em)
def tube(m,pts,r,c,seg=10,g=1,cap=True,em=0,edge=0,sub=.4):
    seg=max(4,int(seg*(.5 if LOW else .8)));sub*=(6 if COARSE else 3) if LOW else 1.8
    pts=np.array(pts,float);r=np.broadcast_to(r,(len(pts),)).astype(float)
    P=[pts[0]];rr=[r[0]]
    for k in range(len(pts)-1):
        n=max(1,int(np.linalg.norm(pts[k+1]-pts[k])/sub))
        for j in range(1,n+1): P.append(pts[k]+(pts[k+1]-pts[k])*j/n); rr.append(r[k]+(r[k+1]-r[k])*j/n)
    P=np.array(P);rr=np.array(rr);T=np.gradient(P,axis=0);T/=np.linalg.norm(T,axis=1)[:,None]+1e-9
    ref=np.array([0,0,1.]) if abs(T[0][2])<.9 else np.array([1.,0,0]);a=np.cross(T[0],ref);a/=np.linalg.norm(a);V=[];N=[]
    for k in range(len(P)):
        a=a-T[k]*np.dot(a,T[k]);a/=np.linalg.norm(a);b=np.cross(T[k],a);th=np.linspace(0,2*np.pi,seg,endpoint=False);d=np.cos(th)[:,None]*a+np.sin(th)[:,None]*b;V.append(P[k]+d*rr[k]);N.append(d)
    n=len(P);i=np.arange(n*seg).reshape(n,seg);j=np.roll(i,-1,1);q=np.stack([i[:-1],i[1:],j[1:],j[:-1]],-1).reshape(-1,4)
    F=np.concatenate([q[:,[0,2,1]],q[:,[0,3,2]]]);m.add(np.concatenate(V),np.concatenate(N),c,edge,F,g,em)
    if cap:
        for k,sg in ((0,-1),(n-1,1)):
            W=np.vstack([P[k],V[k]]);f=[[0,1+(x+1)%seg,1+x] if sg<0 else [0,1+x,1+(x+1)%seg] for x in range(seg)]
            m.add(W,np.tile(T[k]*sg,(seg+1,1)),c,np.r_[0,np.ones(seg)*.7],f,g,em)
def lathe(m,prof,pos,c,seg=20,g=1,rot=None,edge=None):
    seg=10 if LOW else 16
    prof=np.array(prof,float);n=len(prof);th=np.linspace(0,2*np.pi,seg+1);d=np.gradient(prof,axis=0);nr=np.stack([d[:,1],-d[:,0]],1);nr/=np.linalg.norm(nr,axis=1)[:,None]+1e-9
    V=np.stack([prof[:,0][:,None]*np.cos(th),np.repeat(prof[:,1][:,None],seg+1,1),prof[:,0][:,None]*np.sin(th)],-1).reshape(-1,3)
    N=np.stack([nr[:,0][:,None]*np.cos(th),np.repeat(nr[:,1][:,None],seg+1,1),nr[:,0][:,None]*np.sin(th)],-1).reshape(-1,3)
    i=np.arange(n*(seg+1)).reshape(n,seg+1);q=np.stack([i[:-1,:-1],i[1:,:-1],i[1:,1:],i[:-1,1:]],-1).reshape(-1,4);F=np.concatenate([q[:,[0,1,2]],q[:,[0,2,3]]])
    Rm=np.eye(3) if rot is None else rot;e=np.zeros(n) if edge is None else np.array(edge,float)
    cc=np.asarray(c,float);cc=np.repeat(cc,seg+1,0) if cc.ndim==2 else cc
    m.add(V@Rm.T+np.array(pos),N@Rm.T,cc,np.repeat(e,seg+1),F,g)
def corr(m,o,u,up,n,c,pitch=.2,depth=.035,g=1,sv=.3):
    """corrugated sheet: trapezoid ribs along up"""
    pitch*=1.9 if LOW else 1.35;depth*=1.25;sv=1.2 if LOW else .6
    L=np.linalg.norm(u);k=max(2,int(round(L/pitch)));ud=u/L;w=L/k;xs=[];ds=[]
    for a in range(k): xs+=[a*w,a*w+w*.35,a*w+w*.5,a*w+w*.85]; ds+=[0,0,-depth,-depth]
    xs.append(L);ds.append(0);n=n/np.linalg.norm(n);H=np.linalg.norm(up);nv=max(1,int(np.ceil(H/sv)))
    for a in range(len(xs)-1):
        p0=o+ud*xs[a]+n*ds[a];p1=o+ud*xs[a+1]+n*ds[a+1];uu=p1-p0;nn=np.cross(up,uu);nn*=np.sign(np.dot(nn,n)) or 1
        t=np.linspace(0,1,nv+1);V=np.concatenate([p0+t[:,None]*up,p1+t[:,None]*up]);i=np.arange(nv);F=np.concatenate([np.stack([i,i+nv+1,i+nv+2],1),np.stack([i,i+nv+2,i+1],1)])
        if np.dot(np.cross(V[F[0,1]]-V[F[0,0]],V[F[0,2]]-V[F[0,0]]),nn)<0:F=F[:,::-1]
        e=.55 if ds[a]!=ds[a+1] else 0
        m.add(V,np.tile(nn/np.linalg.norm(nn),(len(V),1)),c,e,F,g)
class Rays:
    """nearest hit of a ray against everything in the yard"""
    lib=None
    def __init__(s,T):
        if Rays.lib is None:
            so=os.path.join(tempfile.mkdtemp(),'rays.so');subprocess.check_call(['gcc','-O3','-march=native','-fopenmp','-shared','-fPIC',os.path.join(os.path.dirname(os.path.abspath(__file__)),'rays.c'),'-o',so,'-lm'])
            L=ctypes.CDLL(so);f=np.ctypeslib.ndpointer(np.float32,flags='C');L.rays_build.restype=ctypes.c_void_p;L.rays_build.argtypes=[f,ctypes.c_int];L.rays_free.argtypes=[ctypes.c_void_p];L.rays_near.argtypes=[ctypes.c_void_p,f,f,ctypes.c_int,f];Rays.lib=L
        T=np.ascontiguousarray(T,np.float32);s.t=Rays.lib.rays_build(T,len(T))
    def near(s,o,d):
        o=np.ascontiguousarray(o,np.float32);d=np.ascontiguousarray(d,np.float32);out=np.empty(len(o),np.float32);Rays.lib.rays_near(s.t,o,d,len(o),out);return out.astype(float)
    def __del__(s):
        if getattr(s,'t',None): Rays.lib.rays_free(s.t);s.t=None
def caster(meshes): return Rays(np.concatenate([np.asarray(V)[np.asarray(F)].reshape(-1,9) for V,F in meshes]))
def ao(I,V,N,rays=32,dist=1.6):
    """how open each point is to the sky, 0..1"""
    r=np.random.default_rng(3);acc=np.zeros(len(V))
    for k in range(rays):
        d=r.normal(size=(len(V),3));d/=np.linalg.norm(d,axis=1)[:,None];d=d+N*1.001;d/=np.linalg.norm(d,axis=1)[:,None];o=V+N*.012
        h=np.minimum(I.near(o,d),dist*2);acc+=np.clip(h/dist,0,1)
    return acc/rays
def lit(I,V,N,light,rays=10):
    """light = dict(pos, to, cone (half angle, None = every way), reach, power, size) or dict(dir, power, size). Shadows are soft
    by `size`. Returns 0..1+ per point, facing included."""
    r=np.random.default_rng(5);acc=np.zeros(len(V));o=V+N*.015
    for k in range(rays):
        j=r.normal(size=3)*light['size']
        if 'dir' in light:
            d=np.tile(-np.array(light['dir'],float)+j,(len(V),1));L=np.full(len(V),60.);att=1.0
        else:
            d=np.array(light['pos'],float)+j-V;L=np.linalg.norm(d,axis=1);att=np.clip(1-(L/light['reach'])**2,0,1)**1.5
            if light.get('cone'):
                ax=np.array(light['to'],float)-np.array(light['pos'],float);ax/=np.linalg.norm(ax);c=-(d/L[:,None])@ax*-1;c=(-d/L[:,None])@ax;ca=np.cos(np.radians(light['cone']));att=att*np.clip((c-ca)/(1-ca)/.35,0,1)
        d=d/np.linalg.norm(d,axis=1)[:,None];nl=np.clip((d*N).sum(1),0,1);on=(nl*att)>1e-3;vis=np.zeros(len(V))
        if on.any():
            h=I.near(o[on],d[on]);vis[on]=h>L[on]-.35
        acc+=vis*nl*att
    return acc/rays*light['power']

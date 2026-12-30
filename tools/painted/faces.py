# faces.py REPO: the thirteen approved portraits -> the fight bar's small faces (192 px, night behind them, warm light, cold shadow)
import cv2,numpy as np,sys
R=sys.argv[1]
# head box in the 625 px portrait: x, y, size
BOX={'ilse':(150,0,330),'dov':(130,0,350),'renata':(140,0,350),'sami':(125,0,340),'oren':(130,0,340),'lida':(130,0,340),'pell':(140,0,340),'yusra':(135,0,340),
     'brisa':(135,0,350),'reyk':(135,15,330),'pryce_hall':(125,20,350),'juno':(120,0,360),'corvina':(150,0,350)}
# what the cut-out can't see for itself (a headwrap, a shawl, dark curls): kept whole, in the 625 px portrait
WHOLE={'brisa':[(180,170),(192,60),(260,12),(360,5),(450,50),(486,130),(470,210),(420,215),(420,330),(300,330),(230,240)],
       'corvina':[(155,240),(170,90),(235,5),(360,0),(420,60),(425,130),(420,260),(380,310),(380,420),(120,420),(120,330)],
       'juno':[(150,120),(205,20),(290,0),(400,20),(480,90),(490,200),(465,300),(430,340),(200,330),(140,270)]}
def smooth(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
for k,(x,y,s) in BOX.items():
    im=cv2.imread(f'{R}/assets/portraits/{k}_cold.png')[:,:,:3]
    H,W=im.shape[:2]
    m=np.full((H,W),cv2.GC_PR_BGD,np.uint8)
    m[:, :60]=cv2.GC_BGD; m[:220,-70:]=cv2.GC_BGD; m[:250,:120]=cv2.GC_BGD
    cx=x+s//2
    cv2.ellipse(m,(cx,190),(100,165),0,0,360,cv2.GC_PR_FGD,-1)
    m[330:,130:540]=cv2.GC_PR_FGD
    if k in WHOLE:
        w=np.zeros((H,W),np.uint8); cv2.fillPoly(w,[np.array(WHOLE[k],np.int32)],1); q=cv2.GaussianBlur(im,(0,0),2).astype(np.float32)/255
        sky=(q[...,0]-q[...,2]>.035)&(q[...,1]<q[...,0]*.93)&(q@np.array([.11,.59,.30],np.float32)>.135); m[(w>0)&~sky]=cv2.GC_FGD; m[(w>0)&sky]=cv2.GC_BGD
    cv2.ellipse(m,(cx,190),(55,95),0,0,360,cv2.GC_FGD,-1); m[430:,210:450]=cv2.GC_FGD
    cv2.grabCut(im,m,None,np.zeros((1,65)),np.zeros((1,65)),8,cv2.GC_INIT_WITH_MASK)
    a=np.isin(m,(1,3)).astype(np.uint8)
    n,l,st,_=cv2.connectedComponentsWithStats(a); a=(l==1+np.argmax(st[1:,4])).astype(np.float32)
    a=cv2.erode(cv2.morphologyEx(a,cv2.MORPH_CLOSE,np.ones((5,5))),np.ones((3,3)),iterations=2); core=cv2.GaussianBlur(a,(0,0),5)[...,None]; a=cv2.GaussianBlur(a,(0,0),1.2)[...,None]
    f=im.astype(np.float32)/255
    f=cv2.bilateralFilter(f,7,0.08,5)
    L=f@np.array([.11,.59,.30],np.float32)
    # the approved picture's own light, pushed: lit side up and warm, the rest down and blue
    lit=smooth(.15,.40,cv2.GaussianBlur(L,(0,0),1.5))[...,None]
    warm=np.array([.80,.98,1.20],np.float32); cold=np.array([.74,.58,.50],np.float32)
    g=np.clip(f*1.75,0,1)**.86
    g=np.clip(g.mean(2,keepdims=True)+(g-g.mean(2,keepdims=True))*1.25,0,1)
    o=g*(cold*(1-lit)*1.05+warm*lit*1.12)
    bg=np.array([18,8,4],np.float32)/255
    o=o*(.35+.65*smooth(.45,.95,core))
    o=o*a+bg*(1-a)
    p=60; o=cv2.copyMakeBorder(o,p,0,p,p,cv2.BORDER_CONSTANT,value=[float(v) for v in bg]); g0=26; s2=s+2*g0; x2=x-g0+p; y2=p if k in ("sami","lida","pell","corvina","juno","brisa") else p-g0-8
    c=cv2.resize(np.clip(o,0,1)[y2:y2+s2,x2:x2+s2],(192,192),interpolation=cv2.INTER_AREA)
    c=np.clip(c+.55*(c-cv2.GaussianBlur(c,(0,0),1.1)),0,1)
    cv2.imwrite(f'{R}/assets/painted/faces/{k}.png',(c*255).astype(np.uint8))

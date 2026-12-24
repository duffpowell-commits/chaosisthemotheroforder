"""Paints assets/painted/brush.png: three layers of brush strokes (R broad, G fine, B washes). About a minute."""
import os
import numpy as np
from PIL import Image
S=1024;r=np.random.default_rng(5)
def strokes(n,Lr,Wr,ang,spread,base=.5):
    img=np.full((S,S),base,np.float32)
    for _ in range(n):
        L=r.uniform(*Lr);W=r.uniform(*Wr);a=ang+r.normal(0,spread);cx,cy=r.uniform(0,S,2);v=np.clip(r.normal(.5,.2),0,1);h=int(L*.6+W+3)
        yy,xx=np.mgrid[-h:h+1,-h:h+1];u=xx*np.cos(a)+yy*np.sin(a);w=-xx*np.sin(a)+yy*np.cos(a);w=w+6*np.sin(u/L*3+cx)
        br=.75+.25*np.sin(w*2.3/ (W/9)+cy)
        al=np.clip((L/2-np.abs(u))/(W*.7),0,1)*np.clip((W/2-np.abs(w))/3,0,1)*br*.7
        ix=(int(cx)+xx)%S;iy=(int(cy)+yy)%S;img[iy,ix]=img[iy,ix]*(1-al)+v*al
    return img
def n01(a): a=a-a.mean();return np.clip(.5+a/(a.std()*4),0,1)
R_=n01(strokes(2600,(90,260),(22,60),.35,.5));G=n01(strokes(5200,(50,130),(10,26),1.2,.8));Bb=n01(strokes(420,(260,520),(120,240),.2,1.2))
Image.fromarray((np.stack([R_,G,Bb],-1)*255).astype(np.uint8)).resize((512,512),Image.LANCZOS).save(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','assets','painted','brush.png'))

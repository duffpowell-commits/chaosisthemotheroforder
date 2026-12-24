/* A small ray tracer for the painted yards' baked light (kit.py builds and loads it): nearest hit against a pile of triangles,
   with a median-split tree. gcc -O3 -march=native -fopenmp -shared -fPIC rays.c -o rays.so -lm */
#include <stdlib.h>
#include <math.h>
#include <string.h>
typedef struct { float lo[3], hi[3]; int a, b; } Node;          /* leaf: a = first triangle, b = -count */
typedef struct { Node *n; float *t; int *id; int nn; } Tree;
static float *C_; static int ax_;
static int cmp(const void *p, const void *q) { float a = C_[*(int*)p*3+ax_], b = C_[*(int*)q*3+ax_]; return (a>b)-(a<b); }
static int grow(Tree *T, const float *tri, float *cen, int from, int n) {
    int me = T->nn++; Node nd; float cl[3], ch[3];
    for (int k=0;k<3;k++) { nd.lo[k]=cl[k]=1e30f; nd.hi[k]=ch[k]=-1e30f; }
    for (int i=from;i<from+n;i++) { int t=T->id[i]; for (int k=0;k<3;k++) {
        for (int v=0;v<3;v++) { float x=tri[t*9+v*3+k]; if (x<nd.lo[k]) nd.lo[k]=x; if (x>nd.hi[k]) nd.hi[k]=x; }
        float c=cen[t*3+k]; if (c<cl[k]) cl[k]=c; if (c>ch[k]) ch[k]=c; } }
    if (n<=4) { nd.a=from; nd.b=-n; T->n[me]=nd; return me; }
    int ax=0; for (int k=1;k<3;k++) if (ch[k]-cl[k]>ch[ax]-cl[ax]) ax=k;
    ax_=ax; C_=cen; qsort(T->id+from,n,sizeof(int),cmp);
    nd.a=grow(T,tri,cen,from,n/2); nd.b=grow(T,tri,cen,from+n/2,n-n/2); T->n[me]=nd; return me;
}
Tree *rays_build(const float *tri, int n) {
    Tree *T=malloc(sizeof(Tree)); T->n=malloc(sizeof(Node)*(2*n+2)); T->id=malloc(sizeof(int)*n); T->nn=0;
    float *cen=malloc(sizeof(float)*3*n);
    for (int i=0;i<n;i++) { T->id[i]=i; for (int k=0;k<3;k++) cen[i*3+k]=(tri[i*9+k]+tri[i*9+3+k]+tri[i*9+6+k])/3; }
    grow(T,tri,cen,0,n); free(cen);
    T->t=malloc(sizeof(float)*9*n); for (int i=0;i<n;i++) memcpy(T->t+i*9,tri+T->id[i]*9,sizeof(float)*9);
    return T;
}
void rays_free(Tree *T) { free(T->n); free(T->t); free(T->id); free(T); }
/* out[i] = distance along d (unit length) to the first hit, or 1e9 */
void rays_near(const Tree *T, const float *o, const float *d, int n, float *out) {
    #pragma omp parallel for schedule(dynamic,512)
    for (int r=0;r<n;r++) {
        const float *O=o+r*3,*D=d+r*3; float inv[3], best=1e9f; int st[64], sp=0; st[sp++]=0;
        for (int k=0;k<3;k++) inv[k]=1.0f/(fabsf(D[k])<1e-9f?(D[k]<0?-1e-9f:1e-9f):D[k]);
        while (sp) {
            const Node *N=T->n+st[--sp]; float a=0, b=best;
            for (int k=0;k<3;k++) { float x=(N->lo[k]-O[k])*inv[k], y=(N->hi[k]-O[k])*inv[k]; if (x>y) { float z=x;x=y;y=z; } if (x>a) a=x; if (y<b) b=y; }
            if (a>b) continue;
            if (N->b>=0) { st[sp++]=N->a; st[sp++]=N->b; continue; }
            for (int i=N->a;i<N->a-N->b;i++) {
                const float *t=T->t+i*9; float e1[3],e2[3],s[3],p[3],q[3];
                for (int k=0;k<3;k++) { e1[k]=t[3+k]-t[k]; e2[k]=t[6+k]-t[k]; s[k]=O[k]-t[k]; }
                p[0]=D[1]*e2[2]-D[2]*e2[1]; p[1]=D[2]*e2[0]-D[0]*e2[2]; p[2]=D[0]*e2[1]-D[1]*e2[0];
                float det=e1[0]*p[0]+e1[1]*p[1]+e1[2]*p[2]; if (fabsf(det)<1e-12f) continue; float id=1/det;
                float u=(s[0]*p[0]+s[1]*p[1]+s[2]*p[2])*id; if (u<0||u>1) continue;
                q[0]=s[1]*e1[2]-s[2]*e1[1]; q[1]=s[2]*e1[0]-s[0]*e1[2]; q[2]=s[0]*e1[1]-s[1]*e1[0];
                float v=(D[0]*q[0]+D[1]*q[1]+D[2]*q[2])*id; if (v<0||u+v>1) continue;
                float h=(e2[0]*q[0]+e2[1]*q[1]+e2[2]*q[2])*id; if (h>1e-5f&&h<best) best=h;
            }
        }
        out[r]=best;
    }
}

// Offline orthographic depth buffer. Attributes are interpolated in bind
// space so a painted taper stays on the same muscle through a roll.
#include <math.h>
#include <stdint.h>
__declspec(dllexport) void draw(float *buf, int w, int h, float *v,
                                int32_t *faces, int count, int id) {
    for (int i=0; i<count; ++i) {
        float *a=v+8*faces[i*3], *b=v+8*faces[i*3+1], *c=v+8*faces[i*3+2];
        float u=b[0]-a[0], q=b[1]-a[1], r=c[0]-a[0], s=c[1]-a[1];
        float det=u*s-r*q;
        if (fabsf(det)<1e-8f) continue;
        int l=fmaxf(0,floorf(fminf(a[0],fminf(b[0],c[0]))));
        int t=fmaxf(0,floorf(fminf(a[1],fminf(b[1],c[1]))));
        int end=fminf(w,ceilf(fmaxf(a[0],fmaxf(b[0],c[0]))));
        int bot=fminf(h,ceilf(fmaxf(a[1],fmaxf(b[1],c[1]))));
        for(int y=t;y<bot;y++) for(int x=l;x<end;x++){
            float dx=x+.5f-a[0], dy=y+.5f-a[1];
            float m=(dx*s-dy*r)/det,n=(dy*u-dx*q)/det,k=1-m-n;
            if(m<0 || n<0 || k<0) continue;
            float *p=buf+7*(y*w+x);
            float z=k*a[2]+m*b[2]+n*c[2];
            if(z<=p[0]) continue;
            p[0]=z;p[1]=id;
            for(int j=3;j<8;j++) p[j-1]=k*a[j]+m*b[j]+n*c[j];
        }
    }
}

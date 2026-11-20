import sys, math
from PIL import Image, ImageDraw, ImageFilter, ImageChops
S=2048
def hexc(h): h=h.lstrip('#'); return tuple(int(h[i:i+2],16) for i in (0,2,4))
def pt(cx,cy,r,deg): t=math.radians(deg); return (cx+r*math.cos(t), cy+r*math.sin(t))
def render(shift):   # shift in 1024-px units, positive = down
    cx=S/2; cy=S/2+shift*2; r=S*0.285; w=S*0.115; rc=w*0.12
    def shapes(d, cols):
        def dot(x,y,rad,c): d.ellipse([x-rad,y-rad,x+rad,y+rad],fill=c)
        def stroke(poly,c):
            d.polygon(poly,fill=c)
            for i in range(len(poly)):
                p,q=poly[i],poly[(i+1)%len(poly)]
                d.line([p,q],fill=c,width=int(2*rc)); dot(p[0],p[1],rc,c)
        def sector(a,b,c):
            ro=r+w/2-rc; ri=r-w/2+rc
            ao_a=a+math.degrees(math.asin(rc/ro)); ao_b=b-math.degrees(math.asin(rc/ro))
            ai_a=a+math.degrees(math.asin(rc/ri)); ai_b=b-math.degrees(math.asin(rc/ri))
            n=max(4,int((b-a)/0.5))
            outer=[pt(cx,cy,ro,ao_a+(ao_b-ao_a)*k/n) for k in range(n+1)]
            inner=[pt(cx,cy,ri,ai_b-(ai_b-ai_a)*k/n) for k in range(n+1)]
            stroke(outer+inner,c)
        # Green starts at 100.8 (not 100): the green-orange gap sits between the two biggest pieces and runs nearly
        # vertical, so it is made ~2-3 px wider than the others to LOOK equal (optical correction, 20 Nov 2026).
        sector(100.8,282,cols[0]); sector(-50,-20,cols[1]); sector(-14,22,cols[2]); sector(28,94,cols[3])
        th=math.radians(268); P=pt(cx,cy,r,268)
        n=(math.cos(th),math.sin(th)); t=(-math.sin(th),math.cos(th))
        wd=w*1.4; h=w*1.5
        A=(P[0]+n[0]*wd,P[1]+n[1]*wd); B=(P[0]-n[0]*wd,P[1]-n[1]*wd); T=(P[0]+t[0]*h,P[1]+t[1]*h)
        la=math.dist(B,T); lb=math.dist(A,T); lc=math.dist(A,B)
        I=((la*A[0]+lb*B[0]+lc*T[0])/(la+lb+lc),(la*A[1]+lb*B[1]+lc*T[1])/(la+lb+lc))
        s=(la+lb+lc)/2; inr=math.sqrt(s*(s-la)*(s-lb)*(s-lc))/s; k=(inr-rc)/inr
        V=[(I[0]+(p[0]-I[0])*k, I[1]+(p[1]-I[1])*k) for p in (A,B,T)]
        stroke(V,cols[0])
    img=Image.new("RGB",(S,S),hexc("#161816"))
    m=Image.new("L",(S,S),0); shapes(ImageDraw.Draw(m),[255]*4)
    sh=m.filter(ImageFilter.GaussianBlur(S*0.009))
    off=Image.new("L",(S,S),0); off.paste(sh,(0,int(S*0.010))); off=off.point(lambda v:int(v*0.55))
    img.paste(Image.new("RGB",(S,S),(0,0,0)),(0,0),off)
    shapes(ImageDraw.Draw(img),[hexc("#54A67B"),hexc("#C064A8"),hexc("#5298EB"),hexc("#ED8338")])
    # centre of mass of the shapes (1024 px)
    mm=m.resize((1024,1024)); px=mm.point(lambda v:255 if v>127 else 0)
    hist=px.getdata(); ys=[i//1024 for i,v in enumerate(hist) if v]; 
    return img.resize((1024,1024),Image.LANCZOS), sum(ys)/len(ys)
if __name__=="__main__":
    shifts=[float(x) for x in sys.argv[1:]]
    tiles=[]
    for s in shifts:
        ic,cy=render(s); ic.save(f"icon-shift{int(s)}.png"); print("shift",s,"centre of mass y =",round(cy,1),"(512 = middle)")
        p=ic.resize((300,300),Image.LANCZOS); mk=Image.new("L",(300,300),0); ImageDraw.Draw(mk).rounded_rectangle([0,0,299,299],radius=67,fill=255)
        t=Image.new("RGB",(320,320),(238,238,238)); t.paste(p,(10,10),mk); tiles.append(t)
    sheet=Image.new("RGB",(320*len(tiles),320),(238,238,238))
    for i,t in enumerate(tiles): sheet.paste(t,(320*i,0))
    sheet.save("compare-shift.png")

import math
from PIL import Image, ImageDraw, ImageFilter
S=64
BODY=(122,52,44,255);BODY_D=(78,32,34,255);BODY_L=(176,92,64,255)
WING=(70,104,96,255);WING_D=(40,66,66,255);WING_B=(150,170,150,255)
CLAW=(230,190,70,255);EYE=(140,255,120,255);HORN=(210,200,170,255);OUT=(14,8,16,255)
def rot(p,c,a):
    x,y=p[0]-c[0],p[1]-c[1];ca,sa=math.cos(a),math.sin(a)
    return (c[0]+x*ca-y*sa,c[1]+x*sa+y*ca)
def frame(wing=0.0,arm=0.0,bob=0,tail=0.0,lean=0.0,hurt=False,open_mouth=False):
    im=Image.new('RGBA',(S,S),(0,0,0,0));d=ImageDraw.Draw(im)
    cx,cy=30,34+bob
    # far wing (behind)
    def wing_poly(sx,sy,ang,col,colb,scale=1.0):
        sh=(sx,sy)
        pts=[(sx,sy),(sx-6*scale,sy-22*scale),(sx-16*scale,sy-30*scale),(sx-20*scale,sy-16*scale),(sx-15*scale,sy-8*scale),(sx-9*scale,sy-2*scale)]
        pts=[rot(p,sh,ang) for p in pts]
        d.polygon(pts,fill=col)
        # bones
        for tip in (pts[1],pts[2],pts[3]):
            d.line([sh,tip],fill=colb,width=1)
    wing_poly(cx-2,cy-9,wing*0.9-0.55,WING_D,WING_B,1.5)
    # tail
    tpts=[(cx-8,cy+8)]
    for i in range(1,8):
        t=i/7;tpts.append((cx-8-t*12,cy+8+t*10+math.sin(t*3+tail)*4))
    d.line(tpts,fill=BODY_D,width=3);d.polygon([(tpts[-1][0]-1,tpts[-1][1]-2),(tpts[-1][0]-5,tpts[-1][1]+3),(tpts[-1][0]+2,tpts[-1][1]+2)],fill=CLAW)
    # legs
    d.line([(cx-3,cy+10),(cx-5,cy+19)],fill=BODY_D,width=3);d.line([(cx+4,cy+10),(cx+6,cy+19)],fill=BODY,width=3)
    d.polygon([(cx-9,cy+19),(cx-3,cy+19),(cx-5,cy+22)],fill=CLAW);d.polygon([(cx+3,cy+19),(cx+9,cy+19),(cx+6,cy+22)],fill=CLAW)
    # torso
    d.ellipse([cx-9,cy-12,cx+11,cy+14],fill=BODY);d.ellipse([cx-9,cy-12,cx+4,cy+14],fill=BODY_D)
    d.ellipse([cx-2,cy-6,cx+9,cy+10],fill=BODY_L)
    for k in range(4):d.line([(cx-1,cy-3+k*4),(cx+8,cy-3+k*4)],fill=BODY,width=1)
    # head
    hx,hy=cx+7+lean,cy-17
    d.ellipse([hx-7,hy-6,hx+7,hy+6],fill=BODY)
    d.polygon([(hx+5,hy-1),(hx+12,hy+1),(hx+11,hy+5),(hx+4,hy+5)],fill=BODY_L)
    d.polygon([(hx-4,hy-5),(hx-8,hy-14),(hx-1,hy-6)],fill=HORN);d.polygon([(hx+2,hy-6),(hx+3,hy-15),(hx+6,hy-5)],fill=HORN)
    d.rectangle([hx+3,hy-2,hx+5,hy],fill=(255,80,80,255) if hurt else EYE)
    if open_mouth:d.polygon([(hx+4,hy+3),(hx+11,hy+3),(hx+8,hy+8)],fill=(40,0,10,255));d.line([(hx+5,hy+3),(hx+6,hy+5)],fill=(240,240,230,255))
    else:d.line([(hx+4,hy+4),(hx+10,hy+4)],fill=(40,0,10,255))
    # near arm with claws
    sh=(cx+6,cy-6);base=[(cx+6,cy-6),(cx+13,cy+2),(cx+19,cy+6)]
    pts=[rot(p,sh,arm) for p in base]
    d.line(pts,fill=BODY_L,width=3)
    ex,ey=pts[-1]
    for dx,dy in ((0,-3),(3,-1),(3,2)):d.polygon([(ex,ey),(ex+dx+5,ey+dy),(ex+dx+2,ey+dy+3)],fill=CLAW)
    # near wing (front)
    wing_poly(cx+2,cy-10,-wing*0.8+0.05,WING,WING_B,1.4)
    if hurt:
        px=im.load()
        for y in range(S):
            for x in range(S):
                r,g,b,a=px[x,y]
                if a:px[x,y]=(min(255,r+90),min(255,g+60),min(255,b+60),a)
    # outline
    a=im.split()[3];dil=a.filter(ImageFilter.MaxFilter(3))
    out=Image.new('RGBA',(S,S),(0,0,0,0));o=out.load();dp=dil.load();ap=a.load()
    for y in range(S):
        for x in range(S):
            if dp[x,y]>0 and ap[x,y]==0:o[x,y]=OUT
    out.alpha_composite(im)
    # snap alpha to hard edges
    p=out.load()
    for y in range(S):
        for x in range(S):
            r,g,b,aa=p[x,y]
            p[x,y]=(r,g,b,255 if aa>110 else 0)
    return out.resize((128,128),Image.NEAREST)
def sheet(frames,name):
    sh=Image.new('RGBA',(128*len(frames),128),(0,0,0,0))
    for i,f in enumerate(frames):sh.paste(f,(128*i,0))
    sh.save(name)
idle=[frame(wing=w,bob=b,tail=t) for w,b,t in ((0.0,0,0),(0.25,-1,1),(0.5,-2,2),(0.25,-1,3))]
fly=[frame(wing=w,bob=b,tail=t,lean=1) for w,b,t in ((0.5,-2,0),(0.1,0,1),(-0.35,2,2),(0.1,0,3))]
atk=[frame(wing=0.4,arm=-1.0,open_mouth=True,lean=-1),frame(wing=0.2,arm=-0.4,open_mouth=True,lean=1),frame(wing=0.0,arm=0.9,open_mouth=True,lean=3),frame(wing=0.2,arm=0.3,lean=1)]
hurt=[frame(wing=-0.2,hurt=True,lean=-2,bob=1),frame(wing=0.1,lean=-1)]
dead=[frame(wing=-0.4,hurt=True,bob=3),frame(wing=-0.6,bob=6,tail=2),frame(wing=-0.7,bob=10,tail=3)]
sheet(idle,'garg_idle.png');sheet(fly,'garg_fly.png');sheet(atk,'garg_atk.png');sheet(hurt,'garg_hurt.png');sheet(dead,'garg_dead.png')
# preview: all rows
rows=[idle,fly,atk,hurt,dead];W=128*4;pv=Image.new('RGBA',(W,128*5),(28,34,40,255))
for r,fs in enumerate(rows):
    for i,f in enumerate(fs):pv.alpha_composite(f,(128*i,128*r))
pv.save('preview.png');print('ok')

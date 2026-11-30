from PIL import Image
import math
src=Image.open('/tmp/dh_Idle.png').convert('RGBA')
base=src.crop((0,0,128,64))
N=8
out=Image.new('RGBA',(128*N,64),(0,0,0,0))
bx0,by0,bx1,by1=base.getbbox()
cx=(bx0+bx1)//2-1
px=base.load()
for f in range(N):
    p=2*math.pi*f/N
    fr=Image.new('RGBA',(128,64),(0,0,0,0));fp=fr.load()
    bob=-1 if (f%4 in (1,)) or False else 0
    bob=-round(abs(math.sin(p))*1.2)   # up at passing
    for y in range(by0,by1+1):
        t=(y-by0)/(by1-by0)          # 0 top .. 1 feet
        for x in range(bx0-6,bx1+7):
            c=px[x,y]
            if c[3]==0: continue
            ny=y+bob
            dx=0
            if t>0.52:
                leg=(t-0.52)/0.48      # 0 hip..1 feet
                side= -1 if x<cx else 1   # left half / right half
                sw=math.sin(p)*side*2.5*leg**1.2
                lift=max(0,math.cos(p)*side)*2.2*leg**2
                dx=round(sw); ny=y+bob-round(lift)
            # coat / cape sway
            sway=round(math.sin(p-0.9)*1.6*max(0,t-0.25))
            if x>cx+2: dx+=sway
            nx=x+dx
            if 0<=nx<128 and 0<=ny<64:
                fp[nx,ny]=c
    # fill 1px gaps in rows: simple pass copying neighbour if hole between two filled pixels
    for y in range(64):
        for x in range(1,127):
            if fp[x,y][3]==0 and fp[x-1,y][3]>0 and fp[x+1,y][3]>0:
                fp[x,y]=fp[x-1,y]
    out.paste(fr,(128*f,0))
out.save('/tmp/nero_walk.png')
bg=Image.new('RGBA',out.size,(70,70,90,255));bg.alpha_composite(out)
bg.crop((0,0,1024,64)).crop((0,0,1024,64)).resize((2048,128),Image.NEAREST).save('/tmp/walk_prev.png')

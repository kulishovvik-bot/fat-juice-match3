"""Generate transparent extruded gold title with inset faceted jewels."""
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from pathlib import Path
import math, random
assets=Path(__file__).resolve().parent/"assets"
W,H=1300,300
font_path="/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
font=ImageFont.truetype(font_path,136)
label="GOLDEN JUICE"
mask=Image.new("L",(W,H),0)
d=ImageDraw.Draw(mask)
box=d.textbbox((0,0),label,font=font,stroke_width=0)
x=(W-(box[2]-box[0]))//2-box[0]
y=40-box[1]
d.text((x,y),label,font=font,fill=255,stroke_width=0)
# Extrude actual silhouette through a series of offset mask slices.
out=Image.new("RGBA",(W,H),(0,0,0,0))
for depth in range(35,0,-1):
    layer=Image.new("RGBA",(W,H),(0,0,0,0))
    shade=(int(100+depth*2.0),int(41+depth*1.35),int(7+depth*.45),255)
    layer.paste(shade,(depth//3,depth),mask)
    out.alpha_composite(layer)
# Bright rounded beveled outer rim.
rim=mask.filter(ImageFilter.MaxFilter(13))
rim_layer=Image.new("RGBA",(W,H),(0,0,0,0))
rim_layer.paste((133,65,10,255),(0,0),rim)
out.alpha_composite(rim_layer)
face=Image.new("RGBA",(W,H),(0,0,0,0))
fp=face.load()
for yy in range(H):
    for xx in range(W):
        a=mask.getpixel((xx,yy))
        if a:
            t=yy/float(H)
            band=math.sin(yy*.082)*.5+.5
            sweep=math.sin(xx*.012+yy*.045)*.5+.5
            r=int(min(255,195+52*band+8*sweep))
            g=int(min(255,107+99*band+12*sweep))
            b=int(min(255,15+84*band+14*sweep))
            fp[xx,yy]=(r,g,b,a)
out.alpha_composite(face)
# Gloss stripe on top face and soft directional glints.
top=Image.new("RGBA",(W,H),(0,0,0,0))
td=ImageDraw.Draw(top)
td.line([(50,58),(W-70,58)],fill=(255,247,177,70),width=10)
top.putalpha(Image.composite(top.getchannel("A"),Image.new("L",(W,H),0),mask))
out.alpha_composite(top)
random.seed(1707)
colors=[(240,35,85),(25,215,230),(35,90,255),(18,215,102),(255,65,200),(95,238,255)]
gem_points=[(145,106),(265,155),(400,93),(528,158),(648,101),(762,158),(900,106),(1030,151),(1148,105)]
draw=ImageDraw.Draw(out,"RGBA")
for i,(cx,cy) in enumerate(gem_points):
    if mask.getpixel((cx,cy)) < 100:
        # Find nearest gold pixel, keeping gems physically embedded.
        candidates=[(xx,yy) for yy in range(max(20,cy-36),min(H-35,cy+37),4) for xx in range(max(20,cx-45),min(W-20,cx+46),4) if mask.getpixel((xx,yy))>230]
        if not candidates: continue
        cx,cy=min(candidates,key=lambda p:(p[0]-cx)**2+(p[1]-cy)**2)
    radius=13+(i%3)*3
    c=colors[i%len(colors)]
    pts=[(cx+math.cos(math.pi*2*k/8-math.pi/2)*radius,cy+math.sin(math.pi*2*k/8-math.pi/2)*radius) for k in range(8)]
    draw.polygon(pts,fill=(*c,255),outline=(255,222,141,255),width=3)
    for k in range(8):
        q=pts[k];r=pts[(k+1)%8]
        fac=tuple(min(255,int(v*(1.55 if k in (0,1,7) else .58 if k in (4,5) else 1.0))) for v in c)
        draw.polygon([(cx,cy),q,r],fill=(*fac,245))
    draw.ellipse((cx-radius*.55,cy-radius*.65,cx-radius*.2,cy-radius*.3),fill=(255,255,255,220))
    draw.line((cx-radius*.6,cy-radius*.65,cx-radius*.22,cy-radius*1.02),fill=(255,255,255,170),width=2)
out.save(assets/"golden_logo.png")
print("Generated golden_logo.png",out.size)

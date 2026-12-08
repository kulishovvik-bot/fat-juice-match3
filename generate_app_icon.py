"""Clean tile sprites and produce a clearly visible Android launcher icon."""
from pathlib import Path
from collections import deque
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance
import math

assets = Path(__file__).resolve().parent / "assets"
names = ("juice","zhigulevskoe","ohota","corvus","energy")

def clean_image(source):
    im = source.convert("RGBA")
    w,h = im.size
    pix = im.load()
    # Remove connected dark, nearly neutral backing, but preserve colored art.
    border = []
    for x in range(w):
        border.extend((pix[x,0],pix[x,h-1]))
    for y in range(h):
        border.extend((pix[0,y],pix[w-1,y]))
    rgb = tuple(sorted(c[k] for c in border)[len(border)//2] for k in range(3))
    def background(c):
        return c[3] < 18 or (max(abs(c[i]-rgb[i]) for i in range(3)) < 45 and max(c[:3])-min(c[:3]) < 65)
    seen=set()
    q=deque()
    for x in range(w):
        q.append((x,0));q.append((x,h-1))
    for y in range(h):
        q.append((0,y));q.append((w-1,y))
    while q:
        x,y=q.popleft()
        if x<0 or y<0 or x>=w or y>=h or (x,y) in seen:
            continue
        seen.add((x,y))
        if not background(pix[x,y]):
            continue
        pix[x,y]=(0,0,0,0)
        q.extend(((x-1,y),(x+1,y),(x,y-1),(x,y+1)))
    bbox=im.getbbox()
    if bbox:
        im=im.crop(bbox)
    return im

cleaned={}
for name in names:
    src=assets/(name+".png")
    original = Image.open(src).convert("RGBA")
    # New supplied PNG icons already have transparent backgrounds; preserve their pixels.
    cleaned[name] = original if original.getextrema()[3][0] < 250 else clean_image(original)
    cleaned[name].save(src)

head=cleaned["juice"].copy()
# Preserve the original silhouette and alpha, recolor the face to polished gold.
p=head.load()
for yy in range(head.height):
    for xx in range(head.width):
        r,g,b,a=p[xx,yy]
        if a<5:
            continue
        lum=(.25*r+.62*g+.13*b)/255.0
        wave=.12*math.sin(yy*.08)+.08*math.sin(xx*.07+yy*.045)
        shine=max(0.0,1.0-abs((xx/head.width)*1.3+(yy/head.height)*.3-.72)*9.0)
        light=max(0.0,min(1.0,lum*.7+.18+wave+shine*.45))
        p[xx,yy]=(int(85+170*light),int(35+182*light),int(4+103*light),a)

def launcher(size,adaptive=False):
    # Completely transparent outside the golden head.
    im=Image.new("RGBA",(size,size),(0,0,0,0))
    art=head.copy()
    scale=.70 if adaptive else .90
    art.thumbnail((round(size*scale),round(size*scale)),Image.Resampling.LANCZOS)
    im.alpha_composite(art,((size-art.width)//2,(size-art.height)//2))
    return im

launcher(512).save(assets/"app_icon.png")
launcher(192).save(assets/"launcher_192.png")
launcher(432,True).save(assets/"adaptive_foreground.png")
Image.new("RGBA",(432,432),(0,0,0,0)).save(assets/"adaptive_background.png")

# Transparent, soft radial halo: no hard rectangular edges.
glow=Image.new("RGBA",(128,128),(255,255,255,0))
alpha=Image.new("L",(128,128),0)
px=alpha.load()
for y in range(128):
    for x in range(128):
        r2=((x-63.5)/42)**2+((y-63.5)/42)**2
        px[x,y]=max(0,min(255,round(150*math.exp(-2.6*r2))))
glow.putalpha(alpha)
glow.save(assets/"glow.png")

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

head=cleaned["juice"]
# Keep the full face visible and large; Android adaptive masks trim outer 18%.
def launcher(size,adaptive=False):
    im=Image.new("RGBA",(size,size),(0,0,0,0))
    draw=ImageDraw.Draw(im)
    pad=int(size*0.055)
    draw.rounded_rectangle((pad,pad,size-pad,size-pad),radius=int(size*0.23),fill=(34,27,51,255))
    # Strong warm halo and rim ensure the face remains legible at 48px.
    halo=Image.new("RGBA",(size,size),(0,0,0,0))
    hd=ImageDraw.Draw(halo)
    hd.ellipse((size*.13,size*.10,size*.87,size*.88),fill=(255,120,31,185))
    halo=halo.filter(ImageFilter.GaussianBlur(size*.09))
    im=Image.alpha_composite(im,halo)
    max_size=.70 if adaptive else .86
    art=head.copy()
    art.thumbnail((round(size*max_size),round(size*max_size)),Image.Resampling.LANCZOS)
    im.alpha_composite(art,((size-art.width)//2,(size-art.height)//2))
    return im
launcher(512).save(assets/"app_icon.png")
launcher(192).save(assets/"launcher_192.png")
launcher(432,True).save(assets/"adaptive_foreground.png")
Image.new("RGBA",(432,432),(32,26,47,255)).save(assets/"adaptive_background.png")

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

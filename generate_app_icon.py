"""Generate a larger, background-free Juice head launcher icon."""
from pathlib import Path
from PIL import Image, ImageDraw

assets = Path(__file__).resolve().parent / "assets"
original = Image.open(assets / "juice.png").convert("RGBA")
# The original tile depicts the full character. Crop to the head and keep alpha.
w, h = original.size
head = original.crop((0, 0, w, max(1, round(h * 0.63))))
bbox = head.getbbox()
if bbox:
    head = head.crop(bbox)

# Remove an opaque, nearly uniform backdrop connected to the crop edges.
# Transparent source pixels remain untouched.
from collections import deque
pix = head.load()
w, h = head.size
border = [pix[x, 0][:3] for x in range(w)] + [pix[x, h - 1][:3] for x in range(w)]
border += [pix[0, y][:3] for y in range(h)] + [pix[w - 1, y][:3] for y in range(h)]
reference = tuple(sorted(c[i] for c in border)[len(border)//2] for i in range(3))
def near_bg(rgb):
    return sum((int(rgb[i])-reference[i])**2 for i in range(3)) < 22**2 * 3
if len([c for c in border if near_bg(c)]) >= len(border)*0.72:
    seen = set()
    queue = deque()
    for x in range(w):
        queue.append((x,0)); queue.append((x,h-1))
    for y in range(h):
        queue.append((0,y)); queue.append((w-1,y))
    while queue:
        x,y = queue.popleft()
        if (x,y) in seen or x<0 or y<0 or x>=w or y>=h:
            continue
        seen.add((x,y))
        r,g,b,a = pix[x,y]
        if a == 0 or not near_bg((r,g,b)):
            continue
        pix[x,y] = (r,g,b,0)
        queue.extend(((x+1,y),(x-1,y),(x,y+1),(x,y-1)))

bbox = head.getbbox()
if bbox:
    head = head.crop(bbox)

def icon(size, adaptive=False):
    result = Image.new("RGBA", (size,size), (0,0,0,0))
    # Keep the Android adaptive icon safe zone while maximizing visible head.
    limit = .68 if adaptive else .94
    art = head.copy()
    art.thumbnail((round(size*limit),round(size*limit)), Image.Resampling.LANCZOS)
    result.alpha_composite(art,((size-art.width)//2,(size-art.height)//2))
    return result

icon(512).save(assets / "app_icon.png")
icon(192).save(assets / "launcher_192.png")
icon(432, True).save(assets / "adaptive_foreground.png")
Image.new("RGBA",(432,432),(0,0,0,0)).save(assets / "adaptive_background.png")

# Soft radial alpha halo used behind tiles (no cell outlines).
from PIL import ImageFilter
glow = Image.new("RGBA",(128,128),(255,255,255,0))
alpha = Image.new("L",(128,128),0)
px = alpha.load()
for y in range(128):
    for x in range(128):
        r2 = ((x-63.5)/48.0)**2 + ((y-63.5)/48.0)**2
        px[x,y] = max(0,min(255,round(210 * (2.718281828**(-2.2*r2)) * max(0,1-r2/2))))
glow.putalpha(alpha)
glow.save(assets / "glow.png")

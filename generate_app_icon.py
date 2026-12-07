"""Generate Android launcher artwork using the existing Juice character PNG."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

root = Path(__file__).resolve().parent
assets = root / "assets"
juice = Image.open(assets / "juice.png").convert("RGBA")
# The original art has a transparent background; retain its full silhouette.
bbox = juice.getbbox()
if bbox:
    juice = juice.crop(bbox)

def icon(size: int, adaptive: bool = False) -> Image.Image:
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    if not adaptive:
        bg = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        draw = ImageDraw.Draw(bg)
        pad = round(size * .035)
        draw.rounded_rectangle((pad,pad,size-pad,size-pad), radius=round(size*.23), fill=(31,37,51,255))
        halo = Image.new("RGBA", (size, size), (0,0,0,0))
        hd = ImageDraw.Draw(halo)
        hd.ellipse((size*.13,size*.11,size*.87,size*.87), fill=(255,185,59,135))
        halo = halo.filter(ImageFilter.GaussianBlur(size*.095))
        im = Image.alpha_composite(bg,halo)
    max_width = int(size * (.64 if adaptive else .76))
    max_height = int(size * (.68 if adaptive else .83))
    art = juice.copy()
    art.thumbnail((max_width,max_height), Image.Resampling.LANCZOS)
    x = (size-art.width)//2
    y = (size-art.height)//2
    im.alpha_composite(art,(x,y))
    return im

icon(512).save(assets / "app_icon.png")
icon(192).save(assets / "launcher_192.png")
icon(432, adaptive=True).save(assets / "adaptive_foreground.png")
bg = Image.new("RGBA", (432,432), (31,37,51,255))
bg.save(assets / "adaptive_background.png")

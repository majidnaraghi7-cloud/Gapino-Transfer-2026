from PIL import Image, ImageDraw, ImageFont, ImageFilter
import math
from pathlib import Path

SIZE = 1024
im = Image.new("RGBA", (SIZE, SIZE), (8, 7, 12, 255))
px = im.load()
for y in range(SIZE):
    for x in range(SIZE):
        d = math.sqrt((x-512)**2 + (y-430)**2) / 720
        glow = max(0.0, 1.0-d)
        px[x,y] = (int(10+28*glow), int(7+8*glow), int(14+7*glow), 255)

# Subtle vignette
v = Image.new("L", (SIZE,SIZE), 0)
vd = ImageDraw.Draw(v)
vd.ellipse((-100,-100,1124,1124), fill=210)
v = v.filter(ImageFilter.GaussianBlur(90))
shade = Image.new("RGBA",(SIZE,SIZE),(0,0,0,110))
im = Image.composite(im, Image.alpha_composite(im,shade), v)
d = ImageDraw.Draw(im)

# Metallic orbit / semicircle
bbox=(130,150,894,914)
d.arc(bbox, 198, 342, fill=(104,65,8,255), width=54)
d.arc((138,142,886,906), 198, 342, fill=(255,225,132,255), width=24)
d.arc((151,154,873,894), 198, 342, fill=(191,126,17,255), width=10)

# Extruded red G
font_path="/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
font=ImageFont.truetype(font_path, 610)
g="G"
bb=d.textbbox((0,0),g,font=font,stroke_width=5)
tw,th=bb[2]-bb[0],bb[3]-bb[1]
x=(SIZE-tw)//2-bb[0]+4
y=240-bb[1]
for off in range(24,0,-1):
    d.text((x+off,y+off),g,font=font,fill=(74,0,12,255),stroke_width=8,stroke_fill=(65,0,9,255))
d.text((x,y),g,font=font,fill=(225,24,49,255),stroke_width=7,stroke_fill=(255,108,112,255))
# Gloss highlight
d.arc((280,340,740,780),205,280,fill=(255,130,133,170),width=10)

# Crown with layered gold polygons
crown=[(330,260),(300,112),(410,190),(512,70),(614,190),(724,112),(694,260)]
d.polygon([(a+0,b+14) for a,b in crown],fill=(91,52,0,255))
d.polygon(crown,fill=(255,202,45,255),outline=(255,241,172,255))
d.line(crown+[crown[0]],fill=(255,244,190,255),width=9,joint="curve")
d.polygon([(512,112),(550,166),(512,218),(474,166)],fill=(216,10,42,255),outline=(255,220,165,255))
d.ellipse((496,151,528,183),fill=(255,240,185,255))

# Creator signature at bottom, crisp and readable
small=ImageFont.truetype(font_path,38)
label="MAJID NARAGHIZADEH"
tb=d.textbbox((0,0),label,font=small,stroke_width=1)
tx=(SIZE-(tb[2]-tb[0]))//2
ty=925
d.rounded_rectangle((95,912,929,980),radius=26,fill=(12,9,13,220),outline=(222,170,54,220),width=3)
d.text((tx,920),label,font=small,fill=(255,220,125,255),stroke_width=1,stroke_fill=(70,40,0,255))

Path("assets").mkdir(parents=True,exist_ok=True)
im.convert("RGB").save("assets/gapino_launcher.png",quality=95)
print("Generated assets/gapino_launcher.png", Path("assets/gapino_launcher.png").stat().st_size)

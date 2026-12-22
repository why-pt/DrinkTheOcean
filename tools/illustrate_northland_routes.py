"""Paint the island's small enamel route board. PIL and DejaVu Sans Condensed; no network."""
from pathlib import Path
import argparse, random
from PIL import Image,ImageDraw,ImageFont
pp=argparse.ArgumentParser(description=__doc__)
pp.add_argument("out",type=Path)
path=pp.parse_args().out
W,H,S=1224,844,2
im=Image.new("RGB",(W*S,H*S),"#ebd7a4")
d=ImageDraw.Draw(im)
font_root=Path("/usr/share/fonts/truetype/dejavu")
def xy(pair):return tuple(int(v*S) for v in pair)
def font(size,bold=True):
    return ImageFont.truetype(str(font_root/("DejaVuSansCondensed-Bold.ttf" if bold else "DejaVuSansCondensed.ttf")),size*S)
def rr(l,t,r,b,radius,fill,width=0,outline=None):
    d.rounded_rectangle(xy((l,t,r,b)),radius*S,fill=fill,outline=outline,width=width*S)
def line(points,fill,width):
    d.line([xy(p) for p in points],fill=fill,width=width*S,joint="curve")
def ellipse(l,t,r,b,fill):
    d.ellipse(xy((l,t,r,b)),fill=fill)
def words(x,y,txt,size,fill,anchor="ls",bold=True):
    d.text(xy((x,y)),txt,fill=fill,font=font(size,bold),anchor=anchor)
# Brunished rim, subtle chips and large typography lit by the scene only.
rr(2,2,W-2,H-2,28,"#c0a376")
rr(10,10,W-10,H-10,23,"#f1e7c7",5,"#2c6363")
rr(25,26,W-25,178,15,"#27565a")
rr(39,44,151,154,26,"#e9bf73")
line([(65,118),(95,88),(125,118)],"#27565a",12)
line([(95,89),(95,136)],"#27565a",12)
words(172,113,"ДАЛЬШЕ ПО ТРОПЕ",64,"#fff4d6")
words(174,151,"НА БЛИЖАЙШЕЙ РАЗВИЛКЕ",25,"#b7d9ca")
line([(943,118),(974,105),(999,117),(1030,104),(1056,116),(1087,101),(1115,111)],"#cfecde",5)
rows = [
    ("Д", "Посёлок", "Развилка к домам", "#397069", False),
    ("01", "Западная терраса", "У Ветрового кряжа", "#9d583f", True),
    ("02", "Зелёная низина", "За посёлком", "#677142", False),
    ("03", "Восточный склон", "По тропе к Дальней бухте", "#386b7b", False),
    ("П", "Панорама", "Ветровой уступ · Западное кольцо", "#8c603a", True),
]
for i,(badge,name,info,tint,west) in enumerate(rows):
    assert font(56).getlength(name)/S < 825 and font(28,False).getlength(info)/S < 825
    y=191+122*i
    rr(34,y,1190,y+109,15,"#fff7dd" if i%2==0 else "#f5ebd0")
    rr(54,y+16,146,y+92,18,tint)
    words(100,y+68,badge,39,"#fff9e6",anchor="ms")
    words(170,y+58,name,56,"#254848")
    words(173,y+89,info,28,"#5a6552",bold=False)
    if west:
        line([(1060,y+54),(1147,y+54)],tint,11)
        line([(1126,y+33),(1147,y+54),(1126,y+75)],tint,11)
    else:
        line([(1145,y+77),(1073,y+34)],tint,11)
        line([(1105,y+33),(1073,y+34),(1084,y+64)],tint,11)
    if i < 4:
        line([(158,y+111),(1170,y+111)],"#ded0aa",1)
random.seed(11027)
for i in range(34):
    x=random.randint(20,W-20)
    y=random.choice([random.randint(14,24),random.randint(H-25,H-13)])
    ellipse(x,y,x+random.randint(1,4),y+1,"#e8c79e")
im=im.resize((W,H),Image.Resampling.LANCZOS)
path.parent.mkdir(exist_ok=True,parents=True)
im.save(path,optimize=True)

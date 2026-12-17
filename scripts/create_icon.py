"""Render albumy's original warm, family-photo launcher artwork."""
from PIL import Image, ImageDraw, ImageFilter

S=1024
im=Image.new('RGB',(S,S),'#FFD66E')
d=ImageDraw.Draw(im)
for y in range(S):
    t=y/(S-1)
    d.line((0,y,S,y),fill=(255,round(224-23*t),round(133-32*t)))
# Subtle graphic sunlight, with full bleed for native icon masking.
d.ellipse((720,-140,1120,260),fill='#FFE7A1')
d.ellipse((-210,700,230,1140),fill='#F7BB53')
shadow=Image.new('RGBA',(S,S)); sd=ImageDraw.Draw(shadow)
sd.rounded_rectangle((180,192,860,867),radius=118,fill=(126,75,22,76))
shadow=shadow.filter(ImageFilter.GaussianBlur(26))
im=im.convert('RGBA'); im.alpha_composite(shadow)
# Back of a stacked album photograph.
d=ImageDraw.Draw(im)
d.rounded_rectangle((208,165,858,817),radius=100,fill='#E9AC53',outline='#E4A344',width=7)
d.rounded_rectangle((166,177,830,841),radius=100,fill='#FFFAEA',outline='#FFF4D6',width=8)
d.rounded_rectangle((202,218,794,724),radius=65,fill='#F3DBAE')
# A warm landscape inside the photograph.
d.ellipse((608,255,724,371),fill='#FFF2AB')
d.polygon([(202,641),(347,476),(486,620),(604,496),(794,648),(794,724),(202,724)],fill='#D6E0C8')
d.polygon([(202,687),(350,566),(494,660),(648,560),(794,668),(794,724),(202,724)],fill='#B9CDAF')
# Bodies and heads arranged like a family portrait. Each shape has gently rounded proportions.
def person(cx,cy,r,shirt,skin,hair,kind):
    # Body first.
    d.rounded_rectangle((cx-int(r*1.26),cy+int(r*.80),cx+int(r*1.26),cy+int(r*2.55)),radius=int(r*.62),fill=shirt)
    # Hair silhouettes and ears.
    if kind=='mom':
        d.rounded_rectangle((cx-r-int(r*.15),cy-r-int(r*.05),cx+r+int(r*.15),cy+int(r*1.37)),radius=int(r*.65),fill=hair)
    d.ellipse((cx-r,cy-r,cx+r,cy+r),fill=skin)
    d.ellipse((cx-r-int(r*.13),cy-int(r*.14),cx-r+int(r*.18),cy+int(r*.27)),fill=skin)
    d.ellipse((cx+r-int(r*.18),cy-int(r*.14),cx+r+int(r*.13),cy+int(r*.27)),fill=skin)
    d.pieslice((cx-r-2,cy-r-4,cx+r+2,cy+r+2),180,350,fill=hair)
    if kind=='dad':
        d.polygon([(cx-r+4,cy-6),(cx-r+8,cy-int(r*.46)),(cx-int(r*.35),cy-int(r*.73)),(cx+int(r*.19),cy-int(r*.62)),(cx+int(r*.63),cy-int(r*.28)),(cx+r,cy-int(r*.34)),(cx+r-1,cy-int(r*.04)),(cx+int(r*.6),cy-int(r*.38)),(cx-int(r*.53),cy-int(r*.26))],fill=hair)
    elif kind=='mom':
        d.ellipse((cx-int(r*.94),cy-int(r*.91),cx+int(r*.29),cy-int(r*.02)),fill=hair)
    else:
        d.polygon([(cx-r,cy-int(r*.18)),(cx-int(r*.52),cy-int(r*.65)),(cx-int(r*.17),cy-int(r*.48)),(cx+int(r*.11),cy-int(r*.78)),(cx+int(r*.56),cy-int(r*.48)),(cx+r,cy-int(r*.10)),(cx+int(r*.41),cy-int(r*.26)),(cx-int(r*.15),cy-int(r*.10))],fill=hair)
    # Facial details kept legible at launcher icon sizes.
    ew=max(4,int(r*.07)); ex=int(r*.32); ey=cy+int(r*.12)
    for x in (cx-ex,cx+ex):
        d.ellipse((x-ew,ey-ew,x+ew,ey+ew),fill='#543D30')
    d.arc((cx-int(r*.23),cy+int(r*.21),cx+int(r*.23),cy+int(r*.53)),0,180,fill='#A75F48',width=max(4,int(r*.07)))
    for x in (cx-int(r*.52),cx+int(r*.52)):
        d.ellipse((x-int(r*.09),cy+int(r*.28),x+int(r*.09),cy+int(r*.38)),fill='#EAA18E')
person(349,420,94,'#88AFB1','#E5AD80','#665044','dad')
person(644,420,94,'#E8AEAA','#F2C19B','#795548','mom')
person(497,533,76,'#F3C45C','#F3C29C','#77513A','boy')
# Frame bottom masks body edges, showing the familiar printed photo margin.
d.rounded_rectangle((202,711,794,793),radius=24,fill='#FFFAEA')
# Tiny album caption marks as visual decoration, no text.
d.rounded_rectangle((359,760,637,773),radius=6,fill='#DCCBAA')
im.convert('RGB').save('assets/icon.png',optimize=True)

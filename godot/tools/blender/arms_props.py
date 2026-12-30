"""Bin lid, deck, flying toys, casings and detachable magazines."""
from arms_oddities import *

def shield(name):
    with frame(a=-pi/2,axis='Y'):
        tube(iron,-14,13,345,0,bev=5,n=32)
        tube(pack(ink),8,39,346,0,t=265,n=32)
        tube(steel,37,78,271,0,t=185,n=32)
        for r,d,c in [(346,6,tier),(257,43,blue),(213,65,blue),(224,-14,steel)]:
            ring(c,0,0,d,r,11,n=32)
        for i in range(16):
            with frame(a=i*tau/16,axis='Z'):
                box(gold,0,302,25,76,77,14,5,-.34)
                tube(ink,24,39,14,309,n=8)
                tube(steel,32,41,10,309,n=6)
                tube(gold,-22,-13,14,295,n=6)
        for s in sides:
            size=57+s*9
            ball(white,76*s,56,78,size,size,22,n=12)
            ball(ink,64*s,47,95,27,31,13)
            ball(white,63*s-6,59,106,9)
            box(ink,81*s,122,88,113,27,26,9,a=s*.34,axis='Z')
            box(oak,102*s,0,-81,51,155,24,8)
            for j in sides:box(cedar,102*s,72*j,-45,51,22,86,7)
        pts=[(130*cos(pi+i*pi/10),-36+88*sin(pi+i*pi/10),78) for i in range(11)]
        chain(ink,pts,24)
        chain(green,[(x,y,d+15) for x,y,d in pts],16)
        box(white,41,-98,113,37,48,15,6,a=.19,axis='Z')
    for s in sides:screw(84,0,102*s,9)
    sockets(360,0,364,(0,0,0),(48,0,108))

def card(c=teal):
    box(bone,0,0,0,73,3,104,1)
    for s in sides:
        box(c,0,1.6*s,0,65,1,96)
        for j in sides:
            box(gold,0,2.1*s,43*j,51,.8,2)
            box(gold,27*j,2.1*s,0,2,.8,86)
        pole(ink,0,2*s,2.5*s,0,21,n=8)
        pole(gold,0,2.5*s,3*s,0,17,n=8)
        pole(c,0,3*s,3.5*s,0,12,n=6)
        pole(bone,0,3.5*s,4*s,0,7,n=4)
        for j in sides:pole(white,0,2*s,3*s,32*j,5,n=4)

def cards(name):
    # Cafeteria tray. A rolled rim, three stamped wells, dented upper corner.
    with part('tray'):
        box(iron,0,0,7,440,205,21,26)
        box(pack(steel),0,2,0,435,201,19,23)
        box(teal,0,2,-6,423,189,13,21)
        for x in (-82,30,142):
            box(ink,x,16,-13,108,147,9,14)
            box(blue,x,16,-16,101,139,8,11)
            box(iron,x,16,-18,92,130,7,10)
            # spring clip
            box(ice,x,-57,-25,53,19,12,5)
            box(ink,x,-56,-32,43,17,6,4)
            box(gold,x,-54,-37,30,10,6,3)
            for side in sides:tube(iron,-40,-35,3,-54,x+side*10,n=6)
        for x,y in [(-198,82),(195,81),(-195,-75),(199,-75)]:
            tube(blue,-20,-7,6,y,x,n=8)
            box(ice,x,y,-20,7,2,2,0,.3,'Z')
        for x in range(5):
            x=30+(x-2)*44
            box(ink,x,-87,-17,28,19,12,4)
            box(steel,x,-81,-25,22,6,5,2)
            chain(ice,[(x-5,-83,-27),(x-8,-97,-28),(x+8,-97,-28),(x+5,-83,-27)],1.8,6)
        for x,y in [(195,60),(-97,89),(-110,-70),(155,-73)]:
            for j in (0,1):box(ice,x+j*6,y+j*3,-14,19-j*7,1.4,1,0,-.24,'Z')
    # Broad leather straps and paired rubber bands around the wrist box
    for x in (-132,55):
        box(oak,x,-16,38,39,171,42,11)
        box(honey,x,-80,46,46,38,32,7)
        box(ink,x,-80,61,32,22,12,5)
    with part('box'):
        box(ink,-166,-1,-26,102,158,65,14)
        box(red,-166,-1,-33,97,151,66,14)
        for i in range(6):
            box(bone if i%2 else white,-166,64+i*3,-33,77,3,45,1)
        box(wine,-166,48,-35,103,22,71,7)
        box(gold,-166,45,-73,38,22,8,5)
        box(ink,-166,45,-78,23,7,3,1)
        box(ink,-166,5,-66,77,49,9,8)
        box(navy,-166,5,-70,70,43,6,6)
        # Confiscation sticker, punched eyelet, diagonal bar
        with frame((-166,-46,-68),-.11,'Z'):
            box(bone,0,0,0,70,34,6,4)
            ring(red,7,0,-4,13,2.5)
            box(red,7,0,-5,30,5,3,1,.84,'Z')
            tube(ink,-6,-3,4,0,-25,n=8)
            for j in (-1,0,1): box(oak,26,j*5,-4,8,2,2)
    for kind,color in [('bands',aqua),('gold',sun)]:
        with part(kind):
            for x in (-209,-123):
                box(color,x,0,-29,9,162,86,4)
                box(color,x,0,26,9,172,36,4)
    with part('backs'):
        for x in (-82,30,142):
            box(bone,x,21,-28,93,131,5,5)
            box(grape,x,21,-32,85,123,4,4)
            ring(gold,x,21,-35,24,4)
            for j in sides: tube(white,-38,-32,5,25,x+9*j)
            box(white,x,10,-35,17,4,3,1)
    sockets(80,0,120,(-93,-51,51),(263,-57,-41))

def projectile(name):
    name=name.removeprefix('proj_')
    if name=='goose':
        with frame(scale=(1.6,)*3):goose_body(True)
    elif name=='seeker':
        ball(red,0,0,0,88,n=12)
        ring(gold,0,0,0,87,9)
        tube(ink,-151,-46,42,0,t=63,bev=5)
        tube(ember,-205,-129,11,0,t=32)
        for i in range(4):
            with frame(a=i*pi/2,axis='Z'):plate(steel,0,12,[(-44,41),(-120,44),(-167,100),(-84,99)])
    elif name=='crossbow':
        tube(honey,-332,130,12,0)
        tube(bone,127,233,13,0,t=.6)
        for i in range(3):
            with frame(a=i*tau/3,axis='Z'):plate(red,0,6,[(-350,39),(-231,40),(-199,8),(-322,8)])
    elif name=='grenade':
        ball(teal,0,0,0,64,73,64,n=12)
        for h in [-34,0,34]:ring(ink,0,h,0,63-abs(h)*.17,6,axis='Y')
        for a,b in circle(7):
            rod(iron,(a*57,-40,b*57),(a*57,39,b*57),6,n=6)
        pole(gold,0,58,93,0,29,bev=4)
        ring(gold,-49,87,0,23,5)
        box(steel,11,95,0,81,13,26,5)
        box(steel,59,39,0,13,123,26,5,a=.24,axis='Z')
        skull(0,0,-67,24)
    elif name=='voidstaff':
        tube(gold,-234,31,18,0,bev=4)
        tube(wine,14,139,29,0,t=113,bev=7)
        ring(red,0,0,138,111,15)
        ball(uv,0,0,128,85,85,42)
    elif name=='freezer':
        tube(ice,-80,250,77,0,t=.7,n=6)
        tube(aqua,-170,-79,2,0,t=77,n=6)
        for a,b in circle(5):rod(led,(a*39,b*39,-34),(a*96,b*96,-166),28,.5,n=5)
    elif name=='bees':
        for i in range(5):
            r=98-9*abs(i-2)**2
            pole(honey if i%2 else gold,0,i*41-104,i*41-54,0,r,bev=12)
        tube(ink,65,103,29,0)
        for a,b in circle(4):
            ball(gold,126*a,135*b,47,19,21,36,n=7)
            tube(ink,34,53,21,135*b,126*a,n=6)
            for j in sides:ball(white,126*a+j*20,135*b+12,36,23,7,12,n=6)
    elif name=='gum':
        # A strapped bundle of hollow foam noodles.
        for i,(a,b) in enumerate(circle(3)):
            x,y=a*51,b*51
            tube([pink,aqua,lime][i],-248,134,48,y,x,bev=6)
            tube(plum,132,135,18,y,x)
            ring(bone,x,y,126,45,5)
        for d in [-185,35]:tube(iron,d,d+33,99,0,bev=6,n=12)
    elif name in ['hole','raygun','gust','shrink']:
        c={'hole':uv,'raygun':led,'gust':lime,'shrink':pink}[name]
        ball(ink if name=='hole' else c,0,0,0,109,n=12)
        for i in range(3):ring(c,0,0,-76+i*55,117+27*i,8)

def extra(name):
    if name.startswith('card_back'):
        card({'card_back':teal,'card_back_rare':wine,'card_back_pack':grape}[name])
    elif name=='magazine':mag(0)
    elif name=='magazine_drum':
        tube(blue,-34,34,69,0,bev=6,n=16)
        ring(gold,0,0,-31,52,6)
        skull(0,0,-36,26)
        box(iron,0,76,0,46,46,55,6)
    else:
        r,l={'shell':(6,26),'shell_rifle':(6,45),'shell_shotgun':(12,69)}[name]
        tube(red if r>6 else gold,-l/2,l/2,r,0,bev=.7)
        tube(gold,-l/2-1,-l*.28,r+1,0,bev=.5)
        tube(copper,-l/2-2,-l/2,r*.46,0)
        tube(ink,l/2-1,l/2+.1,r*.78,0)

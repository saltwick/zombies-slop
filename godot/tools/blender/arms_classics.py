"""Hardware and the four wall guns."""
from arms_kit import *

def screw(x,y,d,r=5):
    s=1 if x>0 else -1
    rod(ink,(x-s*2,y,d),(x+s*1,y,d),r+1,n=8)
    rod(gold,(x,y,d),(x+s*2,y,d),r,n=8)
    box(oak,x+s*2,y,d,1,r*.45,r*1.52,a=.65 if d>0 else -.45)

def grip(c=cedar,trim=gold,trigger='trigger'):
    box(ink,0,0,0,45,138,58,10,-.21)
    box(c,0,-2,0,49,108,51,8,-.21)
    for s in sides:
        for i in range(5):
            y=i*12-25
            box(oak,s*24.3,y,y*.21,2,4,33,a=.13)
        for y in [-40,39]: screw(s*24,y,y*.21,4)
    box(trim,0,-57,-12,51,12,64,5,-.21)
    box(ink,0,4,51,18,11,73,4)
    box(ink,0,25,88,18,52,11,4,-.16)
    with part(trigger,(0,50,46)):
        chain(trim,[(0,51,46),(0,29,51),(0,20,59)],6)

def sight(d,y,front,c=gold):
    box(ink,0,y+4,d,53,11,28,4)
    for s in sides:
        box(iron,s*17,y+13,d,15,18,24,4)
        tube(led,d-14,d-11,4,y+14,s*17,n=8)
    box(ink,0,y+2,front,15,13,19,4)
    box(c,0,y+7,front,9,9,11,2)

def muzzle(start,end,r=18,h=85,x=0,c=gold):
    tube(iron,start,end-2,r,h,x,bev=2)
    tube(c,end-58,end-44,r*1.22,h,x,bev=2)
    tube(ink,end-39,end-2,r*1.34,h,x,bev=3)
    tube(steel,end-7,end,r*1.26,h,x,bev=1)
    tube('101021',end-1,end+1,r*.81,h,x)

def stock(c=cedar):
    plate(c,0,59,[(-53,95),(-112,96),(-148,78),(-295,63),(-295,-45),(-150,9),(-127,34),(-53,46)])
    box(ink,0,9,-298,69,120,29,13)
    box(gold,0,10,-279,64,113,12,6)
    box(oak,0,78,-159,65,30,143,9,-.135)
    for s in sides:
        plate(oak,30*s,3,[(-258,-10),(-259,42),(-168,44),(-183,25)])
        for j in range(3):
            box(honey,s*32,7+j*10,-234+j*7,2,3,36+j*9,a=-.16)
        for d in [-266,-116]: screw(s*30,46,d)

def mag(depth=142,c=iron,angle=.13):
    with part('mag',(0,43,depth)),frame((0,43,depth),-angle):
        box(ink,0,-68,0,43,152,68,6)
        box(c,0,-66,0,46,128,63,6)
        for s in sides:
            for j in [-1,0,1]:box(ink,s*23,-68,16*j,2,79,7)
        box(bone,0,-101,0,48,24,68,4,.11)
        box(copper,0,-100,0,49,5,69,2,.11)
        box(ink,0,-141,0,52,19,76,6)
        box(gold,0,-147,0,53,6,73,2)

def gauge(x,y,d,r,needle=.8):
    with frame((x,y,d),scale=(r/26,)*3):
        tube(ink,0,14,28,0,n=16,bev=3)
        tube(gold,-3,2,26,0,n=16,bev=1)
        tube(bone,-4,0,22,0,n=16)
        for j in range(-4,5):
            with frame(a=-j*.47,axis='Z'):
                box(wine if j>1 else iron,0,16,-5,3,7,3)
        with frame(a=-needle,axis='Z'):
            box(red,0,7,-6,4,21,2)
        tube(ink,-8,-5,4,0,n=8)

def skull(x,y,d,r=15,c=bone):
    # Jolly little warranty seal.
    with frame((x,y,d),scale=(r/15,)*3):
        tube(ink,-1,2,16,0,n=12)
        tube(c,-2,0,14,0,n=12)
        box(c,0,-12,-1,16,9,3,2)
        for s in sides:
            box(ink,5.6*s,1,-3,8,7,3,2,s*.32,'Z')
            box(ink,s*3,-14,-3,2,6,2)

def stamp(x,y,d,c=bone):
    # Torn sticker with a lightning bolt and chipped enamel.
    s=1 if x>0 else -1
    with frame((x,y,d),-.16):
        plate(c,0,2,[(-17,-10),(-16,11),(16,11),(15,-5),(10,-11)])
        plate(wine,s*1.2,1,[(0,9),(-9,-2),(-2,-2),(-6,-10),(8,2),(2,2),(11,9)])
        for i in range(3):box(c,s*.2,10-i*3,-24-i*5,1,1.5,6+i*2)
        plate(steel,0,1,[(25,-6),(38,-4),(31,-8)])

def optic(d,h,l=172,r=30):
    # The lens has a real through bore. Leave room for the client's reticle.
    def annulus(c,a,b,ra,rb,t):
        profile=[(a,t),(a,ra-2),(a+2,ra),(b-2,rb),(b,rb-2),(b,t)]
        loft(c,[[(u*w,h+v*w,z) for z,w in profile] for u,v in circle(16)],True)
    for i in sides:
        a=d+l*.24*i
        box(ink,0,h-r*.7-17,a,33,39,23,6)
        annulus(gold,a-9,a+9,r*.95,r*.95,r*.81)
    annulus(iron,d-l*.45,d+l*.45,r*.83,r*.83,r*.64)
    for s in sides:
        a=d+s*l*.48
        annulus(ink,a-s*l*.16,a+s*l*.14,r,r*1.2,r*.67)
        annulus(gold,a+s*l*.04,a+s*l*.09,r*1.22,r*1.22,r*1.11)
        annulus(teal,a+s*l*.13,a+s*l*.17,r,r,r*.65)
        for j in sides:
            box(led,j*r*.76,h,a+s*l*.17,r*.24,3,4)
    pole(ink,0,h+r*.72,h+r*1.31,d,14,bev=3)
    pole(tier,0,h+r,h+r*1.16,d,15)

def classic(name):
    short=name=='pistol'; pump=name=='shotgun'; burst=name=='smg'
    length={'pistol':250,'shotgun':672,'smg':460,'rifle':654}[name]
    c={ 'pistol':copper, 'shotgun':oak,'smg':teal,'rifle':navy}[name]
    paint={'pistol':iron,'shotgun':cedar,'smg':'2c9897','rifle':'5264ae'}[name]
    grip(cedar if not burst else teal)
    if not short and not burst:stock()
    if burst:
        for h in [32,52]:tube(steel,-198,-41,8,h,bev=2)
        box(iron,0,48,-191,46,109,30,10)
        box(ink,0,48,-210,50,119,19,9)
        box(gold,0,60,-184,48,22,19,4)
    if short:
        with part('mag',(0,-66,-14)):
            box(ink,0,-72,-15,55,20,71,7,-.21)
            box(copper,0,-77,-16,56,6,65,3,-.21)
    elif not pump:mag(139,blue if burst else navy)
    end=168 if short else 224
    box(c,0,58,(end-47)/2,65,34,end+47,8)
    box(ink,0,73,(end-45)/2,66,17,end+48,5)
    for s in sides:
        for d in [1,end-24]:screw(s*32,55,d)
        box(gold,s*32,56,53,3,6,47)
    with part('slide' if short else 'body'):
        box(pack(paint),0,95,(end-59)/2,68,54,end+59,10)
        box(ink,0,122,47,36,6,129,2)
        box(tier,0,125,44,24,4,102,2)
        box(c,0,125,73,26,6,14,2)
        for s in sides:
            box(ink,s*34,97,32,3,22,61,1)
            box(gold,s*36,97,32,3,16,54,1)
            box(led,s*38,97,32,2,6,38)
            for j in range(4):
                box(ink,s*34,93,-45+j*11,3,31,6,a=.25)
                box(steel,s*36,95,-47+j*11,2,28,2,a=.25)
            stamp(s*34,95,108)
            box(steel,s*31,115,32,2,2,41)
            screw(s*34,96,end-16)
        box(tier,0,96,end-39,71,57,13,10)
        box(ink,0,92,-57,62,53,19,10)
        if short:
            skull(0,93,-68,19)
        elif burst:gauge(0,94,-77,25)
        else:
            for s in sides:tube(gold,-69,-66,5,99,s*17,n=8)
        if name!='rifle':sight(-36,122,end-16)
    if not short:
        with part('bolt',(0,89,17)):
            rod(ink,(20,89,17),(63,96,17),7)
            ball(gold,62,96,17,12)
    with part('barrel',(0,90,end)):
        muzzle(end-10,length,21 if pump or short else 18,90)
        if short:
            tube(blue,153,181,29,90,bev=3)
            tube(gold,169,180,30,90,bev=2)
            tube(ink,145,211,13,62,bev=2)
        elif pump:
            tube(iron,134,550,18,49,bev=3)
            box(ink,0,71,536,49,89,20,12)
            tube(steel,216,250,24,90,bev=3)
            box(gold,0,114,606,11,19,14,3)
        else:
            stop=385 if burst else 500
            tube(ink,205,stop,36,87,bev=4)
            tube(c if burst else cedar,235,stop-18,38,87,bev=4)
            for i in range(5 if burst else 8):
                d=250+i*(22 if burst else 27)
                tube(iron if burst else oak,d,d+11,39,87,bev=2)
            for d in [214,stop-23]:
                tube(gold,d,d+17,41,87,bev=3)
            if not burst:
                pole(ink,0,86,132,567,10)
                tube(iron,551,580,26,90,bev=4)
    if pump:
        with part('pump',(0,47,322)):
            box(cedar,0,47,322,86,63,192,18)
            for i in range(7):box(oak,0,47,252+i*23,89,67,10,18)
            for i in [235,408]: box(gold,0,47,i,90,68,13,18)
        box(oak,-38,75,104,18,63,123,6)
        for j in range(4):
            d=64+j*29
            pole(red,-51,43,108,d,13,bev=2)
            pole(gold,-51,99,115,d,14,bev=2)
            pole(oak,-51,114,116,d,6)
            pole(bone,-51,115,117,d,4)
            pole(ink,-51,60,82,d,14)
    if name=="rifle":
        optic(48,168)
        gauge(-43,145,6,20,-.7)
        box(iron,-28,137,18,39,16,21,5)

    if short:rusty()
    elif burst:bottle()
    else:wrap_stock(bone if pump else navy)
    sockets(length+1,90,168 if name=='rifle' else 139,(0,0,18) if short else (0,43 if pump else 82,312))

def rusty():
    with part('slide'):
        ring(copper,0,93,-67,22,3,n=16)
        for s in sides:
            for y in [76,108]:tube(steel,-68,-65,3.2,y,22*s,n=6)
            for j in range(5):
                d=70+j*10
                plate('a4523b',s*34,.9,[(d,75),(d+13,75),(d+9,78+j%3*2),(d+5,76)])
            for d,y in [(-36,111),(70,113),(122,79),(-29,78)]:
                plate('f9a957',34*s,1.1,[(d,y),(d+5,y+2),(d+11,y+1),(d+3,y-2)])
            for i in range(4):
                box(ink,s*32,58,95+11*i,3,13,6,1,.38)
            box(copper,18*s,123,-4,7,5,43,2)
        # Riveted bridge over a dark open breech.
        box(ink,0,126,42,31,5,54,2)
        tube(gold,24,55,7,125,bev=1)
        tube(copper,19,25,8,125,bev=1)
        tube(steel,56,67,7,125,t=2,n=10)
        for i in range(3):box(iron,0,128,91+i*9,27,5,5,1)
    with part('barrel'):
        ring(copper,0,90,240,28,3)
        for i in range(6):
            with frame((0,90,223),i*pi/3,'Z'):
                box(blue,0,27,0,14,5,21,2)
                box(ink,0,30,0,7,2,15)
    ring(gold,0,-79,-53,12,3,n=12,axis='X')

def bottle():
    for s in sides:
        chain(gold,[(s*32,63,190),(s*49,52,205),(s*49,50,274),(s*25,70,323)],6)
        box(ink,s*35,94,152,5,37,40,2)
        for j in range(3):box(mint,s*38,87+5*j,140+j*11,3,13+j*4,6)
    for i in range(3):
        box(iron,0,129,135+i*13,41,12,9,4)
    tube(ink,-118,-70,12,48,bev=3)
    tube(copper,-110,-99,14,48)
    tube(tier,-166,-130,11,48,bev=2)
    box(ink,0,61,-88,18,15,19,4)

def wrap_stock(c):
    # Mended comb with asymmetric crossing tape and a stitched pad.
    with frame((0,77,-162),-.135):
        for i in range(3):
            box(c,0,-11,-40+i*33,69,57,19,7,-.14+jitter(i))
        box(gold,0,-10,-6,70,58,6,3,-.06)
        for s in sides:
            for i in range(5):box(honey,s*32,4,11+i*11,3,3,7,a=.22)
    box(ink,0,69,-81,66,63,24,8)
    box(copper,0,69,-79,67,65,9,7)
    for s in sides:screw(s*33,73,-80,6)

def jitter(i):
    return (.11,-.02,.28)[i]

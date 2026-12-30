"""Claw machine hardware. Standard grip, toy housings and individual mechanisms."""
from arms_classics import *

def casing(c,w=84,h=80,a=-64,z=206,y=88,trim=gold):
    box(pack(c),0,y,(a+z)/2,w,h,z-a,15)
    box(ink,0,y-h/2+5,(a+z)/2,w+1,21,z-a,8)
    for d,m in [(a+6,trim),(z-22,tier)]:
        box(m,0,y,d,w+4,h+5,15,15)
    for s in sides:
        x=w*.5*s
        for d in (a+27,z-45):screw(x,y,d)
        for i in range(4):box(ink,x,y,6+i*12,4,h*.4,7,1,.32)
        stamp(x,y,95)
        box(trim,x,y-h*.29,(a+z)*.5,3,4,(z-a)*.62)
    box(ink,0,y,a,w*.83,h*.91,18,12)
    if c in [navy,green] and w<100:skull(0,y,a-10,min(h,w)*.28)

def flutes(d0,r,y,count,gap,c=iron):
    for j in range(count):
        d=d0+j*gap
        tube(c,d,d+gap*.56,r,y,bev=2)

def cock(d=8,h=89):
    with part('bolt',(0,h,d)):
        rod(steel,(24,h,d),(82,h+13,d),7)
        ball(oak,83,h+14,d,15)
        ring(gold,83,h+14,d,14,3,axis='X',n=12)
def strap(d0,d1,h,c=ink):
    for d in [d0,d1]:box(c,0,h-26,d,35,67,28,7,.24 if d==d0 else -.24)
    box(c,0,h,(d0+d1)*.5,44,27,d1-d0+49,8)
    box(gold,0,h-13,(d0+d1)*.5,31,6,d1-d0-30,2)

def ak(name):
    grip(teal);stock(teal);wrap_stock(bone);casing(teal);cock()
    with part('mag',(0,44,140)):
        plate(iron,0,53,[(104,50),(109,-52),(140,-116),(189,-163),(255,-113),(207,-72),(182,-22),(176,50)])
        for s in sides:
            for j in range(3):
                x=s*27
                chain(gold if j==0 else ink,[(x,30,119+j*20),(x,-47,126+j*20),(x,-89,149+j*21),(x,-121+j*11,183+j*24)],4)
            stamp(s*27,-20,140)
        box(ink,0,-137,223,61,27,89,7,-.67)
    with part('barrel',(0,88,193)):
        muzzle(198,620,20,88)
        tube(cedar,218,423,37,86,bev=5)
        flutes(229,39,86,6,30,oak)
        tube(gold,222,238,40);tube(gold,409,426,39)
        tube(iron,195,481,13,123,bev=2)
        box(ink,0,117,478,39,80,24,7)
        ring(gold,0,164,479,17,5)
    # Side tea mug, teabag tag and a spoon.
    pole(bone,-66,48,133,84,34,39,bev=5)
    pole(teal,-66,57,65,84,36)
    pole(oak,-66,131,135,84,33)
    ring(bone,-66,92,42,25,7,axis='X')
    rod(steel,(-77,132,88),(-103,180,99),4)
    ball(steel,-105,182,99,9,15,4)
    chain(white,[(-69,137,84),(-103,138,73),(-111,95,73)],1.8)
    box(red,-111,91,73,3,25,22,a=.3)
    box(iron,0,139,-26,51,22,35,6)
    sight(-26,147,176)
    sockets(621,88,164,(0,85,302))

def p90(name):
    grip(ink,green)
    casing(green,90,92,-114,252,90,teal)
    box(teal,0,23,-131,93,194,71,24)
    box(ink,0,16,-175,99,218,32,12)
    box(teal,0,-57,-54,65,42,143,15)
    box(ink,0,2,160,73,104,87,24,-.33)
    box(green,0,-34,98,48,34,156,13)
    with part('mag',(0,152,70)):
        tube(teal,-92,212,29,153,bev=6)
        tube(lime,-58,154,30,153,bev=4)
        flutes(-49,31,153,8,25,green)
        tube(ink,-113,-69,32,153,bev=5)
        skull(0,153,-113,22,lime)
        tube(steel,169,221,35,153,bev=5)
    # Fly with wire wings, crossed out on the pesticide can.
    for s in sides:
        x=47*s
        rod(bone,(x-3*s,94,152),(x+3*s,94,152),37,n=16)
        ball(ink,x+4*s,91,152,5,10,22)
        for j in sides:ball(blue,x+6*s,103,152+10*j,4,13,7)
        box(red,x+10*s,94,152,5,8,68,a=.78)
    with part('barrel',(0,85,232)):
        tube(ink,224,416,22,bev=2)
        tube(lime,273,322,39,t=25,bev=4)
        flutes(317,28,85,5,14)
        tube(teal,388,449,22,t=45,bev=3)
        ring(gold,0,85,447,42,6)
        tube(ink,445,451,35)
        for x,y in circle(7):tube(led,451,453,5,85+y*22,x*22,n=6)
    sight(-54,184,187,green)
    box(iron,0,182,58,35,11,268,4)
    sockets(453,85,201,(0,0,166))

def famas(name):
    grip(wine);mag(-123,red,-.22)
    tube(ink,-238,377,36,82,bev=4)
    with part('barrel',(0,86,353)):muzzle(330,560,21)
    # One enormous baguette, wrapper and diagonal splits.
    ball(pack('e68a34'),0,91,78,63,68,352,20)
    for d in (-145,-65,13,94,175,256,325):
        y=91+65*sqrt(1-((d-78)/352)**2)
        with frame((0,y,d),-.68,'Y'):
            ball(copper,0,-6,0,38,12,19)
            ball(bone,0,0,0,34,9,13)
    tube(bone,-106,46,70,91,bev=5)
    for i,c in enumerate([sky,white,red,tier]):tube(c,-42+i*14,-28+i*14,71,91)
    tube(cedar,-252,-208,54,90,bev=4)
    box(wine,0,55,-262,98,150,28,17)
    tube(tier,331,355,53,90,bev=3)
    for s in sides:
        for j in range(8):
            ball(bone,s*(62-2*j),95+j%3*12,60+j*23,3,3,6,n=6)
        stamp(s*70,105,16)
    strap(-82,213,196,navy)
    sight(-70,209,210,red);cock(118)
    sockets(561,85,226,(0,65,286))

def mini(name):
    grip(ink,green)
    casing(green,162,148,-122,178,105,ink)
    strap(-73,108,231)
    with part('spin',(0,105,146)):
        for d in (152,392,567):
            tube(ink,d,d+44,99,105,bev=7,n=16)
            tube(tier,d+9,d+22,101,105,n=16)
        for a,b in circle(6):
            x=61*a;y=105+61*b
            tube(blue,175,668,23,y,x)
            tube(gold,205,237,25,y,x,bev=3)
            tube(ink,632,677,28,y,x,bev=4)
            tube(steel,662,680,25,y,x,bev=3)
            tube(ink,678,681,18,y,x)
    with part('mag',(0,10,123)):
        box(iron,0,-27,145,170,135,118,19)
        for i in (-1,1):box(green,i*85,-22,145,6,34,116,2)
        box(ink,0,-88,145,181,24,129,8)
    # Lawn equipment starter reel and leaves caught in the intake.
    for s in sides:
        rod(ink,(74*s,113,46),(110*s,113,46),75,n=16,bev=6)
        ring(gold,111*s,113,46,58,7,axis='X')
        for i in range(6):box(steel,s*111,75+15*i,46,4,7,86)
        for i in range(2):
            with frame((s*119,108+i*22,44-i*11),.74-i):
                plate(lime,0,4,[(-42,0),(-9,18),(19,14),(45,0),(16,-12),(-12,-14)])
                box(teal,3*s,0,0,3,3,72)
    gauge(-51,139,-148,30)
    for j in range(5):box(ink,0,114-j*12,-133,95,7,4)
    for j in range(4):box(led,17+j*13,136,-133,8,23,4)
    sockets(681,105,254,(0,8,245))

def crossbow(name):
    grip(cedar);stock();wrap_stock(teal)
    casing(cedar,74,65,-61,174,82,teal)
    box(oak,0,83,303,64,67,327,14)
    box(bone,0,116,313,48,12,291,5)
    for s in sides:
        for j in range(3):
            x=19+j*6
            tube(honey,33,333,6,85+j*13,s*x,n=8)
            tube(bone,333,374,6,85+j*13,s*x,t=.6,n=8)
        plate(teal,s*32,7,[(204,54),(304,54),(324,106),(197,113)])
        for j in range(5):box(gold,s*37,83,217+j*19,4,39,7,a=.19)
        chain(ink,[(0,92,432),(s*180,91,506),(s*332,100,364)],22)
        chain(tier,[(0,103,440),(s*180,103,516),(s*332,113,365)],10)
        for x,d in [(180,505),(331,364)]:
            pole(gold,s*x,67,133,d,28,bev=4)
            pole(ink,s*x,127,139,d,19)
            pole(led,s*x,138,141,d,8)
        rod(bone,(s*332,128,365),(0,130,33),3,n=6)
    with part('bolt',(0,132,24)):
        tube(honey,17,493,10,132,bev=2)
        tube(bone,486,593,11,132,t=.7)
        for s in sides:box(red,9*s,132,71,8,33,67,3,.2)
        # Cocktail olive.
        ball(green,0,132,459,24,18,35)
        tube(red,490,497,12,132)
    box(iron,0,128,-32,52,31,26,5)
    for j in sides:box(ink,j*14,129,372,9,27,18,3)
    ring(gold,0,161,373,21,5)
    sight(-32,144,372)
    for s in sides:
        tube(steel,22,56,6,107,29*s,bev=1)
        tube(gold,31,44,8,107,29*s)
    sockets(593,132,161,(0,78,263))

def yeet(name):
    grip(teal);casing(aqua,92,105,-65,263,93,bone)
    box(bone,0,126,103,97,31,316,11)
    box(ink,0,66,-104,49,40,120,9)
    box(aqua,0,60,-164,65,100,28,10)
    with part('mag',(0,50,156)):
        box(white,0,-27,156,55,158,88,12,.08)
        box(gold,0,-95,149,65,29,94,10)
        for i in range(4):box(lime,0,19-26*i,154,57,14,64,4)
    with part('barrel',(0,97,247)):
        muzzle(247,413,27,97,c=red)
        flutes(272,34,97,4,19,teal)
    # Swollen batteries taped to the side, stripped wire and a panicking charge light.
    for s in sides:
        for j in range(3):
            d=122+39*j
            pole(wine,57*s,59,116,d,19,bev=3)
            pole(gold,s*57,94,118,d,20,bev=3)
            pole(steel,s*57,117,123,d,8)
        box(ink,s*61,78,161,39,19,128,4)
        for i in range(3):box(gold,81*s,78,125+i*34,3,20,13,a=.55)
        chain(red,[(s*57,120,122),(s*73,148,94),(s*62,141,48),(s*38,129,22)],4)
    sight(-33,142,234)
    ball(ember,0,142,30,13)
    for d in [64,88,112]:box(teal,0,141,d,44,9,14,3)
    ring(gold,0,142,30,14,3,axis='Y')
    for s in sides:tube(led,-79,-74,6,115,23*s)
    box(red,0,37,-177,36,22,8,3)
    tube(led,-184,-177,6,37,n=8)
    sockets(414,97,159,(0,65,293))

def m60(name):
    grip(iron);stock(iron);wrap_stock(red)
    casing(blue,119,112,-62,295,104,red)
    strap(18,232,189,ink)
    with part('barrel',(0,109,241)):
        muzzle(252,869,26,109)
        tube(ink,285,783,16,66)
        tube(iron,295,630,48,105,bev=6)
        flutes(326,50,105,9,30,ink)
        for s in sides:
            rod(iron,(0,101,672),(s*96,1,822),10)
            ball(gold,s*96,1,822,15)
    with part('mag',(0,42,195)):
        box(teal,0,-21,196,175,160,150,18)
        box(ink,0,31,197,184,29,159,8)
        for s in sides:
            box(red,s*88,-27,193,7,84,106,3,.1)
            for j in sides:rod(white,(s*90,-27+16*j,193+26*j),(s*96,-27+16*j,193+26*j),10)
            box(white,s*93,-27,193,5,8,82,a=.86)
    with part('belt',(-52,120,150)):
        for i in range(8):
            u=i*pi/14
            x=-50-69*sin(u); y=24+89*cos(u)
            tube(gold,109,184,10,y,x,n=8)
            tube(copper,184,212,10,y,x,t=2,n=8)
            tube(ink,136,154,11,y,x,n=8)
    sight(42,203,202,red)
    sockets(870,109,220,(0,92,420))

def awp(name):
    grip(grape);stock(navy);wrap_stock(lilac)
    casing(grape,90,87,-93,277,98,bone)
    mag(175,navy);cock(11,98)
    optic(89,183,323,46)
    with part('barrel',(0,98,245)):
        muzzle(251,926,19,98)
        tube(navy,265,493,44,92,bev=6)
        flutes(287,47,92,6,32,grape)
        tube(ink,703,902,36,98,bev=4)
        flutes(729,37,98,5,32,iron)
        for d in [706,874]:tube(tier,d,d+12,39,98,bev=2)
    # Apology envelope with a wax seal and drooping daisy.
    for s in sides:
        with frame((47*s,99,167),-.12):
            box(bone,0,0,0,5,57,107,2)
            for j in sides:box(copper,3*s,10,j*24,2,3,57,a=-j*.5)
            ball(wine,5*s,-2,0,5,11,11)
    chain(green,[(-28,106,11),(-69,165,16),(-107,158,9),(-112,140,5)],4)
    for a,b in circle(7):ball(bone,-112+a*18,136+b*18,6,10,11,7,n=7)
    ball(gold,-112,136,0,14)
    sockets(927,98,183,(0,85,389))

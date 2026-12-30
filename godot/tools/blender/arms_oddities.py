"""Guns put together by resort staff using the contents of the lost property cupboard."""
from arms_box import *

def tank(c,r=75,y=120,d=274,a=-77):
    grip(iron)
    box(ink,0,54,72,79,36,235,11)
    tube(pack(c),a,d,r,y,bev=10,n=16)
    for start,m in [(a-2,ink),(a+17,tier),(d-41,gold),(d-19,ink)]:
        tube(m,start,start+18,r+4,y,bev=4,n=16)
    for s in sides:
        for j in range(3):
            box(ink,s*r,y,34+j*21,4,r*.65,11,1,.25)
        stamp(r*s,y,144)
        screw(s*r,y,d-61,7)
    tube(iron,d-45,d+130,37,y,bev=4)
    box(ink,0,y-44,d+48,54,46,126,13)
    box(copper,0,y-52,d+43,59,28,96,11)
    for i in range(4):box(ink,0,y-55,d+10+i*20,61,30,9,6)

def ray(name):
    grip(teal,red)
    box(teal,0,55,74,87,36,233,12)
    box(pack(white),0,123,63,207,142,221,27)
    box(tier,0,61,67,204,22,216,10)
    box(teal,0,125,-52,207,146,29,22)
    with part('door',(-95,125,-74)):
        box(ink,-23,124,-69,138,119,20,13)
        # Dinner still in the window.
        box(plum,-23,124,-78,116,93,7,9)
        box(steel,-25,99,-82,83,9,7,3)
        ball(honey,-24,112,-84,28,14,5)
        ball(white,-24,118,-88,17,11,4)
        for j in range(6):box(rubber,-24,92+j*13,-91,108,3,4)
        box(white,36,124,-93,13,103,25,6)
    box(ink,71,151,-66,45,35,9,3)
    for j in range(3):
        for y in [145,156]:box(led,58+j*13,y,-72,7,3,3)
        for x in [54,62]:box(led,x+j*13,150,-72,2,11,3)
    for j in range(2):tube(red if j else bone,-81,-63,13,93+j*26,71,bev=3)
    for s in sides:
        for j in range(7):box(iron,103*s,129,25+j*14,3,54,7,1,.2)
        for y in [83,164]:
            for d in [-22,143]:screw(103*s,y,d)
        stamp(104*s,120,-12)
    sight(-9,194,144,red)
    with part('barrel',(0,123,172)):
        tube(iron,165,304,46,123,bev=6)
        for i in range(4):ring(teal,0,123,188+i*24,54-i*4,8)
        tube(red,277,314,46,123,t=53,bev=5)
        tube(ink,313,316,41,123)
        tube(led,315,318,26,123)
    # Vent grill and a little hot plate right on the casing.
    box(blue,0,195,70,94,8,82,3)
    for j in range(6):box(ink,0,199,42+j*11,72,4,6,1)
    for s in sides:
        box(red,76*s,191,69,16,10,148,4)
        box(ink,63*s,55,63,34,16,173,6)
    with part('barrel'):
        for a,b in circle(8):tube(gold,309,316,4,123+46*a,46*b,n=8)
    for j in [-1,1]:screw(104*j,127,135,7)
    for s in sides:box(iron,s*74,50,111,32,22,43,6)
    sockets(318,123,211,(0,43,119))

def goose_body(flying=False):
    ball(white,0,0,0,82,77,155,14)
    for s in sides:
        with part('wing_l' if s<0 else 'wing_r',(s*55,22,0)):
            with frame((s*54,17,0),s*(-.23 if not flying else -1.14),'Z'):
                ball(bone,27*s,22,0,22,49,101)
                for j in range(4):
                    ball(white,(25+j*6)*s,46-j*17,-34-j*15,17,24,74-j*6,n=8)
    rod(bone,(0,31,84),(0,151,127),45,30,n=12)
    ball(white,0,159,133,47,51,60,12)
    ball(gold,0,152,196,35,16,53)
    ball(copper,0,142,193,33,9,44)
    # Small snorkel goggles and outraged eyebrows.
    for s in sides:
        ball(ink,s*39,171,148,13,22,25)
        ball(mint,s*47,171,148,12,19,21)
        ball(ink,s*54,174,156,7,9,9)
        ball(white,s*59,178,157,4)
        box(oak,s*47,192,153,17,11,42,3,.28)
        box(teal,s*37,173,115,12,15,56,4)
    pole(teal,48,149,248,116,8,bev=2)
    pole(red,48,234,249,116,10)
    ring(red,0,80,102,43,12,axis='Y')
    ball(red,0,89,47,24,15,20)

def goose(name):
    tank(teal,90,127,303)
    # A lifebuoy around the muzzle of a pneumatic tube.
    with part('barrel',(0,127,273)):
        tube(iron,277,482,86,127,bev=6,n=16)
        for d in [337,414,438,465]:
            tube(bone if d==438 else red,d,d+19,99,127,bev=4,n=16)
        tube(ink,478,485,81,127,n=16)
    with part('goose',(0,127,465)),frame((0,127,470),scale=(.84,)*3):
        goose_body()
    gauge(0,127,-96,53)
    for s in sides:tube(led,-86,-74,9,166,54*s)
    sockets(684,127,355,(0,75,299))

def trophy(name):
    grip(wine,gold)
    # Cup with stepped plinth, enamel ribbon and handles.
    box(oak,0,55,40,108,42,184,10)
    box(tier,0,74,40,112,19,187,9)
    pole(copper,0,75,102,42,57,32,bev=4)
    pole(pack(gold),0,92,183,42,40,83,n=16,bev=6)
    for y,r in [(103,47),(166,80),(183,86)]:ring(sun,0,y,42,r,6,n=16,axis='Y')
    pole(copper,0,182,185,42,76,n=16)
    for s in sides:
        ring(gold,s*81,145,42,36,9,n=16)
        ball(sun,s*103,117,42,10)
        for j in range(6):
            ball(sun,(29+j*5)*s,109+j*10,4-j*3,6,10,4,n=6)
    tube(copper,-42,2,39,146,bev=3)
    tube(gold,-47,-41,34,146,bev=2)
    box(wine,0,146,-49,11,39,5,2)
    box(wine,-7,160,-49,16,10,5,2,.56,'Z')
    box(wine,0,128,-49,25,7,4,2)
    for s in sides:
        box(red,s*29,63,-54,24,26,4,1)
        box(white,s*29,63,-57,7,23,3)
    with part('barrel',(0,136,112)):
        tube(pack(gold),90,301,32,136,bev=5,n=16)
        for i in range(4):ring(copper,0,136,137+i*31,34,5)
        tube(gold,248,312,34,136,t=54,bev=5)
        ring(sun,0,136,307,52,5)
        tube(ink,309,314,41,136)
        tube(ember,312,315,19,136)
    box(gold,0,182,101,45,19,45,8)
    sight(106,188,241,sun)
    box(gold,0,172,241,14,39,19,4)
    for s in sides:
        for j in [0,1,2]:
            d=-22+j*62
            screw(53*s,54,d,6)
        ball(led,38*s,177,-31,9)
    for i in range(3):
        tube(gold,247+i*14,255+i*14,37+i*6,136,bev=2)
    sockets(315,136,209,(0,27,81))

def seeker(name):
    tank(red,85,126,242)
    tube(bone,-88,-67,74,126,bev=4)
    tube(ink,-90,-83,59,126,bev=2)
    with part('coin',(0,126,-96)):
        tube(steel,-107,-89,43,126,bev=3)
        box(iron,0,126,-109,14,64,16,4,a=-.55,axis='Z')
    # Wire gumball cage, wind-up coin slot and striped candy barrel.
    pole(gold,0,186,218,79,84,bev=6)
    with part('mag',(0,211,79)):
        for j in range(3):
            for i,(x,z) in enumerate(circle(7)):
                ball([pink,sky,lime,grape,gold,white,red][(i+j*3)%7],x*61,232+j*37,79+z*59,27,n=8)
        for a,b in circle(6):pole(steel,88*a,205,338,79+88*b,4,n=6)
        pole(red,0,325,352,79,99,73,bev=6)
        ball(gold,0,358,79,19)
    with part('barrel',(0,126,222)):
        tube(red,251,521,64,126,bev=6)
        flutes(285,66,126,5,38,bone)
        tube(ink,487,586,82,126,bev=7)
        tube(tier,521,547,84,126,bev=5)
        ring(red,0,126,575,78,10)
        ball(aqua,0,126,566,65,65,54)
    box(ink,0,185,-87,47,14,9,3)
    box(gold,0,185,-92,37,5,3,1)
    sockets(621,126,383,(0,68,304))

def scratch(name):
    # Spring loaded telescopic back scratcher mounted below the cuff.
    tube(ink,-127,88,59,0,bev=8,n=16)
    tube(pack(teal),-106,67,62,0,bev=6,n=16)
    for d in [-113,-18,52]:
        tube(copper,d,d+24,66,0,bev=4,n=16)
        tube(tier,d+6,d+16,67,0,n=16)
        for s in sides:screw(67*s,0,d+12,7)
    box(ink,0,-56,39,88,48,279,13)
    tube(gold,-76,191,22,-67,bev=4)
    for j in range(6):ring(steel,0,-67,85+j*17,26,5,n=14)
    with part('blade',(0,-67,180)):
        tube(blue,154,303,16,-67,bev=4)
        tube(gold,279,404,12,-67,bev=3)
        tube(red,372,415,19,-67,bev=3)
        box(pack(gold),0,-67,432,108,34,78,15)
        for j in range(-2,3):
            x=j*21
            d=488-4*abs(j)
            box(gold,x,-65,471,19,25,59,8)
            box(sun,x,-44,d,19,53,22,8,-.22)
            box(white,x,-29,d+10,14,18,8,3)
    with part('trigger',(0,55,4)):
        box(ink,0,62,6,54,24,67,9)
        pole(red,0,71,88,6,21,bev=3)
    # Ratchet, catch and thumb dial.
    for s in sides:
        for j in range(5):box(ink,59*s,5,-80+12*j,9,32,6,2,.22)
        rod(copper,(s*51,0,25),(s*72,0,25),22,bev=3)
        screw(s*72,0,25,11)
        box(steel,s*43,-56,43,9,16,204,4)
    ring(gold,0,0,-127,53,6,n=20)
    tube(iron,-132,-121,48,0,n=16)
    gauge(0,0,-150,37)
    for i in range(5):box(gold,0,-33,105+12*i,54,7,6,2)
    for s in sides:ring(gold,49*s,-57,-30,15,4,axis="X",n=10)
    sockets(509,-67,94,(0,0,153),(0,0,79))

def royal(name):
    grip(plum)
    tube(pack(grape),-128,676,37,72,bev=5)
    for d in [-118,-36,119,258,367,485,604]:
        tube(gold,d,d+32,43,72,bev=5)
        tube(tier,d+9,d+21,44,72)
    ball(gold,0,72,-121,48)
    ball(uv,0,72,-157,25)
    with part('barrel',(0,72,559)):
        tube(ink,516,671,47,72,t=85,n=16)
        tube(pack(wine),562,687,75,72,t=136,n=16,bev=7)
        for d,r in [(568,77),(608,97),(652,120),(682,137)]:
            ring(red,0,72,d,r,12,n=20)
        tube(plum,687,692,124,72,n=16)
        ball(uv,0,72,691,98,98,82,12)
        ring(gold,0,72,651,137,14,n=20)
        for i in range(8):
            with frame((0,72,633),i*pi/4,'Z'):
                rod(gold,(0,130,19),(0,156,-62),27,5,n=6)
                ball(sun,0,156,-62,13,n=8)
                ball(lilac,0,145,12,14,n=8)
    # Gold ferrules and amethyst set into the pommel.
    for a,b in circle(6):
        rod(gold,(a*42,72+b*42,-117),(a*23,72+b*23,-166),7,n=8)
        ball(sun,a*42,72+b*42,-117,9,n=7)
    for j in range(4):ring(copper,0,72,172+j*20,38,4,n=12)
    sockets(774,72,249,(0,72,346))

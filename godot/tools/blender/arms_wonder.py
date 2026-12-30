"""Cartoon faces look back at the player. Muzzle end doubles as a stage prop."""
from arms_oddities import *

def eye(x,y,d,r):
    ball(white,x,y,d,r,r,r*.69,n=12)
    ball(ink,x*.94,y-1,d-r*.55,r*.53,r*.57,r*.28)
    ball(white,x*.94-r*.15,y+r*.16,d-r*.8,r*.17,n=7)

def gust(name):
    grip(teal)
    ball(pack('72b844'),0,121,116,120,94,192,18)
    ball(lime,0,86,47,95,63,113,12)
    box(ink,0,52,27,75,27,137,9)
    for s in sides:
        ball(green,s*58,176,5,54)
        eye(s*51,182,-26,38)
        box(teal,57*s,219,-31,52,12,18,5,a=.36*s,axis='Z')
        for i in range(4):
            ball(lime,s*(111-i*i*2),132,88+i*31,14,15,11,n=8)
        ball(teal,s*104,80,211,39,48,51)
        for j in range(3):ball(green,s*(87+j*21),45,179,13,17,32)
    ball(plum,0,110,-64,52,30,15)
    ball(pink,0,98,-77,28,13,6)
    for s in sides:ball(teal,16*s,148,-69,5)
    tube(ink,218,403,52,116)
    with part('barrel',(0,116,264)):
        for i in range(10):
            tube(teal if i%2 else lime,251+i*35,289+i*35,55+i*6,116,bev=5,n=16)
        tube(tier,299,324,73,116,bev=4)
        ring(red,0,116,594,108,16,n=20)
        tube(ink,594,601,93,116,n=16)
        ring(green,0,116,601,62,7)
    sockets(602,116,254,(0,100,309))

def freezer(name):
    tank(sky,78,121,273)
    box(pack(navy),0,114,94,165,148,348,24)
    box(white,0,183,94,171,39,349,17)
    box(ink,0,130,-81,143,94,18,12)
    box(teal,0,129,-93,124,71,10,8)
    for i in range(5):box(led,-41+i*20,128,-99,13,12+i*10,7,3)
    for s in sides:
        for i in range(5):
            d=54+i*59
            pole(ice,s*85,175,105+14*(i%3),d,14,1,n=5)
        box(white,s*83,110,19,16,106,39,6)
        screw(s*91,135,19)
    sight(-30,203,216)
    with part('barrel',(0,121,230)):
        tube(aqua,268,624,47,121,t=25,n=6)
        for j in range(5):
            d=303+67*j
            ring(blue,0,121,d,65-j*3,12,n=12)
            for s in sides:
                x=s*(57-j*3)
                rod(ice if j%2 else led,(x,117,d),(1.4*x,214+j*8,d-66),29,1,n=5)
                rod(white,(x,120,d),(x,36,d-22),25,1,n=5)
        tube(white,576,619,50,121,bev=6,n=6)
        tube(led,618,633,39,121,n=6)
    for s in sides:
        for j in range(5):
            box(teal,83*s,78,73+j*30,5,34,14,2,.42)
        # Snowflake badge.
        rod(steel,(80*s,123,124),(90*s,123,124),33,n=12,bev=2)
        rod(navy,(89*s,123,124),(92*s,123,124),29,n=12)
        for i in range(3):box(white,s*94,123,124,4,52,6,a=i*pi/3)
        screw(s*83,100,228,6)
    sockets(633,121,224,(0,73,316))

def hole(name):
    tank(grape,95,136,237)
    for d in [-78,-53,176,198,224]:
        ring(steel,0,136,d,96,5,n=20)
    tube(steel,-86,-76,93,136,bev=4,n=20)
    tube(blue,-88,-84,78,136,n=20)
    ball(ink,0,166,-89,43,32,5)
    ring(gold,0,125,-96,27,9)
    tube(iron,-110,-86,12,145)
    for s in sides:
        rod(bone,(s*92,136,71),(s*100,136,71),60,bev=2,n=16)
        rod(ink,(s*97,136,71),(s*104,136,71),37,n=16)
        for j in range(3):
            with frame((s*105,136,71),j*tau/3):
                box(lilac,0,45,0,3,7,18,a=.2)
        chain(iron,[(s*77,111,180),(s*159,80,311),(s*151,98,539)],14)
        ball(uv,s*151,98,539,22)
    with part('spin',(0,136,427)):
        ball('090425',0,136,427,118,n=20)
        with frame((0,136,427),.48,'Y'):
            for r,c in [(123,uv),(141,gold),(154,lilac)]:
                ring(c,0,0,0,r,6,n=24)
            for a,b in circle(5):ball(uv,a*164,b*164,0,12,n=8)
    sockets(556,136,315,(0,66,248))

def bees(name):
    grip(oak)
    for i,c in enumerate([pack(honey),plum,gold,plum,gold,plum]):
        r=98+14*sin(i*.92)
        ball(c,0,117,66+i*52,r,r*.88,68,n=12)
    ball(gold,0,137,-7,98,89,72,n=14)
    for i,(a,b) in enumerate(circle(16)):
        ball(bone if i%2 else sun,92*a,137+81*b,-7,19,n=7)
    for s in sides:
        eye(s*35,148,-61,29)
        ball(teal,s*35,165,-78,31,14,14)
        ring(pink,s*36,147,-88,34,5)
        box(pink,73*s,168,-83,37,12,13,4,a=s*.69,axis='Z')
        ball(rose,61*s,114,-64,18,9,9)
        rod(plum,(s*36,195,0),(s*70,257,12),5)
        ball(pink,s*70,257,12,13)
        with part('wing_l' if s<0 else 'wing_r',(s*68,169,193)):
            with frame((s*70,177,175),s*.43,'Z'):
                ball(ice,s*102,0,0,119,11,49)
                ball(aqua,s*77,2,46,87,9,31)
                box(white,s*117,9,3,134,5,9)
    box(pink,0,144,-88,17,9,7,2)
    box(oak,0,100,-76,42,8,8,2)
    box(bone,0,91,-77,14,16,7,2)
    pole(gold,0,209,239,0,32,42,n=8)
    for a,b in circle(5):pole(sun,33*a,230,259,33*b,11,2,n=5)
    with part('barrel',(0,117,331)):
        tube(ink,310,473,51,117,n=6)
        tube(tier,370,402,64,117,n=6,bev=5)
        tube(gold,394,539,61,117,t=108,n=6,bev=6)
        tube(plum,530,542,90,117,n=6)
        for x,y in circle(6)+[(0,0)]:ring(honey,x*52,117+y*52,544,25,4,n=6,k=4)
    sockets(548,117,272,(0,105,379))

def shrink(name):
    tank(pink,84,128,224)
    tube(plum,-83,-76,78,128,bev=2)
    for s in sides:
        for j in sides:
            box(led,s*35,128+j*13,-86,12,46,6,a=-j*s*.73,axis='Z')
        ring(gold,85*s,145,73,29,8,axis='X')
        ball(red,s*85,145,73,14)
    with part('barrel',(0,128,203)):
        tube(teal,217,648,34,128,t=10,bev=4)
        for i in range(6):
            d=252+i*74;r=126-i*18
            ring(grape if i%2 else gold,0,128,d,r,11,n=16)
            for s in sides:
                ball(uv,r*s,128,d,15,n=8)
                rod(iron,(0,127,d),(r*s,128,d),6)
        tube(gold,612,662,21,128,t=14,bev=2)
        tube(led,658,666,9,128)
    sockets(667,128,279,(0,82,298))

def violet(name):
    tank(plum,62,99,194)
    gauge(-57,133,-94,32)
    tube(gold,-84,-73,52,99,bev=3)
    skull(0,99,-85,28)
    # Brass camping lantern. Chained pilot and copper return pipe.
    for h in [174,305]:
        pole(gold,0,h-15,h+15,59,76,bev=6)
    pole(copper,0,313,344,59,63,21,n=8,bev=5)
    ring(gold,0,350,59,22,5)
    for a,b in circle(6):pole(copper,a*65,187,298,59+b*65,6)
    with part('fire',(0,188,59)):
        ball(uv,0,223,59,42,42,43)
        rod(uv,(0,218,59),(18,292,54),40,1)
        rod(lilac,(-23,209,36),(-39,273,51),19,1)
    with part('barrel',(0,99,161)):
        tube(iron,182,610,31,99,bev=4)
        tube(copper,141,583,12,40,bev=3)
        for i in range(6):ring(copper,0,99,250+i*35,38,7)
        for d in [220,487]:box(gold,0,70,d,50,94,23,10)
        tube(gold,475,601,44,99,t=82,bev=5)
        tube(ink,597,608,66,99)
        for a,b in circle(8):tube(uv,606,614,9,99+44*b,44*a,n=6)
        ring(uv,0,99,612,24,7)
        ball(uv,0,45,578,17,11,27)
    sockets(615,99,383,(0,70,326))

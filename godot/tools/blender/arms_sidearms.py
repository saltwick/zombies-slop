"""Deliberately impractical sidearms and the break action wedding present."""
from arms_box import *

def big(name):
    grip(oak)
    box(cedar,0,51,62,53,36,201,9)
    box(pack(iron),0,99,-8,74,101,104,14)
    box(ink,0,93,-39,79,94,39,12)
    box(gold,0,148,71,43,22,210,6)
    with part('hammer',(0,101,-48)):
        box(blue,0,118,-72,23,59,19,6,.51)
        box(gold,0,136,-86,27,14,30,5)
    with part('cylinder',(0,94,87)):
        tube(pack(wine),28,151,65,94,n=18,bev=7)
        for d in [40,131]:tube(gold,d,d+9,66,94,n=18,bev=1)
        for x,y in circle(6):
            tube(copper,21,36,18,94+y*45,45*x,n=8)
            tube(gold,17,24,14,94+y*45,45*x,n=8)
            tube(ink,55,126,13,94+y*54,54*x,n=8,bev=3)
    box(iron,0,103,169,74,119,44,12)
    with part('barrel',(0,122,161)):
        muzzle(174,466,27,122)
        box(pack(iron),0,120,267,67,77,179,11)
        tube(copper,182,366,16,76,bev=4)
        for i in [192,328]:box(tier,0,118,i,70,89,14,9)
        for s in sides:
            box(copper,s*34,125,256,4,39,108,2)
            box(gold,s*37,125,256,3,30,95,1)
            for i in [-1,0,1]:
                box(wine,s*39,125,256+i*26,3,14,14,1,.785)
    for s in sides:
        rod(gold,(s*37,99,-2),(s*42,99,-2),29,n=12,bev=1)
        for j in range(5):
            with frame((s*43,99,-2),j*tau/5):
                plate(wine,0,3,[(-8,2),(0,24),(8,2)])
    sight(-27,157,312)
    # Horseshoe and studs inlaid under the hammer.
    ring(copper,0,89,-61,25,5)
    ring(gold,0,89,-63,20,4)
    for a,b in circle(8):tube(bone,-69,-64,3,89+22*b,22*a,n=6)
    for s in sides:
        screw(s*37,134,-30)
        with part('cylinder'):
            for j in range(5):
                tube(gold,58+j*12,64+j*12,4,133,49*s,n=8,bev=1)
    with part('barrel'):
        ring(steel,0,122,416,32,4)
        for s in sides:
            tube(gold,245,326,6,99,s*31,bev=2)
    with part('hammer'):
        for s in sides:screw(12*s,124,-73,6)
    box(copper,0,55,-36,49,19,33,6)
    sockets(467,122,174,(0,35,38))

def over(name):
    grip(navy);mag(0,iron,-.17)
    box(iron,0,61,96,82,44,290,12)
    with part('slide',(0,107,26)):
        casing(navy,92,80,-60,193,112,bone)
        sight(-31,154,158)
        for s in sides:
            for j in range(4):box(gold,47*s,110,11*j,6,39,5,a=.32)
    with part('barrel',(0,109,157)):
        muzzle(157,516,31,109,c=bone)
        box(pack(gold),0,110,293,93,93,223,18)
        box(ink,0,78,309,67,52,192,13)
        for s in sides:
            box(ink,47*s,109,292,4,46,182,2)
            # Exaggerated ruler in inches, all the way up the barrel.
            for j in range(17):
                box(bone,50*s,126,215+9*j,4,26 if j%4==0 else 13,4)
            screw(47*s,109,392)
        for i in range(7):box(ink,0,156,215+i*26,53,11,14,4)
        tube(tier,411,439,40,109,bev=5)
    with part('slide'):
        ring(gold,0,112,-70,30,3)
        for i in range(6):box(iron,0,154,10+i*20,48,9,12,3)
        for s in sides:
            tube(gold,-71,-64,5,89,27*s,n=8)
            tube(gold,-71,-64,5,136,27*s,n=8)
    with part('barrel'):
        for i in range(8):
            with frame((0,109,469),i*pi/4,'Z'):box(steel,0,31,0,14,6,29,2)
    sockets(517,109,171,(0,22,54))

def inlaws(name):
    grip(oak);stock(wine);wrap_stock(white)
    casing(wine,100,89,-69,134,86,bone)
    with part('barrel',(0,54,118)):
        for s in sides:
            x=s*35
            muzzle(111,552,26,93,x,red if s<0 else aqua)
            tube(pack(iron),128,299,33,93,x,bev=5)
            tube(tier,156,169,34,93,x)
            tube(gold,283,295,34,93,x)
        box(cedar,0,48,240,115,58,205,19)
        for i in range(5):
            box(oak,0,48,173+i*33,117,61,13,18)
        # Two wedding bands on a ribbon.
        for s in sides:
            chain(bone,[(s*48,61,129),(s*75,19,174),(s*64,7,166)],4)
            ring(gold,s*69,-7,165,28,5,axis='X')
            box(mint,s*69,-36,165,12,12,12,2,.74)
    with part('lever',(0,126,38)):box(gold,0,133,15,21,14,77,4)
    sight(-32,134,111,white)
    mark('muzzle2',(-35,93,553))
    for s in sides:
        tube(steel,-88,-75,16,95,24*s,bev=3)
        tube(gold,-90,-85,8,95,24*s,n=8)
        tube(oak,-91,-89,5,95,24*s,n=8)
    sockets(553,93,151,(0,52,253),x=35)

def dual(name):
    for s in sides:
        left=s<0
        c=pink if left else sky
        with frame((s*175,0,0)),part('left' if left else 'body'):
            grip(ink,c,'trigger_l' if left else 'trigger')
            box(c,0,56,76,73,31,225,8)
            with part('slide_l' if left else 'slide',(0,92,0)):
                box(pack(c),0,96,80,75,65,268,14)
                box(ink,0,93,-51,72,66,22,10)
                box(tier,0,96,148,77,68,25,11)
                sight(-21,130,172,c)
                # Broken hearts mirrored across the pair.
                for j in sides:
                    tube(c,-66,-60,10,97,j*9,n=8)
                    box(c,j*7,89,-63,19,18,5,2,.77,'Z')
                    for i in range(5):
                        box(ink,j*37,97,-28+i*16,4,33,8,a=.24)
                    stamp(j*38,93,97)
                box(ink,0,98,-67,4,19,4,a=.4*s,axis='Z')
                box(ink,0,85,-67,4,13,4,a=-.4*s,axis='Z')
            with part('slide_l' if left else 'slide'):
                for i in range(3):box(ink,0,128,28+i*19,48,9,11,3)
                for j in sides:
                    screw(j*38,95,171)
                    tube(gold,-65,-61,4,114,j*23,n=8)
            ring(c,0,96,283,31,4)
            for j in sides:screw(j*35,55,82,5)
            muzzle(208,307,23,96,c=c)
            tube(ink,109,226,19,62,bev=4)
            box(ink,0,-69,-14,51,22,75,9)
    mark('muzzle2',(-175,96,308))
    sockets(308,96,147,(-175,0,0),(175,0,0),175)

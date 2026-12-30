"""The cutlery drawer. Tool tip -Z, edge -Y and handle through origin.
The knives players can find are forged in arms_blades.py; the ones here are resting."""
from arms_classics import *
from arms_blades import FORGED
TOOLS='bowie huntsman flip gut falchion m9 butterfly karambit gold'.split()

def handle(c,trim=gold,fluted=True):
    box(ink,0,0,0,25,37,134,9)
    box(c,0,0,-3,32,41,114,11)
    for d in [-61,55]:
        box(trim,0,0,d,34,43,17,10)
        box(ink,0,0,d+6,35,44,4,9)
    for s in sides:
        for d in [-39,37]:screw(s*16,0,d,4)
        if fluted:
            for j in range(-2,3):
                box(ink,s*16,0,j*10,3,21,5,1,.23)
    ring(trim,0,0,-77,13,4,axis='X',n=12)

def blade_edge(rows,main=steel,edge=ice):
    # Four bevels running the full length of the tool.
    rings=[]
    for d,y,h,t in rows:
        rings.append([(x*t,y+v*h,d) for x,v in [(-.55,1),(-1,.77),(-1,-.31),(0,-1),(1,-.31),(1,.77),(.55,1)]])
    loft([white,main,edge,edge,main,white,steel]*(len(rings)-1)+[main,edge],rings)

def knife(name):
    if name in FORGED:
        FORGED[name]()
    elif name=='huntsman':
        handle(red)
        box(iron,0,0,96,18,22,95,6)
        # Pizza wheel.
        with part('spin',(0,0,148)):
            rod(ice,(-4,0,148),(4,0,148),78,bev=2,n=32)
            rod(steel,(-5,0,148),(5,0,148),68,bev=2,n=32)
            for a,b in circle(8):
                rod(blue,(-6,48*b,148+a*48),(6,48*b,148+a*48),10,n=8)
        for s in sides:
            box(ink,s*11,0,101,10,18,102,4)
            screw(s*16,0,148,12)
        box(gold,0,0,67,39,78,12,8)
    elif name=='flip':
        handle(teal)
        with part('fold',(0,0,55)):
            blade_edge([(54,0,13,4),(98,0,14,4),(202,0,7,3),(230,0,.8,1)],gold,sun)
            for s in sides:
                box(copper,4*s,2,126,2,3,79)
                box(mint,5*s,2,79,3,8,9,1,.78)
        for s in sides:
            box(bone,s*17,0,0,4,22,35,1)
            for j in sides:box(wine,s*20,4,j*8,3,2,20,a=-j*.49)
    elif name=='gut':
        handle(green,steel)
        plate(steel,0,17,[(52,-12),(57,17),(153,21),(168,14),(163,-17),(140,-7),(123,-28),(114,-14)])
        plate(white,0,19,[(110,20),(122,51),(152,50),(165,37),(142,41),(139,20)])
        for s in sides:
            rod(ink,(s*9,-4,104),(s*19,-4,104),22,bev=3)
            for a,b in circle(12):rod(blue,(9*s,b*21-4,104+a*21),(16*s,b*21-4,104+a*21),5,n=6)
            screw(19*s,-4,104,7)
        with part('lever',(0,0,137)):
            pole(ink,0,-68,-13,132,14,bev=3)
            pole(green,0,-74,-36,132,17,bev=4)
    else:
        handle(gold,sun)
        # A very large clipped toenail, complete with cuticle and gilt varnish.
        pole(rose,0,-24,23,74,27,bev=6)
        blade_edge([(62,0,19,11),(94,0,32,16),(141,-6,38,22),(173,-23,31,19),(192,-49,18,14),(195,-65,3,3)],gold,sun)
        for s in sides:
            ball(copper,16*s,-2,126,9,20,35)
            ball(sun,21*s,1,129,7,16,31)
            ball(white,26*s,6,138,3,4,14)
            box(grape,27*s,0,119,8,15,15,2,.78)
            box(lilac,31*s,0,119,3,8,8,1,.78)

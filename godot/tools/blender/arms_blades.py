"""The five knives people carry: real shapes, each with a finish of its own.

A blade is forged from stations (spine point, edge point): flat upper half, ground lower
half, bright edge. Patterns are thin inlays placed in blade space: u from guard to tip,
v from spine to edge, so they follow any curve and never hang over the side.
Tool tip -Z, edge -Y and handle through origin, like everything in the drawer.
"""
from arms_classics import *

FLAT=4.6            # half thickness of a blade
GRIND=.56           # where the flat ends and the bevel starts
BRASS='d99a35'

def mix(a,z,k):
    return ''.join('%02x'%round(int(a[i:i+2],16)*(1-k)+int(z[i:i+2],16)*k) for i in (0,2,4))

def ramp(colors,k):
    k=max(0,min(.9999,k))*(len(colors)-1)
    return mix(colors[int(k)],colors[int(k)+1],k%1)

def smooth(rows,n):
    """Catmull-Rom through the stations, n steps each."""
    out=[]
    for i in range(len(rows)-1):
        a,p,q,z=[rows[max(0,min(len(rows)-1,i+j))] for j in (-1,0,1,2)]
        for j in range(n):
            t=j/n
            out.append(tuple(.5*(2*y+(w-x)*t+(2*x-5*y+4*w-v)*t*t+(3*y-x-3*w+v)*t**3) for x,y,w,v in zip(a,p,q,z)))
    return out+[rows[-1]]

class Blade:
    """rows: (spine d, spine y, edge d, edge y). flat, bevel, edge: colour or fn(u)."""
    def __init__(self,rows,flat,bevel=steel,edge=white,back=iron,taper=.8,grind=GRIND):
        self.rows=rows;self.taper=taper;self.grind=grind
        ask=lambda c,u:c(u) if callable(c) else c
        rings=[];paint=[]
        for i,row in enumerate(rows):
            u=i/(len(rows)-1)
            side=[(0,.6),(.09,1),(grind,1),(.9,.32)]
            t=self.thick(u)
            right=[self.point(u,v,x*t) for v,x in side]
            left=[self.point(u,v,-x*t) for v,x in reversed(side)]
            rings.append(right+[self.point(u,1,0)]+left)
            if i:
                a=[ask(mix(ask(flat,u),white,.45),u),ask(flat,u),ask(bevel,u),ask(edge,u)]
                paint+=a+a[::-1]+[ask(back,u)]
        loft(paint+[ask(flat,0),ask(edge,1)],rings)
    def thick(self,u):
        return FLAT*(1 if u<self.taper else max(.16,1-(u-self.taper)/(1-self.taper)*.9))
    def at(self,u,v):
        k=max(0,min(1,u))*(len(self.rows)-1);i=min(int(k),len(self.rows)-2)
        a,b_,c,d=[p+(q-p)*(k-i) for p,q in zip(self.rows[i],self.rows[i+1])]
        return a+(c-a)*v,b_+(d-b_)*v
    def point(self,u,v,x):
        d,y=self.at(u,v)
        return x,y,d
    def patch(self,c,uv,proud=.45):
        plate(c,0,2*(FLAT+proud),[self.at(*p) for p in uv])
    def line(self,c,uv,w,proud=.8,loop=False,ends=True):
        """Ribbon through uv points, w wide in mm, sharp at both ends."""
        pts=[V(self.at(*p)) for p in uv];n=len(pts);rings=[]
        for i,p in enumerate(pts):
            q,r=(pts[i-1],pts[(i+1)%n]) if loop else (pts[max(0,i-1)],pts[min(n-1,i+1)])
            t=(r-q).normalized();k=w/2
            if not loop and ends:k*=max(.18,min(1,4*min(i,n-1-i)/(n-1)))
            a=p+V((-t.y,t.x))*k;z=p-V((-t.y,t.x))*k;x=FLAT+proud
            rings.append([(x,a.y,a.x),(x,z.y,z.x),(-x,z.y,z.x),(-x,a.y,a.x)])
        loft(c,rings,loop)

def grip_loft(c,rows,top=None):
    """Octagonal handle, rows of (d, y, w, h). The upper facets catch the light."""
    rings=[]
    for d,y,w,h in rows:
        a,z=w/2,h/2;k=min(a,z)*.56
        rings.append([(-a+k,y-z,d),(a-k,y-z,d),(a,y-z+k,d),(a,y+z-k,d),(a-k,y+z,d),(-a+k,y+z,d),(-a,y+z-k,d),(-a,y-z+k,d)])
    low=mix(c,ink,.3);top=top or mix(c,white,.22)
    loft([low,low,c,top,top,top,c,low]*(len(rings)-1)+[low,c],rings)

def pin(d,y,x,r=4,c=BRASS):
    for s in sides:
        rod(ink,(s*(x-3),y,d),(s*(x+.8),y,d),r+1.3,n=10)
        rod(c,(s*(x-2),y,d),(s*(x+2),y,d),r,n=10,bev=.8)

def bowie():
    # Clip point, brass cross guard, coffin handle in cherry wood. The temper line is the only ornament.
    grip_loft('8e3f2b',[(-74,0,30,43),(-66,0,33,48),(-30,0,32,40),(14,0,31,37),(50,0,30,39)])
    for s in sides:
        for y,a,z in [(8,-62,-14),(1,-50,30),(-8,-60,8),(9,4,44),(-6,20,46)]:
            box(oak,s*16.1,y*.8,(a+z)/2,1.6,1.8,z-a,a=(z%5-2)*.012)
    for d in (-52,-4,38):pin(d,0,16.2,4.4)
    grip_loft(BRASS,[(-83,0,24,36),(-79,0,34,49),(-72,0,34,49)],sun)
    box(BRASS,0,0,55,34,46,9,8);box(ink,0,0,49,33,43,4,7)
    plate(BRASS,0,17,[(52,-20),(52,-39),(57,-46),(64,-46),(64,-38),(61,-31),(61,31),(64,37),(64,44),(57,44),(52,37),(52,20)])
    for y in (-43,41):ball(sun,0,y,60,8,7,7,n=8)
    it=Blade([(58,13,58,-12),(72,14,72,-12),(76,15,76,-19),(104,16,104,-22),(136,17,136,-24),(166,17.5,166,-25),(181,17,181,-25),
        (192,12.5,191,-24),(204,9,203,-20.5),(217,7,215,-14),(228,6.6,226,-6),(237,7,235,1.5),(242,7.2,241,5.6)],
        'a9b8cd','dfeefa',white,'6d7a96',taper=.55)
    # Cloudy temper line, and a fuller under the spine.
    wave=[(.13+.62*i/36,.60+.055*sin(i*.95)+.03*sin(i*2.3)) for i in range(37)]
    it.line('f7fdff',wave,2.6,.4)
    it.line('5f6d8b',[(.17+.36*i/8,.24) for i in range(9)],5.4,.3)
    it.line('8493b0',[(.18+.34*i/8,.29) for i in range(9)],1.6,.6)

def falchion():
    # Broad chopper that gets wider towards the point, wheel pommel. Finish: dunes at sundown.
    grip_loft('2b1b33',[(-66,0,29,38),(-34,0,31,42),(4,0,30,38),(50,0,29,38)])
    for i in range(9):
        for s in sides:
            box(red if i%3==1 else wine,s*14.8,0,-56+i*12,3.4,34,5.4,2,a=.42*s)
        for y in sides:box(wine,0,y*19,-56+i*12+y*-5,20,3,5.4,1)
    rod(BRASS,(-15,0,-83),(15,0,-83),24,n=16,bev=4)
    for s in sides:
        rod(wine,(s*14,0,-83),(s*17,0,-83),15,n=16,bev=1)
        rod(sun,(s*16,0,-83),(s*19,0,-83),6,n=8,bev=1)
    plate(BRASS,0,20,[(50,-22),(47,-38),(53,-50),(63,-52),(59,-40),(63,-22),(63,22),(68,36),(62,45),(54,42),(56,34),(50,22)])
    box(sun,0,0,57,30,40,8,7)
    it=Blade(smooth([(60,13,60,-14),(84,13,84,-19),(116,13,115,-25),(150,13.5,150,-32),(184,14.5,185,-39),(206,15,210,-42),
        (222,9,232,-39),(238,5,249,-29),(256,4.5,262,-15),(271,7,273,-1),(279,10.5,279,8)],3),
        '5c1f45','ffd9a0','fff6e3','3d1a35',taper=.72,grind=.6)
    tones=['8c2447','c63a45','ee6a3c','ffa53f','ffd569']
    for j,c in enumerate(tones):
        a=.17+j*.082
        top=lambda u:a+.030*sin(u*17+j*1.9)+.014*sin(u*41+j)
        n=26;us=[.045+.80*i/n for i in range(n+1)]
        for i in range(n):
            it.patch(c,[(us[i],top(us[i])),(us[i+1],top(us[i+1])),(us[i+1],.6),(us[i],.6)],.18+.2*j)
    d,y=it.at(.66,.20)
    rod('ffe9a8',(-FLAT-1.4,y,d),(FLAT+1.4,y,d),6.2,n=16)

def m9():
    # Bayonet: muzzle ring, saw back, wire hole, ribbed grip and the latch. Finish: a walker's map.
    tube(ink,-66,52,17,0,n=14)
    for i in range(10):tube('2f3d6d' if i%2 else '26315a',-62+i*11.2,-53.5+i*11.2,18.8,0,n=14,bev=1.6)
    for s in sides:box('43558f',s*18,0,-6,3,11,96,1.4)
    box(iron,0,0,-73,32,44,17,8);box(steel,0,0,-83,26,36,7,6)
    for y in sides:box(steel,0,y*21,-74,13,8,13,2)
    pin(-73,0,16,5,ice)
    box(iron,0,2,57,29,70,10,6);box(steel,0,2,62,24,62,4,5)
    ring(steel,0,45,58,13.5,5,n=16,k=8)
    ring(ink,0,45,58,9.6,1.6,n=16)
    plate(steel,0,14,[(52,-28),(52,-41),(60,-45),(66,-41),(62,-28)])
    it=Blade([(60,14,60,-14),(76,15,76,-19),(100,15,100,-20),(124,15,124,-20.5),(148,15,148,-21),(172,15,172,-21),(190,15,190,-21),
        (199,11,199,-20.5),(211,7,211,-18.5),(224,4,224,-14.5),(236,2,236,-9.5),(246,.8,246,-4),(251,.5,251,-1.4)],
        '1d3a63','c4d6ea',white,'16284a',taper=.6,grind=.62)
    for i in range(9):
        d=82+i*9.6
        plate(steel,0,6.6,[(d,13),(d+1.6,20.4),(d+4,20.4),(d+8.6,13)])
    # Two hills in contour lines, and the path between them.
    for cu,k in [(.205,1),(.45,1.12)]:
        for j,r in enumerate([1,.70,.38]):
            c=['2f8f9b','49c9bd','c9fff0'][j]
            loop=[(cu+.088*k*r*a*(1+.09*sin(2*atan(a,z)+cu*9)),.34+.235*r*z*(1+.07*cos(3*atan(a,z)+cu*20))) for a,z in circle(22)]
            it.line(c,loop,1.5,.35+.12*j,loop=True)
    for i in range(9):
        u=.10+i*.052
        it.line(sun if i<8 else red,[(u,.35+.17*sin(u*13)),(u+.030,.35+.17*sin((u+.03)*13))],2.3,1.0,ends=False)
    d,y=it.at(.60,.42)
    rod(BRASS,(-FLAT-1,y,d),(FLAT+1,y,d),6.6,n=14);rod('101021',(-FLAT-1.7,y,d),(FLAT+1.7,y,d),4.3,n=12)

def atan(a,z):
    from math import atan2
    return atan2(z,a)

def butterfly():
    # Balisong: two channel handles on two pins, the blade folds away between them. Finish: a wing in stained glass.
    with part('blade'):
        box('55497d',0,0,55,10,33,23,5)
        it=Blade([(62,13.5,62,-13.5),(70,14,70,-15.5),(92,14,92,-16),(114,14,114,-16),(136,14,136,-16),(150,13,150,-16),(162,10.5,162,-14.6),
            (173,7.5,173,-11.6),(182,4,182,-7.4),(188,1.4,188,-3.4),(191,-.2,191,-1.4)],
            '351a5c',lambda u:ramp(['cdbcff','ffc4e4','ffe6b0'],u),white,'24123f',taper=.6,grind=.68)
        tones=['5b3fd0','8a48e0','c84fd8','ff5fa8','ff8f6b','ffc94d']
        for i in range(8):
            u=.045+i*.082
            # Slanted cells in two rows, dark lead between them.
            it.patch(ramp(tones,i/7),[(u+.012,.13),(u+.074,.13),(u+.090,.24),(u+.082,.35),(u+.030,.35),(u+.008,.24)],.5)
            it.patch(ramp(tones,(i+1.3)/8.3),[(u+.030,.41),(u+.084,.41),(u+.098,.52),(u+.082,.63),(u+.038,.63),(u+.024,.52)],.5)
            d,y=it.at(u+.045,.245);rod('fff1c9',(-FLAT-1,y,d),(FLAT+1,y,d),1.7,n=8)
        for y in sides:rod(BRASS,(-8,y*11,53),(8,y*11,53),6.5,n=12)
    for j in sides:
        with part('safe' if j<0 else 'bite',(0,11*j,53)):
            for s in sides:
                box('3a2468' if j<0 else '4a2d86',s*10.8,12*j,-12,6.4,20.5,148,6)
                box(lilac,s*13.4,12*j,-14,2,15.5,128,4)
                box('5a3a9c',s*14.0,12*j,-14,2,12.4,124,3)
                for i in range(6):
                    d=36-i*20
                    rod(BRASS,(s*12,12*j,d),(s*15.6,12*j,d),6.4-(i%2)*1.5,n=12)
                    rod('120e22',(s*12,12*j,d),(s*16.2,12*j,d),4.4-(i%2)*1.5,n=10)
                rod(BRASS,(s*12,11*j,53),(s*17,11*j,53),6.2,n=12,bev=1.2)
                box(BRASS,s*10.8,12*j,-82,7.6,21.5,9,6)
            box('241642',0,4.0*j,-14,16,3.6,138,1)          # web of the channel, open to the outside
            if j>0:                                          # latch
                box(BRASS,0,12*j,-88,9,8,14,3)
                box(sun,0,1,-94,11,30,6,3)

def karambit():
    # A hawk's claw with a ring for the finger. Finish: green jade, cracked once and mended with gold.
    grip_loft('173f3a',[(-62,-2,27,33),(-40,1,30,38),(-6,3,31,41),(28,2,30,38),(54,0,29,36)],'3d8f78')
    for s in sides:
        for d,y in [(-46,0),(-28,2),(-10,3),(8,3),(26,2)]:box('0f2b2b',s*15.2,y,d,2,25,4.5,1,a=.30)
        box(BRASS,s*15.4,2,-9,1.6,3,92,.6)
    pin(42,1,15,4.6);pin(-55,-1,13.6,3.6)
    ring(BRASS,0,0,-80,18,6,axis='X',n=20,k=8)
    ring(sun,0,0,-80,18,6.5,axis='X',n=20,k=4)
    box(BRASS,0,0,57,31,39,7,8);box(sun,0,0,62,26,34,4,7)
    rows=[];n=22;R=84
    for i in range(n+1):
        k=i/n;a=k*1.62
        w=(33+9*sin(min(1,k*2.6)*pi*.5))*(1-k**2.1)+1.5
        cd,cy=60+R*sin(a),-R*(1-cos(a));o=(sin(a),cos(a))
        rows.append((cd+o[0]*w*.5,cy+o[1]*w*.5,cd-o[0]*w*.5,cy-o[1]*w*.5))
    it=Blade(rows,lambda u:ramp(['1c7a5c','2a9c70','49bd84','8fe0ae'],u*1.05),lambda u:ramp(['b9f0d2','e2ffee'],u),white,'10473c',taper=.7,grind=.58)
    # Lighter veins in the stone, then the gold seams.
    for uv,c,w in [([(.06,.22),(.16,.30),(.27,.24),(.38,.33)],'63d39b',3.4),([(.30,.46),(.42,.42),(.54,.49),(.66,.42)],'2f8a68',3.2),([(.44,.18),(.55,.26),(.68,.21)],'a7f0c4',2.6)]:
        it.line(c,smooth(uv,4),w,.3)
    for uv,w in [([(.03,.50),(.10,.40),(.15,.46),(.23,.33),(.31,.38),(.38,.24),(.47,.33),(.54,.28),(.63,.38),(.73,.33)],2.3),
                 ([(.10,.40),(.12,.26),(.17,.14)],1.7),([(.23,.33),(.25,.46),(.30,.55)],1.7),([(.38,.24),(.40,.15),(.44,.12)],1.6),([(.47,.33),(.50,.44),(.56,.54)],1.7),([(.63,.38),(.65,.48),(.69,.53)],1.5)]:
        it.line('ffc843',uv,w,.9)
    for u,v in [(.10,.40),(.23,.33),(.47,.33)]:
        d,y=it.at(u,v);rod(sun,(-FLAT-1.4,y,d),(FLAT+1.4,y,d),2.4,n=8)

FORGED={'bowie':bowie,'falchion':falchion,'m9':m9,'butterfly':butterfly,'karambit':karambit}

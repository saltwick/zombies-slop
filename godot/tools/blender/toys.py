"""Creatures and props of the special weapons (client/toys). From godot/:
blender -b --factory-startup -P tools/blender/toys.py [-- name ...]
Shares the shape helpers of props.py. Metres, y up, models face +Z. Moving parts are separate nodes with
their joint as origin, so the client can animate them by turning nodes.
"""
import sys
from pathlib import Path
wanted=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
kit=Path(__file__).resolve().with_name('props.py')
sys.argv=['blender','--','none'] # helpers only, build no props
__file__=str(kit)
exec(compile(kit.read_text(),str(kit),'exec'))
dest=root/'assets/models/toys'
dest.mkdir(exist_ok=True,parents=True)
shots=root/'.shots/toys'
shots.mkdir(exist_ok=True,parents=True)
slate='7d93bd'; deep='56689a'; belly='c9d3e6'; fur='f6e6c8'; rust='c9743c'; dust='b3a6c6'; lint='8d7fa6'; skin='8fbf9c'
def egg(c,x,y,z,rx,ry,rz,n=12,m=7,a=None):
    R=a or M.Identity(3)
    rings=[]
    for j in range(m+1):
        t=-pi/2+pi*(.06+.88*j/m)
        rings.append([V((x,y,z))+R@V((rx*cos(t)*cos(i*tau/n),ry*sin(t),-rz*cos(t)*sin(i*tau/n))) for i in range(n)])
    loft(c,rings)
def spine(c,sections,n=12):
    """Body along z: (z, centre y, half width, half height)."""
    loft(c,[[V((w*cos(i*tau/n),y+h*sin(i*tau/n),z)) for i in range(n)] for z,y,w,h in sections])
def hoop(c,p,normal,r,w,n=16):
    q=V(normal).normalized().to_track_quat('Z','Y').to_matrix()
    ring(c,*p,r,w,w,n,q)
def eye(x,y,z,r,look=(0,0),lid=slate,shut=.3):
    egg(white,x,y,z,r,r*1.08,r*.7,10,6)
    egg(ink,x+look[0]*r,y+look[1]*r,z+r*.5,r*.5,r*.56,r*.3,8,5)
    egg(glow(white),x+look[0]*r+r*.18,y+look[1]*r+r*.24,z+r*.77,r*.13,r*.13,r*.08,6,4)
    if shut:B(lid,x,y+r*(1.1-shut),z+r*.16,r*2.3,r*.5,r*1.6,r*.16,tilt(.2))

def gary():
    start(mint)
    # One loaf of manatee: no neck, no plan.
    spine(slate,[(-2.5,1.32,.34,.26),(-2.1,1.3,.6,.47),(-1.3,1.25,1.05,.86),(-.3,1.2,1.3,1.1),(.7,1.2,1.27,1.07),(1.4,1.24,1.02,.86),(1.9,1.3,.8,.68),(2.1,1.3,.62,.5)],14)
    spine(belly,[(-1.7,.86,.4,.3),(-.9,.62,.78,.42),(.2,.5,.94,.44),(1.1,.66,.78,.42),(1.6,.86,.5,.34)],12)
    for s in S: # muzzle pads with whiskers
        egg(belly,s*.32,1.1,2.14,.42,.36,.36,10,6)
        Z(ink,s*.13,1.4,2.44,.055,.08,n=7)
        for i in range(3):rod(ink,(s*(.42+.1*i),1.12-.09*i,2.4),(s*(.98+.05*i),1.2-.21*i,2.52),.016,.006,4)
        eye(s*.66,1.68,1.66,.23,(-s*.12,-.02),deep,.34)
        for i in range(3):egg(deep,s*(.92-.18*i),1.95+.09*i,-.5-.5*i,.17,.05,.22,7,4)
    B(plum,0,.86,2.36,.46,.07,.1,.03)
    # Straw gardening hat
    lathe(pine,0,1.24,[(2.08,.98),(2.14,1.0),(2.18,.62)],14)
    lathe(oak,0,1.24,[(2.16,.62),(2.5,.58),(2.62,.4)],12)
    rim(teal,0,2.25,1.24,.645,.06,.15,12)
    for i in range(5):egg(pink,.5*cos(i*tau/5)*.28+.42,2.3+.5*sin(i*tau/5)*.28,1.79,.075,.075,.04,6,4)
    egg(gold,.42,2.3,1.82,.06,.06,.05,6,4)
    # The hose, wound around his middle
    for i in range(4):
        z=-.62+i*.19
        loft(jade if i%2 else moss,[[V((1.4*cos(a+0)*k,1.2+1.2*sin(a)*k,z+w)) for a in [j*tau/18 for j in range(18)]] for k,w in [(.94,-.09),(1.0,-.05),(1.0,.05),(.94,.09)]])
    part('hose',(0,.72,2.05))
    path(jade,[(.95,.5,-.1),(1.02,.2,.7),(.62,.08,1.5),(0,.5,2.0)],.09,7)
    rod(brass,(0,.46,1.95),(0,.6,2.62),.12,.09,8); rod(gold,(0,.6,2.6),(0,.66,2.9),.15,.19,8)
    rod(glow(mint),(0,.655,2.88),(0,.665,2.93),.12,.12,8)
    for s,name in [(1,'fin_l'),(-1,'fin_r')]:
        part(name,(s*1.06,.78,.9))
        spine_pts=[(.98,.82,.86,.3,.17),(1.35,.6,1.1,.34,.13),(1.7,.42,1.36,.28,.09),(1.86,.36,1.5,.14,.05)]
        loft(deep,[[V((s*x+w*.3*cos(i*tau/9)*s,y+h*sin(i*tau/9),z+w*cos(i*tau/9))) for i in range(9)] for x,y,z,w,h in spine_pts])
    part('tail',(0,1.32,-2.4))
    loft(deep,[[V((w*cos(i*tau/14),1.32+h*sin(i*tau/14),z)) for i in range(14)] for z,w,h in [(-2.3,.36,.24),(-2.75,.72,.14),(-3.3,1.1,.1),(-3.75,.92,.08),(-3.95,.45,.05)]])
    save('gary')

def landlord():
    start(amber)
    # He is the building: a brick tenement in a bow tie. Rises out of the floor, so the base is plain.
    con='b9ab97'; brick='9b4f45'; trim='d9c9a8'; lit='ffc95a'
    B(con,0,2.4,0,4.0,4.8,2.3,.22); B('8a7c6b',0,.3,0,4.5,.6,2.7,.1)
    for y in (1.3,2.5,3.7):B(trim,0,y-.55,.02,4.25,.15,2.5,.04)
    for r in range(3):
        for c in range(4):
            x=-1.44+c*.96; y=1.3+r*1.2; on=(r*3+c*5)%4
            if r==2 and c in (1,2):continue
            B('4b4038',x,y,1.16,.74,.86,.12,.05)
            B(glow(lit) if on else navy,x,y,1.21,.58,.7,.08,.03)
            B('4b4038',x,y,1.255,.06,.7,.04); B('4b4038',x,y,1.255,.58,.06,.04)
            if (r+c)%3==0:
                B(brick,x,y-.48,1.42,.78,.2,.36,.05)
                for i in S:egg(jade,x+i*.18,y-.32,1.42,.17,.15,.15,7,4)
                egg(pink,x+.02,y-.24,1.5,.09,.09,.08,6,4)
    # shirt front, bow tie, rent book pocket
    profile(ivory,0,3.9,1.2,[(-.62,.95),(.62,.95),(.2,-.95),(-.2,-.95)],.16)
    for s in S:profile(violet,s*.34,4.62,1.36,[(-s*.3,.08),(s*.34,.3),(s*.34,-.3),(-s*.3,-.08)],.2)
    B(plum,0,4.62,1.4,.26,.26,.24,.08)
    B(wood,0,.62,1.32,.95,1.25,.14,.06); B(gold,0,.62,1.4,.72,1.0,.03,.05); B(wood,0,.62,1.42,.66,.94,.03,.05); Z(gold,.24,.6,1.46,.07,.08)
    part('head',(0,4.85,0))
    B(brick,0,5.95,0,2.7,2.1,2.0,.24); B(trim,0,7.05,0,3.05,.26,2.35,.09); B(trim,0,4.98,0,2.95,.22,2.25,.08)
    for i in range(5):
        for r in range(3):
            if (i+r)%2:
                for s in S:B('b4655a',s*1.36,5.4+r*.5,-.75+i*.38,.06,.2,.3,.03)
    for s in S:
        B('3a1d16',s*.62,6.2,1.0,.92,.74,.14,.1); B(glow(lit),s*.62,6.17,1.07,.76,.56,.08,.08)
        B(ink,s*.54,6.1,1.12,.26,.32,.06,.06)
        B(jade,s*.66,6.66,1.22,1.12,.17,.62,.05,M.Rotation(s*.3,3,'Z')@tilt(.35)) # awning eyebrows
        for i in range(3):B(ivory,s*(.3+i*.34),6.62+s*0+i*.1,1.4,.12,.05,.4,.01,M.Rotation(s*.3,3,'Z')@tilt(.35))
    B('6b2f22',0,5.86,1.16,.42,.5,.46,.12)
    # moustache of drainpipe and a mouth like a letter slot
    path(tin,[(-1.05,5.62,1.12),(-.62,5.46,1.24),(-.1,5.6,1.3)],.12,7); path(tin,[(1.05,5.62,1.12),(.62,5.46,1.24),(.1,5.6,1.3)],.12,7)
    # top hat: a water tank
    lathe(oak,.1,-.1,[(7.15,.95),(8.05,.9)],12)
    for y in (7.35,7.85):rim(iron,.1,y,-.1,.97,.07,.1,12)
    lathe(iron,.1,-.1,[(8.05,1.02),(8.45,.3),(8.6,.08)],12)
    B(brick,-1.05,7.6,.2,.46,1.0,.46,.06); B(trim,-1.05,8.12,.2,.6,.14,.6,.04)
    part('jaw',(0,5.35,.6)); B('2a1210',0,5.22,1.0,1.7,.44,.2,.08); B(brick,0,5.03,1.02,1.9,.2,.34,.07)
    for i in range(6):B(ivory,-.65+i*.26,5.23+(i%2)*.05,1.11,.19,.27,.1,.04)
    for s,name in [(1,'arm_l'),(-1,'arm_r')]:
        x=s*2.6
        part(name,(x,4.3,0))
        egg('8a7c6b',x,4.3,0,.78,.78,.78,10,7)
        B(brick,x,3.2,.05,.96,1.7,.96,.14); B(trim,x,2.38,.05,1.16,.2,1.16,.07)
        B(con,x,1.55,.2,1.02,1.5,1.02,.14,tilt(-.18)); B(ivory,x,.9,.34,1.16,.24,1.16,.08)
        B('e3b18f',x,.42,.46,1.35,.85,1.1,.24)
        for i in range(4):B('e3b18f',x-.48+i*.32,.04,.72,.3,.5,.72,.12)
        B('e3b18f',x-s*.78,.4,.66,.36,.5,.5,.12)
        B(glow(lit),x+s*.47,3.25,.05,.08,.6,.44,.03)
        if s<0: # his keys
            hoop(gold,(x-.1,.05,1.25),(1,0,0),.4,.08,12)
            for i in range(3):
                B(gold if i%2 else tin,x-.1+.13*(i-1),-.55,1.25+.16*(i-1),.07,.7,.16,.02); B(gold if i%2 else tin,x-.1+.13*(i-1),-.84,1.36+.16*(i-1),.07,.12,.16)
    save('landlord')

def mothilda():
    start(gold)
    egg(rust,0,.36,-.03,.2,.36,.19,10,7)
    for i in range(3):rim(wood,0,.2+i*.15,-.03,.2-abs(i-1)*-.006,.035,.05,10)
    egg(fur,0,.82,0,.27,.27,.24,10,7)
    for i in range(9):egg(ivory,sin(i*tau/9)*.21,1.0,cos(i*tau/9)*.18,.105,.09,.1,6,4)
    egg(fur,0,1.24,.02,.23,.22,.21,11,7)
    for s in S:
        egg(ink,s*.105,1.26,.18,.09,.105,.07,9,6); egg(glow(gold),s*.12,1.3,.245,.034,.034,.02,6,4)
        B(plum,s*.1,1.37,.19,.18,.045,.09,.015,-s*.1) # eye shadow and lashes
        for i in range(3):rod(ink,(s*(.14+.03*i),1.37,.22),(s*(.19+.045*i),1.44-.02*i,.27),.012,.006,4)
        path(wood,[(s*.08,1.42,.05),(s*.2,1.6,.09),(s*.36,1.66,.12)],.018,5)
        for i in range(4):rod(rust,(s*(.16+.055*i),1.55+.03*i,.09),(s*(.12+.06*i),1.66+.03*i,.1),.014,.006,4)
        path(fur,[(s*.24,.86,.05),(s*.31,.74,.2),(s*.22,.7,.33)],.045,6)
    B(wine,0,1.12,.215,.11,.05,.05,.015)
    for i in range(8):egg(mint if i%2 else sky,sin(i*.7-2.45)*.19,1.02-.03*cos((i-3.5)*.8),.12+cos(i*.7-2.45)*.13,.035,.035,.03,6,4)
    lathe(glow(gold),0,-.01,[(1.4,.36),(1.7,.2)],12); rim(brass,0,1.41,-.01,.375,.03,.05,12); rim(brass,0,1.7,-.01,.215,.03,.05,12)
    for i in range(12):rod(violet,(.355*sin(i*tau/12),1.4,.355*cos(i*tau/12)-.01),(.355*sin(i*tau/12),1.31,.355*cos(i*tau/12)-.01),.02,.012,4)
    # her handbag lamp
    rod(brass,(.22,.7,.33),(.22,.5,.36),.015); lathe(glow(lemon),.22,.36,[(.28,.08),(.38,.12),(.48,.06)],8); rim(brass,.22,.27,.36,.1,.03,.05,8)
    for s,name in [(1,'wing_l'),(-1,'wing_r')]:
        part(name,(s*.1,.9,-.14))
        def w(c,pts,z,d):profile(c,s*.1,.9,-.16+z,[(s*x,y) for x,y in pts],d)
        w(wood,[(0,-.04),(0,.12),(.36,.72),(.8,1.0),(1.24,.92),(1.3,.5),(1.05,.12),(.6,-.06)],0,.035)
        w(rust,[(.06,.02),(.4,.64),(.8,.9),(1.14,.83),(1.19,.5),(.98,.18),(.58,.02)],0,.05)
        w(wood,[(0,.02),(.62,-.04),(.94,-.3),(.86,-.72),(.52,-.86),(.24,-.5)],-.02,.035)
        w(gold,[(.08,-.04),(.6,-.1),(.84,-.32),(.78,-.64),(.54,-.76),(.3,-.46)],-.02,.05)
        for x,y,r,z in [(.82,.55,.21,0),(.57,-.4,.15,-.02)]:
            for k,c in [(1,ivory),(.72,teal),(.4,ink)]:Z(c,s*(.1+x),.9+y,-.16+z,r*k,.06+.02*(1-k),n=10)
        for i in range(4):Z(ivory,s*(.36+.2*i),.9+.72+.07*min(i,2)+.05*(i==2)-.12*(i==0)-.03,-.16,.045,.06,n=7)
    save('mothilda')

def kettle():
    start(aqua)
    copper='cf7440'; dark='8e4630'
    egg(copper,0,.62,0,.6,.52,.64,14,8); rim(dark,0,.66,0,.63,.07,.1,14); lathe(dark,0,0,[(1.08,.38),(1.16,.34),(1.2,.12)],12); egg(gold,0,1.25,0,.09,.09,.09,8,5)
    path(ink,[(0,1.02,-.46),(0,1.42,-.36),(0,1.58,0),(0,1.42,.34)],.055,7)
    for s in S:
        egg(ivory,s*.52,.58,.1,.12,.16,.2,8,5); egg(teal,s*.6,.58,.1,.07,.1,.13,7,4)
        for z in (.3,-.32):lathe(dark,s*.32,z,[(0,.05),(.12,.11),(.26,.13)],7)
    path(copper,[(0,.78,.5),(0,1.02,.8),(0,1.24,.96)],.17,9)
    part('head',(0,1.3,1.0))
    egg(copper,0,1.36,1.08,.29,.26,.32,11,7); rod(dark,(0,1.31,1.3),(0,1.33,1.66),.19,.14,10); rod(gold,(0,1.33,1.62),(0,1.335,1.7),.17,.17,10); rod(ink,(0,1.334,1.68),(0,1.336,1.71),.12,.12,10)
    for s in S:
        eye(s*.18,1.5,1.24,.11,(-s*.12,-.05),dark,.45)
        path(ivory,[(s*.17,1.58,1.02),(s*.27,1.78,.9),(s*.25,1.98,.72)],.05,6)
        rod(gold,(s*.14,1.27,1.56),(s*.5,1.16,1.5),.02,.008,5); rod(gold,(s*.5,1.16,1.5),(s*.66,1.3,1.36),.012,.005,5)
    # a tail of stacked teacups, one node each so it can wave
    cups=[ivory,'6fb7c9',ivory,'e58fb0',ivory]
    for i,c in enumerate(cups):
        z=-.56-i*.33; r=.27-i*.033
        part('tail%d'%(i+1),(0,.66,z+.14))
        rod(c,(0,.66,z+.13),(0,.66,z-.2),r,r*.62,10); rod(gold,(0,.66,z+.14),(0,.66,z+.1),r*1.08,r*1.08,10)
        hoop(c,(r*1.05,.66,z),(0,1,0),r*.55,r*.2,8)
    rod(dark,(0,.66,-2.1),(0,.66,-2.42),.14,.02,6)
    for s,name in [(1,'wing_l'),(-1,'wing_r')]:
        part(name,(s*.46,.98,.05)) # tea towels
        for a in range(4):
            for b in range(4):
                x=.46+a*.32; z=.42-b*.27-a*.05
                B('e8eef0' if (a+b)%2 else 'd0577f',s*(x+.16),.99+.015*(b%2),z-.13,.33,.035,.28,.01)
        rod(dark,(s*.4,.98,.45),(s*1.8,1.0,.3),.045,.03,6)
    save('kettle')

def bunny():
    start(gold)
    egg(dust,0,.22,0,.21,.2,.2,8,5)
    for i in range(11):
        a=i*2.4
        egg(lint if i%2 else 'cdc3dc',sin(a)*.17,.1+(i%4)*.085,cos(a)*.15-.04,.1,.09,.1,6,4)
    for s in S:
        B(dust,s*.1,.52,-.03,.1,.34,.07,.035,-s*.24); B(pink,s*.1,.51,.01,.055,.25,.03,.02,-s*.24)
        egg(white,s*.09,.3,.15,.075,.085,.05,8,5); egg(ink,s*.075,.295,.195,.038,.048,.02,7,4)
        B(ink,s*.1,.4,.17,.12,.03,.04,.01,s*.35)
        B(white,s*.026,.17,.205,.045,.08,.03,.01); egg(lint,s*.12,.04,.1,.08,.05,.13,6,4)
    egg(pink,0,.235,.2,.035,.026,.025,6,4)
    egg('e8e0f0',0,.2,-.24,.09,.09,.08,7,4)
    rod(wood,(0,.4,-.1),(.02,.56,-.17),.016,.012,5); egg(glow(gold),.02,.59,-.18,.04,.05,.04,6,4)
    save('bunny')

def clamp():
    start(violet)
    # Jaws around the shins, lock box in front, ticket on a stick.
    ring(tin,0,.2,0,.46,.13,.17,10,tilt(pi/2))
    for i in range(10):
        if i%2:
            a=(i+.5)*tau/10
            B(violet,cos(a)*.4,.2,sin(a)*.4,.17,.2,.2,.03,yaw(-a))
    B(iron,0,.27,.47,.44,.46,.16,.08); B(violet,0,.27,.555,.34,.36,.04,.06); B(white,0,.27,.58,.09,.24,.02,.03); B(white,.055,.335,.58,.13,.11,.02,.04)
    hoop(tin,(0,.55,.47),(0,0,1),.13,.05,10)
    rod(tin,(.3,.3,.4),(.42,.92,.36),.022); B(ivory,.44,1.0,.37,.3,.36,.03,.03,-.14); B(violet,.45,1.09,.39,.22,.07,.02,.01,-.14)
    for i in range(3):B(stone,.435,.985-i*.055,.39,.2-.04*i,.022,.02,0,-.14)
    save('clamp')

def pal():
    start(mint)
    # Yesterday's zombie in a hospital gown, arms out because he wants a hug.
    lathe('b9dcd8',0,0,[(.6,.3),(.95,.24),(1.32,.24),(1.4,.12)],10)
    for i in range(5):
        a=i*tau/5
        B(teal,.265*sin(a),.78+.12*(i%2),.265*cos(a),.07,.07,.03,.02,yaw(a))
    egg(skin,0,1.6,.02,.2,.22,.2,10,7)
    B(white,0,1.74,.02,.42,.1,.42,.04); B(white,0,1.86,.07,.28,.2,.12,.05); B(glow(mint),0,1.87,.14,.14,.045,.03); B(glow(mint),0,1.87,.14,.045,.14,.03)
    for s in S:
        egg(white,s*.08,1.62,.18,.06,.065,.04,8,5); egg(ink,s*.075,1.61,.215,.026,.03,.015,6,4)
        path(navy,[(s*.12,1.42,.15),(s*.1,1.2,.24),(0,1.08,.25)],.018,5)
    Z(tin,0,1.06,.26,.06,.04); B(ink,0,1.48,.19,.16,.035,.03,.01); B(white,.04,1.49,.2,.04,.04,.02)
    for s,name in [(1,'arm_l'),(-1,'arm_r')]:
        part(name,(s*.28,1.3,0)); B('b9dcd8',s*.29,1.3,.1,.16,.16,.3,.05); B(skin,s*.29,1.29,.36,.11,.11,.32,.03); egg(skin,s*.29,1.29,.57,.09,.08,.1,7,5)
    for s,name in [(1,'leg_l'),(-1,'leg_r')]:
        part(name,(s*.12,.62,0)); B(skin,s*.12,.34,0,.13,.56,.13,.04); B(pink,s*.12,.055,.05,.18,.11,.3,.04); egg(white,s*.12,.13,.14,.06,.05,.05,6,4)
    save('pal')

def wallet():
    start(mint)
    B(oak,0,.42,0,1.2,.8,.3,.12); B(wood,0,.42,-.02,1.28,.88,.22,.13); B(oak,0,.8,.05,1.24,.28,.34,.09)
    Z(gold,0,.68,.25,.08,.07)
    for i in range(9):B(pine,-.5+i*.125,.08,.16,.07,.022,.02)
    for s in S:
        egg(white,s*.26,.5,.16,.14,.16,.08,9,6); egg(ink,s*.23,.46,.225,.06,.075,.03,7,5); B(wood,s*.27,.68,.2,.3,.06,.08,.02,-s*.32)
        B(plum,s*.09,.22,.16,.2,.045,.04,.015,-s*.35)
        B(ivory,s*.3,1.08,-.02,.36,.52,.03,.04,-s*.2); B(teal,s*.3,1.08,0,.27,.41,.03,.03,-s*.2)
    egg(glow(sky),.37,.32,.2,.04,.07,.03,6,4)
    save('wallet')

def bill():
    start(sky)
    B(ivory,0,.5,0,.72,1.0,.025,.03); B(navy,0,.86,.02,.6,.14,.02,.02); bolt(glow(sky),0,.6,.025,.17,.03)
    for i in range(4):B(stone,-.06,.36-i*.075,.02,.46-.07*(i%2),.03,.015)
    B(violet,.14,.15,.022,.3,.12,.02,.03,.24)
    save('bill')

def heart():
    start(mint)
    for s in S:egg(pink,s*.19,.5,0,.28,.27,.2,10,7)
    lathe(pink,0,0,[(0,.03),(.2,.22),(.4,.38),(.5,.36)],10)
    for a in (.7,-.7):B(ivory,0,.44,.335,.5,.12,.06,.03,a)
    B(glow(mint),0,.44,.375,.07,.07,.03)
    save('heart')

def boot():
    start()
    B(iron,0,.03,0,.62,.06,.62,.02)
    for i in range(7):rim(tin,0,.12+i*.13,0,.21,.06,.05,10)
    B(ink,0,1.0,.12,.5,.13,1.02,.05); egg(moss,0,1.16,.38,.26,.2,.3,10,6); B(moss,0,1.17,0,.46,.26,.62,.08)
    lathe(moss,0,-.14,[(1.2,.26),(1.95,.29)],10); rim(gold,0,1.93,-.14,.32,.06,.1,10)
    for i in range(3):B(ivory,0,1.36+i*.17,.14,.26,.04,.04,.01)
    save('boot')

def welcome():
    start()
    B('b0834c',0,.02,0,1.3,.04,.8,.01); B(wood,0,.045,0,1.14,.02,.66)
    B('c79a5e',0,.058,0,1.08,.016,.6)
    for s in S:
        for i in range(12):B(pine,s*.7,.018,-.36+i*.065,.12,.02,.03)
        egg(white,s*.2,.07,-.06,.11,.03,.12,9,4); egg(ink,s*.18,.095,-.04,.045,.02,.055,7,4)
    for i in range(7):
        x=-.3+i*.1
        B(white if i%2 else ivory,x,.075,.15+.05*cos(x*4),.085,.03,.11,.02)
    save('mat')

def fists():
    for side in S:fist(side)
def fist(side):
    # End of a pool noodle that has opinions: foam mitt, strap, thumb. Forward is +Z, pinned at the wrist.
    start(mint)
    c,d=('ff7fb6','d95694') if side<0 else ('5fd8d0','2fa39f')
    egg(c,0,.17,.2,.2,.17,.2,12,7)
    for i in range(4):
        x=-.135+i*.09
        egg(c,x,.2,.34,.055,.085,.075,8,5); egg(d,x,.105,.335,.05,.06,.065,7,4)
    rod(d,(-side*.19,.18,.12),(-side*.12,.29,.31),.065,.06,8); egg(d,-side*.115,.3,.32,.064,.06,.07,8,5)
    rod(ivory,(0,.17,.02),(0,.17,-.03),.15,.15,12); rod(navy,(0,.17,.0),(0,.17,-.09),.163,.163,12)
    B(gold,0,.335,-.045,.1,.04,.09,.015)
    save('fist' if side<0 else 'fist_l')

def pickle():
    start(lime)
    spine(moss,[(-.16,.06,.02,.02),(-.12,.06,.048,.046),(0,.066,.058,.056),(.12,.06,.048,.046),(.165,.056,.018,.018)],10)
    for i in range(14):
        a=i*2.4; z=-.12+.018*i
        egg(lime,.054*cos(a),.064+.053*sin(a),z,.012,.012,.012,5,3)
    save('pickle')

def lidface(kind):
    # A steel dome with another expression, laid over the painted face of the bin lid. Middle at y = 0.19.
    start(mint)
    y=.19
    loft('9fb4c4',[[V((r*cos(i*tau/28),y+r*sin(i*tau/28),z)) for i in range(28)] for z,r in ((.07,.19),(.1,.185),(.112,.15),(.116,.05))])
    for s in S:
        x=s*.076
        if kind=='ouch': # > <
            for f in S:B(ink,x-s*0,y+.05+f*.022,.13,.085,.022,.03,.008,-f*s*.5)
        elif kind=='smug':
            path(ink,[(x-.042,y+.035,.13),(x-.02,y+.066,.13),(x+.02,y+.066,.13),(x+.042,y+.035,.13)],.011,6)
        else:
            egg(white,x,y+.055,.118,.062,.068,.022,12,6); egg(ink,x-s*.006,y+.05,.136,.022,.026,.012,8,5)
            B(ink,x,y+.135,.13,.11,.026,.028,.008,s*.42)
    if kind=='ouch':
        B(ink,0,y-.075,.125,.17,.07,.03,.025)
        for i in range(4):B(white,-.054+i*.036,y-.075,.137,.03,.05,.016,.006)
    elif kind=='smug':
        pts=[(.1*cos(pi+i*pi/8),y-.03+.075*sin(pi+i*pi/8)) for i in range(9)]
        profile(ink,0,0,.122,pts,.02); profile(ivory,0,.004,.132,[(a*.86,b if b>y-.045 else y-.045+(b-y+.045)*.3) for a,b in pts],.01)
    else:
        egg(ink,0,y-.075,.12,.07,.06,.014,12,6); egg('d95694',0,y-.1,.13,.042,.028,.01,8,4)
        for i in S:B(white,i*.026,y-.032,.134,.032,.026,.014,.005)
    save('lidface_'+kind)
def lidfaces():
    for k in ('ouch','yell','smug'):lidface(k)

def monitor():
    # A sentry made of school lockers. The crossing paddle doubles as a shield.
    start(lemon)
    for s in S:
        x=.21*s
        Y(iron,x,.29,0,.096,.35)
        B(ink,x,.12,.08,.34,.24,.47,.08)
        B(lemon,x,.18,.2,.35,.07,.27,.025)
        B(teal,x,.07,.08,.37,.09,.49,.03)
    B(navy,0,.77,0,.82,.8,.5,.105)
    B(teal,0,.81,.08,.77,.7,.44,.095)
    B(amber,0,.81,.293,.73,.49,.08,.07)
    for y in (.64,.96): B(glow(lemon),0,y,.34,.71,.046,.02)
    B(ink,0,.8,.35,.79,.105,.055,.018,-.45)
    star(gold,.21,.88,.397,.105)
    for s in S:
        B(amber,.49*s,.98,0,.24,.32,.42,.08)
        rod(iron,(s*.48,.93,0),(s*.64,.67,.24),.108)
        egg(ivory,s*.64,.67,.26,.155,.16,.165)
    B(ink,0,1.409,.02,.86,.59,.56,.135)
    B(aqua,0,1.44,.07,.82,.54,.55,.12)
    for s in S:
        eye(s*.165,1.447,.328,.145,(-s*.12,0),teal,0)
        B(ink,s*.178,1.58,.429,.32,.072,.07,.028,s*.24)
        Z(gold,s*.416,1.38,.18,.059,.09)
    # Whistle and peaked navy cap
    Z(ink,0,1.266,.345,.087,.108)
    B(gold,0,1.26,.454,.121,.09,.195,.02)
    ring(gold,0,1.238,.56,.095,.035,.07)
    lathe(navy,0,.035,[(1.65,.454),(1.805,.515),(1.9,.309)],14)
    rim(amber,0,1.724,.035,.495,.04,.075,14)
    egg(ink,0,1.658,.37,.49,.058,.334)
    star(glow(lemon),0,1.8,.539,.099)
    part('paddle',(-.64,.67,.35))
    Y(oak,-.66,.882,.4,.052,.96)
    Z(ink,-.66,1.24,.414,.356,.1,n=8)
    Z(ivory,-.66,1.24,.474,.326,.05,n=8)
    Z(wine,-.66,1.24,.509,.288,.046,n=8)
    B(glow(lemon),-.66,1.295,.554,.095,.241,.057,.026)
    Z(glow(lemon),-.66,1.091,.556,.056,.059)
    save('monitor')

def kettle_moth():
    start(lemon)
    # Puffball kettle. Enamel belly, glowing burner, teapot handle and spout.
    lathe(teal,0,0,[(0,.25),(.12,.45),(.38,.54),(.65,.46),(.79,.305)],16)
    for y,r,c in [(.08,.422,gold),(.16,.49,amber),(.215,.516,glow(lemon)),(.752,.37,gold)]:
        rim(c,0,y,0,r,.06,.055,16)
    ring(ink,-.47,.41,0,.298,.094,.16,14)
    path(gold,[(.375,.36,0),(.654,.391,0),(.838,.69,0)],.123,9)
    rod(amber,(.81,.645,0),(.9,.78,0),.135,.178,10)
    rod(ink,(.89,.77,0),(.917,.813,0),.13,.13,10)
    lathe(amber,0,0,[(.775,.396),(.84,.41),(.96,.14)],14)
    egg(gold,0,1,0,.117,.115,.117)
    for s in S:
        eye(s*.185,.504,.438,.159,(-.15*s,.08),teal,0)
        path(ink,[(s*.15,.81,.19),(s*.215,1.036,.18),(s*.435,1.212,.135)],.036,6)
        egg(glow(lemon),s*.435,1.212,.135,.086,.111,.086)
        egg(rust,s*.31,.313,.39,.089,.06,.055)
    star(gold,0,.31,.54,.105)
    for s in S:
        part('wing_l' if s<0 else 'wing_r',(.32*s,.48,-.21))
        for j,x,y,w,h in [(0,.98,.92,.78,.372),(1,.857,.32,.535,.26)]:
            R=rot(s*(.54 if not j else -.31))
            egg(ink,s*x,y,-.26,w,h,.091,12,5,R)
            egg('d05c72' if j else 'ef9652',s*x,y,-.208,w*.91,h*.894,.077,12,5,R)
            egg(ivory,s*x,y,-.163,w*.76,h*.64,.072,12,5,R)
            Z(plum,s*(x+.14),y+(.1 if not j else 0),-.077,h*.59,.046,n=10)
            Z(glow(lemon),s*(x+.14),y+(.1 if not j else 0),-.042,h*.34,.051,n=10)
    save('kettle_moth')

for f in (monitor,kettle_moth,lidfaces,gary,landlord,mothilda,kettle,bunny,clamp,pal,wallet,bill,heart,boot,welcome,fists,pickle):
    if not wanted or {'welcome':'mat'}.get(f.__name__,f.__name__) in wanted:f()

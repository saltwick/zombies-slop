# The resort's machinery: the wave button, the steam valve, the two wheels in the Pump Room. Parts by name: world/view/machine_view.gd.
# lamp0 = nothing works yet (grey), lamp1 = wait (amber, square), lamp2 = go (green, round): never the colour alone.

def dial_face(x,y,z,r):
    Z(ink,x,y,z,r*1.18,.07,n=16)
    Z(ivory,x,y,z+.04,r,.02,n=16)
    for i in range(7):
        a=-2.1+4.2*i/6
        Z(red if i>4 else navy,x+.8*r*sin(a),y+.8*r*cos(a),z+.054,r*.08,.012,n=5)
    part('needle',(x,y,z+.06))
    rod(red,(x,y-.2*r,z+.066),(x,y+.76*r,z+.066),r*.075,r*.02,5)
    Z(ink,x,y,z+.07,r*.15,.03,n=8)
    part()

def lamps(x,y,z,s=1.):
    B(ink,x,y,z,.2*s,.5*s,.08,.03)
    for k,(c,dy) in enumerate(((None,.15),(amber,0.),(jade,-.15))):
        Z(iron,x,y+dy*s,z+.045,.066*s,.02,n=10)
    part('lamp1',(x,y,z))
    B(glow(amber),x,y,z+.07,.085*s,.085*s,.04,.01)
    part('lamp2',(x,y,z))
    Z(glow(jade),x,y-.15*s,z+.07,.058*s,.045,n=10)
    part('lamp0',(x,y,z))
    for a in (.785,-.785):B(red,x,y+.15*s,z+.06,.1*s,.022*s,.025,0,a)
    part()

def wheel(x,y,z,r,c,name='wheel'):
    part(name,(x,y,z))
    ring(c,x,y,z,r,.055,.055,16)
    for k in range(3):
        a=pi*k/3
        rod(c,(x-r*sin(a),y-r*cos(a),z),(x+r*sin(a),y+r*cos(a),z),.022,n=6)
    Z(gold,x,y,z+.02,.075,.09,n=10)
    ball(c,x+r*.72,y+r*.72,z+.06,.05)
    part()

# ---- the wave: a red button as big as a head, on a yellow and black box
start(red)
B(tar,0,.05,-.03,1.02,.1,.62,.03)
B(gold,0,.56,-.06,.84,.94,.46,.06)
for i in range(5):B(ink,-.34+.17*i,.16,.175,.085,.13,.02,0,-.5)
B(navy,0,.66,.17,.72,.62,.05,.05)
Z(ink,0,.68,.21,.27,.06,n=16)
Z(silver,0,.68,.235,.24,.05,n=16)
part('button',(0,.68,.25))
lathe_pts=[(.0,.2),(.07,.2),(.12,.16),(.145,.07)]
loft(red,[[V((r*cos(tau*i/16),.68+r*sin(tau*i/16),.25+u)) for i in range(16)] for u,r in lathe_pts])
part()
B(gold,0,1.36,-.14,.84,.72,.26,.08)
dial_face(-.17,1.4,.0,.17)
lamps(.24,1.38,.0,1.05)
for s in S:rod(sky,(s*.33,1.7,-.18),(s*.33,2.62,-.18),.05,n=8)                       # the water comes down from above
path(sky,[(-.33,1.9,-.18),(.33,1.9,-.18)],.035,8)
for s in S:rim(brass,s*.33,1.74,-.18,.062,.03,.05,10)
part('beacon',(0,1.84,-.1))
lathe(glow(red),0,-.1,[(1.76,.13),(1.9,.125),(1.97,.05)],10)
save('surge_wave')

# ---- the steam: a wheel on a copper pipe with a pressure gauge
start(amber)
B(oak,0,1.2,-.16,.86,1.5,.07,.05)
B(brass,0,1.2,-.115,.78,1.42,.03,.05)
B(iron,0,1.2,-.2,.78,1.43,.045,.03)
for y in (.63,1.77):
    for x in (-.3,.3):Z(gold,x,y,-.228,.035,.025,n=6)
for i in range(5):B(ink,0,1+i*.09,-.228,.49,.045,.02,.01)
Y(gold,-.24,2.69,-.03,.11,.09)
rod(brass,(-.24,0,-.03),(-.24,2.7,-.03),.075,n=10)
for y in (.35,1.95,2.45):rim(gold,-.24,y,-.03,.09,.04,.06,10)
rod(brass,(-.24,1.02,-.03),(.3,1.02,-.03),.055,n=10)
path(brass,[(.3,1.02,-.03),(.3,.3,-.03),(.3,.3,-.2)],.055,10)
Z(gold,0,1.02,.02,.11,.12,n=10)
wheel(0,1.02,.14,.24,red)
dial_face(-.02,1.6,-.06,.17)
lamps(.28,1.6,-.06,1.)
save('surge_steam')

# ---- Pump Room: a pedestal with a wheel you cannot miss. Same shape, two colours, a drop and a flame on it.
def pedestal(c,d,sign,name):
    start(c)
    B(tar,0,.05,0,.9,.1,.6,.03)
    B(c,0,.45,-.06,.6,.74,.36,.06)
    B(d,0,.45,.13,.44,.52,.03,.04)
    sign()
    rod(iron,(0,.8,-.06),(0,1.05,-.06),.09,n=10)
    rod(iron,(0,1.05,-.12),(0,1.05,.16),.07,n=10)
    wheel(0,1.05,.2,.34,c)
    B(d,0,1.66,-.1,.84,.48,.2,.07)
    for s in S:rod(iron,(s*.2,1.1,-.12),(s*.2,1.5,-.12),.035,n=8)
    dial_face(-.17,1.67,.01,.16)
    lamps(.24,1.67,.01,.86)
    for s in S:path(c,[(s*.36,.3,-.1),(s*.52,.3,-.1),(s*.52,.06,-.1)],.045,8)
    save(name)
def drop():
    profile(white,0,.42,.155,[(.11*cos(a),.11*sin(a)) for a in [pi*(-1.25+1.5*i/9) for i in range(10)]]+[(0,.25)],.02)
def flame():
    profile(gold,0,.42,.155,[(-.1,-.1),(.1,-.1),(.13,.02),(.07,.1),(.05,.05),(0,.24),(-.06,.06),(-.09,.1),(-.13,.0)],.02)
pedestal(sky,navy,drop,'pump_blue')
pedestal(red,wine,flame,'pump_boiler')

# ---- what floats down the river
start(red)                                                        # swim ring: white and red, eight parts
for i in range(8):
    a,b=tau*i/8,tau*(i+1)/8
    path(red if i%2 else white,[(.42*cos(u),.12,.42*sin(u)) for u in (a,(a+b)/2,b)],.14,9)
save('float_ring')
start(pink)                                                       # beach ball
for i in range(12):
    a,b=tau*i/12,tau*(i+1)/12
    ps=[[(.3*sin(pi*k/6)*cos(u),.26+.3*cos(pi*k/6),.3*sin(pi*k/6)*sin(u)) for u in (a,b)] for k in range(7)]
    for k in range(6):
        p,q=ps[k],ps[k+1]
        geo([red,white,sky,white,gold,white][i//2],[p[0],p[1],q[1],q[0]],[(0,1,2,3)] if k not in (0,5) else ([(0,2,3)] if k==0 else [(0,1,2)]))
save('float_ball')
start(mint)                                                       # pool noodle, bent
path(mint,[(-.8,.06,.12),(-.45,.08,-.02),(0,.08,-.08),(.45,.08,-.02),(.8,.06,.14)],.07,8)
save('float_noodle')
start(aqua)                                                       # towel: lies on the water in folds
for i in range(5):
    x=-.44+.22*i
    B([sky,white,sky,white,sky][i],x,.04+.02*(i%2),0,.23,.03,.62+.05*(i%3),.01)
save('float_towel')
start(gold)                                                       # one flip-flop, the other one went first
profile(amber,0,.05,0,[(.13*cos(t)*(1 if sin(t)>0 else .84),.3*sin(t)) for t in [tau*i/22 for i in range(22)]],.06,tilt(-pi/2))
for s in S:path(ink,[(0,.09,-.18),(s*.1,.13,.02)],.018,5)
save('float_flipflop')

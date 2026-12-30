# The rooftop bar's turntable with its eight glasses, and the slot machine with reels that turn. Parts by name: world/view/bar_view.gd, world/view/slots_view.gd.

# ---- glasses. Origin = foot. Drawn a good third larger than life, they have to read across a counter.
def straw(x,y,z,c=pink,lean=.05,h=.17):
    rod(c,(x,y,z),(x+lean,y+h,z-.01),.009)
def slice_of(c,x,y,z,r=.055,a=.4):
    profile(c,x,y,z,[(r*cos(tau*i/12),r*sin(tau*i/12)) for i in range(12)],.018,a)
    profile(ivory,x,y,z+.004,[(r*.76*cos(tau*i/12),r*.76*sin(tau*i/12)) for i in range(12)],.018,a)
def brolly(c,d,x,y,z,r=.12):
    rod(pine,(x-.03,y-.17,z),(x+.012,y+.06,z),.006)
    for i in range(8):
        a,b=tau*i/8,tau*(i+1)/8
        p,q,t=[(x+r*cos(k),y,z+r*sin(k)) for k in (a,b)]+[(x+.01,y+.062,z)]
        for f in ((2,1,0),(0,1,2)):geo(c if i%2 else d,[p,q,t],[f])

start(aqua)                                                       # sea_legs: tall, blue, choppy
lathe(aqua,0,0,[(.012,.05),(.1,.056),(.2,.066)],12)
lathe(white,0,0,[(.2,.064),(.214,.05)],12)
lathe('~'+white,0,0,[(0,.055),(.012,.06),(.25,.077)],12)
straw(.02,.12,0,red)
slice_of(amber,.068,.232,.01)
save('drink_sea_legs')

start(pink)                                                       # brolly: a coconut under an umbrella
ball(bark,0,.09,0,.105,.09)
Y(white,0,.152,0,.082,.016,n=12)
Y(pink,0,.162,0,.068,.01,n=12)
Y(oak,0,.012,0,.06,.026,n=10)
straw(-.045,.12,.02,mint,-.04,.15)
brolly(red,white,.04,.3,0)
save('drink_brolly')

start(gold)                                                       # bottomless: a big mug with foam
lathe(gold,0,0,[(.01,.078),(.19,.084)],12)
lathe('~'+white,0,0,[(0,.086),(.21,.092)],12)
for i in range(6):ball(white,.052*cos(tau*i/6),.212,.052*sin(tau*i/6),.042,.034,n=6)
ball(white,0,.225,0,.045,n=6)
path(silver,[(.088,.17,0),(.15,.155,0),(.15,.065,0),(.088,.045,0)],.014)
rim(silver,0,.012,0,.094,.012,.02)
save('drink_bottomless')

start(amber)                                                      # courage: short, brown, one rock of ice
lathe(brass,0,0,[(.018,.07),(.075,.074)],10)
B(sky,.012,.085,.012,.062,.055,.062,.01,.3)
lathe('~'+white,0,0,[(0,.076),(.018,.08),(.125,.086)],10)
Y(silver,0,.007,0,.078,.014,n=10)
save('drink_courage')

start(violet)                                                     # night_shift: a cup of coffee that glows a little
Y(white,0,.01,0,.11,.018,n=14)
lathe(plum,0,0,[(.018,.05),(.06,.078),(.125,.086)],12)
Y(bark,0,.124,0,.076,.008,n=12)
star(glow(violet),0,.075,.083,.03,.012)
path(plum,[(.082,.105,0),(.128,.098,0),(.12,.05,0),(.07,.045,0)],.012)
for i,x in enumerate((-.03,.025)):path(ivory,[(x,.14,0),(x+.018,.175,0),(x-.008,.21,0)],.007)
save('drink_night_shift')

def stem(c,y,r):
    Y(c,0,.007,0,.062,.014,n=12)
    rod(c,(0,.01,0),(0,y,0),.01)
start(lime)                                                       # salt_rim: a wide coupe with a white edge
stem(silver,.12,.06)
lathe(lime,0,0,[(.118,.018),(.15,.078),(.176,.098)],14)
lathe('~'+white,0,0,[(.112,.016),(.148,.084),(.196,.11)],14)
rim(white,0,.2,0,.116,.016,.018,14)
slice_of(jade,.098,.215,0)
save('drink_salt_rim')

start(amber)                                                      # flambe: a bowl on fire
stem(brass,.09,.06)
lathe(wine,0,0,[(.085,.03),(.12,.092),(.165,.11)],12)
rim(gold,0,.165,0,.116,.014,.018,12)
for x,z,h,r in [(0,0,.19,.045),(.055,.02,.12,.032),(-.055,-.01,.13,.034),(.01,-.055,.1,.03),(-.01,.055,.11,.03)]:
    lathe(glow(amber),x,z,[(.16,r*.7),(.16+h*.3,r),(.16+h*.7,r*.5),(.16+h,.004)],6)
save('drink_flambe')

start(red)                                                        # nightcap: red wine wearing a nightcap
stem(silver,.11,.06)
lathe(wine,0,0,[(.108,.02),(.14,.066),(.19,.078)],12)
lathe('~'+white,0,0,[(.102,.018),(.138,.074),(.21,.082),(.255,.07)],12)
rim(white,0,.262,0,.078,.024,.034,12)
lathe(navy,0,0,[(.272,.07),(.32,.045)],10)
rod(navy,(0,.31,0),(.075,.335,0),.04,.012,7)
ball(white,.092,.322,0,.024,n=6)
save('drink_nightcap')

# ---- turntable: eight seats, seat 0 towards +z, going round towards +x. Seats are at r .37, y .115 of the part "wheel".
start(gold)                                                       # on a keg, so that the glasses stand where people look
lathe(wood,0,0,[(0,.2),(.1,.245),(.21,.25),(.33,.2)],14)
for y,r in ((.05,.236),(.28,.236)):rim(brass,0,y,0,r,.02,.03,14)
Z(gold,0,.17,.25,.03,.06,n=8)
Y(brass,0,.355,0,.11,.05,n=12)
part('wheel',(0,.36,0))
H=.3
Y(oak,0,.09+H,0,.5,.045,n=24)
rim(gold,0,.09+H,0,.515,.03,.06,24)
Y(pine,0,.114+H,0,.2,.006,n=16)
for i in range(8):
    a=tau*i/8
    Y(ivory,.37*sin(a),.114+H,.37*cos(a),.09,.006,n=12)
rod(brass,(0,.1+H,0),(0,.44+H,0),.022)
for k in range(8):
    a,b=tau*k/8,tau*(k+1)/8
    p,q=[(.3*sin(u),.43+H,.3*cos(u)) for u in (a,b)]
    for f in ((0,1,2),(2,1,0)):geo(red if k%2 else ivory,[p,q,(0,.56+H,0)],[f])
ball(glow(gold),0,.575+H,0,.035,n=6)
save('bar_wheel')

# ---- slot machine. Six faces a reel, the order is `symbols` in data/slots.json. Face k comes to the front when the reel turns k * 60 degrees about +x.
start(pink)
B(plum,0,.962,-.02,1.037,1.924,.7,.117)
B(wine,0,.673,.271,1.086,.957,.623,.09)
B(ink,0,.6,.57,.8,.3,.1,.065)                                     # the mouth
B(gold,0,.43,.655,.86,.07,.25,.03)
for s in S:B(gold,s*.42,.6,.62,.06,.34,.13,.02)
B(gold,0,.77,.62,.86,.05,.13,.02)
B(ink,0,1.413,.33,.98,.62,.1,.03)
for y in (1.142,1.684):B(gold,0,y,.41,1.02,.085,.2,.025)
for x in (-.47,-.157,.157,.47):B(gold,x,1.413,.41,.055 if abs(x)>.3 else .035,.5,.2,.012)
B(red,0,1.413,.515,.98,.012,.012)                                 # the line that counts
for i in range(-1,2):Y([gold,pink,mint][i],i*.249,1.03,.56,.05,.04)
B(ivory,0,.24,.59,.72,.16,.02,.03)
B(gold,0,1.96,0,1.157,.47,.86,.128)
B(ink,0,1.96,.44,.98,.3,.03,.06)
rod(iron,(.518,1.021,0),(.716,1.021,0),.064)
Y(iron,0,2.21,0,.15,.05,n=12)
part('lever',(.703,1.014,0))
Y(tin,.713,1.316,0,.034,.614)
ball(red,.713,1.656,0,.12)
part('beacon',(0,2.235,0))
lathe(glow(red),0,0,[(2.235,.12),(2.33,.115),(2.39,.05)],10)
B(ivory,0,2.3,.108,.1,.09,.03,.02)
lights=[(-.52+.13*j,y) for y in (2.155,1.765) for j in range(9)]+[(s*.53,1.96) for s in S]
for side in (0,1):
    part('bulbs%d'%side)
    for j,(x,y) in enumerate(lights):
        if j%2==side:Z(glow(gold if side else pink),x,y,.45,.032,.045,n=5)
save('slots')

# One reel, three of them go into a machine.
def symbol(kind,x,y,z):
    if kind=='towel':
        B(sky,x,y,z,.19,.1,.04,.03)
        for j in (-1,1):B(white,x+j*.045,y,z+.004,.022,.102,.04)
        Z(navy,x+.082,y,z+.012,.034,.03,n=8)
    if kind=='crab':
        ball(red,x,y-.012,z,.068,.045,.03,6)
        for s in S:
            rod(red,(x+s*.05,y,z),(x+s*.09,y+.045,z+.01),.013,n=4)
            Z(amber,x+s*.09,y+.056,z+.01,.027,.03,n=6)
            Z(white,x+s*.024,y+.044,z+.016,.015,.024,n=6)
            Z(ink,x+s*.024,y+.047,z+.03,.007,.012,n=5)
    if kind=='flipflop':
        for s in S:
            a=s*.18
            profile(teal,x+s*.05,y,z,[(.036*cos(tau*i/8)*(1.1 if sin(tau*i/8)>0 else .85),.09*sin(tau*i/8)) for i in range(8)],.028,a)
            for t in S:rod(gold,(x+s*.05+t*.03,y,z+.02),(x+s*.05,y+.045,z+.03),.009,n=4)
    if kind=='ice':
        B(sky,x,y,z,.13,.13,.04,.02,.35)
        B(white,x-.02,y+.02,z+.012,.05,.05,.04,.012,.35)
    if kind=='duck':
        ball(lemon,x-.012,y-.025,z,.07,.045,.028,6)
        ball(lemon,x+.035,y+.04,z+.004,.037,n=6)
        B(amber,x+.082,y+.034,z+.008,.04,.018,.03,.006)
        Z(ink,x+.045,y+.05,z+.038,.008,.012,n=5)
    if kind=='sun':
        star(glow(gold),x,y,z,.095,.03,6)
        Z(amber,x,y,z+.012,.048,.04,n=10)
start(gold)
R=.26
part('reel',(0,R,0))
loft(ivory,[[V((s*.128,R+R*sin(tau*(j+.5)/6),R*cos(tau*(j+.5)/6))) for j in range(6)] for s in S])
for k,kind in enumerate(['towel','crab','flipflop','ice','duck','sun']):
    transform=M.Translation((0,R,0))@M.Rotation(-tau*k/6,4,'X')
    symbol(kind,0,0,R*cos(pi/6)+.006)
    transform=M.Identity(4)
save('slot_reel')

# What a jackpot throws about: arcade tokens in little stacks. Taller than wide, so it does not read as furniture.
start(gold)
for x,z,n,c in [(0,0,7,gold),(.2,.06,4,lemon),(-.17,.12,5,amber),(.04,.22,2,gold),(-.05,-.18,3,lemon)]:
    for i in range(n):
        u=x+.012*sin(i*2.1+x*9);w=z+.012*cos(i*1.7)
        Y(c,u,.03+i*.058,w,.105,.046,n=10)
    Y(ivory,u,.03+n*.058-.022,w,.06,.012,n=8)
rod(gold,(-.3,.1,.2),(-.27,.13,.245),.1,n=10)
ring(gold,0,.03,0,.36,.03,.03,18,tilt(pi/2))
save('pickup_points')

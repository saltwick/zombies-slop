# Dock cargo and marine fixtures
start()
B(wood,0,.693,0,1.298,1.32,1.298,.048)
for s in S:
    for f in S:
        B(oak,.619*s,.704,.619*f,.141,1.391,.141)
        for h in [.109,1.293]:
            B(iron,.612*s,h,.612*f,.186,.204,.186,.023)
            Z(tin,.617*s,h,.717*f,.04,.035,n=5)
    for h in [.073,1.327]:
        B(pine,0,h,.617*s,1.172,.146,.142)
        B(pine,.617*s,h,0,.142,.146,1.17)
    B(oak,0,.705,.657*s,1.597,.132,.076,a=s*.775)
    B(oak,.651*s,.705,0,.076,.132,1.584,a=tilt(s*.771))
B(ivory,.237,.943,.674,.356,.232,.051,.014,-.08)
for j in range(3):B(bark,.228,.875+.055*j,.705,.21+.036*j,.023,.021,a=-.08)
save('crate')
def barrel(x,z,k):
    lathe(oak,x,z,[(0,k*.352),(.51*k,.424*k),(1.028*k,.357*k)],10)
    for y,r in [(.071,.404),(.344,.443),(.726,.441),(.959,.402)]:
        Y(iron,x,y*k,z,k*r,k*.071,n=10)
    Y(bark,x,1.029*k,z,.313*k,.018*k,n=10)
    Y(pine,x+.136*k,1.046*k,z,.061*k,.028*k)
start()
barrel(0,0,1.056)
save('barrel')
start()
for x,z,k in [(-.46,-.337,1.333),(.45,-.237,1.162),(-.052,.476,.943)]:barrel(x,z,k)
save('barrels')
start()
Y(red,0,.604,0,.457,1.204,n=12)
for h in [.045,.361,.805,1.176]:Y(wine,0,h,0,.487,.067,n=12)
Y(ivory,0,.597,0,.464,.391,n=12)
bolt(ink,0,.599,.47,.162)
Y(tin,.157,1.226,.156,.075,.047)
save('drum')
start()
# Two sets of parallel ropes clipped to the square frame.
for s in S:
    for i in range(-8,9):
        mid=i*.097
        extent=.858-abs(mid)
        rod(pine if s<0 else oak,(mid-extent,.93-(mid+extent)*s,.011*s),(mid+extent,.93-(mid-extent)*s,.011*s),.016,n=4)
for h in [.072,1.788]:rod(oak,(-.87,h,0),(.87,h,0),.029)
for s in S:
    Y(wood,.879*s,.921,0,.067,1.842)
    for y in [.19,1.698]:Y(brass,.879*s,y,0,.092,.078)
save('net')
start()
# Dory. Tapered profile at the bow, transverse thwarts and tied oars.
def hull(y,w,k):
    return [(u*w,y,v*k) for u,v in [(-.5,-.89),(-.705,.21),(-.544,.659),(0,1.137),(.544,.659),(.705,.21),(.5,-.89)]]
loft(teal,[hull(.031,.66,1.112),hull(.659,1,1.464),hull(.704,.881,1.236),hull(.219,.593,1.044)])
loft(pine,[hull(.601,1.018,1.496),hull(.706,1.036,1.478),hull(.723,.899,1.245),hull(.619,.902,1.242)],False,True)
for j in range(3):B(oak,0,.562,-.816+j*.737,1.019+j*.058,.11,.237,.027)
for s in S:
    rod(pine,(.213*s,.615,-.887),(.654*s,.803,.733),.041)
    B(wood,s*.764,.877,1.017,.177,.061,.681,.022,yaw(.286*s)@tilt(-.129))
save('boat')
start(lemon)
lathe(red,0,0,[(0,.267),(.301,.449),(.47,.467),(.913,.103)],10)
Y(ivory,0,.579,0,.462,.137,.346,n=10)
Y(iron,0,.943,0,.14,.101)
Y(glow(lemon),0,1.061,0,.094,.161,.059)
ring(iron,0,1.271,0,.14,.037,.036)
save('buoy')
start()
for j in range(4):rim(pine if j%2 else oak,.011*j,.034+j*.051,.014*sin(j),.314+.014*sin(j*3),.074,.061)
path(pine,[(.241,.181,.122),(.431,.052,.229),(.495,.033,.474),(.36,.028,.57)],.031)
save('rope')
start()
lathe(wood,0,0,[(0,.225),(.174,.218),(1.237,.186),(1.275,.159)],9)
for j in range(4):Y(pine,0,.816+j*.064,0,.239,.056,n=9)
Y(iron,0,1.145,0,.223,.093,n=9)
save('bollard')

# Crypt decorations are kept separate from the trick dispensers.
start()
# Hexagonal casket on its back.
shape=[(-.301,-.964),(.301,-.964),(.536,-.363),(.304,.947),(-.304,.947),(-.536,-.363)]
for h,c,w,d in [(.093,bark,1.019,.186),(.452,wood,.974,.611),(.784,brass,1,.091),(.91,oak,.989,.161)]:
    profile(c,0,h,0,[(x*w,z*w) for x,z in shape],d,tilt(pi/2))
for s in S:
    for f in S:rod(gold,(s*.42,.476,f*.365),(s*.51,.476,f*.365),.062)
    B(brass,.48*s,.481,0,.046,.053,.812)
B(bark,0,.998,0,.089,.043,.863)
B(bark,0,1.001,-.173,.421,.05,.082)
save('coffin')
start(lemon)
Y(brass,0,.029,0,.273,.058)
for j in range(3):
    x,z,h=[(-.118,.043,.317),(.047,-.081,.51),(.09,.117,.216)][j]
    Y(ivory,x,.048+h/2,z,.071,h)
    Y(oak,x,.049+h,z,.053,.008)
    rod(glow(lemon),(x,.064+h,z),(x+.025,.189+h,z),.049,.006,n=6)
    Y(white,x+.027,.015+h,z+.061,.013,.103)
save('candles')
start()
lathe(plum,0,0,[(0,.207),(.064,.214),(.162,.143),(.399,.266),(.586,.238),(.701,.114),(.759,.16)],10)
for h,r in [(.109,.194),(.452,.273),(.735,.161)]:Y(gold,0,h,0,r,.038,n=10)
Y(brass,0,.804,0,.192,.099,.051)
ball(gold,0,.889,0,.051,n=5)
save('urn')

# Fairground games and midway clutter.
def duck(x,y,z):
    ball(lemon,x,y+.086,z,.142,.091,.152,n=5)
    ball(gold,x,y+.193,z+.072,.094,n=5)
    B(amber,x,y+.189,z+.174,.121,.038,.104,.015)
    for s in S:Z(ink,x+.039*s,y+.221,z+.134,.018,.029,n=4)
start()
duck(0,0,0)
save('duck')
start(lemon)
B(teal,0,.548,0,2.094,1.096,.868,.094)
B(sky,0,1.103,0,2.319,.11,1.056,.041)
for s in S:B(pine,s*1.01,1.549,-.339,.119,1.528,.133)
for j in range(5):
    duck((j-2)*.381,1.163,.064)
    star(gold,(j-2)*.391,.673,.455,.136)
for j in range(9):
    B(red if j%2 else ivory,(j-4)*.268,2.189,0,.266,.281,1.19,.059,tilt(.146))
    Z(glow(lemon),(j-4)*.268,2.197,.633,.047,n=5)
save('duck_stall')
start()
B(pink,0,.726,0,1.167,.729,.726,.091)
B(ivory,0,1.079,0,1.31,.139,.816,.054)
for s in S:
    ring(ink,s*.491,.316,.397,.316,.061,.111)
    for j in range(3):B(gold,s*.491,.316,.403,.042,.56,.04,a=pi*j/3)
    Z(silver,s*.491,.316,.434,.063)
for j in range(9):
    x=.556*sin(j*2.4)
    z=.339*cos(j*2.4)
    y=1.713+.276*(j%3)+.094*sin(j)
    if j==8:x,z,y=0,0,2.624
    rod(white,(0,1.093,0),(x,y,z),.009,n=4)
    ball([red,sky,lemon,jade,violet][j%5],x,y,z,.226,.281,.227,n=7)
    B(white,x-.072,y+.092,z+.194,.035,.086,.025,a=-.436)
save('balloon_cart')
start(aqua)
B(ink,0,.168,0,1.486,.336,1.933,.154)
B(red,0,.399,0,1.329,.356,1.794,.157)
B(red,0,.605,.564,1.226,.285,.623,.134)
B(wine,0,.639,-.473,1.113,.358,.59,.085)
B(navy,0,.886,-.622,1.079,.619,.179,.135)
for s in S:Z(glow(aqua),s*.393,.511,.894,.109,.061)
rod(tin,(.094,.555,.34),(.094,.871,.134),.039)
ring(ink,.094,.92,.091,.217,.046,.051,10,tilt(.625))
Y(tin,-.464,1.331,-.741,.024,1.802)
profile(lemon,-.46,2.124,-.741,[(0,0),(.346,.11),(0,.199)],.022)
save('bumper_car')
start()
B(teal,0,.469,0,1.554,.924,1.043,.093)
B(ink,0,.927,0,1.704,.136,1.118,.054)
B(moss,0,.995,0,1.561,.016,.979)
for s in S:B(brass,s*.7,.469,0,.072,.899,1.063)
for i in range(3):star(gold,.295*(i-1),.511,.534,.139)
for j in range(7):
    x=(j-3)*.175
    for k in range(1+j%3):
        Y([red,ivory,sky][j%3],x,1.034+k*.047,.133*sin(j*2),.078,.045)
save('chips')
start(aqua)
B(ivory,0,.892,0,1.367,1.784,1.031,.085)
B(teal,0,1.521,.536,1.238,.326,.121,.057)
for i in range(3):Z(gold if i==0 else tin,.125+i*.189,1.516,.623,.063)
B(ink,-.302,1.531,.605,.396,.15,.049,.028)
B(glow(aqua),-.302,1.525,.634,.291,.053,.023)
Z(navy,0,.757,.56,.568,.159,n=14)
Z(iron,0,.757,.641,.487,.084,n=14)
Z(teal,0,.757,.689,.389,.061,n=14)
B(white,-.136,.819,.729,.032,.319,.017,a=-.468)
save('washer')

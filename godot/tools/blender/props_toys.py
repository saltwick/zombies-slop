def arrow(c,x,y,z,r,a=0):
    profile(c,x,y,z,[(u*r,v*r) for u,v in [(-1,-.26),(.04,-.26),(.04,-.71),(1,0),(.04,.71),(.04,.26),(-1,.26)]],.054,a)
def whirlpool(name,c):
    start(c)
    B(navy,0,.119,0,2.771,.238,.896,.082)
    ring(tin,0,1.588,0,1.592,.327,.495,18)
    ring(teal,0,1.588,.236,1.534,.238,.139,18)
    ring(glow(c),0,1.588,.33,1.316,.095,.083,18)
    for i in range(12):
        a=tau*i/12
        Z(silver,1.421*sin(a),1.588+1.421*cos(a),.331,.061,.085,n=6)
    B(gold,0,3.066,.327,.76,.428,.38,.113)
    arrow(ink,0,3.079,.536,.24,-pi/2 if name=='portal' else pi/2)
    # Whirlpool ribbons, with an open centre for the entry shader.
    part('whirl',(0,1.588,0))
    for j in range(4):
        a=j*pi/2
        def spiral(t,r):
            return ((1.17-r*t)*cos(a+t),(1.17-r*t)*sin(a+t))
        profile(glow(c) if j%2 else sky,0,1.588,.024,[spiral(i*.28,.277) for i in range(10)]+[spiral(i*.28,.353) for i in reversed(range(1,10))],.094)
    save(name)
whirlpool('portal',aqua)
whirlpool('exit',lemon)

start(aqua)
lathe(teal,0,0,[(0,.775),(.184,.851),(.324,.634),(.879,.546),(1.052,.814)],12)
Y(iron,0,1.063,0,.868,.166,n=12)
Y(ink,0,1.159,0,.762,.078,n=12)
rim(glow(aqua),0,.956,0,.759,.092,.079)
rim(tin,0,1.215,0,.838,.124,.109,16)
for i in range(-4,5):B(tin,0,1.223,.15*i,2*sqrt(.72**2-(i*.15)**2),.091,.072)
for s in S:
    path(brass,[(.39*s,.657,0),(.844*s,.657,0),(.923*s,.171,0)],.127,7)
    Y(tin,s*.923,.262,0,.166,.106)
    Z(gold,.55*s,.474,.3,.079)
B(ink,0,.513,.552,.969,.225,.175,.046)
part('gauge',(-.402,.523,.647))
B(glow(aqua),0,.523,.647,.804,.081,.035)
save('shrine')

start(lemon)
profile('18bec4',0,.348,0,[(-.127,-.276),(-.126,-.116),(-.198,.14),(-.177,.277),(-.081,.349),(.075,.358),(.176,.277),(.172,.136),(.091,-.134),(.112,-.266),(.059,-.347),(-.053,-.348)],.114)
path(glow(lemon),[(-.15,.354,.07),(-.039,.553,.147),(.139,.339,.084)],.029)
Z(red,-.039,.55,.156,.061,.07)
for j in range(3):B(aqua,-.014,.102+j*.054,.061,.147,.022,.018,a=.094)
save('rune')
start(aqua)
Z(iron,0,.794,0,.794,.267,n=16)
ring(glow(aqua),0,.794,.172,.751,.061,.094,16)
for i in range(8):
    a=i*tau/8
    B(gold,.603*sin(a),.794+.603*cos(a),.17,.069,.094,.069,a=-a)
part('dial',(0,.794,0))
Z(navy,0,.794,.165,.519,.157,n=12)
Z(ink,0,.794,.237,.448,.041,n=12)
arrow(ivory,0,1.343,.254,.127,pi/2)
save('dial')

start(mint)
B(iron,0,.578,0,1.929,1.156,.107,.071)
B(wood,0,.59,.066,1.814,1.012,.052,.067)
for i in range(-5,6):
    for j in range(5): B(bark,i*.149,.31+j*.156,.096,.042,.041,.009)
for s in S:
    path(tin,[(s*.399,.468,.073),(s*.399,.468,.257),(s*.399,.533,.259)],.021)
    B(glow(mint),s*.901,.567,.114,.046,.847,.038)
B(navy,0,.171,.133,1.174,.141,.116,.032)
save('wallbuy')

def parcel(y=0,fixed=False):
    B(oak,0,y+.141,0,.706,.282,.466,.041)
    for s in S:
        B(teal,s*.219,y+.139,0,.087,.286,.476)
        B(tin,s*.336,y+.045,0,.061,.087,.481)
    B(ink,0,y+.284,0,.622,.014,.381)
    B(teal,0,y+.292,0,.52,.01,.274)
    if not fixed: part('lid',(0,y+.28,-.241))
    B(pine,0,y+.321,0,.747,.111,.51,.03)
    for s in S:B(teal,s*.219,y+.324,0,.089,.121,.518)
    B(ivory,.033,y+.39,.063,.174,.019,.179,a=yaw(.16))
    part()
start(aqua)
parcel()
save('case_drop')
for kind,c in [('knife',amber),('glove',aqua)]:
    start(c)
    B(ink,0,.092,0,1.206,.184,.868,.058)
    B(oak if kind=='knife' else teal,0,.589,0,1.093,.93,.718,.097)
    B(gold,0,.971,0,1.184,.132,.796,.039)
    B(ink,0,.457,.336,.838,.369,.164,.064)
    B(glow(c),0,.307,.435,.648,.038,.029)
    B(iron,0,.824,.385,.531,.205,.073,.033)
    B(ink,0,.827,.434,.214,.058,.039)
    part('lid',(0,.472,.334))
    B(pine if kind=='knife' else sky,0,.471,.483,.745,.238,.214,.037)
    B(gold,0,.483,.612,.259,.061,.061)
    part('capsule',(0,.556,.388))
    Y(c,0,.451,.277,.057,.192,.146)
    Y(ivory,0,.601,.277,.142,.11,.042)
    part()
    Y('~'+mint,0,1.304,0,.486,.58,.516,n=10)
    Y(c,0,1.633,0,.543,.159,.41,n=10)
    for j in range(7):
        a=j*2.4
        ball([red,sky,lime,pink,amber][j%5],.253*cos(a),1.163+.046*j,.253*sin(a),.145,n=5)
    B(white,-.304,1.385,.397,.041,.217,.03,a=-.211)
    if kind=='knife':
        B(iron,.115,1.879,0,.109,.449,.096,a=-.324)
        B(silver,.213,2.118,0,.199,.46,.123,.057,-.324)
        B(iron,-.127,1.913,0,.101,.47,.112,a=.321)
        B(tin,-.214,2.083,0,.263,.144,.114,.035,.321)
        for i in range(3): B(tin,-.261+.092*i,2.236+.029*i,0,.049,.224,.088,a=.321)
    else:
        B(wine,0,1.808,0,.439,.222,.246,.046)
        B(red,0,2.036,0,.459,.418,.255,.091)
        for i in range(4): B(red,-.17+i*.112,2.246-.031*abs(i-1),0,.104,.319,.183,.041)
        B(red,-.277,2.061,.039,.171,.333,.162,.06,.549)
        star(lemon,0,2.037,.152,.137)
    save('case_'+kind)

start(lemon)
for s in S:
    for f in S:Y(brass,.381*s,.114,.314*f,.046,.228,.077)
    B(wine,.414*s,.571,0,.192,.59,.886,.079)
    Z(red,.417*s,.778,.024,.124,.911)
    Z(gold,.417*s,.778,.494,.064)
    B(wine,.422*s,1.137,-.254,.143,.663,.377,.063,-.072*s)
B(wine,0,.324,0,.957,.253,.824,.065)
B(red,0,.514,.044,.697,.177,.839,.067)
B(wine,0,1.012,-.362,.908,1.142,.217,.127)
B(red,0,1.096,-.242,.751,.925,.139,.091)
for i in range(3):
    for s in S: Z(gold,s*.186,.832+i*.224,-.161,.028,.033,n=6)
star(glow(lemon),0,1.488,-.139,.113)
save('chair')

start(aqua)
B(ivory,0,.684,-.342,.724,1.174,.327,.123)
B(white,0,1.257,-.337,.781,.098,.385,.047)
B(gold,.232,1.141,-.164,.159,.062,.069)
lathe(ivory,0,.17,[(0,.361),(.124,.335),(.244,.213),(.574,.458),(.663,.459)],12)
Y(teal,0,.653,.17,.369,.062,n=12)
rim(white,0,.713,.17,.475,.127,.091)
part('flush',(0,.697,.17))
rim(glow(aqua),0,.692,.17,.232,.05,.026)
save('toilet')

start(lemon)
Y(ink,0,.066,0,.544,.132,n=10)
Y(sky,0,.23,0,.461,.271,.325,n=10)
Y(teal,0,.501,0,.271,.314,.351,n=10)
Y(gold,0,.696,0,.517,.142,n=10)
rim(red,0,.816,0,.56,.169,.167)
for i in range(4):
    a=i*pi/2
    B(white,.475*sin(a),.816,.475*cos(a),.159,.183,.191,a=yaw(a))
star(glow(lemon),0,.482,.321,.132)
save('goose_stand')

def emergency_banana(fixed=False):
    B(red,0,.321,0,.954,.642,.353,.063)
    B(wine,0,.313,.178,.857,.539,.05,.038)
    B('~'+aqua,0,.322,.308,.827,.511,.184,.026)
    B(silver,-.296,.448,.405,.027,.171,.014,a=-.39)
    B(silver,-.234,.482,.405,.014,.117,.014,a=-.39)
    if not fixed: part('banana',(0,.317,.286))
    pts=[(-.31,.41,.29),(-.209,.295,.29),(-.045,.237,.29),(.149,.25,.29),(.289,.359,.29),(.326,.458,.29)]
    widths=[.026,.067,.087,.077,.042,.017]
    for i,(p,q) in enumerate(zip(pts,pts[1:])):rod(lemon,p,q,widths[i],widths[i+1])
    rod(bark,pts[0],(-.333,.441,.29),.027)
    rod(moss,pts[-1],(.335,.491,.29),.021)
    if not fixed:part()
    for s in S:
        Z(glow(lemon),.424*s,.58,.185,.026,.029,n=5)
    B(brass,.525,.242,.184,.041,.342,.074,a=.075)
    B(iron,.512,.427,.186,.179,.086,.107,.024,.075)
start(lemon)
emergency_banana()
save('banana')

# The ring stays on the ground. The bucket and its icon bob as one object.
for kind,c in [('maxammo',mint),('insta',red),('double',lemon),('nuke',amber),('carpenter',sky),('zoomies',violet),('firesale',pink),('crate',violet),('gum',lime),('banana',lemon)]:
    start(aqua if c in (mint,lime) else c)
    rim(glow(c),0,.025,0,.415,.046,.05)
    part('drop',(0,.49,0))
    if kind=='crate':
        parcel(.197,True)
        part('drop')
        B(wine,0,.377,.25,.256,.199,.019,.029)
        arrow(white,0,.377,.271,.106,pi/2)
    elif kind=='banana':
        transform=M.Translation(V((0,.188,-.044)))@M.Scale(.714,4)
        emergency_banana(True)
        transform=M.Identity(4)
    else:
        Y(c,0,.363,0,.244,.368,.34,n=10)
        Y(ink,0,.561,0,.361,.076,n=10)
        Y(ivory,0,.608,0,.347,.049,n=10)
        path(tin,[(-.314,.51,0),(-.261,.248,.246),(0,.203,.324),(.261,.248,.246),(.314,.51,0)],.022)
        Z(navy,0,.41,.306,.126,.051)
        star(glow(c),0,.412,.339,.098)
        if kind=='maxammo':
            for i in range(-1,2):
                rod(brass,(i*.121,.613,0),(i*.159,.922-.055*abs(i),0),.066)
                rod(gold,(i*.159,.922-.055*abs(i),0),(i*.172,1.046-.055*abs(i),0),.066,.027)
        if kind=='insta':
            B(pine,-.049,.776,0,.055,.441,.094,a=-.464)
            B(red,.044,.958,0,.461,.234,.191,.051,-.464)
            B(ivory,.044,.958,0,.133,.237,.205,a=-.464)
            star(glow(lemon),-.206,.838,.021,.113,.083,4)
        if kind=='double':
            for s in S:
                Z(gold,s*.138,.813+.056*s,.05*s,.199,.093,n=10)
                Z(brass,s*.138,.813+.056*s,.061+.05*s,.144,.032,n=10)
                star(lemon,s*.138,.813+.056*s,.091+.05*s,.109)
        if kind=='nuke':
            # An evacuation siren.
            Y(ink,0,.681,0,.251,.111)
            lathe(red,0,0,[(.727,.209),(.923,.184),(.994,.121)],8)
            Y(glow(amber),0,.879,0,.208,.067)
            for s in S:arrow(lemon,s*.303,.949,0,.118,pi/2-.52*s)
        if kind=='carpenter':
            # Broad handsaw for the repair bucket, distinct from the Bonk mallet.
            teeth=[(-.29,.099),(-.29,-.048)]
            for i in range(6):
                teeth += [(-.254+i*.081,-.127),(-.212+i*.081,-.049)]
            teeth += [(.213,.124)]
            profile(silver,-.026,.85,0,teeth,.098,.567)
            B(amber,.198,.974,0,.176,.311,.149,.049,.567)
            B(ink,.206,.982,.082,.061,.185,.053,.025,.567)
        if kind=='zoomies':
            bolt(lemon,0,.89,0,.322,.135)
            for s in S:star(glow(pink),.234*s,.864+.056*s,0,.081,.08,4)
        if kind=='firesale':
            B(wine,0,.841,0,.492,.389,.11,.08,.193)
            B(ivory,0,.841,.074,.053,.367,.047,a=-.674)
            for s in S: ring(ivory,.127*s,.841-.077*s,.074,.064,.034,.034,8)
        if kind=='gum':
            Y('~'+mint,0,.851,0,.206,.436,n=10)
            for i in range(-1,2):
                B(moss if i else lime,i*.106,.828,.083-.067*abs(i),.095,.323,.115,.046,.12*i)
            Y(teal,0,1.072,0,.227,.098,n=10)
            B(ivory,0,.767,.19,.329,.102,.057,.044)
    save('pickup_'+kind)

# Interchangeable dial inserts also work at larger scale as the six wall clues.
for glyph in ('eye','duck','crown','rat','hand','moon'):
    start(aqua)
    Z(ink,0,.39,0,.39,.029,n=16)
    if glyph=='eye':
        profile(ivory,0,.39,.038,[(-.349,0),(-.197,.153),(0,.204),(.197,.153),(.349,0),(.197,-.153),(0,-.204),(-.197,-.153)],.051)
        Z(teal,0,.39,.072,.159,.039,n=10)
        Z(ink,0,.39,.091,.106,.035)
        Z(glow(aqua),-.049,.431,.117,.037,.019)
    if glyph=='duck':
        profile(lemon,0,.388,.03,[(-.325,.083),(-.148,.013),(.021,.04),(-.043,.146),(.043,.252),(.183,.252),(.241,.14),(.204,.004),(.251,-.086),(.148,-.187),(-.136,-.187),(-.272,-.076)],.065)
        B(amber,.249,.491,.058,.159,.069,.076,.024)
        Z(ink,.131,.561,.066,.039,.034)
        B(glow(aqua),0,.148,.043,.354,.031,.042)
    if glyph=='crown':
        profile(gold,0,.388,.06,[(-.231,-.101),(-.297,.167),(-.122,.072),(0,.257),(.125,.072),(.298,.171),(.228,-.101)],.059)
        B(lemon,0,.231,.039,.445,.069,.069,.016)
        B(glow(aqua),0,.419,.117,.089,.089,.031,a=pi/4)
    if glyph=='rat':
        for s in S:
            Z(iron,s*.168,.511,.043,.134,.036)
            Z(pink,s*.168,.511,.075,.082,.036)
        profile(silver,0,.386,.091,[(-.168,.068),(0,.152),(.168,.068),(.058,-.187),(-.065,-.188)],.071)
        for s in S:
            Z(ink,.076*s,.391,.141,.034,.029)
            B(ivory,.142*s,.281,.099,.196,.027,.061,a=.326*s)
        Z(glow(pink),0,.199,.157,.047)
    if glyph=='hand':
        B(ivory,0,.322,.048,.369,.298,.058,.082)
        for i in range(4):
            B(ivory,.096*(i-1.5),.502-.022*abs(i-2),.048,.083,.341-.037*abs(i-2),.058,.04)
        B(ivory,-.217,.338,.048,.091,.253,.058,.044,.5)
        star(glow(aqua),0,.331,.095,.092)
    if glyph=='moon':
        Z(lemon,0,.393,.048,.277,.062,n=14)
        Z(ink,.108,.447,.09,.218,.054,n=14)
        star(glow(aqua),.134,.483,.145,.108,.03,4)
    save('dial_'+glyph)

# Resort wayfinding, barricades and transition pieces
for name,w in [('small',1.51),('medium',3.45),('large',5.62)]:
    start(lemon)
    for s in S:
        B(iron,s*w*.391,.64,0,.098,1.28,.133,.021)
        B(ink,s*w*.391,.075,0,.263,.15,.926,.045)
        Y(brass,s*w*.391,1.312,0,.103,.172)
        Y(glow(amber),s*w*.391,1.468,0,.11,.173,.083)
    for j in range(2):
        h=.527+.494*j
        B(amber,0,h,0,w,.348,.126,.047)
        count=int(w/.356)
        for i in range(count):
            B(ivory,(i-(count-1)*.5)*w/count,h,.065,.136,.329,.02,a=-.469)
        for s in S:Z(iron,s*w*.391,h,.102,.041,.046,n=6)
    save('barricade_'+name)
    start()
    n=int(w/.458)
    for i in range(n+1):
        k=.71+.237*sin(i*1.725)
        x=(i/n-.5)*w*.817
        ball(stone if i%2 else ash,x,.29*k,.234*sin(i*2),.458*k,.291*k,.485*k,n=6)
        if i%2:B(iron,x,.187,.46,.41,.201,.335,.061,.412)
    for j in range(2):
        B(oak if j==0 else wood,0,.444+j*.214,0,w,.196,.281+.02*j,.043,(-1)**j*.376/max(1,w))
    for s in S:
        B(stone,s*w*.241,.623,0,w*.412,.56,.762,.108,s*.324)
        rod(iron,(s*w*.337,.744,0),(s*w*.386,1.128,.061),.027)
        B(ash,.17*s,.748,.307,.347,.285,.338,.048,.29*s)
    save('rubble_'+name)
for s,name in [(-1,'left'),(1,'right')]:
    start()
    for f in S:
        B(wood,f*.847,.143,-.207,.196,.286,1.644-.41*s*f,.038)
        Y(wood,f*.879,.696,-.936,.084,1.392)
        Y(iron,f*.879,1.332,-.936,.102,.126)
        path(pine,[(f*.879,1.198,-.936),(f*.876,.966,-.247),(f*.836,.527,.409)],.033)
    for j in range(9):
        x=(j-4)*.216
        d=1.672+.311*sin(3.86*j)+x*.292*s
        B(pine if j%2 else oak,x,.331,d*.5-1,.203,.126,d,.018)
        B(wood,x,.298,d-1,.119,.123,.238,.017,tilt(.299+.526*cos(j*.9)))
        Y(iron,x,.402,-.874,.023,.031,n=5)
    save('bridge_end_'+name)
for name,dir in [('left',pi),('right',0),('up',pi/2)]:
    start(aqua)
    B(navy,0,.347,0,1.512,.694,.101,.116)
    B(teal,0,.347,.047,1.426,.595,.062,.079)
    for j in range(-1,2):
        profile(glow(aqua),j*.388,.347,.094,[(-.149,-.173),(.048,-.173),(.176,0),(.048,.173),(-.149,.173),(-.021,0)],.039,dir)
    for s in S:
        for f in S:Z(tin,.656*s,.347+.231*f,.088,.022,.03,n=6)
    save('sign_'+name)
for c,name,w,h in [(pink,'neon_frame',2.417,.914),(aqua,'neon_tall',1.263,2.118)]:
    start(c)
    B(ink,0,h*.5,0,w,h,.109,.159)
    for s in S:
        B(glow(c),s*(w*.5-.059),h*.5,.067,.05,h-.291,.063,.021)
        B(glow(c),0,h*.5+s*(h*.5-.057),.067,w-.27,.049,.064,.02)
        for f in S:
            B(glow(c),s*(w*.5-.101),h*.5+f*(h*.5-.105),.067,.17,.049,.064,.019,-s*f*.78)
    save(name)
for j,name in enumerate(['puddle','puddle_long','puddle_slime']):
    start()
    c=[teal,sky,jade][j]
    pts=[(cos(i*tau/21)*(.811+.089*sin(i*1.39+j))*(1+j*.241),sin(i*tau/21)*(.549+.065*cos(i*1.197-j))*(1-.237*j)) for i in range(21)]
    # A shallow lip and glint strips keep the patch visible without a projector.
    profile('~'+c,0,.001,0,pts,.002,tilt(pi/2))
    for x,z,r in [(.891,.316,.097),(-.745,-.324,.078),(-.911,-.194,.051)]:Y('~'+c,x,.001,z,r,.002,n=7)
    for i in range(3):
        B(mint if j!=2 else lime,.235*i-.291,.0023,.149-.163*i,.263-.049*i,.0006,.018,a=yaw(.05))
    save(name)

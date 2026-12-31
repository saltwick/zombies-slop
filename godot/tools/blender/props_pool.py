# Outdoor swimming pool and slide components.
start()
for s in S:
    B(white,s*.372,.347,.191,.073,.086,1.353,.027)
    B(white,s*.372,.638,-.746,.073,.09,.871,.027,tilt(.771))
    for f in S:B(white,.372*s,.177,.184+f*.506,.065,.386,.074,.025,tilt(f*.327))
    B(teal,.372*s,.531,-.011,.068,.047,.644)
    B(tin,.372*s,.439,.271,.039,.176,.032)
for j in range(7):
    c=sky if j%2==0 else ivory
    x=(j-3)*.098
    B(c,x,.39,.191,.097,.073,1.361,.015)
    B(c,x,.691,-.754,.097,.078,.871,.017,tilt(.771))
B(ivory,0,.894,-.869,.494,.104,.202,.038,tilt(.771))
save('lounger')

def canopy(y,r,c):
    for i in range(12):
        a=i*tau/12
        b=(i+1)*tau/12
        def spoke(t,k,h):return V((r*k*cos(t),y+r*h,r*k*sin(t)))
        edge=[spoke(a,.041,.427),spoke(a,.584,.273),spoke(a,1,.051),spoke(a,1,-.062)]
        edge2=[spoke(b,.041,.427),spoke(b,.584,.273),spoke(b,1,.051),spoke(b,1,-.062)]
        # Give the lining its own vertices. Exporters drop coincident reversed faces.
        strip=[(k,k+4,k+5,k+1) for k in range(3)]
        fabric=c if i%2 else ivory
        geo(fabric,edge+edge2,strip)
        geo(fabric,[p-V((0,.008,0)) for p in edge+edge2],[f[::-1] for f in strip])
        rod(wood,spoke(a,0,.109),spoke(a,.88,.112),.018)
    Y(gold,0,y+.449*r,0,.069,.164,.042)
start()
Y(white,0,1.275,0,.039,2.55)
Y(teal,0,.049,0,.36,.098,.201)
canopy(2.214,1.368,red)
save('parasol')

def palm(name,h):
    start()
    def trunk(t):return V((.13*h*(2*t-t*t*1.571),h*t,.037*h*t))
    for i in range(10):
        rod(oak if i%3 else wood,trunk(i*.1),trunk((i+1)*.1),h*(.056-i*.002),h*(.048-i*.002),7)
    center=trunk(1)
    for i in range(11):
        a=i*2.4
        length=.436*h*(.8+.226*cos(i*5))
        slope=.21 if i%2 else -.157
        direction=V((cos(a),0,sin(a)))
        transverse=V((-sin(a),0,cos(a)))
        def leaf(t,width,lift):
            return center+length*(direction*t+width*transverse+V((0,t*(1-t)*.903+t*slope+lift,0)))
        for s in S:
            spans=[(0,.019),(.247,.145),(.497,.17),(.514,.105),(.55,.163),(.766,.119),(1,.008)]
            pts=[leaf(t,0,.03) for t,w in spans]+[leaf(t,w*s,-.023) for t,w in spans]
            faces=[(i,i+1,i+8,i+7) for i in range(6)]
            geo([moss,jade,'56a946',teal][i%4],pts,faces+[f[::-1] for f in faces])
    for i in range(3):
        ball(bark,center.x+.139*sin(i*2.1),h-.139,center.z+.135*cos(i*2.1),.147,n=6)
    save(name)
palm('palm',4.13)
palm('palm_small',2.741)

def inflatable(colors,r,w,h,k=1,n=16):
    def slice_at(a):
        return [((r+w*cos(tau*i/8))*cos(a),h+w*sin(tau*i/8),k*(r+w*cos(tau*i/8))*sin(a)) for i in range(8)]
    for i in range(n):
        loft(colors[(i//2)%len(colors)],[slice_at(i*tau/n),slice_at((i+1)*tau/n)],False)
start()
inflatable([ivory,pink],.468,.149,.15)
for s in S:path(teal,[(s*.475,.28,-.114),(s*.475,.369,-.099),(s*.475,.369,.099),(s*.475,.28,.114)],.024)
save('pool_float')
start()
inflatable([gold,lemon],.821,.341,.341,1.19)
ball(lemon,0,.78,.811,.394,.551,.417)
ball(lemon,0,1.213,1.03,.546,.489,.526,n=9)
B(amber,0,1.109,1.553,.719,.221,.433,.091)
B(wine,0,1.088,1.776,.516,.034,.022)
for s in S:
    Z(ink,.203*s,1.328,1.487,.116,.073)
    Z(white,.203*s-.026,1.371,1.543,.04,.041,n=6)
    ball(lemon,.914*s,.583,0,.277,.241,.619,n=7)
    B(bark,.201*s,1.484,1.479,.277,.071,.064,a=.21*s)
rod(gold,(0,.377,-.927),(0,.819,-1.388),.268,.047)
save('pool_duck')
start()
for i in range(4):
    rod([red,sky,lime,pink][i],(-.297+.188*i,.078,-.798),(-.321+.176*i,.137,.92),.094,n=8)
    Z(teal,-.321+.176*i,.137,.924,.039,.018)
for s in S:B(ivory,0,.11,.43*s,.839,.231,.119,.077)
save('noodles')

def slide(kind):
    start()
    def pos(t,x,y):
        if kind=='curve':
            # 2 m centre radius, entry facing +Z, exit +X.
            a=t*pi/2
            return (1-(2-x)*cos(a),.75*(1-t)+y,-1+(2-x)*sin(a))
        if kind=='straight':return (x,1-t+y,4*t-2)
        return (x,.268*(1-t)**2+y,2*t-1)
    def strip(t):
        return [pos(t,x,y) for x,y in [(-.887,.676),(-.887,.325),(-.593,.046),(-.419,0),(.419,0),(.593,.046),(.887,.325),(.887,.676),(.758,.676),(.758,.382),(.501,.141),(-.501,.141),(-.758,.382),(-.758,.676)]]
    for i in range(8):
        t,u=i/8,(i+1)/8
        loft(sky if i%4 else teal,[strip(t),strip(u)],False)
        for s in S:rod(lemon if i%2 else ivory,pos(t,s*.818,.68),pos(u,s*.818,.68),.075,n=6)
    for a in [0,1]:
        geo(teal,strip(a),[tuple(reversed(range(14))) if a==0 else tuple(range(14))])
    save('slide_'+kind)
for kind in ['straight','curve','exit']:slide(kind)
start()
for s in S:
    for f in S:
        Y(teal,s*.907,2.014,f*.908,.071,4.028)
        for y in [.117,1.94,3.249]:Y(gold,s*.907,y,f*.908,.095,.133)
    for j in range(2):
        rod(iron,(s*.906,.143+j*1.53,-.906),(s*.906,1.67+j*1.53,.906),.04)
        rod(iron,(s*.906,1.67+j*1.53,-.906),(s*.906,.143+j*1.53,.906),.04)
    B(teal,s*.907,3.975,0,.094,.093,1.879)
B(sky,0,3.107,0,2,.186,2,.061)
for i in range(10):B(lemon,0,.189+.31*i,-1.039,.764,.058,.094)
for s in S:B(iron,.365*s,1.593,-1.039,.057,3.182,.113)
save('slide_tower')

start()
B(teal,0,.257,-.553,.621,.514,.932,.092)
B(white,0,.54,0,.624,.114,2.831,.051)
B(sky,0,.604,.143,.488,.031,2.389)
for j in range(3): B(lemon,0,.632,1.081+j*.088,.523,.03,.042)
for s in S:
    path(tin,[(s*.375,.046,-.953),(s*.375,1.151,-.953),(s*.375,1.139,-.093),(s*.375,.521,-.093)],.037)
for i in range(3): B(gold,0,.109+i*.177,-1.041,.763,.066,.216)
save('diving_board')
start()
for s in S:
    for f in S:
        rod(white,(s*.564,0,f*.548),(s*.328,1.812,f*.256),.049,n=5)
    B(red,.343*s,1.944,.034,.091,.087,.673)
    B(red,.338*s,1.788,.194,.067,.333,.072)
for j in range(5):B(white,0,.233+j*.272,.534-j*.052,.989-j*.071,.078,.106)
B(red,0,1.635,0,.863,.118,.783,.045)
B(red,0,1.97,-.334,.751,.734,.087,.057)
B(white,0,2.036,-.277,.374,.112,.048)
B(white,0,2.036,-.277,.113,.382,.049)
Y(tin,0,2.084,-.456,.032,1.642)
canopy(2.552,.933,red)
save('lifeguard_chair')

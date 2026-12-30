# The cabinet is a delinquent mechanical chicken. Folded legs live inside its plinth.
start(lemon)
B(ink,0,.08,0,1.72,.16,.88,.05)
B(wine,0,.414,0,1.63,.61,.82,.08)
B(red,0,.51,0,1.69,.5,.87,.06)
B(gold,0,.765,0,1.78,.09,.94,.04)
B(teal,0,1.35,-.405,1.65,1.15,.08)
B(ink,0,1.33,-.35,1.49,1.02,.04,.12)
B('~'+aqua,0,1.37,0,1.56,1.16,.78)
B(wine,0,1.97,0,1.81,.22,.96,.08)
B(gold,0,2.1,0,1.69,.08,.84)
B(red,0,2.14,0,1.56,.08,.74)
for s in S:
    B(teal,.79*s,1.34,.39,.114,1.12,.11)
    B(glow(lemon),.79*s,1.34,.448,.041,1,.016)
    for i in range(3):
        Z(glow(ivory),s*(.34+i*.192),1.977,.495,.048,.053,n=6)
    profile(ivory,s*.88,1.96,0,[(0,-.16),(s*.26,.08),(s*.12,.066),(s*.18,.26),(0,.17)],.23)
# Marquee: comb, eyes, a pointy beak and two independently pivoting eyebrows.
for x,y,a in [(-.15,2.4,.48),(0,2.44,0),(.15,2.39,-.6)]:
    B(red,x,y,0,.16,.32,.16,.073,a)
B(ivory,0,2.18,.24,.64,.5,.58,.134)
for s in S:
    Z(ink,.143*s,2.21,.544,.071,.055,n=7)
    Z(white,.143*s-.017,2.237,.576,.021,.01,n=5)
    part('browL' if s<0 else 'browR',(.15*s,2.327,.55))
    B(bark,.15*s,2.327,.55,.191,.058,.07,a=-s*.17)
    part()
Z(gold,0,2.08,.632,.145,.226,.04,4)
B(red,0,1.92,.535,.115,.194,.095,.05)
# Controls and hinged refund door.
B(ink,-.16,.425,.448,.89,.363,.05)
B(teal,-.16,.444,.482,.766,.237,.032)
B(glow(lemon),-.16,.529,.509,.657,.025,.017)
B(iron,.552,.485,.46,.271,.372,.092,.048)
Z(gold,.552,.53,.527,.104)
B(ink,.552,.53,.561,.028,.134,.036)
B(ink,-.23,.682,.53,1.12,.117,.27,.043)
Y(silver,-.534,.786,.583,.033,.202)
ball(red,-.534,.903,.583,.08,n=5)
Y(glow(lemon),.12,.764,.578,.1,.051)
for i in range(4):
    B(amber,-.63+i*.237,.178,.421,.126,.033,.019,a=.16)
for i in range(7):
    x=(i-3)*.199
    Z([pink,gold,jade,sky,violet,red,lime][i],x,.875+.047*(i%2),.036*(i%3),.145,.25,.086,5)
    Z(ivory,x,.875+.047*(i%2),.149+.036*(i%3),.09,.07,.023,5)
for s in S:
    B(silver,.55*s,1.49+s*.16,.4,.037,.26,.012,a=-.46)
    B(aqua,.48*s,1.48+s*.16,.4,.019,.164,.011,a=-.46)
part('claw',(0,1.87,0))
Y(iron,0,1.845,0,.055,.26)
Y(gold,0,1.718,0,.124,.112,.16)
for s in S:
    profile(silver,0,1.7,0,[(.055*s,0),(.14*s,.01),(.245*s,-.14),(.129*s,-.271),(.16*s,-.15)],.115)
for s in S:
    part('legL' if s<0 else 'legR',(.485*s,.75,0))
    path(gold,[(s*.485,.75,0),(s*.485,.45,-.13),(s*.485,.16,.05)],.056)
    for j in [-1,0,1]:
        rod(amber,(s*.485,.168,.05),(s*.485+j*.133,.098,.32-abs(j)*.06),.073,.032,5)
part('prize',(0,1.2,.12))
# A tiny lit hanger doubles as the transform for a client-provided weapon.
B(glow(lemon),0,1.2,-.31,.27,.034,.02)
save('box')
start(lemon)
for s in S:
    for f in S:
        B(gold,s*.79,.009,f*.48,.4,.018,.084)
        B(gold,s*.944,.009,f*.33,.09,.018,.22)
    for j in [-1,0,1]:
        B(glow(lemon),s*.347+j*.079,.015,.102,.044,.03,.231,0,yaw(j*.48))
    Y(glow(lemon),s*.347,.015,-.04,.098,.03)
save('box_spot')

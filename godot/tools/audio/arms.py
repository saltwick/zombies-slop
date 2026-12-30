from bank import *

# resonant body, duration, crack band, loudness offset
GUNS = dict(pistol=(115,.32,7900,0),smg=(151,.18,6100,-3),shotgun=(72,.72,5700,3),
            rifle=(102,.4,9200,1),ak=(89,.34,7200,0),minigun=(82,.22,6800,-3),
            golden=(101,.58,8300,3),deagle=(80,.51,8900,2),bigiron=(87,.56,10500,2),
            p90=(185,.14,9300,-4),famas=(133,.22,8500,-2),m60=(70,.4,6200,1),
            awp=(65,.94,11800,4),inlaws=(63,.73,5500,3),dualies=(154,.25,9500,-2),yeet=(192,.16,5100,-2))


def report(k):
    f,d,hi,_ = GUNS[k]
    f *= rng.uniform(.95,1.05)
    crack = noise(.059,1300,hi,5,.00018)
    body = mix(1.2*noise(d,80,2300,7),.8*noise(d*.94,50,440,4),
               .87*fm(d*.72,f*2.7,f*.52,1.28,1.44),.55*latch(f*4))
    parts = [crack, (.002,body),(.045,.22*noise(d,250,3400,6))]
    match k:
        case 'pistol': parts += [(.047,.33*latch(1650)),(.088,.21*noise(.11,430,2100))]
        case 'smg': parts += [(.037,.49*latch(1030)),(.027,.51*throat(.197,154,73,'aoum',.82))]
        case 'shotgun': parts += [(.017,.78*blast(.39)),(.34,noise(.14,310,3100,3,.031)*.28),
                                  (.44,.37*latch(405)),(.59,.47*latch(635))]
        case 'rifle': parts += [(.134,.25*crack),(.193,.12*body)]
        case 'ak': parts += [(.03,.45*modal(.16,399)),(.095,.3*latch(710)),(.047,.25*modal(.18,1690))]
        case 'minigun': parts += [.39*fm(.23,318,420,1.5,.51,1),.52*noise(.23,230,1690,1.47),(.051,.58*latch(682))]
        case 'golden': parts += [(.055,.54*modal(1.11,648,(1,1.82,2.38,4.1)),(.042,.32*modal(.73,1304)))]
        case 'deagle': parts += [(.025,.52*modal(.34,312,(1,2.22,3.9))),(.124,.41*latch(922))]
        case 'bigiron': parts += [(.089,.17*fm(.49,2410,550,.21,1,3,.03)),(.21,.23*body),
                                  (.37,.12*body),(.45,.29*latch(1210))]
        case 'p90': parts += [(.016,.66*noise(.161,2800,10500,2)),(.048,.43*latch(1280))]
        case 'famas': parts += [(.017,.23*fm(.2,h,h*.96,1,2,4)) for h in (440,554)]
        case 'm60': parts += [(.054,.4*debris(.093,1320,7))]
        case 'awp': parts += [(.21,.34*body),(.53,.18*body),(.42,.34*latch(598)),(.64,.3*noise(.2,570,3500)),
                              (.72,.39*latch(1100)),(.89,.48*latch(470))]
        case 'inlaws': parts += [(.041,blast(.62,77)),(.31,.39*latch(1930)),(.49,.36*latch(2100))]
        case 'dualies': parts += [(.024,.57*modal(.13,1380))]
        case 'yeet': parts += [(.031,.63*debris(.063,1100,5))]
    return room(mix(*parts),d*.77+.11,.26)


def honk():
    f = rng.uniform(275,350)
    return mix(*[mix(fm(.104,f*.6,f*r,2.2,1,.42,.009),
                     (.079,fm(.34,f*r,f*r*.68,2,1,1.6,.02,.025))) for r in (1,1.047)],
               .32*throat(.39,f,f*.82,'ae',.14))


def swarm():
    return mix(*(fm(.75,h,h*rng.uniform(1.12,1.75),2,2,1,.01,.06) for h in [165,183,188,205,234]))


def special(k):
    f = rng.uniform(.94,1.06)
    match k:
        case 'crossbow': return mix(.25*noise(.38,720,5200),.48*pluck(.48,114*f,.97),latch(512))
        case 'raygun': return mix(blast(.37),fm(.43,117*f,118,3,1.93,.44),(.31,.61*modal(.58,1397,(1,2,3.92))))
        case 'goose': return mix(.62*blast(.48),(.03,honk()))
        case 'voidstaff': return mix(knock(117,.69),throat(.18,104,296,'uo'),(.126,pop(387)),(.135,blast(.51)),(.17,.53*grains(fm(.18,210,871),.52,13,.1)))
        case 'blade': return mix(latch(1420),(.034,modal(.46,1470)),(.053,noise(.19,1100,9100,3,.04)))
        case 'seeker': return mix(blast(.47),(.034,fm(.63,110*f,1310,2,1.9,2)),(.16,noise(.43,380,3400,2,.08)*.41))
        case 'gust': return mix(.4*noise(.62,60,370),*[ (i*.06,throat(.13,(156-i*11)*f,64,'ou',.82)) for i in range(9)])
        case 'freezer': return mix(.62*noise(.49,1900,10800),debris(.44,2360),fm(.47,2220,2830,.4))
        case 'hole': return mix(.44*noise(.96,50,750,2,.14),fm(1.2,483*f,33,2,1.51,2),knock(124,.84))
        case 'bees': return mix(pop(),swarm())
        case 'shrink': return mix(pop(622),fm(.48,193*f,3100,1,1.92,2),(.08,.6*fm(.34,439,2882)))
        case 'shield': return mix(noise(.34,180,3100),.56*modal(.59,417),*( (.054*i,noise(.065,340,1200)*.5) for i in range(6)))
        case 'cards': return mix(.65*noise(.16,1300,9000,3,.015),latch(1450),(.041,.4*fm(.23,570,1180)))
        case 'violet': return mix(noise(.55,100,1300,2,.016),knock(141,.66),fm(.52,285*f,240,1.2),fm(.54,425*f,378))
        case 'flame'|'flamethrower': return mix(latch(720),noise(.37,75,1760,2),noise(.32,510,3300))
        case _: raise ValueError(k)


def build():
    for k in order('WEAPONS'):
        if k in GUNS:
            add(k,'gun',lambda: report(k),4,GUNS[k][-1],wav=GUNS[k][1]<.42)
        else:
            add(k,'gun',lambda: room(special(k),.34,.14),3)
    alias('cards','cardDraw')
    alias('shield','shieldThrow')
    for family,base in dict(handgun=870,smg=1140,rifle=650,shotgun=453,lmg=342,sniper=540,
                            wonder=1750,launcher=402,melee=1210,special=1320).items():
        for idx,stage in enumerate(('out','in','bolt')):
            def mechanism():
                f = base*[1,.71,1.42][idx]
                return mix(latch(f),(.022,.37*noise(.18,310,4200,3,.018)),
                           (.095 if idx<2 else .044,latch(f*.63)),(.06,.5*knock(base*.28,.093)))
            add('reload_'+family+'_'+stage,'mechanism',mechanism,2)
            alias('reload_'+family+'_'+stage,'reload_'+stage+'_'+family)
            if family in ('handgun','lmg'):
                alias('reload_'+family+'_'+stage,'reload_'+('pistol' if family=='handgun' else 'heavy')+'_'+stage)
    add('reload','mechanism',lambda: mix(latch(),(.19,noise(.28,535,3810)),(.41,latch(364)),(.71,latch(915))),3)
    add('empty','mechanism',lambda: mix(latch(1670),(.032,.6*latch(863))),3,wav=True)
    add('equip','mechanism',lambda: mix(noise(.2,260,2900),(.081,latch(750))),3)
    for k in order('KNIVES'):
        f = 1260+order('KNIVES').index(k)*161
        add('knife_'+k,'mechanism',lambda: mix(noise(.19,410,6200,2,.04),.38*modal(.33,f),(.085,latch(f))),2)
    for k,fn in {
        'melee': lambda: mix(.31*noise(.11),noise(.24,190,2200,3,.073),(.063,.33*fm(.18,593,185))),
        'knifeStab': lambda: mix(noise(.23,230,1820,2,.057),(.144,knock()),(.15,noise(.15))),
        'knifeFlick': lambda: mix(latch(1850),(.039,latch(2670))),
        'knifeDraw': lambda: mix(noise(.21,1000,8100),.38*modal(.47,2330),(.043,latch(1630))),
        'knifeSpin': lambda: mix(noise(.18,500,6700,2,.035),.23*fm(.15,1300,2100)),
        'shieldPing': lambda: mix(latch(1590),modal(.81,1060,(1,1.5,2.42))),
        'shieldBlock': lambda: mix(knock(),modal(.36,389)),
        'shieldCatch': lambda: mix(latch(),modal(.69,551)),
        'yeetThrow': lambda: mix(noise(.34),(.28,bells([74,76,80,81,85],.048,.12))),
        'gunbreak': lambda: mix(knock(),debris(.55,1550,21)),
        'lock': lambda: bells([83,90],.08,.19),
        'gumStretch': lambda: mix(fm(.21,127,680,2,1.22,1),.3*noise(.22)),
        'gumSnap': lambda: mix(pop(806),knock(338,.23)),
        'gumBoing': lambda: mix(fm(.49,290,110,2,1,3,.22),.25*pluck(.36,104)),
        'gumPunch': lambda: mix(knock(),noise(.117),pop()),
        'gumWind': lambda: mix(*[(i*.043,throat(.089,124+29*i,159+37*i)) for i in range(6)]),
        'gumEat': lambda: mix(debris(.51,421),(.51,throat(.54,156,65,'aou'))),
        'beeswarm': swarm,'honk': honk,
    }.items():
        add(k,'player' if k=='honk' else 'mechanism',fn,3,2,wav=k=='melee')
    alias('blade','bladeAir')
    alias('reload','load')
    alias('knifeFlick','pin')
    alias('melee','throw')
    for k,f in [('hit',570),('headshot',909),('kill',1206)]:
        add(k,'confirm',lambda: mix(pop(f,.083),.38*noise(.107,1460,6500),
            (.029,.42*modal(.154,f*1.63) if k!='hit' else .34*knock(228,.09))),4,0 if k=='hit' else 2,wav=True)
    alias('hit','flesh')
    alias('kill','kill_confirm')

    for source,cues in {
        'reload_rifle_out':['mag_out','break_open','dump','cylinder_open'],
        'reload_rifle_in':['mag_in','shell_in','belt','lid','cylinder_shut','break_shut'],
        'reload_rifle_bolt':['pump_back','bolt_back','slide_back','bolt_up'],
        'knifeFlick':['pump_home','bolt_home','slide_home','rattle','eject'],
        'load':['print'],'lock':['power_up'],
    }.items():
        for cue in cues:
            alias('reload' if source=='load' else source,'gun_'+cue)

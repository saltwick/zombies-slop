from bank import *
from actors import gibberish, pulse, step, growl


def sting(notes, dt=.136, bass=43, d=.93):
    return room(mix(knock(),.61*bells(notes,dt,d),fm(len(notes)*dt+d*.64,hz(bass),index=1.2,ratio=2),
                    *[(i*dt,.32*fm(d,hz(n-12),index=.91,ratio=2,decay=3,attack=.016))
                      for i,n in enumerate(notes)]),.72,.23)


def vending(i):
    f = [118,337,205,173,263,336,222,149,426][i]
    vowels = ['ouma','iei','aam','ome','uea','mai','auo','mau','ioa'][i]
    return mix(latch(910),(.04,pop(690)),(.09,throat(.26,f*.6,f,vowels[:2],.24)),
               (.28,throat(.35,f,f*(.51+i*.12),vowels,.42)),(.49,.36*pop(f*2)))


def motor():
    return mix(fm(3.68,92,102,2.1,2,.52,.046),.22*noise(3.7,152,1600,.24,.12),
               (.29,.42*fm(1.41,682,910,1.32,1.6,.7,.071,.02)),
               (1.97,.42*fm(1.26,928,373,1.4,1.86,.71,.03)))


def wash():
    return mix(*[(i*.186,noise(.28,570,4110,2,.08)) for i in range(8)],
               .32*grains(pop(670),1.6,57,.071),.46*fm(1.62,91,118,2,1.64,.66,.071,.046))


def horn(f,d):
    return mix(*[fm(d,f*r,f*r*.97,2.21,1,.48,.008,.006) for r in (1,1.012,1.25)],.15*noise(d))


def scoreboard():
    return mix(*[(i*.071,latch(460+i*27)) for i in range(8)],(.41,knock()),
               (.07,.52*fm(.41,1920,2130,.25,1.4,1,.018,.028)),(.25,.39*noise(.19,1600,3400)),
               (.46,horn(349,.14)),(.615,horn(466,.39)))


def build():
    for k,fn in {
        'points':lambda:mix(.4*latch(1420),modal(.127,1834)), 'buy':lambda:mix(latch(),bells([78,85,88],.053,.286)),
        'deny':lambda:mix(fm(.16,158,111,2),(.11,fm(.19,146,94,2))),
        'door':lambda:mix(knock(128,.54),debris(.83,283,24),(.152,.51*fm(.73,152,71,2,2,1.2,.15,.083))),
        'box_roll':lambda:mix(modal(.24,2025),(.086,latch(750)),(.19,motor()),(3.63,knock(310))),
        'box_ready':lambda:mix(knock(302),(.058,modal(.23,390)),(.168,latch(820))),
        'box_leave':lambda:mix(*[(.25*i,mix(step('wood'),fm(.22,210+i%2*70,119,1.6))) for i in range(6)]),
        'crateOpen':lambda:mix(knock(),latch(),(.146,latch(511)),(.197,noise(.43,320,4400,2,.123))),
        'crateTick':lambda:mix(latch(1390),pop(721,.05)),
        'altar':lambda:sting([65,72,76,82]),'bench':lambda:mix(latch(423),(.21,latch(624)),(.37,modal(.48,1209))),
        'machine_in':lambda:mix(latch(225),fm(.64,86,314,2,1.7,1),(.39,knock())),
        'machine_work':wash,
        'machine_out':lambda:mix(knock(),(.043,modal(.91,1530))),
        'quest_done':lambda:sting([62,69,72,78,86],.112,38),
        'tier_up':lambda:sting([65,77,80,84],.071,41,.51),
        'duck':lambda:mix(fm(.132,634,1350,2,1,1),(.093,fm(.167,1290,453,2,1,2))),
        'toilet':lambda:mix(noise(2.68,97,2600,2,.014),*[ (i*.086,fm(.19,rng.uniform(129,371),520)) for i in range(27)]),
        'rune':lambda:bells([74,77,82],.161,1.34),'tether':lambda:mix(*[(i*.096,mix(latch(),fm(.42,203,741))) for i in range(5)]),
    }.items():
        fast = k in ('crateTick','points','buy','deny','door','duck')
        add(k,'reward',fn,3 if fast else 1,-8 if k in ('points','crateTick') else 0,wav=fast,cooldown_ms=35 if fast else 145)
    for target,names in {'box_roll':['box'],'quest_done':['quest'],'tier_up':['tier'],
                         'crateTick':['crate_tick'],'points':['points_tick']}.items():
        alias(target,*names)
    add('machine','moment',lambda:mix(latch(470),(.16,wash()),(1.81,knock()),(1.92,modal(1.16,1530))))
    alias('machine','pack')
    add('poweron','moment',lambda:room(mix(knock(125,.48),latch(483),(.087,fm(1.63,39,218,2.35,2,.26)),
        (.37,grains(noise(.2),1.1,61,.031)*.23),(1.42,blast(1.27)),(1.47,sting([62,69,78,81],.088,38,1.89))),1.13,.31))
    alias('poweron','power_on')
    for i,k in enumerate(['jug','speed','dtap','revive','stam','mana','bounce','magnet','luck']):
        add('perk_'+k,'reward',lambda:vending(i),2)
    alias('perk_jug','perk')
    for i,k in enumerate(json.loads((ROOT/'data/powerups.json').read_text())):
        notes = [76,83]
        add('powerup_'+k,'reward',lambda:mix(pop(315+i*84),bells(notes,.153,.48),(.29,.23*fm(.28,283+i*29,195,1,2))))
    alias('powerup_maxammo','powerup')
    for i,k in enumerate(order('TIERS')):
        add('crate_'+k,'reward',lambda:sting([69,76,81,84,88,93,100][:2+i],.078,45,.4+i*.19),gain=i*.65)
    alias('crate_rare','crateWin')
    alias('crate_bananas','crateGold')
    for i,k in enumerate(['mild','spicy','unhinged']):
        add('glow_'+k,'reward',lambda:mix(noise(.22)*.25,sting([70,77,81,84,89,93,96][:3+2*i],.091,46,.64+i*.22),
                                         (.21,gibberish(320,1+i)*(.09+.19*i))),gain=i)
    for i,k in enumerate(['hover','click','back','ready','start']):
        add('ui_'+k,'ui',lambda:mix(pop([740,480,320,660,840][i],.09),
                                    .41*bells([[83],[78],[72,67],[76,83],[76,81,88]][i],.06,.14+i*.042)),3,-5 if i==0 else 0,wav=True)
        alias('ui_'+k,k)
    alias('ui_ready','countdown')
    for k,notes,dt,bass in [('roundend',[76,72,66,69],.23,38),
                             ('over',[67,66,59,62,56,55],.298,31),('win',[62,69,78,79,83,81,86],.177,38)]:
        add(k,'moment',lambda:sting(notes,dt,bass,1.91))
    add('round','moment',scoreboard)
    add('monster','moment',lambda:mix(horn(349,.19),(.17,horn(349,.53))))
    alias('over','game_over')
    alias('round','round_start')
    alias('roundend','round_end')
    add('hound_round','moment',lambda:mix(horn(253,.64),(.73,horn(212,.66)),(1.34,growl(247,.88,1.79,'uao'))))
    add('boom','gun',lambda:room(blast(1.37),1.11,.28),4,3)
    add('nade_bounce','foley',lambda:mix(latch(695),(.07,modal(.183,425))),3)
    cards()


def cards():
    for k,fn in {
        'Shuffle':lambda:mix(*[(.028*i,noise(.071,1260,8100)) for i in range(24)],(.71,knock())),
        'Debt':lambda:mix(bells([95,92,88,81,72],.067,.33),(.26,fm(.41,428,93,2))),
        'Mat':lambda:mix(step('carpet'),(.143,knock()),(.24,modal(.35,1560))),
        'Clamp':lambda:mix(*[(i*.095,latch(332)) for i in range(3)],(.27,fm(.36,950,690,1))),
        'Heal':lambda:mix(pulse(),(.46,bells([77,84],.09,.84))),
        'Bill':lambda:mix(blast(.57),*[ (i*.051,fm(.24,2410-i*130,321,2)) for i in range(7)]),
        'Bunny':lambda:mix(pop(916),(.091,fm(.136,930,1990,1,1,1))),
        'Moth':lambda:mix(*[(i*.065,noise(.072,340,1520)) for i in range(9)],(.23,bells([80,85]))),
        'Zap':lambda:mix(noise(.16),fm(.24,1940,370,2,1.45)),
        'Kettle':lambda:mix(noise(1.13,360,6150,1,.1),fm(1.17,672,2360,1,2,1)),
        'Spit':lambda:mix(noise(.34),throat(.31,226,86,'au')),
        'Gary':lambda:mix(fm(1.24,124,312,1),(.61,growl(224,1.74,.39,'aou'))),
        'Rent':lambda:mix(*[(i*.58,knock(94,.63)) for i in range(4)],fm(2.54,49,87,1.5)),
        'RentHit':lambda:mix(blast(1.85),(.089,blast(.84)),bells([57,61,64,69],.028,2.21))
    }.items():
        add('card'+k,'magic',fn,2)
    alias('cardHeal','cardNurse')

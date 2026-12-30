from bank import *

SURFACES = {'wood':(176,2850),'stone':(231,4120),'tile':(393,7300),'water':(195,4200),
            'carpet':(123,1280),'metal':(460,8100),'ice':(311,9230)}


def step(k):
    f,hi = SURFACES[k]
    f *= rng.uniform(.83,1.13)
    parts = [knock(f,.154),.4*noise(.103,85,hi), (rng.uniform(.048,.085),.26*noise(.119,170,hi))]
    if k=='water':
        parts += [(.04,.32*grains(noise(.2,610,6700),.245,27)),
                  *[(rng.random()*.109,.26*fm(.108,rng.uniform(312,766),1110)) for _ in range(5)]]
    elif k=='ice':
        parts += [.45*debris(.138,1570,7),.28*fm(.21,2100,1580)]
    elif k=='wood':
        parts += [.51*modal(.218,f,(1,2.36,3.64)),(.052,.13*fm(.112,720,1030,1))]
    elif k=='metal':
        parts += [.65*modal(.42,f,(1,1.77,2.5,4.22)),(.044,.22*latch(810))]
    elif k=='tile':
        parts += [.31*modal(.174,f*2.2),(.046,.21*fm(.106,1040,1090,1.11))]
    elif k=='stone':
        parts += [.2*debris(.104,673,5)]
    return mix(*parts)


def gibberish(f=142,n=6):
    layers = []
    at = 0
    for i in range(n):
        h = f*rng.uniform(.73,1.44)
        d = rng.uniform(.09,.24)
        layers += [(at,throat(d,h,h*rng.uniform(.69,1.7),rng.choice(['ma','ou','ee','am','eo','ai']),.29)),
                   (at,.11*noise(.049,1200,7200))]
        at += d*.91
    return mix(*layers)


def pulse():
    return mix(knock(123),(.189,.76*knock(94)))


def heart():
    return mix(pulse(),.13*fm(.7,290,312,1.2,1.49),.12*fm(.7,331,310))


def growl(f=80,d=1.2,end=.59,vowels='oaum'):
    f *= rng.uniform(.81,1.17)
    return room(mix(throat(d,f,f*end,vowels,.73),.29*noise(d,67,1200,2,.019),
                    (.018,.42*throat(d*.95,f*.74,f*.67,'ou',.68))),.44,.11)


def bark():
    f = rng.uniform(176,248)
    return mix(throat(.173,f*.7,f*1.63,'ua',.59),(.108,throat(.26,f*1.53,f*.71,'ao',.61)),noise(.13)*.25)


def stomp():
    return mix(blast(.62,76),(.144,knock(94,.51)),(.052,debris(.39,335)))


def wind(d=.84):
    return mix(throat(d,92,338,'uoae',.57),noise(d,390,3420,.32,d*.81),.37*knock())


def build():
    for k in SURFACES:
        add('step_'+k,'foley',lambda:step(k),5,wav=True)
        alias('step_'+k,'step/'+k)
    alias('step_stone','step')
    for k,fn in {
        'jump':lambda:mix(noise(.28,160,2500,3,.022),.4*fm(.19,95,179),.32*step('carpet')),
        'land':lambda:mix(step('stone'),(.028,step('wood')),knock(124,.33)),
        'slide':lambda:mix(noise(.68,250,5100,2,.023),.29*grains(step('stone'),.58,31),knock()),
        'spawn':lambda:mix(knock(120,.42),noise(.81,110,1860,2,.018),grains(step('stone'),.63,18)*.41),
        'board':lambda:mix(step('wood'),(.159,step('wood')),latch(420),(.17,latch(307))),
        'break':lambda:mix(noise(.34),debris(.27,381,12),knock(337,.26)),
        'skate':lambda:mix(noise(.58,860,6300,2),.18*fm(.54,1890,1220),debris(.39,1960)),
    }.items():
        add(k,'foley',fn,4,5 if k in ('land','break','board') else 1)
    alias('break','window_tear')
    alias('spawn','spawn_dirt')
    for k,fn in {
        'hurt':lambda:mix(knock(),throat(.31,rng.uniform(138,253),99,'aeo',.5)),
        'down':lambda:mix(throat(1.27,282,54,'aeum'),(.24,pulse()),fm(.92,497,56,1.3)),
        'grunt':lambda:gibberish(157,2),
        'dance':lambda:mix(knock(),(.16,latch(810)),(.31,knock()),(.402,gibberish(246,3))),
        'heartbeat':pulse,
        'revive':lambda:mix(pulse(),(.21,bells([62,69,78,81])),(.46,throat(.43,152,302,'uea',.15))),
    }.items():
        add(k,'player',fn,3,-3 if k=='heartbeat' else 2)
    alias('heartbeat','shade')
    alias('down','downed')
    alias('grunt','chatter')
    for k,fn in {
        'walker':lambda:growl(96,1.47),'runner':lambda:growl(205,.83,1.52,'uea'),
        'brute':lambda:growl(58,1.88,.68,'aou'),'hound':bark,'spitter':lambda:growl(177,.94,.51,'aieo'),
        'boss':lambda:growl(53,2.06,.72,'oao'),'llama':lambda:gibberish(277,5),'dummy':gibberish,
        'heart':heart,
    }.items():
        add('groan_'+k,'creature',fn,4)
    for k,target in dict(groan='walker',scream='runner',roar='boss',hound='hound',dummy='dummy',heart='heart').items():
        alias('groan_'+target,k)
    for k,fn in {
        'windup':lambda:mix(wind(.385),.36*fm(.29,551,990,1,1.4,1.3)),
        'attack':lambda:mix(noise(.23,260,5400,3,.03),knock(294),(.062,growl(140,.2))),
        'death':lambda:mix(growl(143,.61,.36,'aom'),(.13,noise(.3)*.44)),
        'spit':lambda:mix(throat(.4,197,75,'uo'),*[ (i*.068,pop(369+i*104)) for i in range(5)]),
        'brute_step':lambda:mix(step('stone'),knock(98,.45),(.031,.31*debris(.22,470))),
        'hound_windup':lambda:mix(bark(),(.14,bark())),
        'llamaSpawn':lambda:mix(growl(117,1.7),(.12,gibberish(236,8)),(.39,fm(.78,298,590,1,2,2,.04,.075))),
        'charge':lambda:mix(*[(i*.31+j,step('stone')) for i in range(5) for j in (0,.088,.159)]),
        'stomp':stomp,'slam':lambda:room(stomp(),1.04,.33),
        'llamaDeath':lambda:mix(blast(),debris(1.26,1260,29),(.23,throat(1.31,512,84,'eaom'))),
        'squeak':lambda:mix(fm(.111,1010,2120,1,2,1),(.082,fm(.164,2100,764,1.42))),
    }.items():
        add(k,'creature' if k in ('death','brute_step','squeak','attack') else 'danger',fn,3)
    alias('windup','attack_windup','zombie_windup')
    alias('death','zombie_death')
    rot()


def rot():
    for k,fn in {
        'Step':lambda:mix(knock(84,.59),noise(.53,48,790),.25*debris(.203)),
        'Paw':lambda:mix(step('stone'),knock(122,.42)),
        'Breath':lambda:mix(wind(.88),(.99,growl(62,1.54)),(1.2,.5*grains(pop(),.52,16))),
        'Growl':lambda:growl(47,1.74),'Wind':wind,
        'Scream':lambda:mix(growl(98,2.1),growl(508,1.88,.66,'aei'),(.062,growl(577,2,.58,'eoa'))),
        'Crack':lambda:mix(debris(1.32,726,33),.32*noise(1.49,150,1500,2)),
        'Tear':lambda:mix(noise(.89),grains(step('wood'),.76,24),growl(99,.88)),
        'Heart':heart,'Paws':lambda:mix(wind(.68),*[(.154*i,step('metal')) for i in range(4)]),
        'Rush':lambda:mix(growl(134,1.31),noise(1.26,140,1560,2),*[(.154*i,knock()) for i in range(8)]),
        'Wall':stomp,'Maw':lambda:mix(wind(1.11),debris(.79,260,13),fm(.96,66,141)),
        'Inhale':lambda:mix(noise(1.18,142,2880,1.1,.17),throat(1.26,59,116,'mua'),fm(1.24,202,423)),
        'Charge':lambda:mix(fm(1.2,117,1032,2,1.4,.51),fm(1.2,120,1066,1,1.82,.5),wind(1.2)),
        'Hum':lambda:mix(fm(1.19,98,100,2,1.83,1),fm(1.17,148,139,1,2.2,1),.23*noise(1.15,730,4620,1)),
        'Ring':lambda:mix(knock(),noise(.77),fm(.61,62,431,2,2,1.22)),
        'Swipe':lambda:mix(noise(.48,226,3700,2,.125),throat(.36,260,65,'ao')),
        'Throw':lambda:mix(wind(.53),(.42,noise(.51)),debris(.49,390)),
        'Warn':lambda:mix(fm(.15,740,740,1,2,1),(.121,fm(.26,554,554,1.3))),
        'Hearts':lambda:mix(heart(),bells([59,56,55],.29,1.46),growl(61,1.62)),
        'Shield':lambda:mix(blast(),debris(.85,2290,39),growl(282,1.26)),
        'Rise':lambda:mix(blast(3),wind(3.45),*[ (.39*i,knock(103,.54)) for i in range(10)],(3.3,growl(340,1.54))),
        'Rage':lambda:mix(growl(256,2.43,.47,'aoa'),growl(74,2.23),blast(1.94)),
        'Rain':lambda:mix(growl(126,1.2),*[(i*.136,fm(.82,1880-i*129,226)) for i in range(7)]),
        'Die':lambda:mix(growl(195,4.37,.16,'aeoum'),growl(73,4.1),debris(3.9,664,41),(4.12,blast(1.34))),
    }.items():
        low = k in ('Step','Paw','Breath','Growl','Heart','Inhale','Hum')
        add('rot'+k,'boss',lambda:room(fn(),.74,.18),3 if low else 1,-8 if low else 0,priority=55 if low else 99)

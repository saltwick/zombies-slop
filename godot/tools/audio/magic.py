from bank import *

SCHOOLS = {
    'fire': ['fireball','fire_wall','mini_nuke','combustion'],
    'ice': ['frost_shot','freeze','ice_lance','slip_n_slay'],
    'lightning': ['chain_lightning','thunderclap','lightning_sprint','storm'],
    'holy': ['smite','halo','guardian_angel','mass_revive'],
    'toon': ['anvil','pocket_hole','boxing_glove','heavy_drop'],
    'shield': ['bubble','shove_it','return_to_sender','hamster_ball'],
}

REACTIONS = {
    'steam_bath':('fire','ice'),'live_water':('lightning','water'),'big_freeze':('ice','water'),
    'fanned_flames':('lightning','fire'),'holy_fire':('holy','fire'),'hole_geyser':('toon','fire'),
    'tesla_dome':('lightning','shield'),'flaming_dome':('fire','shield'),'speed_ball':('ice','shield'),
    'shatter':('ice','fire'),'paper_planes':('toon','lightning'),'overcharge':('water','lightning'),
}


def texture(k,d,i):
    f = [220,294,164,370][i]
    match k:
        case 'fire':
            return mix(noise(d,61,720,1),.31*noise(d,340,3420,1),.43*grains(pop(f*2),d,int(18*d+3),.023))
        case 'ice':
            return mix(.24*noise(d,2200,8230,2),.49*debris(d*.68,2230,round(d*8)+3),
                       *[(j*.045,modal(d,f*r,(1,1.47,3.39))) for j,r in enumerate([5,6.01,9])])
        case 'lightning':
            return mix(fm(d,2*f,f*1.3,4.5,3.51,2,.001,.15),.68*grains(noise(.1,720,9200),d,int(38*d+5),.025),
                       *[(j*.034,noise(.043,670,10230)) for j in range(4)])
        case 'holy':
            return mix(*[fm(d,f*r,index=.5,ratio=2,decay=1.6,attack=.012,vibrato=.005) for r in [1,1.5,2.01]],
                       .69*throat(d,f*1.5,f*1.51,'uoa',.06),.5*modal(d,f*4))
        case 'toon':
            return mix(fm(d,1.5*f,f*.62,2,1,2,.001,.24),.29*pluck(d,f),(.06,.54*pop(f*2)))
        case 'shield':
            return mix(modal(d,1.5*f,(1,2.1,2.4,3.19)),fm(d,f*.5,f,1.5,2,1.1),noise(d,60,420,2)*.42)
        case 'water':
            return mix(noise(d,280,3780,1),.51*grains(fm(.17,460,1060),d,int(21*d+3),.121))


def sustain(k,i=0,d=3):
    return wrap(mix(*[(j*d/6,texture(k,d*.41,i)) for j in range(6)]),d)


def spell(k,i,stage):
    f = [183,247,131,330][i]*rng.uniform(.94,1.06)
    if stage=='loop':
        return sustain(k,i)
    if stage=='end':
        return mix(pop(f),.36*texture(k,.31,i),fm(.35,f*3,f*.6,1))
    if stage=='cast':
        d = [ .29,.45,.58,.74 ][i]
        parts = [pop(f),texture(k,d,i),.67*fm(d,f,f*(i+2),1.31,1.5,1.2)]
        if k=='toon' and i==0:
            parts += [fm(.68,2180,314,.34,2,1)]
        if k=='fire' and i==2:
            parts += [fm(2.18,57,718,1.5,2,.29),noise(2.17,48,810,.24,1.98)*.64]
        return mix(*parts)
    parts = [knock(),texture(k,.56+i*.15,i),noise(.087,620,8340)*.56]
    if k=='toon':
        parts += [[modal(1.31,393),fm(.97,508,42,1.8),knock(264,.37),bells([52,53,56,57,64,71],.014,1.19)][i]]
    if k=='fire' or k=='lightning' and i==1:
        parts += [blast(.63+i*.39)]
    if k=='ice':
        parts += [debris(.42,2510,16)]
    return room(mix(*parts),.58,.19)


def build():
    add('blip','magic',lambda:mix(pop(617),.46*noise(.127,1760,9100),(.026,debris(.124,2110,5))),3,3,wav=True)
    add('blip_land','magic',lambda:mix(knock(),fm(.106,684,1780,2,1,1),(.077,fm(.137,1590,523,1.4))),3,wav=True)
    alias('blip','blink')
    for k,names in SCHOOLS.items():
        for i,name in enumerate(names):
            for stage in ['cast','loop','impact','end']:
                key = name+'_'+stage
                loop = stage=='loop'
                add(key,'sustain' if loop else 'magic',lambda:spell(k,i,stage),1 if stage in ('loop','end') else 2,
                    (2+i if stage=='impact' else 0),loop=loop)
                if stage=='cast':
                    alias(key,name)
                if i==3:
                    alias(key,k+'_capstone_'+stage)
    for i,(name,(a,b)) in enumerate(REACTIONS.items()):
        add('react_'+name,'magic',lambda:mix(knock(),texture(a,.56,i%4),(.067,texture(b,.67,(i+1)%4))),2,2)
    for i,k in enumerate(['fire','ice','water','live_water','holy','hole']):
        add('surface_'+k,'sustain',lambda:mix(sustain('lightning',2),sustain('water')) if k=='live_water'
            else sustain('toon' if k=='hole' else k,i%4),loop=True)
    alias('surface_fire','flame_loop','flame')
    alias('ice_lance_impact','iceCrack')
    alias('frost_shot_cast','ice')
    alias('thunderclap_impact','gale')
    alias('pocket_hole_cast','time')
    alias('beeswarm','rats')
    alias('react_big_freeze','react_water_on_ice')
    alias('react_shatter','react_shatter_cold')
    alias('react_holy_fire','react_fire_on_holy')
    alias('surface_fire','surface_holy_fire','surface_flame_dome')
    alias('surface_live_water','surface_tesla_dome')
    add('box_idle','sustain',lambda:wrap(mix(fm(4.3,61,62,2,2,1,.3),
        (.97,noise(3.7,240,820,1,.32)),(2.6,.29*latch(484))),4),loop=True)
    alias('box_idle','hum')
    for source,key in [('fire_wall','firewall'),('freeze','snowball'),('combustion','chain_reaction'),
                       ('slip_n_slay','thin_ice'),('mass_revive','get_up_all'),('heavy_drop','heavy_things'),
                       ('hamster_ball','hamster')]:
        alias(source+'_cast',key)
        for suffix in ('_cast','_loop','_impact','_end'):
            alias(source+suffix,key+suffix)
    alias('surface_water','surface_steam','surface_gas')
    alias('bubble_loop','surface_bubble')
    add('react_gas_bang','magic',lambda:mix(blast(.88),(.12,texture('fire',.81,2))),2,3)

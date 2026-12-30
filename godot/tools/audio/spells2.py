"""Sounds of the reworked spells: rush, toon trouble, ward, vortex, ice wall. Alone:
OPENBLAS_NUM_THREADS=1 .builds/venv/bin/python tools/audio/spells2.py   renders just these cues, puts just their rows into data/sounds.json
and prints length, loudness and 4x peak of every file."""
from bank import *


def lfo(d, rate, lo=0., hi=1., phase=0.):
    return lo + (hi-lo)*(.5+.5*np.sin(TAU*rate*tvec(d)+phase))


def ramp(d, *points):
    t = tvec(d)
    return np.interp(t, [p[0]*d for p in points], [p[1] for p in points])


def zap(d=.18, lo=900, hi=9000, n=9):
    return mix(.8*grains(noise(.1,lo,hi),d,n,.02), .5*fm(d,340,90,5,3.3,3), *[(rng.uniform(0,d*.7),.7*noise(.03,lo*1.5,hi)) for _ in range(3)])


# ---- rush ----
def rush_cast():
    return mix(fm(.42,120,640,2.2,1.5,.8,.02), .8*zap(.36,900,9500,16), (.05,.5*noise(.36,700,5200,.6,.18)))


def rush_impact():
    d = .95
    wind = noise(d,300,3800,1.4,.05)*ramp(d,(0,.3),(.2,1),(1,0))
    return room(mix(knock(150,.3), blast(.45,120)*.6, wind, .8*zap(.5,800,9000,26), (.06,.8*bells([69,76,81],.045,.5))),.5,.16)


def rush_bump():
    return mix(knock(210,.12), zap(.17,1100,9800,10), .4*pop(700,.08))


# ---- toon trouble ----
def die():
    """A die shaken in a wooden cup, with a grin."""
    return mix(*[(i*.036,(.5+.5*rng.random())*modal(.055,rng.uniform(900,1500),(1,2.3,3.9),6)) for i in range(5)],
               (.02,.45*fm(.2,520,860,.6,2,1.2,.01,.02)))


def slide_whistle(d=.7, a=2050, b=420):
    t = tvec(d)
    f = a*(b/a)**(t/d)**1.25*(1+.012*np.sin(TAU*7*t))
    p = TAU*np.cumsum(f)/SR
    tone = np.sin(p)+.16*np.sin(2*p)+.05*np.sin(3*p)
    air = band(rng.normal(size=len(t)),1200,5000)*.10
    return (tone+air)*np.interp(t,[0,.03,d*.85,d],[0,1,1,.25])


def clang():
    """An anvil that has met a floor: iron with a long ring, and the floor."""
    ring = mix(modal(2.2,523,(1,1.51,2.14,2.96,4.17,5.43),2.2),.7*modal(1.7,787,(1,1.43,2.31,3.77),2.6))
    return room(mix(knock(96,.5),blast(.55,62)*.8,1.1*ring,(.012,.6*noise(.05,2500,11000)),(.21,.35*modal(.8,523,(1,1.51,2.14),3)),(.36,.2*modal(.6,523,(1,1.51,2.14),3)),(.05,.6*debris(.5,300,12))),.7,.2)


def swing():
    d = .42
    t = tvec(d)
    air = band(rng.normal(size=len(t)),160,900)*np.interp(t,[0,.2,.36,d],[0,.35,1,.1])
    hi = band(rng.normal(size=len(t)),900,3200)*np.interp(t,[0,.26,.37,d],[0,.1,.7,0])
    return mix(air,.5*hi,.35*fm(d,150,420,.8,1.2,.4,.12))


def bonk():
    """Hollow wood, twice the size it should be, and the spring in somebody's neck."""
    wood = mix(1.2*modal(.55,196,(1,1.58,2.24,3.1),5),.9*modal(.4,311,(1,1.7,2.6),6),knock(120,.4))
    spring = fm(.75,290,150,2.4,1.5,2.4,.004,.09)
    return room(mix(wood,blast(.4,70)*.7,(.07,.42*spring),(.02,.5*debris(.4,420,9))),.5,.15)


def brass(f, d, end=None, wah=2.4, vib=0.):
    """A muted trombone: many overtones, the hand over the bell opens and shuts."""
    t = tvec(d)
    fq = f*((end or f)/f)**(np.clip((t/d-.35)/.65,0,1)**1.4)*(1+vib*np.sin(TAU*6.2*t)*np.clip((t-.18)/.2,0,1))
    p = TAU*np.cumsum(fq)/SR
    x = sum(np.sin(k*p+.3*k)/k**.75 for k in range(1,15))
    open_ = np.clip(np.sin(np.pi*np.clip(t/d,0,1)),0,1)**.7
    out = np.zeros_like(t)
    for lo,hi,g in ((180,700,1.),(520,1300,.9*open_),(1100,2300,wah*.28*open_)):
        out += band(x,lo,hi)*g
    return out*np.interp(t,[0,.03,d-.06,d],[0,1,.85,0])


def fizzle():
    """Wah, wah, wah, waaaah."""
    puff = noise(.22,500,3800,4,.004)
    return room(mix(.7*puff,(.05,.5*pop(260,.12)),(.10,brass(233,.25)),(.36,brass(220,.25)),(.62,brass(208,.25)),(.88,1.05*brass(196,.85,158,2.4,.022))),.45,.14)


def piano():
    """A whole piano from the fourth floor."""
    notes = [28,35,40,47,52,55,59,61,64,68,71,73,76,80,83,87]
    strings = [(.004*i+rng.uniform(0,.03),.42*pluck(2.4,hz(n),.9985)) for i,n in enumerate(notes)]
    late = [(.35+rng.uniform(0,.9),.22*pluck(1.0,hz(rng.integers(48,90)),.996)) for _ in range(8)]
    return room(mix(knock(82,.6),1.1*blast(.75,55),(.01,.9*debris(1.1,260,34)),*strings,*late,(.03,.8*modal(.6,160,(1,1.6,2.4),4))),.9,.24)


def ivory():
    return mix(.8*pluck(.5,523,.994),.5*modal(.12,1300,(1,2.1),6))


# ---- vortex ----
def vortex_loop():
    d = 4.
    t = tvec(d+1)
    low = band(rng.normal(size=len(t)),60,260)*(1+.35*np.sin(TAU*2/d*t))
    air = band(rng.normal(size=len(t)),350,1500)*(.6+.4*np.sin(TAU*3/d*t+1))
    turn = np.sin(TAU*92*t+5*np.sin(TAU*1/d*t*2))*.3*(1+.5*np.sin(TAU*3/d*t))
    return wrap(mix(low,.65*air,turn),d)


def vortex_open():
    d = .8
    return room(mix(noise(d,120,2200,.4,.45)*ramp(d,(0,.2),(.7,1),(1,0)),fm(d,90,520,2,1.4,.3,.3),(.62,1.1*pop(180,.2)),(.62,knock(110,.3))),.5,.18)


# ---- ward ----
def ward_cast():
    return room(mix(fm(.5,180,540,.9,1.5,1.1,.03),.6*modal(.7,540,(1,1.5,2.01,3.02),3),.5*noise(.35,500,4000,1.4,.06)),.5,.2)


def ward_loop():
    d = 4.
    t = tvec(d+1)
    hum = sum(np.sin(TAU*round(f*d)/d*t+i)*(1+.25*np.sin(TAU*(i+1)/d*t))/(1+i*.6) for i,f in enumerate((110,165,220.5,331,440)))
    air = band(rng.normal(size=len(t)),700,3600)*(.8+.2*np.sin(TAU*2/d*t))
    return wrap(mix(.7*hum,.42*air),d)


def ward_strain():
    """Something that is being bent further than it wants to: rubbed glass and a rope."""
    d = 3.
    t = tvec(d+1)
    creak = np.zeros_like(t)
    for f in (174,233,349):
        r = 23+f*.02
        creak += band(signal.sawtooth(TAU*f*t+2.6*np.sin(TAU*round(1.7*d)/d*t)),f*.9,f*5)*(.5+.5*np.clip(np.sin(TAU*round(r*d)/d*t)*3,-1,1))*(.6+.4*np.sin(TAU*2/d*t+f))
    rub = band(rng.normal(size=len(t)),900,2800)*(.5+.5*np.sin(TAU*round(9*d)/d*t))
    low = band(rng.normal(size=len(t)),45,150)
    return wrap(mix(creak,.7*rub,.9*low),d)


def ward_block():
    return room(mix(modal(.34,620,(1,1.5,2.4,3.7),4),knock(190,.14),.5*noise(.06,1800,9000)),.35,.14)


def ward_burst():
    glass = [(rng.random()**1.6*.55,rng.uniform(.25,.8)*modal(rng.uniform(.12,.4),rng.uniform(1400,5200),(1,1.7,2.9),6)) for _ in range(34)]
    return room(mix(knock(140,.4),blast(.5,90)*.8,.9*noise(.18,2400,12000,4),*glass,.5*fm(.5,700,120,2,1.4,2)),.6,.2)


def ward_throw():
    d = .7
    return room(mix(noise(d,140,2600,2.4,.05),blast(.6,75),fm(.4,130,520,1.4,1.5,1.5,.01),(.05,.7*modal(.5,330,(1,1.5,2.6),4))),.6,.18)


def ward_end():
    return mix(fm(.36,520,170,.8,1.5,1.6,.01),.4*noise(.25,500,3000,3,.01))


# ---- ice wall ----
def crunch():
    """One block of ice that comes up through a floor."""
    d = .34
    grind = grains(noise(.12,240,2600),d,46,.022)*ramp(d,(0,.4),(.3,1),(1,0))
    return mix(knock(84,.3),grind,(.02,.7*debris(.3,1500,14)),(.05,.5*modal(.4,1180,(1,1.47,2.3,3.4),5)),.6*noise(.2,60,320,3))


def crack():
    return mix(.8*noise(.03,1800,11000),(.004,modal(.22,1650,(1,1.38,2.2,3.1),6)),(.03,.6*debris(.2,2100,7)))


def shatter():
    ice = [(rng.random()**1.5*.5,rng.uniform(.3,.9)*modal(rng.uniform(.1,.35),rng.uniform(900,3600),(1,1.47,2.6),6)) for _ in range(26)]
    return room(mix(knock(110,.35),blast(.4,80)*.7,noise(.14,1500,10000,4),*ice,(.08,.8*debris(.6,900,20))),.5,.18)


def melt():
    d = 1.1
    return mix(noise(d,1800,9000,1.6,.04)*ramp(d,(0,.5),(.2,1),(1,0)),.5*noise(d,300,1400,1.4,.05),*[(rng.uniform(.1,.9),.5*pop(rng.uniform(400,900),.06)) for _ in range(9)])


def topple():
    d = .8
    groan = fm(d,74,52,3.4,1.5,.2,.1,.05)
    return mix(groan,.7*grains(noise(.12,200,1800),d,50,.03)*ramp(d,(0,.2),(1,1)),(.1,.5*debris(.7,1300,14)))


# ---- ice slide ----
def slide_on():
    """The breath that becomes a road under my feet: one long move."""
    d = .9
    return mix(noise(d,900,6500,.7,.12)*ramp(d,(0,.4),(.45,1),(1,.2)),.7*fm(d,210,880,.7,2,.6,.1),(.12,.6*bells([76,83,88,95],.07,.5)),(.02,.5*debris(.6,2400,12)))


def build():
    for key,fn,n in [('rush_cast',rush_cast,2),('rush_impact',rush_impact,1),('rush_bump',rush_bump,3),
                     ('toon_trouble_cast',die,2),('toon_swing',swing,1),('toon_key',ivory,2),
                     ('ward_cast',ward_cast,1),('ward_block',ward_block,3),('ward_end',ward_end,1),
                     ('ice_wall_crack',crack,3),('ice_wall_melt',melt,2)]:
        add(key,'magic',fn,n,-3 if key in ('toon_key','ice_wall_crack','ward_block') else 0)
    for key,fn,n in [('toon_clang',clang,2),('toon_bonk',bonk,2),('toon_piano',piano,1),('ward_burst',ward_burst,1),('ward_throw',ward_throw,1),
                     ('vortex_open',vortex_open,1),('ice_wall_break',shatter,3),('ice_wall_fall',topple,1),('ice_slide_on',slide_on,1)]:
        add(key,'magic',fn,n,4)
    add('ice_wall_rise','magic',crunch,3,2,cooldown_ms=0,max_voices=5)
    add('toon_fall','magic',slide_whistle,1,-1)
    add('toon_fizzle','magic',fizzle,1,2)
    add('vortex_loop','sustain',vortex_loop,gain=5,loop=True)
    add('ward_loop','sustain',ward_loop,gain=1,loop=True)
    add('ward_strain','sustain',ward_strain,gain=5,loop=True)


if __name__ == '__main__':
    build()
    data = ROOT/'data/sounds.json'
    all_rows = json.loads(data.read_text())
    all_rows.update(rows)
    data.write_text('{\n'+',\n'.join('  '+json.dumps(k)+': '+json.dumps(v,separators=(',',':')) for k,v in sorted(all_rows.items()))+'\n}\n')
    for key,row in rows.items():
        for f in row['files']:
            x,_ = sf.read(ROOT/f[6:])
            seam = f'  seam {abs(x[0]-x[-1]):.3f}' if row['loop'] else ''
            print(f"{f.split('/')[-1]:26} {len(x)/SR:5.2f} s  {loudness(x):6.1f} LUFS  peak {db(abs(signal.resample_poly(x,4,1)).max()):5.1f} dB{seam}")

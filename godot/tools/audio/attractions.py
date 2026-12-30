"""The resort's own machines: diving board, lazy river, giant wave, steam room, pumps. Alone:
OPENBLAS_NUM_THREADS=1 .builds/venv/bin/python tools/audio/attractions.py   renders just these cues, puts just their rows into data/sounds.json
and prints length, loudness and 4x peak of every file."""
from bank import *
from props import horn


def drops(d, n, lo=420, hi=1900):
    return mix(*[(d*rng.random()**1.6,.3*fm(rng.uniform(.04,.1),f,f*rng.uniform(1.5,2.4),.3,1,3,.004)) for f in rng.uniform(lo,hi,n)])


def boing(f):
    """A long plank that keeps wobbling: the pitch rises while the swings get smaller."""
    d = 1.15
    t = tvec(d)
    wob = 1+.34*np.exp(-2.6*t/d)*np.sin(TAU*np.cumsum(9+9*t/d)/SR)
    p = TAU*np.cumsum(f*wob*(1+.35*t/d))/SR
    tone = (np.sin(p)+.45*np.sin(2.01*p)+.22*np.sin(5.4*p))*env(t,.002,3.4,.05)
    slaps = [(.05+.085*i*(1-.02*i),.5*.72**i*mix(knock(205+14*i,.07),.3*noise(.03,700,4200))) for i in range(9)]
    return mix(tone,knock(118,.2),*slaps)


def creak():
    return mix(band(signal.sawtooth(TAU*np.cumsum(np.linspace(150,86,round(.17*SR)))/SR,.3),180,2600)*env(tvec(.17),.02,1.4,.03),.4*noise(.12,150,900,3,.03))


def splash(big):
    d = 1.5 if big else .7
    return mix(noise(d*.5,240,3400,4.5,.004),(.02,.8*noise(d,900,8800,5,.03)),knock(92 if big else 130,.3 if big else .16),
               (.09,.8*noise(d*.8,160,1300,4,.05)),(.12,1.5*drops(d*.85,34 if big else 12)))


def slap():
    return mix(noise(.05,900,9000),.9*knock(170,.12),(.012,.6*noise(.09,420,3600)),(.09,.28*noise(.16,1200,7600)))


def river():
    d = 6.
    x = mix(.8*noise(d+1,170,900,.2,.3),.5*noise(d+1,900,3800,.2,.3)*(1+.5*np.sin(TAU*2/d*tvec(d+1))),*[(rng.random()*d,.9*drops(.6,5,260,900)) for _ in range(16)])
    return wrap(x,d)


def klaxon():
    d = 2.4
    one = lambda f: band(signal.sawtooth(TAU*f*tvec(.52),.6),260,3600)*env(tvec(.52),.02,.5,.05)
    return room(mix(*[(i*.78,mix(one(311),.8*one(233))) for i in range(3)],(.0,.25*noise(d,60,300,.4,.8))),.9,.24)


def wave():
    d = 7.2
    t = tvec(d)
    swell = np.interp(t,[0,.7,1.6,4.,5.2,d],[.06,.5,1.,.9,.42,0])
    low = band(rng.normal(size=len(t)),42,240)*swell
    body = band(rng.normal(size=len(t)),220,1500)*swell**1.3*(.8+.2*np.sin(TAU*.9*t))
    hiss = band(rng.normal(size=len(t)),1800,9500)*swell**2*.55
    return mix(1.25*low,body,hiss,(3.9,1.6*blast(1.3,58)),*[(1+rng.random()*4.6,.5*splash(rng.random()<.4)) for _ in range(14)])


def gurgle():
    d = 3.4
    t = tvec(d)
    rate = np.cumsum(5+9*t/d)/SR
    f = 190+120*np.sin(TAU*rate)+150*t/d
    return mix(np.sin(TAU*np.cumsum(f)/SR)*env(t,.2,1.2,.1)*(.5+.5*np.sin(TAU*rate)),.7*noise(d,180,1200,1.2,.3),drops(d,50,220,900),(d-.5,.8*fm(.45,120,520,.5,1,1.5,.02)))


def under():
    d = 3.
    t = tvec(d+.5)
    return wrap(mix(band(rng.normal(size=len(t)),45,310)*(1+.35*np.sin(TAU*2/d*t)),*[(rng.random()*d,.9*fm(.09,f,f*1.9,.3,1,3,.006)) for f in rng.uniform(170,520,22)]),d)


def hiss(d,attack=.05,decay=1.):
    return mix(noise(d,1500,9800,decay,attack),.55*noise(d,320,1500,decay,attack))


def whistle():
    t = tvec(1.05)
    f = 1450+520*np.minimum(1,t/.5)
    tone = np.sin(TAU*np.cumsum(f)/SR+.5*np.sin(TAU*31*t))+.5*np.sin(TAU*np.cumsum(f*1.5)/SR)
    return mix(.7*tone*env(t,.12,.4,.12),.8*hiss(1.05,.3,.5))


def steam():
    d = 5.4
    t = tvec(d)
    swell = np.interp(t,[0,.12,4.6,d],[0,1,.75,0])
    return mix(band(rng.normal(size=len(t)),1300,9200)*swell,.8*band(rng.normal(size=len(t)),190,1200)*swell*(1+.25*np.sin(TAU*7*t)),*[(rng.random()*4.6,.35*latch(rng.uniform(300,620))) for _ in range(10)])


def ratchet():
    d = 1.
    return wrap(mix(*[(i/10,.8*latch(690+60*(i%2))) for i in range(10)],.16*band(signal.sawtooth(TAU*np.cumsum(180+22*np.sin(TAU*2*tvec(d)))/SR),220,2400)),d)


def engine(f, beat, d=2.4):
    t = tvec(d)
    f = round(f*d)/d
    hum = np.sin(TAU*f*t)+.5*np.sin(TAU*2*f*t+.4)+.22*np.sin(TAU*3*f*t)
    n = round(d*beat)
    return wrap(mix(.6*hum*(1+.25*np.sin(TAU*n/d*t)),*[(i*d/n,mix(.9*knock(f*1.7,.13),(.05,.25*latch(410)))) for i in range(n)],.35*noise(d,120,900,.01,.001)),d)


def start(f):
    d = 2.2
    t = tvec(d)
    p = TAU*np.cumsum(np.interp(t,[0,1.5,d],[f*.3,f,f]))/SR
    chug = np.cumsum(np.interp(t,[0,1.5,d],[2.5,8,8]))/SR
    return mix((np.sin(p)+.5*np.sin(2*p))*env(t,.1,.3,.3)*(.6+.4*np.sin(TAU*chug)),*[(s,knock(150,.14)) for s in (0,.38,.68,.92,1.12,1.29,1.44)],
               (0,latch(520)),(1.55,.5*bells([72,79],.1,.6)))


def build():
    add('board_load','foley',creak,2,5,distance=26)
    add('board_boing','mechanism',lambda:boing(rng.uniform(104,118)),3,6,distance=42,pitch=[1,1],cooldown_ms=80)
    add('splash_small','foley',lambda:splash(False),3,3,distance=22,cooldown_ms=120)
    add('splash_big','mechanism',lambda:splash(True),3,6,distance=42,cooldown_ms=120)
    add('slap_floor','mechanism',slap,2,4,distance=30,cooldown_ms=120)
    add('river_flow','sustain',river,gain=3,loop=True,distance=24)
    add('wave_alarm','moment',klaxon,distance=80)
    add('wave_roar','moment',wave,gain=3,distance=90)
    add('wave_drain','reward',gurgle,distance=50)
    add('wave_under','sustain',under,gain=9,loop=True,distance=0)
    add('steam_warn','reward',whistle,gain=2,distance=40)
    add('steam_blow','reward',steam,gain=2,distance=40)
    add('crank_turn','mechanism',ratchet,gain=2,loop=True,distance=20,cooldown_ms=0)
    add('pump_start','moment',lambda:start(74),gain=-3,distance=45)
    add('boiler_start','moment',lambda:mix(start(58),(.9,.8*blast(.9,70)),(1.1,.5*hiss(1.,.2,2))),gain=-3,distance=45)
    add('pump_blue_run','sustain',lambda:engine(74,2.5),gain=2,loop=True,distance=22)
    add('boiler_run','sustain',lambda:mix(engine(49,1.25),.22*wrap(hiss(2.9,.3,.1),2.4)),gain=2,loop=True,distance=22)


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
            print(f"{f.split('/')[-1]:22} {len(x)/SR:5.2f} s  {loudness(x):6.1f} LUFS  peak {db(abs(signal.resample_poly(x,4,1)).max()):5.1f} dB{seam}")

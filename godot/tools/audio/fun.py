"""The rooftop bar and the slot machines. Alone: OPENBLAS_NUM_THREADS=1 .builds/venv/bin/python tools/audio/fun.py
renders just these cues and puts just their rows into data/sounds.json."""
from bank import *


def reel_loop():
    d = 1.2
    ticks = [(i*d/18,mix(.5*latch(1500+130*(i%3)),.3*pop(300,.03))) for i in range(18)]
    t = tvec(d)
    hum = .16*np.sin(TAU*round(96*d)/d*t)*(1+.4*np.sin(TAU*round(8*d)/d*t))
    tune = [(i*d/8,.5*fm(d/8,hz(n),index=.8,ratio=2,decay=5)) for i,n in enumerate([72,76,79,76,84,79,76,79])]
    return wrap(mix(*ticks,hum,*tune),d)


def womp(n,d):
    f = hz(n)
    t = tvec(d)
    x = signal.sawtooth(TAU*np.cumsum(f*(1-.03*t/d+.012*np.sin(TAU*5.5*t)*(t/d)))/SR,.7)
    return band(x,f*.8,f*5)*env(t,.02,1.1,.07)


def siren_loop():
    d = 1.6
    t = tvec(d)
    phase = 2*(TAU*760*t - 230*d/2/np.pi*np.pi*(np.cos(TAU*2*t/d)-1))/2
    x = .8*np.tanh(1.6*np.sin(phase))
    bell = [(i*d/16,.55*modal(.22,hz(88+(i%2)*3),(1,2.01,3.96))) for i in range(16)]
    coins = [(d*rng.random(),.5*modal(.12,rng.uniform(2100,3900))) for _ in range(26)]
    return wrap(mix(band(x,500,4200)*.5,*bell,*coins),d)


def gulp(f):
    return mix(fm(.12,f,f*2.1,.6,1,2.2,.012),.25*noise(.07,300,1500,5,.01))


def build():
    add('slot_pull','mechanism',lambda:mix(modal(.13,2360),(.05,latch(1210)),(.14,.7*latch(520)),
        *[(.2+i*.045,.55*latch(840+i*40)) for i in range(5)],(.45,knock(190,.22))),2,5,distance=26)
    add('slot_spin','mechanism',reel_loop,gain=2,loop=True,distance=24,cooldown_ms=0)
    add('slot_stop','mechanism',lambda:mix(knock(232,.16),latch(930),(.012,.6*modal(.3,hz(79)))),3,5,pitch=[1,1],distance=24)
    add('slot_near','mechanism',lambda:mix(*[(sum(.2*.84**k for k in range(i)),fm(.12,hz(72+i),index=1.1,ratio=2,decay=3)) for i in range(9)]),
        gain=4,pitch=[1,1],distance=24)
    add('slot_sad','mechanism',lambda:mix(womp(58,.2),(.2,womp(57,.2)),(.4,womp(56,.2)),(.6,womp(55,.55))),2,5,pitch=[1,1],distance=26)
    add('slot_jackpot','moment',lambda:room(mix(horn(392,.16),(.18,horn(392,.16)),(.36,horn(523,.62)),
        (.4,bells([79,84,88,91,96,91,96,100],.09,.7)),*[(.5+rng.random()*1.3,.4*modal(.14,rng.uniform(2000,3800))) for _ in range(40)]),.8,.22),distance=70)
    add('slot_siren','moment',siren_loop,gain=-5,loop=True,distance=60,cooldown_ms=0)
    add('slot_spit','reward',lambda:mix(pop(rng.uniform(300,390),.16),(.02,.5*noise(.09,500,4200)),*[(.05+i*.03,.6*modal(.12,rng.uniform(2200,3700))) for i in range(3)]),4,1,wav=True,
        cooldown_ms=60,max_voices=4,distance=34)
    add('slot_end','reward',lambda:mix(fm(1.1,240,58,2.2,1.5,1.3,.03,.02),(.25,.4*noise(.7,200,1700,2,.1)),(1.0,knock(150,.3)),(1.06,latch(420)),(1.35,.6*latch(610))),distance=30)
    add('bar_turn','reward',lambda:mix(.5*noise(1.25,110,900,1.2,.12),*[(.1+i*.13,.4*latch(430)) for i in range(9)],
        *[(.15+rng.random(),.42*modal(.3,rng.uniform(2300,4100),(1,2.7,5.1))) for _ in range(11)],(1.3,knock(210,.16)),(1.34,modal(.5,2637,(1,2.7,5.1)))),2,-1,distance=24)
    add('bar_gulp','reward',lambda:mix(.3*modal(.16,3100,(1,2.7,5.1)),(.3,gulp(190)),(.56,gulp(172)),(.83,gulp(205)),(1.12,.38*throat(.42,165,118,'ao',.2))),2,0,distance=18)
    add('bar_end','reward',lambda:mix(fm(.09,330,620,.8,1,2,.006),(.1,.2*noise(.05,900,3800))),2,-5,distance=10)


from props import horn

if __name__ == '__main__':
    build()
    data = ROOT/'data/sounds.json'
    old = data.read_text()
    all_rows = json.loads(old)
    for k in [k for k in all_rows if re.match(r'(slot|bar)_',k)]:
        del all_rows[k]
    all_rows.update(rows)
    new = '{\n'+',\n'.join('  '+json.dumps(k)+': '+json.dumps(v,separators=(',',':')) for k,v in sorted(all_rows.items()))+'\n}\n'
    assert data.read_text() == old, 'somebody else wrote sounds.json meanwhile, run again'
    data.write_text(new)
    for k,r in rows.items():
        for f in r['files']:
            x,_ = sf.read(ROOT/f[6:])
            print(f"{k:14} {len(x)/SR:5.2f} s  {loudness(x):6.1f} LUFS  peak {db(abs(signal.resample_poly(x,4,1)).max()):5.1f} dB")

"""The water slide: jumping in, water in a plastic tube heard from outside, the ride. Alone:
OPENBLAS_NUM_THREADS=1 .builds/venv/bin/python tools/audio/slide.py   renders just these cues, puts just their rows into data/sounds.json
and prints length, loudness and 4x peak of every file."""
from bank import *
from attractions import drops


def tube(x, f=118, wet=.5):
    """A long plastic pipe: a few low resonances over the dry sound."""
    y = x/rms(x)
    out = y.copy()
    for i,k in enumerate((1,2.03,3.1,4.2)):
        b,a = signal.iirpeak(f*k,9,fs=SR)
        z = signal.lfilter(b,a,y)
        out = out+wet*2.6/(1+i*.5)*z/rms(z)*.4
    return out


def water():
    d = 6.
    t = tvec(d+1)
    x = mix(.9*noise(d+1,210,1200,.2,.3)*(1+.22*np.sin(TAU*3/d*t)),.45*noise(d+1,1300,5200,.2,.3)*(1+.4*np.sin(TAU*2/d*t+1)),
            *[(rng.random()*d,.7*drops(.5,4,300,1100)) for _ in range(12)])
    return wrap(tube(x,96,.55),d)


def rush():
    d = 4.
    t = tvec(d+1)
    wind = band(rng.normal(size=len(t)),260,1500)*(1+.3*np.sin(TAU*3/d*t))
    spray = band(rng.normal(size=len(t)),2200,9000)*(.5+.2*np.sin(TAU*5/d*t+.7))
    low = band(rng.normal(size=len(t)),50,190)
    seams = [(i*d/16,.9*knock(92 if i%2 else 104,.09)) for i in range(16)]        # over the joints
    return wrap(mix(tube(mix(wind,.6*spray,.7*low),84,.6),*seams),d)


def plunge():
    d = 1.3
    t = tvec(d)
    sweep = band(rng.normal(size=len(t)),300,2600)*np.interp(t,[0,.12,.5,d],[0,1,.6,0])
    return mix(knock(120,.25),(.0,.7*noise(.3,500,6000,4,.004)),(.03,tube(.8*sweep,110,.6)*np.interp(t,[0,.2,d],[1,.7,0])),(.1,.7*drops(.9,18)))


def build():
    add('slide_in','mechanism',plunge,2,4,distance=24,cooldown_ms=200)
    add('slide_water','sustain',water,gain=4,loop=True,distance=24)
    add('slide_rush','sustain',rush,gain=10,loop=True,distance=0)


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

"""The sound of Thunder: one hard clap right overhead, then it rolls away over the roofs. Alone:
OPENBLAS_NUM_THREADS=1 .builds/venv/bin/python tools/audio/thunder.py   renders it and puts its row (and the splash) into data/sounds.json."""
from bank import *


def roll(d):
    """The echo: low noise in waves, darker the longer it lasts."""
    t = tvec(d)
    x = np.zeros_like(t)
    for at, g, f in [(0, 1.2, 420), (.22, .8, 300), (.47, 1.0, 230), (.85, .72, 170), (1.3, .6, 130), (1.85, .42, 105), (2.4, .24, 90)]:
        at += rng.uniform(-.05, .05)
        w = np.clip((t-at)/.05, 0, 1)*np.exp(-np.clip(t-at, 0, None)*rng.uniform(2.2, 3.4))
        x += g*w*band(rng.normal(size=len(t)), 34, f)/.25
    return x*np.interp(t, [0, d*.75, d], [1, .7, 0])


def thunder():
    """One hard clap, the boom under it, the echo. No crackle: Sam took it for static."""
    clap = mix(1.5*noise(.32, 110, 3600, 7), (.004, .9*noise(.07, 700, 6500, 6)), (.055, .7*noise(.4, 90, 2200, 6)))
    return room(mix(1.3*clap, 1.5*blast(1.2, 58), (.02, .62*roll(3.0))), 1.3, .2)


def splash():
    """A bucket of water that somebody threw, and where it lands."""
    d = .8
    t = tvec(d)
    sheet = band(rng.normal(size=len(t)), 500, 7500)*np.interp(t, [0, .04, .16, .45, d], [0, 1, .5, .22, 0])
    drops = [(.12+rng.random()*.5, rng.uniform(.1, .4)*fm(.05, rng.uniform(500, 1500), rng.uniform(1600, 2600), .2, 1.5, 5)) for _ in range(16)]
    return mix(.5*knock(130, .2), sheet, (.22, .6*noise(.3, 400, 5200, 4, .01)), *drops)


if __name__ == '__main__':
    add('thunder', 'magic', thunder, 3, 7, max_voices=2, distance=60, priority=74)
    add('react_splash', 'magic', splash, 2, 1)
    data = ROOT/'data/sounds.json'
    all_rows = json.loads(data.read_text())
    all_rows.update(rows)
    all_rows.pop('rush_impact', None)
    data.write_text('{\n'+',\n'.join('  '+json.dumps(k)+': '+json.dumps(v, separators=(',', ':')) for k, v in sorted(all_rows.items()))+'\n}\n')
    for key, row in rows.items():
        for f in row['files']:
            x, _ = sf.read(ROOT/f[6:])
            print(f"{f.split('/')[-1]:26} {len(x)/SR:5.2f} s  {loudness(x):6.1f} LUFS  peak {db(abs(signal.resample_poly(x,4,1)).max()):5.1f} dB")

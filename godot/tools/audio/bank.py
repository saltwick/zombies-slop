"""Mix targets are per decoded cue before bus and distance attenuation."""
from synth import *
import json
import re
import sys

# target LUFS, bus, eviction priority, copies, radius, debounce ms
groups = {
    'gun': (-22,'SFX',65,4,49,28),
    'mechanism': (-29,'SFX',50,3,20,48),
    'confirm': (-29,'SFX',84,3,15,45),
    'foley': (-32,'SFX',32,3,14,55),
    'player': (-24,'Voice',72,2,28,120),
    'creature': (-25,'Voice',43,2,24,220),
    'danger': (-18,'Voice',97,3,40,110),
    'boss': (-18,'Voice',99,2,75,100),
    'magic': (-24,'SFX',58,3,33,66),
    'reward': (-25,'SFX',73,2,25,100),
    'ui': (-28,'UI',82,2,0,45),
    'moment': (-20,'SFX',91,1,55,250),
    'bed': (-39,'Ambience',17,2,16,0),
    'sustain': (-32,'SFX',25,3,20,0),
    'score': (-27,'Music',100,2,0,0),
}
rows = {}
aliases = {}


def order(key):
    source = (ROOT/'core/enums.gd').read_text()
    return re.findall('"([^"]+)"',source.split('const '+key+':')[1].split('= [')[1].split(']')[0])


def add(name, group, render, variants=1, gain=0, wav=False, loop=False, **extras):
    assert name not in rows, name
    target,bus,priority,voices,radius,debounce = groups[group]
    files = []
    fixed = loop or group in ('moment','reward')
    props = dict(files=files,group=group,bus=bus,volume=0,pitch=[1,1] if fixed else [.954,1.046],
                 max_voices=voices,distance=radius,priority=priority,cooldown_ms=debounce,loop=loop)
    if group == 'gun':
        props['volume'] = -5
    if name in ('windup','rotPaws','rotCharge'):
        props['volume'] = 3 if name=='rotPaws' else 1.6
    props.update(extras)
    rows[name] = props
    for v in range(variants):
        key = name + (f'_{v+1}' if variants>1 else '')
        seed(key)
        path = ASSETS/group/(key + ('.wav' if wav else '.ogg'))
        path.parent.mkdir(exist_ok=True,parents=True)
        # These tonal families need actual changes in articulation between takes.
        elastic = name in {'blip_land','buy','cardDebt','cardGary','cardRent','deny','duck','lock',
                           'revive','shieldBlock','squeak'}
        if '--catalog' in sys.argv and path.exists():
            files.append('res://'+str(path.relative_to(ROOT)))
            continue
        x = render()
        if elastic:
            bend = (v-(variants-1)*.5)*.036
            t = np.arange(len(x))
            warp = t*(1 + bend*(1+.45*np.sin(TAU*t/len(t)*1.38)))
            x = np.interp(warp,t,x,right=0)
            x = mix(x,(.042+v*.013,.15*modal(.15,390+210*v)))
        x = finish(x,target+gain,loop)
        if wav:
            sf.write(path,x,SR,subtype='PCM_16')
        else:
            sf.write(path,x,SR,format='OGG',subtype='VORBIS',compression_level=.39)
        files.append('res://'+str(path.relative_to(ROOT)))


def alias(target, *keys):
    aliases.update(dict.fromkeys(keys,target))


def publish():
    for name,target in aliases.items():
        if name not in rows:
            rows[name] = dict(rows[target],alias=target)
    data = ROOT/'data/sounds.json'
    if data.exists():
        for k,v in json.loads(data.read_text()).items():
            if k not in rows and v.get('group') not in groups:
                rows[k] = v
    data.write_text('{\n'+',\n'.join('  '+json.dumps(k)+': '+json.dumps(v,separators=(',',':'))
                                      for k,v in sorted(rows.items()))+'\n}\n')
    print(len(rows),'entries,', sum(len(r['files']) for r in rows.values() if 'alias' not in r),'clips')


def knock(f=165,d=.24):
    return mix(fm(d,f,f*.29,1.2,1.5),.35*noise(d*.55,80,960))


def latch(f=740):
    f *= rng.uniform(.95,1.05)
    return mix(.6*noise(.038,620,11200),modal(.115,f,(1,1.61,2.11,4.14)),(.016,.44*knock(f*.55,.066)))


def debris(d=.4,f=540,n=10):
    return mix(*[(d*rng.random()**2,latch(f*rng.uniform(.5,1.6))*rng.uniform(.1,.55)) for _ in range(n)])


def pop(f=420,d=.13):
    return mix(fm(d,f*1.7,f*.26,.55,1.7),.4*noise(d*.6,550,3600))


def blast(d=1,f=90):
    return mix(noise(.115,350,10200),.88*noise(d,46,810),knock(f*2,d*.7),
               (.044,.42*noise(d,40,280,3)),(.12,.2*noise(d,260,3300,4)))


def bells(notes, dt=.09, d=.61):
    return mix(*[(i*dt,modal(d,hz(n),(1,2.01,3.96,6.4))) for i,n in enumerate(notes)])

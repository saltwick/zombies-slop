"""The Pool Is Closed. Original score, 16 bars, swung eighths, 120 BPM.
Combat layers have independent parts but the same harmony, sample count and clock.
"""
from bank import *

BARS = 16
BAR = 2
LENGTH = BAR*BARS
# Bass note, quality. F minor with a crooked half-step answer.
HARMONY = [(41,'m'),(36,'7'),(41,'m'),(42,'M'),(46,'m'),(41,'m'),(37,'M'),(36,'7'),
           (44,'M'),(39,'7'),(46,'m'),(36,'7'),(41,'m'),(37,'M'),(36,'7'),(36,'7')]
CHORDS = {'m':(0,3,7,10),'7':(0,4,7,10),'M':(0,4,7,9),'dim':(0,3,6,9)}
# (swung eighth, note number, length in eighths)
THEME = [
    [(0,72,1),(1,73,.7),(2,68,2),(5,65,.8),(6,72,1)],
    [(1,70,1),(3,67,.7),(4,64,2.7)],
    [(0,72,1),(1,73,.7),(2,68,1),(4,65,1),(5,68,.8),(6,77,2)],
    [(0,78,2),(3,73,.7),(4,70,2),(7,68,.7)],
    [(0,65,2),(2,61,1),(3,65,.8),(4,70,2.4)],
    [(1,68,.7),(2,72,2),(5,68,.7),(6,65,1)],
    [(0,68,1),(2,73,1),(3,77,.7),(4,80,2.4)],
    [(0,79,1.5),(3,76,.7),(4,70,1.4),(6,67,.6),(7,64,.8)],
    [(0,63,1),(2,68,2),(4,72,1),(5,75,.7),(6,79,1)],
    [(0,77,1),(1,75,.7),(2,73,2.5),(6,70,1)],
    [(0,77,2),(3,73,.7),(4,70,1),(5,65,.7),(6,68,1.4)],
    [(0,67,3),(4,64,.8),(5,67,.7),(6,70,.8),(7,76,.7)],
    [(0,77,2),(2,72,1),(3,73,.7),(4,68,2),(7,65,.7)],
    [(0,68,1),(1,73,.7),(2,77,2),(5,75,.7),(6,73,1)],
    [(0,72,1.2),(3,70,.7),(4,67,2),(6,64,.9)],
    [(0,67,2),(3,61,.7),(4,60,1.5),(7,64,.7)]
]


def synth(inst,n,d):
    f = hz(n)
    t = tvec(d)
    match inst:
        case 'toy': return mix(modal(d+.36,f,(1,2.006,3.94,6.61)),.13*noise(.039,740,7200))
        case 'tuba':
            p = TAU*f*(t+.0018*np.exp(-35*t)+.00021*np.sin(29*t))
            return (np.sin(p)+.45*np.sin(2*p)+.26*np.sin(3*p)+.11*np.sin(4*p))*env(t,.029,1.23,.071)
        case 'ghost':
            p = TAU*f*(t+.0029*np.exp(-20*t)+.00042*np.sin(34*t))
            return (np.sin(p)+.18*np.sin(2*p))*env(t,.051,.61,.082)
        case 'organ':
            p = TAU*f*t
            return (np.sin(p)+.49*np.sin(2.009*p)+.28*np.sin(3*p)+.12*np.sin(p*6))*env(t,.007,.82,.046)
        case 'surf':
            x = np.tanh(.68*pluck(d+.17,f,.992))
            return mix(x,(.087,.31*x),(.176,.137*x),noise(.026,1100,7300)*.23)
        case 'quack':
            return mix(fm(d,f*.73,f*1.02,2.6,1,2,.013,.021),.59*throat(d,f,f*.97,'oae',.12))
        case 'choir': return throat(d,f,f*.993,'ouo',.085)
        case 'brush': return mix(noise(d,2750,10500,3,.015),.35*noise(.087,510,4300))
        case 'kick': return mix(knock(132,.29),.28*noise(.025,730,4600))
        case 'tom': return mix(fm(.35,f*1.45,f*.81,1.12),.35*noise(.18,130,1570))
        case 'hat': return noise(d,6710,14020,5)
        case 'clank': return modal(.46,f,(1,1.741,2.29,3.441))
        case _: raise ValueError(inst)


def arrange(track):
    """Parts are sequenced as absolute sample offsets, so no cumulative beat drift."""
    out = np.zeros(((LENGTH+5)*SR,2))
    combat = track.startswith('combat')
    boss = track.startswith('boss')
    swing = .031 if not boss and track not in ('hound','duck') else .005
    for b,(root,quality) in enumerate(HARMONY):
        if boss:
            root = [38,38,39,38,32,33,39,33][b%8] + (2 if track=='boss3' and b>=8 else 0)
            quality = 'dim' if b%4==2 else 'm'
        elif track=='hound':
            root = [40,41,40,35,40,43,42,35][b%8]
            quality = '7' if b%4==3 else 'm'
        elif track=='duck':
            quality = 'M' if quality=='m' else quality
        chord = CHORDS[quality]

        def put(inst,beat,n,length,level,pan=0):
            sample = round((b*BAR+beat*.25+swing*(beat%2)+rng.uniform(0,.008))*SR)
            y = synth(inst,n,length*.25)*level*rng.uniform(.91,1.07)
            out[sample:sample+len(y),0] += y*np.sqrt(1-pan)
            out[sample:sample+len(y),1] += y*np.sqrt(1+pan)

        if boss:
            st = int(track[-1])
            if st==1:
                for j in (0,3,6):
                    put('tom',j,root+4,1,.8)
                    put('tuba',j,root+(1 if j==3 else 0),2,.84)
                put('clank',4,root+24,2,.27,.41)
                if b%4 in (0,2):
                    put('choir',0,root+12,8,.36,-.23)
                    put('choir',1,root+19,7,.28,.31)
            elif st==2:
                for j in (0,1,4,5):
                    put('kick',j,0,1,.74 if j%2==0 else .42)
                for j in (2,3,6,7):
                    put('surf',j,root+(13 if j%2 else 12),.72,.27,-.39)
                if b%2:
                    put('ghost',1,root+24,6,.43,.3)
                    put('ghost',2,root+25,5,.23,-.28)
            else:
                for j in range(8):
                    put('tom',j,root+7*(j%2),1,.54)
                    put('organ',j,root+[12,19,13,12,15,12,19,18][j],.68,.38,.28)
                    put('hat',j,0,.45,.14,-.26)
                put('choir',0,root+12,7,.32,-.29)
                for j in (2,6):
                    put('clank',j,root+28,1,.28,.48)
                    put('brush',j,0,1,.46)
                for j in (0,3,4,7):
                    put('kick',j,0,1,.87)
            continue

        if track in ('menu','combat1','calm','hound','llama','duck'):
            for j in ([0,4] if track!='hound' else [0,2,3,4,6,7]):
                put('tuba',j,root+(7 if j==4 else 0),2.97 if track=='calm' else 1.51,.74)
            if track!='calm':
                for j in ([0,4] if track!='duck' else range(0,8,2)):
                    put('kick',j,0,1,.6)
                for j in (2,6):
                    put('brush',j,0,1.46,.29,.18)
            if track!='hound':
                for j in ([1,5] if track!='calm' else [3]):
                    for interval in chord[1:]:
                        put('organ',j,root+12+interval,2.3 if track=='calm' else .81,.123,-.39)
        if combat or track=='hound':
            if track in ('combat2','hound'):
                for j in range(8):
                    put('hat',j,0,.6 if j%2 else .33,.135 if j%2 else .09,.32)
                for j in ([0,3,5,6,7] if track=='combat2' else range(8)):
                    put('surf',j,root+12+chord[(j+b%2)%4],1.14,.38,-.26)
                if b%4==3:
                    for j in (5,6,7):
                        put('tom',j,52-j,1,.6)
            elif track=='combat3':
                for j in (0,3,4,7):
                    put('tom',j,root+5,1,.58)
                for j in (2,6):
                    put('clank',j,root+24,1,.26,.21)
                    put('brush',j,0,1,.31)
            if track in ('combat1','hound'):
                if b%2 or track=='hound':
                    put('ghost',1,root+24,4,.24,.35)
                    put('ghost',5,root+24+chord[1],2,.2,.35)
                continue
            if track=='combat2':
                continue
        for j,n,d in THEME[b]:
            if track=='calm' and j%2:
                continue
            if track=='duck':
                n = root+24+chord[(j+2*b)%4]
            inst = {'menu':'toy' if b%4<2 else 'ghost','calm':'toy','llama':'surf',
                    'duck':'quack','combat3':'organ'}[track]
            put(inst,j,n,d if inst!='duck' else .9,.32 if inst=='organ' else .43,.18)
            if track=='llama' and j%2==0:
                put('clank',j,n+7,1,.16,-.45)
            if track in ('duck','llama') and j in (0,4):
                put('toy',j+1,n,1,.18,-.46)
        if track=='menu' and b%4==3:
            for j in [4,5,6,7]:
                put('surf',j,root+12+chord[j-4],.65,.22,-.52)
    return np.stack([wrap(room(y,.82,.21),LENGTH) for y in out.T],axis=1)


def area(zone,i):
    """Wind shared across ears, independent close textures. Avoid short phase loops."""
    d = 8
    wind = mix(noise(9,66,530,1.5,.82), (3.64,.65*noise(6,136,870,1.3,1.2)))
    def ear():
        parts = [wind,.33*noise(9,180,1400,1.3,.68)]
        if zone in ('docks','pier','sump','fish','resort','pool','river','slides','laundry','tunnel'):
            parts += [(.6,.27*grains(noise(.32,240,6400),7.6,107,.17))]
            parts += [(rng.uniform(0,8),.23*fm(.218,rng.uniform(310,680),1360)) for _ in range(16)]
        elif zone in ('industrial','powerhouse','asylum','grill','boiler','clock'):
            parts += [.74*fm(9,52+i,51+i,1.71,2,.4,.62,.02)]
            parts += [(j,.28*latch(367)) for j in range(8)]
        elif zone in ('crypt','void','archive','library','hotel'):
            parts += [(.29*j,.52*fm(8.7,hz(n+i%5),index=1,decay=1,attack=.51)) for j,n in enumerate([34,41,46,47])]
        elif zone in ('wheel','court','ride','tent'):
            parts += [(1.77*j,.26*fm(.76,147+j*30,112,1.76,2,2,.22,.11)) for j in range(5)]
        else:
            parts += [(rng.uniform(0,8),.27*modal(.61,rng.uniform(441,1460))) for _ in range(12)]
            parts += [(rng.uniform(0,8),.21*throat(1.22,rng.uniform(87,182),112,'amuo')) for _ in range(4)]
        return wrap(mix(*parts),d)
    return np.stack([ear(),ear()],axis=1)


def build():
    for name in ('menu','calm','combat1','combat2','combat3','hound','llama','boss1','boss2','boss3','duck'):
        print('Scoring',name,flush=True)
        add('music_'+name,'score',lambda:arrange(name),loop=True,gain=-3 if name in ('combat2','combat3') else 0)
    zones = {'resort','pool','river','slides','hotel','boiler'}
    for key in ('classic','big'):
        zones.update(r['zone'] for r in json.loads((ROOT/f'data/maps/{key}.json').read_text())['rooms'].values())
    for i,zone in enumerate(sorted(zones)):
        add('amb_'+zone,'bed',lambda:area(zone,i),loop=True)

"""Auditable stereo stress mix, 30 s. A proxy for masking, not a Godot recording."""
from check import OUT, sheet, read, peak, rows
from synth import *

N = SR*30
now = np.arange(N)/SR
seed('30s')
groups = {k:np.zeros((N,2)) for k in ['score','world','guns','feedback','tells']}
windows = []
dips = []
index = {}


def fire(group,key,at,level=1,pan=0,variants=1):
    i = index.get(key,0)
    index[key] = (i+1)%variants
    x = read(key,i)
    start = round(at*SR)
    n = min(len(x),N-start)
    if n <= 0:
        return
    if x.ndim==1:
        x = x[:,None] * np.sqrt([1-pan,1+pan])
    groups[group][start:start+n] += x[:n]*level*amp(rows[key]["volume"])
    if group=='tells':
        windows.append((key,start,start+int(.27*SR)))
        dips.append(at)


def fight():
    for i in range(3):
        x = read('music_combat'+str(i+1))[:N]
        fade = np.clip((now-7*i)/1.8,0,1)
        groups['score'] += .6*x*fade[:,None]
    groups['world'] += np.tile(read('amb_pier'),(4,1))[:N]
    for j in range(90):
        fire('world','step_water' if 25<j<36 else 'step_wood',j*.325,.52,0,5)
    for j in range(28):
        fire('world','groan_'+rng.choice(['walker','runner','spitter','brute']),j*1.03,rng.uniform(.17,.42),rng.uniform(-.85,.85),4)
    for j in range(32):
        fire('world','smg',.269+j*.87,.23,.67,4)
    for at,weapon,length,interval in [(1.3,'pistol',7,.26),(4.4,'smg',19,.098),(8.6,'shotgun',4,.97),
                                        (14.2,'ak',26,.113),(18,'minigun',33,.078),(24.3,'p90',27,.072),(27.1,'inlaws',3,.89)]:
        for i in range(length):
            t = at+interval*i
            fire('guns',weapon,t,rng.uniform(.8,1),0,4)
            if i%3:
                fire('feedback','hit' if i%5 else 'headshot',t+.05,.84,0,4)
            if i%4==2:
                fire('feedback','kill',t+.09,.8,0,4)
                fire('world','death',t+.08,.28,-.47,3)
        if at<19:
            fire('world','reload',at+length*interval,1,0,3)
    for key,at in [('windup',2.13),('hound_windup',5.27),('spit',9.72),('windup',14.8),
                   ('windup',19.3),('rotWarn',22.06),('rotPaws',24.5),('rotCharge',27.23)]:
        fire('tells',key,at,.9,rng.uniform(-.68,.68))
    for at,key in [(0,'round'),(3.2,'blip'),(6.4,'fireball_impact'),(7,'buy'),(13,'boom'),
                   (17.5,'react_steam_bath'),(20.95,'blip'),(22.74,'rotRush'),(23.8,'hurt'),(29.3,'down')]:
        fire('world',key,at,.82)
    for t in [0]+dips:
        dip = np.interp(now,[t,t+.05,t+.25,t+.65],[0,8,8,0])
        groups['score'] *= amp(-dip[:,None])
    for t in dips:
        dip = np.interp(now,[t,t+.02,t+.31,t+.58],[0,8,8,0])
        groups['guns'] *= amp(-dip[:,None])
    # Default Master gain. Check headroom before allowing a limiter to hide problems.
    master = .8*amp(-4)
    raw = master*sum(groups.values())
    print('raw peak dBTP %.2f, integrated %.2f LUFS'%(peak(raw),loudness(raw)))
    for k,x in groups.items():
        print(k,'%.2f LUFS'%loudness(master*x))
    rest = sum(v for k,v in groups.items() if k!='tells')
    filt = signal.butter(3,[700,3800],fs=SR,btype='bandpass',output='sos')
    margins = []
    for k,a,b in windows:
        cue = signal.sosfilt(filt,groups['tells'][a:b],axis=0)
        bg = signal.sosfilt(filt,rest[a:b],axis=0)
        m = db(rms(cue)/rms(bg))
        print('%6.2f  %-18s %+5.1f dB'%(a/SR,k,m))
        margins.append(m)
    print('median tell margin %.1f dB, min %.1f dB'%(np.median(margins),min(margins)))
    # Preserve all dynamics in this export, with a protective trim if required.
    mixout = raw*amp(min(-1.7-peak(raw),0))
    print('export peak dBTP %.2f, integrated %.2f LUFS'%(peak(mixout),loudness(mixout)))
    sf.write(OUT/'fight.wav',mixout,SR,subtype='PCM_24')
    sheet('fight',[('30 second fight',mixout),('Attack tells',groups['tells']),('Music',groups['score']),
                   ('Weapons',groups['guns']),('World',groups['world']),('Hit confirms',groups['feedback'])])


if __name__=='__main__':
    fight()

"""Decode the shipped files. Report 4x peak, gated BS.1770, loop seams and variant similarity."""
import csv
import json
from collections import defaultdict
from itertools import combinations
import matplotlib
matplotlib.use('Agg')
from matplotlib import pyplot as plt
from synth import *

OUT = ROOT/'.builds/audio'
OUT.mkdir(parents=True,exist_ok=True)
rows = json.loads((ROOT/'data/sounds.json').read_text())


def read(key,i=0):
    x,rate = sf.read(ROOT/rows[key]['files'][i][6:])
    assert rate == SR and np.isfinite(x).all()
    return x


def peak(x):
    return db(abs(signal.resample_poly(x,4,1,axis=0)).max())


def spectrum(x):
    f,p = signal.welch(x,fs=SR,nperseg=min(len(x),4096))
    return [10*np.log10(1.e-12+p[(f>=l)&(f<h)].sum()/p.sum())
            for l,h in [(20,200),(200,2500),(2500,18000)]]


def sheet(name,items):
    fig,axs = plt.subplots(len(items),2,figsize=(12,1.7*len(items)),squeeze=False,layout='constrained')
    for (key,x),(a,b) in zip(items,axs):
        if x.ndim==2:
            x = x.mean(axis=1)
        n = max(1,len(x)//880)
        arr = x[:len(x)//n*n].reshape(-1,n)
        xx = np.arange(len(arr))*n/SR
        a.fill_between(xx,arr.min(axis=1),arr.max(axis=1),color='#187878')
        a.set(xlim=(0,len(x)/SR),title=f'{key}   {loudness(x):.1f} LUFS (mono)',ylabel='FS')
        nfft = 1024 if len(x)>SR else 256
        f,t,s = signal.stft(x,SR,nperseg=nfft,noverlap=nfft//2)
        b.pcolormesh(t,f/1000,db(abs(s)),vmin=-86,vmax=-23,cmap='magma',shading='auto',rasterized=True)
        b.set(ylim=(0,13),ylabel='kHz',xlim=(0,len(x)/SR))
    for a in axs[-1]:
        a.set(xlabel='seconds')
    fig.savefig(OUT/(name+'.png'),dpi=115)
    plt.close(fig)


def verify():
    stats = defaultdict(list)
    seams = []
    onsets = []
    correlations = []
    peaks = []
    for key,row in rows.items():
        if 'alias' in row:
            continue
        vs = []
        for i,path in enumerate(row['files']):
            x = read(key,i)
            q = loudness(x)
            true = peak(x)
            peaks.append((true,key))
            if row['loop']:
                # Compare the boundary to normal sample differences in the surrounding 100 ms.
                d = abs(np.diff(np.concatenate((x[-2400:],x[:2400])),axis=0))
                seam = (d[2399].max()/np.quantile(d,.999))
                seams.append((seam,key))
                onset = None
            else:
                onset = 1000*np.argmax(abs(x)>abs(x).max()*.025)/SR
                onsets.append((onset,key))
                vs.append(x[:SR//2])
                seam = None
            if row['group']=='score':
                assert x.shape == (32*SR,2)
            stat = [path,q,true,*spectrum(x if x.ndim==1 else x.mean(axis=1)),onset,seam]
            stats[row['group']].append(stat)
        for a,b in combinations(vs,2):
            n = min(len(a),len(b))
            correlations.append((abs(np.corrcoef(a[:n],b[:n])[0,1]),key))
    with open(OUT/'clips.csv','w') as f:
        w = csv.writer(f)
        w.writerow(['file','LUFS','dBTP','low dB','mid dB','high dB','onset ms','seam ratio'])
        for group,entries in sorted(stats.items()):
            w.writerows(entries)
            a = np.array([r[1:6] for r in entries])
            print('|',group,'|',len(a),'|',round(np.median(a[:,0]),1),'|',round(max(a[:,1]),1),'|',
                  ' / '.join('%.1f'%v for v in np.median(a[:,2:],axis=0)),'|',flush=True)
    for name,values in [('peak',peaks),('onset',onsets),('seams',seams),('corr',correlations)]:
        print(name,len(values),'median %.3f'%np.median([v for v,k in values]),'worst',
              [(round(float(v),3),k) for v,k in sorted(values,reverse=True)[:8]])
    print('very similar variants',sorted({k for v,k in correlations if v>.97}))
    for title,keys in [('combat',['pistol','smg','shotgun','hit','windup','groan_walker','blip','rotWarn']),
                       ('world',['round','machine','box_roll','perk_luck','music_menu','music_combat1','amb_pier'])]:
        sheet(title,[(k,read(k)) for k in keys])
    assert max(onsets)[0] < 5 and max(peaks)[0] < -1 and max(seams)[0] < 1.5


if __name__=='__main__':
    verify()

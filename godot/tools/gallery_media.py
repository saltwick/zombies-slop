"""Encode the game's timed frames. Measure flash pairs and keep a review strip for each take."""
import json
import os
import subprocess
import wave
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path('.shots/gallery')
RAW = ROOT / '.raw'
FPS = 30
values = np.arange(256, dtype=np.float32) / 255
LINEAR = np.where(values <= 0.04045, values / 12.92, ((values + .055) / 1.055)**2.4)


class Flashes:
    """Count opposing transitions in rolling seconds, at least 25% of the image in each.
    Track changes from local extrema, so slower ramps can also cross the threshold.
    """
    def __init__(self, threshold):
        self.threshold = threshold
        self.edges = []
        self.lo = None

    def frame(self, n, x, red=None):
        if self.lo is None:
            self.lo = self.hi = x
            self.lr = self.hr = red
            return
        up = (x - self.lo >= self.threshold)
        down = (self.hi - x >= self.threshold)
        if red is not None:
            up &= red | self.lr
            down &= red | self.hr
        else:
            up &= self.lo < .8
            down &= x < .8
        # A pan across a checkerboard can cross both thresholds in one frame.
        # One frame cannot supply two consecutive changes, take the larger area.
        plus, minus = up.sum(), down.sum()
        sign = 1 if plus >= minus else -1
        if max(plus,minus)*4 >= x.size and (not self.edges or self.edges[-1][1] != sign):
            self.edges.append((n,sign))
        # Reset each pixel only after a qualifying step in that direction.
        low = (x < self.lo) | down | up
        high = (x > self.hi) | up | down
        self.lo = np.where(low,x,self.lo)
        self.hi = np.where(high,x,self.hi)
        if red is not None:
            self.lr = np.where(low, red, self.lr)
            self.hr = np.where(high, red, self.hr)

    def peak(self):
        return max((sum(t <= i < t+FPS for i,_ in self.edges)//2 for t,_ in self.edges), default=0)


def encode(file):
    folder = file.parent
    name = folder.name
    stamp = file.stat().st_mtime_ns
    meta = json.loads(file.read_text())
    times = np.array(meta['times'])
    dur = meta['duration']
    frames = [np.abs(times - n/FPS).argmin() for n in range(round(dur*FPS))]
    paths = [folder / ('%04d.jpg' % i) for i in frames]
    with wave.open(str(folder/'audio.wav')) as wav:
        secs = wav.getnframes()/wav.getframerate()
        peak = int(np.max(np.abs(np.frombuffer(wav.readframes(wav.getnframes()), '<i2').astype('i'))))
    if not peak or abs(secs-dur) > .10:
        raise ValueError((name,'silent or short',peak,secs))
    # AudioEffectRecord may miss the first mix block. Allow one video frame for input and rendering.
    delay = round(1000 * max(0,dur-secs + .023))
    movie = folder / 'ready.mp4'
    cmd = ['ffmpeg','-loglevel','error','-y','-threads','2','-f','image2pipe','-framerate','30','-c:v','mjpeg','-i','-',
           '-i',str(folder/'audio.wav'),'-af',f'adelay={delay}:all=1,apad','-t',str(len(paths)/FPS),
           '-vf','scale=960:540:in_range=full:out_range=tv,format=yuv420p','-c:v','libx264','-threads','3',
           '-crf','18','-preset','veryfast','-c:a','aac','-b:a','160k','-movflags','+faststart',str(movie)]
    with subprocess.Popen(cmd,stdin=subprocess.PIPE) as job:
        for p in paths + [paths[-1]]:
            job.stdin.write(p.read_bytes())
    if job.returncode:
        raise RuntimeError(name)
    # The recorder may already have discarded a take and begun its replacement.
    if file.stat().st_mtime_ns == stamp and not (folder/'recording').exists():
        inspect_movie(movie,folder,name,paths,delay,peak,meta,stamp)


def inspect_movie(movie,folder,name,paths,delay,peak,meta,stamp):
    # One pixel per 3x3 cell of the final movie. Both tests use linear RGB.
    lum, sat = Flashes(.10), Flashes(20/320)
    samples = [3,10,13,18,25] + list(np.linspace(33,len(paths)-3,4,dtype=int))
    strip = Image.new('RGB',(160*len(samples),108))
    ImageDraw.Draw(strip).text((3,1),name)
    best = -1
    with subprocess.Popen(['ffmpeg','-loglevel','error','-threads','2','-i',str(movie),'-vf','scale=320:180:flags=neighbor',
                           '-pix_fmt','rgb24','-threads','1','-f','rawvideo','-'],stdout=subprocess.PIPE) as dec:
        for n in range(len(paths)):
            rgb = np.frombuffer(dec.stdout.read(320*180*3),np.uint8).reshape(180,320,3)
            r,g,b = LINEAR[rgb].transpose(2,0,1)
            y = .2126*r+.7152*g+.0722*b
            lum.frame(n,y)
            sat.frame(n,np.maximum(0,r-g-b), (r>0) & (r>=4*(g+b)))
            if n in samples:
                strip.paste(Image.fromarray(rgb).resize((160,90)),(160*samples.index(n),18))
            if n == 3:
                start = y
            if 10 <= n < len(paths)-6:
                score = np.mean(np.minimum(.25,abs(y-start))) - .03*max(0,y.mean()-.60)
                if score > best:
                    best, poster = score, n
    if (folder/'take.json').stat().st_mtime_ns != stamp or (folder/'recording').exists():
        return
    (folder/'seen').unlink(missing_ok=True)
    (folder/'failed').unlink(missing_ok=True)
    strip.save(folder/'review.jpg',quality=92)
    if not name.endswith('_dark'):
        Image.open(paths[poster]).save(folder/'approved.jpg',quality=89)
    os.replace(movie,folder/'approved.mp4')
    g, r = lum.peak(), sat.peak()
    times = np.array(meta["times"])
    result = dict(method=2,sounds=meta['sounds'],general=g,red=r,per_s=max(g,r),ok=max(g,r)<=3,
                  gap=round(1000*max(np.diff(times))),delay=delay,peak=peak,frames=len(paths),poster=int(poster))
    tmp = folder/'result.tmp'
    tmp.write_text(json.dumps(result))
    tmp.replace(folder/'result.json')
    print(name, 'max gap',result['gap'],'ms',g,r,meta['sounds'],flush=True)


def pending():
    for f in sorted(RAW.glob('*/take.json'),key=lambda p:p.stat().st_mtime):
        result = f.with_name('result.json')
        error = f.with_name('failed')
        if (f.parent/'recording').exists():
            continue
        if error.exists() and error.stat().st_mtime > f.stat().st_mtime:
            continue
        if not result.exists() or f.stat().st_mtime > result.stat().st_mtime:
            yield f



"""Offline instrument rack. Durations in seconds, frequency in Hz, mono until panning."""
from pathlib import Path
import zlib
import numpy as np
import soundfile as sf
import pyloudnorm as pyln
from scipy import signal
from functools import lru_cache

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / 'assets/audio'
SR = 48000
TAU = np.pi * 2
meter = pyln.Meter(SR)
rng = np.random.default_rng(0)


def seed(key):
    rng.bit_generator.state = np.random.default_rng(zlib.crc32(key.encode())).bit_generator.state


def tvec(d):
    return np.arange(round(d * SR)) / SR


def hz(n):
    return 440 * 2 ** ((n - 69) / 12)


def rms(x):
    return np.sqrt(np.mean(x*x) + 1.e-18)


def db(x):
    return 20 * np.log10(np.maximum(1.e-12, x))


def amp(d):
    return 10 ** (d / 20)


def env(t, attack=.001, decay=4, release=.012):
    d = t[-1]
    return np.minimum(1, t/attack) * np.exp(-decay*t/d) * np.minimum(1, (d-t)/release)


def mix(*parts):
    """One ndarray or (delay, ndarray) per layer."""
    offsets = [(round(p[0]*SR), p[1]) if isinstance(p, tuple) else (0,p) for p in parts]
    out = np.zeros(max(i+len(x) for i,x in offsets))
    for i,x in offsets:
        out[i:i+len(x)] += x
    return out


def fm(d, f, end=None, index=0, ratio=2, decay=4, attack=.001, vibrato=0):
    t = tvec(d)
    fq = f * ((end or f)/f) ** (t/d) * (1 + vibrato * np.sin(35*t))
    p = (TAU/SR) * np.cumsum(fq)
    return np.sin(p + index*np.sin(p*ratio)*np.exp(-2*t/d)) * env(t,attack,decay)


@lru_cache(maxsize=512)
def bp(lo,hi):
    return signal.butter(2, [lo,hi], 'bandpass', fs=SR, output='sos')


def band(x, lo, hi):
    y = signal.sosfilt(bp(lo,hi), x)
    return y / rms(y)


def noise(d,lo=90,hi=5200,decay=5,attack=.0005):
    t = tvec(d)
    return band(rng.normal(size=len(t)),lo,hi) * env(t,attack,decay)


def modal(d, f, ratios=(1,2.67,4.94,7.98), decay=5):
    """Inharmonic damped modes, upper modes decay faster."""
    t = tvec(d)
    x = np.zeros_like(t)
    for i,r in enumerate(ratios):
        if f*r < 19500:
            x += np.sin(TAU*t*f*r) * env(t,.0006,decay+i*2) / (1+i*.65)
    return x


def pluck(d, f, sustain=.997):
    """Fractionally tuned Karplus-Strong loop with one-pole reflection loss."""
    lag = SR/f - .5
    n = int(lag)
    frac = lag - n
    a = np.zeros(n+3)
    a[0] = 1
    a[n:] = -sustain * np.array([1-frac,1,frac]) * .5
    t = tvec(d)
    x = np.zeros_like(t)
    x[:n] = rng.normal(size=n)
    x[:n] -= x[:n].mean()
    y = signal.lfilter([1],a,x)
    return y / rms(y) * env(t,.001,1,.05)


VOWELS = {'a':(730,1090,2440),'o':(480,820,2600),'i':(300,2180,2990),
          'u':(285,710,2130),'e':(530,1810,2490),'m':(250,1150,2100)}


def throat(d, f, end, vowels='ao', rough=.4):
    """Jittered glottal pulse, turbulent breath and morphing parallel formants."""
    t = tvec(d)
    jitter = np.interp(t,np.arange(0,d+.017,.017),rng.normal(size=len(np.arange(0,d+.017,.017))))
    pitch = f * (end/f)**(t/d) * (1+.035*np.sin(31*t)+.085*rough*jitter)
    p = np.cumsum(pitch)/SR
    source = signal.sawtooth(TAU*p,.85) * (1+rough*np.sin(np.pi*p))
    source += rough*.095*rng.normal(size=len(t))
    x = .3*source
    for i,v in enumerate(vowels):
        weight = np.maximum(0,1-abs(t/d*(len(vowels)-1)-i))
        for fr,gain in zip(VOWELS[v],(1,.62,.3)):
            fr = int(fr*np.clip((f/125)**.24,.63,1.43))
            x += weight * gain * band(source,int(fr*.91),int(fr*1.09))
    return x * env(t,.008,1.15,.06) * (.85+.14*np.sin(13*t+3*np.sin(7*t)))


def grains(source, d, count, width=.04, pitch=(.7,1.6)):
    x = np.zeros(round(d*SR))
    for _ in range(count):
        n = min(len(x),round(width*rng.uniform(.4,1.5)*SR))
        speed = rng.uniform(*pitch)
        i = rng.integers(0,len(x)-n+1)
        j = rng.integers(len(source))
        indices = (j + np.arange(n)*speed).astype(int) % len(source)
        x[i:i+n] += source[indices] * np.hanning(n) * rng.uniform(.3,1)
    return x / rms(x)


def room(x, rt=.48, wet=.16):
    """Early reflections and a diffuse, damped synthetic impulse response."""
    t = tvec(rt)
    ir = band(rng.normal(size=len(t)),140,4400)*np.exp(-7*t/rt)
    ir[t < .021] = 0
    for delay,g in [(.011,14),(.017,-10),(.031,8),(.046,-7)]:
        ir[round(delay*SR)] += g
    y = signal.fftconvolve(x,ir)
    return mix(x,wet*y*np.linalg.norm(x)/max(np.linalg.norm(y),1e-9))


def soften(x, drive=.55):
    return np.tanh(x*drive/(rms(x)*3))


def transient(x, strength=.45):
    power = x*x
    def follower(seconds):
        a = np.exp(-1/(seconds*SR))
        return signal.lfilter([1-a],[1,-a],power)
    return x * (1 + strength*np.clip(np.sqrt(follower(.002)/(follower(.04)+1.e-7))-1,-.5,1))


def wrap(x,d):
    """Fold note and convolution tails back over the downbeat."""
    n = round(d*SR)
    out = np.zeros(n)
    for i in range(0,len(x),n):
        a = x[i:i+n]
        out[:len(a)] += a
    return out


def loudness(x):
    if len(x) < int(.4*SR):
        x = np.concatenate([x,np.zeros((int(.4*SR)-len(x),)+x.shape[1:])])
    return meter.integrated_loudness(x)


def finish(x, target, loop=False):
    hp = signal.butter(2,35,'highpass',fs=SR,output='sos')
    if loop:
        x = signal.sosfilt(hp,np.concatenate((x[-SR:],x)),axis=0)[SR:]
    else:
        x = signal.sosfilt(hp,x)
        x = soften(transient(x,.22),.8)
        x = x[max(0,np.argmax(abs(x)>.025*np.max(abs(x)))-24):]
        x[:24] *= np.linspace(0,1,24)
        x[-240:] *= np.linspace(1,0,240)
    assert rms(x)>1.e-7
    return x * min(amp(target-loudness(x)),.71/np.max(abs(x)))

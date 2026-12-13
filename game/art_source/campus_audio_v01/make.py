"""Morning at UIT. Run in this directory with NumPy, SciPy and FFmpeg."""
from pathlib import Path
import subprocess as sp
import re
import sys

import numpy as np
from scipy.signal import butter, sosfilt

SR = 44100
B = .625
out = Path('../../assets/audio/campus')
demo = Path('../../../.tmp/listen')
rng = np.random.default_rng(302)
sin = np.sin
pi = np.pi


def read(path, channels=1):
    raw = sp.check_output(['ffmpeg','-v','error','-i',str(path),'-ar',str(SR),'-ac',str(channels),'-f','f32le','-'])
    return np.frombuffer(raw,'<f4').reshape(-1,channels).squeeze()


def measure(path):
    log = sp.run(['ffmpeg','-nostats','-i',str(path),'-af','ebur128=peak=true','-f','null','-'],
                 capture_output=True,text=True,check=True).stderr.split('Summary:')[-1]
    return [float(re.search(key+r':\s+(-?[\d.]+)',log)[1]) for key in ['I','Peak']]


def band(x,lo,hi):
    return sosfilt(butter(2,[lo,hi],'band',fs=SR,output='sos'),x,axis=0)


def unit(x):
    return x / max(1e-8,np.std(x))


def save(name,x,step=False):
    path = out/(name+'.ogg')
    x = band(x,65 if not step else 90,15500)
    x = np.tanh(unit(x)*.32)
    # Taper codec boundaries after filtering (3 ms).
    edge = np.sin(np.linspace(0,pi/2,132))[:,None]**2
    x[:132] *= edge
    x[-132:] *= edge[::-1]
    gain = -8 if step else -11
    for _ in range(4):
        sp.run(['ffmpeg','-v','error','-y','-f','f32le','-ar','44100','-ac','2','-i','-',
                '-af',f'volume={gain}dB','-c:a','libvorbis','-q:a','3',str(path)],
               input=x.astype('<f4').tobytes(),check=True)
        loud,peak = measure(path)
        delta = -8-peak if step else min(-18-loud,-2-peak)
        if abs(delta)<.18:
            break
        gain += delta
    print(name,loud,peak,flush=True)


def place(buf,x,sec,pan=0):
    start = round(SR*sec)%len(buf)
    if x.ndim==1:
        x = x[:,None]*np.sqrt([1-pan,1+pan])
    n = min(len(x),len(buf)-start)
    buf[start:start+n] += x[:n]
    buf[:len(x)-n] += x[n:]


def space(x,wet):
    y = x.copy()
    for i in range(22):
        y += wet*np.roll(x[:,::-1],int(SR*(.026+i*.024+rng.uniform(0,.012))),axis=0)*np.exp(-i/7)
    return y


guitars = {int(f.stem[1:]):read(f) for f in Path('.').glob('g*.flac')}


def voice(key,beats,kind):
    t = np.arange(round(SR*beats*B))/SR
    a = 2*pi*440*2**((key-69)/12)*t
    if kind=='guitar':
        k = min(guitars,key=lambda v:abs(v-key))
        sample = guitars[k]
        x = np.interp(np.arange(len(t))*2**((key-k)/12),np.arange(len(sample)),sample,right=0)
        x = band(x,95,5300)
    elif kind=='keys':
        x = sin(a+.74*sin(2.002*a)*np.exp(-6*t))+.28*sin(a*1.002)+.13*sin(a*2)
    elif kind=='bass':
        x = np.tanh(1.25*sin(a)+.52*sin(2*a)+.16*sin(3*a))
    else:
        x = sin(a)+.17*sin(3*a)+.055*sin(5*a)
    return x/np.max(abs(x)) * np.exp(-t*(1.1 if kind!='bell' else 4))*np.minimum(t/.006,1)*np.minimum((t[-1]-t)/.09,1)


# Root and right-hand voicings. Dmaj9, C#m7, Bm9, E13, Amaj9, F#m9, Gmaj7, A/C#.
harmony = [(38,54,57,61,64),(37,52,56,59,64),(35,50,54,57,61),(40,52,56,62,66),
           (33,52,56,59,61),(42,52,57,61,68),(43,54,59,62,66),(37,52,57,61,64)]
progression = [0,1,2,3,4,5,2,3,0,7,5,1,2,7,0,3,5,1,0,4,2,1,0,3,0,7,2,3,4,5,0,3]
# Phrases answer the opening E F# A C# B A. Negative entries are rests.
phrases = [
    [76,78,81,85,83,81], [80,76,73,76], [74,76,78,81,78], [76,71,73],
    [73,76,80,83,81], [80,78,76,73], [71,73,74,78,76], [71,68],
    [81,85,88,85,83], [81,76,73], [76,78,81,80,76], [73,71],
    [74,78,81,85,83], [80,81,76], [78,76,74,73], [71,76],
    [85,81,78,76], [80,83,85,80], [81,78,76,73], [71,73,76],
    [74,73,71,66], [68,71,73], [69,73,76], [], [76,78,81,85,83,81],
    [76,73,69], [71,74,78,81], [80,76], [73,76,81], [78,73], [69,76], []]


def rhythm(buf,bar,zone):
    soft = zone!='court_drums'
    for j in range(16):
        t = np.arange(int(.32*SR))/SR
        noise = rng.normal(size=t.size)
        sec = B*(4*bar+j/4+(.048 if j%2 else 0))
        if j in ([0,10] if soft else [0,6,10,13 if bar%2 else 15]):
            kick = sin(2*pi*(64*t+2.5*(1-np.exp(-38*t))))*np.exp(-14*t)
            place(buf,kick*(.33 if soft else .62),sec)
        if j in (4,12):
            rim = .55*sin(2*pi*380*t)*np.exp(-85*t)+band(noise,500,4900)*np.exp(-29*t)
            place(buf,rim*(.2 if soft else .5),sec+.012,-.19)
        if j%2==0 or (bar%4==3 and j in (13,15)):
            place(buf,band(noise,5200,10800)*np.exp(-63*t)*rng.uniform(.04,.105),sec,.35)


def music(zone):
    bars = 32 if zone=='courtyard' else 24
    buf = np.zeros((SR*5*bars//2,2))
    for i in range(bars):
        if zone=='court_drums':
            rhythm(buf,i,zone)
            continue
        root,*ch = harmony[progression[i]]
        def note(at,key,dur,kind,gain,pan):
            time = (4*i+at)*B+rng.uniform(-.008,.008)
            place(buf,voice(key,dur,kind)*gain*rng.uniform(.86,1.06),time,pan)
        quiet = zone=='toa_a'
        cafe = zone=='canteen'
        for beat in ([0,1.78,3.32] if cafe else [0,2.58] if i%3==1 and not quiet else [0]):
            for j,k in enumerate(ch):
                note(beat+.018*j,k,1 if cafe else 3.5,'keys',.115 if beat==0 else .067,(j-1.5)*.28)
        for b in ([0] if quiet else [0,1.55,2.55,3.55] if cafe else [0,2.7] if i%2 else [0,1.75,3.25]):
            note(b,root+(7 if b in (1.55,1.75) else 12 if b>3 else 0),1.65 if b==0 else .6,'bass',.12 if quiet else .23,0)
        if not quiet and zone!='court':
            for j,b in enumerate([.55,1.55,2.25,3.55] if zone=='buildings' else [.55,2.55]):
                note(b,ch[(i+j)%4]+12,.72,'guitar',.105 if zone=='buildings' else .065,-.42)
                if zone=='buildings' and j%2:
                    note(b,62,.23,'bell',.041,.4)
        if zone in ('canteen','courtyard') and 2<=i<bars-2 and i!=15:
            rhythm(buf,i,zone)
        melody = phrases[i]
        if i in (7,15) or (quiet and i%3==1) or (zone=='buildings' and i%2):
            melody = []
        if quiet:
            melody = melody[::2]
        times = [0,.56,1.07,2,2.8,3.52] if not quiet else [.1,1.55,2.78]
        for j,k in enumerate(melody):
            b = times[j]+(.2 if cafe else 0)
            lead = 'guitar' if zone in ('courtyard','court') and i%8<6 else 'keys'
            if zone in ('buildings','court') or quiet:
                k -= 12
            note(b,k,1.72 if j==len(melody)-1 else .82,lead,.265 if lead=='guitar' else .132,.13)
            if not quiet and i%4==0 and j in (0,2,3):
                note(b+.018,k,.62,'bell',.052,-.18)
    save('music_'+zone,space(buf,.12 if zone=='toa_a' else .064))


if __name__=='__main__' and 'music' in sys.argv:
    for z in ['courtyard','toa_a','buildings','canteen','court','court_drums']:
        music(z)



def atmosphere():
    rng = np.random.default_rng(19)
    n = SR*48
    birds = unit(band(read('birds.flac',2)[:n],200,9600))
    # Overlapping grains from separate parts of the room, no continuous speech.
    people = read('cafe.mp3')
    murmur = np.zeros_like(birds)
    for _ in range(2400):
        ix = rng.integers(len(people)-9000)
        place(murmur,people[ix:ix+9000]*np.hanning(9000),rng.uniform(0,48),rng.uniform(-.9,.9))
    murmur = unit(band(murmur,260,2450))
    engine = unit(band(read('bike.mp3'),100,3200))
    vehicles = np.zeros_like(murmur)
    for j in range(4):
        place(vehicles,engine[j*SR*10:(j+1)*SR*10]*np.hanning(10*SR),j*12+1,(-1)**j*.44)
    steps = []
    for i in range(1,4):
        foot = read(f'0{i}.ogg')
        at = max(0,min(len(foot)-6200,abs(foot).argmax()-1250))
        foot = unit(foot[at:at+6200]*np.minimum(np.hanning(6200)*5,1))
        steps.append(foot)
        save(f'step_0{i}',np.column_stack([foot,foot]),True)
    for zone in ['courtyard','lobby','corridor','canteen','court','parking']:
        buf = unit(band(rng.normal(size=(n,2)),110,480))*.18
        buf += murmur*dict(courtyard=.28,lobby=.32,corridor=.6,canteen=1,court=.39,parking=.08)[zone]
        if zone in ['courtyard','court','parking']:
            buf += birds*(.68 if zone=='courtyard' else .16)+vehicles*(1 if zone=='parking' else .16)
        if zone in ['corridor','lobby','court']:
            for start in [3,16,26,37]:
                for j in range(int(rng.integers(3,9))):
                    place(buf,steps[j%3]*.44,start+j*.42+rng.uniform(-.035,.035),j*.12-.55)
        if zone=='court':
            bounce = unit(band(read('../../assets/audio/basketball/dribble.wav'),130,2300))
            for start in [1,8,19,28,39,44]:
                for j in range(int(rng.integers(2,6))):
                    place(buf,bounce*.85,start+.55*j+rng.uniform(-.07,.07),sin(start)*.58)
        if zone in ['parking','canteen']:
            for pos in rng.uniform(0,48,6 if zone=='parking' else 19):
                t = np.arange(9300)/SR
                f = rng.uniform(680,980) if zone=='parking' else rng.uniform(1550,2900)
                hit = (sin(2*pi*t*f)+.4*sin(3.7*pi*t*f))*np.exp(-t*30)
                place(buf,hit,pos,rng.uniform(-.7,.7))
        buf = space(buf,.115 if zone in ('lobby','corridor') else .042)
        # Wrap a one-second overlap and move join away from file edge.
        ramp = np.linspace(0,pi/2,SR)[:,None]
        buf[:SR] = buf[:SR]*sin(ramp)+buf[-SR:]*np.cos(ramp)
        save('amb_'+zone,buf[:-SR])


if __name__=='__main__' and 'amb' in sys.argv:
    atmosphere()

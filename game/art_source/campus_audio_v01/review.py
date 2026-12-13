"""Run python review.py for measurement and listening renders (requires local preview for A)."""
from make import SR, out, demo, read, measure, np, sp, place, Path


def audit():
    files = sorted(out.glob('*.ogg'))
    assert len(files)==15
    print('file | frames | LUFS | dBTP | sub60 % | mono loss dB | seam')
    for p in files:
        x = read(p,2)
        loud,peak = measure(p)
        mono = x.mean(axis=1)
        energy = np.abs(np.fft.rfft(mono))**2
        bass = 100*energy[:int(len(x)*60/SR)].sum()/energy.sum()
        loss = 10*np.log10(np.mean(mono**2)/np.mean(x**2))
        seam = np.max(abs(x[0]-x[-1]))
        print(p.stem,len(x),loud if loud>-70 else 'short',peak,round(bass,2),round(loss,2),round(seam,5),flush=True)
        assert loss > -4 and peak <= -1.5 and seam < 2*np.std(np.diff(x,axis=0))
        if p.name.startswith('step'):
            assert len(x)<.15*SR
        else:
            seconds = 47 if p.name.startswith('amb') else 80 if p.stem=='music_courtyard' else 60
            assert abs(loud+18)<=1 and len(x)==seconds*SR
    print('15 files OK')


def render(name,buf):
    path=demo/(name+'.mp3')
    for gain in [0,None]:
        if gain is None:
            loud,peak = measure(path)
            gain = min(-20-loud,-2-peak)
        sp.run(['ffmpeg','-v','error','-y','-f','f32le','-ar','44100','-ac','2','-i','-',
                '-af',f'volume={gain}dB','-b:a','192k',str(path)],input=buf.astype('<f4').tobytes(),check=True)
    print(name,measure(path))


def listen():
    demo.mkdir(parents=True,exist_ok=True)
    old = out.parent/'campus_preview'
    for src,label in [(old,'a_original'),(out,'b_morning')]:
        if not src.is_dir():
            continue
        buf = np.zeros((SR*36,2))
        for stem,gain in [('music_courtyard',1),('amb_courtyard',.5 if src==old else .316)]:
            x = read(src/(stem+'.ogg'),2)
            buf += np.tile(x,(2,1))[:len(buf)]*gain*.6
        for j,t in enumerate(np.arange(3,10,(14 if src==old else 40)/120)):
            place(buf,read(src/f'step_0{j%3+1}.ogg',2)*(.25 if src==old else .142),t)
        buf[-SR:] *= np.linspace(1,0,SR)[:,None]
        render(label,buf)
    # Offline illustration, including a short original piano phrase.
    buf = np.zeros((90*SR,2))
    def clip(stem,start,end,gain,offset=0):
        n = (end-start)*SR
        x = read(out/(stem+'.ogg'),2)[offset*SR:offset*SR+n].copy()
        fade = np.sin(np.linspace(0,np.pi/2,2*SR))[:,None]
        x[:len(fade)] *= fade
        x[-len(fade):] *= fade[::-1]
        place(buf,x*gain,start)
    for z,start,end in [('courtyard',0,19),('court',17,36),('lobby',34,56),('corridor',54,65),('canteen',63,82),('parking',80,90)]:
        clip('amb_'+z,start,end,.15 if z in ('lobby','corridor','canteen') else .19)
    for z,start,end in [('courtyard',0,19),('court',17,36),('toa_a',34,43),('buildings',54,65),('canteen',63,82)]:
        clip('music_'+z,start,end,.6)
    clip('music_court_drums',25,35,.45,8)
    buf[25*SR:35*SR] *= np.interp(np.arange(10*SR)/SR,[0,.75,9,10],[1,.26,.26,1])[:,None]
    for j,key in enumerate([60,64,67,72,74,76,72,69,67,64,60]):
        place(buf,read(out.parent/f'piano/piano_{key:03}.wav',2)*.55,43+j*.76)
    for j,t in enumerate([26,27,27.6,29,32]):
        place(buf,read(out.parent/'basketball/dribble.wav',2)*.37,t)
    for start in (4,15,37,56,76):
        for i in range(12):
            place(buf,read(out/f'step_0{i%3+1}.ogg',2)*.142,start+i/3)
    render('campus_90s',buf)


if __name__=='__main__':
    audit()
    listen()

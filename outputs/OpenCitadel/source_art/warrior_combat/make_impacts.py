"""Render four mono PCM16 impact cues using Python 3 and the project's hit.wav."""
import math as m, random, wave, struct
from pathlib import Path
import os
ROOT=Path(os.environ['ARM_DIR']).resolve()
ROOT.mkdir(parents=True, exist_ok=True)
project=Path(__file__).resolve().parents[2]
SR=44100
TAU=m.tau
def ramp(v):
    x=min(1.,max(v,0.))
    return x*x*(3-2*x)
def sig(t,start,decay,attack=.0006):
    return 0. if t<=start else ramp((t-start)/attack)*m.exp(-(t-start)/decay)
def read_hit():
    with wave.open(str(project/'assets/audio/hit.wav')) as w:
        assert w.getnchannels()==1 and w.getsampwidth()==2
        return [v[0]/32768 for v in struct.iter_unpack('<h',w.readframes(w.getnframes()))],w.getframerate()
hit,rate=read_hit()
def sample(v):
    a=int(v)
    if a+1>=len(hit):return 0.
    return hit[a]+(v-a)*(hit[a+1]-hit[a])
# The noise is filtered both above and below to limit fizz and DC.
class Band:
    def __init__(self):
        self.hp=self.lp=self.lp2=0.
    def __call__(self,v,low,high):
        k=1-m.exp(-TAU*high/SR)
        self.hp+=(1-m.exp(-TAU*low/SR))*(v-self.hp)
        self.lp+=k*(v-self.hp-self.lp)
        self.lp2+=k*(self.lp-self.lp2)
        return self.lp2
# duration, thump ending pitch, resonance scale, decay, shell, brush direction
params=[(.263,100,1.00,.034,.92,-1),(.281,92,1.074,.039,1.,1),
        (.224,113,1.172,.028,.84,0),(.501,72,.928,.062,1.28,1)]
def make(number,config):
    dur,f,scale,life,body,dirn=config
    finish=number==4
    rng=random.Random(717*number)
    ring=[(hz*scale*rng.uniform(.99,1.01),amp*rng.uniform(.90,1.1),life_ms*.001*(1.38 if finish else .80),rng.random()*TAU)
      for hz,amp,life_ms in [(395,.043,33),(714,.032,49),(1137,.037,79),(1149,.018,54),(1824,.032,83),(1846,.024,46),(2618,.024,41),(3781,.022,25),(4591,.012,14)]]
    knock,cut,click,swish,highpass=[Band() for i in range(5)]
    buf=[]
    for n in range(round(dur*SR)):
        t=n/SR
        white=rng.uniform(-1,1)
        # Fast edge scrape followed by two smaller contacts at the hilt.
        edge=click(white,1450,7550)*(sig(t,0,.006,.00025)*.84+sig(t,.011,.0037)*.47+sig(t,.024,.004)*.20)
        edge+=cut(rng.uniform(-1,1),480,4250)*(.75*sig(t,.001,.020)+.24*sig(t,.017,.031,.005))
        # Irregular midrange crack and compressive low impact with pitch fall.
        bass=m.sin(TAU*(f*t+1.63*(1-m.exp(-t/.010))))*.43*sig(t,.001,life,.002)
        bass+=m.sin(TAU*(1.87*f*t+1.12*(1-m.exp(-t/.006))))*.14*sig(t,0,.019)
        bass+=knock(white,115,1200)*1.90*sig(t,.0005,life*.83)
        # Fold in the original impact, fading before its second pulse.
        bass+=sample(t*rate*scale)*sig(t,0,.043)*.78*ramp((.064-t)/.020)
        # Short nonharmonic steel modes and the blade's moving air.
        steel=sum(a*m.sin(TAU*t*hz+phase)*sig(t,.002,d) for hz,a,d,phase in ring)
        glide=ramp(t/(.22 if finish else .11))
        brush=swish(rng.uniform(-1,1),260+550*dirn*(glide-.5),1700+2200*dirn*(glide-.5))
        brush*=sig(t,.008,.052 if not finish else .083,.026)*(.45 if not finish else .81)
        if finish:
            # Rising resonant shimmer is a succession of higher modes, not a siren.
            steel+=sum(a*sig(t,o,d,.018)*m.sin(TAU*hz*t+0.31*m.sin(49*t)) for hz,a,o,d in
               [(817,.030,.021,.078),(1236,.025,.046,.090),(1653,.024,.083,.108),
                (1663,.011,.079,.095),(2472,.013,.125,.080)])
        v=m.tanh(1.46*(bass*body+edge+steel+brush))
        v=highpass(v,33,15500)
        buf.append(v*ramp((dur-t)/.025))
    # Early reflections give the short hits body without delaying their start.
    for delay,amp in [(0.019,.104),(.039,.077),(.068,.040)]:
        j=round(delay*SR)
        for n in range(len(buf)-1,j,-1):
            buf[n]+=buf[n-j]*amp*ramp((len(buf)-n)/(SR*.035))
    gain=10**(-3/20)/max(map(abs,buf))
    pcm=[round(32767*gain*x) for x in buf]
    with wave.open(str(ROOT/('impact%d.wav'%number)),'wb') as w:
        w.setparams((1,2,SR,0,'NONE','not compressed'))
        w.writeframes(struct.pack('<%dh'%len(pcm),*pcm))
    db=lambda x:20*m.log10(x/32768)
    onset=next(i for i,x in enumerate(pcm) if abs(x)>32768*.01)
    print('impact%d.wav %3d ms, peak %.2f dBFS, RMS %.2f dBFS, onset (-40 dBFS) %.2f ms, clipped %d'%(number,round(len(pcm)*1000/SR),db(max(map(abs,pcm))),db(m.sqrt(sum(x*x for x in pcm)/len(pcm))),1000*onset/SR,sum(abs(x)>=32767 for x in pcm)))
if __name__=='__main__':
    for i,config in enumerate(params,1):
        make(i,config)

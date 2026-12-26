"""Render a blade pass, shield deflection and four mono PCM16 contacts using Python 3 and the project's hit.wav."""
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
def write(name,buf):
    # Reflections follow the dry transient. Do not prepend a compressor lookahead.
    for delay,amp in [(.014,.12),(.031,.085),(.058,.048)]:
        j=round(delay*SR)
        for n in range(len(buf)-1,j,-1):
            buf[n]+=buf[n-j]*amp*ramp((len(buf)-n)/(SR*.035))
    gain=10**(-3/20)/max(map(abs,buf))
    pcm=[round(32767*gain*x) for x in buf]
    with wave.open(str(ROOT/(name+'.wav')),'wb') as w:
        w.setparams((1,2,SR,0,'NONE','not compressed'))
        w.writeframes(struct.pack('<%dh'%len(pcm),*pcm))
    db=lambda x:20*m.log10(x/32768)
    onset=next(i for i,x in enumerate(pcm) if abs(x)>32768*.01)
    print('%s %3d ms, peak %.2f dBFS, RMS %.2f dBFS, onset %.2f ms, clipped %d'%(name,round(len(pcm)*1000/SR),db(max(map(abs,pcm))),db(m.sqrt(sum(x*x for x in pcm)/len(pcm))),1000*onset/SR,sum(abs(x)>=32767 for x in pcm)))

def air():
    # A rising rush before the blade crosses the body, without an impact.
    rng=random.Random(1811)
    air,tip=Band(),Band()
    buf=[]
    for n in range(round(.171*SR)):
        t=n/SR
        u=ramp(t/.052)*(1-ramp((t-.051)/.093))
        a=air(rng.uniform(-1,1),95+450*u,550+2350*u)
        b=tip(rng.uniform(-1,1),650+1250*u,1800+5200*u)
        buf.append(m.tanh(3.1*(a+.46*b))*sig(t,0,.049,.043)*ramp((.171-t)/.052))
    write("blade_air",buf)

# Length, low end, inharmonic modes, body, edge and scrape direction.
params=[(.202,119,1.00,.030,.88,1.10,-1),(.238,97,.85,.036,1.,.91,1),
        (.156,142,1.24,.023,.72,1.23,0),(.342,77,.72,.058,1.28,1.14,1)]
def make(number,config):
    dur,f,scale,life,body,edge,direction=config
    rng=random.Random(717*number)
    # Different contact materials. No pitched sustain after the hand-off.
    ring=[(hz*scale*rng.uniform(.98,1.02),amp,decay*.001,rng.random()*TAU)
          for hz,amp,decay in [(575,.09,19),(963,.08,35),(1690,.14,52),(1733,.064,39),
                               (2437,.083,46),(3259,.092,28),(4617,.058,18),(5907,.044,12)]]
    knock,cut,click,swish,highpass=[Band() for i in range(5)]
    buf=[]
    for n in range(round(dur*SR)):
        t=n/SR
        white=rng.uniform(-1,1)
        snap=click(white,1800,10600)*(1.85*sig(t,0,.0035,.00018)+1.25*sig(t,.008,.004)+.42*sig(t,.018,.003))
        snap+=cut(rng.uniform(-1,1),630,6300)*(1.11*sig(t,0,.010)+.46*sig(t,.019,.024,.003))
        bass=m.sin(TAU*(f*t+1.16*(1-m.exp(-t/.008))))*.30*sig(t,.001,life,.0012)
        bass+=knock(white,130,1800)*1.08*sig(t,.0004,life*.87)
        bass+=sample(t*rate*scale)*sig(t,0,.032)*.15*ramp((.05-t)/.017)
        weight=1.43 if number==4 else .75 if number==3 else 1.
        steel=(1.2 if number==2 else 1.65)*sum(a*m.sin(TAU*t*hz+phase+.46*m.sin(151*t))*sig(t,.0015,d*weight) for hz,a,d,phase in ring)
        # A narrow, sliding scrape and a second, softer steel contact.
        # Both die before the next rapid hit and use no music samples.
        slip=t-.006
        drift=direction*(1-m.exp(-max(slip,0.)/.028))
        steel+=.12*sig(t,.006,.044*weight,.011)*m.sin(TAU*scale*(1923*slip-16*drift)+.7*m.sin(93*t))
        steel+=sig(t,.016,.029*weight,.0018)*(.14*m.sin(TAU*scale*2527*t)+.094*m.sin(TAU*scale*1105*t))
        # A short moving hiss follows the cut. The jab ends without a brushing tail.
        glide=ramp(t/(.105*weight))
        freq=1.+direction*.88*(glide-.5)
        brush=swish(rng.uniform(-1,1),790*freq,5400*freq)
        brush*=sig(t,.003,.045*weight,.014)*(.63 if number==3 else 1.73)
        v=m.tanh(1.36*(bass*body+snap*edge+steel+brush))
        buf.append(highpass(v,42,17300)*ramp((dur-t)/.036))
    write("impact%d"%number,buf)

def deflect():
    # Brittle rim strike without the low body of a damaging hit.
    rng=random.Random(9451)
    click=Band()
    out=[]
    modes=[(791,.16,.042),(1334,.15,.051),(2026,.23,.037),(2737,.21,.027),(4225,.17,.039)]
    for i in range(round(.168*SR)):
        t=i/SR
        v=1.35*click(rng.uniform(-1,1),1800,11400)*sig(t,0,.005,.00025)
        v+=sum(a*m.sin(TAU*f*t)*sig(t,.001,decay) for f,a,decay in modes)
        out.append(v*ramp((.168-t)/.04))
    write("deflect",out)

if __name__=='__main__':
    deflect()
    air()
    for i,config in enumerate(params,1):
        make(i,config)

"""Generate four single-shot stereo PCM cues. No recorded samples.
Requires NumPy (the Python bundled with Blender is sufficient).
Example for macOS, from this file's folder:
    /Applications/Blender.app/Contents/Resources/*/python/bin/python3.13 make_strikes.py
"""
from pathlib import Path
import wave
import numpy as np

OUT = Path(__file__).resolve().parents[2] / "assets" / "audio"
SR = 48000
TAU = 2*np.pi
rand = np.random.default_rng(270759)
rnd = rand.uniform
def db(x): return 20*np.log10(max(x,1e-11))
def rms(x): return np.sqrt(np.mean(x*x))
def unit(x): return x / max(rms(x),1e-8)
def phase(hz): return np.cumsum(hz) * TAU / SR
def pos(u): return np.maximum(u,0)
def decay(t, sec, attack=.0008):
    u = pos(t)
    return (1-np.exp(-u/attack))*np.exp(-u/sec)
def gust(t, rise, fall):
    return np.exp(np.minimum(t/rise, -t/fall))
def noise(n, lo, hi, tilt=.4, order=3):
    f = np.fft.rfftfreq(n,1/SR)
    k = np.maximum(f, 1.)
    gain = (1+(lo/k)**(2*order))**-.5 * (1+(k/hi)**(2*order))**-.5 * k**-tilt
    gain[0]=0.
    return unit(np.fft.irfft(np.fft.rfft(rand.standard_normal(n))*gain,n))
def filtered(x, lo,hi):
    f=np.fft.rfftfreq(len(x),1/SR)
    k=np.maximum(1.,f)
    g=(1+(lo/k)**6)**-.5 * (1+(k/hi)**6)**-.5
    g[0]=0.
    return np.fft.irfft(np.fft.rfft(x)*g,len(x))
def stereo(x,p):
    return np.array([x*np.sqrt(1.-p), x*np.sqrt(1.+p)])
class Cue:
    def __init__(self,name,duration):
        self.name=name
        self.n=round(duration*SR)
        self.t=np.arange(self.n)/SR
        self.mix=np.zeros((2,self.n))
    def add(self,x,gain=1.,pan=0):
        self.mix+=stereo(x*gain,pan)
    def air(self,env,lo,hi,tilt=.4,width=.22,pan=0):
        # Side signal decorrelated but always cancels in mono.
        self.add(noise(self.n,lo,hi,tilt)*env,1,pan)
        side=noise(self.n,lo,hi,tilt)*env*width
        self.mix+=np.array([side,-side])
    def clink(self,start,f0,amp,release,pan=0,metal=1,reverse=False):
        # Free decays on several detuned flexural modes.
        lo=max(0,int(SR*(start-(release*6 if reverse else 0))))
        hi=min(self.n,int(SR*(start+(0 if reverse else release*6))))
        if hi<=lo:return
        t=(self.t[lo:hi]-start)*(-1 if reverse else 1)
        for ratio,weight in ((1,1), (1.008,.36), (1.49+.24*metal,.48),(2.51+.38*metal,.28),(4.15,.18),(5.09,.1)):
            pitch=f0*ratio
            if pitch>15500:continue
            wave=np.sin(t*pitch*TAU+rnd(0,TAU)+rnd(.2,.9)*np.sin(t*rnd(22,52)))
            wave*=decay(t,release*rnd(.72,1.06)/(ratio**.46),min(.0009,release*.08))
            self.mix[:,lo:hi]+=stereo(wave*weight*amp,np.clip(pan+rnd(-.19,.19),-.93,.93))
    def glitter(self,at,dec,count,gain,reverse=False):
        for i in range(count):
            time=rnd(.01,1.)**1.8
            self.clink(at+time*dec*(-1 if reverse else 1),rnd(1130,4650),gain*rnd(.13,1.)*(1-.74*time),rnd(.012,.065),rnd(-.77,.77),rnd(.3,1.),reverse)
    def grit(self,at,span,count,gain):
        # Scattered grit. Couple each bright attack to a pitched body.
        for i in range(count):
            tau=rnd(0,1.)**1.44
            start=at+span*tau
            lo=round(start*SR)
            hi=min(self.n,lo+round(SR*rnd(.022,.084)))
            if hi-lo<20:continue
            t=self.t[lo:hi]-start
            pan=rnd(-.9,.9)
            f=np.exp(rnd(np.log(285),np.log(3150)))
            body=noise(len(t),f*.66,f*2.4,.15)
            click=noise(len(t),2400,12200,.25)
            sample=(body*decay(t,rnd(.003,.011),.00039)+.52*click*decay(t,.0024,.00013))
            self.mix[:,lo:hi]+=stereo(sample*gain*(1.-.76*tau)*rnd(.24,1.),pan)
    def whoosh(self,at,rise,dec,center,amp,pan):
        # Fast band of air crossing the listener with a Doppler shift.
        t=self.t-at
        k=np.tanh(t/.039)
        body=phase(center*(1.03-.52*k+.02*noise(self.n,4,28)))
        x=unit(noise(self.n,15,center*.34)*np.sin(body)+noise(self.n,10,center*.41)*np.cos(body))
        self.add(x*gust(t,rise,dec),amp,pan*k)
    def finish(self,ceiling,drive,wet):
        # Short reflections followed by a diffuse dark outdoor tail.
        n=self.n
        dry=self.mix.copy()
        for ch in range(2):
            for onset,pan in [(.014,.097),(.024,.065),(.043,.044),(.069,.025)]:
                shift=round((onset+rnd(-.004,.005))*SR)
                self.mix[ch,shift:]+=dry[1-ch,:-shift]*pan
            ir=noise(n,310,4850,.15)*decay(self.t-.027,.088,.006)
            ir/=np.linalg.norm(ir)
            room=np.fft.irfft(np.fft.rfft(dry[ch],n*2)*np.fft.rfft(ir,n*2))[:n]
            self.mix[ch]+=room * wet * rms(dry[ch])/rms(room)
        mix=np.array([filtered(x,34,16200) for x in self.mix])
        mix=np.tanh(drive*mix/rms(mix))
        mix*=ceiling/np.max(np.abs(mix))
        mix*=np.sin((np.pi/2)*np.clip(np.minimum(self.t/.0006,(self.t[-1]-self.t)/.028),0,1))**2
        data=np.round(mix.T*32767).astype("<i2")
        with wave.open(str(OUT/(self.name+".wav")),"wb") as f:
            f.setparams((2,2,SR,n,"NONE","not compressed"))
            f.writeframes(data.tobytes())
        win=round(.01*SR)
        energy=(mix[:,:n//win*win]**2).reshape(2,-1,win).mean(axis=(0,2))
        print(f"{self.name:7s} {n/SR:.2f}s peak {db(np.max(np.abs(mix))):.1f}dB rms {db(rms(mix)):.1f}dB strongest {np.argmax(energy)*.01:.2f}s corr {np.corrcoef(mix)[0,1]:.2f}")
        assert np.max(np.abs(data)) < 32500 and np.corrcoef(mix)[0,1]>.3

def forge():
    c=Cue("forge",1.2)
    t=c.t
    u=(np.minimum(1,t/1.125))**1.44
    env=(1.-np.exp(-t/.061))*(.52+u*.51)*np.exp(-pos(t-1.117)/.048)
    phi=phase(70+74*u+.33*np.sin(23*t))
    c.add(np.sin(phi+.22*np.sin(phi*2.002))*env,.21)
    c.add(np.sin(phi*2+2*np.sin(18*t))*env,.068)
    c.air(env*.117,66,380,width=.13)
    c.air(env**2*.033,410,3800,width=.52)
    # Gathering steps, increasing in mass. Same tonal center as the sword.
    for i,(time,pitch) in enumerate(((.095,587.33),(.533,880.),(.998,1174.66))):
        s=t-time
        strength=.72+.16*i
        c.whoosh(time-.018,.066+.016*i,.054,386+i*64,strength*.206,.22)
        c.air(.082*gust(s,.047,.027),720,6200,.44,.37)
        c.add(np.sin(TAU*(84*s-.91*np.exp(-pos(s)/.011)))*decay(s,.061,.002),strength*.35)
        c.clink(time,pitch,.116*strength,.123,-.12+i*.105,.31)
        c.clink(time+.004,pitch*1.995,.056*strength,.081,.20-.1*i,.9)
        c.glitter(time+.008,.19,17,.036,reverse=True)
        c.glitter(time,.18,11,.021)
    c.clink(1.09,1760,.052,.078,-.18)
    c.clink(1.103,2352,.026,.057,.27)
    c.finish(.465,.171,.122)
def cleave():
    c=Cue("cleave",.41)
    t=c.t-.144
    c.whoosh(.104,.057,.045,730,.14,-.4)
    c.whoosh(.139,.043,.046,235,.25,.34)
    c.whoosh(.159,.051,.052,116,.33,.23)
    c.air(gust(t,.057,.029)*.13,235,1750,.7,.42)
    c.air(gust(t+.018,.024,.024)*.057,1670,9570,.67,.59)
    c.add(np.sin(phase(192-126*np.tanh(t/.043)))*gust(t,.041,.053),.167)
    c.clink(.121,1020,.044,.051,-.09)
    c.glitter(.169,.125,21,.028)
    c.finish(.38,.205,.119)
def quake():
    c=Cue("quake",1.1)
    t=c.t
    for i,(start,a,f) in enumerate(((0,1.,55),(.13,.56,67),(.21,.46,78))):
        s=t-start
        c.add(np.sin(TAU*(s*f-.86*np.exp(-pos(s)/.007)-2.24*np.exp(-pos(s)/.067)))*decay(s,.141/(1+i*.51),.0008),a*.75)
        c.add(np.sin(TAU*(s*2.22*f-.9*np.exp(-pos(s)/.009)))*decay(s,.081,.0012),a*.37)
        c.air(a*.58*decay(s,.073),54,328,.48,.15)
        c.air(a*.46*decay(s,.033),285,2480,.39,.23)
        c.air(a*.23*decay(s,.014,.00032),2600,11100,.26,.36)
        c.grit(start+.004,.32,36,a*.15)
    c.air(.235*decay(t-.042,.205,.017),48,162,.6,.17)
    c.air(.097*decay(t-.073,.189,.023),248,820,.5,.42)
    c.air(.056*decay(t-.022,.162,.015),1680,6800,.45,.53)
    c.clink(.003,572,.145,.163,-.06)
    c.clink(.009,1590,.077,.14,.17)
    c.glitter(.021,.34,49,.071)
    c.grit(.16,.69,75,.083)
    c.finish(.708,.152,.154)
def pierce():
    c=Cue("pierce",.65)
    t=c.t
    s=t-.177
    c.whoosh(.041,.027,.037,482,.095,-.22)
    c.air(.058*gust(t-.051,.014,.021),1600,9350,.6,.37)
    c.clink(.025,1270,.062,.067,-.22)
    c.clink(.027,1014,.041,.047,.21)
    c.glitter(.157,.136,16,.033,True)
    c.whoosh(.149,.036,.027,1540,.093,.56)
    c.whoosh(.175,.034,.036,334,.27,.29)
    c.air(.13*gust(s+.001,.048,.039),780,5910,.41,.42,.44*np.tanh(s/.042))
    c.air(.18*decay(s,.012,.00045),2900,11900,.4,.28)
    c.air(.21*decay(s,.047),88,720,.42,.22)
    c.add(np.sin(TAU*(89*s-1.63*np.exp(-pos(s)/.012)))*decay(s,.06),.43)
    c.clink(.176,734,.103,.113,.16,.26)
    c.clink(.179,1900,.078,.114,-.15,.73)
    c.clink(.183,2942,.039,.081,.31)
    c.glitter(.182,.32,36,.042)
    c.air(.039*decay(s-.031,.099),1910,7500,.5,.73)
    c.finish(.67,.178,.14)
if __name__=="__main__":
    for cue in (forge,cleave,quake,pierce):cue()

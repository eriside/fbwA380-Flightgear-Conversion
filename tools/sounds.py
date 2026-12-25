"""Synthesised cockpit chimes (the FlyByWire sounds are packed in Wwise banks)  usage: sounds.py"""
import numpy as np,wave
R=44100;P='../A380X/Sounds/'
def tone(f,d,dec=0,h=(1,.35,.12)):
    t=np.arange(int(R*d))/R;s=sum(a*np.sin(2*np.pi*f*(i+1)*t) for i,a in enumerate(h));e=np.minimum(1,np.minimum(t/.004,(d-t)/.012))
    return s*e*(np.exp(-t*dec) if dec else 1)
sil=lambda d:np.zeros(int(R*d))
def save(n,*q):
    s=np.concatenate(q);s=s/np.abs(s).max()*.7;w=wave.open(P+n+'.wav','wb');w.setnchannels(1);w.setsampwidth(2);w.setframerate(R);w.writeframes((s*32767).astype('<i2').tobytes());w.close()
save('crc',*[x for f in(988,784,659) for x in(tone(f,.16,3),sil(.02))],sil(.06))          # continuous repetitive chime
save('sc',tone(784,.55,5));save('click3',*[x for _ in range(3) for x in(tone(2100,.012,200,(1,.6,.5)),sil(.15))])
save('cav',*[x for f,d in((523,.09),(659,.09),(784,.09),(1047,.2),(784,.09),(1047,.3)) for x in(tone(f,d),sil(.015))])
c=[tone(f,1.4) for f in(523,659,784)];save('cchord',sum(c))

"""Reproduce the stereo score and Foley. numpy, scipy and ffmpeg."""
import numpy as np, subprocess
from scipy.signal import butter,sosfilt
from pathlib import Path
out=Path(__file__).resolve().parents[1]/'desktop/assets/audio'
rng=np.random.default_rng(4307)
sr=32000
pi=np.pi
def noise(n,f,h):
 return sosfilt(butter(2,[f,h],fs=sr,btype='band',output='sos'),rng.normal(size=n))
def save(name,a):
 subprocess.run(['ffmpeg','-loglevel','error','-y','-f','f32le','-ar',str(sr),'-ac','2','-i','-','-c:a','libvorbis','-q:a','3',str(out/(name+'.ogg'))],input=(a*.74/np.max(abs(a))).astype('<f').tobytes(),check=True)
def add(a,start,x,pan):
 i=int(sr*start); x=x[:len(a)-i]
 a[i:i+len(x)]+=x[:,None]*np.sqrt([1-pan,pan])
def tone(f,d,b=0):
 t=np.arange(int(d*sr))/sr
 return np.sin(2*pi*f*t+b*np.sin(t*1.7))*np.sin(pi*t/d)**2
for i,(name,root,ratios,density) in enumerate([
 ('city',52,[1,3.01,6,9.03],8),('room',61,[2,2.012,7.02],4),('call',83,[1,4,8.06],7),
 ('bridge',46,[1,2.02,5.08,11.1],17),('meeting',69,[1,3,3.016],6),('corridor',38,[1.5,4,9.1],13),
 ('archive',56,[1,2,6.03,13],10),('echo',92,[2,3.001,5,10.05],4),('glass',74,[1,3.01,7,9],12),
 ('dawn',92,[1,2.002,3,6.001],3),('rain',0,[],26)]):
 d=79+i*2 if root else 41
 a=np.zeros((sr*d,2)); t=np.arange(len(a))/sr
 for ch in range(2):
  a[:,ch]=noise(len(a),85+i*9,360+i*115)*(.09+.045*np.sin(t*.27+ch))
  if not root:a[:,ch]+=noise(len(a),700,7200)*.09
 for j,r in enumerate(ratios):
  for start in np.arange(j*2,d-7,13+j*2.7):
   add(a,start,tone(root*r,rng.uniform(14,24),.32)*.18/r**.53,rng.uniform(.18,.82))
 for k in range(density*4):
  s=rng.uniform(1,d-1); h=rng.uniform(.03,1.9); pan=rng.random()
  grain=noise(int(sr*h),350,2200+i*240)*np.hanning(int(sr*h))*.09
  add(a,s,grain,pan)
  if root:add(a,s+.09,tone(root*rng.choice([9,13,17,21]),h*.74)*.023,1-pan)
 for s in np.arange(6,d-5,19+i*.4):
  for j,dt in enumerate([0,.23,1.02]):
   add(a,s+dt,tone(368*[1,1.503,2.008][j],.38+j*.25)*(.08 if root else 0),.24+j*.26)
 fade=3 if root else .06
 a*=np.minimum(1,np.minimum(t,d-t)/fade)[:,None]
 save(name,a)
for name,f,d in [('bell',736,3.8),('click',370,.12),('select',820,.055),('steps',76,.34),('print',160,1.6)]:
 a=np.zeros((int(sr*d),2))
 for s in {'bell':[0,.24,1.02],'print':np.arange(0,1.36,.117)}.get(name,[0]):
  h=min(.21,d);x=tone(f,h)*.42+tone(f*2.006,h)*.1
  if name in ['steps','print']:x+=noise(len(x),90,1900)*np.hanning(len(x))
  add(a,s,x,.46)
 save(name,a)

"""Produce short dry mechanical sounds for the local player."""
from pathlib import Path
import numpy as np
from scipy.io.wavfile import write

rate = 22050
out = Path('godot/audio')
for i,name in enumerate(('bell','horn','chain')):
    t = np.arange(int(rate*(1.05,.57,.09)[i]))/rate
    if name=='chain':
        y = np.random.default_rng(60).standard_normal(t.size)*np.exp(-t*155)
    elif name=='horn':
        y = sum(np.tanh(1.85*np.sin(t*2*np.pi*f)) for f in [408,493])
    else:
        y = sum(np.sin(t*2*np.pi*f) for f in [1580,1591,3208])*np.exp(-t*4.3)
    y = y/np.max(np.abs(y))*np.minimum(1.,t*900)*np.minimum(1.,(t[-1]-t)*70)
    write(out/(name+'.wav'),rate,(y*24800).astype('<i2'))

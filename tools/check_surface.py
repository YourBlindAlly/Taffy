"""Offline check of the damped surface bank used in Taffy/Synth.swift: finds the gain that makes each surface's
wet signal as loud as 0.7 of the dry texture, for a cascade-free (steady) rain stick input.
Run with: python -I tools/check_surface.py
"""
import math, random
SR = 44100.0
SURF = {
 'umbrella': [(700,.0025,1),(1500,.0022,1),(2600,.002,.8),(4200,.0015,.5)],
 'thin wood':[(330,.006,1),(760,.0045,.9),(1350,.0035,.6),(2200,.0028,.4)],
 'box':      [(180,.010,1),(360,.008,.9),(640,.0055,.7),(1000,.004,.4)],
 'drum skin':[(110,.016,1),(170,.013,.8),(240,.010,.6),(360,.007,.4)],
 'tin roof': [(900,.0035,1),(1800,.003,1),(3000,.0022,.9),(4800,.0016,.7)],
}
rnd = random.Random(3)
# stand-in dry input: sparse clicks of ringing plinks plus dusty band noise
n = int(SR*6)
x = [0.0]*n
dust = 0.0
h1 = h2 = 0.0
k1 = 1-math.exp(-2*math.pi*3600/SR); k2 = 1-math.exp(-2*math.pi*1400/SR)
for i in range(n):
    if rnd.random() < 4000*2/SR: dust = max(dust, rnd.random()**2)
    dust *= math.exp(-1/(0.0008*SR))
    w = rnd.random()*2-1
    h1 += k1*(w-h1); h2 += k2*(h1-h2)
    x[i] = (h1-h2)*dust*5*0.3
dry_rms = math.sqrt(sum(v*v for v in x)/n)
wide = []
dust = 0.0; rnd = random.Random(3)
for i in range(n):
    if rnd.random() < 4000*2/SR: dust = max(dust, rnd.random()**2)
    dust *= math.exp(-1/(0.0008*SR))
    wide.append((rnd.random()*2-1)*dust*5*0.3*0.5)
for name, modes in SURF.items():
    ms = []
    for f,t,w in modes:
        r = math.exp(-1/(t*SR)); th = 2*math.pi*f/SR
        ms.append([2*r*math.cos(th), r*r, 2*(1-r)*math.sin(th), w, 0.0, 0.0])
    e = 0.0
    for i in range(n):
        xin = x[i]*0.5 + wide[i]
        y = 0.0
        for m in ms:
            v = m[0]*m[4]-m[1]*m[5]+xin*m[2]; m[5]=m[4]; m[4]=v; y += v*m[3]
        e += y*y
    wet = math.sqrt(e/n)
    print('%-10s dry %.4f wet(g=1) %.4f  gain for 0.7x dry: %.2f' % (name, dry_rms, wet, 0.7*dry_rms/wet))

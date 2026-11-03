"""Offline mirror of the texture layer in Taffy/Synth.swift, to check loudness and shape without a device.

Prints RMS and peak (before master/level 3 scaling and after) for steady, cascade and swing at a few densities.
Run with: python -I tools/check_texture.py
"""
import math
import random

SR = 44100.0
PL = 0.6
TUBE_G = 1.2


def run(mode, density, seconds=24.0, vary=0.4, speed=5, hiss=4, body=4, size=5, level=3, seed=1):
    rnd = random.Random(seed)
    r01 = rnd.random
    rate = 0 if density == 0 else 6 * 1.5 ** density
    period = 24 * 0.78 ** (speed - 1)
    szf = 1200 * 5.5 ** ((10 - size) / 10)
    hissA = hiss / 10 * 5
    bodyA = body / 10 * 0.08
    bodyHz, bodyTau = 240.0, 0.07
    bR = math.exp(-1 / (bodyTau * SR))
    bTh = 2 * math.pi * bodyHz / SR
    bC1, bC2, bIn = 2 * bR * math.cos(bTh), bR * bR, math.sin(bTh)
    k1 = 1 - math.exp(-2 * math.pi * 3600 / SR)
    k2 = 1 - math.exp(-2 * math.pi * 1400 / SR)
    dustDecay = math.exp(-1 / (0.0008 * SR))
    dL = 0.0
    comp = [0.0, 0.0, 0.0]
    excDecay = math.exp(-1 / (0.0007 * SR))
    lumpCoef = 1 - math.exp(-1 / (0.05 * SR))
    dt = 1 / SR
    tcyc, cyc, tau_c, acc, cm = 0.0, 0.0, 1.0, 1.0, 0
    lump, lumpT, lumpCount = 1.0, 1.0, 0.0
    slots = [[0.0] * 8 for _ in range(8)]
    nxt = 0
    by1 = by2 = 0.0
    h = [0.0] * 4
    out = []
    hl_prev = 0.0
    TG = TUBE_G
    tm = []
    for ratio, w in ((1.0,1.0),(2.1,0.6),(3.3,0.4)):
        f = bodyHz*1.6*ratio; rr = math.exp(-1/(0.045*SR)); th = 2*math.pi*f/SR
        tm.append([2*rr*math.cos(th), rr*rr, math.sin(th), w, 0.0, 0.0])
    comp.append(0.0)

    def new_cycle():
        nonlocal cyc, tau_c, acc, cm
        m, scale, v = mode, 1.0, vary
        if mode == 4:
            m = 1 + int(r01() * 2.999)
            scale = 0.6 + 1.2 * r01()
            v = max(v, 0.7)
        ms = 1 if m == 1 else (0.3 if m == 2 else 0.12)
        p = max(0.15, period * ms * scale * (1 + (r01() - 0.5) * v * 1.2))
        cm, tau_c, acc = m, 1.0, 1.0
        if m == 0:
            cyc = 4
        elif m == 1:
            tau_c = p * 0.28
            cyc = p * (1.25 + v * 0.6 * r01())
            acc = 1 - v * 0.4 * r01()
        elif m == 2:
            cyc = p
            acc = 1 - v * 0.6 * r01()
        else:
            tau_c = p * 0.3
            cyc = p * (1 + v * (r01() - 0.5))
            acc = 1 - v * 0.5 * r01()

    for _ in range(int(seconds * SR)):
        tcyc += dt
        if tcyc >= cyc:
            tcyc -= cyc
            new_cycle()
        shape = 1.0
        if cm in (1, 3):
            att = 0.03 if cm == 3 else 0.25
            shape = (1 - math.exp(-tcyc / att)) * math.exp(-tcyc / tau_c) * 1.4 * acc
        elif cm == 2:
            bell = 0.5 - 0.5 * math.cos(2 * math.pi * tcyc / cyc)
            shape = bell ** 1.4 * acc
        lumpCount -= 1
        if lumpCount <= 0:
            lumpCount = SR * (0.03 + 0.08 * r01())
            lumpT = 0.4 + 1.2 * r01()
        lump = lump + (lumpT - lump) * lumpCoef
        lp = 1 + (lump - 1) * (0.3 + 0.7 * vary)
        flow = shape * lp
        kick = 0.0
        if r01() < rate * flow * dt:
            r = r01()
            a = (0.15 + 0.85 * r ** 3) * (0.4 + 0.6 * math.sqrt(max(0, shape)))
            f = min(0.45 * SR, szf * 2 ** ((r01() - 0.5) * 1.8))
            th = 2 * math.pi * f / SR
            tau = (0.003 + 0.004 * r01()) * min(2.5, max(0.5, math.sqrt(3000 / f)))
            rr = math.exp(-1 / (tau * SR))
            s = slots[nxt]
            nxt = (nxt + 1) % 8
            s[0], s[1], s[6], s[7] = 2 * rr * math.cos(th), rr * rr, a, math.sin(th)
            kick = a * bodyA
        nz = r01() * 2 - 1
        pl = 0.0
        for s in slots:
            if s[6] > 0.0005 or abs(s[2]) > 0.0003:
                y = s[0] * s[2] - s[1] * s[3] + nz * s[6] * s[7]
                s[3], s[2] = s[2], y
                s[6] *= excDecay
                pl += y * PL
        by = bC1 * by1 - bC2 * by2 + (kick + hl_prev * body / 10 * 0.08 * 0.4) * bIn
        by2, by1 = by1, by
        dp = 4000 * flow * dt
        if r01() < dp:
            q = r01()
            dL = max(dL, q * q)
        dL *= dustDecay
        h[0] += k1 * ((r01() * 2 - 1) - h[0])
        h[1] += k2 * (h[0] - h[1])
        hl = (h[0] - h[1]) * dL * hissA * flow
        by_next = 0
        tin = hl*0.5 + pl*0.15
        tube = 0.0
        for m in tm:
            y = m[0]*m[4] - m[1]*m[5] + tin*m[2]
            m[5] = m[4]; m[4] = y; tube += y*m[3]
        tube *= bodyA*TG
        comp[3] += tube*tube
        out.append(pl + by + hl + tube)
        comp[0] += pl * pl
        comp[1] += by * by
        comp[2] += hl * hl
        hl_prev = hl
    scale = level / 10 * 0.7 * 0.5
    rms = math.sqrt(sum(x * x for x in out) / len(out))
    pk = max(abs(x) for x in out)
    n = len(out)
    print('   parts rms: plinks %.3f  wood %.3f  slide %.3f  tube %.3f' % tuple(math.sqrt(c / n) for c in comp))
    return rms, pk, rms * scale, pk * scale


for mode, name in ((0, "steady"), (1, "cascade")):
    for d in (3, 6, 10):
        rms, pk, srms, spk = run(mode, d, seconds=10)
        print("%-8s density %2d  raw rms %.3f peak %.2f | at level 3: rms %.3f peak %.2f" % (name, d, rms, pk, srms, spk))

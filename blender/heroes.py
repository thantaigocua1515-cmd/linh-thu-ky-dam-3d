"""Hero cultivators (male/female). blender -b -P blender/heroes.py -- <nam|nu|all> <outdir>"""
import sys, os, math, json
sys.path.insert(0, os.path.dirname(__file__))
from mathutils import Vector
from rig import Rig, reset, hexc, mix, X, Y, Z

S, C, TAU = math.sin, math.cos, 2 * math.pi
SKIN = '#f2c9a8'


def human(name, robe, robe2, trim, hair, female=False):
    R = Rig(name)
    R.res = 0.012
    R.seg_k = 0.85
    sk = 0.93 if female else 1.0
    R.node('pelvis', (0, 0, 0.95 * sk), (0.14 * sk, 0.1, 0.1), col=robe)
    R.node('spine', (0, 0, 1.12 * sk), (0.125 * sk if female else 0.135, 0.085, 0.1), 'pelvis', col=robe)
    R.node('chest', (0, 0.005, 1.29 * sk), (0.155 * sk if female else 0.17, 0.095, 0.12), 'spine', col=robe)
    R.node('neck', (0, 0.01, 1.46 * sk), (0.045, 0.045, 0.06), 'chest', col=SKIN)
    R.node('head', (0, 0.02, 1.6 * sk), (0.092, 0.102, 0.112), 'neck', col=SKIN)
    sh = 0.17 if female else 0.19
    R.limb(['clav', 'elbow', 'wristh', 'hand'],
           [(sh * 0.6, 0, 1.4 * sk), (sh, 0, 1.37 * sk), (sh + 0.04, 0.0, 1.11 * sk), (sh + 0.05, 0.02, 0.88 * sk)],
           [(0.05, 0.05, 0.05), (0.05, 0.05, 0.052), (0.055, 0.06, 0.07), (0.035, 0.022, 0.045)], 'chest', col=robe)
    R.limb(['hip', 'knee', 'ankle', 'toe'],
           [(0.085, 0, 0.9 * sk), (0.095, 0.01, 0.5 * sk), (0.095, -0.005, 0.085), (0.095, 0.1, 0.035)],
           [(0.075, 0.075, 0.08), (0.055, 0.055, 0.06), (0.042, 0.045, 0.05), (0.042, 0.07, 0.035)], 'pelvis', col=robe2)
    # robe skirt panels follow thighs (weighted by nearest segment)
    R.node('skirt_L', (0.09, 0.0, 0.62 * sk), (0.1, 0.1, 0.16), 'hip_L', col=robe)
    R.node('skirt_R', (-0.09, 0.0, 0.62 * sk), (0.1, 0.1, 0.16), 'hip_R', col=robe)
    hz = 1.6 * sk
    # face
    for sg in (1, -1):
        R.part('sphere', 'head', (0.036 * sg, 0.098, hz - 0.005), (0.017, 0.008, 0.02), col='#1a1018', mat=3, seg=10)
        R.part('sphere', 'head', (0.033 * sg, 0.104, hz - 0.002), (0.006, 0.003, 0.007), col='#ffffff', mat=3, emit=0.3, seg=6)
        R.part('cube', 'head', (0.037 * sg, 0.1, hz + 0.03), (0.022, 0.004, 0.004), rot=(0, 0.15 * sg, 0.12 * sg), col=hair, mat=0)
        R.part('sphere', 'head', (0.05 * sg, 0.088, hz - 0.035), (0.016, 0.006, 0.01), col='#f0a0a0', mat=5, seg=6)
    R.part('sphere', 'head', (0, 0.106, hz - 0.03), (0.01, 0.012, 0.012), col='#e8b090', mat=5, seg=6)
    R.part('cube', 'head', (0, 0.096, hz - 0.06), (0.015, 0.003, 0.003), col='#a04848', mat=5)
    # hair cap + bangs
    R.part('sphere', 'head', (0, -0.03, hz + 0.03), (0.1, 0.1, 0.104), col=hair, mat=0, seg=16)
    for i in range(7):
        a = (i - 3) * 0.32
        R.part('leaf', 'head', (S(a) * 0.07, 0.06 + C(a) * 0.02, hz + 0.1), (0.04, 0.06, 1), rot=(-1.25, 0, a * 0.6), col=hair, mat=0, seg=6)
    for sg in (1, -1):  # side locks
        R.part('leaf', 'head', (0.085 * sg, 0.03, hz + 0.02), (0.04, 0.13, 1), rot=(-1.62, 0.12 * sg, 0), col=hair, mat=0, seg=6)
    # belt + collar trims
    R.part('torus', 'spine', (0, 0, 1.03 * sk), (0.145, 0.105, 0.2), col=trim, mat=6, minor=0.18, seg=16)
    R.part('cube', 'spine', (0, 0.1, 1.03 * sk), (0.03, 0.01, 0.03), col='#3fd0a0', mat=2, emit=0.5)
    R.part('leaf', 'chest', (0.02, 0.09, 1.44 * sk), (0.06, 0.24, 1), rot=(-1.45, 0, -0.45), col=trim, mat=4, seg=6)
    R.part('leaf', 'chest', (-0.02, 0.09, 1.44 * sk), (0.06, 0.24, 1), rot=(-1.45, 0, 0.45), col=trim, mat=4, seg=6)
    # long hanfu sleeves (cloth panels hanging from forearm)
    for sg, suf in ((1, '_L'), (-1, '_R')):
        R.part('leaf', 'wristh' + suf, ((sh + 0.05) * sg, -0.02, 1.13 * sk), (0.09, 0.3, 1), rot=(-1.62, 0, 0), col=robe, mat=4, seg=8, grad=trim)
        # boots
        R.part('sphere', 'toe' + suf, (0.095 * sg, 0.05, 0.05), (0.05, 0.11, 0.05), col='#3a2a22', mat=5, seg=10)
        R.part('cyl', 'ankle' + suf, (0.095 * sg, -0.005, 0.03), (0.05, 0.05, 0.22), col='#3a2a22', mat=5, seg=12)
    # front + back robe panels (between legs)
    R.part('leaf', 'pelvis', (0, 0.1, 0.92 * sk), (0.16, 0.62 * sk, 1), rot=(-1.47, 0, 0), col=robe2, mat=4, seg=10, grad=trim)
    R.part('leaf', 'pelvis', (0, -0.1, 0.92 * sk), (0.17, 0.66 * sk, 1), rot=(-1.68, 0, 0), col=robe, mat=4, seg=10, grad=trim)
    if female:
        R.node('hairb1', (0, -0.09, 1.52 * sk), (0.085, 0.05, 0.1), 'head', col=hair)
        R.node('hairb2', (0, -0.11, 1.3 * sk), (0.075, 0.04, 0.12), 'hairb1', col=hair)
        R.node('hairb3', (0, -0.12, 1.08 * sk), (0.05, 0.03, 0.1), 'hairb2', col=hair)
        for sg in (1, -1):  # twin buns + flowers
            R.part('sphere', 'head', (0.07 * sg, -0.03, hz + 0.1), (0.045, 0.045, 0.045), col=hair, mat=0, seg=12)
            R.part('sphere', 'head', (0.09 * sg, 0.0, hz + 0.12), (0.022, 0.02, 0.022), col='#ffb0d0', mat=7, emit=0.4, seg=8)
        R.part('torus', 'neck', (0, 0.02, 1.43 * sk), (0.07, 0.065, 0.2), rot=(0.25, 0, 0), col='#f4f0ff', mat=2, minor=0.12)
        for sg in (1, -1):  # ribbon
            R.part('leaf', 'spine', (0.13 * sg, -0.06, 1.03 * sk), (0.04, 0.55, 1), rot=(-1.8, 0.2 * sg, 0), col='#ffd0e8', mat=4, emit=0.15, seg=8)
    else:
        R.part('sphere', 'head', (0, -0.04, hz + 0.115), (0.05, 0.05, 0.05), col=hair, mat=0, seg=12)
        R.part('cyl', 'head', (0, -0.04, hz + 0.13), (0.06, 0.035, 0.012), col='#e0b840', mat=6, seg=16)
        R.part('cyl', 'head', (-0.1, -0.04, hz + 0.13), (0.006, 0.006, 0.2), rot=(0, math.pi / 2, 0), col='#9ff0c8', mat=2, emit=0.4, seg=6)
        R.part('torus', 'neck', (0, 0.0, 1.43 * sk), (0.08, 0.075, 0.3), rot=(0.25, 0, 0), col='#c8302a', mat=4, minor=0.3)
        R.part('leaf', 'chest', (0.05, -0.1, 1.42 * sk), (0.06, 0.45, 1), rot=(-1.9, 0.2, 0), col='#c8302a', mat=4, seg=8, grad='#8a1a1a')
        R.part('cube', 'spine', (0.13, -0.05, 1.0 * sk), (0.04, 0.03, 0.05), col='#8a5a30', mat=5)
    R.part('cube', 'hand_R', (-(sh + 0.05), 0.06, 0.86 * sk), (0.028, 0.004, 0.05), col='#ffe890', mat=4, emit=1.2)  # talisman

    def fn(co, nrm, n, p, t, col):
        if n.name.startswith('hand'):
            return hexc(SKIN), 5, 0
        if n.name.startswith('wristh') and t > 0.85:
            return hexc(trim), 4, 0
        if n.name in ('neck', 'head'):
            return col, 5, 0
        return col, 4, 0
    R.colfn = fn
    R.build()
    hero_set(R, sk)
    return R


def hero_set(R, sk):
    def arms_rest(k=1.0):
        R.rot('elbow_L', Y, -8 * k); R.rot('elbow_R', Y, 8 * k)
        R.rot('wristh_L', X, 12 * k); R.rot('wristh_R', X, 12 * k)

    def legs_walk(t, amp, flex, sp=1):
        for suf, ph in (('_L', 0.0), ('_R', 0.5)):
            a = TAU * (t * sp + ph)
            R.rot('knee' + suf, X, amp * S(a))
            R.rot('ankle' + suf, X, -flex * max(0, C(a + 0.6)))
            R.rot('toe' + suf, X, 8 * S(a))

    def arms_swing(t, amp, sp=1):
        for suf, ph in (('_L', 0.5), ('_R', 0.0)):
            R.rot('elbow' + suf, X, amp * S(TAU * (t * sp + ph)))
            R.rot('wristh' + suf, X, 15 + amp * 0.4 * S(TAU * (t * sp + ph)))

    def idle(t, f):
        b = S(TAU * t)
        R.move('pelvis', (0, 0, -0.004 + 0.004 * b))
        R.rot('chest', X, 1.5 * b)
        R.rot('head', Z, 6 * S(TAU * t) * S(TAU * t * 0.5))
        arms_rest()
        R.rot('elbow_L', X, 3 * b); R.rot('elbow_R', X, -3 * b)
        R.rot('hairb1', X, -2 * b); R.rot('hairb2', X, 3 * b)

    def walk(t, f):
        legs_walk(t, 19, 38)
        arms_rest(0.6)
        arms_swing(t, 20)
        R.move('pelvis', (0, 0, -0.025 * abs(C(TAU * t))))
        R.rot('pelvis', Z, 5 * S(TAU * t))
        R.rot('chest', Z, -7 * S(TAU * t))
        R.rot('hairb2', X, 6 * S(TAU * 2 * t))

    def run(t, f):
        legs_walk(t, 26, 75)
        R.rot('chest', X, 10)
        R.rot('elbow_L', Y, -12); R.rot('elbow_R', Y, 12)
        arms_swing(t, 40)
        for suf in ('_L', '_R'):
            R.rot('wristh' + suf, X, 55)
        R.move('pelvis', (0, 0, 0.04 * S(TAU * 2 * t) - 0.04))
        R.rot('pelvis', X, 6)
        R.rot('chest', Z, -10 * S(TAU * t))
        R.rot('hairb1', X, -15); R.rot('hairb2', X, -20 + 8 * S(TAU * 2 * t))

    def attack(t, f):  # throw talisman with right hand
        arms_rest()
        if t < 0.4:
            k = S(t / 0.4 * math.pi / 2)
            R.rot('chest', Z, 25 * k)
            R.rot('elbow_R', X, -50 * k); R.rot('elbow_R', Y, 50 * k)
            R.rot('wristh_R', X, 60 * k)
            R.rot('knee_L', X, 15 * k); R.rot('knee_R', X, -10 * k)
        elif t < 0.6:
            k = (t - 0.4) / 0.2
            R.rot('chest', Z, 25 - 55 * k)
            R.rot('elbow_R', X, -50 + 145 * k); R.rot('elbow_R', Y, 50 - 40 * k)
            R.rot('wristh_R', X, 60 - 50 * k)
            R.rot('knee_L', X, 15 + 15 * k); R.rot('knee_R', X, -10 - 10 * k)
        else:
            k = 1 - (t - 0.6) / 0.4
            k = k * k * (3 - 2 * k)
            R.rot('chest', Z, -30 * k)
            R.rot('elbow_R', X, 95 * k); R.rot('elbow_R', Y, 10 * k)
            R.rot('wristh_R', X, 10 * k)
            R.rot('knee_L', X, 30 * k); R.rot('knee_R', X, -20 * k)
        R.rot('elbow_L', X, -25 * S(t * math.pi))

    def cast(t, f):  # both hands seal + push
        k = S(min(1, t / 0.35) * math.pi / 2) if t < 0.75 else 1 - (t - 0.75) / 0.25
        p = max(0, min(1, (t - 0.45) / 0.15))
        for suf, sg in (('_L', 1), ('_R', -1)):
            R.rot('elbow' + suf, X, (60 + 25 * p) * k)
            R.rot('elbow' + suf, Y, sg * 25 * k * (1 - p))
            R.rot('wristh' + suf, X, (55 - 40 * p) * k)
        R.rot('chest', X, -6 * k + 8 * p * k)
        R.move('pelvis', (0, 0, 0.03 * k * S(TAU * t * 2)))
        R.rot('knee_L', X, 12 * k); R.rot('knee_R', X, -8 * k)
        R.rot('hairb2', X, -12 * k)

    def hurt(t, f):
        k = S(t * math.pi) * (1 - t)
        arms_rest()
        R.rot('chest', X, -18 * k)
        R.rot('head', X, -15 * k)
        R.move('pelvis', (0, -0.08 * k, 0))
        R.rot('elbow_L', X, 30 * k); R.rot('elbow_R', X, 30 * k)

    def die(t, f):
        k = min(1, t / 0.6)
        k = k * k * (3 - 2 * k)
        R.move('pelvis', (0, -0.2 * k, -0.62 * sk * k))
        R.rot('pelvis', X, -75 * k)
        R.rot('knee_L', X, 70 * k); R.rot('knee_R', X, 50 * k)
        R.rot('ankle_L', X, -60 * k); R.rot('ankle_R', X, -40 * k)
        R.rot('elbow_L', Y, -50 * k); R.rot('elbow_R', Y, 50 * k)

    def ride_pose(b):
        R.move('pelvis', (0, 0, b))
        for suf, sg in (('_L', 1), ('_R', -1)):
            R.rot('knee' + suf, X, 70)
            R.rot('knee' + suf, Y, -sg * 32)
            R.rot('ankle' + suf, X, -85)
            R.rot('toe' + suf, X, 15)
            R.rot('elbow' + suf, X, 38)
            R.rot('elbow' + suf, Y, -sg * 6)
            R.rot('wristh' + suf, X, 48)
        R.rot('chest', X, 6)

    def ride(t, f):
        ride_pose(0.006 * S(TAU * t))
        R.rot('head', Z, 5 * S(TAU * t))

    def ride_run(t, f):
        ride_pose(0.03 * S(TAU * t * 2))
        R.rot('chest', X, 10 + 4 * S(TAU * t * 2))
        R.rot('hairb2', X, -25 + 6 * S(TAU * 2 * t))

    def capture(t, f):  # wind up talisman overhead and hurl
        arms_rest()
        k = S(min(1, t / 0.5) * math.pi / 2)
        if t < 0.5:
            R.rot('elbow_R', X, 150 * k); R.rot('wristh_R', X, 30 * k)
            R.rot('chest', X, -10 * k)
            R.rot('elbow_L', X, 40 * k)
        else:
            q = (t - 0.5) / 0.5
            q2 = min(1, q * 3)
            R.rot('elbow_R', X, 150 - 60 * q2 - 60 * q); R.rot('wristh_R', X, 30 * (1 - q))
            R.rot('chest', X, -10 + 22 * q2 - 12 * q)
            R.rot('elbow_L', X, 40 * (1 - q))

    R.anim('idle', 60, idle, 2)
    R.anim('walk', 28, walk)
    R.anim('run', 18, run)
    R.anim('attack', 16, attack)
    R.anim('cast', 24, cast)
    R.anim('capture', 22, capture)
    R.anim('hurt', 10, hurt)
    R.anim('die', 28, die)
    R.anim('ride', 48, ride, 2)
    R.anim('ride_run', 16, ride_run)


HEROES = dict(
    nam=lambda: human('nam', robe='#1f8a8a', robe2='#e8e4d8', trim='#e0b840', hair='#1a1418'),
    nu=lambda: human('nu', robe='#e07aa0', robe2='#f6f0f4', trim='#e8c060', hair='#2a1a3a', female=True),
)

if __name__ == '__main__':
    argv = sys.argv[sys.argv.index('--') + 1:]
    ids = list(HEROES) if argv[0] == 'all' else argv[0].split(',')
    for hid in ids:
        reset()
        R = HEROES[hid]()
        R.export(os.path.join(argv[1], 'hero_' + hid + '.glb'))
        hb = R.arm.data.bones['hip_L'].head_local
        json.dump(dict(hip=[0, (R.nodes['pelvis'].pos.z), 0], height=max(v.co.z for v in R.body.data.vertices)),
                  open(os.path.join(argv[1], 'hero_' + hid + '.json'), 'w'))
        print('EXPORTED hero', hid, len(R.body.data.polygons), 'faces')

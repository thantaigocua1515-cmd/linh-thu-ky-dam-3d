"""Authored animation sets per body plan. t in [0,1] over the clip."""
import math
from rig import X, Y, Z, wave

S = math.sin
C = math.cos
TAU = 2 * math.pi


def has(R, b):
    return b in R.arm.pose.bones


def tails(R):
    out = []
    for b in R.arm.pose.bones:
        if b.name.startswith('tail'):
            d = ''.join(ch for ch in b.name.split('_')[-1] if ch.isdigit())
            grp = b.name.split('_')[0] if '_' in b.name else 'tail'
            out.append((b.name, int(d or 1), hash(grp) % 7 * 0.09))
    return out


def tail_sway(R, t, amp=12, speed=1, ph=0.0, axis=Z):
    for b, i, g in tails(R):
        R.rot(b, axis, amp * S(TAU * (t * speed - i * 0.12 + ph + g)))


def quad_leg(R, side, front, swing, flex):
    if front:
        R.rot('elbow' + side, X, swing)
        R.rot('wrist' + side, X, -flex * 1.1)
        R.rot('ffoot' + side, X, -flex * 0.7)
    else:
        R.rot('knee' + side, X, swing + flex * 0.3)
        R.rot('hock' + side, X, -flex * 1.0)
        R.rot('hfoot' + side, X, flex * 0.9)


def gait(R, t, phases, amp, flexamp, speed=1):
    for (side, front), ph in phases.items():
        a = TAU * (t * speed + ph)
        swing = amp * S(a)
        flex = flexamp * max(0.0, C(a))
        quad_leg(R, side, front, swing, flex)


def quad_set(R, P):
    """P: dict with keys H (shoulder height), ear(bool), stocky."""
    H = P.get('H', 0.8)
    st = P.get('stocky', 1.0)

    def idle(t, f):
        b = S(TAU * t)
        R.move('pelvis', (0, 0, 0.006 * H * b))
        R.scl('chest', (1 + 0.025 * b, 1, 1 + 0.02 * b))
        R.rot('head', Z, 14 * S(TAU * t) * S(TAU * t * 0.5))
        R.rot('head', X, 4 * S(TAU * t * 2 + 0.5))
        R.rot('neck', X, 2 * b)
        tail_sway(R, t, 10, 1)
        if has(R, 'ear_L') and 0.62 < t < 0.7:
            R.rot('ear_L', Y, -18 * S((t - 0.62) / 0.08 * math.pi))

    def walk(t, f):
        gait(R, t, {('_L', True): 0.0, ('_R', False): 0.0, ('_R', True): 0.5, ('_L', False): 0.5}, 22 / st, 38 / st)
        R.move('pelvis', (0, 0, -0.018 * H * C(TAU * 2 * t)))
        R.rot('pelvis', Y, 3 * S(TAU * t))
        R.rot('chest', Y, -3 * S(TAU * t))
        R.rot('neck', X, 3 * C(TAU * 2 * t))
        R.rot('head', X, -3 * C(TAU * 2 * t))
        tail_sway(R, t, 14, 1)

    def run(t, f):
        ph = {('_L', True): 0.0, ('_R', True): 0.1, ('_L', False): 0.5, ('_R', False): 0.6}
        gait(R, t, ph, 38 / st, 60 / st)
        R.move('pelvis', (0, 0, 0.05 * H * S(TAU * t)))
        R.rot('pelvis', X, 7 * S(TAU * t + 1.2))
        R.rot('chest', X, -6 * S(TAU * t + 1.2))
        R.rot('neck', X, -5 * S(TAU * t))
        R.rot('head', X, 5 * S(TAU * t))
        for b, i, g in tails(R):
            R.rot(b, X, 8 * S(TAU * (t - i * 0.1 + g)))

    def attack(t, f):
        # anticipation 0-.35, strike .35-.55, recover
        if t < 0.35:
            k = S(t / 0.35 * math.pi / 2)
            R.move('pelvis', (0, -0.12 * H * k, -0.05 * H * k))
            R.rot('chest', X, -8 * k)
            R.rot('head', X, 10 * k)
            R.rot('elbow_L', X, -10 * k); R.rot('elbow_R', X, -10 * k)
        elif t < 0.55:
            k = (t - 0.35) / 0.2
            R.move('pelvis', (0, (-0.12 + 0.42 * k) * H, (-0.05 + 0.08 * S(k * math.pi)) * H))
            R.rot('chest', X, -8 + 6 * k)
            R.rot('neck', X, -18 * k)
            R.rot('head', X, 10 - 30 * k)
            R.rot('elbow_L', X, -10 + 55 * k); R.rot('elbow_R', X, -10 + 45 * k)
            R.rot('wrist_L', X, 30 * k); R.rot('wrist_R', X, 20 * k)
            if has(R, 'jaw'):
                R.rot('jaw', X, -25 * S(k * math.pi))
        else:
            k = 1 - (t - 0.55) / 0.45
            k = k * k * (3 - 2 * k)
            R.move('pelvis', (0, 0.3 * H * k, 0))
            R.rot('neck', X, -18 * k)
            R.rot('head', X, -20 * k)
            R.rot('elbow_L', X, 45 * k); R.rot('elbow_R', X, 35 * k)
            R.rot('wrist_L', X, 30 * k); R.rot('wrist_R', X, 20 * k)
        tail_sway(R, t, 20, 1)

    def cast(t, f):
        k = S(min(1, t / 0.4) * math.pi / 2) if t < 0.75 else 1 - (t - 0.75) / 0.25
        R.rot('pelvis', X, 18 * k)
        R.move('pelvis', (0, 0, 0.04 * H * k))
        R.rot('knee_L', X, -14 * k); R.rot('knee_R', X, -14 * k)
        R.rot('elbow_L', X, 30 * k + 8 * S(TAU * t * 3) * k); R.rot('elbow_R', X, 24 * k - 8 * S(TAU * t * 3) * k)
        R.rot('wrist_L', X, -40 * k); R.rot('wrist_R', X, -40 * k)
        R.rot('neck', X, 12 * k)
        R.rot('head', X, 14 * k)
        tail_sway(R, t, 25, 2, axis=X)

    def hurt(t, f):
        k = S(t * math.pi) * (1 - t)
        R.move('pelvis', (0, -0.1 * H * k, 0))
        R.rot('pelvis', Y, 6 * k)
        R.rot('neck', X, 20 * k)
        R.rot('head', Z, 15 * k)
        tail_sway(R, t, 25, 2)

    def die(t, f):
        k = min(1, t / 0.6)
        k = k * k * (3 - 2 * k)
        R.rot('pelvis', Y, 82 * k)
        R.move('pelvis', (0, 0, 0.02 * k))
        R.rot('neck', X, -25 * k)
        R.rot('head', X, -10 * k)
        for s_ in ('_L', '_R'):
            R.rot('elbow' + s_, X, 20 * k)
            R.rot('knee' + s_, X, -20 * k)

    def sit(t, f):  # used while being ridden at rest; mount 'ride' pose bob
        b = S(TAU * t)
        R.move('pelvis', (0, 0, 0.004 * b))
        R.scl('chest', (1 + 0.02 * b, 1, 1 + 0.015 * b))
        tail_sway(R, t, 8, 1)

    R.anim('idle', 48, idle, 2)
    R.anim('walk', 24, walk)
    R.anim('run', 16, run)
    R.anim('attack', 18, attack)
    R.anim('cast', 24, cast)
    R.anim('hurt', 10, hurt)
    R.anim('die', 24, die)


def flap(R, amp, speed, t, ph=0.0, base=0.0):
    a = base + amp * S(TAU * (t * speed + ph))
    for nm in ('wing_L', 'wing2_L'):
        R.rot(nm, Y, -a)
    for nm in ('wing_R', 'wing2_R'):
        R.rot(nm, Y, a)
    R.rot('wtip_L', Y, -0.5 * amp * S(TAU * (t * speed + ph - 0.12)))
    R.rot('wtip_R', Y, 0.5 * amp * S(TAU * (t * speed + ph - 0.12)))


def legs_tuck(R, k):
    for s_ in ('_L', '_R'):
        R.rot('thigh' + s_, X, -40 * k)
        R.rot('shin' + s_, X, 70 * k)


def fly_set(R, P):
    """Winged hoverers (birds, moth). Model is authored at hover height; die falls to ground."""
    H = P.get('H', 1.0)
    fs = P.get('flap', 2)

    def idle(t, f):
        R.move('pelvis', (0, 0, 0.04 * H * S(TAU * t * fs - 0.8)))
        flap(R, 34, fs, t)
        R.rot('head', Z, 10 * S(TAU * t))
        R.rot('neck', X, 4 * S(TAU * t * fs))
        legs_tuck(R, 0.3)
        tail_sway(R, t, 6, 1, axis=X)

    def walk(t, f):
        R.rot('pelvis', X, -10)
        R.move('pelvis', (0, 0, 0.05 * H * S(TAU * t * fs * 2 - 0.8)))
        flap(R, 42, fs * 2, t)
        R.rot('neck', X, 8)
        legs_tuck(R, 0.8)
        tail_sway(R, t, 8, 2, axis=X)

    def run(t, f):
        R.rot('pelvis', X, -18)
        R.move('pelvis', (0, 0, 0.06 * H * S(TAU * t * 2 - 0.8)))
        flap(R, 50, 2, t)
        R.rot('neck', X, 14)
        legs_tuck(R, 1)
        tail_sway(R, t, 10, 2, axis=X)

    def attack(t, f):
        if t < 0.4:
            k = S(t / 0.4 * math.pi / 2)
            R.rot('pelvis', X, 22 * k)
            R.move('pelvis', (0, -0.15 * H * k, 0.1 * H * k))
            flap(R, 20, 1, t, base=-40 * k)
            R.rot('neck', X, 20 * k)
        elif t < 0.6:
            k = (t - 0.4) / 0.2
            R.rot('pelvis', X, 22 - 50 * k)
            R.move('pelvis', (0, (-0.15 + 0.6 * k) * H, (0.1 - 0.25 * k) * H))
            flap(R, 10, 1, t, base=-40 + 100 * k)
            R.rot('neck', X, 20 - 45 * k)
            R.rot('head', X, -20 * k)
            if has(R, 'jaw'):
                R.rot('jaw', X, -30 * S(k * math.pi))
        else:
            k = 1 - (t - 0.6) / 0.4
            k = k * k * (3 - 2 * k)
            R.rot('pelvis', X, -28 * k)
            R.move('pelvis', (0, 0.45 * H * k, -0.15 * H * k))
            flap(R, 34, 2, t, base=60 * k)
            R.rot('neck', X, -25 * k)
        legs_tuck(R, 0.2)

    def cast(t, f):
        k = S(min(1, t / 0.4) * math.pi / 2) if t < 0.75 else 1 - (t - 0.75) / 0.25
        R.rot('pelvis', X, 25 * k)
        R.move('pelvis', (0, 0, 0.15 * H * k))
        flap(R, 14 * (1 - k) + 6, 3, t, base=-55 * k)
        R.rot('neck', X, 15 * k)
        R.rot('head', X, 20 * k)
        tail_sway(R, t, 14, 2)

    def hurt(t, f):
        k = S(t * math.pi) * (1 - t)
        R.move('pelvis', (0, -0.15 * H * k, -0.05 * H * k))
        R.rot('pelvis', Y, 14 * k)
        flap(R, 30, 1, t, base=30 * k)
        R.rot('neck', X, 25 * k)

    def die(t, f):
        k = min(1, t / 0.55)
        k = k * k
        R.move('pelvis', (0, 0, -H * 0.82 * k))
        R.rot('pelvis', Y, 70 * k)
        flap(R, 25 * (1 - k), 2, t, base=-50 * k)
        R.rot('neck', X, -30 * k)

    R.anim('idle', 48, idle, 2)
    R.anim('walk', 24, walk)
    R.anim('run', 24, run)
    R.anim('attack', 18, attack)
    R.anim('cast', 24, cast)
    R.anim('hurt', 10, hurt)
    R.anim('die', 24, die)


def serp_names(R, prefix):
    return sorted([b.name for b in R.arm.pose.bones if b.name.startswith(prefix) and b.name[len(prefix):].isdigit()],
                  key=lambda n: int(n[len(prefix):]))


def serpent_set(R, P):
    """Snakes / long dragons. P: necks list of chain prefixes; legs bool; H hover."""
    necks = P.get('necks', ['neck'])
    H = P.get('H', 0.3)
    body = serp_names(R, 'tail')

    def wave(t, amp, speed, ax=Z, lift=0.0):
        for i, b in enumerate(body):
            R.rot(b, ax, amp * S(TAU * (t * speed - i * 0.09)))
            if lift:
                R.rot(b, X, lift * S(TAU * (t * speed - i * 0.09) + 1.3))
        for j, nk in enumerate(necks):
            for i, b in enumerate(serp_names(R, nk)):
                R.rot(b, Z, amp * 0.35 * S(TAU * (t * speed + i * 0.09 + j * 0.33)))

    def legs(t, sp, amp):
        for (side, front), ph in {('_L', True): 0.0, ('_R', False): 0.0, ('_R', True): 0.5, ('_L', False): 0.5}.items():
            a = TAU * (t * sp + ph)
            R.rot(('elbow' if front else 'knee') + side, X, amp * S(a))
            R.rot(('wrist' if front else 'hock') + side, X, -amp * max(0, C(a)))

    def idle(t, f):
        wave(t, 6, 1, lift=P.get('lift', 0) * 0.5)
        R.move('pelvis', (0, 0, 0.01 + H * 0.06 * S(TAU * t)))
        for j, nk in enumerate(necks):
            ns = serp_names(R, nk)
            if ns:
                R.rot(ns[0], X, 4 * S(TAU * t + j))
        R.rot('head', X, 5 * S(TAU * t * 2))
        legs(t, 0, 0)

    def walk(t, f):
        wave(t, 16, 1, lift=P.get('lift', 0))
        legs(t, 2, 25)

    def run(t, f):
        wave(t, 22, 2, lift=P.get('lift', 0) * 1.3)
        legs(t, 4, 32)

    def attack(t, f):
        for nk in necks:
            ns = serp_names(R, nk)
            if t < 0.4:
                k = S(t / 0.4 * math.pi / 2)
                for b in ns:
                    R.rot(b, X, 14 * k)
            elif t < 0.6:
                k = (t - 0.4) / 0.2
                for b in ns:
                    R.rot(b, X, 14 - 34 * k)
            else:
                k = 1 - (t - 0.6) / 0.4
                k = k * k * (3 - 2 * k)
                for b in ns:
                    R.rot(b, X, -20 * k)
        for hd in [b.name for b in R.arm.pose.bones if b.name.startswith('jaw')]:
            R.rot(hd, X, -35 * S(min(1, t / 0.6) * math.pi))
        wave(t, 8, 1)

    def cast(t, f):
        k = S(min(1, t / 0.4) * math.pi / 2) if t < 0.75 else 1 - (t - 0.75) / 0.25
        for nk in necks:
            ns = serp_names(R, nk)
            for b in ns:
                R.rot(b, X, 10 * k)
        R.move('pelvis', (0, 0, 0.1 * k))
        wave(t, 12, 3)
        for hd in [b.name for b in R.arm.pose.bones if b.name.startswith('jaw')]:
            R.rot(hd, X, -25 * k)

    def hurt(t, f):
        k = S(t * math.pi) * (1 - t)
        for nk in necks:
            for b in serp_names(R, nk):
                R.rot(b, X, 14 * k)
                R.rot(b, Z, 8 * k)
        R.move('pelvis', (0, -0.1 * k, 0))

    def die(t, f):
        k = min(1, t / 0.6)
        k = k * k * (3 - 2 * k)
        R.move('pelvis', (0, 0, -H * k))
        R.rot('pelvis', Y, 75 * k)
        for nk in necks:
            for b in serp_names(R, nk):
                R.rot(b, X, -12 * k)

    R.anim('idle', 48, idle, 2)
    R.anim('walk', 24, walk)
    R.anim('run', 24, run)
    R.anim('attack', 18, attack)
    R.anim('cast', 24, cast)
    R.anim('hurt', 10, hurt)
    R.anim('die', 24, die)

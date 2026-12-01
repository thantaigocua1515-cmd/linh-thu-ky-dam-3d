"""Species definitions (18) for Linh Thú Kỳ Đàm. Usage:
blender -b -P blender/beasts.py -- <species_id|all> <outdir>"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
import bpy
from mathutils import Vector
from rig import Rig, reset, hexc, mix, X, Y, Z
import anims


def quad(name, L, H, body, neck=0.35, head=0.2, leg=0.07, tail=None, col='#888', belly='#ddd', w=None, snout=0.18,
         headcol=None, legcol=None, ears=None, stocky=1.0, res=0.035):
    """Generic quadruped. L body length, H shoulder height, body=(rx,ry,rz) torso radius."""
    R = Rig(name)
    R.res = res
    bx, by, bz = body
    w = w if w is not None else bx * 0.62
    hc = headcol or col
    lc = legcol or col
    R.node('pelvis', (0, -L / 2, H), (bx * 0.92, by, bz * 0.95), col=col)
    R.node('spine', (0, 0, H * 1.0), (bx * 0.85, by * 0.9, bz * 0.85), 'pelvis', col=col)
    R.node('chest', (0, L / 2, H * 1.04), (bx * 1.02, by, bz * 1.05), 'spine', col=col)
    R.node('neck', (0, L / 2 + neck * 0.45, H + neck * 0.75), (bx * 0.55, by * 0.6, bz * 0.6), 'chest', col=hc)
    R.node('head', (0, L / 2 + neck * 0.7, H + neck * 1.15), (head * 0.82, head, head * 0.85), 'neck', col=hc)
    R.node('snout', (0, L / 2 + neck * 0.7 + head * 0.55 + snout, H + neck * 1.15 - head * 0.3), (head * 0.36, head * 0.42, head * 0.32), 'head', col=hc)
    lr = leg
    R.limb(['hip', 'knee', 'hock', 'hfoot'],
           [(w, -L / 2, H * 0.92), (w * 1.05, -L / 2 + 0.06 * H, H * 0.55), (w, -L / 2 - 0.08 * H, H * 0.22), (w, -L / 2 - 0.04 * H, lr * 0.6)],
           [(lr * 2.0, lr * 2.4, lr * 2.4), (lr * 1.25, lr * 1.4, lr * 1.3), (lr * 0.8, lr * 0.9, lr), (lr * 0.95, lr * 1.3, lr * 0.6)], 'pelvis', col=lc)
    R.limb(['sh', 'elbow', 'wrist', 'ffoot'],
           [(w, L / 2, H * 0.9), (w * 1.03, L / 2 - 0.04 * H, H * 0.52), (w, L / 2 + 0.01 * H, H * 0.2), (w, L / 2 + 0.05 * H, lr * 0.6)],
           [(lr * 1.7, lr * 2.1, lr * 2.2), (lr * 1.15, lr * 1.25, lr * 1.25), (lr * 0.8, lr * 0.85, lr), (lr * 0.95, lr * 1.3, lr * 0.6)], 'chest', col=lc)
    if tail:
        n, tl, tr, up = tail
        pts, rs = [], []
        for i in range(n):
            t = (i + 1) / n
            pts.append((0, -L / 2 - by * 0.6 - tl * t, H + bz * 0.2 + up * math.sin(t * math.pi * 0.8)))
            r = tr * (1 - 0.55 * t) if tr > 0 else 0.03
            rs.append((r, r, r))
        R.chain('tail', pts, rs, 'pelvis', col=col)
    R.belly = hexc(belly)
    R.qparams = dict(H=H, stocky=stocky)
    return R


def belly_fn(R, extra=None):
    bel = R.belly

    def fn(co, nrm, n, p, t, col):
        out = col
        if n.name in ('spine', 'chest', 'pelvis', 'neck') and nrm.z < 0.1:
            k = min(1, (0.1 - nrm.z) * 1.6)
            out = mix(col, bel, k)
        if extra:
            r = extra(co, nrm, n, p, t, out)
            if r:
                return r
        return out, n.mat, n.emit
    return fn


def ears(R, x, y, z, size, rot=(0.25, 0.0, 0.3), col='#555', inner=None, kind='cone'):
    hn = R.nodes['head']
    R.part(kind, 'head', (x, hn.pos.y + y, hn.pos.z + z), size, rot=(rot[0], rot[1], -rot[2]), col=col, mat=0, mirror=True, seg=10, tip=0.02, grad=inner)


def eyes(R, head='head', y=0.0, z=0.0, x=0.06, r=0.03, col='#1a1020', glow=0.0):
    hn = R.nodes[head]
    R.part('sphere', head, (x, hn.pos.y + y, hn.pos.z + z), (r, r * 0.9, r), col=col, mat=3, emit=glow, mirror=True, seg=10)


# ---------------------------------------------------------------- species
def at(R, n, dx=0.0, dy=0.0, dz=0.0):
    p = R.nodes[n].pos
    return (p.x + dx, p.y + dy, p.z + dz)


def fan_tails(R, n, spread, length, base_r, mid_r, col, up=0.35, segs=5, prefix='tail'):
    pel = R.nodes['pelvis']
    for k in range(n):
        ang = (k - (n - 1) / 2) * spread
        pts, rs = [], []
        for i in range(segs):
            t = (i + 1) / segs
            pts.append((math.sin(ang) * length * 0.75 * t, pel.pos.y - pel.r.y * 0.7 - length * t * math.cos(ang * 0.6),
                        pel.pos.z + 0.05 + up * math.sin(t * 2.0)))
            r = base_r + (mid_r - base_r) * math.sin(t * math.pi * 0.85)
            rs.append((r, r, r))
        R.chain(f'{prefix}{k}_' if n > 1 else prefix, pts, rs, 'pelvis', col=col)


def feet_dark(col):
    def f(co, nrm, n, p, t, c):
        if n.name[:5] in ('hfoot', 'ffoot'):
            return hexc(col), 0, 0
    return f


def chain_fns(*fns):
    def f(*a):
        for fn in fns:
            r = fn(*a)
            if r:
                return r
    return f


def finish(R, ext=None, plan='quad'):
    R.colfn = belly_fn(R, ext)
    R.build()
    if plan == 'quad':
        anims.quad_set(R, R.qparams)
    elif plan == 'fly':
        anims.fly_set(R, R.qparams)
    elif plan == 'serpent':
        anims.serpent_set(R, R.qparams)
    return R


# ---------------------------------------------------------------- quadrupeds
def linhho():
    R = quad('linhho', L=0.6, H=0.55, body=(0.13, 0.24, 0.14), neck=0.22, head=0.11, leg=0.035, col='#5fc9f0',
             belly='#eafcff', snout=0.12, legcol='#3a8fc4', res=0.017)
    fan_tails(R, 3, 0.55, 0.6, 0.04, 0.085, '#5fc9f0', up=0.4)
    ears(R, 0.055, -0.01, 0.07, (0.045, 0.025, 0.12), col='#3a8fc4', inner='#bfefff')
    R.node('jaw', at(R, 'snout', 0, -0.02, -0.035), (0.035, 0.05, 0.022), 'head', col='#eafcff')
    R.part('horn', 'head', at(R, 'head', 0, 0.03, 0.08), (0.03, 0.03, 0.16), rot=(-0.35, 0, 0), col='#b8f4ff', mat=2, emit=1.6, seg=6, bend=-0.4)
    eyes(R, y=0.06, z=0.025, x=0.052, r=0.02, col='#0d3a5c', glow=0.5)
    R.part('sphere', 'snout', at(R, 'snout', 0, 0.045, 0.01), (0.017, 0.014, 0.013), col='#1a1a2a', mat=5)

    def ext(co, nrm, n, p, t, col):
        if n.name.startswith('tail') and n.name.endswith('5'):
            return mix(col, hexc('#ffffff'), 0.85), 0, 0.4
        if n.name.startswith('tail') and n.name.endswith('4'):
            return mix(col, hexc('#d8faff'), t * 0.7), 0, 0.12
    return finish(R, chain_fns(ext, feet_dark('#1f4f7a')))


def truchung():
    R = quad('truchung', L=0.75, H=0.72, body=(0.36, 0.44, 0.36), neck=0.18, head=0.22, leg=0.1, col='#f2efe6',
             belly='#e8e4d8', snout=0.08, legcol='#1c1a1e', stocky=1.4, res=0.03)
    R.nodes['chest'].col = hexc('#1c1a1e')
    ears(R, 0.15, -0.03, 0.16, (0.07, 0.04, 0.07), col='#1c1a1e', kind='sphere')
    eyes(R, y=0.16, z=0.03, x=0.085, r=0.028, col='#120c08', glow=0)
    for sg in (1, -1):  # eye patches
        R.part('sphere', 'head', at(R, 'head', 0.085 * sg, 0.15, 0.02), (0.06, 0.035, 0.07), rot=(0, 0.4 * sg, 0), col='#1c1a1e', mat=0)
    R.part('sphere', 'snout', at(R, 'snout', 0, 0.07, 0.02), (0.035, 0.025, 0.025), col='#111', mat=5)
    # jade armor plates on back + bamboo bundle
    for i, y in enumerate((-0.3, -0.05, 0.2)):
        R.part('sphere', 'spine', (0, y, 0.72 + 0.33), (0.3, 0.16, 0.08), rot=(0.1 * (i - 1), 0, 0), col='#3fae6a', mat=2, emit=0.15, seg=14)
    for i in range(5):
        R.part('cyl', 'spine', (-0.16 + i * 0.08, -0.25, 1.13), (0.03, 0.03, 0.9), rot=(1.45, 0, 0.1 * (i - 2)), col='#8fd06a', mat=7, seg=8, grad='#4f9a3a')
    R.part('torus', 'spine', (0, -0.05, 1.12), (0.25, 0.25, 0.25), rot=(1.57, 0, 0), col='#c8a55a', mat=6, minor=0.08)

    def ext(co, nrm, n, p, t, col):
        if n.name in ('chest', 'sh_L', 'sh_R') or (n.name == 'neck' and co.z < 0.85):
            return hexc('#1c1a1e'), 0, 0
    return finish(R, ext)


def thanhloc():
    R = quad('thanhloc', L=0.72, H=0.95, body=(0.15, 0.3, 0.17), neck=0.45, head=0.1, leg=0.032, col='#b88a5c',
             belly='#f3e6d0', snout=0.13, legcol='#8a6644', res=0.018)
    R.node('tail', at(R, 'pelvis', 0, -0.32, 0.06), (0.05, 0.06, 0.04), 'pelvis', col='#f6efe4')
    ears(R, 0.07, -0.02, 0.05, (0.06, 0.02, 0.11), rot=(0.1, 0, 1.1), col='#b88a5c', inner='#f3d0c0')
    eyes(R, y=0.05, z=0.02, x=0.055, r=0.019, col='#140c08', glow=0)
    R.part('sphere', 'snout', at(R, 'snout', 0, 0.05, 0.01), (0.02, 0.016, 0.014), col='#1a1414', mat=5)
    for sg in (1, -1):  # glowing antlers with blossoms
        base = at(R, 'head', 0.04 * sg, 0.0, 0.08)
        R.part('horn', 'head', base, (0.022, 0.022, 0.34), rot=(-0.3, 0.45 * sg, 0), col='#e8d8c0', mat=2, emit=0.3, seg=6, bend=0.9)
        for j, (dz, dy, ry) in enumerate(((0.14, 0.04, 0.9), (0.23, -0.02, 0.2), (0.3, 0.08, 1.2))):
            R.part('horn', 'head', (base[0] + 0.05 * sg * (j + 1), base[1] + dy, base[2] + dz), (0.012, 0.012, 0.12), rot=(-0.6, ry * sg, 0), col='#f0e4d0', mat=2, emit=0.3, seg=5, bend=0.4)
            R.part('sphere', 'head', (base[0] + 0.09 * sg * (j + 1), base[1] + dy + 0.05, base[2] + dz + 0.08), (0.03, 0.03, 0.025), col='#ffb6d9', mat=7, emit=1.4, seg=8)

    def ext(co, nrm, n, p, t, col):  # dappled spots on back
        if n.name in ('spine', 'pelvis', 'chest') and nrm.z > 0.3:
            if (math.sin(co.x * 60) * math.sin(co.y * 55) * math.cos(co.z * 40)) > 0.55:
                return hexc('#f6efe4'), 0, 0.15
    return finish(R, chain_fns(ext, feet_dark('#2a201a')))


def viemlang():
    R = quad('viemlang', L=0.72, H=0.68, body=(0.15, 0.3, 0.17), neck=0.25, head=0.12, leg=0.04, col='#2a2228',
             belly='#4a3a3a', snout=0.15, legcol='#1e181c', res=0.018, tail=(5, 0.6, 0.07, 0.05))
    ears(R, 0.06, -0.02, 0.08, (0.05, 0.03, 0.11), col='#1e181c', inner='#ff7a2a')
    eyes(R, y=0.06, z=0.03, x=0.055, r=0.02, col='#ffb02a', glow=3.0)
    R.part('sphere', 'snout', at(R, 'snout', 0, 0.06, 0.01), (0.018, 0.015, 0.013), col='#0a0808', mat=5)
    R.node('jaw', at(R, 'snout', 0, -0.02, -0.035), (0.035, 0.06, 0.02), 'head', col='#2a2228')
    for i in range(9):  # flame mane
        t = i / 8
        R.part('cone', 'neck' if t < 0.6 else 'chest', (0.0, 0.42 - t * 0.35, 0.95 - t * 0.12), (0.06 - t * 0.02, 0.05, 0.22 - t * 0.08),
               rot=(-0.9 + t * 0.3, 0, (i % 3 - 1) * 0.3), col='#ffcf4a', mat=0, emit=2.4, seg=8, grad='#ff4a10')

    def ext(co, nrm, n, p, t, col):
        if n.name.startswith('tail') and n.name[-1] in '45':
            return mix(hexc('#ff6a1a'), hexc('#ffd04a'), t), 0, 2.0
    return finish(R, chain_fns(ext, feet_dark('#120e10')))


def hoakylan():
    R = quad('hoakylan', L=0.85, H=0.95, body=(0.2, 0.36, 0.22), neck=0.4, head=0.13, leg=0.048, col='#c8321e',
             belly='#f0c070', snout=0.13, legcol='#9a2414', res=0.02, tail=(6, 0.7, 0.07, 0.25))
    ears(R, 0.07, -0.03, 0.06, (0.04, 0.02, 0.09), rot=(0.1, 0, 1.0), col='#9a2414', inner='#f0c070')
    eyes(R, y=0.06, z=0.035, x=0.06, r=0.022, col='#ffe070', glow=2.5)
    R.part('horn', 'head', at(R, 'head', 0, 0.02, 0.1), (0.035, 0.035, 0.25), rot=(-0.5, 0, 0), col='#ffe7a0', mat=2, emit=1.0, seg=8, bend=-0.6, twist=3.0)
    for i in range(12):  # golden flame mane along neck and spine
        t = i / 11
        bone = 'neck' if t < 0.4 else 'chest' if t < 0.7 else 'spine'
        R.part('cone', bone, (0, 0.62 - t * 0.75, 1.42 - t * 0.38), (0.07, 0.05, 0.26 - t * 0.1), rot=(-1.1 + t * 0.4, 0, (i % 2 - 0.5) * 0.4),
               col='#fff0a0', mat=0, emit=2.6, seg=8, grad='#ff7a1a')
    for sg in (1, -1):  # whiskers / beard
        R.part('cone', 'snout', at(R, 'snout', 0.04 * sg, 0.02, -0.02), (0.012, 0.012, 0.16), rot=(1.9, 0, 0.6 * sg), col='#ffd060', mat=0, emit=1.6, seg=5)
    for bn in ('hock_L', 'hock_R', 'wrist_L', 'wrist_R'):  # flame anklets
        R.part('torus', bn, at(R, bn), (0.06, 0.06, 0.06), col='#ffb030', mat=0, emit=2.2, minor=0.3)

    def ext(co, nrm, n, p, t, col):
        if n.name[:5] in ('hfoot', 'ffoot'):
            return hexc('#2a1a14'), 6, 0
        if n.name.startswith('tail') and n.name[-1] in '56':
            return mix(hexc('#ff8a20'), hexc('#fff0a0'), t), 0, 2.2
        return (col, 1, 0) if n.name in ('spine', 'pelvis', 'chest', 'neck') and nrm.z > -0.2 else None
    return finish(R, ext)


def nhamquy():
    R = quad('nhamquy', L=0.7, H=0.45, body=(0.38, 0.45, 0.26), neck=0.3, head=0.12, leg=0.08, col='#6a5a50',
             belly='#d4a070', snout=0.05, legcol='#7a6658', stocky=1.6, res=0.028)
    R.nodes['neck'].r = Vector((0.08, 0.09, 0.08))
    R.nodes['neck'].pos = Vector(at(R, 'neck', 0, 0.06, -0.12))
    R.nodes['head'].pos = Vector(at(R, 'head', 0, 0.06, -0.2))
    R.nodes['snout'].pos = Vector(at(R, 'snout', 0, 0.06, -0.2))
    eyes(R, y=0.05, z=0.03, x=0.07, r=0.018, col='#ff8a20', glow=2.0)
    # domed volcanic shell
    R.part('sphere', 'spine', (0, 0, 0.55), (0.52, 0.62, 0.36), col='#3a3230', mat=1, seg=20, grad='#5a4a44')
    for i in range(10):
        a = i / 10 * math.tau
        R.part('sphere', 'spine', (math.cos(a) * 0.32, math.sin(a) * 0.4, 0.72), (0.15, 0.15, 0.08), rot=(math.cos(a) * 0.5, math.sin(a) * 0.4, 0), col='#4a3e38', mat=1, seg=10)
    R.part('cone', 'spine', (0, -0.05, 0.82), (0.17, 0.17, 0.2), col='#2a2220', mat=1, seg=14, tip=0.55)
    R.part('sphere', 'spine', (0, -0.05, 1.01), (0.1, 0.1, 0.02), col='#ff6a10', mat=2, emit=4.0, seg=10)
    for i in range(6):
        a = i / 6 * math.tau
        R.part('cone', 'spine', (math.cos(a) * 0.45, math.sin(a) * 0.5, 0.42), (0.04, 0.04, 0.1), rot=(math.sin(a) * -1.3, math.cos(a) * 1.3, 0), col='#ff7a2a', mat=2, emit=1.5, seg=5)
    return finish(R, feet_dark('#3a3030'))


def tinhthach():
    R = quad('tinhthach', L=0.75, H=0.42, body=(0.2, 0.36, 0.2), neck=0.18, head=0.1, leg=0.05, col='#6a4a8a',
             belly='#c8b0d8', snout=0.14, legcol='#4a3462', stocky=1.3, res=0.02, tail=(6, 0.75, 0.13, -0.15))
    eyes(R, y=0.04, z=0.02, x=0.05, r=0.016, col='#ff9af0', glow=2.0)
    # crystal scales: rows of shards over back and tail
    rnd = random.Random(7)
    for i in range(34):
        t = i / 33
        y = 0.4 - t * 1.3
        bone = 'chest' if y > 0.2 else 'spine' if y > -0.15 else 'pelvis' if y > -0.45 else 'tail%d' % min(6, 1 + int((-0.45 - y) / 0.13))
        z = 0.62 if y > -0.45 else 0.55 + (y + 0.45) * 0.25
        for sg in (-1, 0, 1):
            R.part('cone', bone, (sg * 0.12 * (1 - t * 0.6), y + rnd.uniform(-0.02, 0.02), z - abs(sg) * 0.06), (0.07 * (1 - t * 0.5), 0.05, 0.1 * (1 - t * 0.4)),
                   rot=(-1.0, sg * 0.5, 0), col=rnd.choice(['#c79bff', '#e0c0ff', '#a070e0']), mat=2, emit=0.5, seg=4)
    return finish(R, feet_dark('#2a1a3a'))


def ngacthu():
    R = quad('ngacthu', L=1.1, H=0.36, body=(0.28, 0.6, 0.18), neck=0.12, head=0.13, leg=0.065, col='#5a7a5a',
             belly='#d8d0a0', snout=0.38, legcol='#4a6a4a', stocky=1.6, res=0.025, tail=(8, 1.3, 0.16, -0.12))
    R.nodes['neck'].pos = Vector(at(R, 'neck', 0, 0.1, -0.12))
    R.nodes['head'].pos = Vector(at(R, 'head', 0, 0.15, -0.18))
    R.nodes['snout'].pos = Vector(at(R, 'snout', 0, 0.15, -0.16))
    R.nodes['snout'].r = Vector((0.08, 0.2, 0.05))
    R.node('jaw', at(R, 'snout', 0, -0.03, -0.06), (0.07, 0.2, 0.03), 'head', col='#c8c090')
    eyes(R, y=-0.02, z=0.09, x=0.07, r=0.025, col='#e0d040', glow=1.0)
    rnd = random.Random(3)
    for i in range(16):  # mossy stone scutes
        y = 0.45 - i * 0.12
        bone = 'chest' if y > 0.25 else 'spine' if y > -0.25 else 'pelvis' if y > -0.55 else 'tail%d' % min(8, 1 + int((-0.55 - y) / 0.16))
        for sg in (-1, 1):
            R.part('cube', bone, (sg * 0.09, y, 0.52 - max(0, -0.55 - y) * 0.15), (0.05, 0.05, 0.035), rot=(0, 0, rnd.uniform(-0.2, 0.2)), col='#7a8a6a', mat=1, seg=4)
    # lotus on back
    for k in range(10):
        a = k / 10 * math.tau
        R.part('leaf', 'spine', (math.cos(a) * 0.06, math.sin(a) * 0.06, 0.58), (0.18, 0.22, 0.2), rot=(0.9, 0, a - math.pi / 2), col='#ffb0d0', mat=7, emit=0.3, seg=6)
    R.part('sphere', 'spine', (0, 0, 0.6), (0.06, 0.06, 0.04), col='#ffe070', mat=7, emit=1.2)
    for k in range(3):
        R.part('cyl', 'spine', (0.2 - k * 0.2, -0.3 + k * 0.25, 0.5), (0.2, 0.2, 0.01), col='#4a9a5a', mat=7, seg=16)
    return finish(R, lambda co, nrm, n, p, t, col: (col, 1, 0))


def phongthu():
    R = quad('phongthu', L=0.26, H=0.2, body=(0.08, 0.12, 0.08), neck=0.06, head=0.075, leg=0.018, col='#9fe8c8',
             belly='#f4fff8', snout=0.05, legcol='#6ac8a0', res=0.01)
    pts, rs = [], []
    for i in range(6):  # huge bushy tail curled up
        t = (i + 1) / 6
        pts.append((0, -0.2 - 0.12 * math.sin(t * 2.6), 0.24 + 0.32 * t))
        r = 0.035 + 0.06 * math.sin(t * math.pi * 0.8)
        rs.append((r, r, r))
    R.chain('tail', pts, rs, 'pelvis', col='#9fe8c8')
    ears(R, 0.035, -0.01, 0.05, (0.025, 0.015, 0.05), col='#6ac8a0', inner='#ffd0e0')
    eyes(R, y=0.045, z=0.015, x=0.035, r=0.017, col='#102018', glow=0.2)
    for sg in (1, -1):  # gliding membrane
        R.part('wing', 'spine', (0.06 * sg, 0.02, 0.2), (0.17, 0.25, 0.2), rot=(0, 0, 0), col='#c8fff0', mat=7, emit=0.4, feathers=0, style='membrane', flipx=sg < 0)
    return finish(R, feet_dark('#3a7a60'))


def docthiem():
    R = quad('docthiem', L=0.35, H=0.42, body=(0.32, 0.34, 0.26), neck=0.06, head=0.24, leg=0.07, col='#7ab83a',
             belly='#f0e8a0', snout=0.02, legcol='#5a9a2a', stocky=1.8, res=0.024)
    R.nodes['head'].r = Vector((0.27, 0.2, 0.17))
    R.nodes['head'].pos = Vector(at(R, 'head', 0, -0.08, -0.12))
    R.nodes['snout'].pos = Vector(at(R, 'head', 0, 0.12, -0.04))
    R.nodes['snout'].r = Vector((0.2, 0.1, 0.09))
    for sg in (1, -1):
        R.part('sphere', 'head', at(R, 'head', 0.15 * sg, 0.06, 0.14), (0.075, 0.075, 0.075), col='#e8c030', mat=3, emit=0.6, seg=12)
        R.part('sphere', 'head', at(R, 'head', 0.16 * sg, 0.12, 0.15), (0.03, 0.02, 0.045), col='#0a0a0a', mat=3)
    R.part('cyl', 'snout', at(R, 'snout', 0, 0.08, -0.02), (0.07, 0.07, 0.015), rot=(1.4, 0, 0), col='#ffd040', mat=6, emit=0.5, seg=16)
    rnd = random.Random(5)
    for i in range(22):  # glowing poison warts
        a, b = rnd.uniform(0, math.tau), rnd.uniform(0.2, 1.2)
        R.part('sphere', 'spine', (math.cos(a) * 0.28 * math.sin(b), -0.05 + math.sin(a) * 0.3 * math.sin(b), 0.42 + 0.24 * math.cos(b)), (0.03, 0.03, 0.025),
               col='#c060ff', mat=5, emit=2.2, seg=6)
    return finish(R, lambda co, nrm, n, p, t, col: (col, 5, 0) if nrm.z > -0.2 else (mix(col, R.belly, 0.8), 5, 0))


# ---------------------------------------------------------------- flyers
def flyer(name, H, body, neck, head, col, belly, leg=0.03, span=1.0, chord=1.0, wcol=None, feathers=8, style='bird',
          headcol=None, res=0.02, beak='#e0b040', beak_len=0.08, flapk=2):
    R = Rig(name)
    R.res = res
    bx, by, bz = body
    hc = headcol or col
    R.node('pelvis', (0, -by * 0.45, H), (bx * 0.85, by * 0.7, bz * 0.85), col=col)
    R.node('chest', (0, by * 0.35, H + bz * 0.25), (bx, by * 0.75, bz), 'pelvis', col=col)
    R.node('neck', (0, by * 0.75, H + bz * 0.25 + neck * 0.8), (bx * 0.55, bx * 0.55, bx * 0.6), 'chest', col=hc)
    R.node('head', (0, by * 0.85 + neck * 0.25, H + bz * 0.35 + neck * 1.25), (head * 0.85, head, head * 0.9), 'neck', col=hc)
    if beak_len:
        R.part('cone', 'head', at(R, 'head', 0, head * 0.75, -head * 0.15), (head * 0.32, head * 0.38, beak_len),
               rot=(-1.75, 0, 0), col=beak, mat=2, seg=10, tip=0.05)
    if leg:
        R.limb(['thigh', 'shin', 'foot'],
               [(bx * 0.45, -by * 0.3, H - bz * 0.55), (bx * 0.45, -by * 0.2, H - bz * 0.55 - leg * 5), (bx * 0.45, -by * 0.05, H - bz * 0.55 - leg * 8)],
               [(leg * 1.8, leg * 1.8, leg * 2), (leg, leg, leg), (leg * 1.3, leg * 2, leg * 0.6)], 'pelvis', col=beak)
    wc = wcol or col
    for sg, suf in ((1, '_L'), (-1, '_R')):
        R.node('wsh' + suf, (bx * 0.7 * sg, by * 0.45, H + bz * 0.55), (0.02, 0.02, 0.02), 'chest', col=wc, blob=False)
        R.node('wing' + suf, (bx * 0.7 * sg + span * 0.5 * sg, by * 0.4, H + bz * 0.6), (0.02, 0.02, 0.02), 'wsh' + suf, col=wc, blob=False)
    R.part('wing', 'wing_L', (bx * 0.6, by * 0.55, H + bz * 0.55), (span, span * chord * 0.55, 1),
           col=wc, mat=8 if style == 'bird' else 7, emit=0.0, mirror=True, feathers=feathers, style=style)
    R.belly = hexc(belly)
    R.qparams = dict(H=H, flap=flapk)
    return R


def tail_feathers(R, n, length, width, col, grad=None, spread=0.22, droop=0.15, emit=0.0, bone='pelvis', mat=8):
    pel = R.nodes['pelvis']
    R.node('tail1', (0, pel.pos.y - pel.r.y * 0.9, pel.pos.z + 0.02), (0.02, 0.02, 0.02), 'pelvis', col=col, blob=False)
    R.node('tail2', (0, pel.pos.y - pel.r.y * 0.9 - length * 0.5, pel.pos.z - droop * 0.5), (0.02, 0.02, 0.02), 'tail1', col=col, blob=False)
    for i in range(n):
        a = (i - (n - 1) / 2) * spread
        R.part('leaf', 'tail1' if abs(i - (n - 1) / 2) < n / 4 else 'tail2', (math.sin(a) * 0.02, pel.pos.y - pel.r.y * 0.8, pel.pos.z + 0.01 * i),
               (width, length * (1 - 0.18 * abs(a)), 1), rot=(-droop - 0.05, 0, math.pi + a), col=col, mat=mat, emit=emit, seg=10, grad=grad)


def loiung():
    R = flyer('loiung', H=1.05, body=(0.16, 0.28, 0.17), neck=0.12, head=0.1, col='#5a3a8a', belly='#d9c8f0',
              span=1.25, chord=1.0, wcol='#4a2f78', feathers=9, headcol='#efe8ff', beak='#f0c040', beak_len=0.11, leg=0.025)
    eyes(R, y=0.04, z=0.03, x=0.06, r=0.018, col='#ffe040', glow=1.6)
    tail_feathers(R, 7, 0.38, 0.12, '#4a2f78', grad='#c8a0ff', emit=0.2)
    for sg in (1, -1):  # lightning crest
        for i in range(3):
            R.part('horn', 'head', at(R, 'head', 0.03 * sg, -0.05 - i * 0.03, 0.06), (0.02, 0.02, 0.12 - i * 0.025), rot=(-1.1 - i * 0.2, 0, 0.3 * sg),
                   col='#c8a0ff', mat=2, emit=2.4, seg=5, bend=-0.6)

    def ext(co, nrm, n, p, t, col):
        if n.name in ('neck', 'head'):
            return mix(hexc('#efe8ff'), col, 0.1), 8, 0
        return col, 8, 0
    return finish(R, ext, plan='fly')


def hoatuoc():
    R = flyer('hoatuoc', H=0.6, body=(0.15, 0.17, 0.15), neck=0.02, head=0.11, col='#ff9a2a', belly='#ffe7a0',
              span=0.42, chord=1.0, wcol='#ff6a1a', feathers=6, beak='#ffd040', beak_len=0.05, leg=0.015, res=0.014, flapk=3)
    eyes(R, y=0.07, z=0.03, x=0.055, r=0.022, col='#1a0a04', glow=0.3)
    tail_feathers(R, 5, 0.32, 0.1, '#ff5a1a', grad='#ffe060', emit=1.6, spread=0.3, droop=0.3)
    for i in range(3):
        R.part('leaf', 'head', at(R, 'head', 0, -0.02 - i * 0.03, 0.09), (0.05, 0.13 - i * 0.02, 1), rot=(1.1 + i * 0.25, 0, 0),
               col='#ff5a1a', mat=8, emit=1.4, seg=8, grad='#ffe060')
    return finish(R, lambda co, nrm, n, p, t, col: (col, 8, 0.25 if nrm.z < -0.4 else 0), plan='fly')


def boss_lua():
    R = flyer('boss_lua', H=2.4, body=(0.42, 0.75, 0.45), neck=0.6, head=0.24, col='#c8301a', belly='#ffd070',
              span=3.2, chord=1.0, wcol='#e04a1a', feathers=11, headcol='#ff7a2a', beak='#ffd060', beak_len=0.26, leg=0.06, res=0.04)
    R.max_tris = 22000
    eyes(R, y=0.1, z=0.07, x=0.14, r=0.04, col='#fff0a0', glow=3.0)
    tail_feathers(R, 9, 2.2, 0.34, '#ff5a1a', grad='#ffe878', emit=1.8, spread=0.16, droop=0.25)
    for i in range(5):
        R.part('leaf', 'head', at(R, 'head', 0, -0.08 - i * 0.07, 0.18), (0.12, 0.6 - i * 0.07, 1), rot=(1.0 + i * 0.2, 0, 0),
               col='#ffb030', mat=8, emit=2.2, seg=10, grad='#fff2a0')
    for sg in (1, -1):
        R.part('torus', 'neck', at(R, 'neck', 0, 0, 0), (0.25, 0.25, 0.25), rot=(1.2, 0, 0), col='#ffd060', mat=6, emit=0.6, minor=0.08)
        break

    def ext(co, nrm, n, p, t, col):
        return col, 8, 0.5 if nrm.z < -0.3 else 0.08
    return finish(R, ext, plan='fly')


def docdiep():
    R = Rig('docdiep')
    R.res = 0.012
    H = 1.0
    R.node('pelvis', (0, -0.02, H), (0.05, 0.06, 0.05), col='#3a1a4a')
    R.node('chest', (0, 0.08, H + 0.02), (0.065, 0.07, 0.065), 'pelvis', col='#5a2a6a')
    R.node('neck', (0, 0.15, H + 0.03), (0.035, 0.03, 0.035), 'chest', col='#5a2a6a')
    R.node('head', (0, 0.2, H + 0.04), (0.055, 0.05, 0.05), 'neck', col='#3a1a4a')
    R.chain('tail', [(0, -0.12, H - 0.02), (0, -0.24, H - 0.05), (0, -0.34, H - 0.09)], [(0.055, 0.07, 0.05), (0.045, 0.06, 0.04), (0.025, 0.04, 0.025)], 'pelvis', col='#4a1f5a')
    eyes(R, y=0.03, z=0.01, x=0.035, r=0.024, col='#ff60e0', glow=2.0)
    for sg in (1, -1):
        R.part('horn', 'head', at(R, 'head', 0.02 * sg, 0.02, 0.03), (0.008, 0.008, 0.26), rot=(-0.6, 0, 0.35 * sg), col='#2a1030', mat=5, seg=5, bend=-1.0)
        R.part('sphere', 'head', at(R, 'head', 0.1 * sg, 0.2, 0.2), (0.02, 0.02, 0.02), col='#ff80f0', mat=2, emit=2.0)
    for sg, suf in ((1, '_L'), (-1, '_R')):
        R.node('wsh' + suf, (0.05 * sg, 0.08, H + 0.04), (0.02,) * 3, 'chest', blob=False)
        R.node('wing' + suf, (0.5 * sg, 0.08, H + 0.04), (0.02,) * 3, 'wsh' + suf, blob=False)
        R.node('wing2' + suf, (0.4 * sg, -0.1, H + 0.02), (0.02,) * 3, 'wsh' + suf, blob=False)
    R.part('wing', 'wing_L', (0.04, 0.1, H + 0.04), (0.75, 0.75, 1), col='#ff5cd6', mat=7, emit=0.5, mirror=True, feathers=1, style='moth', grad='#5a1a8a')
    R.part('wing', 'wing2_L', (0.04, 0.0, H + 0.03), (0.55, 0.5, 1), rot=(0, 0, -0.9), col='#c040ff', mat=7, emit=0.5, mirror=True, feathers=1, style='moth', grad='#2a0a4a')
    rnd = random.Random(3)
    for i in range(10):
        x, y = rnd.uniform(0.2, 0.6), rnd.uniform(-0.25, 0.15)
        R.part('sphere', 'wing_L' if y > -0.05 else 'wing2_L', (x, y, H + 0.065), (0.035, 0.035, 0.008), col='#ffe0ff', mat=2, emit=2.5, mirror=True, seg=6)
    R.belly = hexc('#ff9ae8')
    R.qparams = dict(H=H, flap=3)
    return finish(R, lambda co, nrm, n, p, t, col: (col, 0, 0), plan='fly')


def linhdang():
    R = Rig('linhdang')
    R.res = 0.016
    H = 0.85
    R.node('pelvis', (0, 0, H), (0.2, 0.2, 0.16), col='#f4e2b0')
    R.node('chest', (0, 0, H + 0.14), (0.22, 0.22, 0.14), 'pelvis', col='#f8eac0')
    R.node('neck', (0, 0, H + 0.3), (0.12, 0.12, 0.05), 'chest', col='#c83a2a')
    R.node('head', (0, 0, H + 0.42), (0.11, 0.11, 0.13), 'neck', col='#9fdcff', emit=2.6, mat=2)
    R.chain('tail', [(0, 0, H - 0.2), (0, -0.02, H - 0.32), (0, -0.04, H - 0.44)], [(0.05, 0.05, 0.04), (0.03, 0.03, 0.05), (0.04, 0.04, 0.06)], 'pelvis', col='#c83a2a')
    for z in (H - 0.12, H + 0.29):  # lantern caps + ribs
        R.part('cyl', 'pelvis' if z < H else 'chest', (0, 0, z - 0.03), (0.13, 0.13, 0.06), col='#3a2418', mat=6, seg=16)
    for i in range(8):
        a = i / 8 * math.tau
        R.part('torus', 'pelvis', (0, 0, H + 0.08), (0.215, 0.215, 0.215), rot=(math.pi / 2, 0, a), col='#7a4a2a', mat=6, minor=0.03, seg=12)
    for sg in (1, -1):
        R.part('sphere', 'pelvis', (0.08 * sg, 0.2, H + 0.12), (0.035, 0.012, 0.045), col='#1a2a4a', mat=3, emit=0.0)
        R.part('sphere', 'pelvis', (0.08 * sg, 0.205, H + 0.14), (0.012, 0.006, 0.012), col='#ffffff', mat=3, emit=2.0)
    R.part('torus', 'pelvis', (0, 0.205, H + 0.04), (0.06, 0.03, 0.06), rot=(math.pi / 2, 0, 0), col='#1a2a4a', mat=3, minor=0.18)
    for i in range(5):  # ghost flame tongues
        a = i / 5 * math.tau
        R.part('cone', 'head', (math.cos(a) * 0.05, math.sin(a) * 0.05, H + 0.46), (0.06, 0.06, 0.2), rot=(0.25 * math.sin(a), 0.25 * math.cos(a), 0),
               col='#7fd0ff', mat=2, emit=3.0, seg=8, tip=0.0)
    R.belly = hexc('#ffe8b8')
    R.qparams = dict(H=H, flap=1)

    def ext(co, nrm, n, p, t, col):
        if n.name in ('pelvis', 'chest'):
            return col, 4, 0.45
    return finish(R, ext, plan='fly')


# ---------------------------------------------------------------- serpents
def serpent(name, n, L, r, col, belly, neck_n=5, neck_h=0.6, heads=1, head=0.16, res=0.03, lift=0.0, H=0.0, arch=0.0, taper=0.85):
    R = Rig(name)
    R.res = res
    R.node('pelvis', (0, 0, r + H), (r, r * 1.1, r * 0.9), col=col)
    pts, rs = [], []
    for i in range(n):
        t = (i + 1) / n
        x = 0.35 * L * 0.25 * math.sin(t * math.pi * 1.6)
        pts.append((x, -L * t, r * (1 - taper * t) * 0.9 + H * (1 - t) + arch * math.sin(t * math.pi * 2)))
        rr = r * (1 - taper * t ** 1.3)
        rs.append((rr * 1.02, rr, rr * 0.88))
    R.chain('tail', pts, rs, 'pelvis', col=col)
    names = []
    for h in range(heads):
        ang = (h - (heads - 1) / 2) * (0.9 if heads > 1 else 0)
        pre = 'neck' if heads == 1 else f'neck{"abc"[h]}'
        pp, rr2 = [], []
        for i in range(neck_n):
            t = (i + 1) / neck_n
            pp.append((math.sin(ang) * 0.5 * math.sin(t * math.pi / 2) * neck_h, 0.18 * neck_h * t + math.cos(ang) * 0.1 * t, r + H + neck_h * math.sin(t * math.pi / 2)))
            q = r * ((0.95 - 0.3 * t) if heads == 1 else (0.62 - 0.12 * t))
            rr2.append((q, q, q))
        R.chain(pre, pp, rr2, 'pelvis', col=col)
        hn = 'head' if heads == 1 else f'head{"abc"[h]}'
        last = f'{pre}{neck_n}'
        hp = R.nodes[last].pos
        R.node(hn, (hp.x + math.sin(ang) * head * 0.4, hp.y + head * 0.9, hp.z + head * 0.15), (head * 0.78, head * 1.1, head * 0.62), last, col=col)
        jn = 'jaw' if heads == 1 else f'jaw{"abc"[h]}'
        R.node(jn, (hp.x + math.sin(ang) * head * 0.6, hp.y + head * 1.35, hp.z - head * 0.22), (head * 0.55, head * 0.75, head * 0.28), hn, col=belly)
        names.append((pre, hn, jn))
    R.belly = hexc(belly)
    R.qparams = dict(H=H + r, necks=[p for p, _, _ in names], lift=lift)
    R.heads = names
    return R


def serp_paint(R, scale_col=None, mat=1, ext=None):
    bel = R.belly

    def fn(co, nrm, n, p, t, col):
        if ext:
            r = ext(co, nrm, n, p, t, col)
            if r:
                return r
        if nrm.z < -0.25:
            return mix(col, bel, min(1, (-0.25 - nrm.z) * 2.5)), 5, 0
        return col, mat, n.emit
    R.colfn = fn
    R.build()
    anims.serpent_set(R, R.qparams)
    return R


def thuymang():
    R = serpent('thuymang', 14, 2.0, 0.13, '#2f7fd0', '#cfefff', neck_n=5, neck_h=0.65, head=0.15, res=0.022)
    for pre, hn, jn in R.heads:
        eyes(R, head=hn, y=0.06, z=0.05, x=0.08, r=0.022, col='#e0ffff', glow=2.2)
        for sg in (1, -1):
            R.part('horn', hn, at(R, hn, 0.06 * sg, -0.08, 0.08), (0.025, 0.025, 0.2), rot=(-1.2, 0, 0.3 * sg), col='#bff4ff', mat=2, emit=1.2, seg=6, bend=-0.5)
            R.part('leaf', hn, at(R, hn, 0.11 * sg, -0.05, 0.0), (0.12, 0.2, 1), rot=(0.3, 0, (math.pi - 0.7) * sg), col='#7fe0ff', mat=2, emit=0.6, seg=8, grad='#e8ffff')
    for i in range(2, 14, 2):  # flowing water fins
        nm = f'tail{i}'
        p = R.nodes[nm]
        R.part('leaf', nm, (p.pos.x, p.pos.y + 0.05, p.pos.z + p.r.z * 0.7), (0.12 * (1 - i / 16), 0.28 * (1 - i / 18), 1), rot=(math.pi / 2 - 0.3, 0, math.pi),
               col='#6fd0ff', mat=2, emit=0.8, seg=8, grad='#dcffff')
    return serp_paint(R, mat=1)


def boss_dam():
    R = serpent('boss_dam', 16, 4.5, 0.42, '#3e6a2a', '#d8e070', neck_n=6, neck_h=2.0, heads=3, head=0.42, res=0.06)
    R.max_tris = 22000
    for pre, hn, jn in R.heads:
        eyes(R, head=hn, y=0.2, z=0.12, x=0.22, r=0.05, col='#ff2a2a', glow=3.0)
        R.part('cone', jn, at(R, jn, 0.12, 0.15, 0.02), (0.03, 0.03, 0.14), rot=(math.pi, 0, 0), col='#fffff0', mat=2, emit=0.4, seg=6)
        R.part('cone', jn, at(R, jn, -0.12, 0.15, 0.02), (0.03, 0.03, 0.14), rot=(math.pi, 0, 0), col='#fffff0', mat=2, emit=0.4, seg=6)
        for sg in (1, -1):
            R.part('leaf', hn, at(R, hn, 0.3 * sg, -0.2, 0.05), (0.4, 0.6, 1), rot=(0.2, 0.5 * sg, (math.pi - 0.9) * sg), col='#6a2a8a', mat=5, emit=0.3, seg=8, grad='#b6ff5c')
    rnd = random.Random(9)
    for i in range(1, 16):
        p = R.nodes[f'tail{i}']
        R.part('sphere', f'tail{i}', (p.pos.x, p.pos.y, p.pos.z + p.r.z * 0.85), (p.r.x * 0.35, p.r.x * 0.35, p.r.x * 0.25), col='#b6ff5c', mat=5, emit=1.8, seg=8)

    def ext(co, nrm, n, p, t, col):
        if nrm.z > 0.4 and (int(co.x * 9) + int(co.y * 9)) % 3 == 0:
            return mix(col, hexc('#1a2a10'), 0.6), 1, 0
    return serp_paint(R, mat=1, ext=ext)


def boss_truc():
    R = serpent('boss_truc', 18, 6.0, 0.36, '#3fae5a', '#f0e4a0', neck_n=5, neck_h=1.4, head=0.42, res=0.05, H=1.2, arch=0.9, taper=0.8)
    R.max_tris = 24000
    R.qparams['lift'] = 6
    for i, (nm, front) in enumerate((('tail3', True), ('tail10', False))):
        p = R.nodes[nm].pos
        R.limb(['elbow' if front else 'knee', 'wrist' if front else 'hock', 'ffoot' if front else 'hfoot'],
               [(p.x + 0.3, p.y, p.z - 0.1), (p.x + 0.4, p.y + 0.05, p.z - 0.55), (p.x + 0.42, p.y + 0.15, p.z - 0.8)],
               [(0.12, 0.12, 0.14), (0.08, 0.08, 0.1), (0.1, 0.16, 0.06)], nm, col='#2f8a46')
    hn, jn = 'head', 'jaw'
    eyes(R, head=hn, y=0.22, z=0.14, x=0.2, r=0.05, col='#ffe060', glow=2.8)
    for sg in (1, -1):
        R.part('horn', hn, at(R, hn, 0.14 * sg, -0.25, 0.22), (0.07, 0.07, 0.75), rot=(-1.0, 0, 0.35 * sg), col='#e8e0b0', mat=2, emit=0.3, seg=7, bend=-0.6)
        R.part('horn', hn, at(R, hn, 0.24 * sg, 0.42, -0.05), (0.02, 0.02, 0.9), rot=(-1.9, 0, 1.1 * sg), col='#ffe0a0', mat=5, seg=5, bend=1.2)
    for i in range(1, 18, 1):  # jade dorsal fins + bamboo leaf mane
        nm = f'tail{i}'
        p = R.nodes[nm]
        R.part('leaf', nm, (p.pos.x, p.pos.y, p.pos.z + p.r.z * 0.8), (0.12, 0.35 * (1 - i / 22), 1), rot=(math.pi / 2 - 0.5, 0, math.pi), col='#7be08a', mat=7, emit=0.5, seg=6, grad='#d8ffd0')
    for i in range(1, 6):
        p = R.nodes[f'neck{i}']
        R.part('leaf', f'neck{i}', (p.x if False else p.pos.x, p.pos.y - 0.1, p.pos.z + 0.3), (0.22, 0.6, 1), rot=(math.pi / 2 + 0.6, 0, math.pi), col='#5ee07a', mat=7, emit=0.4, seg=8, grad='#e8ffd8')
    return serp_paint(R, mat=1)


SPECIES = {k: v for k, v in dict(linhho=linhho, truchung=truchung, thanhloc=thanhloc, viemlang=viemlang, hoakylan=hoakylan, nhamquy=nhamquy, tinhthach=tinhthach, ngacthu=ngacthu, phongthu=phongthu, docthiem=docthiem, loiung=loiung, hoatuoc=hoatuoc, boss_lua=boss_lua, docdiep=docdiep, linhdang=linhdang, thuymang=thuymang, boss_dam=boss_dam, boss_truc=boss_truc).items()}

if __name__ == '__main__':
    argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else ['linhho', '/tmp']
    ids = list(SPECIES) if argv[0] == 'all' else argv[0].split(',')
    out = argv[1]
    os.makedirs(out, exist_ok=True)
    for sid in ids:
        reset()
        R = SPECIES[sid]()
        R.export(os.path.join(out, sid + '.glb'))
        import json
        seat = next((b for b in ('spine', 'chest', 'pelvis') if b in R.nodes), 'pelvis')
        sn = R.nodes[seat]
        xs = [v.co for v in R.body.data.vertices]
        meta = dict(seat_bone=seat, seat=[sn.pos.x, sn.pos.z + sn.r.z * 0.95, -sn.pos.y],
                    height=max(v.z for v in xs), length=max(v.y for v in xs) - min(v.y for v in xs),
                    width=max(v.x for v in xs) - min(v.x for v in xs), head=[R.nodes['head'].pos.x, R.nodes['head'].pos.z, -R.nodes['head'].pos.y] if 'head' in R.nodes else None)
        json.dump(meta, open(os.path.join(out, sid + '.json'), 'w'))
        print('EXPORTED', sid, len(R.body.data.polygons), 'faces', len(R.arm.data.bones), 'bones')

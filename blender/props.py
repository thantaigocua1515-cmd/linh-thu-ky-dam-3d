"""Environment props (static GLB, vertex colour 'Col', UV=(emit, mat/10+.05) same encoding as creatures).
blender -b -P blender/props.py -- <name|all> <outdir>"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
import bpy, bmesh
from mathutils import Vector, Matrix
from rig import reset, hexc, srgb2lin

S, C, TAU = math.sin, math.cos, 2 * math.pi
PARTS = []


def P(kind, loc, size, rot=(0, 0, 0), col='#888', mat=0, emit=0.0, seg=10, jit=0.0, **kw):
    """mat: 0 fur 1 scale 2 crystal 3 eye 4 cloth 5 skin(wood/plaster) 6 metal 7 leaf 8 feather"""
    if kind == 'cube':
        bpy.ops.mesh.primitive_cube_add(size=2)
    elif kind == 'cyl':
        bpy.ops.mesh.primitive_cylinder_add(vertices=seg, radius=1, depth=2)
    elif kind == 'cone':
        bpy.ops.mesh.primitive_cone_add(vertices=seg, radius1=1, radius2=kw.get('top', 0), depth=2)
    elif kind == 'sphere':
        bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=max(4, seg // 2), radius=1)
    elif kind == 'ico':
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=kw.get('sub', 2), radius=1)
    elif kind == 'torus':
        bpy.ops.mesh.primitive_torus_add(major_segments=seg, minor_segments=kw.get('mseg', 8), major_radius=1, minor_radius=kw.get('minor', 0.2))
    ob = bpy.context.view_layer.objects.active
    ob.scale = size
    ob.rotation_euler = rot
    ob.location = loc
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if jit > 0:
        rnd = random.Random(kw.get('seed', len(PARTS)))
        for v in ob.data.vertices:
            v.co += Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1))) * jit
    if kw.get('bend'):
        f = kw['bend']
        for v in ob.data.vertices:
            v.co = f(v.co)
    me = ob.data
    c = srgb2lin(hexc(col)) if isinstance(col, str) else col
    c2 = srgb2lin(hexc(kw['grad'])) if kw.get('grad') else None
    zs = [v.co.z for v in me.vertices]
    z0, z1 = min(zs), max(zs) + 1e-6
    ca = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT')
    for i, v in enumerate(me.vertices):
        cc = c if c2 is None else [c[k] + (c2[k] - c[k]) * ((v.co.z - z0) / (z1 - z0)) for k in range(3)]
        sh = 1.0
        if kw.get('ao', True):
            sh = 0.7 + 0.3 * min(1.0, max(0.0, (v.co.z - z0) / (z1 - z0) * 1.6))
        ca.data[i].color = (cc[0] * sh, cc[1] * sh, cc[2] * sh, 1)
    uv = me.uv_layers.new(name='UVMap')
    for l in uv.data:
        l.uv = (emit, mat / 10 + 0.05)
    for p in me.polygons:
        p.use_smooth = kw.get('smooth', kind in ('sphere', 'cyl', 'torus', 'ico'))
    PARTS.append(ob)
    return ob


def roof(loc, w, d, h, col, curl=0.35, eave=0.5):
    cz = loc[2] + h / 2

    def bend(co):
        if co.z > cz:
            co.x *= 0.12
            co.y *= 0.9 if w > d else 0.12
        else:
            ex = max(abs(co.x) / w, abs(co.y) / d)
            co.z += curl * h * ex ** 3
        return co
    P('cube', (loc[0], loc[1], cz), (w, d, h / 2), col=col, mat=6, bend=bend)
    P('cube', (loc[0], loc[1], loc[2] + h + 0.05), (max(0.1, w * 0.14), max(0.1, d * 0.14) if w <= d else d * 0.92, 0.08), col='#d8b048', mat=6)


def export(name, out):
    bpy.ops.object.select_all(action='DESELECT')
    for o in PARTS:
        o.select_set(True)
    bpy.context.view_layer.objects.active = PARTS[0]
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = name
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, name + '.glb'), export_format='GLB', use_selection=True,
                              export_vertex_color='ACTIVE', export_texcoords=True, export_normals=True, export_yup=True)
    print('EXPORTED', name, len(ob.data.polygons))


# ------------------------------------------------------------ nature
def bamboo():
    rnd = random.Random(3)
    for k in range(5):
        a, r = rnd.uniform(0, TAU), rnd.uniform(0.1, 0.9)
        x, y = C(a) * r, S(a) * r
        h = rnd.uniform(6, 10)
        lean = (rnd.uniform(-0.08, 0.08), rnd.uniform(-0.08, 0.08))
        segs = int(h / 0.9)
        for i in range(segs):
            z = i * h / segs
            px, py = x + lean[0] * z, y + lean[1] * z
            g = '#6f9a3a' if i % 3 else '#86ad48'
            P('cyl', (px, py, z + h / segs / 2), (0.075, 0.075, h / segs / 2 - 0.02), col=g, grad='#9ec060', mat=7, seg=6)
            P('torus', (px, py, z), (0.08, 0.08, 0.08), col='#4f7428', mat=7, seg=6, mseg=4, minor=0.25)
        for j in range(4):  # leaf sprays
            z = h * rnd.uniform(0.55, 1.0)
            px, py = x + lean[0] * z, y + lean[1] * z
            for q in range(4):
                b = rnd.uniform(0, TAU)
                P('sphere', (px + C(b) * 0.45, py + S(b) * 0.45, z - 0.15), (0.5, 0.07, 0.025), rot=(0.3, -0.5, b),
                  col='#4f8a2a', grad='#8ec850', mat=7, seg=4, ao=False)


def tree(kind='broad', seed=1):
    rnd = random.Random(seed)
    trunk = {'broad': '#5a4030', 'swamp': '#3a3428', 'dead': '#2a2220', 'pine': '#4a3426', 'sakura': '#4a3030'}[kind]
    h = {'broad': 4.2, 'swamp': 3.6, 'dead': 4.5, 'pine': 6.5, 'sakura': 3.6}[kind]

    def bend(co):
        t = max(0, co.z) / h
        co.x += S(t * 2.4 + seed) * 0.35 * t
        co.y += C(t * 1.7 + seed) * 0.25 * t
        return co
    P('cone', (0, 0, h / 2), (0.42, 0.42, h / 2), col=trunk, grad='#7a6050', mat=5, seg=10, top=0.45, jit=0.03, bend=bend)
    for i in range(5):  # roots
        a = i / 5 * TAU + rnd.uniform(0, 0.5)
        P('cone', (C(a) * 0.4, S(a) * 0.4, 0.15), (0.18, 0.5, 0.18), rot=(1.25, 0, a - math.pi / 2), col=trunk, mat=5, seg=6, top=0.2)
    if kind == 'pine':
        for i in range(5):
            z = 2.2 + i * 1.0
            P('cone', (0, 0, z), (2.0 - i * 0.33, 2.0 - i * 0.33, 0.9), col='#1f4a2c', grad='#3f7a40', mat=7, seg=12, jit=0.08)
        return
    if kind == 'dead':
        for i in range(6):
            a = rnd.uniform(0, TAU); z = rnd.uniform(1.8, h * 0.95)
            P('cone', (C(a) * 0.5, S(a) * 0.5, z), (0.1, 0.9, 0.1), rot=(0.9, 0, a + math.pi / 2), col=trunk, mat=5, seg=6, top=0.1)
        P('sphere', (0.2, 0, h * 0.7), (0.12, 0.12, 0.05), col='#ff6a20', mat=2, emit=1.5, seg=6)
        return
    leaf = {'broad': ('#2f5a22', '#6a9a3a'), 'swamp': ('#2a3420', '#4a5a2a'), 'sakura': ('#d07090', '#ffc0d8')}[kind]
    for i in range(7 if kind != 'swamp' else 4):
        a = rnd.uniform(0, TAU); r = rnd.uniform(0.6, 1.5)
        z = h + rnd.uniform(-0.6, 0.9)
        sc = rnd.uniform(1.1, 1.7)
        P('ico', (C(a) * r + 0.3, S(a) * r, z), (sc, sc, sc * 0.75), col=leaf[0], grad=leaf[1], mat=7, jit=0.16, sub=2, seed=seed * 10 + i)
    if kind == 'swamp':  # hanging moss strands
        for i in range(9):
            a = rnd.uniform(0, TAU); r = rnd.uniform(0.8, 1.8)
            P('cone', (C(a) * r, S(a) * r, h - 0.8), (0.08, 0.08, 1.0), rot=(math.pi, 0, 0), col='#5a6a3a', mat=7, seg=5, top=0.0)


def rock(kind='a', seed=2):
    col = {'a': ('#6a6660', '#8a8680'), 'lava': ('#1e1816', '#3a2e2a'), 'moss': ('#5a6050', '#6f8a4a')}[kind]
    rnd = random.Random(seed)
    for i in range(3):
        s = rnd.uniform(0.6, 1.2) * (1.0 if i == 0 else 0.55)
        P('ico', (rnd.uniform(-0.6, 0.6) * i, rnd.uniform(-0.6, 0.6) * i, s * 0.35), (s * 1.2, s, s * 0.8), col=col[0], grad=col[1], mat=1,
          jit=0.18 * s, sub=2, seed=seed + i, smooth=False)
    if kind == 'lava':
        for i in range(4):
            a = rnd.uniform(0, TAU)
            P('cube', (C(a) * 0.7, S(a) * 0.7, 0.35), (0.35, 0.03, 0.03), rot=(0, 0.2, a), col='#ff5a10', mat=2, emit=2.5)


def crystal(col='#8affc0', seed=4):
    rnd = random.Random(seed)
    for i in range(6):
        a = rnd.uniform(0, TAU); r = rnd.uniform(0, 0.4); h = rnd.uniform(0.6, 1.8) * (1.4 if i == 0 else 1)
        P('cone', (C(a) * r, S(a) * r, h / 2), (0.16, 0.16, h / 2), rot=(rnd.uniform(-0.35, 0.35), rnd.uniform(-0.35, 0.35), 0),
          col=col, mat=2, emit=0.8, seg=6, top=0.0, smooth=False)
    P('ico', (0, 0, 0.1), (0.6, 0.6, 0.25), col='#3a3640', mat=1, jit=0.08, sub=1, smooth=False)


def mushroom():
    rnd = random.Random(8)
    for i in range(5):
        a = rnd.uniform(0, TAU); r = rnd.uniform(0, 0.6); h = rnd.uniform(0.25, 0.8); s = h * 0.7
        P('cyl', (C(a) * r, S(a) * r, h / 2), (0.05 * s * 2, 0.05 * s * 2, h / 2), col='#d8d0c0', mat=5, seg=8)
        P('sphere', (C(a) * r, S(a) * r, h), (s * 0.5, s * 0.5, s * 0.25), col='#9a4ad0', grad='#e0a0ff', mat=2, emit=1.2, seg=10)


def reeds():
    rnd = random.Random(5)
    for i in range(14):
        a = rnd.uniform(0, TAU); r = rnd.uniform(0, 0.5); h = rnd.uniform(1.0, 1.9)
        P('cone', (C(a) * r, S(a) * r, h / 2), (0.03, 0.03, h / 2), rot=(rnd.uniform(-0.2, 0.2), rnd.uniform(-0.2, 0.2), 0), col='#4a5a2a', grad='#9aa05a', mat=7, seg=4, top=0)
        if i % 3 == 0:
            P('cyl', (C(a) * r, S(a) * r, h * 0.85), (0.04, 0.04, 0.12), col='#5a3a22', mat=0, seg=6)


def lily():
    for i in range(3):
        a = i * 2.1
        P('cyl', (C(a) * 0.6, S(a) * 0.6, 0.01), (0.45, 0.45, 0.01), col='#3a6a2a', grad='#5a8a3a', mat=7, seg=14)
    P('sphere', (0.6, 0, 0.12), (0.14, 0.14, 0.1), col='#ffb0e0', mat=4, emit=0.8, seg=8)


# ------------------------------------------------------------ architecture
WOOD, RED, PLAST, ROOF, STONE, GOLD = '#5a3a26', '#a8302a', '#e8dcc0', '#3a4a5a', '#8a8478', '#d8b048'


def house():
    P('cube', (0, 0, 0.25), (3.2, 2.4, 0.25), col=STONE, mat=1)
    P('cube', (0, 0, 1.75), (2.9, 2.1, 1.3), col=PLAST, mat=5)
    for x in (-2.9, 0, 2.9):
        for y in (-2.1, 2.1):
            P('cyl', (x, y, 1.75), (0.14, 0.14, 1.35), col=RED, mat=5, seg=8)
    P('cube', (0, -2.12, 1.2), (0.6, 0.05, 0.85), col=WOOD, mat=5)
    for x in (-1.6, 1.6):
        P('cube', (x, -2.12, 1.9), (0.5, 0.04, 0.4), col='#f0e0a0', mat=4, emit=0.5)
    P('cube', (0, 0, 3.1), (3.2, 2.4, 0.12), col=WOOD, mat=5)
    roof((0, 0, 3.15), 4.6, 3.6, 1.6, ROOF)


def pagoda():
    P('cube', (0, 0, 0.4), (3.4, 3.4, 0.4), col=STONE, mat=1)
    z = 0.8
    for i in range(3):
        w = 2.4 - i * 0.5
        P('cube', (0, 0, z + 1.1), (w, w, 1.1), col=PLAST if i else RED, mat=5)
        for x in (-w, w):
            for y in (-w, w):
                P('cyl', (x, y, z + 1.1), (0.15, 0.15, 1.15), col=RED, mat=5, seg=8)
        roof((0, 0, z + 2.2), w + 1.3, w + 1.3, 1.0, ROOF, curl=0.5)
        z += 3.2
    P('cyl', (0, 0, z + 0.6), (0.06, 0.06, 1.4), col=GOLD, mat=6, seg=8)
    for i in range(4):
        P('torus', (0, 0, z + 0.2 + i * 0.35), (0.25 - i * 0.04,) * 2 + (0.25,), col=GOLD, mat=6, seg=12)


def gate():
    for x in (-3.2, 3.2):
        P('cyl', (x, 0, 3), (0.35, 0.35, 3), col=RED, mat=5, seg=12)
        P('cube', (x, 0, 0.3), (0.6, 0.6, 0.3), col=STONE, mat=1)
    P('cube', (0, 0, 5.2), (4.2, 0.35, 0.3), col=RED, mat=5)
    P('cube', (0, 0, 4.4), (3.6, 0.25, 0.22), col=RED, mat=5)
    P('cube', (0, -0.3, 4.8), (1.2, 0.05, 0.35), col='#1a1a2a', mat=6)
    P('cube', (0, -0.36, 4.8), (1.0, 0.02, 0.22), col=GOLD, mat=6, emit=0.4)
    roof((0, 0, 5.5), 5.2, 1.3, 0.9, ROOF, curl=0.6)


def lantern():
    P('cube', (0, 0, 0.15), (0.45, 0.45, 0.15), col=STONE, mat=1)
    P('cyl', (0, 0, 0.8), (0.14, 0.14, 0.55), col=STONE, mat=1, seg=8)
    P('cube', (0, 0, 1.45), (0.32, 0.32, 0.1), col=STONE, mat=1)
    P('cube', (0, 0, 1.75), (0.22, 0.22, 0.22), col='#ffc860', mat=4, emit=2.2)
    roof((0, 0, 1.97), 0.5, 0.5, 0.35, STONE, curl=0.4)


def stall():
    P('cube', (0, 0, 0.5), (1.8, 0.7, 0.5), col=WOOD, mat=5)
    for x in (-1.7, 1.7):
        for y in (-0.6, 0.6):
            P('cyl', (x, y, 1.4), (0.06, 0.06, 1.4), col=WOOD, mat=5, seg=6)
    for i in range(5):
        P('cube', (-1.8 + i * 0.9 + 0.45, 0, 2.85), (0.45, 1.1, 0.04), rot=(0.18 * (1 if i % 2 else -1), 0, 0), col='#c84a3a' if i % 2 else '#e8d8b0', mat=4)
    for i in range(6):
        P('sphere', (-1.4 + i * 0.55, 0, 1.08), (0.18, 0.18, 0.12), col=['#ff8a3a', '#6fe38a', '#ffd06a', '#b07bff', '#4fb8ff', '#ff6a9a'][i], mat=2, emit=0.3, seg=8)


def altar():
    P('cyl', (0, 0, 0.25), (2.6, 2.6, 0.25), col=STONE, mat=1, seg=24)
    P('cyl', (0, 0, 0.6), (1.8, 1.8, 0.15), col='#a8a090', mat=1, seg=24)
    for i in range(8):
        a = i / 8 * TAU
        P('cube', (C(a) * 2.3, S(a) * 2.3, 1.0), (0.18, 0.18, 0.8), rot=(0, 0, a), col=STONE, mat=1)
        P('ico', (C(a) * 2.3, S(a) * 2.3, 1.95), (0.16, 0.16, 0.22), col='#8affc0', mat=2, emit=1.5, sub=1, smooth=False)
    P('torus', (0, 0, 0.78), (1.4, 1.4, 0.4), col=GOLD, mat=6, seg=32, minor=0.06)
    P('cyl', (0, 0, 1.0), (0.5, 0.5, 0.3), col=STONE, mat=1, seg=12)


def portal():
    P('cyl', (0, 0, 0.2), (3.2, 3.2, 0.2), col=STONE, mat=1, seg=28)
    P('torus', (0, 0, 3.2), (2.6, 2.6, 2.6), rot=(math.pi / 2, 0, 0), col='#5a5650', mat=1, seg=36, minor=0.13)
    for i in range(10):
        a = i / 10 * TAU
        P('cube', (C(a) * 2.6, 0, 3.2 + S(a) * 2.6), (0.12, 0.42, 0.12), rot=(0, -a, 0), col='#9affe0', mat=2, emit=1.8)
    for x in (-2.8, 2.8):
        P('cube', (x, 0, 1.0), (0.5, 0.6, 1.0), col='#6a6660', mat=1)


def fence():
    for x in (-2, 0, 2):
        P('cube', (x, 0, 0.6), (0.1, 0.1, 0.6), col=WOOD, mat=5)
    for z in (0.5, 0.95):
        P('cube', (0, 0, z), (2.1, 0.05, 0.06), col=WOOD, mat=5)


def wall():
    P('cube', (0, 0, 1.6), (4.0, 0.7, 1.6), col='#9a9080', grad='#b8ae9a', mat=1)
    roof((0, 0, 3.2), 4.4, 1.1, 0.6, ROOF, curl=0.3)


def board():
    for x in (-1.0, 1.0):
        P('cyl', (x, 0, 1.2), (0.08, 0.08, 1.2), col=WOOD, mat=5, seg=6)
    P('cube', (0, 0, 1.6), (1.1, 0.05, 0.7), col='#8a6a48', mat=5)
    for i in range(6):
        P('cube', (-0.7 + (i % 3) * 0.7, -0.06, 1.35 + (i // 3) * 0.55), (0.25, 0.01, 0.2), col='#f0e6c8', mat=4)
    roof((0, 0, 2.35), 1.5, 0.5, 0.35, ROOF)


def ring():  # arena ring wall segment
    P('cube', (0, 0, 0.6), (2.4, 0.5, 0.6), col='#b8a890', mat=1)
    P('cyl', (2.4, 0, 1.6), (0.3, 0.3, 1.6), col=RED, mat=5, seg=8)
    P('sphere', (2.4, 0, 3.3), (0.25, 0.25, 0.25), col='#ffd36a', mat=2, emit=1.2, seg=8)


PROPS = dict(
    bamboo=bamboo, tree_broad=lambda: tree('broad', 1), tree_broad2=lambda: tree('broad', 7), tree_pine=lambda: tree('pine', 3),
    tree_sakura=lambda: tree('sakura', 5), tree_swamp=lambda: tree('swamp', 2), tree_dead=lambda: tree('dead', 4),
    rock_a=lambda: rock('a', 2), rock_moss=lambda: rock('moss', 6), rock_lava=lambda: rock('lava', 9),
    crystal_g=lambda: crystal('#8affc0', 4), crystal_p=lambda: crystal('#d08aff', 5), crystal_o=lambda: crystal('#ffb05a', 6),
    mushroom=mushroom, reeds=reeds, lily=lily,
    house=house, pagoda=pagoda, gate=gate, lantern=lantern, stall=stall, altar=altar, portal=portal, fence=fence, wall=wall, board=board, ring=ring,
)

if __name__ == '__main__':
    argv = sys.argv[sys.argv.index('--') + 1:]
    os.makedirs(argv[1], exist_ok=True)
    for n in (list(PROPS) if argv[0] == 'all' else argv[0].split(',')):
        reset()
        PARTS.clear()
        PROPS[n]()
        export(n, argv[1])

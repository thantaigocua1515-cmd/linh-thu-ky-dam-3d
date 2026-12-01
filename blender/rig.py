"""Procedural creature/character builder for Blender 4.2 (bpy).
Bodies are metaball sculpts along a node graph, converted to mesh, vertex-painted,
skinned to an armature built from the same graph, then animated with authored keyframes.
Convention: creature faces +Y, Z up (glTF export -> Godot -Z forward)."""
import bpy, bmesh, math, random
from mathutils import Vector, Quaternion, Matrix

X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
FPS = 24


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS


def hexc(h):
    h = h.lstrip('#')
    if len(h) == 3:
        h = ''.join(ch * 2 for ch in h)
    return [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]


def mix(a, b, t):
    return [a[i] + (b[i] - a[i]) * t for i in range(3)]


def srgb2lin(c):
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]


class Node:
    def __init__(s, name, pos, r, parent, col, mat, emit, blob):
        s.name, s.pos, s.parent, s.col, s.mat, s.emit, s.blob = name, Vector(pos), parent, col, mat, emit, blob
        s.r = Vector(r if isinstance(r, (tuple, list)) else (r, r, r))


class Rig:
    """mat ids: 0 fur 1 scale 2 horn/crystal 3 eye 4 cloth 5 skin 6 metal 7 leaf 8 feather"""

    def __init__(s, name):
        s.name, s.nodes, s.parts, s.colfn = name, {}, [], None
        s.res = 0.045
        s.seg_k = 0.8

    def node(s, name, pos, r, parent=None, col='#888888', mat=0, emit=0.0, blob=True):
        s.nodes[name] = Node(name, pos, r, parent, hexc(col) if isinstance(col, str) else col, mat, emit, blob)
        return name

    def chain(s, prefix, pts, radii, parent, **kw):
        names = []
        for i, (p, r) in enumerate(zip(pts, radii)):
            n = f'{prefix}{i + 1}' if len(pts) > 1 else prefix
            s.node(n, p, r, parent, **kw)
            parent = n
            names.append(n)
        return names

    def mirror(s, name):
        return name.replace('_L', '_R') if name.endswith('_L') or '_L' in name else name

    def limb(s, side_names, pts, radii, parent, **kw):
        """Create left limb and mirrored right limb. pts are for the left (x>0)."""
        for sgn, suf in ((1, '_L'), (-1, '_R')):
            par = parent if parent in s.nodes and not parent.endswith('_L') else parent
            if parent.endswith('_L') and suf == '_R':
                par = parent[:-2] + '_R'
            for nm, p, r in zip(side_names, pts, radii):
                s.node(nm + suf, (p[0] * sgn, p[1], p[2]), r, par, **kw)
                par = nm + suf

    def part(s, kind, bone, loc, size, rot=(0, 0, 0), col='#888888', mat=0, emit=0.0, seg=12, mirror=False, **kw):
        s.parts.append(dict(kind=kind, bone=bone, loc=Vector(loc), size=Vector(size), rot=rot,
                            col=hexc(col) if isinstance(col, str) else col, mat=mat, emit=emit, seg=seg, kw=kw))
        if mirror:
            s.parts.append(dict(kind=kind, bone=s.mirror(bone), loc=Vector((-loc[0], loc[1], loc[2])), size=Vector(size),
                                rot=(rot[0], -rot[1], -rot[2]), col=hexc(col) if isinstance(col, str) else col, mat=mat,
                                emit=emit, seg=seg, kw=dict(kw, flipx=True)))

    # ---------- geometry ----------
    def segments(s):
        out = []
        for n in s.nodes.values():
            if n.parent:
                p = s.nodes[n.parent]
                out.append((p, n))
        return out

    def build_body(s):
        mb = bpy.data.metaballs.new(s.name + '_mb')
        mb.resolution = s.res
        mb.render_resolution = s.res
        mb.threshold = 0.6
        ob = bpy.data.objects.new(s.name + '_mb', mb)
        bpy.context.collection.objects.link(ob)

        def ball(p, r, k=1.0):
            r = r * k
            e = mb.elements.new(type='ELLIPSOID')
            e.co = p
            rm = max(r.x, r.y, r.z)
            e.radius = rm / 0.62
            e.size_x, e.size_y, e.size_z = r.x / rm, r.y / rm, r.z / rm
            e.stiffness = 2.6

        for n in s.nodes.values():
            if n.blob:
                ball(n.pos, n.r)
        for p, n in s.segments():
            if not (p.blob and n.blob):
                continue
            d = (n.pos - p.pos).length
            step = max(0.02, min(min(p.r), min(n.r)) * 0.55)
            k = int(d / step)
            for i in range(1, k):
                t = i / k
                ball(p.pos.lerp(n.pos, t), p.r.lerp(n.r, t), s.seg_k)
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
        bpy.ops.object.convert(target='MESH')
        body = bpy.context.view_layer.objects.active
        body.name = s.name + '_body'
        m = body.modifiers.new('rm', 'REMESH')
        m.mode = 'VOXEL'
        m.voxel_size = s.res * 0.8
        m.use_smooth_shade = True
        bpy.ops.object.modifier_apply(modifier='rm')
        sm = body.modifiers.new('sm', 'SMOOTH')
        sm.factor, sm.iterations = 0.6, 4
        bpy.ops.object.modifier_apply(modifier='sm')
        return body

    def build_part(s, P):
        k, sz = P['kind'], P['size']
        if k == 'sphere':
            bpy.ops.mesh.primitive_uv_sphere_add(segments=P['seg'] * 2, ring_count=P['seg'], radius=1)
        elif k == 'cone':
            bpy.ops.mesh.primitive_cone_add(vertices=P['seg'], radius1=1, radius2=P['kw'].get('tip', 0.0), depth=1)
            bpy.ops.transform.translate(value=(0, 0, 0.5))
        elif k == 'cyl':
            bpy.ops.mesh.primitive_cylinder_add(vertices=P['seg'], radius=1, depth=1)
            bpy.ops.transform.translate(value=(0, 0, 0.5))
        elif k == 'cube':
            bpy.ops.mesh.primitive_cube_add(size=2)
        elif k == 'torus':
            bpy.ops.mesh.primitive_torus_add(major_radius=1, minor_radius=P['kw'].get('minor', 0.15), major_segments=P['seg'] * 2, minor_segments=8)
        elif k == 'horn':  # curved tapered horn along +Z bending toward +Y
            ob = horn_mesh(P['seg'], P['kw'].get('bend', 0.6), P['kw'].get('twist', 0.0))
            bpy.context.collection.objects.link(ob)
            bpy.context.view_layer.objects.active = ob
        elif k == 'wing':
            ob = wing_mesh(P['kw'].get('feathers', 7), P['kw'].get('flipx', False), P['kw'].get('style', 'bird'))
            bpy.context.collection.objects.link(ob)
            bpy.context.view_layer.objects.active = ob
        elif k == 'leaf':
            ob = leaf_mesh(P['seg'])
            bpy.context.collection.objects.link(ob)
            bpy.context.view_layer.objects.active = ob
        ob = bpy.context.view_layer.objects.active
        ob.scale = sz
        ob.rotation_euler = P['rot']
        ob.location = P['loc']
        bpy.ops.object.select_all(action='DESELECT')
        ob.select_set(True)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        if P['kw'].get('smooth', True):
            for poly in ob.data.polygons:
                poly.use_smooth = True
        return ob

    # ---------- paint + skin ----------
    def nearest(s, co, segs):
        best = []
        for p, n in segs:
            a, b = p.pos, n.pos
            ab = b - a
            L2 = ab.length_squared or 1e-9
            t = max(0.0, min(1.0, (co - a).dot(ab) / L2))
            q = a + ab * t
            r = p.r.lerp(n.r, t)
            rr = (r.x + r.y + r.z) / 3
            d = (co - q).length / max(rr, 1e-3)
            best.append((d, n, t, p))
        for n in s.nodes.values():
            if not n.parent:
                rr = (n.r.x + n.r.y + n.r.z) / 3
                best.append(((co - n.pos).length / rr, n, 1.0, n))
        best.sort(key=lambda x: x[0])
        return best

    def paint_and_weight(s, body, parts_obs):
        segs = [(p, n) for p, n in s.segments() if p.blob and n.blob]
        me = body.data

        def group(ob, nm):
            if nm not in ob.vertex_groups:
                ob.vertex_groups.new(name=nm)
            return ob.vertex_groups[nm]

        params, cols, wts = {}, {}, []
        verts = [(v.index, v.co.copy(), v.normal.copy()) for v in me.vertices]
        for vi, co, nrm in verts:
            near = s.nearest(co, segs)
            d0, n0, t0, p0 = near[0]
            col = mix(p0.col, n0.col, t0) if p0.col != n0.col else n0.col
            mat, emit = n0.mat, n0.emit
            if s.colfn:
                r = s.colfn(co, nrm, n0, p0, t0, col)
                if r:
                    col, mat, emit = r[0], r[1] if len(r) > 1 else mat, r[2] if len(r) > 2 else emit
            cols[vi] = (*srgb2lin(col), 1.0)
            params[vi] = (emit, mat / 10 + 0.05)
            ws = []
            for d, n, t, p in near[:3]:
                ws.append((n.name, 1.0 / max(d, 0.05) ** 5))
            tot = sum(w for _, w in ws)
            wts.append((vi, [(nm, w / tot) for nm, w in ws if w / tot > 0.02]))
        ca = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT')
        for vi, c in cols.items():
            ca.data[vi].color = c
        uv = me.uv_layers.new(name='UVMap')
        for loop in me.loops:
            uv.data[loop.index].uv = params[loop.vertex_index]
        for nm in s.nodes:
            group(body, nm)
        for vi, lst in wts:
            for nm, w in lst:
                body.vertex_groups[nm].add([vi], w, 'ADD')
        for ob, P in parts_obs:
            me2 = ob.data
            c2 = me2.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT')
            u2 = me2.uv_layers.new(name='UVMap') if not me2.uv_layers else me2.uv_layers[0]
            for v in me2.vertices:
                col = P['col']
                if P['kw'].get('grad'):
                    g2 = hexc(P['kw']['grad'])
                    zs = [vv.co.z for vv in me2.vertices]
                    lo, hi = min(zs), max(zs)
                    col = mix(col, g2, (v.co.z - lo) / max(hi - lo, 1e-4))
                c2.data[v.index].color = (*srgb2lin(col), 1.0)
            for loop in me2.loops:
                u2.data[loop.index].uv = (P['emit'], P['mat'] / 10 + 0.05)
            group(ob, P['bone']).add([v.index for v in me2.vertices], 1.0, 'REPLACE')

    def build_armature(s):
        ad = bpy.data.armatures.new(s.name + '_arm')
        arm = bpy.data.objects.new(s.name + '_rig', ad)
        bpy.context.collection.objects.link(arm)
        bpy.context.view_layer.objects.active = arm
        bpy.ops.object.mode_set(mode='EDIT')
        eb = {}
        for n in s.nodes.values():
            b = ad.edit_bones.new(n.name)
            if n.parent:
                b.head = s.nodes[n.parent].pos
                b.tail = n.pos
                if (b.tail - b.head).length < 1e-3:
                    b.tail = b.head + Vector((0, 0, 0.02))
            else:
                b.head = Vector((n.pos.x, n.pos.y, 0))
                b.tail = n.pos if n.pos.z > 0.01 else n.pos + Vector((0, 0, 0.1))
            eb[n.name] = b
        for n in s.nodes.values():
            if n.parent:
                eb[n.name].parent = eb[n.parent]
                eb[n.name].use_connect = False
        bpy.ops.object.mode_set(mode='OBJECT')
        for pb in arm.pose.bones:
            pb.rotation_mode = 'QUATERNION'
        s.arm = arm
        return arm

    def build(s):
        body = s.build_body()
        parts = [(s.build_part(P), P) for P in s.parts]
        s.paint_and_weight(body, parts)
        mat = bpy.data.materials.new(s.name + '_mat')
        mat.use_nodes = True
        nt = mat.node_tree
        bsdf = nt.nodes['Principled BSDF']
        cn = nt.nodes.new('ShaderNodeVertexColor')
        cn.layer_name = 'Col'
        nt.links.new(cn.outputs['Color'], bsdf.inputs['Base Color'])
        bsdf.inputs['Roughness'].default_value = 0.7
        bpy.ops.object.select_all(action='DESELECT')
        for ob, _ in parts:
            ob.select_set(True)
        body.select_set(True)
        bpy.context.view_layer.objects.active = body
        bpy.ops.object.join()
        body.data.materials.clear()
        body.data.materials.append(mat)
        dec_target = getattr(s, 'max_tris', 14000)
        tris = sum(len(p.vertices) - 2 for p in body.data.polygons)
        if tris > dec_target:
            d = body.modifiers.new('dec', 'DECIMATE')
            d.ratio = dec_target / tris
            bpy.ops.object.modifier_apply(modifier='dec')
        arm = s.build_armature()
        body.parent = arm
        mod = body.modifiers.new('arm', 'ARMATURE')
        mod.object = arm
        body.name = s.name
        s.body = body
        return body, arm

    # ---------- animation ----------
    def rest_mat(s, bone):
        return s.arm.data.bones[bone].matrix_local.to_3x3()

    def begin(s, name, frames, loop=True):
        a = bpy.data.actions.new(name)
        a.use_fake_user = True
        s.arm.animation_data_create()
        s.arm.animation_data.action = a
        s.cur, s.cur_len = a, frames
        return a

    def clear_pose(s):
        for pb in s.arm.pose.bones:
            pb.rotation_quaternion = (1, 0, 0, 0)
            pb.location = (0, 0, 0)
            pb.scale = (1, 1, 1)

    def rot(s, bone, axis, deg):
        """Rotate bone about a world-space axis (rest frame), composed with existing pose."""
        if bone not in s.arm.pose.bones or abs(deg) < 1e-4:
            return
        pb = s.arm.pose.bones[bone]
        la = (s.rest_mat(bone).inverted() @ Vector(axis)).normalized()
        pb.rotation_quaternion = Quaternion(la, math.radians(deg)) @ pb.rotation_quaternion

    def move(s, bone, world_off):
        pb = s.arm.pose.bones[bone]
        pb.location = pb.location + s.rest_mat(bone).inverted() @ Vector(world_off)

    def scl(s, bone, f):
        pb = s.arm.pose.bones[bone]
        pb.scale = (f, f, f) if isinstance(f, (int, float)) else f

    def key(s, f):
        for pb in s.arm.pose.bones:
            pb.keyframe_insert('rotation_quaternion', frame=f)
            pb.keyframe_insert('location', frame=f)
            pb.keyframe_insert('scale', frame=f)

    def anim(s, name, frames, fn, step=1):
        s.begin(name, frames)
        for f in range(0, frames + 1, step):
            s.clear_pose()
            fn(f / frames, f)
            s.key(f)
        tr = s.arm.animation_data.nla_tracks.new()
        tr.name = name
        tr.strips.new(name, 0, s.cur)
        s.arm.animation_data.action = None

    def export(s, path):
        bpy.ops.object.select_all(action='DESELECT')
        s.arm.select_set(True)
        s.body.select_set(True)
        s.clear_pose()
        kw = dict(filepath=path, export_format='GLB', use_selection=True, export_animations=True,
                  export_animation_mode='NLA_TRACKS', export_skins=True, export_def_bones=False,
                  export_force_sampling=True, export_frame_step=1, export_optimize_animation_size=True,
                  export_yup=True, export_texcoords=True, export_normals=True)
        try:
            bpy.ops.export_scene.gltf(**kw, export_vertex_color='ACTIVE')
        except TypeError:
            bpy.ops.export_scene.gltf(**kw, export_colors=True)


def horn_mesh(seg, bend, twist):
    bm = bmesh.new()
    rings, prev = 10, None
    for i in range(rings + 1):
        t = i / rings
        r = (1 - t) ** 0.9 * 0.5 + 0.01
        ang = bend * t * t
        c = Vector((0, math.sin(ang) * 0.6 * t, math.cos(ang) * t))
        ring = []
        for j in range(seg):
            a = 2 * math.pi * j / seg + twist * t
            ring.append(bm.verts.new(c + Vector((math.cos(a) * r, math.sin(a) * r * math.cos(ang), -math.sin(a) * r * math.sin(ang)))))
        if prev:
            for j in range(seg):
                bm.faces.new((prev[j], prev[(j + 1) % seg], ring[(j + 1) % seg], ring[j]))
        else:
            bm.faces.new(list(reversed(ring)))
        prev = ring
    bm.faces.new(prev)
    me = bpy.data.meshes.new('horn')
    bm.to_mesh(me)
    return bpy.data.objects.new('horn', me)


def wing_mesh(n, flip, style):
    """Wing in +X direction from origin, chord along Y, thin in Z. Feathered: overlapping blades."""
    bm = bmesh.new()
    sgn = -1 if flip else 1
    for i in range(n):
        t = i / max(n - 1, 1)
        root = Vector((0.15 + t * 0.75, 0.05 - t * 0.12, 0))
        L = 0.45 + 0.55 * math.sin(t * math.pi * 0.85 + 0.2) if style == 'bird' else 0.9 - t * 0.4
        w = 0.12 if style == 'bird' else 0.3
        dirv = Vector((0.35 * (1 - t) + 0.15, -1, 0)).normalized()
        if style == 'moth':
            dirv = Vector((1, -0.3 + t * 1.2, 0)).normalized()
            root = Vector((0.05, 0, 0))
            L = 1.0 if t < 0.5 else 0.7
            w = 0.5
        perp = Vector((dirv.y, -dirv.x, 0))
        pts = [root - perp * w * 0.3, root + dirv * L * 0.5 - perp * w * 0.5, root + dirv * L, root + dirv * L * 0.5 + perp * w * 0.5, root + perp * w * 0.3]
        vs = [bm.verts.new((p.x * sgn, p.y, p.z + i * 0.004 + (math.sin(k / 4 * math.pi) * 0.02))) for k, p in enumerate(pts)]
        bm.faces.new(vs if not flip else list(reversed(vs)))
    # arm membrane
    a = [Vector((0, 0.08, 0)), Vector((0.95, -0.02, 0.01)), Vector((0.9, -0.25, 0)), Vector((0, -0.12, 0))]
    vs = [bm.verts.new((p.x * sgn, p.y, p.z)) for p in a]
    bm.faces.new(vs if not flip else list(reversed(vs)))
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.015)
    me = bpy.data.meshes.new('wing')
    bm.to_mesh(me)
    return bpy.data.objects.new('wing', me)


def leaf_mesh(seg):
    bm = bmesh.new()
    pts = []
    for i in range(seg + 1):
        t = i / seg
        w = math.sin(t * math.pi) * 0.35
        pts.append((Vector((-w, t, 0.08 * math.sin(t * math.pi))), Vector((w, t, 0.08 * math.sin(t * math.pi))), Vector((0, t, 0.02))))
    for i in range(seg):
        a, b = pts[i], pts[i + 1]
        bm.faces.new((bm.verts.new(a[2]), bm.verts.new(a[0]), bm.verts.new(b[0]), bm.verts.new(b[2])))
        bm.faces.new((bm.verts.new(a[1]), bm.verts.new(a[2]), bm.verts.new(b[2]), bm.verts.new(b[1])))
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-4)
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.01)
    me = bpy.data.meshes.new('leaf')
    bm.to_mesh(me)
    return bpy.data.objects.new('leaf', me)


def wave(t, ph=0.0):
    return math.sin(2 * math.pi * (t + ph))

"""Little modelling kit for toy shapes. All coordinates as in Godot: x right, y up, z towards the viewer (faces look to +z).
A Model collects solids, every solid belongs to a named slot (material). build() makes one object with one material per slot,
soft shading and a baked shadow (vertex colour), ready for glTF."""
import bpy, bmesh, math, random
from math import sin, cos, pi, tau, radians
from mathutils import Vector, Matrix, Euler
from mathutils.bvhtree import BVHTree
import numpy as np

SLOTS = {   # preview colours; main second dark light are recoloured by the game
 'main': '#ee4b3a', 'second': '#1f8a83', 'dark': '#9a2f25', 'light': '#f9a89c', 'metal': '#b9bec6', 'wood': '#c98d4e', 'white': '#fbf6ea', 'black': '#241a18',
 'glass': '#23324a', 'glow': '#ffd75a', 'orange': '#ff8a1f', 'green': '#4fae4a', 'pink': '#ff8fb4', 'cream': '#f1dcae', 'gold': '#f2b134', 'red': '#e2402f'}
ORDER = list(SLOTS)
def hexc(h): f = lambda i: ((int(h[i:i+2], 16) / 255 + .055) / 1.055) ** 2.4; return (f(1), f(3), f(5), 1)

def M(at=(0, 0, 0), rot=(0, 0, 0), sc=(1, 1, 1)):
    if not hasattr(sc, '__len__'): sc = (sc,) * 3
    return Matrix.Translation(at) @ Euler(rot, 'XYZ').to_matrix().to_4x4() @ Matrix.Diagonal((*sc, 1))

def fillet(pts, r, n=3, closed=False):      # rounds the corners of a 2D line
    o = []; k = len(pts)
    for i, p in enumerate(pts):
        rr = p[2] if len(p) > 2 else r; p = Vector(p[:2])
        if (not closed and i in (0, k - 1)) or rr <= 0: o.append(tuple(p)); continue
        a = Vector(pts[i - 1][:2]) - p; b = Vector(pts[(i + 1) % k][:2]) - p; la, lb = a.length, b.length
        if la < 1e-6 or lb < 1e-6: continue
        a /= la; b /= lb; ang = a.angle(b)
        if ang > 3.0: o.append(tuple(p)); continue
        d = min(rr / math.tan(ang / 2), la * .49, lb * .49); s, e = p + a * d, p + b * d
        for j in range(n + 1):
            t = j / n; o.append(tuple(s * (1 - t) ** 2 + p * 2 * t * (1 - t) + e * t * t))
    return o

def smooth(pts, n=4, closed=False):         # Catmull-Rom through points
    P = [Vector(p) for p in pts]; k = len(P); o = []
    if k < 3: return P
    for i in range(k if closed else k - 1):
        g = (lambda j: P[j % k]) if closed else (lambda j: P[max(0, min(k - 1, j))])
        a, b, c, d = g(i - 1), g(i), g(i + 1), g(i + 2)
        for j in range(n): t = j / n; o.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    if not closed: o.append(P[-1])
    return o

class Model:
    def __init__(s, name): s.name = name; s.parts = []; s.seed = random.Random(name)
    # --- raw
    def raw(s, slot, V, F, mat=None, fix=True):
        bm = bmesh.new(); vs = [bm.verts.new(v) for v in V]
        for f in F:
            f = list(dict.fromkeys(f))
            if len(f) > 2:
                try: bm.faces.new([vs[i] for i in f])
                except ValueError: pass
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        return s.bm(slot, bm, mat, fix)
    def bm(s, slot, bm, mat=None, fix=True):
        if fix: bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if mat: bm.transform(mat)
        if mat and mat.determinant() < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
        s.parts.append((slot, bm)); return bm
    # --- solids
    def lathe(s, slot, prof, seg=24, r=.04, at=(0, 0, 0), rot=(0, 0, 0), sc=(1, 1, 1), n=2, wob=None, sm=0):
        if not wob and seg > 16: seg = round(seg * .82)
        p = [(max(0, v.x), v.y) for v in smooth([Vector(q[:2]) for q in prof], sm)] if sm else fillet(prof, r, n); V = []; F = []; k = len(p)
        for i in range(seg):
            a = tau * i / seg
            for x, y in p:
                q = wob(a, y) if wob else 1.0; V.append((sin(a) * x * q, y, cos(a) * x * q))
        for i in range(seg):
            for j in range(k - 1): a, b = i * k + j, ((i + 1) % seg) * k + j; F.append((a, b, b + 1, a + 1))
        if prof[0][0] > 1e-5: F.append([i * k for i in range(seg)])
        if prof[-1][0] > 1e-5: F.append([i * k + k - 1 for i in range(seg)])
        return s.raw(slot, V, F, M(at, rot, sc))
    def ball(s, slot, r, at=(0, 0, 0), sc=(1, 1, 1), rot=(0, 0, 0), seg=16):
        n = max(4, seg // 2); return s.lathe(slot, [(r * sin(pi * i / n) if 0 < i < n else 0, -r * cos(pi * i / n)) for i in range(n + 1)], seg, 0, at, rot, sc)
    def dome(s, slot, r, h, at=(0, 0, 0), rot=(0, 0, 0), sc=(1, 1, 1), seg=16, n=4):
        return s.lathe(slot, [(0, 0), (r, 0)] + [(r * cos(pi / 2 * i / n) if i < n else 0, h * sin(pi / 2 * i / n)) for i in range(1, n + 1)], seg, 0, at, rot, sc)
    def box(s, slot, size, r=.05, at=(0, 0, 0), rot=(0, 0, 0), sc=(1, 1, 1), seg=2, taper=1.0):
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts: k = taper if v.co.y > 0 else 1; v.co = Vector((v.co.x * size[0] * k, v.co.y * size[1], v.co.z * size[2] * k))
        if r > 0: bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(r, min(size) * .49), segments=seg, profile=.5, affect='EDGES', clamp_overlap=True)
        return s.bm(slot, bm, M(at, rot, sc))
    def tube(s, slot, pts, r, seg=8, at=(0, 0, 0), rot=(0, 0, 0), sc=(1, 1, 1), n=4, closed=False, flat=1.0, caps=True):
        P = smooth([Vector(p) for p in pts], n, closed); k = len(P); R = r if hasattr(r, '__len__') else [r] * 2
        rad = lambda t: (lambda x: R[int(x)] + (R[min(int(x) + 1, len(R) - 1)] - R[int(x)]) * (x - int(x)))(min(t, .99999) * (len(R) - 1))
        V = []; F = []; rings = []
        T = [((P[(i + 1) % k] - P[i - 1]) if closed else (P[min(i + 1, k - 1)] - P[max(i - 1, 0)])).normalized() for i in range(k)]
        up = Vector((0, 0, 1)) if abs(T[0].z) < .8 else Vector((1, 0, 0)); u = T[0].cross(up).normalized()
        L = []
        for i in range(k):
            u = (u - T[i] * u.dot(T[i])).normalized(); w = T[i].cross(u); L.append((P[i], u.copy(), w, rad(i / max(1, k - 1)), T[i]))
        if caps and not closed:                 # round ends
            c, uu, ww, rr, t = L[0]; e, ue, we, re, te = L[-1]
            L = [(c - t * rr * .85, uu, ww, rr * .5, t), (c - t * rr * .5, uu, ww, rr * .86, t)] + L + [(e + te * re * .5, ue, we, re * .86, te), (e + te * re * .85, ue, we, re * .5, te)]
        for c, uu, ww, rr, _ in L:
            for j in range(seg): a = tau * j / seg; V.append(c + uu * cos(a) * rr + ww * sin(a) * rr * flat)
        m = len(L)
        for i in range(m if closed else m - 1):
            for j in range(seg): a, b = i * seg + j, ((i + 1) % m) * seg + j; j2 = (j + 1) % seg; F.append((a, i * seg + j2, ((i + 1) % m) * seg + j2, b))
        if not closed: F.append(list(range(seg))); F.append([(m - 1) * seg + j for j in range(seg)])
        return s.raw(slot, V, F, M(at, rot, sc))
    def ring(s, slot, R, r, at=(0, 0, 0), rot=(0, 0, 0), sc=(1, 1, 1), seg=24, seg2=8):       # lies flat, axis y
        V = [(sin(tau * i / seg) * (R + r * cos(tau * j / seg2)), r * sin(tau * j / seg2), cos(tau * i / seg) * (R + r * cos(tau * j / seg2))) for i in range(seg) for j in range(seg2)]
        F = [(i * seg2 + j, i * seg2 + (j + 1) % seg2, (i + 1) % seg * seg2 + (j + 1) % seg2, (i + 1) % seg * seg2 + j) for i in range(seg) for j in range(seg2)]
        return s.raw(slot, V, F, M(at, rot, sc))
    def slab(s, slot, pts, depth, bev=.03, at=(0, 0, 0), rot=(0, 0, 0), sc=(1, 1, 1), seg=2, r=0, puff=0):      # 2D outline (x, y) pushed along z
        if r: pts = fillet(pts, r, 3, True)
        bm = bmesh.new(); f = [bm.verts.new((p[0], p[1], -depth / 2)) for p in pts]; b = [bm.verts.new((p[0], p[1], depth / 2)) for p in pts]; k = len(pts)
        bm.faces.new(f); bm.faces.new(b)
        for i in range(k): bm.faces.new((f[i], f[(i + 1) % k], b[(i + 1) % k], b[i]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if bev > 0:
            ed = [e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-6]
            bmesh.ops.bevel(bm, geom=ed, offset=min(bev, depth * .49), segments=seg, profile=.5, affect='EDGES', clamp_overlap=True)
        if puff:
            big = [x for x in bm.faces if abs(x.normal.z) > .9 and len(x.verts) > 4]
            for x in big:
                c = x.calc_center_median(); sg = 1 if c.z > 0 else -1; q = bmesh.ops.poke(bm, faces=[x]); 
                for v in q['verts']: v.co.z += sg * puff
        return s.bm(slot, bm, M(at, rot, sc))
    def blob(s, slot, build, vox=.045, it=8, tris=1100, at=(0, 0, 0), rot=(0, 0, 0), sc=(1, 1, 1), mod=None):      # melts several solids into one soft shape
        t = Model('tmp'); build(t); me = bpy.data.meshes.new('t'); bm = bmesh.new()
        for _, b in t.parts: x = bpy.data.meshes.new('x'); b.to_mesh(x); bm.from_mesh(x); bpy.data.meshes.remove(x)
        bm.to_mesh(me); o = bpy.data.objects.new('t', me); bpy.context.scene.collection.objects.link(o)
        m = o.modifiers.new('a', 'REMESH'); m.mode = 'VOXEL'; m.voxel_size = vox
        m = o.modifiers.new('b', 'SMOOTH'); m.factor = .5; m.iterations = it
        dg = bpy.context.evaluated_depsgraph_get(); n = len(o.evaluated_get(dg).to_mesh().loop_triangles); o.evaluated_get(dg).to_mesh_clear()
        m = o.modifiers.new('c', 'DECIMATE'); m.ratio = min(1, tris / max(1, n))
        dg = bpy.context.evaluated_depsgraph_get(); e = o.evaluated_get(dg); r = bmesh.new(); r.from_mesh(e.to_mesh()); e.to_mesh_clear()
        bpy.data.objects.remove(o); bpy.data.meshes.remove(me)
        if mod:
            for v in r.verts: v.co = Vector(mod(*v.co))
        return s.bm(slot, r, M(at, rot, sc), fix=False)
    # --- finishing
    def paint(s, i, test, slot):              # faces of part i whose centre passes the test move to another slot
        old, bm = s.parts[i]; k = bm.copy(); fa = [f for f in bm.faces if test(*f.calc_center_median())]; idx = {f.index for f in fa}
        bm.faces.ensure_lookup_table(); bm.faces.index_update(); idx = {f.index for f in fa}
        bmesh.ops.delete(bm, geom=fa, context='FACES'); k.faces.index_update(); bmesh.ops.delete(k, geom=[f for f in k.faces if f.index not in idx], context='FACES')
        s.parts.append((slot, k))
    def move(s, mat, a=0, b=None):
        for _, bm in s.parts[a:b]:
            bm.transform(mat)
            if mat.determinant() < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    def tree(s, skip=()):
        V = []; F = []
        for sl, bm in s.parts:
            if sl in skip: continue
            o = len(V); bm.verts.index_update(); V += [v.co.copy() for v in bm.verts]; F += [[v.index + o for v in f.verts] for f in bm.faces]
        return BVHTree.FromPolygons(V, F)
    def build(s, ang=42, ao=True, noao=(), weight=True, reach=.45):
        used = [x for x in ORDER if any(p[0] == x for p in s.parts)]; bm = bmesh.new()
        for sl, b in s.parts:
            for f in b.faces: f.material_index = used.index(sl); f.smooth = True
            me = bpy.data.meshes.new('x'); b.to_mesh(me); bm.from_mesh(me); bpy.data.meshes.remove(me)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4]); bmesh.ops.dissolve_degenerate(bm, dist=1e-5, edges=bm.edges)
        lay = bm.verts.layers.float_color.new('Col')
        if ao:
            bm.normal_update(); T = BVHTree.FromBMesh(bm); rnd = random.Random(1); D = []
            for i in range(40): z = 1 - (i + .5) / 40; a = i * 2.39996; r = math.sqrt(1 - z * z); D.append(Vector((r * cos(a), r * sin(a), z)))
            lo = min(v.co.y for v in bm.verts)
            for v in bm.verts:
                n = v.normal if v.normal.length > .1 else Vector((0, 1, 0)); q = n.to_track_quat('Z', 'Y'); h = 0.0; w = 0.0; o = v.co + n * .012
                for d in D:
                    k = d.z; w += k; hit = T.ray_cast(o, q @ d, reach)
                    if hit[0]: h += k * (1 - hit[3] / reach) ** .6
                c = max(0, 1 - h / w * 1.15); v[lay] = (c, c, c, 1)
            for f in bm.faces:
                if used[f.material_index] in noao:
                    for v in f.verts: v[lay] = (1, 1, 1, 1)
        else:
            for v in bm.verts: v[lay] = (1, 1, 1, 1)
        bm.transform(Matrix.Rotation(pi / 2, 4, 'X')); me = bpy.data.meshes.new(s.name); bm.to_mesh(me); bm.free()
        for x in used: me.materials.append(material(x))
        me.set_sharp_from_angle(angle=radians(ang)); o = bpy.data.objects.new(s.name, me); bpy.context.scene.collection.objects.link(o)
        if weight:
            m = o.modifiers.new('w', 'WEIGHTED_NORMAL'); m.keep_sharp = True; m.weight = 60
            dg = bpy.context.evaluated_depsgraph_get(); n = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg); o.modifiers.clear(); o.data = n; n.name = s.name
        me = o.data; me.color_attributes.active_color_index = 0; me.color_attributes.render_color_index = 0; me.calc_loop_triangles()
        o['tris'] = len(me.loop_triangles); return o

def material(n):
    m = bpy.data.materials.get(n)
    if m: return m
    m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = hexc(SLOTS[n]); b.inputs['Roughness'].default_value = .25 if n in ('metal', 'glass', 'gold') else .45
    b.inputs['Metallic'].default_value = .8 if n in ('metal', 'gold') else 0; m.diffuse_color = hexc(SLOTS[n])
    if n == 'glow': b.inputs['Emission Color'].default_value = hexc(SLOTS[n]); b.inputs['Emission Strength'].default_value = 1
    return m

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def export(path, objs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_yup=True, export_apply=False, export_normals=True, export_tangents=False, export_texcoords=False,
        export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True, export_materials='EXPORT', export_animations=False, export_cameras=False, export_lights=False)

def sheet(path, objs, cols=8, cell=(2.0, 2.3), view=(-18, 12), res=2200, y0=.95):
    """contact sheet with EEVEE; view = (pitch, yaw) in degrees"""
    sc = bpy.context.scene; ex = [o.hide_render for o in objs]; rows = -(-len(objs) // cols); old = [o.matrix_world.copy() for o in objs]
    for i, o in enumerate(objs):
        o.hide_render = False; o.matrix_world = Matrix.Translation(((i % cols - (cols - 1) / 2) * cell[0], 0, ((rows - 1) / 2 - i // cols) * cell[1])) @ Matrix.Rotation(radians(-view[0]), 4, 'X') @ Matrix.Rotation(radians(view[1]), 4, 'Z') @ Matrix.Translation((0, 0, -y0))
    cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); sc.collection.objects.link(cam); cam.data.type = 'ORTHO'; w, h = cols * cell[0], rows * cell[1]; cam.data.ortho_scale = max(w, h); cam.location = (0, -20, 0); cam.rotation_euler = (pi / 2, 0, 0); sc.camera = cam
    L = []
    for e, r in ((3.0, (50, 10, -35)), (1.0, (60, 0, 60))): l = bpy.data.objects.new('l', bpy.data.lights.new('l', 'SUN')); l.data.energy = e; l.data.angle = .2; l.rotation_euler = [radians(x) for x in r]; sc.collection.objects.link(l); L.append(l)
    wo = bpy.data.worlds.get('w') or bpy.data.worlds.new('w'); sc.world = wo; wo.use_nodes = True
    bg = wo.node_tree.nodes.get('Background') or wo.node_tree.nodes.new('ShaderNodeBackground'); bg.inputs[0].default_value = (.62, .55, .45, 1); bg.inputs[1].default_value = .75
    sc.render.engine = 'BLENDER_EEVEE' if 'BLENDER_EEVEE' in [i.identifier for i in bpy.types.RenderSettings.bl_rna.properties['engine'].enum_items] else 'BLENDER_EEVEE_NEXT'
    sc.view_settings.view_transform = 'Standard'; sc.render.resolution_x = res; sc.render.resolution_y = int(res * h / w); sc.render.image_settings.file_format = 'JPEG'; sc.render.filepath = path; bpy.ops.render.render(write_still=True)
    for l in L + [cam]: bpy.data.objects.remove(l)
    for o, h, m in zip(objs, ex, old): o.matrix_world = m; o.hide_render = True

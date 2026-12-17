# Tombe de Philibert Aspairt (portier du Val-de-Grace, perdu dans les carrieres le 3 novembre 1793)
# stele en calcaire avec l'inscription gravee + vieille lanterne rouillee
import bpy, bmesh, math, random
from mathutils import Vector, Matrix
from coc_kit import Piece, UVSCALE
from coc_lobby import cone, m_plain
from coc_lobby2 import imperfect, _smooth_all, rbox

LINES = [
    "A LA MÉMOIRE",
    "DE PHILIBERT ASPAIRT",
    "PERDU DANS CETTE CARRIÈRE",
    "LE III NOVEMBRE MDCCXCIII",
    "RETROUVÉ ONZE ANS APRÈS",
    "ET INHUMÉ EN LA MÊME PLACE",
    "LE XXVI AVRIL MDCCCIV",
]

def mats():
    M = {}
    M["rock"] = bpy.data.materials["PM_Limestone"]; UVSCALE["PM_Limestone"] = (4, 4)
    M["grime"] = m_plain("PM_GrooveGrime", (0.07, 0.055, 0.04), 0.95, 0, 0.03)
    M["rust"] = m_plain("PM_Rust", (0.25, 0.12, 0.06), 0.9, 25, 0.1)
    M["tin"] = m_plain("PM_OldTin", (0.22, 0.2, 0.17), 0.55, 30, 0.08)
    M["soot"] = m_plain("PM_Soot", (0.03, 0.028, 0.025), 0.9, 0, 0.02)
    return M

def _text(body, size, extr, y, z, M=None):
    bpy.ops.object.text_add(location=(0, 0, 0))
    tx = bpy.context.active_object; tx.data.body = body
    try: tx.data.font = bpy.data.fonts.load("C:/Windows/Fonts/times.ttf", check_existing=True)
    except Exception: pass
    tx.data.align_x = "CENTER"; tx.data.align_y = "CENTER"; tx.data.size = size; tx.data.extrude = extr
    tx.rotation_euler = (math.radians(90), 0, 0)
    bpy.ops.object.convert(target="MESH")
    t = bpy.context.active_object
    bpy.ops.object.transform_apply(scale=True, rotation=True, location=False)
    t.location = (0, y, z)
    bpy.ops.object.transform_apply(location=True)
    return t

def stele(M, name="P_AspairtStele", engrave=True):
    random.seed(11)
    P = Piece(name, M)
    rbox(P, (0, 0.36, 0.3), (1.45, 0.36, 0.3), 0.05, "rock", cuts=(14, 5, 4))           # socle
    rbox(P, (0, 0.25, 2.13), (1.2, 0.16, 1.55), 0.035, "rock", cuts=(16, 3, 20))         # table de pierre
    rbox(P, (0, 0.26, 3.75), (1.32, 0.22, 0.09), 0.03, "rock", cuts=(14, 3, 2))          # corniche
    ob = P.finish()
    if not engrave:
        imperfect(ob, 0.012, 0.5, seed=3.0); _chips(ob); return ob
    front = 0.09
    zs = [3.2 - i * 0.36 for i in range(len(LINES))]
    cuts = []
    for ln, z in zip(LINES, zs):
        sz = 0.2 if ln.startswith("DE PHILIBERT") else 0.155
        t = _text(ln, sz, 0.025, front, z)
        if t.dimensions.x > 2.15:
            s = 2.15 / t.dimensions.x; t.scale = (s, 1, s)
            bpy.context.view_layer.objects.active = t; bpy.ops.object.transform_apply(scale=True)
        cuts.append(t)
    # toutes les lettres d'un coup : une seule operation booleenne
    bpy.ops.object.select_all(action="DESELECT")
    for t in cuts: t.select_set(True)
    bpy.context.view_layer.objects.active = cuts[0]; bpy.ops.object.join()
    cut = bpy.context.active_object
    md = ob.modifiers.new("Engrave", "BOOLEAN"); md.object = cut; md.operation = "DIFFERENCE"; md.solver = "EXACT"
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg)); ob.modifiers.clear(); old = ob.data; ob.data = me; bpy.data.meshes.remove(old)
    # fond des lettres encrasse (plus sombre que la pierre) : un fin calque au fond de la gravure
    for v in cut.data.vertices: v.co.y = 0.11 + (v.co.y - front) * 0.08
    cut.data.materials.clear(); cut.data.materials.append(M["grime"])
    bpy.ops.object.select_all(action="DESELECT")
    cut.select_set(True); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.join()
    ob = bpy.context.active_object; ob.name = name
    imperfect(ob, 0.012, 0.5, seed=3.0); _chips(ob)
    return ob

def _chips(ob):
    # coin casse en haut a droite + eclat sur le socle
    for v in ob.data.vertices:
        c = v.co
        if c.x > 0.95 and c.z > 3.55: c.z -= (c.x - 0.95) * 0.6
        if c.x < -1.25 and c.z < 0.25 and c.y < 0.2: c.y += (-(c.x) - 1.25) * 0.5

def lantern(M, name="P_AspairtLantern"):
    random.seed(12)
    P = Piece(name, M)
    P.cyl((0, 0, 0), (0, 0, 0.06), 0.26, "tin", 20)                                       # fond
    P.cyl((0, 0, 0.06), (0, 0, 0.1), 0.06, "soot", 10)                                   # bobeche noircie
    for k in range(4):                                                                     # montants
        a = k * math.pi / 2 + 0.4
        P.cyl((math.cos(a) * 0.24, math.sin(a) * 0.24, 0.05), (math.cos(a) * 0.23, math.sin(a) * 0.23, 0.68), 0.018, "rust", 8)
    for z in (0.08, 0.66):
        bm = bmesh.new(); bmesh.ops.create_circle(bm, cap_ends=False, segments=24, radius=0.245)
        r = bmesh.ops.extrude_edge_only(bm, edges=bm.edges[:]); 
        for v in [e for e in r["geom"] if isinstance(e, bmesh.types.BMVert)]: v.co.z += 0.04
        bm.transform(Matrix.Translation((0, 0, z)))
        for f in bm.faces: pass
        tmp = bpy.data.meshes.new("tmp"); bm.to_mesh(tmp); bm.free(); P.bm.from_mesh(tmp); bpy.data.meshes.remove(tmp)
    cone(P, (0, 0, 0.7), (0, 0, 0.92), 0.27, 0.07, "tin", 20)                              # chapeau
    P.cyl((0, 0, 0.92), (0, 0, 0.98), 0.075, "rust", 12)
    for k in range(10):                                                                    # anse
        a0, a1 = k / 10 * math.pi, (k + 1) / 10 * math.pi
        P.cyl((math.cos(a0) * 0.16, 0, 0.98 + math.sin(a0) * 0.16), (math.cos(a1) * 0.16, 0, 0.98 + math.sin(a1) * 0.16), 0.012, "rust", 6)
    ob = P.finish(); imperfect(ob, 0.008, 3.0, seed=5.0); _smooth_all(ob)
    return ob

def build():
    M = mats()
    for o in list(bpy.data.objects):
        if o.name.startswith("P_Aspairt"): bpy.data.objects.remove(o, do_unlink=True)
    s = stele(M, "P_AspairtStele_hi")
    lo = stele(M, "P_AspairtStele", engrave=False)
    lo.data.materials.clear(); lo.data.materials.append(M["rock"])
    l = lantern(M)
    l.location = (2.2, 0, 0)
    return s, lo, l

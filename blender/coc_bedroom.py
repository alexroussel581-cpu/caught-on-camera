# Intro de l'episode 1 : chambre d'ado, Paris 14e, nuit du 3 novembre 1998
# bureau, ecran cathodique, telephone portable a clapet-brique, camescope, radio-reveil, fenetre sous la pluie
# reperes (CAM_*, SCR_*, LGT_*) exportes en petits cubes : le script Roblox les lit puis les cache
import bpy, bmesh, math, random
from mathutils import Vector, Matrix
from coc_kit import Piece, UVSCALE
from coc_lobby import cone, m_plain, m_wood, m_fabric
from coc_lobby2 import imperfect, _smooth_all, rbox, m_oak, curtain_panel, tube

def mats():
    M = {}
    M["wall"] = m_fabric("BR_Wallpaper", (0.62, 0.55, 0.42), (0.55, 0.47, 0.35), 0.9, 60.0)
    M["ceil"] = m_plain("BR_Ceiling", (0.72, 0.7, 0.64), 0.9, 6, 0.03)
    M["floor"] = m_oak("BR_Parquet", 1.15)
    M["desk"] = m_oak("BR_DeskOak", 0.8)
    M["paint"] = m_plain("BR_WhitePaint", (0.8, 0.78, 0.72), 0.5, 20, 0.04)
    M["beige"] = m_plain("BR_BeigePlastic", (0.74, 0.7, 0.6), 0.45, 30, 0.03)
    M["dark"] = m_plain("BR_DarkPlastic", (0.045, 0.045, 0.05), 0.38, 40, 0.01)
    M["rubber"] = m_plain("BR_Rubber", (0.06, 0.06, 0.06), 0.85, 50, 0.01)
    M["key"] = m_plain("BR_KeyGrey", (0.32, 0.33, 0.35), 0.5, 0, 0.02)
    M["metal"] = m_plain("BR_LampEnamel", (0.07, 0.16, 0.1), 0.35, 25, 0.02)
    M["chrome"] = m_plain("BR_Chrome", (0.6, 0.6, 0.6), 0.2, 0, 0.02)
    M["mug"] = m_plain("BR_MugRed", (0.42, 0.06, 0.05), 0.3, 0, 0.03)
    M["paper"] = m_plain("BR_Paper", (0.82, 0.8, 0.74), 0.8, 30, 0.04)
    M["cork"] = m_plain("BR_Cork", (0.48, 0.34, 0.2), 0.9, 80, 0.08)
    M["cd"] = m_plain("BR_CDCase", (0.25, 0.27, 0.3), 0.2, 0, 0.05)
    M["curtain"] = m_fabric("BR_Curtain", (0.22, 0.25, 0.3), (0.17, 0.19, 0.23), 0.9, 80.0)
    M["glass"] = bpy.data.materials.get("M_Glass") or m_plain("M_Glass", (0.6, 0.65, 0.7), 0.05, 0, 0.0)
    M["marker"] = m_plain("BR_Marker", (1, 0, 1), 0.5, 0, 0)
    for k in ("wall", "ceil", "floor", "desk", "paint", "curtain", "cork"):
        UVSCALE[M[k].name] = (8, 8)
    return M

def fin(P, amp=0.006, fq=2.0, smooth=True):
    ob = P.finish(); imperfect(ob, amp, fq, seed=random.random() * 10)
    if smooth: _smooth_all(ob)
    return ob

# ---------------------------------------------------------------- piece
def room(M):
    P = Piece("BR_Room", M)
    P.box(-6, 6, -6, 4.6, -0.2, 0, "floor")
    P.box(-6, 6, -6, 4.6, 9.0, 9.2, "ceil")
    # mur du bureau avec l'ouverture de la fenetre (x 2.8..5.6, z 3.6..8.2)
    for x0, x1, z0, z1 in [(-6, 2.8, 0, 9), (5.6, 6, 0, 9), (2.8, 5.6, 0, 3.6), (2.8, 5.6, 8.2, 9)]:
        P.box(x0, x1, 4.3, 4.6, z0, z1, "wall")
    P.box(-6.3, -6, -6, 4.6, 0, 9, "wall"); P.box(6, 6.3, -6, 4.6, 0, 9, "wall")
    P.box(-6, 6, -6.3, -6, 0, 9, "wall")
    # plinthes
    P.box(-6, 6, 4.2, 4.3, 0, 0.35, "paint"); P.box(-6, -5.9, -6, 4.3, 0, 0.35, "paint"); P.box(5.9, 6, -6, 4.3, 0, 0.35, "paint")
    return fin(P, 0.01, 0.4, smooth=False)

def window(M):
    P = Piece("BR_Window", M)
    # dormant + battants a la francaise, une petite traverse
    for (a, b, c, d) in [(2.8, 5.6, 3.6, 3.85), (2.8, 5.6, 7.95, 8.2), (2.8, 3.05, 3.6, 8.2), (5.35, 5.6, 3.6, 8.2), (4.13, 4.27, 3.85, 7.95), (3.05, 5.35, 6.3, 6.4)]:
        rbox(P, ((a + b) / 2, 4.45, (c + d) / 2), ((b - a) / 2, 0.12, (d - c) / 2), 0.02, "paint", cuts=(4, 2, 6))
    rbox(P, (4.2, 4.15, 3.55), (1.55, 0.3, 0.07), 0.02, "paint", cuts=(8, 3, 2))   # appui
    P.box(3.05, 5.35, 4.44, 4.46, 3.85, 7.95, "glass")
    # espagnolette
    P.cyl((4.2, 4.3, 4.6), (4.2, 4.3, 7.6), 0.025, "chrome", 8)
    rbox(P, (4.2, 4.27, 5.7), (0.03, 0.05, 0.22), 0.01, "chrome", cuts=(2, 2, 3))
    ob = fin(P, 0.004, 1.5)
    C = Piece("BR_Curtains", M)
    curtain_panel(C, 2.1, 3.0, 0.4, 8.9, 4.05, "curtain", folds=5, depth=0.16, seed=1.0)
    curtain_panel(C, 5.4, 6.0, 0.4, 8.9, 4.05, "curtain", folds=4, depth=0.14, seed=2.0)
    C.cyl((1.9, 4.08, 8.95), (6.0, 4.08, 8.95), 0.04, "chrome", 10)
    c = fin(C, 0.01, 1.0)
    return ob, c

def desk(M):
    random.seed(21)
    P = Piece("BR_Desk", M)
    rbox(P, (0, 3.22, 2.68), (2.25, 1.05, 0.07), 0.02, "desk", cuts=(16, 8, 2))
    rbox(P, (-2.1, 3.22, 1.31), (0.07, 1.0, 1.31), 0.015, "desk", cuts=(2, 8, 10))
    # caisson a tiroirs a droite
    rbox(P, (1.45, 3.22, 1.31), (0.7, 1.0, 1.31), 0.015, "desk", cuts=(6, 8, 10))
    for z in (2.1, 1.25, 0.4):
        rbox(P, (1.45, 2.2, z), (0.64, 0.03, 0.38), 0.012, "desk", cuts=(6, 2, 4))
        P.cyl((1.25, 2.14, z + 0.1), (1.65, 2.14, z + 0.1), 0.025, "chrome", 8)
    P.box(-2.05, 0.75, 4.12, 4.2, 0.3, 2.6, "desk")   # fond
    return fin(P, 0.004, 1.2)

def crt(M):
    P = Piece("BR_CRT", M)
    cx, cy = -0.55, 3.45
    rbox(P, (cx, cy - 0.55, 3.62), (0.74, 0.12, 0.66), 0.05, "beige", cuts=(10, 2, 10))     # facade
    # coque arriere en tronc de pyramide
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        if v.co.y > 0: v.co.x *= 0.62; v.co.z *= 0.6; v.co.z += 0.05
    bm.transform(Matrix.Translation((cx, cy + 0.05, 3.62)) @ Matrix.Diagonal((1.42, 1.1, 1.26, 1)))
    idx = P.mi("beige")
    for f in bm.faces: f.material_index = idx
    tmp = bpy.data.meshes.new("t"); bm.to_mesh(tmp); bm.free(); P.bm.from_mesh(tmp); bpy.data.meshes.remove(tmp)
    rbox(P, (cx, cy - 0.66, 3.66), (0.56, 0.02, 0.43), 0.03, "dark", cuts=(8, 2, 8))          # cadre noir de la dalle
    rbox(P, (cx, cy - 0.2, 2.82), (0.45, 0.4, 0.05), 0.03, "beige", cuts=(6, 6, 2))           # pied
    P.cyl((cx + 0.55, cy - 0.68, 3.05), (cx + 0.55, cy - 0.7, 3.05), 0.035, "beige", 10)       # bouton
    P.cyl((cx + 0.44, cy - 0.672, 3.05), (cx + 0.44, cy - 0.676, 3.05), 0.012, "key", 8)      # voyant
    ob = fin(P, 0.003, 2.0)
    # clavier
    K = Piece("BR_Keyboard", M)
    rbox(K, (cx, 2.45, 2.81), (0.82, 0.25, 0.05), 0.02, "beige", cuts=(12, 4, 2))
    for r in range(5):
        for k in range(15 - (r == 4) * 7):
            x = cx - 0.74 + k * 0.105 + r * 0.02
            w = 0.085 if not (r == 4 and k == 3) else 0.55
            if r == 4 and k > 3: x += 0.47
            rbox(K, (x + w / 2 - 0.04, 2.3 + r * 0.075, 2.875), (w / 2, 0.032, 0.02), 0.008, "beige", cuts=(2, 2, 1))
    k = fin(K, 0.002, 4.0)
    # souris + cable
    S = Piece("BR_Mouse", M)
    rbox(S, (0.55, 2.55, 2.8), (0.09, 0.15, 0.045), 0.04, "beige", cuts=(4, 6, 3))
    tube(S, [(0.55, 2.7, 2.78), (0.5, 3.0, 2.76), (0.2, 3.6, 2.76), (-0.2, 4.1, 2.76)], 0.012, "beige", 6)
    s = fin(S, 0.002, 4.0)
    return ob, k, s

def phone(M):
    """portable de 1998 : brique gris anthracite, ecran LCD vert, clavier en caoutchouc, petite antenne"""
    P = Piece("BR_Phone", M)
    L, W, T = 0.47, 0.17, 0.08
    rbox(P, (0, 0, T / 2), (W / 2, L / 2, T / 2), 0.03, "dark", cuts=(4, 10, 3))
    rbox(P, (0, 0.085, T + 0.002), (0.06, 0.055, 0.004), 0.006, "key", cuts=(4, 4, 1))          # entourage ecran
    rbox(P, (0, -0.02, T + 0.004), (0.04, 0.012, 0.006), 0.008, "key", cuts=(3, 2, 1))           # touche menu
    for r in range(4):
        for c in range(3):
            rbox(P, ((c - 1) * 0.045, -0.075 - r * 0.033, T + 0.004), (0.017, 0.011, 0.006), 0.007, "rubber", cuts=(2, 2, 1))
    P.cyl((0.055, L / 2 - 0.02, T * 0.6), (0.055, L / 2 + 0.05, T * 0.6), 0.012, "dark", 8)  # antenne
    ob = fin(P, 0.001, 8.0)
    S = Piece("SCR_PHONE", M); S.box(-0.052, 0.052, 0.04, 0.13, T + 0.0065, T + 0.0075, "marker"); sc = S.finish()
    for o in (ob, sc): o.location = (0.95, 2.55, 2.75); o.rotation_euler = (0, 0, math.radians(-14))
    return ob, sc

def camcorder(M):
    P = Piece("BR_Camcorder", M)
    rbox(P, (0, 0, 0.32), (0.22, 0.48, 0.3), 0.06, "dark", cuts=(4, 8, 6))          # corps
    P.cyl((0, -0.46, 0.38), (0, -0.62, 0.38), 0.17, "dark", 20)                     # objectif
    P.cyl((0, -0.62, 0.38), (0, -0.64, 0.38), 0.15, "glass", 20)
    rbox(P, (0, 0.42, 0.68), (0.08, 0.2, 0.07), 0.03, "dark", cuts=(2, 4, 2))       # viseur
    rbox(P, (0.24, 0.05, 0.38), (0.03, 0.3, 0.2), 0.03, "rubber", cuts=(2, 4, 3))   # sangle
    P.cyl((-0.23, -0.2, 0.42), (-0.235, -0.2, 0.42), 0.03, "metal", 8)
    ob = fin(P, 0.002, 3.0)
    ob.location = (1.55, 3.55, 2.75); ob.rotation_euler = (0, 0, math.radians(28))
    return ob

def clock(M):
    P = Piece("BR_Clock", M)
    rbox(P, (0, 0, 0.2), (0.38, 0.18, 0.2), 0.04, "dark", cuts=(6, 3, 3))
    rbox(P, (0, -0.18, 0.22), (0.27, 0.01, 0.1), 0.01, "glass", cuts=(4, 1, 2))
    for i in range(3): P.cyl((-0.2 + i * 0.12, 0.02, 0.4), (-0.2 + i * 0.12, 0.02, 0.43), 0.035, "key", 8)
    ob = fin(P, 0.002, 4.0); ob.location = (-1.75, 3.85, 2.75); ob.rotation_euler = (0, 0, math.radians(12))
    return ob

def lamp(M):
    P = Piece("BR_Lamp", M)
    P.cyl((0, 0, 0), (0, 0, 0.07), 0.3, "metal", 20)
    a = Vector((0, 0, 0.07)); b = Vector((0.1, -0.3, 1.6)); c = Vector((-0.4, -0.95, 1.85))
    for p, q in ((a, b), (b, c)):
        for s in (-0.03, 0.03): P.cyl(p + Vector((s, 0, 0)), q + Vector((s, 0, 0)), 0.018, "metal", 8)
    P.cyl(b + Vector((-0.06, 0, 0)), b + Vector((0.06, 0, 0)), 0.04, "chrome", 8)
    cone(P, c + Vector((0, 0, 0.02)), c + Vector((-0.12, -0.18, -0.32)), 0.09, 0.27, "metal", 24, caps=False)
    ob = fin(P, 0.002, 3.0); ob.location = (1.95, 3.95, 2.75)
    return ob

def clutter(M):
    random.seed(33)
    P = Piece("BR_Clutter", M)
    P.cyl((0.25, 3.7, 2.75), (0.25, 3.7, 3.08), 0.12, "mug", 18)                       # mug
    P.cyl((0.37, 3.7, 2.85), (0.37, 3.7, 3.0), 0.03, "mug", 8)
    for i in range(6):                                                               # boitiers de CD
        rbox(P, (-1.85 + random.uniform(-0.02, 0.02), 3.0, 2.76 + i * 0.04), (0.25, 0.25, 0.018), 0.005, "cd", cuts=(2, 2, 1),
             rot=Matrix.Rotation(random.uniform(-0.2, 0.2), 4, "Z"))
    for i in range(5):                                                               # feuilles en vrac
        x, y = random.uniform(-0.3, 0.6), random.uniform(2.6, 3.0)
        P.box(x - 0.3, x + 0.3, y - 0.42, y + 0.42, 2.752 + i * 0.002, 2.754 + i * 0.002, "paper", rot=None)
    # tableau en liege + papiers punaises
    rbox(P, (-3.6, 4.25, 5.6), (1.4, 0.04, 1.0), 0.02, "cork", cuts=(8, 1, 6))
    for i in range(7):
        x, z = random.uniform(-4.7, -2.5), random.uniform(4.9, 6.4)
        P.box(x - 0.3, x + 0.3, 4.19, 4.2, z - 0.4, z + 0.4, "paper", rot=None)
    return fin(P, 0.003, 2.0)

def markers(M):
    """reperes : cameras (position + cible), ecrans, lumieres"""
    out = []
    def mk(name, p, s=(0.05, 0.05, 0.05)):
        P = Piece(name, M); P.box(p[0] - s[0], p[0] + s[0], p[1] - s[1], p[1] + s[1], p[2] - s[2], p[2] + s[2], "marker")
        out.append(P.finish())
    mk("CAM_A", (0.35, -0.3, 4.7)); mk("CAM_A_T", (0.1, 3.6, 3.3))
    mk("CAM_B", (0.92, 2.05, 3.55)); mk("CAM_B_T", (0.95, 2.57, 2.78))
    mk("CAM_C", (0.7, 1.6, 4.0)); mk("CAM_C_T", (1.55, 3.55, 3.05))
    mk("CAM_D", (2.2, 1.2, 5.0)); mk("CAM_D_T", (4.2, 6.0, 5.6))
    mk("SCR_CRT", (-0.55, 2.775, 3.66), (0.54, 0.005, 0.41))
    mk("SCR_CLOCK", (-1.75 + 0.18 * math.sin(math.radians(12)), 3.85 - 0.19, 2.97), (0.25, 0.005, 0.085))
    mk("LGT_LAMP", (1.5, 2.85, 4.2)); mk("LGT_STREET", (4.2, 9.0, 8.0))
    return out

def build():
    for o in list(bpy.data.objects):
        if o.name.startswith(("BR_", "CAM_", "SCR_", "LGT_")): bpy.data.objects.remove(o, do_unlink=True)
    M = mats()
    objs = [room(M), *window(M), desk(M), *crt(M), *phone(M), camcorder(M), clock(M), lamp(M), clutter(M)]
    return objs, markers(M)

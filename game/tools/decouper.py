"""Prépare une voiture fabriquée par Higgsfield (GLB) pour le jeu.
   python3 decouper.py citadine
Tourne le nez vers +Z, pose les roues au sol, sépare la roue et la galerie de la
carrosserie, bouche les trous et marque dans la texture ce qui se repeint."""
import sys, os, numpy as np, trimesh
from PIL import Image, ImageDraw
from scipy import ndimage as nd
from collections import defaultdict

# roues : (x, y du centre, rayon de découpe, début de la roue depuis l'axe de la voiture), avant puis arrière
CARS = {
    'citadine': dict(length=2.5, wheels=[(-0.45, -0.441, 0.252, 0.375), (0.474, -0.441, 0.252, 0.375)], rack=True, erase=[(0.86, -0.20, 0, 0.12, 0.11, 0.14)]),
    'buggy': dict(length=2.6, wheels=[(-0.573, -0.310, 0.314, 0.415), (0.5685, -0.310, 0.319, 0.43)]),
    'muscle': dict(length=2.8, wheels=[(-0.41, -0.249, 0.2055, 0.30), (0.5345, -0.171, 0.287, 0.295)], rear=True),
    'kart': dict(length=2.6, wheels=[(-0.4255, -0.203, 0.222, 0.36), (0.518, -0.189, 0.235, 0.33)]),
    # modèles déjà en pièces détachées : roues (x, y du centre, rayon), et une pièce à part (boîte min, max)
    'glaces': dict(length=2.5, split=True, sat=0.25, wheels=[(-0.2015, -0.361, 0.125, 0.16), (0.2175, -0.361, 0.125, 0.16)], pivot=(0, 1.7, -0.1), piece=('cornet', (-0.3, 0.1, -0.2), (0.35, 0.5, 0.2))),
    'police': dict(length=2.6, split=True, wheels=[(-0.216, -0.165, 0.12, 0.125), (0.2325, -0.165, 0.12, 0.125)], piece=('gyrophare', (0.0, 0.231, -0.13), (0.11, 0.28, 0.13))),
}
name = sys.argv[1]; C = CARS[name]
here = os.path.dirname(os.path.abspath(__file__)); out = f'{here}/../assets/cars/{name}'
g = list(trimesh.load(f'{here}/../modeles/{name}.glb').geometry.values())[0]
img = np.asarray(g.visual.material.baseColorTexture.convert('RGB')).copy(); T = img.shape[0]
V, F, UV, N = np.array(g.vertices), np.array(g.faces), np.array(g.visual.uv), np.array(g.vertex_normals)
px = lambda uv: img[np.clip(((1 - uv[..., 1]) * T).astype(int), 0, T - 1), np.clip((uv[..., 0] * T).astype(int), 0, T - 1)].astype(float)
cen = V[F].mean(1); col = px(UV[F].mean(1)); sat = (col.max(1) - col.min(1)) / np.maximum(col.max(1), 1)

# --- retouches : taches inventées par la génération, recouvertes avec la peinture
for box in C.get('erase', []):
    m = (np.abs(cen - np.array(box[:3])) < np.array(box[3:])).all(1); d = np.zeros((T, T), bool)
    pic = Image.new('L', (T, T)); dr = ImageDraw.Draw(pic)
    for t in F[m]: dr.polygon([(u * T, (1 - v) * T) for u, v in UV[t]], fill=255)
    d = np.asarray(pic) > 0; bad = nd.binary_dilation((img.max(2) < 175) | (img.max(2).astype(int) - img.min(2) < 110), iterations=4) & nd.binary_dilation(d, iterations=2)
    img[bad] = np.median(img[d & ~bad], 0)
    print('retouche', m.sum(), 'faces', bad.sum(), 'pixels')
# --- arrière de la muscle car, brouillé par la génération : redessiné d'après la fiche
if C.get('rear'):
    fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-9)
    for t in F[(fn[:, 0] > 0.3) & (cen[:, 0] > 0.72) & (cen[:, 1] > -0.1) & (np.abs(cen[:, 2]) < 0.47)]:
        q = np.c_[UV[t][:, 0], 1 - UV[t][:, 1]] * T; lo = np.floor(q.min(0) - 2).astype(int).clip(0); hi = np.ceil(q.max(0) + 2).astype(int).clip(None, T - 1)
        X, Y = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1)); D = np.array([q[1] - q[0], q[2] - q[0]]).T
        if abs(np.linalg.det(D)) < 1e-9: continue
        ab = np.linalg.solve(D, np.stack([X.ravel() + .5 - q[0, 0], Y.ravel() + .5 - q[0, 1]])).T; bc = np.c_[1 - ab.sum(1), ab]
        size = np.sqrt(abs(np.linalg.det(D))); ok = (bc > -1.5 / max(size, 1)).all(1)
        p = bc[ok] @ V[t]; z, y = np.abs(p[:, 2]), p[:, 1]
        c = np.tile([88., 28, 128], (len(p), 1))                                 # violet
        c[(z > 0.033) & (z < 0.148)] = 243                                       # bandes blanches
        c[(y > 0.150) & (y < 0.262) & (z < 0.262)] = 22                          # panneau noir
        lamp = (y > 0.146) & (y < 0.264) & (z > 0.272) & (z < 0.392)
        c[lamp] = [214, 36, 22]; c[lamp & (np.abs(y - 0.205) < 0.034) & (np.abs(z - 0.332) < 0.038)] = [255, 150, 70]
        chrome = (y > -0.042) & (y < 0.117); c[chrome] = 196; c[chrome & (np.abs(y - 0.035) < 0.012) & (z < 0.34)] = 120
        c[(y > -0.01) & (y < 0.08) & (z < 0.085)] = 240                          # plaque
        img[Y.ravel()[ok], X.ravel()[ok]] = c
col = px(UV[F].mean(1)); sat = (col.max(1) - col.min(1)) / np.maximum(col.max(1), 1)

# --- morceaux
part = np.zeros(len(F), int)                                   # 0 carrosserie, 1..4 roues, 5 galerie
for i, (x, y, cut, inner) in enumerate(C['wheels']):
    r = np.hypot(cen[:, 0] - x, cen[:, 1] - y)
    for j, s in enumerate((-1, 1)): part[(r < cut) & (cen[:, 2] * s > inner)] = 1 + i * 2 + j
_, pid = np.unique(V.round(5), axis=0, return_inverse=True); pid = pid.ravel(); PF = pid[F]
def comps(sel):
    idx = np.nonzero(sel)[0]; return [idx[c] for c in trimesh.graph.connected_components(trimesh.Trimesh(np.zeros((pid.max() + 1, 3)), PF[idx], process=False).face_adjacency, nodes=np.arange(len(idx)))]
if C.get('split'):
    part[:] = 0
    for c in comps(np.ones(len(F), bool)):
        P = V[F[c]].reshape(-1, 3); lo, hi = P.min(0), P.max(0)
        for i, (x, y, r, inner) in enumerate(C['wheels']):
            if np.hypot(*(np.abs((lo + hi)[:2] / 2 - (x, y)))) < r and (hi - lo)[:2].max() < 2 * r and lo[2] * hi[2] > 0 and min(abs(lo[2]), abs(hi[2])) > inner: part[c] = 1 + i * 2 + int(lo[2] > 0)
        if (lo > C['piece'][1]).all() and (hi < C['piece'][2]).all(): part[c] = 5
    print('pièces', np.bincount(part))
if C.get('rack'):
    wood = (cen[:, 1] > 0.42) & (np.abs(cen[:, 2]) < 0.36) & (np.abs(cen[:, 0]) < 0.42) & (sat < 0.62) & (col.max(1) > 75) & (col[:, 0] > col[:, 2] + 18)
    for c in comps(wood):
        if V[F[c]][..., 1].max() > 0.6: part[c] = 5
    # petits restes au-dessus du toit
    for c in comps(part == 0):
        if len(c) < 200 and cen[c][:, 1].min() > 0.45: part[c] = 5

def close(f, uv):
    """Bouche les trous laissés par la découpe avec un éventail d'une seule couleur."""
    e = defaultdict(int); own = {}
    for t in f:
        for a, b in ((0, 1), (1, 2), (2, 0)): e[(pid[t[a]], pid[t[b]])] += 1; own[(pid[t[a]], pid[t[b]])] = (t[a], t[b])
    nxt = {k: v for k, v in own.items() if (k[1], k[0]) not in e}
    chain = {a: (b, v) for (a, b), v in nxt.items()}; tris = []
    while chain:
        a0, (b, v) = chain.popitem(); loop = [v]; seen = 0
        while b != a0 and b in chain: b, v = chain.pop(b); loop.append(v)
        if len(loop) > 2: tris.append([V[l[1]] for l in loop])
    P, Tt = [], []
    for loop in tris:
        L = np.array(loop); c = L.mean(0)
        for i in range(len(L)): P += [L[(i + 1) % len(L)], L[i], c]
    P = np.array(P).reshape(-1, 3, 3); return P, np.tile(uv, (len(P), 3, 1))

k = C['length'] / (V[:, 0].max() - V[:, 0].min()); x0 = (V[:, 0].max() + V[:, 0].min()) / 2; low = V[:, 1].min()
place = lambda p: np.stack([p[..., 2], p[..., 1] - low, x0 - p[..., 0]], -1) * k   # nez en +Z
turn = lambda n: np.stack([n[..., 2], n[..., 1], -n[..., 0]], -1)

# couleur unie pour les bouchons : un point sombre et un point de peinture de la texture
def spot(target):
    uv = UV[F].mean(1); return uv[np.argmin(np.abs(px(uv) - target).sum(1))]
body = col[(sat > C.get('sat', 0.5)) & (col.max(1) > 70) & (part == 0)]; key = (body // 12).astype(int) @ [1, 100, 10000]
paint = np.median(body[key == np.bincount(key).argmax()], 0)      # la couleur la plus répandue
def save(path, sel, cap, centre=None):
    f = F[sel]; P = place(V[f]); n = turn(N[f]); uv = UV[f]
    if cap is not None:
        cp, cu = close(f, cap)
        if len(cp):
            cp = place(cp); cn = np.cross(cp[:, 1] - cp[:, 0], cp[:, 2] - cp[:, 0]); cn /= np.maximum(np.linalg.norm(cn, axis=1, keepdims=True), 1e-9)
            P = np.r_[P, cp]; uv = np.r_[uv, cu]; n = np.r_[n, np.repeat(cn[:, None], 3, 1)]
    if centre is not None: P = P - centre
    if centre is not None: r = np.abs(P.reshape(-1, 3)[:, 1:]); print('rayons y z', r.max(0).round(3), 'centre', centre.round(3))
    rows = np.c_[P.reshape(-1, 3), uv.reshape(-1, 2), n.reshape(-1, 3)].round(5)
    u, inv = np.unique(rows, axis=0, return_inverse=True); inv = inv.ravel().reshape(-1, 3) + 1
    with open(path, 'w') as o:
        for r in u: o.write('v %.5f %.5f %.5f\n' % tuple(r[:3]))
        for r in u: o.write('vt %.5f %.5f\n' % tuple(r[3:5]))
        for r in u: o.write('vn %.4f %.4f %.4f\n' % tuple(r[5:]))
        for t in inv: o.write('f ' + ' '.join(f'{i}/{i}/{i}' for i in t) + '\n')
    print(os.path.basename(path), len(inv), 'triangles', P.reshape(-1, 3).min(0).round(3), P.reshape(-1, 3).max(0).round(3))
dark = spot(np.array([18, 18, 20])); orange = spot(paint)
# deux passes : trous de roues sombres, trous du toit couleur peinture
if C.get('split'): dark = None
save(out + '.obj', part == 0, dark)
if C.get('piece'): save(f"{out}-{C['piece'][0]}.obj", part == 5, None, np.array(C.get('pivot', (0, 0, 0)), float))
if C.get('rack'): save(out + '-galerie.obj', part == 5, None)
for i, suffix in ((2, ''), (4, '-ar')):                          # une roue avant et une roue arrière, côté +X
    a = place(V[F[part == i]].reshape(-1, 3)); save(f'{out}-roue{suffix}.obj', part == i, dark, (a.min(0) + a.max(0)) / 2)
for i in range(1, 5):
    a = place(V[F[part == i]].reshape(-1, 3)); print('roue', i, ((a.min(0) + a.max(0)) / 2).round(3), 'taille', (a.max(0) - a.min(0)).round(3))

# --- zones à repeindre : la teinte d'origine
f = img / 255.; mx, mn = f.max(2), f.min(2); d = np.maximum(mx - mn, 1e-6)
def hue(c):
    mx, mn = c.max(-1), c.min(-1); d = np.maximum(mx - mn, 1e-6); r, g, b = c[..., 0], c[..., 1], c[..., 2]
    return np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) / 6
dh = np.abs((hue(f) - hue(paint / 255) + 0.5) % 1 - 0.5)
A = np.clip((0.045 - dh) / 0.015, 0, 1) * np.clip((d / np.maximum(mx, 1e-6) / (1 - paint.min() / paint.max()) - 0.62) / 0.17, 0, 1)
A = nd.gaussian_filter(nd.grey_closing(A, 3), 0.7)
# jamais tout à fait transparent : la compression efface la couleur des points transparents
Image.fromarray(np.dstack([img, (128 + A * 127).astype(np.uint8)])).save(out + '.png')
print('peinture', (paint / 255).round(3))

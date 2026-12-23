"""Prépare une voiture fabriquée par Higgsfield (GLB) pour le jeu.
   python3 decouper.py citadine
Tourne le nez vers +Z, pose les roues au sol, sépare la roue et la galerie de la
carrosserie, bouche les trous et marque dans la texture ce qui se repeint."""
import sys, os, numpy as np, trimesh
from PIL import Image, ImageDraw
from scipy import ndimage as nd
from collections import defaultdict

CARS = {'citadine': dict(length=2.5, wheels=[(-0.45, -0.441), (0.474, -0.441)], cut=0.252, inner=0.375, rack=True, erase=[(0.86, -0.20, 0, 0.12, 0.11, 0.14)])}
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
col = px(UV[F].mean(1)); sat = (col.max(1) - col.min(1)) / np.maximum(col.max(1), 1)

# --- morceaux
part = np.zeros(len(F), int)                                   # 0 carrosserie, 1..4 roues, 5 galerie
for i, (x, y) in enumerate(C['wheels']):
    r = np.hypot(cen[:, 0] - x, cen[:, 1] - y)
    for j, s in enumerate((-1, 1)): part[(r < C['cut']) & (cen[:, 2] * s > C['inner'])] = 1 + i * 2 + j
_, pid = np.unique(V.round(5), axis=0, return_inverse=True); pid = pid.ravel(); PF = pid[F]
def comps(sel):
    idx = np.nonzero(sel)[0]; return [idx[c] for c in trimesh.graph.connected_components(trimesh.Trimesh(np.zeros((pid.max() + 1, 3)), PF[idx], process=False).face_adjacency, nodes=np.arange(len(idx)))]
if C['rack']:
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
paint = np.median(col[(sat > 0.75) & (col[:, 0] > 180)], 0)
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
save(out + '.obj', part == 0, orange if not C['wheels'] else dark)
if C['rack']: save(out + '-galerie.obj', part == 5, None)
w = V[F[part == 2]].reshape(-1, 3); a = place(w); c = (a.min(0) + a.max(0)) / 2     # roue de référence : côté +X, avant
save(out + '-roue.obj', part == 2, dark, c)
for i in range(1, 5):
    a = place(V[F[part == i]].reshape(-1, 3)); print('roue', i, ((a.min(0) + a.max(0)) / 2).round(3), 'taille', (a.max(0) - a.min(0)).round(3))

# --- zones à repeindre : la teinte d'origine
f = img / 255.; mx, mn = f.max(2), f.min(2); d = np.maximum(mx - mn, 1e-6)
hue = np.where((mx == f[..., 0]), ((f[..., 1] - f[..., 2]) / d) / 6, 0.5); ph = ((paint[1] - paint[2]) / (paint[0] - paint[2])) / 6
A = np.clip((0.045 - np.abs(hue - ph)) / 0.015, 0, 1) * np.clip((d / np.maximum(mx, 1e-6) - 0.55) / 0.15, 0, 1)
A = nd.gaussian_filter(nd.grey_closing(A, 3), 0.7)
Image.fromarray(np.dstack([img, (A * 255).astype(np.uint8)])).save(out + '.png')
print('peinture', (paint / 255).round(3))

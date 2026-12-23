"""Sculpte une carrosserie à partir de vues de face, de dos et de côté.
   python3 sculpter.py vues/citadine ../assets/cars/citadine
La vue de côté donne le profil, celle de face la largeur ; les images sont
ensuite projetées sur la forme et cuites dans une texture. On ne calcule que la
moitié droite, le jeu fait le miroir."""
import sys, numpy as np
from PIL import Image
from scipy import ndimage as nd
from skimage import measure
import fast_simplification, xatlas, trimesh

src, dst = sys.argv[1:3]
TRIS, TEX, LONG = 7000, 1024, 2.5
load = lambda n: np.asarray(Image.open(f'{src}-{n}.jpg').convert('RGB').resize((720, 720), Image.LANCZOS)).astype(float) / 255
side, front, back = load('gauche'), load('face'), load('dos')

def shape(im):
    m = im.min(2) < 0.9
    m = nd.binary_fill_holes(nd.binary_opening(m, iterations=1))
    l, _ = nd.label(m); return l == 1 + np.argmax(np.bincount(l.ravel())[1:])

S = shape(side); ys, xs = np.nonzero(S)
x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max()
k = LONG / (x1 - x0)                                   # pixels -> unités du jeu
F = shape(front); fy = np.nonzero(F)[0]; fy0, fy1 = fy.min(), fy.max()
fc = np.nonzero(F)[1]; fcx = (fc.min() + fc.max()) / 2
# demi-largeur à chaque hauteur, sans les rétroviseurs
W = np.zeros(y1 + 1)
O = nd.binary_opening(F, np.ones((3, 75)))
for y in range(y0, y1 + 1):
    r = O[int(round(fy0 + (y - y0) / (y1 - y0) * (fy1 - fy0)))]
    c = np.nonzero(r)[0]; W[y] = (c.max() - c.min()) / 2 if len(c) else 0
mir = [y for y in range(y0, y1) if 0.24 < (y - y0) / (y1 - y0) < 0.55]
a, b = mir[0], mir[-1]; W[a:b] = np.interp(np.arange(a, b), [a, b], [W[a], W[b]])   # zone des rétroviseurs lissée
W[y0:] = nd.gaussian_filter1d(W[y0:], 5)

# profil plein (passages de roue bouchés) et passages de roue à part
full = S.copy()
for x in range(x0, x1 + 1):
    c = np.nonzero(S[:, x])[0]; full[c.min():y1 - 4, x] = True
arch = nd.binary_opening(full & ~S, iterations=3)
lab, n = nd.label(arch); sizes = np.bincount(lab.ravel())[1:]
wheels = []
for i in np.argsort(sizes)[::-1][:2] + 1:
    q = np.nonzero(lab == i); wheels.append(((q[1].min() + q[1].max()) / 2, q[0].min(), (q[1].max() - q[1].min()) / 2))
wheels.sort()

# demi-largeur en tout point du profil
H = np.zeros(S.shape); Y, X = np.nonzero(full)
sup = lambda t, e: (1 - (1 - np.clip(t, 0, 1)) ** e) ** (1 / e)
top = np.array([np.nonzero(full[:, x])[0].min() if full[:, x].any() else 0 for x in range(720)])
lft = np.array([np.nonzero(full[y])[0].min() if full[y].any() else 0 for y in range(720)])
rgt = np.array([np.nonzero(full[y])[0].max() if full[y].any() else 0 for y in range(720)])
ends = np.minimum(sup((X - lft[Y] + 1) / 120, 2.7), sup((rgt[Y] - X + 1) / 120, 2.7))
G = ends * sup((Y - top[X] + 1) / 75, 2.4) * sup((y1 - Y + 3) / 14, 2.0)
g = np.zeros(S.shape); g[Y, X] = G
m = g.max(1); H[Y, X] = W[Y] * G / np.maximum(m[Y], 1e-3)
H = nd.gaussian_filter(H, 1.0)

# volume : |x| < H, creusé sur les flancs aux passages de roue
st = 2.5
gz, gy = np.arange(x0 - 12, x1 + 13, st), np.arange(y0 - 12, y1 + 13, st)
gx = np.arange(0, W.max() + 14, st)
ZZ, YY = np.meshgrid(gz, gy, indexing='ij')
h = nd.map_coordinates(H, [YY, ZZ], order=1)
out = nd.distance_transform_edt(~full) - nd.distance_transform_edt(full)
o = nd.map_coordinates(out, [YY, ZZ], order=1)
vol = np.minimum(h[None] - gx[:, None, None], np.where(o > 0, -o, 1e3)[None])
ad = nd.distance_transform_edt(arch) - nd.distance_transform_edt(~arch)
# le bas du passage de roue est ouvert
av = nd.map_coordinates(ad, [np.minimum(YY, y1 - 9), ZZ], order=1)
inner = W.max() - 95
vol = np.minimum(vol, np.maximum(-av[None], inner - gx[:, None, None]))
vol = nd.gaussian_filter(vol, (3.0, 1.2, 1.2), mode='mirror')   # pas de pli au milieu
v, f, _, _ = measure.marching_cubes(vol, 0.0, spacing=(st, st, st))
v += [0, gz[0], gy[0]]                                  # (x, px côté, py côté)
v, f = fast_simplification.simplify(v.astype(np.float32), f.astype(np.int32), target_reduction=max(0, 1 - 26000 / len(f)))

def pos(v):                                              # repère du jeu : avant = +Z
    return np.stack([v[:, 0] * k, (wy - v[:, 2]) * k, ((x0 + x1) / 2 - v[:, 1]) * k], 1)
wy = wheels[0][1] + 2 * wheels[0][2] * 0.98              # sol

def views(v):
    t = (v[:, 2] - y0) / (y1 - y0) * (fy1 - fy0) + fy0
    samp = lambda im, a, b: np.stack([nd.map_coordinates(im[..., c], [a, b], order=1, mode='nearest') for c in range(im.shape[2])], 1)
    return samp(side, v[:, 2], v[:, 1]), samp(front, t, fcx - v[:, 0]), samp(back, t, fcx + v[:, 0])

def normals(p, f):
    t = trimesh.Trimesh(p, f, process=False); n = np.array(t.vertex_normals)
    e = np.abs(p[:, 0]) < 1e-3; n[e, 0] = 0; return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-6)

ORANGE = np.median(side[(side[..., 0] > .8) & (side[..., 2] < .25)], 0)

# zone à peindre dans chaque vue : la teinte d'origine, sauf phares et feux
def hue(c):
    mx, mn = c.max(-1), c.min(-1); d = np.maximum(mx - mn, 1e-6)
    return np.where(mx == c[..., 0], ((c[..., 1] - c[..., 2]) / d) % 6, 3) / 6, (mx - mn) / np.maximum(mx, 1e-6)
def paintmask(im, lamps):
    h, sat = hue(im); m = (h < hue(ORANGE)[0] + 0.022) & (im[..., 0] - im[..., 2] > 0.2) & (sat > 0.3)
    yy, xx = np.mgrid[:720, :720]
    for x, y, rx, ry, q in lamps: m &= abs((xx - x) / rx) ** q + abs((yy - y) / ry) ** q > 1
    return nd.gaussian_filter(m.astype(float), 0.8)
LAMPS = {'gauche': [(92, 418, 26, 49, 2), (656, 420, 25, 23, 4)], 'face': [(219, 421, 39, 50, 2), (501, 421, 39, 50, 2)], 'dos': [(360, 427, 169, 22, 6)]}
def clean(im, sil, name):
    # le fond blanc ne doit pas baver : on prolonge les couleurs du bord
    core = nd.binary_erosion(sil, iterations=4)
    i = nd.distance_transform_edt(~core, return_distances=False, return_indices=True)
    im4 = np.dstack([im, paintmask(im, LAMPS[name])]); return im4[i[0], i[1]]
side, front, back = clean(side, S, 'gauche'), clean(front, F, 'face'), clean(back, shape(back), 'dos')
O4 = np.r_[ORANGE, 1.0]
def color(v, n):
    s, a, b = views(v)
    ws = np.clip(np.abs(n[:, 0]), 0, 1) ** 5; wa = np.clip(n[:, 2], 0, 1) ** 4 * 1.6; wb = np.clip(-n[:, 2], 0, 1) ** 4 * 1.6
    # autour des phares et des feux, la vue de face ou de dos l'emporte sur le profil
    wa = wa * (1 + 12 * (v[:, 1] < x0 + 85)); wb = wb * (1 + 12 * (v[:, 1] > x1 - 45))
    up = np.clip(n[:, 1] - 0.8, 0, 1) * 8 * ((v[:, 2] - y0) < 0.06 * (y1 - y0))
    w = ws + wa + wb + up + 1e-4
    ws = ws + 1e-4
    c = (s * ws[:, None] + a * wa[:, None] + b * wb[:, None] + O4 * up[:, None]) / w[:, None]
    # intérieur des passages de roue et dessous : noir
    inside = nd.map_coordinates(ad, [np.minimum(v[:, 2], y1 - 9), v[:, 1]], order=1) > -4.0
    dark = (inside & (np.abs(n[:, 0]) < 0.75) | inside & (v[:, 0] < inner + 6)) | (n[:, 1] < -0.8) & (v[:, 2] > y1 - 25)
    return np.where(dark[:, None], np.array([0.05, 0.05, 0.06, 0.0]), c)

# petit relief lu dans les couleurs : arches et pare-chocs en avant, vitres en retrait
p = pos(v); n = normals(p, f); c = color(v, n)[:, :3]
sat = c.max(1) - c.min(1); cream = np.clip((c.min(1) - 0.45) / 0.15, 0, 1) * (sat < 0.35); glass = (c.max(1) < 0.42) & (c.max(1) > 0.09)
lift = cream * 0.035 - glass * 0.008
A = trimesh.Trimesh(p, f, process=False)
import scipy.sparse as sp
e = A.edges_unique; M = sp.coo_matrix((np.ones(len(e) * 2), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (len(p),) * 2).tocsr()
deg = np.maximum(np.asarray(M.sum(1)).ravel(), 1)
for _ in range(2): lift = 0.5 * lift + 0.5 * (M @ lift) / deg
edge = p[:, 0] < 1e-3
q = p + n * lift[:, None]; q[edge, 0] = 0
vv = np.stack([v[:, 0], v[:, 1], v[:, 2]], 1)

# allègement final en gardant, pour chaque sommet, sa position d'origine dans les vues
q2, f2 = fast_simplification.simplify(q.astype(np.float32), f.astype(np.int32), target_reduction=1 - TRIS / 2 * 1.0 / len(f))
t = trimesh.Trimesh(q2, f2, process=False)
eg = np.sort(t.edges, 1); u, cnt = np.unique(eg, axis=0, return_counts=True); q2[np.unique(u[cnt == 1]), 0] = 0
from scipy.spatial import cKDTree
tree = cKDTree(q)
q2[:, 1] = np.maximum(q2[:, 1], (wy - y1 - 1) * k)       # dessous bien plat
# au milieu, pas de pointe qui dépasse sous les pare-chocs
low = np.full(len(q2), 9.0)
for a, b in np.r_[t.edges_unique, t.edges_unique[:, ::-1]]:
    if q2[b, 0] > 0: low[a] = min(low[a], q2[b, 1])
mid = (q2[:, 0] == 0) & (low < 0.45); q2[mid, 1] = np.maximum(q2[mid, 1], low[mid])
nn = normals(q2, f2)

vm, idx, uv = xatlas.parametrize(q2.astype(np.float32), f2.astype(np.uint32), nn.astype(np.float32))
P, N = q2[vm], nn[vm]
# cuisson : chaque point de la texture retrouve sa place sur la forme
img = np.zeros((TEX, TEX, 4)); done = np.zeros((TEX, TEX), bool)
for tri in idx:
    T = uv[tri] * TEX; lo = np.floor(T.min(0) - 1).astype(int).clip(0); hi = np.ceil(T.max(0) + 1).astype(int).clip(None, TEX - 1)
    gx2, gy2 = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1)); pt = np.stack([gx2.ravel() + .5, gy2.ravel() + .5], 1)
    d = np.array([T[1] - T[0], T[2] - T[0]]).T; det = np.linalg.det(d)
    if abs(det) < 1e-9: continue
    ab = np.linalg.solve(d, (pt - T[0]).T).T; w = np.c_[1 - ab.sum(1), ab]
    ok = (w > -0.02).all(1)
    if not ok.any(): continue
    pp = w[ok] @ P[tri]; nr = w[ok] @ N[tri]; nr /= np.linalg.norm(nr, axis=1, keepdims=True)
    raw = np.stack([pp[:, 0] / k, (x0 + x1) / 2 - pp[:, 2] / k, wy - pp[:, 1] / k], 1)
    cc = color(raw, nr); yy, xx = gy2.ravel()[ok], gx2.ravel()[ok]
    img[yy, xx] = cc; done[yy, xx] = True
i = nd.distance_transform_edt(~done, return_distances=False, return_indices=True); img = img[i[0], i[1]]
Image.fromarray((img.clip(0, 1) * 255).astype(np.uint8)).save(dst + '.png')
with open(dst + '.obj', 'w') as o:
    o.write('# genere par tools/sculpter.py\n')
    # les deux moitiés, la seconde en miroir
    for s in (1, -1):
        for a in P: o.write(f'v {a[0]*s:.5f} {a[1]:.5f} {a[2]:.5f}\n')
        for a in uv: o.write(f'vt {a[0]:.5f} {1-a[1]:.5f}\n')
        for a in N: o.write(f'vn {a[0]*s:.4f} {a[1]:.4f} {a[2]:.4f}\n')
    for s in (0, 1):
        for t3 in idx:
            t3 = t3 if s == 0 else t3[::-1]
            o.write('f ' + ' '.join(f'{j+1+s*len(P)}/{j+1+s*len(P)}/{j+1+s*len(P)}' for j in t3) + '\n')
print('normales vers l exterieur', round(float(((P - P.mean(0)) * N).sum(1).mean()), 2))
print('triangles', 2 * len(idx), 'boite', q2.min(0).round(2), q2.max(0).round(2), 'peinture', ORANGE.round(3))
for x, y, r in wheels: print('roue z=%.3f rayon arche=%.3f' % (((x0 + x1) / 2 - x) * k, r * k))
print('passage de roue a partir de x=%.3f' % (inner * k))

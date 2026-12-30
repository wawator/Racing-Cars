"""Prépare les objets fabriqués par Higgsfield (modeles/objets/*.glb) pour le téléphone.
   python3 objets.py [nom ...]
Allège la forme, déplie une petite texture neuve, y recopie les couleurs du modèle
d'origine et garde ses arrondis. Résultat : assets/objets/<nom>.obj et .png,
posé à y = 0, centré, plus grande dimension = 1 (sauf `size`)."""
import sys, os, numpy as np, trimesh, xatlas, fast_simplification as fs
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial import cKDTree

here = os.path.dirname(os.path.abspath(__file__)); SRC = f'{here}/../modeles/objets'; OUT = f'{here}/../assets/objets'
# triangles, côté de la texture, puis rotation (degrés, x y z) et réglages éventuels
ITEMS = {
    # bords de piste : répétés des centaines de fois, donc très légers
    'pates': dict(tris=700, tex=256), 'cuillere': dict(tris=260, tex=256), 'pince': dict(tris=260, tex=256), 'cloture': dict(tris=640, tex=256),
    'cube': dict(tris=140, tex=256), 'brosse': dict(tris=420, tex=256), 'crayon': dict(tris=140, tex=256),
    'caneton': dict(src='canard', tris=360, tex=256), 'cubelettre': dict(src='lettres', tris=220, tex=256),
    # pilote et chapeaux
    'pilote': dict(tris=3600, tex=512), 'casquette': dict(tris=1000, tex=256), 'haut': dict(tris=900, tex=256),
    'viking': dict(tris=1600, tex=256), 'fete': dict(tris=900, tex=256),
    # jantes du garage (roue entière), ailerons, toit ouvrant, nuage du dernier
    **{f'jante{i}': dict(tris=1400, tex=256, rot=(0, 90, 0)) for i in range(1, 7)}, 'aileron1': dict(tris=700, tex=256), 'aileron2': dict(tris=1100, tex=256), 'toit': dict(tris=500, tex=128), 'nuage': dict(tris=700, tex=128),
    # armes et blindage
    'canon': dict(tris=1100, tex=256), 'bazooka': dict(tris=1300, tex=256, rot=(0, -90, 0)), 'roquette': dict(tris=500, tex=256), 'parebuffle': dict(tris=1200, tex=256), 'blindage': dict(tris=420, tex=256),
    # petits points noirs laissés par la génération : effacés
    'grillepain': dict(clean=4), 'helice': dict(tris=1200, tex=256, clean=2), 'couronne': dict(tris=1600, tex=256, clean=2),
    # petits objets
    'fraises': dict(tris=2200, tex=256), 'pigne': dict(tris=1600, tex=256), 'fruitpomme': dict(tris=900, tex=256), 'poire': dict(tris=700, tex=256), 'citron': dict(tris=600, tex=256), 'biscuit': dict(tris=500, tex=256), 'oeuf': dict(tris=300, tex=128), 'signal': dict(tris=700, tex=256), 'banane': dict(tris=500, tex=256), 'cone': dict(tris=400, tex=256), 'cailloux': dict(tris=260, tex=256), 'orange': dict(tris=900, tex=256), 'chausson': dict(clean=4), 'livres': dict(clean=3), 'toupie': dict(clean=3),
}

def rot(a):
    x, y, z = np.radians(a)
    e = trimesh.transformations.euler_matrix
    return e(x, y, z, 'sxyz')[:3, :3]

def make(name):
    C = dict(tris=2600, tex=512, rot=(0, 0, 0)); C.update(ITEMS.get(name, {}))
    m = trimesh.load(f"{SRC}/{C.get('src', name)}.glb", force='mesh', process=False)
    mat = m.visual.material; im = np.asarray((getattr(mat, 'baseColorTexture', None) or mat.image).convert('RGB')).astype(np.float32); H, W = im.shape[:2]
    uv = np.array(m.visual.uv); V = np.array(m.vertices) @ rot(C['rot']).T; F = np.array(m.faces)
    # points de couleur tirés sur toute la surface d'origine
    rng = np.random.default_rng(1); a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]
    ar = np.linalg.norm(np.cross(b - a, c - a), axis=1); k = rng.choice(len(F), 500000, p=ar / ar.sum())
    r = rng.random((500000, 2)); s = np.sqrt(r[:, 0]); w = np.c_[1 - s, s * (1 - r[:, 1]), s * r[:, 1]]
    P = (V[F[k]] * w[..., None]).sum(1); U = (uv[F[k]] * w[..., None]).sum(1)
    col = np.stack([nd.map_coordinates(im[..., i], [np.clip((1 - U[:, 1]) * H - .5, 0, H - 1), np.clip(U[:, 0] * W - .5, 0, W - 1)], order=1) for i in range(3)], 1)
    # soudure puis allègement
    q, inv = np.unique(np.round(V, 5), axis=0, return_inverse=True); f = inv.reshape(-1)[F]
    f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]
    big = trimesh.Trimesh(q, f, process=False); big.fix_normals(multibody=True)
    fn = big.face_normals; vn = np.array(big.vertex_normals)
    ks = rng.choice(len(big.faces), 200000, p=big.area_faces / big.area); r = rng.random((200000, 2)); s = np.sqrt(r[:, 0]); w = np.c_[1 - s, s * (1 - r[:, 1]), s * r[:, 1]]
    NP = (big.vertices[big.faces[ks]] * w[..., None]).sum(1); NN = (vn[big.faces[ks]] * w[..., None]).sum(1)
    lv, lf = big.vertices.astype(np.float32), big.faces.astype(np.int32)
    if len(lf) > C['tris']: lv, lf = fs.simplify(lv, lf, target_count=C['tris'], agg=C.get('agg', 4))
    low = trimesh.Trimesh(lv, lf, process=False); gn = np.array(low.vertex_normals)
    _, i = cKDTree(NP).query(lv, 16); cand = NN[i]; ok = (cand * gn[:, None]).sum(2) > 0.2
    n = (cand * ok[..., None]).sum(1) + gn * 0.5; n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    # nouvelle texture
    T = C['tex']; at = xatlas.Atlas(); at.add_mesh(lv, lf.astype(np.uint32), n.astype(np.float32))
    po = xatlas.PackOptions(); po.resolution = T; po.padding = 2; po.bilinear = True; at.generate(pack_options=po)
    vm, nf, nuv = at[0]; T = C['tex']
    pos = np.zeros((T, T, 3), np.float32); nor = pos.copy(); hit = np.zeros((T, T), bool)
    for t in nf:
        p = nuv[t] * T; lo = np.floor(p.min(0) - 1).astype(int).clip(0); hi = np.ceil(p.max(0) + 1).astype(int).clip(None, T - 1)
        X, Y = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1)); D = np.array([p[1] - p[0], p[2] - p[0]]).T; det = np.linalg.det(D)
        if abs(det) < 1e-9: continue
        ab = np.linalg.solve(D, np.stack([X.ravel() + .5 - p[0, 0], Y.ravel() + .5 - p[0, 1]])).T; bc = np.c_[1 - ab.sum(1), ab]
        g = (bc > -0.02).all(1); pos[Y.ravel()[g], X.ravel()[g]] = bc[g] @ lv[vm[t]]; nor[Y.ravel()[g], X.ravel()[g]] = bc[g] @ n[vm[t]]; hit[Y.ravel()[g], X.ravel()[g]] = True
    # les points tournés dans l'autre sens (doublures, faces cachées) ne comptent pas
    d, i = cKDTree(P).query(pos[hit], 10); PN = np.cross(b - a, c - a)[k]; PN /= np.maximum(np.linalg.norm(PN, axis=1, keepdims=True), 1e-12)
    w = 1 / (d + 1e-4) * np.where((PN[i] * nor[hit][:, None]).sum(2) > 0.3, 1.0, 1e-3); tex = np.zeros((T, T, 3), np.float32)
    tex[hit] = (col[i] * w[..., None]).sum(1) / w.sum(1)[:, None]
    ix = nd.distance_transform_edt(~hit, return_distances=False, return_indices=True); tex = tex[ix[0], ix[1]]
    if 'clean' in C:
        r = C['clean'] * 2 + 1; med = np.stack([nd.median_filter(tex[..., j], size=r * 2 + 1) for j in range(3)], 2)
        spot = nd.binary_dilation(tex.mean(2) < med.mean(2) - 28, iterations=1); tex[spot] = med[spot]
    Image.fromarray(tex.clip(0, 255).astype(np.uint8)).save(f'{OUT}/{name}.png')
    v = lv[vm]; lo, hi = v.min(0), v.max(0); v = (v - [(lo[0] + hi[0]) / 2, lo[1], (lo[2] + hi[2]) / 2]) / (hi - lo).max(); nn = n[vm]
    with open(f'{OUT}/{name}.obj', 'w') as o:
        for p in v: o.write('v %.4f %.4f %.4f\n' % tuple(p))
        for p in nuv: o.write('vt %.4f %.4f\n' % (p[0], 1 - p[1]))
        for p in nn: o.write('vn %.3f %.3f %.3f\n' % tuple(p))
        for t in nf + 1: o.write('f ' + ' '.join(f'{x}/{x}/{x}' for x in t) + '\n')
    print(name, len(F), '->', len(nf), 'triangles, taille', np.round((hi - lo) / (hi - lo).max(), 3))

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for n in sys.argv[1:] or sorted({f[:-4] for f in os.listdir(SRC) if f.endswith('.glb')} | {n for n in ITEMS if 'src' in ITEMS[n]}): make(n)

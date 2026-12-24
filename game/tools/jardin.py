"""Prépare les images Higgsfield du jardin et des surprises (modeles/jardin) pour le jeu.
   python3 -I tools/jardin.py   (depuis game/)"""
import os, re
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage as nd
SRC, DEC, UI = 'modeles/jardin/', 'assets/decor/', 'assets/accueil/'
def read(n): return Image.open(SRC + n + '.jpg').convert('RGB')
def imported(path, like):
    """Mêmes réglages d'import qu'une image existante ; Godot complète le reste."""
    if not os.path.exists(path + '.import'):
        p = open(like + '.import').read()
        open(path + '.import', 'w').write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n' + p.split('[params]')[1])
def write(im, n):
    if not isinstance(im, Image.Image): im = Image.fromarray(im.clip(0, 255).astype(np.uint8))
    im.save(DEC + n + '.jpg', quality=93); imported(DEC + n + '.jpg', DEC + 'route.jpg'); print(n, im.size)
def level(im, smooth):
    a = np.asarray(im).astype(float)
    for _ in range(2):
        n = a.shape[0]; d = a[-8:].mean(0) - a[:8].mean(0); d = nd.gaussian_filter1d(d, smooth, axis=0, mode='wrap')
        t = np.arange(n) / (n - 1); w = np.maximum(1 - t / 0.3, 0) * 0.5 - np.maximum(1 - (1 - t) / 0.3, 0) * 0.5
        a = (a + w[:, None, None] * d[None]).transpose(1, 0, 2)
    return a
def key(a, magenta=False):
    """Détoure un fond vert (ou magenta) et retire sa couleur des bords."""
    a = a.astype(float); r, g, b = a[..., 0], a[..., 1], a[..., 2]
    ex = np.minimum(r, b) - g if magenta else g - np.maximum(r, b)
    al = np.clip(1.15 - ex / 200.0, 0, 1); al[ex < 30] = 1
    if magenta:
        lim = np.maximum(g, 0); s = ex > 0
        a[..., 0] = np.where(s, r - ex, r); a[..., 2] = np.where(s, b - ex, b)
    else:
        a[..., 1] = np.minimum(g, np.maximum(r, b))     # rien de vert dans ces images
    # la couleur déborde sous la transparence : pas de liseré dans les réductions
    idx = nd.distance_transform_edt(al < 0.9, return_distances=False, return_indices=True)
    a = np.where((al < 0.5)[..., None], a[idx[0], idx[1]], a)
    return Image.fromarray(np.dstack([a, al * 255]).round().clip(0, 255).astype('uint8'))
def cells(im):
    w, h = im.width // 3, im.height // 2; r = []
    for k in range(6):
        c = im.crop((k % 3 * w, k // 3 * h, k % 3 * w + w, k // 3 * h + h))
        r.append(c.crop(c.getchannel('A').point(lambda v: 255 * (v > 90)).getbbox()))
    return r

write(level(read('herbe').resize((1024, 1024), Image.LANCZOS), 12), 'herbe')
write(level(read('terre').resize((1024, 1024), Image.LANCZOS), 25), 'terre')
j = read('jardin'); write(j.crop((0, 0, j.width, int(j.height * 0.56))).resize((2048, 492), Image.LANCZOS).filter(ImageFilter.GaussianBlur(0.8)), 'jardin')
m = read('matieres'); n = m.width // 2
for k, t in enumerate(['pot', 'sable', 'ecorce', 'surprise']):
    c = m.crop((k % 2 * n + 10, k // 2 * n + 10, k % 2 * n + n - 10, k // 2 * n + n - 10)).resize((512, 512), Image.LANCZOS)
    write(c if t == 'surprise' else level(c, 6), t)
r = np.asarray(read('regle')); solid = (r[..., 1].astype(int) - np.maximum(r[..., 0], r[..., 2])) < 40
y = np.where(solid.mean(1) > 0.8)[0]; h = y[-1] - y[0] - 16
write(Image.fromarray(r[y[0] + 8:y[-1] - 8, 20:20 + int(h * 2.16)]).resize((1024, 512), Image.LANCZOS), 'regle')
at = Image.new('RGBA', (1536, 1024), (90, 150, 50, 0))
for k, c in enumerate(cells(key(np.asarray(read('plantes')), True))):
    c.thumbnail((490, 490), Image.LANCZOS); at.paste(c, (k % 3 * 512 + (512 - c.width) // 2, k // 3 * 512 + 510 - c.height))
a = np.asarray(at).copy(); idx = nd.distance_transform_edt(a[..., 3] < 128, return_distances=False, return_indices=True)
a[..., :3] = a[idx[0], idx[1], :3]; Image.fromarray(a).save(DEC + 'plantes.png'); imported(DEC + 'plantes.png', DEC + 'route.jpg')
for k, c in zip(['banane', 'ketchup', 'mousse', 'popcorn', 'boite', 'tache'], cells(key(np.asarray(read('objets'))))):
    if k == 'boite': continue
    s = 512 if k == 'tache' else 192; c.thumbnail((s - 8, s - 8), Image.LANCZOS)
    o = Image.new('RGBA', (s, s)); o.paste(c, ((s - c.width) // 2, (s - c.height) // 2)); o.save(UI + f'icone-{k}.png'); imported(UI + f'icone-{k}.png', UI + 'icone-coupe.png')

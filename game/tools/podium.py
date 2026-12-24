"""Prépare les images des pièces, chapeaux et podium (originaux Higgsfield dans modeles/podium).
   python3 -I tools/podium.py   (depuis game/)"""
import numpy as np
from PIL import Image
from scipy import ndimage as nd
SRC, UI, DECOR = 'modeles/podium/', 'assets/accueil/', 'assets/decor/'

def icons(name, names):
    a = np.asarray(Image.open(SRC + name + '.jpg').convert('RGB')).astype(float)
    m = np.maximum(a[..., 0], a[..., 2])
    alpha = np.clip(1.15 - (a[..., 1] - m) / 200.0, 0, 1); alpha[a[..., 1] - m < 30] = 1
    a[..., 1] = np.minimum(a[..., 1], np.where(alpha < 1, m, 255))
    im = np.dstack([a, alpha * 255]).round().astype('uint8')
    lab, n = nd.label(nd.binary_dilation(im[..., 3] > 100, iterations=20))
    box = [s for i, s in enumerate(nd.find_objects(lab)) if (lab[s] == i + 1).sum() > 20000]
    box.sort(key=lambda s: (s[0].start > im.shape[0] * 0.45, s[1].start)); assert len(box) == len(names), len(box)
    for s, k in zip(box, names):
        c = Image.fromarray(im[s]); c = c.crop(c.getchannel('A').point(lambda v: 255 * (v > 60)).getbbox())
        c.thumbnail((184, 184), Image.LANCZOS); o = Image.new('RGBA', (192, 192))
        o.paste(c, ((192 - c.width) // 2, (192 - c.height) // 2)); o.save(UI + f'icone-{k}.png')

icons('icones', ['piece', 'cadenas', 'klaxon', 'or', 'argent', 'bronze'])
icons('chapeaux', ['chapeau1', 'chapeau2', 'chapeau3', 'chapeau4', 'chapeau5', 'chapeau6'])
Image.open(SRC + 'piece.jpg').convert('RGB').resize((256, 256), Image.LANCZOS).save(DECOR + 'piece.jpg', quality=92)
f = Image.open(SRC + 'fond.jpg').convert('RGB'); f.resize((1920, round(1920 * f.height / f.width)), Image.LANCZOS).save(DECOR + 'podium.jpg', quality=90)

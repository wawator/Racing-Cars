"""Découpe les icônes du combat (planche Higgsfield sur fond blanc, modeles/accueil/armes.jpg).
   python3 -I tools/armes.py   (depuis game/)"""
import numpy as np
from PIL import Image
from scipy import ndimage as nd
im = Image.open('modeles/accueil/armes.jpg').convert('RGB'); a = np.asarray(im).astype(float)
pale = a.min(2) > 236
lab, n = nd.label(pale); bord = np.unique(np.r_[lab[0], lab[-1], lab[:, 0], lab[:, -1]])
fond = np.isin(lab, bord[bord > 0]); alpha = nd.gaussian_filter((~nd.binary_dilation(fond, iterations=2)).astype(float), 1.2)
H, W = alpha.shape
for k, nom in enumerate(['canon', 'bazooka', 'missile', 'blindage', 'explosion', 'pirate']):
    y, x = divmod(k, 3); s = np.s_[y * H // 2:(y + 1) * H // 2, x * W // 3:(x + 1) * W // 3]
    m = alpha[s].copy(); l, c = nd.label(nd.binary_dilation(m > 0.4, iterations=14)); z = nd.sum(m, l, range(1, c + 1)); m[l != 1 + int(np.argmax(z))] = 0
    o = Image.fromarray(np.dstack([a[s], m * 255]).round().astype('uint8')); o = o.crop(o.getchannel('A').point(lambda v: 255 * (v > 60)).getbbox())
    t = 240 if nom == 'explosion' else 184; o.thumbnail((t, t), Image.LANCZOS); f = Image.new('RGBA', (t + 8, t + 8)); f.paste(o, ((t + 8 - o.width) // 2, (t + 8 - o.height) // 2)); f.save(f'assets/accueil/icone-{nom}.png')

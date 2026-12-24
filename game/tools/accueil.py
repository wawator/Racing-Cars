"""Prépare les images de l'accueil : détoure le fond vert et découpe boutons et icônes.
   python3 -I tools/accueil.py   (depuis game/ ; originaux Higgsfield dans modeles/accueil)"""
import numpy as np
from PIL import Image
from scipy import ndimage as nd
SRC, OUT = 'modeles/accueil/', 'assets/accueil/'

def cut(name):
    a = np.asarray(Image.open(SRC + name + '.jpg').convert('RGB')).astype(float)
    m = np.maximum(a[..., 0], a[..., 2])
    alpha = np.clip(1.15 - (a[..., 1] - m) / 200.0, 0, 1)
    alpha[a[..., 1] - m < 30] = 1
    a[..., 1] = np.minimum(a[..., 1], np.where(alpha < 1, m, 255))
    return np.dstack([a, alpha * 255]).round().astype('uint8')

def parts(im, grow):
    """Morceaux détourés, de haut en bas puis de gauche à droite."""
    lab, n = nd.label(nd.binary_dilation(im[..., 3] > 100, iterations=grow))
    box = [s for i, s in enumerate(nd.find_objects(lab)) if (lab[s] == i + 1).sum() > 20000]
    box.sort(key=lambda s: (round(s[0].start / 400), s[1].start))
    r = []
    for s in box:
        c = Image.fromarray(im[s]); r.append(c.crop(c.getchannel('A').point(lambda v: 255 * (v > 60)).getbbox()))
    return r

logo = Image.fromarray(cut('logo')); logo = logo.crop(logo.getchannel('A').point(lambda v: 255 * (v > 60)).getbbox())
logo.thumbnail((1100, 1100), Image.LANCZOS); logo.save(OUT + 'logo.png')
b = parts(cut('boutons'), 2); assert len(b) == 4, len(b)
b = dict(zip(['orange', 'violet', 'bleu', 'jaune'], b))
h, s, v = b['bleu'].convert('RGB').convert('HSV').split()
def tint(dh, ks, kv):
    m = Image.merge('HSV', (h.point(lambda x: (x + dh) % 256), s.point(lambda x: int(x * ks)), v.point(lambda x: min(255, int(x * kv))))).convert('RGB')
    m.putalpha(b['bleu'].getchannel('A')); return m
b['vert'] = tint(-55, 0.85, 0.82); b['gris'] = tint(6, 0.28, 0.6); b['rouge'] = tint(98, 0.9, 0.9)
for k, m in b.items(): m.resize((560, 164), Image.LANCZOS).save(OUT + f'bouton-{k}.png')
i = parts(cut('icones'), 40); assert len(i) == 6, len(i)
for k, m in zip(['course', 'garage', 'wifi', 'chrono', 'reglages', 'coupe'], i):
    m.thumbnail((184, 184), Image.LANCZOS); o = Image.new('RGBA', (192, 192)); o.paste(m, ((192 - m.width) // 2, (192 - m.height) // 2)); o.save(OUT + f'icone-{k}.png')
art = Image.open(SRC + 'affiche.jpg').convert('RGB'); w = art.height * 20 // 9
art = art.crop(((art.width - w) // 2, 0, (art.width - w) // 2 + w, art.height)) if art.width > w else art
art = art.resize((1920, round(1920 * art.height / art.width)), Image.LANCZOS)
art.save(OUT + 'affiche.jpg', quality=90)
# écran de démarrage : l'affiche avec le logo, et l'icône de l'appli
d = art.copy(); l = logo.copy(); l.thumbnail((700, 560), Image.LANCZOS); d.paste(l, (90, 50), l); d.save(OUT + 'demarrage.png')
im = Image.open(SRC + 'affiche.jpg').convert('RGB'); k = im.width / 1000
im.crop([round(v * k) for v in (684, 184, 926, 426)] if im.height > 428 * k else None).resize((512, 512), Image.LANCZOS).save('icon.png')

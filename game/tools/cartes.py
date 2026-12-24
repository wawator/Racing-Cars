"""Prépare les images Higgsfield de la salle de bain, de la chambre et du volant.
   python3 -I tools/cartes.py   (depuis game/)"""
import importlib.util, sys, io, contextlib
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage as nd
import re
src = open('tools/jardin.py').read().split("\nwrite(level(")[0]      # mêmes outils que pour le jardin
exec(compile(src, 'jardin', 'exec'))
SRC = 'modeles/cartes/'
for n in ('bain', 'chambre'):
    m = read('horizon-' + n)
    write(m.resize((2048, 878), Image.LANCZOS).crop((0, 0, 2048, 878)), n)
def tiles(n, names):
    m = read('matieres-' + n); w = m.width // 2
    for k, (t, wrap) in enumerate(names):
        c = m.crop((k % 2 * w + 8, k // 2 * w + 8, k % 2 * w + w - 8, k // 2 * w + w - 8)).resize((512, 512), Image.LANCZOS)
        write(level(c, 10) if wrap else c, t)
tiles('bain', [('ecume', True), ('tapis', False), ('eponge', True), ('papier', False)])
tiles('chambre', [('moquette', True), ('parquet', False), ('peluche', True), ('livre', False)])
# volant : détouré, centré sur son moyeu
v = key(np.asarray(Image.open('modeles/accueil/volant.jpg').convert('RGB')))
v = v.crop(v.getchannel('A').point(lambda x: 255 * (x > 90)).getbbox()); s = max(v.size)
o = Image.new('RGBA', (s, s)); o.paste(v, ((s - v.width) // 2, (s - v.height) // 2))
o = o.resize((504, 504), Image.LANCZOS); f = Image.new('RGBA', (512, 512)); f.paste(o, (4, 4))
f.save(UI + 'icone-volant.png'); imported(UI + 'icone-volant.png', UI + 'icone-coupe.png'); print('volant', v.size)

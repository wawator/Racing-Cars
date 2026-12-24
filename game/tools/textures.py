"""Prépare les images Higgsfield du décor (modeles/decor) pour le jeu (assets/decor)."""
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage as nd

def read(n): return Image.open(f'modeles/decor/{n}.jpg').convert('RGB')
def write(im, n):
    if not isinstance(im, Image.Image): im = Image.fromarray(im.clip(0, 255).astype(np.uint8))
    im.save(f'assets/decor/{n}.jpg', quality=94); print(n, im.size)

def level(im, smooth):
    """Accorde les bords opposés pour que l'image se répète sans marche de couleur."""
    a = np.asarray(im).astype(float)
    for _ in range(2):
        n = a.shape[0]; d = a[-8:].mean(0) - a[:8].mean(0); d = nd.gaussian_filter1d(d, smooth, axis=0, mode='wrap')
        t = np.arange(n) / (n - 1); w = np.maximum(1 - t / 0.3, 0) * 0.5 - np.maximum(1 - (1 - t) / 0.3, 0) * 0.5
        a = (a + w[:, None, None] * d[None]).transpose(1, 0, 2)
    return a

write(level(read('bois'), 12), 'bois')
r = level(read('route').resize((1024, 1024), Image.LANCZOS), 30).mean(2); low = nd.gaussian_filter(r, 40, mode='wrap')
g = 128 + (r - low) * 3.2 + (low - low.mean()) * 1.5; write(np.dstack([g] * 3), 'route')
write(read('sol').resize((1024, 1024), Image.LANCZOS), 'sol')
write(read('cuisine').resize((2048, 880), Image.LANCZOS).filter(ImageFilter.GaussianBlur(2.2)), 'cuisine')
write(read('cereales').resize((1024, 1536), Image.LANCZOS), 'cereales')
write(read('tomate').resize((1536, 656), Image.LANCZOS), 'tomate')
write(level(read('pates').resize((512, 512), Image.LANCZOS), 4), 'pates')
write(level(read('hetre').resize((1024, 1024), Image.LANCZOS), 6), 'hetre')
c = read('choco'); write(c.resize((1536, 1024), Image.LANCZOS), 'choco')
write(c.crop((1020 - 128, 1220 - 192, 1020 + 128, 1220 + 192)).resize((256, 256), Image.LANCZOS), 'biscuit')
f = read('fruits')
for i, n in enumerate(['orange', 'pomme', 'poire', 'toast']):
    m = 0 if n == 'toast' else 110
    x, y = (i % 2) * 1024, (i // 2) * 1024
    write(f.crop((x + m, y + m, x + 1024 - m, y + 1024 - m)).resize((512, 512), Image.LANCZOS), n)

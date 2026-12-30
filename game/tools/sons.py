"""Prépare les sons du jeu : recoupe les bruitages de modeles/sons et compose les autres.
   python3 -I tools/sons.py     (depuis game/, puis godot --headless --import)"""
import subprocess, os
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt, resample

R = 44100
ICI = os.path.dirname(os.path.abspath(__file__))
SRC, DST = ICI + "/../modeles/sons/", ICI + "/../assets/sons/"
os.makedirs(DST, exist_ok=True)
rng = np.random.default_rng(7)

def lire(n):
    b = subprocess.run(["ffmpeg", "-v", "error", "-i", SRC + n, "-ac", "1", "-ar", str(R), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(b, "<f4").astype(float)

def coupe(a, d, f, fin=0.03):
    a = a[int(d * R):int(f * R)].copy()
    i, o = int(0.002 * R), min(int(fin * R), len(a))
    a[:i] *= np.linspace(0, 1, i)
    a[-o:] *= np.linspace(1, 0, o) ** 1.5
    return a

def ton(a, p):
    return resample(a, int(len(a) / p))

def filtre(a, f, genre):
    return sosfilt(butter(2, f, genre, fs=R, output="sos"), a)

def mix(sec, *couches):
    o = np.zeros(int(sec * R))
    for d, a, v in couches:
        i = int(d * R)
        n = min(len(a), len(o) - i)
        if n > 0: o[i:i + n] += a[:n] * v
    return o

def salle(a, sec=0.25, v=0.12):
    """Un peu de pièce autour du son, pour qu'il ne paraisse pas sec."""
    n = int(sec * R)
    r = filtre(rng.normal(0, 1, n) * np.exp(-np.linspace(0, 6, n)), 4500, "low")
    w = np.convolve(a, r / np.sqrt((r ** 2).sum()))
    return np.concatenate([a, np.zeros(n - 1)]) + w * v

def ecrire(n, a, pic=0.85, boucle=False):
    if not boucle:
        o = min(int(0.02 * R), len(a)); a = a.copy(); a[-o:] *= np.linspace(1, 0, o)
    a = a / abs(a).max() * pic
    wavfile.write(DST + n + ".wav", R, (a * 32767).astype("<i2"))

def cloche(f, sec, brillant=1.0):
    """Lame de glockenspiel : partiels inharmoniques qui s'éteignent vite."""
    t = np.arange(int(sec * R)) / R
    return sum(v * np.sin(2 * np.pi * f * k * t) * np.exp(-t * d) for k, v, d in
               [(1, 1, 6), (2.76, 0.42 * brillant, 13), (5.4, 0.2 * brillant, 24), (8.9, 0.08 * brillant, 40)]) * np.minimum(t / 0.0015, 1) * np.clip((sec - t) / 0.08, 0, 1)

def cuivre(f, sec, dur=1.0):
    """Note de trompette : le timbre s'ouvre à l'attaque, puis vibre un peu."""
    t = np.arange(int(sec * R)) / R
    vib = 0.006 * np.sin(2 * np.pi * 5.5 * t) * np.clip((t - 0.18) / 0.2, 0, 1)
    ouvre = np.clip(t / 0.045, 0, 1) * (0.72 + 0.28 * np.exp(-t * 5))
    o = np.zeros(len(t))
    for det in (0.997, 1.0, 1.0035):
        p = 2 * np.pi * np.cumsum(f * det * (1 + vib)) / R
        for k in range(1, 15):
            if f * k < 14000: o += np.sin(k * p) / k ** 0.75 * ouvre ** (1 + k * 0.28) * np.exp(-k * 0.1)
    return o * np.minimum(t / 0.012, 1) * np.clip((sec - t) / 0.05, 0, 1) * dur

def fanfare(notes, temps, fin):
    d, c = 0.0, []
    for accord, l in notes:
        for j, f in enumerate(accord):
            c.append((d, cuivre(f, l * temps * 0.93), 1.0 if j == 0 else 0.55))
        d += l * temps
    return salle(mix(d + fin, *c), 0.5, 0.2)

# --- bruitages enregistrés avec Higgsfield, recoupés -------------------------
clic = coupe(lire("clic.wav"), 0, 0.12)
ecrire("clic", clic, 0.7)
ecrire("piece", ton(coupe(lire("piece.wav"), 0, 0.6, 0.35), 0.72), 0.7)
ecrire("achat", salle(mix(1.2, (0, coupe(lire("achat.wav"), 0.06, 1, 0.3), 2.0), (0.02, ton(clic, 0.8), 0.5),
                          (0.10, cloche(1568, 0.7), 0.22), (0.19, cloche(2093, 0.9), 0.26))))
t = np.arange(int(0.22 * R)) / R
coup = np.sin(2 * np.pi * (70 * t + 90 * (1 - np.exp(-t * 30)) / 30)) * np.exp(-t * 20)
choc = lire("choc.wav")
ecrire("choc", salle(mix(0.45, (0, coupe(choc, 0.125, 0.42, 0.1), 1.0), (0, coup, 0.8)), 0.15, 0.1), 0.9)
ecrire("ketchup", mix(0.9, (0, coupe(lire("ketchup.wav"), 0.03, 0.85, 0.2), 1.0), (0.09, coup, 0.7)), 0.95)
ecrire("banane", coupe(lire("banane.wav"), 0.05, 0.85, 0.15), 0.7)
b = lire("bulle.wav")
ecrire("bulle", salle(mix(0.6, (0, coupe(b, 0, 0.12), 0.8), (0.11, coupe(b, 0.28, 0.6, 0.1), 1.0), (0.27, ton(coupe(b, 0, 0.12), 1.7), 0.7))))
u = lire("turbo.wav")
ecrire("turbo", mix(1.1, (0, coupe(u, 0.42, 1.45, 0.4), 1.0), (0, coup, 0.5)), 0.95)
# un vrai « pop », rejoué en rafale à des hauteurs différentes
p = coupe(lire("popcorn.wav"), 0, 0.09, 0.05)
quand = np.sort(np.concatenate([[0], rng.uniform(0.05, 1.5, 19)]))
ecrire("popcorn", salle(mix(1.75, *[(d, ton(p, rng.uniform(0.75, 1.7)), rng.uniform(0.35, 1.0)) for d in quand]), 0.12, 0.08), 0.9)
x = coupe(lire("boite.wav"), 0, 0.2, 0.12)
ecrire("boite", salle(mix(1.0, (0, x, 0.9), *[(0.05 + 0.06 * i, cloche(f, 0.6), 0.34) for i, f in enumerate([784, 988, 1175, 1568, 1976])]), 0.4, 0.2), 0.8)
q = coupe(lire("canard.wav"), 0.325, 0.66, 0.06)
# la voix nasillarde qui manque à l'enregistrement
t = np.arange(len(q)) / R
v = ((np.cumsum(np.linspace(235, 175, len(t))) / R % 1) < 0.2) - 0.2
v = filtre(v, [950, 1500], "band") + 0.6 * filtre(v, [2200, 2900], "band") + 0.25 * filtre(v, 700, "low")
q = q / abs(q).max() + v / abs(v).max() * 1.1 * np.sin(np.pi * np.clip(t / t[-1], 0, 1)) ** 0.4
ecrire("canard", mix(0.62, (0, ton(q, 1.12)[:int(0.24 * R)] * np.clip(np.linspace(8, 0, int(0.24 * R)), 0, 1), 1.0), (0.27, q, 1.0)), 0.8)
ecrire("vache", coupe(lire("vache.wav"), 0.16, 1.17, 0.12), 0.85)
f = lire("public.wav")
ecrire("public", salle(mix(3.2, (0, coupe(f, 0, 1.75, 0.6), 1.0), (0.35, coupe(ton(f, 0.93), 0, 1.8, 0.7), 0.8), (1.0, coupe(ton(f, 1.05), 0, 1.65, 0.9), 0.75)), 0.5, 0.25), 0.85)

# --- armes ------------------------------------------------------------------
ecrire("canon", salle(mix(0.6, (0, coupe(lire("canon.wav"), 0, 0.5, 0.25), 1.0), (0, coup, 0.5)), 0.2, 0.1), 0.9)
ecrire("bazooka", coupe(lire("bazooka.wav"), 0.04, 0.9, 0.4), 0.9)
ecrire("explosion", mix(1.6, (0, coupe(lire("explosion.wav"), 0.03, 1.6, 0.7), 1.0), (0, ton(coup, 0.7), 0.8)), 0.97)
ecrire("impact", coupe(lire("impact.wav"), 0, 0.65, 0.3), 0.85)

# --- compte à rebours, drift, record --------------------------------------
ecrire("bip", salle(mix(0.4, (0, cloche(660, 0.4, 0.5), 1), (0, cuivre(330, 0.14), 0.12)), 0.2, 0.1), 0.75)
ecrire("depart", salle(mix(0.9, *[(0, cuivre(z, 0.55), v) for z, v in ((660, 0.3), (880, 0.3), (1320, 0.15))], (0, cloche(1320, 0.8), 0.7)), 0.3, 0.15), 0.85)
for l in (1, 2, 3):
    f0 = [784, 988, 1319][l - 1]
    s = filtre(rng.normal(0, 1, int(0.18 * R)), [2500, 9000], "band") * np.exp(-np.linspace(0, 7, int(0.18 * R)))
    ecrire("cran%d" % l, mix(0.35, (0, cloche(f0, 0.3), 0.8), (0.045, cloche(f0 * 1.5, 0.3), 0.6), (0, s, 0.25)), 0.55)
ecrire("record", salle(mix(1.3, *[(0.09 * i, cloche(z, 0.8), 0.6) for i, z in enumerate([1047, 1319, 1568, 2093])]), 0.4, 0.2), 0.75)

# --- klaxons -----------------------------------------------------------------
ecrire("klaxon", mix(0.45, *[(d, cuivre(z, l), 1) for d, l in ((0, 0.13), (0.18, 0.25)) for z in (392, 494)]), 0.7)
def poire(f0, f1, sec):
    t = np.arange(int(sec * R)) / R
    p = np.cumsum(np.linspace(f0, f1, len(t))) / R
    a = np.clip(((p % 1) < 0.32) * 1.0 - 0.32, -1, 1) + 0.15 * rng.normal(0, 1, len(t))
    a = filtre(a, 900, "low") + 0.8 * filtre(a, [900, 1700], "band")
    return a * np.minimum(t / 0.02, 1) * np.clip((sec - t) / 0.05, 0, 1)
ecrire("pouet", salle(mix(0.55, (0, poire(235, 225, 0.2), 1), (0.23, poire(300, 345, 0.26), 0.9)), 0.15, 0.1), 0.8)
ecrire("pinpon", salle(mix(1.4, *[(0.34 * i, cuivre(z, 0.33), 1) for i, z in enumerate([440, 587, 440, 587])]), 0.3, 0.12), 0.7)
ecrire("fanfare", fanfare([((523, 392), 1), ((523, 392), 1), ((659, 523), 1), ((784, 659), 2), ((659, 523), 1), ((1047, 784, 659), 4)], 0.105, 0.2), 0.75)
ecrire("victoire", fanfare([((523, 392), 1), ((523, 392), 1), ((523, 392), 1), ((698, 523, 440), 3), ((784, 587, 494), 2), ((698, 523), 1),
                            ((880, 698, 523), 2), ((1047, 784, 659, 262), 7)], 0.125, 0.3), 0.85)
ecrire("arrivee", fanfare([((392, 294), 2), ((494, 392), 2), ((587, 494), 2), ((784, 587, 494), 5)], 0.12, 0.3), 0.75)

# --- moteur et pneus : boucles fabriquées en fréquences, donc sans raccord ----
n = R  # une seconde pile : chaque fréquence entière boucle
S = np.zeros(n // 2 + 1, complex)
ph = lambda m: np.exp(2j * np.pi * rng.uniform(0, 1, m))
for k in range(1, 90):  # 4 cylindres pas tout à fait égaux : 60 Hz et des sous-tons à 15 Hz
    z = 15 * k
    S[z] = (1.0 if k % 4 == 0 else 0.22 if k % 2 == 0 else 0.1) / (1 + (z / 260) ** 1.5) * ph(1)[0]
z = np.arange(200, 5000)
S[z] += 0.004 * ph(len(z)) / (1 + z / 1500)
ecrire("moteur", np.tanh(np.fft.irfft(S) / abs(np.fft.irfft(S)).max() * 1.6), 0.8, True)
S = np.zeros(n // 2 + 1, complex)
z = np.arange(300, 9000)
S[z] = ph(len(z)) * (0.10 / (1 + abs(z - 2600) / 1600) + np.exp(-((z - 840) / 26) ** 2) * 0.9 + np.exp(-((z - 1265) / 40) ** 2) * 0.5 + np.exp(-((z - 2110) / 70) ** 2) * 0.2)
ecrire("pneus", np.fft.irfft(S), 0.8, True)

# --- musique : 16 mesures à 128 à la minute = 30 s pile, raccord fondu --------
b = subprocess.run(["ffmpeg", "-v", "error", "-i", SRC + "musique.mp3", "-ac", "2", "-ar", str(R), "-f", "f32le", "-"], capture_output=True, check=True).stdout
m = np.frombuffer(b, "<f4").astype(float).reshape(-1, 2)
n = 30 * R
reste = m[n:n + int(0.04 * R)]
k = np.linspace(0, 1, len(reste))[:, None]
m = m[:n].copy()
m[:len(reste)] = m[:len(reste)] * k + reste * (1 - k)
m *= 0.8 / abs(m).max()
subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(R), "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", "4", DST + "musique.ogg"], input=m.astype("<f4").tobytes(), check=True)

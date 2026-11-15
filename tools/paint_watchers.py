"""Menacing black lion bust (statue style) for the action bar end caps, facing right.
Height-field rendering: every part gets a carved height map -> normals -> key/rim/spec lighting.
Outputs Lion.tga + LionEyes.tga (256) and 1024 previews.
"""
import sys, math, random
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, distance_transform_edt, binary_dilation, shift as ndshift

OUT = sys.argv[1]
N = 1024
rng = random.Random(11)

# ---------------------------------------------------------------- utilities
def new():
    return Image.new("L", (N, N), 0)

def M(fn):
    im = new(); fn(ImageDraw.Draw(im)); return np.asarray(im, np.float32) / 255.0

def bez(P, t):
    if len(P) == 3:
        (a, b), (c, d), (e, f) = P; u = 1 - t
        return (u*u*a + 2*u*t*c + t*t*e, u*u*b + 2*u*t*d + t*t*f)
    (a, b), (c, d), (e, f), (g, h) = P; u = 1 - t
    return (u**3*a + 3*u*u*t*c + 3*u*t*t*e + t**3*g, u**3*b + 3*u*u*t*d + 3*u*t*t*f + t**3*h)

def stroke(d, P, wfn, steps=220, fill=255):
    for i in range(steps + 1):
        t = i / steps; x, y = bez(P, t); r = wfn(t)
        if r > 0.3:
            d.ellipse([x - r, y - r, x + r, y + r], fill=fill)

def dome(mask, R, k=1.0):
    m = mask > 0.5
    d = distance_transform_edt(m)
    u = np.clip(d / R, 0, 1)
    h = np.sqrt(1 - (1 - u) ** 2) * R * k
    return gaussian_filter(h, 1.2)

def norm3(x, y, z):
    l = math.sqrt(x*x + y*y + z*z); return (x/l, y/l, z/l)

KEY = norm3(0.55, -0.62, 0.58)     # upper right, toward viewer
RIM = norm3(-0.9, -0.3, 0.18)      # cold back light from the left
HALF = norm3(KEY[0], KEY[1], KEY[2] + 1)
SPEC_COL = np.array((215, 225, 255), np.float32)
RIM_COL = np.array((78, 92, 135), np.float32)

def light(height, albedo, amb=0.14, kd=1.0, ks=0.35, gloss=14, kr=0.7):
    gy, gx = np.gradient(height)
    nx, ny, nz = -gx, -gy, np.ones_like(height)
    l = np.sqrt(nx*nx + ny*ny + nz*nz); nx /= l; ny /= l; nz /= l
    diff = np.clip(nx*KEY[0] + ny*KEY[1] + nz*KEY[2], 0, 1)
    spec = np.clip(nx*HALF[0] + ny*HALF[1] + nz*HALF[2], 0, 1) ** gloss
    rim = np.clip(nx*RIM[0] + ny*RIM[1] + nz*RIM[2], 0, 1) ** 2
    if albedo.ndim == 1:
        albedo = np.broadcast_to(albedo, height.shape + (3,))
    col = albedo * (amb + kd * diff)[..., None] + spec[..., None] * ks * SPEC_COL + rim[..., None] * kr * RIM_COL
    return col

def streaks(mask, count, length, ang, jit, width, amp, blur=1.2):
    """directional fur grooves as a height detail"""
    im = new(); d = ImageDraw.Draw(im)
    ys, xs = np.nonzero(mask > 0.5)
    if len(xs) == 0: return np.zeros((N, N), np.float32)
    for _ in range(count):
        i = rng.randrange(len(xs)); x, y = xs[i], ys[i]
        a = math.radians(ang(x, y) + rng.uniform(-jit, jit)); L = length * rng.uniform(0.5, 1.3)
        d.line([(x, y), (x + L*math.cos(a), y + L*math.sin(a))], fill=255, width=width)
    return gaussian_filter(np.asarray(im, np.float32) / 255.0, blur) * amp * mask

canvas = np.zeros((N, N, 3), np.float32)
alpha = np.zeros((N, N), np.float32)

def cast_shadow(mask, dx=-16, dy=18, blur=12, strength=0.6):
    global canvas
    s = gaussian_filter(ndshift(mask, (dy, dx), order=0), blur)
    canvas *= (1 - np.clip(s, 0, 1) * strength * (alpha > 0))[..., None]

def put(mask, col, shadow=True):
    global canvas, alpha
    if shadow: cast_shadow(mask)
    m = mask[..., None]
    canvas = canvas * (1 - m) + np.clip(col, 0, 255) * m
    alpha = np.maximum(alpha, mask)

FUR = np.array((27, 29, 40), np.float32)
MANE_A = np.array((158, 156, 158), np.float32)
HORN_A = np.array((104, 38, 42), np.float32)
IVORY = np.array((222, 210, 182), np.float32)
CRIMSON = np.array((186, 20, 28), np.float32)

HC = (690, 410)   # head centre

# ---------------------------------------------------------------- mane locks
def lock(P, W, tone, gloss=10):
    def w(t): return W * (1 - t) ** 0.85 * (0.75 + 0.35 * math.sin(math.pi * min(1, t * 1.4)))
    m = M(lambda d: stroke(d, P, w))
    h = dome(m, W * 0.9, 1.0)
    # carved strands: grooves running along the lock
    g = new(); gd = ImageDraw.Draw(g)
    for off in (-0.5, -0.15, 0.2, 0.55):
        pts = []
        for i in range(41):
            t = i / 40; x, y = bez(P, t); x2, y2 = bez(P, min(1, t + 0.01))
            nx, ny = -(y2 - y), (x2 - x); l = math.hypot(nx, ny) or 1
            r = w(t) * off
            pts.append((x + nx / l * r, y + ny / l * r))
        gd.line(pts, fill=255, width=4)
    grooves = gaussian_filter(np.asarray(g, np.float32) / 255.0, 2.0) * m
    h = h - grooves * W * 0.18
    alb = MANE_A * tone
    # darker toward the root (depth), lighter toward tip
    rootfade = gaussian_filter(M(lambda d: d.ellipse([P[0][0]-W, P[0][1]-W, P[0][0]+W, P[0][1]+W], fill=255)), W * 0.8)
    alb_map = np.broadcast_to(alb, (N, N, 3)) * (1 - np.clip(rootfade, 0, 1) * 0.45)[..., None]
    put(m, light(h, alb_map, amb=0.12, ks=0.28, gloss=gloss, kr=0.85))

def lock_path(root, ang, L, bend):
    a = math.radians(ang); b = math.radians(bend)
    x0, y0 = root
    p1 = (x0 + math.cos(a) * L * 0.38, y0 + math.sin(a) * L * 0.38)
    a2 = a + b
    p2 = (p1[0] + math.cos(a2) * L * 0.36, p1[1] + math.sin(a2) * L * 0.36)
    a3 = a2 + b * 1.4
    p3 = (p2[0] + math.cos(a3) * L * 0.3, p2[1] + math.sin(a3) * L * 0.3)
    return [root, p1, p2, p3]

def around(r, deg):
    a = math.radians(deg); return (HC[0] + r * math.cos(a), HC[1] + r * math.sin(a))

def mane_row(radius, degs, L, W, tone, bend=(-22, -10)):
    for deg in degs:
        deg = deg + rng.uniform(-5, 5)
        root = around(radius * rng.uniform(0.92, 1.08), deg)
        out = deg - 22 + rng.uniform(-8, 8)   # lean back/down, like falling hair
        lock(lock_path(root, out, L * rng.uniform(0.85, 1.12), rng.uniform(*bend)), W * rng.uniform(0.9, 1.1), tone * rng.uniform(0.94, 1.06))

# chest / neck mass (black fur) sits behind the mane rows
chest = M(lambda d: (d.ellipse([520, 540, 860, 1110], fill=255), d.ellipse([570, 430, 800, 700], fill=255)))
ch = dome(chest, 120, 1.0) + streaks(chest, 900, 26, lambda x, y: 100, 20, 3, 2.5)
put(chest, light(ch, FUR, ks=0.4, gloss=20))

# outer row (darkest, longest) -> middle row
mane_row(185, np.linspace(-95, -228, 15), 250, 88, 0.62)
mane_row(140, np.linspace(-90, -232, 14), 200, 72, 0.80)

# ---------------------------------------------------------------- horn (thick, ridged, sweeps back then hooks forward)
HORN = [(700, 306), (598, 246), (512, 146), (596, 56)]
def hw(t): return 40 * (1 - t) ** 0.9 + 3
horn = M(lambda d: stroke(d, HORN, hw))
hh = dome(horn, 26, 1.1)
rings = new(); rd = ImageDraw.Draw(rings)
for i in range(1, 12):
    t = i / 13; x, y = bez(HORN, t); x2, y2 = bez(HORN, t + 0.01)
    nx, ny = -(y2 - y), (x2 - x); l = math.hypot(nx, ny) or 1; r = hw(t) + 3
    rd.line([(x - nx/l*r, y - ny/l*r), (x + nx/l*r, y + ny/l*r)], fill=255, width=5)
hh -= gaussian_filter(np.asarray(rings, np.float32) / 255.0, 1.5) * horn * 6
put(horn, light(hh, HORN_A, amb=0.16, ks=0.55, gloss=24, kr=0.5))

# heavy throat mane hanging from under the jaw down the chest
for i in range(6):
    root = (680 + i * 28 + rng.uniform(-6, 6), 540 + i * 10 + rng.uniform(-8, 8))
    lock(lock_path(root, 112 + rng.uniform(-6, 10), rng.uniform(260, 330), rng.uniform(10, 20)), rng.uniform(62, 76), rng.uniform(0.86, 1.0))


# ---------------------------------------------------------------- mouth interior (behind jaws)
mouth = M(lambda d: d.polygon([(812, 498), (880, 478), (916, 468), (926, 520), (910, 572), (872, 552), (800, 526)], fill=255))
put(mouth, light(dome(mouth, 20), np.array((90, 16, 22), np.float32), ks=0.2), shadow=False)
tongue = M(lambda d: d.ellipse([820, 520, 905, 562], fill=255)) * mouth
put(tongue, light(dome(tongue, 14), np.array((140, 40, 48), np.float32), ks=0.3, gloss=20), shadow=False)

# lower jaw (dropped open)
jaw = M(lambda d: d.polygon([(760, 520), (830, 540), (876, 552), (912, 574), (910, 610), (870, 636), (790, 626), (720, 580)], fill=255))
jh = dome(jaw, 34) + streaks(jaw, 400, 14, lambda x, y: 170, 15, 2, 2)
put(jaw, light(jh, FUR, ks=0.35, gloss=18))

# ---------------------------------------------------------------- head (upper skull + muzzle)
HEAD = [(590, 330), (636, 262), (724, 246), (794, 288), (820, 330), (850, 344), (912, 360), (938, 376),
        (946, 420), (940, 456), (912, 472), (880, 482), (824, 504), (762, 528), (700, 552), (626, 522), (584, 440)]
head = M(lambda d: d.polygon(HEAD, fill=255))
head = np.clip(gaussian_filter(head, 2.5) * 1.6 - 0.3, 0, 1)
hh = dome(head, 105, 0.95)
def blob(cx, cy, rx, ry, amp, ang=0):
    yy, xx = np.mgrid[0:N, 0:N]
    a = math.radians(ang); X = (xx - cx) * math.cos(a) + (yy - cy) * math.sin(a); Y = -(xx - cx) * math.sin(a) + (yy - cy) * math.cos(a)
    return amp * np.exp(-((X / rx) ** 2 + (Y / ry) ** 2))
hh += blob(788, 322, 72, 22, 30, 22) * head          # heavy brow ridge
hh += blob(720, 470, 70, 50, 18) * head              # cheek muscle
hh += blob(905, 438, 48, 32, 16) * head              # muzzle pad
hh -= blob(790, 372, 34, 16, 22, 18) * head          # deep eye socket
# snarl wrinkles across the bridge of the nose
wr = new(); wd = ImageDraw.Draw(wr)
for i in range(4):
    x = 850 + i * 19
    wd.arc([x - 30, 362 + i * 4, x + 22, 444 + i * 4], 200, 300, fill=255, width=5)
wrinkles = gaussian_filter(np.asarray(wr, np.float32) / 255.0, 1.6) * head
hh -= wrinkles * 9
hh += streaks(head, 1500, 12, lambda x, y: 185 if x > 760 else 160, 18, 2, 2.2)
alb = np.broadcast_to(FUR, (N, N, 3)).copy()
# war paint: three crimson claw slashes across the cheek (albedo, so it's lit like paint on fur)
wp = M(lambda d: [stroke(d, [(720 + i * 26, 404), (735 + i * 26, 446), (752 + i * 26, 492)], lambda t: 9 * (1 - t) ** 0.6 + 2) for i in range(3)])
wp = gaussian_filter(wp, 1.0) * head
alb = alb * (1 - wp[..., None]) + CRIMSON * wp[..., None]
for (wx, wy) in [(892, 420), (906, 428), (888, 436), (902, 444), (918, 436), (880, 448)]:
    hh -= blob(wx, wy, 3.5, 3.5, 3) * head
hcol = light(hh, alb, ks=0.38, gloss=18, kr=0.75)
# socket shadow
hcol *= (1 - blob(792, 372, 40, 22, 0.55, 18) * head)[..., None]
put(head, hcol)

# nose leather
nose = M(lambda d: d.polygon([(912, 372), (940, 384), (952, 420), (934, 430), (912, 404)], fill=255))
put(nose, light(dome(nose, 12), np.array((44, 32, 36), np.float32), ks=0.6, gloss=30), shadow=False)
# ---------------------------------------------------------------- fangs
def fang(base, tip, w0):
    P = [base, ((base[0] + tip[0]) / 2 + 6, (base[1] + tip[1]) / 2), tip]
    return M(lambda d: stroke(d, P, lambda t: w0 * (1 - t) ** 0.9 + 0.5))
teeth = [fang((898, 470), (886, 552), 14), fang((868, 480), (862, 528), 9),
         fang((918, 464), (916, 490), 6), fang((888, 574), (876, 528), 11), fang((860, 564), (854, 537), 7)]
for t in teeth:
    put(t, light(dome(t, 8), IVORY, amb=0.25, ks=0.6, gloss=26, kr=0.4), shadow=False)

# ---------------------------------------------------------------- eye: narrowed, slanted down toward the nose
EYE = (797, 368)
eye = M(lambda d: d.polygon([(770, 360), (798, 356), (824, 372), (800, 379)], fill=255))
put(eye, np.broadcast_to(np.array((232, 196, 52), np.float32), (N, N, 3)), shadow=False)
pupil = M(lambda d: d.ellipse([EYE[0] - 3, EYE[1] - 9, EYE[0] + 4, EYE[1] + 9], fill=255)) * eye
put(pupil, np.zeros((N, N, 3)) + 8, shadow=False)
lid = M(lambda d: d.line([(766, 359), (800, 352), (828, 370)], fill=255, width=6))
put(lid, np.zeros((N, N, 3)) + 6, shadow=False)

# ---------------------------------------------------------------- inner ruff framing the face (brightest)
mane_row(100, np.linspace(-82, -248, 12), 150, 52, 1.02, bend=(-26, -14))
# ---------------------------------------------------------------- forearm + paw gripping the edge
arm = M(lambda d: (d.ellipse([668, 690, 822, 900], fill=255),
                   d.ellipse([720, 830, 975, 975], fill=255)))
arm = np.clip(gaussian_filter(arm, 9) * 1.8 - 0.4, 0, 1)
ah = dome(arm, 75) + streaks(arm, 700, 18, lambda x, y: 80 if y < 850 else 10, 20, 3, 1.6)
toes = [(800, 878), (850, 880), (897, 892), (938, 914)]
for (x, y) in toes:
    ah += blob(x, y, 30, 26, 14) * arm
sep = M(lambda d: [d.line([(x + 25, y - 18), (x + 18, y + 40)], fill=255, width=5) for (x, y) in toes[:3]])
ah -= gaussian_filter(sep, 1.5) * arm * 10
put(arm, light(ah, FUR, ks=0.35, gloss=16, kr=0.9))
for (x, y) in toes:
    P = [(x + 8, y + 40), (x + 34, y + 70), (x + 28, y + 112)]
    c = M(lambda d: stroke(d, P, lambda t: 11 * (1 - t) ** 0.9 + 0.5))
    tipdark = np.clip((np.mgrid[0:N, 0:N][0] - (y + 70)) / 40, 0, 1)[..., None]
    alb = IVORY * (1 - tipdark * 0.7)
    put(c, light(dome(c, 7), alb, amb=0.22, ks=0.6, gloss=28, kr=0.5), shadow=False)

# ---------------------------------------------------------------- outline + finish
solid = alpha > 0.4
ol = binary_dilation(solid, iterations=4) & ~solid
ol = gaussian_filter(ol.astype(np.float32), 0.8)
canvas = canvas * (1 - ol[..., None]) + np.array((4, 4, 7), np.float32) * ol[..., None]
alpha = np.maximum(alpha, ol)
canvas = np.clip(canvas * 1.05, 0, 255)

rgba = np.dstack([canvas, alpha * 255]).astype(np.uint8)
big = Image.fromarray(rgba, "RGBA"); big.save(f"{OUT}/lion_1024.png")
big.resize((256, 256), Image.LANCZOS).save(f"{OUT}/Lion.tga", format="TGA", rle=False)

# red eye glow (additive layer)
yy, xx = np.mgrid[0:N, 0:N]
r = np.sqrt((xx - EYE[0]) ** 2 + ((yy - EYE[1]) / 0.75) ** 2)
g = np.exp(-(r / 15) ** 2) + 0.55 * np.exp(-(r / 44) ** 2)
g += 0.55 * np.exp(-((yy - EYE[1]) / 4.5) ** 2) * np.exp(-((xx - EYE[0]) / 75) ** 2)
g = np.clip(g, 0, 1)
core = np.exp(-(r / 7) ** 2)
glow = np.dstack([np.full((N, N), 255.0), 38 + core * 200, 34 + core * 180, g * 255]).astype(np.uint8)
gi = Image.fromarray(glow, "RGBA"); gi.save(f"{OUT}/eyes_1024.png")
gi.resize((256, 256), Image.LANCZOS).save(f"{OUT}/LionEyes.tga", format="TGA", rle=False)
print("eye", EYE)

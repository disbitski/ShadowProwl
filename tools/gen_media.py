import sys, math
from PIL import Image, ImageDraw, ImageFilter
out = sys.argv[1]

def save_tga(im, path):
    im.save(path, format="TGA", rle=False)

# 1) Veil: soft-edged rounded rect, white + alpha (tinted in game). 9-sliced with 32px margins.
S, F = 128, 30
im = Image.new("RGBA", (S, S))
px = im.load()
for y in range(S):
    for x in range(S):
        dx = max(F - x, 0, x - (S - 1 - F))
        dy = max(F - y, 0, y - (S - 1 - F))
        d = math.hypot(dx, dy) / F
        t = max(0.0, 1.0 - d)
        a = t * t * (3 - 2 * t)  # smoothstep
        px[x, y] = (255, 255, 255, int(255 * a))
save_tga(im, f"{out}/Veil.tga")

# 2) Line: thin horizontal glow, tapered at both ends.
W, H = 256, 16
im = Image.new("RGBA", (W, H))
px = im.load()
for y in range(H):
    gy = math.exp(-((y - (H - 1) / 2) ** 2) / (2 * 2.2 ** 2))
    for x in range(W):
        u = x / (W - 1)
        gx = math.sin(math.pi * u) ** 0.8
        px[x, y] = (255, 255, 255, int(255 * gy * gx))
save_tga(im, f"{out}/Line.tga")

# 3) Claw: three tapered war-paint slashes (white, tinted crimson in game).
B = 512
big = Image.new("L", (B, B), 0)
d = ImageDraw.Draw(big)
def stroke(p0, p1, p2, wmax):
    steps = 400
    for i in range(steps + 1):
        t = i / steps
        x = (1-t)**2*p0[0] + 2*(1-t)*t*p1[0] + t*t*p2[0]
        y = (1-t)**2*p0[1] + 2*(1-t)*t*p1[1] + t*t*p2[1]
        r = wmax * (math.sin(math.pi * min(1, t * 1.1)) ** 0.7) * (1 - 0.35 * t)
        d.ellipse([x - r, y - r, x + r, y + r], fill=255)
for k, off in enumerate((-120, 0, 120)):
    stroke((150 + off, 60), (230 + off, 250), (330 + off, 450), 26 - 3 * abs(k - 1))
big = big.filter(ImageFilter.GaussianBlur(5))
alpha = big.resize((128, 128), Image.LANCZOS)
im = Image.new("RGBA", (128, 128), (255, 255, 255, 0))
im.putalpha(alpha)
save_tga(im, f"{out}/Claw.tga")
print("ok")

import sys, os, struct
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tga
from stars import write_tga

raw, out_tga, out_png = sys.argv[1], sys.argv[2], sys.argv[3]
W = H = 1254
b = open(raw, "rb").read()

def px(x, y):
    i = (y * W + x) * 4
    return b[i + 2], b[i + 1], b[i]

# Find the gold frame: the first column/row from each side that is clearly bright.
def bright(p): return p[0] > 120 and p[1] > 80
mid = H // 2
left = next(x for x in range(W) if bright(px(x, mid)))
right = next(x for x in range(W - 1, -1, -1) if bright(px(x, mid)))
top = next(y for y in range(H) if bright(px(W // 2, y)))
bottom = next(y for y in range(H - 1, -1, -1) if bright(px(W // 2, y)))
print("frame", left, right, top, bottom)
x0, y0 = left, top
size = max(right - left, bottom - top) + 1

N = int(sys.argv[4]) if len(sys.argv) > 4 else 64
rows = []
for oy in range(N):
    row = []
    ya, yb = y0 + oy * size / N, y0 + (oy + 1) * size / N
    for ox in range(N):
        xa, xb = x0 + ox * size / N, x0 + (ox + 1) * size / N
        r = g = bl = 0.0
        n = 0
        for y in range(int(ya), max(int(ya) + 1, int(yb))):
            for x in range(int(xa), max(int(xa) + 1, int(xb))):
                if 0 <= x < W and 0 <= y < H:
                    p = px(x, y)
                    r += p[0]; g += p[1]; bl += p[2]; n += 1
        row.append((int(r / n + 0.5), int(g / n + 0.5), int(bl / n + 0.5), 255))
    rows.append(row)
write_tga(out_tga, rows)
# preview, 4x
Z = 4
big = [[rows[y // Z][x // Z] for x in range(N * Z)] for y in range(N * Z)]
tga.write_png(out_png, big)

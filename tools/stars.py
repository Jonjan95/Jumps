import math, struct, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tga
N, SS = 64, 4
LIGHT = (-0.53, -0.85)


def star_poly(n, R, r, rot=-math.pi / 2, cx=0.0, cy=0.0):
    pts = []
    for i in range(2 * n):
        a = rot + i * math.pi / n
        rad = R if i % 2 == 0 else r
        pts.append((cx + rad * math.cos(a), cy + rad * math.sin(a)))
    return pts


def inside(pts, x, y):
    c = False
    j = len(pts) - 1
    for i in range(len(pts)):
        xi, yi = pts[i]
        xj, yj = pts[j]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
            c = not c
        j = i
    return c


def dist(pts, x, y):
    best = 9.0
    j = len(pts) - 1
    for i in range(len(pts)):
        ax, ay = pts[j]
        bx, by = pts[i]
        dx, dy = bx - ax, by - ay
        t = ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy)
        t = 0 if t < 0 else 1 if t > 1 else t
        d = math.hypot(x - ax - t * dx, y - ay - t * dy)
        if d < best:
            best = d
        j = i
    return best


def mix(a, b, t):
    t = 0 if t < 0 else 1 if t > 1 else t
    return tuple(a[k] + (b[k] - a[k]) * t for k in range(3))


def over(dst, src, a):
    if a <= 0:
        return dst
    da = dst[3]
    oa = a + da * (1 - a)
    if oa <= 0:
        return (0, 0, 0, 0)
    return tuple((src[k] * a + dst[k] * da * (1 - a)) / oa for k in range(3)) + (oa,)


def facet_star(px, x, y, pts, cx, cy, pal, outline, ow):
    # pal = (dark, mid, light, shine)
    d = dist(pts, x, y)
    if d < ow * 0.5:
        return over(px, outline, 1.0)
    if not inside(pts, x, y):
        return px
    n = len(pts)
    ang = math.atan2(y - cy, x - cx)
    col = pal[1]
    for i in range(n):
        ax, ay = pts[i]
        bx, by = pts[(i + 1) % n]
        a0 = math.atan2(ay - cy, ax - cx)
        a1 = math.atan2(by - cy, bx - cx)
        da = (ang - a0) % (2 * math.pi)
        span = (a1 - a0) % (2 * math.pi)
        if da <= span:
            tip = pts[i] if i % 2 == 0 else pts[(i + 1) % n]
            inner = pts[(i + 1) % n] if i % 2 == 0 else pts[i]
            rx, ry = tip[0] - cx, tip[1] - cy
            L = math.hypot(rx, ry)
            rx, ry = rx / L, ry / L
            vx, vy = inner[0] - cx, inner[1] - cy
            side = vx * (-ry) + vy * rx
            nx, ny = (-ry, rx) if side > 0 else (ry, -rx)
            b = nx * LIGHT[0] + ny * LIGHT[1]
            if b >= 0:
                col = mix(pal[1], pal[2], b * 1.15)
            else:
                col = mix(pal[1], pal[0], -b * 1.15)
            break
    s = max(0.0, 1 - math.hypot(x - cx + 0.10, y - cy + 0.14) / 0.42)
    col = mix(col, pal[3], s * s * 0.55)
    col = mix(col, outline, max(0.0, 1 - (d - ow * 0.5) / 0.035) * 0.35)
    return over(px, col, 1.0)


def render(spec):
    acc = [[[0.0, 0.0, 0.0, 0.0] for _ in range(N)] for _ in range(N)]
    cx, cy = 0.0, spec.get("cy", 0.04)
    star = star_poly(5, spec["R"], spec["R"] * 0.42, cx=cx, cy=cy)
    bursts = []
    for key in ("burst2", "burst"):
        b = spec.get(key)
        if b:
            poly = star_poly(b["n"], b["R"], b["r"], rot=-math.pi / 2 + b.get("rot", math.pi / b["n"]), cx=cx, cy=cy)
            bursts.append((b, poly))
    M = N * SS
    for sy in range(M):
        y = (sy + 0.5) / M * 2 - 1
        for sx in range(M):
            x = (sx + 0.5) / M * 2 - 1
            px = (0, 0, 0, 0)
            rad = math.hypot(x - cx, y - cy)
            g = spec.get("glow")
            if g:
                if g.get("shape") == "ring":
                    d = max(0.0, rad - g["start"])
                else:
                    d = 0.0 if inside(star, x, y) else dist(star, x, y)
                a = max(0.0, 1 - d / g["r"])
                px = over(px, g["c"], g["a"] * a * a)
            for b, poly in bursts:
                d = dist(poly, x, y)
                if d < 0.022:
                    px = over(px, b["edge"], 1.0)
                elif inside(poly, x, y):
                    px = over(px, mix(b["c1"], b["c0"], rad / b["R"]), 1.0)
            r = spec.get("ring")
            if r:
                R0, w = r["R"], r["w"]
                if rad < R0 + w + 0.02:
                    if rad < R0:
                        px = over(px, mix(r["disc1"], r["disc0"], rad / R0), 1.0)
                    elif rad < R0 + 0.02 or rad > R0 + w:
                        px = over(px, r["edge"], 1.0)
                    else:
                        b = ((x - cx) * LIGHT[0] + (y - cy) * LIGHT[1]) / max(rad, 1e-6)
                        px = over(px, mix(r["c0"], r["c1"], 0.5 + 0.5 * b), 1.0)
                for (dx, dy, dr) in r.get("dots", ()):
                    if math.hypot(x - cx - dx, y - cy - dy) < dr:
                        px = over(px, r["dotc"], 0.95)
            px = facet_star(px, x, y, star, cx, cy, spec["pal"], spec["outline"], 0.045)
            c = acc[sy // SS][sx // SS]
            c[0] += px[0] * px[3]
            c[1] += px[1] * px[3]
            c[2] += px[2] * px[3]
            c[3] += px[3]
    rows = []
    for yy in range(N):
        row = []
        for xx in range(N):
            r, g, b, a = acc[yy][xx]
            if a <= 0:
                row.append((0, 0, 0, 0))
            else:
                row.append((int(r / a + 0.5), int(g / a + 0.5), int(b / a + 0.5), int(a / (SS * SS) * 255 + 0.5)))
        rows.append(row)
    return rows


def write_tga(path, rows):
    h, w = len(rows), len(rows[0])
    out = bytearray(struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 8))
    for row in reversed(rows):
        for r, g, b, a in row:
            out += bytes((min(255, b), min(255, g), min(255, r), min(255, a)))
    out += b"\0" * 8 + b"TRUEVISION-XFILE.\0"
    open(path, "wb").write(out)


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


SPECS = {
    # Emerald: a green star with a soft glow
    5: dict(R=0.80, pal=(rgb("0b6b3a"), rgb("22b866"), rgb("8df0b4"), rgb("e6fff0")), outline=rgb("04351c"),
            glow=dict(c=rgb("3dff8f"), a=0.75, r=0.20)),
    # Sapphire: a blue star in a silver ring
    6: dict(R=0.70, cy=0.0, pal=(rgb("123f9c"), rgb("2f7de6"), rgb("9fd0ff"), rgb("eef7ff")), outline=rgb("081f52"),
            ring=dict(R=0.76, w=0.13, c0=rgb("6f7f96"), c1=rgb("f2f6fb"), edge=rgb("2a3342"),
                      disc0=rgb("0a1430"), disc1=rgb("16264f"))),
    # Amethyst: a purple star on a second, darker star
    7: dict(R=0.70, cy=0.02, pal=(rgb("5a1f96"), rgb("9a4be0"), rgb("dcb0ff"), rgb("f8eeff")), outline=rgb("2b0d4d"),
            burst=dict(n=5, R=0.96, r=0.50, c0=rgb("4a1a8c"), c1=rgb("c06bff"), edge=rgb("230a42")),
            glow=dict(c=rgb("b060ff"), a=0.5, r=0.14)),
    # Ruby: a red star in a gold ring with gold points
    8: dict(R=0.62, cy=0.0, pal=(rgb("8f0f1c"), rgb("e0263a"), rgb("ff9aa0"), rgb("fff0f0")), outline=rgb("47060d"),
            burst=dict(n=8, R=0.98, r=0.74, rot=0, c0=rgb("c9860f"), c1=rgb("ffe27a"), edge=rgb("6b4306")),
            ring=dict(R=0.66, w=0.11, c0=rgb("c9860f"), c1=rgb("fff0a0"), edge=rgb("5e3a05"),
                      disc0=rgb("2a0508"), disc1=rgb("5a0c14"))),
    # Diamond: an icy white star on two layers of ice-blue points
    9: dict(R=0.74, cy=0.02, pal=(rgb("6fb4d6"), rgb("c4ecfb"), rgb("ffffff"), rgb("ffffff")), outline=rgb("1d5878"),
            burst=dict(n=5, R=0.98, r=0.40, c0=rgb("5fd0ff"), c1=rgb("e8fbff"), edge=rgb("1a6890")),
            burst2=dict(n=10, R=0.80, r=0.50, rot=math.pi / 10, c0=rgb("2a8fc4"), c1=rgb("a8e8ff"), edge=rgb("155a80")),
            glow=dict(c=rgb("8fe6ff"), a=0.6, r=0.12)),
    # Celestial: a gold star on a night sky, gold ring, pink-white rays
    10: dict(R=0.61, cy=0.0, pal=(rgb("a894e6"), rgb("ece4ff"), rgb("ffffff"), rgb("ffffff")), outline=rgb("2c1d6e"),
             burst=dict(n=12, R=0.99, r=0.76, rot=0, c0=rgb("ff7ad9"), c1=rgb("fff0ff"), edge=rgb("7a2a8a")),
             ring=dict(R=0.66, w=0.10, c0=rgb("d09a20"), c1=rgb("fff6c0"), edge=rgb("4a2c06"),
                       disc0=rgb("1a0a4a"), disc1=rgb("3a2aa8"),
                       dots=((-0.40, -0.34, 0.035), (0.44, -0.24, 0.03), (0.36, 0.40, 0.035),
                             (-0.44, 0.30, 0.028), (0.02, -0.56, 0.026)),
                       dotc=rgb("ffffff"))),
}

# No rings: the ringed looks redrawn as a star on rays.
SPECS[6] = dict(R=0.74, cy=0.02, pal=(rgb("123f9c"), rgb("2f7de6"), rgb("9fd0ff"), rgb("eef7ff")), outline=rgb("081f52"),
    burst=dict(n=8, R=0.98, r=0.34, rot=math.pi / 8, c0=rgb("7f8fa8"), c1=rgb("f6f9fd"), edge=rgb("2a3342")),
    glow=dict(c=rgb("5aa0ff"), a=0.55, r=0.13))
SPECS[8] = dict(R=0.72, cy=0.02, pal=(rgb("8f0f1c"), rgb("e0263a"), rgb("ff9aa0"), rgb("fff0f0")), outline=rgb("47060d"),
    burst=dict(n=8, R=0.98, r=0.54, rot=math.pi / 8, c0=rgb("c9860f"), c1=rgb("fff0a0"), edge=rgb("5e3a05")),
    glow=dict(c=rgb("ffc040"), a=0.5, r=0.10))
SPECS[10] = dict(R=0.70, cy=0.02, pal=(rgb("a894e6"), rgb("ece4ff"), rgb("ffffff"), rgb("ffffff")), outline=rgb("2c1d6e"),
    burst=dict(n=12, R=0.86, r=0.56, rot=math.pi / 12, c0=rgb("3a2aa8"), c1=rgb("8f7dff"), edge=rgb("1a0a4a")),
    burst2=dict(n=12, R=0.99, r=0.60, rot=0, c0=rgb("ff7ad9"), c1=rgb("fff0ff"), edge=rgb("7a2a8a")),
    glow=dict(c=rgb("ff9ae8"), a=0.5, r=0.10))

# Gold (tier 3) without its ring: a gold star with a warm glow.
SPECS[3] = dict(R=0.80, pal=(rgb("a8690c"), rgb("f0b422"), rgb("ffe884"), rgb("fffbe0")), outline=rgb("5a3604"),
    glow=dict(c=rgb("ffcf3a"), a=0.8, r=0.20))

if __name__ == "__main__":
    outdir = sys.argv[1]
    which = [int(a) for a in sys.argv[2:]] or sorted(SPECS)
    for t in which:
        write_tga(os.path.join(outdir, "tier%d.tga" % t), render(SPECS[t]))
        print("tier", t)

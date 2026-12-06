import struct, zlib
def read_tga(path):
    b = open(path, 'rb').read()
    idlen, cmap, typ = b[0], b[1], b[2]
    w, h, bpp, desc = struct.unpack('<HHBB', b[12:18])
    assert bpp == 32, bpp
    off = 18 + idlen
    n = w * h
    px = []
    if typ == 2:
        for i in range(n):
            bl, g, r, a = b[off+4*i:off+4*i+4]; px.append((r, g, bl, a))
    elif typ == 10:
        while len(px) < n:
            c = b[off]; off += 1
            cnt = (c & 127) + 1
            if c & 128:
                bl, g, r, a = b[off:off+4]; off += 4
                px.extend([(r, g, bl, a)] * cnt)
            else:
                for _ in range(cnt):
                    bl, g, r, a = b[off:off+4]; off += 4
                    px.append((r, g, bl, a))
    else:
        raise ValueError(typ)
    rows = [px[y*w:(y+1)*w] for y in range(h)]
    if not (desc & 0x20): rows.reverse()
    return w, h, rows, typ, desc
def write_png(path, rows):
    h, w = len(rows), len(rows[0])
    raw = b''.join(b'\x00' + bytes(v for p in row for v in p) for row in rows)
    def chunk(t, d): return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 6, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(raw)) + chunk(b'IEND', b''))
def sheet(paths, out, scale=3, bg=(40, 36, 30)):
    tiles = []
    for p in paths:
        w, h, rows, typ, desc = read_tga(p)
        tiles.append(rows)
    pad = 6
    W = len(tiles) * (w * scale + pad) + pad
    H = h * scale + 2 * pad
    img = [[(bg[0], bg[1], bg[2], 255)] * W for _ in range(H)]
    img = [list(r) for r in img]
    for i, rows in enumerate(tiles):
        ox = pad + i * (w * scale + pad)
        for y in range(h * scale):
            for x in range(w * scale):
                r, g, b, a = rows[y // scale][x // scale]
                br, bgc, bb, _ = img[pad + y][ox + x]
                img[pad + y][ox + x] = ((r*a + br*(255-a))//255, (g*a + bgc*(255-a))//255, (b*a + bb*(255-a))//255, 255)
    write_png(out, img)
if __name__ == '__main__':
    import sys
    for p in sys.argv[2:]:
        w, h, rows, typ, desc = read_tga(p); print(p, w, h, 'type', typ, 'desc', desc)
    sheet(sys.argv[2:], sys.argv[1])

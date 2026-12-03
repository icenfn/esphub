#!/usr/bin/env python3
"""纯 stdlib 生成 ESPhub 新图标（不依赖 PIL）。

设计：深绿渐变圆角底 + 一枚芯片（薄荷色 4x4 引脚、深色 die）+ 向下写入箭头 + 底部总线条。
刻意不复用原版的闪电标志。
"""
import os
import struct
import zlib

BG_TOP = (11, 59, 46)
BG_BOT = (4, 26, 20)
MINT = (110, 231, 183)
MINT_DIM = (52, 168, 128)
DIE = (8, 40, 31)
WHITE = (240, 253, 247)


def new(size):
    return [[(0, 0, 0, 0)] * size for _ in range(size)]


def put(px, x, y, rgba, alpha=1.0):
    size = len(px)
    if x < 0 or y < 0 or x >= size or y >= size or alpha <= 0:
        return
    cur = px[y][x]
    a = min(1.0, alpha * (cur[3] / 255.0)) if cur[3] == 0 else alpha
    if cur[3] == 0:
        px[y][x] = (rgba[0], rgba[1], rgba[2], int(255 * alpha))
        return
    k = alpha
    px[y][x] = (
        int(cur[0] * (1 - k) + rgba[0] * k),
        int(cur[1] * (1 - k) + rgba[2 - 1] * k),
        int(cur[2] * (1 - k) + rgba[2] * k),
        255,
    )


def in_round_rect(x, y, x0, y0, x1, y1, r):
    if x < x0 or x > x1 or y < y0 or y > y1:
        return False
    cx = min(max(x, x0 + r), x1 - r)
    cy = min(max(y, y0 + r), y1 - r)
    return (x - cx) ** 2 + (y - cy) ** 2 <= r * r or (x0 + r <= x <= x1 - r) or (y0 + r <= y <= y1 - r)


def round_rect(px, box, r, color, radius_cover=True):
    x0, y0, x1, y1 = box
    for y in range(int(y0), int(y1) + 1):
        for x in range(int(x0), int(x1) + 1):
            cx = min(max(x, x0 + r), x1 - r)
            cy = min(max(y, y0 + r), y1 - r)
            if (x - cx) ** 2 + (y - cy) ** 2 <= r * r:
                put(px, x, y, color)


def rect(px, box, color):
    x0, y0, x1, y1 = [int(v) for v in box]
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            put(px, x, y, color)


def ring(px, box, r, color, thick):
    x0, y0, x1, y1 = [int(v) for v in box]
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            cx = min(max(x, x0 + r), x1 - r)
            cy = min(max(y, y0 + r), y1 - r)
            d2 = (x - cx) ** 2 + (y - cy) ** 2
            if d2 <= r * r:
                inner = max(0, r - thick)
                if d2 >= inner * inner or x <= x0 + thick or x >= x1 - thick or y <= y0 + thick or y >= y1 - thick:
                    put(px, x, y, color)


def tri(px, p0, p1, p2, color):
    xs = [p[0] for p in (p0, p1, p2)]
    ys = [p[1] for p in (p0, p1, p2)]

    def edge(a, b, x, y):
        return (b[0] - a[0]) * (y - a[1]) - (b[1] - a[1]) * (x - a[0])

    for y in range(int(min(ys)), int(max(ys)) + 1):
        for x in range(int(min(xs)), int(max(xs)) + 1):
            d1 = edge(p0, p1, x + 0.5, y + 0.5)
            d2 = edge(p1, p2, x + 0.5, y + 0.5)
            d3 = edge(p2, p0, x + 0.5, y + 0.5)
            neg = (d1 < 0) or (d2 < 0) or (d3 < 0)
            pos = (d1 > 0) or (d2 > 0) or (d3 > 0)
            if not (neg and pos):
                put(px, x, y, color)


def draw(size):
    px = new(size)
    s = size / 100.0
    # 背景：圆角 + 垂直渐变
    r = 22 * s
    for y in range(size):
        t = y / max(1, size - 1)
        col = (
            int(BG_TOP[0] * (1 - t) + BG_BOT[0] * t),
            int(BG_TOP[1] * (1 - t) + BG_BOT[1] * t),
            int(BG_TOP[2] * (1 - t) + BG_BOT[2] * t),
        )
        for x in range(size):
            cx = min(max(x, r), size - 1 - r)
            cy = min(max(y, r), size - 1 - r)
            if (x - cx) ** 2 + (y - cy) ** 2 <= r * r:
                put(px, x, y, col)
    # 芯片本体：深色圆角方块 + 薄荷描边
    body = (28 * s, 22 * s, 72 * s, 66 * s)
    ring(px, body, 10 * s, MINT, max(2, int(3.2 * s)))
    rect(px, (body[0] + 3 * s, body[1] + 3 * s, body[2] - 3 * s, body[3] - 3 * s), DIE)
    # 4x4 引脚
    pl = 9 * s
    pw = 4.4 * s
    xs = [34 * s, 44 * s, 56 * s, 66 * s]
    for x in xs:
        rect(px, (x, body[1] - pl, x + pw, body[1] + 1 * s), MINT_DIM)
        rect(px, (x, body[3] - 1 * s, x + pw, body[3] + pl), MINT_DIM)
    ys = [30 * s, 40 * s, 50 * s, 60 * s]
    for y in ys:
        rect(px, (body[0] - pl, y, body[0] + 1 * s, y + pw), MINT_DIM)
        rect(px, (body[2] - 1 * s, y, body[2] + pl, y + pw), MINT_DIM)
    # die 内的小方块
    rect(px, (42 * s, 34 * s, 58 * s, 50 * s), (16, 74, 58))
    # 向下箭头：写入
    rect(px, (46.5 * s, 44 * s, 53.5 * s, 74 * s), WHITE)
    tri(px, (38 * s, 74 * s), (62 * s, 74 * s), (50 * s, 88 * s), WHITE)
    # 底部总线条
    rect(px, (20 * s, 92 * s, 80 * s, 95 * s), MINT)
    return px


def write_png(path, px):
    size = len(px)
    raw = bytearray()
    for y in range(size):
        raw.append(0)
        for x in range(size):
            raw.extend(px[y][x])
    def chunk(tag, data):
        c = struct.pack(">I", len(data)) + tag + data
        return c + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
    ihdr = struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)
    out = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(out)


if __name__ == "__main__":
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    sizes = {48: "mipmap-mdpi", 72: "mipmap-hdpi", 96: "mipmap-xhdpi", 144: "mipmap-xxhdpi", 192: "mipmap-xxxhdpi"}
    for size, folder in sizes.items():
        img = draw(size)
        base = os.path.join(root, "android", "app", "src", "main", "res", folder)
        write_png(os.path.join(base, "ic_launcher.png"), img)
        write_png(os.path.join(base, "ic_launcher_round.png"), img)
    write_png(os.path.join(root, "assets", "icon", "ic_launcher_512.png"), draw(512))
    print("icons written")

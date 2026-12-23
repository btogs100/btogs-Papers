#!/usr/bin/env python3
"""Draws the Interactive Mode tools (ui/core/tool-*.png). Needs: pip install cairocffi numpy pillow"""
import math, random, os
import numpy as np, cairocffi as cairo
from PIL import Image, ImageFilter
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ui", "core")

def surf(w, h):
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, w, h); return s, cairo.Context(s)
def to_np(s):
    a = np.ndarray((s.get_height(), s.get_width(), 4), np.uint8, bytes(s.get_data()), strides=(s.get_stride()) and (s.get_stride(), 4, 1)).astype(np.float32) / 255
    al = np.maximum(a[..., 3:], 1e-4)
    return np.concatenate([a[..., 2::-1] / al, a[..., 3:]], -1)
def save(arr, name):
    Image.fromarray((np.clip(arr, 0, 1) * 255 + .5).astype(np.uint8), "RGBA").save(os.path.join(OUT, name)); print(name, arr.shape)
def noise(h, w, cy, cx, seed):
    r = np.random.RandomState(seed)
    im = Image.fromarray((r.rand(max(2, int(cy)), max(2, int(cx))) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
    return np.asarray(im).astype(np.float32) / 255
def fbm(h, w, c, seed, stretch=1.0):
    o, a, t = 0, .5, 0
    for i in range(5): o = o + a * noise(h, w, c * 2 ** i, c * 2 ** i * stretch, seed + i); t += a; a *= .55
    return o / t
def over(dst, src):
    a = src[..., 3:]; b = dst[..., 3:] * (1 - a); t = np.maximum(a + b, 1e-5)
    return np.concatenate([(src[..., :3] * a + dst[..., :3] * b) / t, a + b], -1)
def shadow(arr, blur, dx, dy, op):
    al = Image.fromarray((arr[..., 3] * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(blur))
    al = np.roll(np.asarray(al).astype(np.float32) / 255, (dy, dx), (0, 1)) * op
    s = np.zeros_like(arr); s[..., 3] = al; s[..., :3] = (.06, .05, .08)
    return over(s, arr)

# ---- snowball: packed, dented snow lit from the upper left
def snowball():
    N = 192; y, x = np.mgrid[0:N, 0:N].astype(np.float32); u = (x + .5 - N / 2) / (N / 2 - 6); v = (y + .5 - N / 2) / (N / 2 - 6)
    ang = np.arctan2(v, u); rad = np.sqrt(u * u + v * v)
    edge = 1 - .035 * (np.sin(ang * 5 + 1) * .5 + np.sin(ang * 9 + 4) * .3 + np.sin(ang * 17) * .2 + .6)
    k = rad / edge; z = np.sqrt(np.clip(1 - k * k, 0, 1))
    b = fbm(N, N, 5, 3) * 1.0 + noise(N, N, 60, 60, 9) * .10
    gy, gx = np.gradient(b * 26)
    n = np.stack([u * .95 - gx * .55, v * .95 - gy * .55, z + .12], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
    L = np.array([-.5, -.62, .6]); L /= np.linalg.norm(L)
    d = np.clip((n @ L) * .62 + .42, 0, 1)
    lo, hi = np.array([.52, .63, .82]), np.array([1., 1., 1.])
    c = lo + (hi - lo) * d[..., None] ** .9
    c += (.05 * np.clip(-n @ L, 0, 1) * (rad > .7))[..., None] * np.array([.6, .8, 1.])      # sky light on the dark rim
    sp = np.random.RandomState(5).rand(N, N) > .991; c[sp & (d > .55)] = 1
    save(np.dstack([c, np.clip((1 - k) * (N / 2 - 6) / 1.5 + .5, 0, 1)]), "tool-snowball.png")

def path(c, pts, close=True):
    c.move_to(*pts[0]); [c.line_to(*p) for p in pts[1:]]
    if close: c.close_path()
def rr(c, x, y, w, h, r):
    c.new_sub_path(); c.arc(x + w - r, y + r, r, -math.pi / 2, 0); c.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
    c.arc(x + r, y + h - r, r, math.pi / 2, math.pi); c.arc(x + r, y + r, r, math.pi, 1.5 * math.pi); c.close_path()

# ---- snowman's hat, eyes, carrot, smile. Drawn over a ball that fills the middle 256 px of a 384 x 448 picture
def snowman():
    W, H = 384, 448; s, c = surf(W, H); cx, cy, R = 192, 300, 128
    # hat
    g = cairo.LinearGradient(cx - 90, 0, cx + 90, 0); [g.add_color_stop_rgb(p, *k) for p, k in ((0, (.10, .11, .15)), (.3, (.27, .29, .36)), (.55, (.13, .14, .19)), (1, (.05, .05, .08)))]
    c.save(); c.translate(cx, 0); c.rotate(.07); c.translate(-cx, 0)
    c.move_to(cx - 72, 184); c.curve_to(cx - 66, 120, cx - 78, 70, cx - 76, 46); c.curve_to(cx - 40, 32, cx + 40, 32, cx + 76, 46); c.curve_to(cx + 78, 80, cx + 66, 120, cx + 72, 184); c.close_path(); c.set_source(g); c.fill()
    c.save(); c.translate(cx, 45); c.scale(1, .16); c.arc(0, 0, 75, 0, 7); c.restore(); c.set_source_rgb(.20, .21, .28); c.fill()
    # ribbon in btogsOS cyan + orange
    c.move_to(cx - 71, 176); c.curve_to(cx - 30, 192, cx + 30, 192, cx + 71, 176); c.line_to(cx + 69, 140); c.curve_to(cx + 30, 155, cx - 30, 155, cx - 69, 140); c.close_path()
    g2 = cairo.LinearGradient(cx - 70, 0, cx + 70, 0); [g2.add_color_stop_rgb(p, *k) for p, k in ((0, (0, .48, .56)), (.32, (.10, .86, .95)), (1, (0, .36, .44)))]; c.set_source(g2); c.fill()
    c.save(); c.translate(cx, 186); c.scale(1, .22); c.arc(0, 0, 122, 0, 7); c.restore(); c.set_source(g); c.fill_preserve(); c.set_source_rgba(1, 1, 1, .10); c.set_line_width(2); c.stroke()
    c.restore()
    # coal: eyes and smile
    rnd = random.Random(4)
    def coal(x, y, r):
        path(c, [(x + math.cos(a) * r * rnd.uniform(.82, 1.12), y + math.sin(a) * r * rnd.uniform(.82, 1.12)) for a in [i * 2 * math.pi / 8 for i in range(8)]])
        g = cairo.RadialGradient(x - r * .35, y - r * .4, r * .1, x, y, r * 1.1); g.add_color_stop_rgb(0, .42, .43, .48); g.add_color_stop_rgb(.4, .12, .12, .15); g.add_color_stop_rgb(1, .02, .02, .03); c.set_source(g); c.fill()
    coal(cx - 40, cy - 34, 13); coal(cx + 40, cy - 34, 13)
    for i in range(6):
        a = math.radians(38 + i * 21); coal(cx + math.cos(a) * 66, cy + 2 + math.sin(a) * 60, 7.5)
    # carrot, pointing to the right
    c.move_to(cx - 10, cy - 13); c.curve_to(cx + 30, cy - 14, cx + 70, cy + 4, cx + 104, cy + 18); c.curve_to(cx + 60, cy + 22, cx + 14, cy + 22, cx - 8, cy + 13); c.curve_to(cx - 18, cy + 6, cx - 18, cy - 8, cx - 10, cy - 13); c.close_path()
    g = cairo.LinearGradient(0, cy - 14, 0, cy + 22); g.add_color_stop_rgb(0, 1, .68, .30); g.add_color_stop_rgb(.5, .97, .47, .10); g.add_color_stop_rgb(1, .66, .24, .03); c.set_source(g); c.fill()
    c.set_source_rgba(.5, .18, .02, .55); c.set_line_width(2)
    for x0, l in ((8, 9), (28, 8), (50, 6), (70, 5)): c.move_to(cx + x0, cy - 9 + x0 * .17); c.curve_to(cx + x0 + 3, cy - 6 + x0 * .17, cx + x0 + 3, cy - 4 + x0 * .17, cx + x0 + 1, cy - 9 + l + x0 * .17); c.stroke()
    save(shadow(to_np(s), 5, 4, 6, .35), "tool-snowman.png")

def wood(mask, seed, base, vertical=True, warp=1.0):
    h, w = mask.shape
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    along, across = (y, x) if vertical else (x, y)
    wob = fbm(h, w, 3, seed) * 14 * warp
    grain = .5 + .5 * np.sin((across + wob) * 1.15 + np.sin(along * .012) * 2)
    fine = noise(h, w, h / 40 if vertical else h, w if vertical else w / 40, seed + 3)
    t = .72 + .20 * grain + .20 * (fine - .5)
    return np.clip(np.array(base)[None, None] * t[..., None], 0, 1)
def lit(alpha, blur, strength):
    b = np.asarray(Image.fromarray((alpha * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(blur))).astype(np.float32) / 255
    gy, gx = np.gradient(b); return np.clip(1 + (gx * .8 + gy) * strength * blur, .45, 1.55)

# ---- rake seen from above. The five tines are 72 px apart: 4 gaps = 288 px = 4 x the groove spacing
def rake():
    W, H = 400, 900; cx, by = 200, 90
    img = np.zeros((H, W, 4), np.float32)
    def part(draw, seed, base, vert, blur, st):
        nonlocal img
        s, c = surf(W, H); c.set_source_rgb(1, 1, 1); draw(c); a = to_np(s)[..., 3]
        img = over(img, np.dstack([np.clip(wood(a, seed, base, vert) * lit(a, blur, st)[..., None], 0, 1), a]))
    def tines(c):
        for i in range(-2, 3):
            x = cx + i * 72; path(c, [(x - 9, by - 4), (x + 9, by - 4), (x + 5, by - 58), (x, by - 66), (x - 5, by - 58)]); c.fill()
    part(tines, 5, (.70, .50, .31), True, 4, 1.4)
    def handle(c): rr(c, cx - 12, by - 6, 24, H - by - 40, 11); c.fill()
    part(handle, 11, (.86, .66, .43), True, 6, 1.7)
    def head(c): rr(c, cx - 172, by - 24, 344, 48, 14); c.fill()
    part(head, 21, (.74, .50, .30), False, 7, 1.7)
    # rope lashing where the handle meets the head
    s, c = surf(W, H); c.set_line_width(5.5); c.set_line_cap(cairo.LINE_CAP_ROUND)
    for i in range(7):
        c.set_source_rgb(*((.86, .78, .60) if i % 2 else (.70, .60, .42)))
        c.move_to(cx - 27 + i * 9, by - 26); c.line_to(cx + 27 - i * 9, by + 26); c.stroke()
    for i in range(5): c.set_source_rgb(.80 - .05 * (i % 2), .71 - .05 * (i % 2), .52); c.move_to(cx - 14, by + 32 + i * 6); c.line_to(cx + 14, by + 35 + i * 6); c.stroke()
    img = over(img, to_np(s)); save(shadow(img, 7, 9, 13, .42), "tool-rake.png")

def board():
    W, H = 460, 700; cx, by = 230, 80; img = np.zeros((H, W, 4), np.float32)
    def part(draw, seed, base, vert, blur, st):
        nonlocal img
        s, c = surf(W, H); c.set_source_rgb(1, 1, 1); draw(c); a = to_np(s)[..., 3]
        img = over(img, np.dstack([np.clip(wood(a, seed, base, vert) * lit(a, blur, st)[..., None], 0, 1), a]))
    part(lambda c: (rr(c, cx - 12, by, 24, H - by - 50, 11), c.fill()), 11, (.86, .66, .43), True, 6, 1.7)
    part(lambda c: (rr(c, cx - 206, by - 38, 412, 76, 12), c.fill()), 31, (.80, .60, .38), False, 8, 1.7)
    save(shadow(img, 7, 9, 13, .42), "tool-board.png")

# ---- glass jar with a cloth-and-string neck; drawn over the fireflies inside
def jar():
    W, H = 320, 420; s, c = surf(W, H); cx = 160
    def body():
        c.move_to(cx - 78, 92); c.curve_to(cx - 84, 116, cx - 126, 122, cx - 126, 168); c.line_to(cx - 126, 356); c.curve_to(cx - 126, 392, cx - 104, 402, cx - 78, 402)
        c.line_to(cx + 78, 402); c.curve_to(cx + 104, 402, cx + 126, 392, cx + 126, 356); c.line_to(cx + 126, 168); c.curve_to(cx + 126, 122, cx + 84, 116, cx + 78, 92); c.close_path()
    body(); g = cairo.LinearGradient(cx - 126, 0, cx + 126, 0)
    for p, a in ((0, .46), (.07, .16), (.2, .06), (.8, .05), (.93, .15), (1, .40)): g.add_color_stop_rgba(p, .74, .90, .95, a)
    c.set_source(g); c.fill_preserve(); c.set_source_rgba(.86, .96, 1, .62); c.set_line_width(3); c.stroke()
    c.save(); body(); c.clip()
    g = cairo.LinearGradient(0, 340, 0, 402); g.add_color_stop_rgba(0, .8, .95, 1, 0); g.add_color_stop_rgba(1, .85, .97, 1, .38); c.set_source(g); c.rectangle(0, 330, W, 80); c.fill()
    c.restore()
    # reflections
    c.set_line_cap(cairo.LINE_CAP_ROUND)
    for x, y0, y1, w, a in ((cx - 98, 172, 330, 12, .50), (cx - 78, 176, 236, 5, .32), (cx + 104, 190, 360, 5, .30)):
        g = cairo.LinearGradient(0, y0, 0, y1); g.add_color_stop_rgba(0, 1, 1, 1, a); g.add_color_stop_rgba(1, 1, 1, 1, 0); c.set_source(g); c.set_line_width(w); c.move_to(x, y0); c.line_to(x, y1); c.stroke()
    # glass thread and open rim
    for y in (66, 80): rr(c, cx - 82, y, 164, 10, 5); c.set_source_rgba(.82, .94, .98, .34); c.fill_preserve(); c.set_source_rgba(1, 1, 1, .45); c.set_line_width(1.5); c.stroke()
    c.save(); c.translate(cx, 58); c.scale(1, .15); c.arc(0, 0, 80, 0, 7); c.restore(); c.set_source_rgba(.85, .96, 1, .20); c.fill_preserve(); c.set_source_rgba(.95, 1, 1, .75); c.set_line_width(3); c.stroke()
    # twine
    for i in range(4): c.set_source_rgb(.74 - .10 * (i % 2), .60 - .09 * (i % 2), .39 - .06 * (i % 2)); c.set_line_width(5); c.move_to(cx - 80, 96 + i * 5); c.curve_to(cx - 30, 104 + i * 5, cx + 30, 104 + i * 5, cx + 80, 96 + i * 5); c.stroke()
    c.set_source_rgb(.70, .56, .36); c.set_line_width(4)
    for sx in (-1, 1):
        c.move_to(cx + 34, 110); c.curve_to(cx + 34 + sx * 34, 88, cx + 34 + sx * 42, 124, cx + 34, 112); c.stroke(); c.move_to(cx + 34, 112); c.curve_to(cx + 34 + sx * 8, 132, cx + 34 + sx * 18, 140, cx + 34 + sx * 14, 158); c.stroke()
    save(to_np(s), "tool-jar.png")
snowball(); snowman(); rake(); board(); jar()

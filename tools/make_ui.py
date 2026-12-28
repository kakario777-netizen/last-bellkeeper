# UI 틀(늘려도 모서리가 안 뭉개지는 9칸 그림)과 작은 표식을 찍는다: art/ui/<벌>_<이름>.png, art/ui/g_<표식>.png
import numpy as np, os
from PIL import Image
OUT = os.path.join(os.path.dirname(__file__), '..', 'art', 'ui')
H = lambda s, a=255: np.array([int(s[i:i+2], 16) for i in (0, 2, 4)] + [a], float)
def depth(m):  # 테두리에서 몇 점 안쪽인지
    d = np.zeros(m.shape, int); c = m.copy(); p = 0
    while c.any():
        d[c] = p; p += 1
        q = np.pad(c, 1); c = c & q[:-2, 1:-1] & q[2:, 1:-1] & q[1:-1, :-2] & q[1:-1, 2:]
    d[~m] = -1; return d
def lit(m, k):  # 위·왼쪽을 보는 면은 1, 아래·오른쪽은 -1
    q = np.pad(m, k); h, w = m.shape
    up = ~q[0:h, k:k+w]; le = ~q[k:k+h, 0:w]; dn = ~q[2*k:2*k+h, k:k+w]; ri = ~q[k:k+h, 2*k:2*k+w]
    o = np.zeros(m.shape, int); o[dn | ri] = -1; o[up | (le & ~dn)] = 1; return o
def rect(w, h, cut=2):
    y, x = np.mgrid[0:h, 0:w]; m = np.ones((h, w), bool)
    for a, b in ((x, y), (w-1-x, y), (x, h-1-y), (w-1-x, h-1-y)): m &= a + b >= cut
    return m
def cross(n, a):  # 이동판
    y, x = np.mgrid[0:n, 0:n]; lo, hi = (n-a)//2, (n-a)//2 + a
    v = (x >= lo) & (x < hi); h = (y >= lo) & (y < hi); m = v | h
    for cx in (0, n-1):
        for cy in (0, n-1): pass
    for (ex, ey) in ((lo, 0), (hi-1, 0), (lo, n-1), (hi-1, n-1), (0, lo), (0, hi-1), (n-1, lo), (n-1, hi-1)): m &= abs(x-ex) + abs(y-ey) >= 3
    return m
def paint(m, edge, fill, seed=1, grain=0, wood=False, alpha=255, shade=True):
    """edge: 바깥부터 한 점씩 (밝은 면, 어두운 면)"""
    d = depth(m); im = np.zeros(m.shape + (4,)); r = np.random.RandomState(seed); h, w = m.shape
    f = H(fill, alpha); im[m] = f
    if grain:
        n = r.rand(h, w); 
        if wood: # 가로 결
            n = np.repeat(r.rand(h, 1), w, 1) * .7 + np.repeat(r.rand(h, w//6+1), 6, 1)[:, :w] * .3
        im[m, :3] += ((n[m] > .82) * grain - (n[m] < .16) * grain)[:, None]
    k = len(edge)
    if shade:
        im[(d == k), :3] *= .72; im[(d == k+1), :3] *= .88
    for i, (a, b) in enumerate(edge):
        l = lit(m, i+1); im[(d == i) & (l >= 0)] = H(a); im[(d == i) & (l < 0)] = H(b)
    return im
def rivet(im, pts, hi, mid, lo, s=2):
    for (x, y) in pts:
        im[y:y+s, x:x+s] = H(mid); im[y, x] = H(hi); im[y+s-1, x+s-1] = H(lo)
        im[y+s, x:x+s] = H('050409')
def corners(w, o, s): return [(o, o), (w-o-s, o), (o, w-o-s), (w-o-s, w-o-s)]
def plates(im, m, s, a, b, c):  # 모서리 쇠판
    n = im.shape[0]
    for sx in (0, 1):
        for sy in (0, 1):
            for y in range(1, s):
                for x in range(1, s):
                    if x + y >= s + 2: continue
                    X = n-1-x if sx else x; Y = n-1-y if sy else y
                    if not m[Y, X] or x + y < 3: continue
                    im[Y, X] = H(a) if (y == 1 and not sy) or (x == 1 and not sx) else (H(c) if x + y == s + 1 else H(b))
def save(n, im): Image.fromarray(np.clip(im, 0, 255).astype('uint8')).save(f'{OUT}/{n}.png')
os.makedirs(OUT, exist_ok=True)
N = 48; K = '050409'
# ---------- 1. 돌과 쇠
m = rect(N, N, 3)
im = paint(m, [(K, K), ('a19ba6', '5b5563'), ('6f6977', '45404e'), ('4a4553', '332f3b'), (K, K)], '1d1a24', 3, 3); plates(im, m, 10, 'c4bdc6', '7b7482', '2b2732'); rivet(im, corners(N, 4, 2), 'e9e2dc', 'a29aa4', '4a4452'); save('a_win', im)
im = paint(rect(N, N, 2), [(K, K), ('7d7785', '4a4552'), ('4c4755', '35313d'), (K, K)], '1b1822', 5, 2); save('a_plate', im)
im = paint(rect(N, N, 2), [(K, K), ('8b8592', '55505e'), ('38333f', '6a6472'), (K, K)], '26212e', 7, 2); save('a_slot', im)
im = paint(rect(N, N, 2), [(K, K), ('4b4652', '35313b'), ('24202a', '35313b'), (K, K)], '17141c', 7, 1); save('a_off', im)
im = paint(rect(N, N, 2), [(K, K), ('b08a4c', '6d5230'), ('4a3f49', '2c2631')], '39313f', 9, 2); save('a_btn', im)
im = paint(rect(N, N, 2), [(K, K), ('45404c', '322e39')], '1c1922', 9, 1); save('a_btnoff', im)
im = paint(rect(N, N, 2), [(K, K), ('c99a4e', '7c5a30'), ('6b3a2c', '3f211f')], '53302c', 9, 3); save('a_tag', im)
im = paint(rect(N, N, 1), [(K, K), ('0f0d14', '3a3541')], '121017', 2, 0); save('a_inset', im)
m = cross(110, 38); im = paint(m, [(K, K), ('8b8592', '55505e'), ('5a5563', '3b3643'), (K, K)], '26212e', 7, 2); save('a_pad', im)
# ---------- 2. 나무와 양피지
m = rect(N, N, 3)
im = paint(m, [('140b08', '140b08'), ('93683e', '55361f'), ('734c2b', '4a2e1b'), ('5c3b22', '3b2417'), ('1c100b', '1c100b')], '7d6b4c', 3, 5)
d = depth(m); im[d == 5, :3] = H('4e3e2a')[:3]; im[d == 6, :3] = H('645338')[:3]; im[d == 7, :3] = H('716042')[:3]
plates(im, m, 9, 'd8ac5c', '9a7237', '4b3218'); rivet(im, corners(N, 3, 2), 'fbe2a0', 'c8984c', '6b4a22'); save('b_win', im)
im = paint(rect(N, N, 2), [('140b08', '140b08'), ('8a613a', '503320'), ('643f25', '452b1a'), ('180e0a', '180e0a')], '2c1c14', 5, 4, True); save('b_plate', im)
im = paint(rect(N, N, 2), [('140b08', '140b08'), ('a77a48', '5f3f25'), ('4a2f1d', '7d5834'), ('180e0a', '180e0a')], '3a2619', 7, 5, True); save('b_slot', im)
im = paint(rect(N, N, 2), [('140b08', '140b08'), ('56402d', '3a2a1f'), ('2a1c14', '3e2c20'), ('180e0a', '180e0a')], '20150f', 7, 2, True); save('b_off', im)
im = paint(rect(N, N, 2), [('140b08', '140b08'), ('b98a50', '5a3a22'), ('6d4728', '452b1a')], '56371f', 9, 5, True); save('b_btn', im)
im = paint(rect(N, N, 2), [('3a2a1c', '3a2a1c'), ('65513a', '4b3a26')], '5a482f', 9, 2, True); save('b_btnoff', im)
im = paint(rect(N, N, 2), [('140b08', '140b08'), ('e0b25c', '87602c'), ('8a2f2a', '571d1e')], '70262a', 9, 4); save('b_tag', im)
im = paint(rect(N, N, 1), [('4a3822', '4a3822'), ('57462e', '8f7c58')], '6c5b3f', 2, 3); save('b_inset', im)
m = cross(110, 38); im = paint(m, [('140b08', '140b08'), ('a77a48', '5f3f25'), ('6d4728', '452b1a'), ('180e0a', '180e0a')], '3a2619', 7, 5, True); save('b_pad', im)
# ---------- 3. 어둠 속 등불: 틀 없이 어둠에 묻힌다
def veil(m, a, seed, c='0a0810'):
    d = depth(m); im = np.zeros(m.shape + (4,)); y, x = np.mgrid[0:m.shape[0], 0:m.shape[1]]
    im[m] = H(c, a); im[(d == 0) & ((x + y) % 2 == 0)] = H(c, a//3); im[(d == 1) & ((x + y) % 2 == 0)] = H(c, a*2//3); return im
def ticks(im, o, l, c):  # 모서리만 빛나는 짧은 선
    n = im.shape[0]
    for i in range(l):
        for (x, y) in ((o+i, o), (o, o+i), (n-1-o-i, o), (n-1-o, o+i), (o+i, n-1-o), (o, n-1-o-i), (n-1-o-i, n-1-o), (n-1-o, n-1-o-i)): im[y, x] = H(c, 255 - i * 200 // l)
im = veil(rect(N, N, 4), 238, 1); ticks(im, 3, 9, 'e6a94e'); save('c_win', im)
save('c_plate', veil(rect(N, N, 4), 130, 1))
im = veil(rect(N, N, 5), 205, 1, '181420'); ticks(im, 3, 7, 'c98f45'); save('c_slot', im)
im = veil(rect(N, N, 5), 150, 1, '100d16'); ticks(im, 3, 4, '4a4350'); save('c_off', im)
im = veil(rect(N, N, 3), 255, 1, '2a2029'); im[N-3, 4:N-4] = H('b9853f'); im[N-4, 4:N-4] = H('5a3f2c'); save('c_btn', im)
im = veil(rect(N, N, 3), 255, 1, '17131b'); im[N-3, 4:N-4] = H('3b3541'); save('c_btnoff', im)
im = veil(rect(N, N, 3), 255, 1); im[N-2, 3:N-3] = H('c98f45', 200); save('c_tag', im)
save('c_inset', veil(rect(N, N, 3), 255, 1, '050409'))
m = cross(110, 38); im = veil(m, 190, 1, '181420'); save('c_pad', im)
# ---------- 표식(흰색으로 찍고 게임에서 색을 입힌다)
G = {
'map': """
..##......##..
.####....####.
.#..###.##..#.
.#...####...#.
.#....##..#.#.
.#.##.##.##.#.
.#..#.##..#.#.
.#..#.##.##.#.
.#..##.#.#..#.
.#....##....#.
.####.##.####.
.##.######.##.
......##......""",
'bag': """
.....####.....
....##..##....
....#....#....
..##########..
.############.
.##........##.
.##.######.##.
.##.######.##.
.############.
.####....####.
.####.##.####.
.####....####.
.############.
..##########..""",
'menu': """
..............
.############.
.############.
..............
..............
.############.
.############.
..............
..............
.############.
.############.
..............""",
'wait': """
.########.
..#....#..
..#.##.#..
..######..
...####...
....##....
...#..#...
..#.##.#..
..######..
.########.""",
'lock': """
...####...
..##..##..
..#....#..
..#....#..
.########.
.########.
.###..###.
.###..###.
.####.###.
.########.""",
'skull': """
..#####..
.#######.
.#######.
.#..#..#.
.#..#..#.
.###.###.
..#####..
..#.#.#..""",
'moon': """
...###...
..##.....
.##......
.##......
.##......
.###....#
..######.
...####..""",
'stair': """
#........
##.......
####.....
####.....
######...
######...
########.
#########""",
'x': """
##....##
###..###
.######.
..####..
..####..
.######.
###..###
##....##""",
'tri': """
#....
##...
###..
####.
#####
####.
###..
##...
#....""",
'bell': """
......##......
.....####.....
....######....
...###..###...
...##.####....
..###.#####...
..##.######...
..##.#######..
..##.#######..
.###.########.
.############.
##############
.....####.....
......##......""",
}
import re
for n, t in G.items():
    r = t.strip('\n').split('\n'); w = max(map(len, r)); a = np.zeros((len(r), w, 4))
    for y, l in enumerate(r):
        for x, c in enumerate(l):
            if c == '#': a[y, x] = 255
    save('g_' + n, a)

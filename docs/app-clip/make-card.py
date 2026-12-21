# -*- coding: utf-8 -*-
"""앱 클립 카드 그림 1800x1200 — 앱 아이콘의 간장색 바탕 · 한지색 핀 · 붉은 도장 · 노란 별.
친구가 보낸 내 이름을 건 맛집이 지도에 핀 여럿으로 꽂힌 모습. 제목 · 부제는 iOS 가 카드 아래에 그린다. 글자는 넣지 않는다."""
import math
from pathlib import Path
from PIL import Image, ImageDraw

S, W, H = 2, 1800, 1200
SOY, CREAM, STAMP, STAR = (45, 31, 26), (250, 242, 226), (204, 52, 33), (245, 185, 64)
card = Image.new("RGBA", (W * S, H * S), SOY + (255,))

# 흐린 길 몇 줄 — 지도라는 느낌만
roads = Image.new("RGBA", card.size, (0, 0, 0, 0))
d = ImageDraw.Draw(roads)
for pts in [[(0, 820), (520, 700), (980, 760), (1800, 560)], [(300, 0), (420, 420), (380, 1200)], [(1300, 0), (1240, 520), (1420, 1200)]]:
    d.line([(x * S, y * S) for x, y in pts], fill=CREAM + (28,), width=26 * S, joint="curve")
card.alpha_composite(roads)


def star(d, cx, cy, r, fill):
    pts = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        rr = r if i % 2 == 0 else r * 0.45
        pts.append(((cx + rr * math.cos(a)) * S, (cy + rr * math.sin(a)) * S))
    d.polygon(pts, fill=fill)


def pin(cx, top, w, alpha, rings=True):
    layer = Image.new("RGBA", card.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    r = w / 2
    cy = top + r
    fill = CREAM + (alpha,)
    d.ellipse([(cx - r) * S, (cy - r) * S, (cx + r) * S, (cy + r) * S], fill=fill)
    tip = cy + r * 1.62
    ang = math.radians(38)
    d.polygon([((cx - r * math.cos(ang)) * S, (cy + r * math.sin(ang)) * S),
               ((cx + r * math.cos(ang)) * S, (cy + r * math.sin(ang)) * S), (cx * S, tip * S)], fill=fill)
    if rings:
        for rr, wd in [(r * 0.76, r * 0.1), (r * 0.6, r * 0.035)]:
            d.ellipse([(cx - rr) * S, (cy - rr) * S, (cx + rr) * S, (cy + rr) * S], outline=STAMP + (alpha,), width=round(wd * S))
        star(d, cx, cy, r * 0.34, STAR + (alpha,))
    card.alpha_composite(layer)


pin(470, 500, 240, 150)
pin(1330, 420, 260, 150)
pin(900, 300, 460, 255)
card.convert("RGB").resize((W, H), Image.LANCZOS).save(Path(__file__).with_name("card.png"))

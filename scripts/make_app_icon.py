#!/usr/bin/env python3
"""앱 아이콘을 그린다 — 간장색 바탕 · 미색 위치 핀 · 그 안에 찍힌 붉은 도장 · 한가운데 노란 별.

  python3 scripts/make_app_icon.py

세 곳에 바로 쓴다.
- RestaurantMap/AppIcon.icon      iOS · macOS 유리 질감 아이콘(아이콘 컴포저 형식). 층: 별 · 도장 테 · 핀. 다크는 바탕 · 핀 · 테가 따로다
- Assets.xcassets/AppIcon.appiconset   유리 질감이 없는 한 장씩: 기본 · 다크 · 틴트(회색조). 홍보 그림 · 예전 iOS 용
- Assets.xcassets/AppIcon.solidimagestack   visionOS 3단 아이콘(바탕 · 핀과 도장 · 별)

모양과 색은 승인된 시안(1024 정사각 SVG 두 장)과 같다. 별은 도장 원 안에서 위아래 틈이 같게 놓는다.
"""
import json
import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageOps

S = 4                      # 크게 그린 뒤 줄여 가장자리를 매끈하게
N = 1024 * S
ASSETS = Path(__file__).resolve().parent.parent / "RestaurantMap/Assets.xcassets"
CX, CY = 512, 442          # 도장 원의 중심 = 핀 머리의 중심 = 별의 중심
GOLD = "#F5B83D"
LIGHT = {"bg": "#2D1F1A", "pin": "#FBF3E2", "ring": "#C8321E"}
DARK = {"bg": "#17110F", "pin": "#3A2A24", "ring": "#E8553F"}

def rgb(h): return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))
def mask(): return Image.new("L", (N, N), 0)

def bezier(p0, p1, p2, p3, steps=80):
    for i in range(steps + 1):
        t = i / steps; u = 1 - t
        yield (u**3 * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t**3 * p3[0],
               u**3 * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t**3 * p3[1])

def pin():
    """M512 890 C512 890 222 652 222 442 a290 290 0 0 1 580 0 c0 210 -290 448 -290 448 z"""
    pts = list(bezier((512, 890), (512, 890), (222, 652), (222, 442)))
    pts += [(CX + 290 * math.cos(a), CY + 290 * math.sin(a))
            for a in (math.pi + math.pi * i / 180 for i in range(181))]
    pts += list(bezier((802, 442), (802, 652), (512, 890), (512, 890)))
    m = mask(); ImageDraw.Draw(m).polygon([(x * S, y * S) for x, y in pts], fill=255)
    return m

def ring(r, width):
    m = mask(); d = ImageDraw.Draw(m)
    o, i = r + width / 2, r - width / 2
    d.ellipse([(CX - o) * S, (CY - o) * S, (CX + o) * S, (CY + o) * S], fill=255)
    d.ellipse([(CX - i) * S, (CY - i) * S, (CX + i) * S, (CY + i) * S], fill=0)
    return m

def rings():
    """도장 테: 굵은 바깥 테(r 205, 굵기 30)와 가는 안쪽 테(r 166, 굵기 9)."""
    m = ring(205, 30); m.paste(255, (0, 0), ring(166, 9))
    return m

# 별은 위 꼭짓점이 하나, 아래가 둘이라 중심을 맞추면 위로 떠 보인다. 위아래 틈이 같아지게 내린다.
STAR_DROP = 11

def star(R=112, inner=0.45, stroke=16):
    pts = []
    for i in range(10):
        rad = R if i % 2 == 0 else R * inner
        ang = -math.pi / 2 + i * math.pi / 5
        pts.append(((CX + rad * math.cos(ang)) * S, (CY + STAR_DROP + rad * math.sin(ang)) * S))
    m = mask(); d = ImageDraw.Draw(m)
    d.polygon(pts, fill=255)
    # 모서리를 둥글린 굵기 16 의 테 (SVG 의 stroke-linejoin: round)
    d.line(pts + [pts[0]], fill=255, width=stroke * S, joint="curve")
    h = stroke * S / 2
    for x, y in pts: d.ellipse([x - h, y - h, x + h, y + h], fill=255)
    return m

def layer(*parts):
    """(마스크, 색) 들을 투명 바탕 위에 차례로 얹는다."""
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    for m, fill in parts:
        img.paste(Image.new("RGB", (N, N), rgb(fill)), (0, 0), m)
    return img

def save(img, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    img.resize((1024, 1024), Image.LANCZOS).save(path)
    print(path.relative_to(ASSETS.parent.parent))

PIN, RINGS, STAR = pin(), rings(), star()

def flat(c):
    img = Image.new("RGB", (N, N), rgb(c["bg"]))
    for part in (layer((PIN, c["pin"])), layer((RINGS, c["ring"])), layer((STAR, GOLD))):
        img.paste(part, (0, 0), part)
    return img

# 한 장짜리: 기본 · 다크 · 틴트(기본 판을 회색조로 — 색은 시스템이 입힌다)
appicon = ASSETS / "AppIcon.appiconset"
save(flat(LIGHT), appicon / "AppIcon.png")
save(flat(DARK), appicon / "AppIcon-dark.png")
save(ImageOps.grayscale(flat(LIGHT)).convert("RGB"), appicon / "AppIcon-tinted.png")
(appicon / "Contents.json").write_text(json.dumps({
    "images": [
        {"filename": "AppIcon.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"},
        {"appearances": [{"appearance": "luminosity", "value": "dark"}],
         "filename": "AppIcon-dark.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"},
        {"appearances": [{"appearance": "luminosity", "value": "tinted"}],
         "filename": "AppIcon-tinted.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"},
    ],
    "info": {"author": "xcode", "version": 1},
}, indent=2) + "\n")

# visionOS 3단
stack = ASSETS / "AppIcon.solidimagestack"
save(Image.new("RGB", (N, N), rgb(LIGHT["bg"])), stack / "Back.solidimagestacklayer/Content.imageset/Back.png")
save(layer((PIN, LIGHT["pin"]), (RINGS, LIGHT["ring"])), stack / "Middle.solidimagestacklayer/Content.imageset/Middle.png")
save(layer((STAR, GOLD)), stack / "Front.solidimagestacklayer/Content.imageset/Front.png")

# 유리 질감 아이콘 — 위에 적은 묶음이 앞에 온다. 도장 테는 유리로 부풀리지 않고 찍힌 그대로 둔다.
icon = ASSETS.parent / "AppIcon.icon"
for old in (icon / "Assets").glob("*.png"): old.unlink()
save(layer((PIN, LIGHT["pin"])), icon / "Assets/pin.png")
save(layer((PIN, DARK["pin"])), icon / "Assets/pin-dark.png")
save(layer((RINGS, LIGHT["ring"])), icon / "Assets/ring.png")
save(layer((RINGS, DARK["ring"])), icon / "Assets/ring-dark.png")
save(layer((STAR, GOLD)), icon / "Assets/star.png")

def p3(h): return "display-p3:" + ",".join(f"{v / 255:.5f}" for v in rgb(h)) + ",1.00000"
def solid(h):
    return {"linear-gradient": [p3(h), p3(h)],
            "orientation": {"start": {"x": 0.5, "y": 0}, "stop": {"x": 0.5, "y": 1}}}
def group(name, image, dark, glass, shadow, opacity):
    images = [{"value": image}] + ([{"appearance": "dark", "value": dark}] if dark else [])
    return {
        "layers": [{"glass": glass, "image-name-specializations": images, "name": image.split(".")[0]}],
        "lighting": "individual", "name": name,
        "shadow": {"kind": shadow, "opacity": opacity},
        "specular": glass, "translucency": {"enabled": False, "value": 0.5},
    }
(icon / "icon.json").write_text(json.dumps({
    "fill-specializations": [{"value": solid(LIGHT["bg"])}, {"appearance": "dark", "value": solid(DARK["bg"])}],
    "groups": [
        group("별", "star.png", None, True, "layer-color", 0.5),
        group("도장 테", "ring.png", "ring-dark.png", False, "none", 0),
        group("핀", "pin.png", "pin-dark.png", True, "neutral", 0.5),
    ],
    "supported-platforms": {"squares": "shared"},
}, ensure_ascii=False, indent=2) + "\n")
print("RestaurantMap/AppIcon.icon/icon.json")

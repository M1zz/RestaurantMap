#!/usr/bin/env python3
"""docs/famous/index.json 을 다시 만든다 — 앱이 어떤 도시가 있는지, 어디쯤인지 아는 목록.

    python3 scripts/famous-places/build_index.py   # 도시 파일을 고칠 때마다

앱에 실을 사본도 함께 만든다(RestaurantMap/Resources/FamousPlaces/famous-<도시>.json · famous-index.json ·
famous-picks.json, 줄바꿈 없이). 앱은 이것으로 시작하고, 원본(docs/famous)이 바뀐 도시만 내려받는다.

도시 자리는 파일의 center, 없으면 좌표가 있는 집들의 가운데.
"""
import glob, json, os, sys
from collections import Counter

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
DATA = os.path.join(ROOT, "docs", "famous")
BUNDLE = os.path.join(ROOT, "RestaurantMap", "Resources", "FamousPlaces")

cities, picks, bundled = [], [], {}
for f in sorted(glob.glob(os.path.join(DATA, "*.json"))):
    if os.path.basename(f) in ("index.json", "picks.json"):
        continue
    d = json.load(open(f, encoding="utf-8"))
    places = d.get("places") or []
    if not places:
        continue
    c = d.get("center")
    pts = [(p["latitude"], p["longitude"]) for p in places if p.get("latitude") is not None]
    if isinstance(c, dict) and c.get("latitude") is not None:
        lat, lon = c["latitude"], c["longitude"]
    elif pts:
        lat, lon = sum(a for a, _ in pts) / len(pts), sum(b for _, b in pts) / len(pts)
    else:
        print("✗ 자리 없음:", os.path.basename(f)); sys.exit(1)
    cities.append({
        "slug": d["city"],
        "name": places[0]["city"],
        "country": d.get("country"),
        "language": Counter(p.get("language") or "en" for p in places).most_common(1)[0][0],
        "count": len(places),
        "latitude": round(lat, 4), "longitude": round(lon, 4),
        "updated": d.get("researchedAt", ""),
    })
    # 나라별 추천용 가벼운 목록 — 이름은 현지어와 영어만(앱은 현지 언어 사용자에게만 현지 표기를 보인다)
    for p in places:
        lang = p.get("language") or "en"
        picks.append({
            "id": p["id"], "city": d["city"], "country": d.get("country"), "language": p.get("language"),
            "name": {k: v for k, v in p["name"].items() if k in (lang, "en")},
            "family": p["family"], "depth": p["depth"], "kick": p["kick"], "eye": p.get("eye"),
        })
    bundled[d["city"]] = d
with open(os.path.join(DATA, "index.json"), "w", encoding="utf-8") as o:
    json.dump({"version": 1, "cities": cities}, o, ensure_ascii=False, indent=1); o.write("\n")
print(f"index.json · {len(cities)}개 도시 · {sum(c['count'] for c in cities)}곳")
with open(os.path.join(DATA, "picks.json"), "w", encoding="utf-8") as o:
    json.dump({"version": 1, "places": picks}, o, ensure_ascii=False, separators=(",", ":")); o.write("\n")
print(f"picks.json · {len(picks)}곳 · {os.path.getsize(os.path.join(DATA, 'picks.json')) // 1024}KB")
# 앱에 실을 사본 — 원본과 같은 것을 줄바꿈 없이. 원본에서 사라진 도시는 지운다.
def compact(path, obj):
    with open(path, "w", encoding="utf-8") as o:
        json.dump(obj, o, ensure_ascii=False, separators=(",", ":"))
os.makedirs(BUNDLE, exist_ok=True)
for old in glob.glob(os.path.join(BUNDLE, "famous-*.json")):
    os.remove(old)
for slug, d in bundled.items():
    compact(os.path.join(BUNDLE, f"famous-{slug}.json"), d)
compact(os.path.join(BUNDLE, "famous-index.json"), {"version": 1, "cities": cities})
compact(os.path.join(BUNDLE, "famous-picks.json"), {"version": 1, "places": picks})
size = sum(os.path.getsize(f) for f in glob.glob(os.path.join(BUNDLE, "famous-*.json")))
print(f"앱에 실을 사본 · {len(bundled)}개 도시 · {size // 1024}KB")

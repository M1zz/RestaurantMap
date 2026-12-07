#!/usr/bin/env python3
"""docs/famous/index.json 을 다시 만든다 — 앱이 어떤 도시가 있는지, 어디쯤인지 아는 목록.

    python3 scripts/famous-places/build_index.py            # 도시 파일을 고칠 때마다
    python3 scripts/famous-places/build_index.py --starter  # 앱에 싣는 맛보기(온보딩용)도 다시 — 사람이 가끔

도시 자리는 파일의 center, 없으면 좌표가 있는 집들의 가운데.
"""
import glob, json, os, sys
from collections import Counter

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
DATA = os.path.join(ROOT, "docs", "famous")
STARTER = os.path.join(ROOT, "RestaurantMap", "Resources", "FamousPlaces", "famous-starter.json")

cities, starter, picks = [], [], []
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
    rank = {"high": 0, "medium": 1, "low": 2}
    starter.append(min(places, key=lambda p: (rank.get(p.get("confidence"), 3), p.get("latitude") is None)))
with open(os.path.join(DATA, "index.json"), "w", encoding="utf-8") as o:
    json.dump({"version": 1, "cities": cities}, o, ensure_ascii=False, indent=1); o.write("\n")
print(f"index.json · {len(cities)}개 도시 · {sum(c['count'] for c in cities)}곳")
with open(os.path.join(DATA, "picks.json"), "w", encoding="utf-8") as o:
    json.dump({"version": 1, "places": picks}, o, ensure_ascii=False, separators=(",", ":")); o.write("\n")
print(f"picks.json · {len(picks)}곳 · {os.path.getsize(os.path.join(DATA, 'picks.json')) // 1024}KB")
if "--starter" in sys.argv:
    os.makedirs(os.path.dirname(STARTER), exist_ok=True)
    with open(STARTER, "w", encoding="utf-8") as o:
        json.dump({"city": "starter", "places": starter[:60]}, o, ensure_ascii=False, indent=1); o.write("\n")
    print(f"famous-starter.json · {len(starter[:60])}곳")

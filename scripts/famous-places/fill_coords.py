#!/usr/bin/env python3
"""유명 식당의 빈 좌표 채우기 — 맥에서 돌린다 (클라우드 조사 작업은 좌표를 비워 둔다).

    python3 scripts/famous-places/fill_coords.py            # 빈 곳 모두
    python3 scripts/famous-places/fill_coords.py hong-kong  # 한 도시만

한국 주소: 카카오 주소 검색(도로명 주소 = 건물 좌표) — Config/Secrets.xcconfig 에 KAKAO_REST_API_KEY 가 있을 때만.
그 밖 · 키가 없을 때: Apple 지도(geocode.swift) — 주소 둘레 400m 안에서 가게 이름이 맞는 곳만.
애매하면 비워 둔다(앱이 담을 때 이름 · 주소로 찾는다). 찾은 근거는 research/coords.json 에 남긴다.
"""
import glob, json, math, os, re, subprocess, sys, tempfile, time, urllib.parse, urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
DATA = os.path.join(ROOT, "docs", "famous")
LOG = os.path.join(HERE, "research", "coords.json")


def kakao_key():
    try:
        for line in open(os.path.join(ROOT, "Config", "Secrets.xcconfig"), encoding="utf-8"):
            m = re.match(r"\s*KAKAO_REST_API_KEY\s*=\s*(\S+)", line)
            if m:
                return m.group(1)
    except OSError:
        pass
    return None


def kakao(path, query, key):
    url = f"https://dapi.kakao.com/v2/local/search/{path}.json?" + urllib.parse.urlencode({"query": query})
    req = urllib.request.Request(url, headers={"Authorization": f"KakaoAK {key}"})
    with urllib.request.urlopen(req, timeout=15) as r:
        return json.load(r).get("documents", [])


def korea(place, key):
    """도로명 주소가 한 건물로 떨어질 때만."""
    docs = kakao("address", place["address"], key)
    roads = [d for d in docs if d.get("road_address") and d["road_address"].get("main_building_no")]
    if len(roads) == 1:
        d = roads[0]
        return {"lat": float(d["y"]), "lon": float(d["x"]), "name": d["address_name"], "how": "카카오 도로명 주소"}
    return None


def near(places, hit, km=60):
    """같은 도시에 이미 아는 집이 있으면 그 둘레인가 — 이름만으로 찾으면 다른 나라의 같은 이름이 나온다."""
    known = [p for p in places if p.get("latitude") is not None]
    return not known or any(
        111 * math.hypot(p["latitude"] - hit["lat"], (p["longitude"] - hit["lon"]) * math.cos(math.radians(hit["lat"]))) <= km
        for p in known)


only = set(sys.argv[1:])
files = [f for f in sorted(glob.glob(os.path.join(DATA, "*.json")))
         if os.path.basename(f) != "index.json" and (not only or os.path.basename(f)[:-5] in only)]
key = kakao_key()
log = json.load(open(LOG, encoding="utf-8")) if os.path.exists(LOG) else {}
found, apple = {}, []
for f in files:
    for p in json.load(open(f, encoding="utf-8"))["places"]:
        if p.get("latitude") is not None:
            continue
        if p.get("language") == "ko" and key:
            try:
                hit = korea(p, key)
            except Exception as e:  # noqa: BLE001
                print("✗", p["id"], e); hit = None
            time.sleep(0.15)
            if hit:
                found[p["id"]] = hit; print("✓", p["id"], "←", hit["name"]); continue
        if True:
            n = p["name"]
            names = [n.get(p.get("language") or ""), n.get("en")] + [v for v in n.values()]
            names = list(dict.fromkeys(x for x in names if x))
            apple.append({"id": p["id"], "names": names, "address": p["address"],
                          "city": (p.get("city") or {}).get("en", "")})
if apple:
    with tempfile.TemporaryDirectory() as tmp:
        a, b = os.path.join(tmp, "in.json"), os.path.join(tmp, "out.json")
        json.dump(apple, open(a, "w", encoding="utf-8"), ensure_ascii=False)
        subprocess.run(["swift", os.path.join(HERE, "geocode.swift"), a, b], check=False)
        if os.path.exists(b):
            found.update(json.load(open(b, encoding="utf-8")))
changed = 0
for f in files:
    d = json.load(open(f, encoding="utf-8")); touched = False
    for p in d["places"]:
        h = found.get(p["id"])
        if h and p.get("latitude") is None:
            if not near([q for q in d["places"] if q["id"] not in found], h):
                print("✗", p["id"], "다른 지역이 나와 비워 둠", h["name"]); continue
            p["latitude"], p["longitude"] = round(h["lat"], 6), round(h["lon"], 6)
            log[p["id"]] = h; touched = True; changed += 1
    if touched:
        with open(f, "w", encoding="utf-8") as o:
            json.dump(d, o, ensure_ascii=False, indent=2); o.write("\n")
os.makedirs(os.path.dirname(LOG), exist_ok=True)
json.dump(log, open(LOG, "w", encoding="utf-8"), ensure_ascii=False, indent=2, sort_keys=True)
left = sum(1 for f in files for p in json.load(open(f, encoding="utf-8"))["places"] if p.get("latitude") is None)
print(f"좌표 {changed}곳 채움 · 아직 빈 곳 {left}곳")

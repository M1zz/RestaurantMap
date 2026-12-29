#!/usr/bin/env python3
"""유명 식당 JSON 검사 — docs/famous/<도시>.json (GitHub Pages 로 나가 앱이 필요할 때 내려받는다)

앱(FamousPlace.swift)이 읽는 꼴과 맞는지, 24개 언어(en-GB 는 en 으로 침)가 다 있는지,
식당 id · 같은 집이 파일끼리 겹치지 않는지 본다. 문제가 있으면 0 아닌 값으로 끝난다.

    python3 scripts/validate_famous.py
"""
import datetime
import glob
import json
import math
import os
import sys

ROOT = os.path.join(os.path.dirname(__file__), "..", "docs", "famous")
LANGS = ["ko", "en", "ja", "zh-Hans", "zh-Hant", "th", "vi", "id", "es", "fr", "it", "pt-BR",
         "de", "ru", "cs", "pl", "el", "tr", "nl", "da", "nb", "sv", "fi"]
FAMILY_AXES = {
    "basic": set(),
    "meat": {"doneness", "fat", "meatiness"},
    "seafood": {"aging", "wasabi", "riceSeasoning"},
    "noodle": {"noodleBite", "broth"},
    "sweet": {"sweetness", "heaviness", "acidity"},
    "drink": {"body", "dryness", "drinkAcidity"},
}
REQUIRED = ["id", "language", "name", "city", "cuisine", "symbol", "address", "family",
            "depth", "kick", "confidence", "notes", "signature", "sources"]

# 출처로 세지 않는 곳 — 업소가 돈을 내거나 자리를 신청해 오르는 목록, 이용자 후기 모음 (2026-12-07 표본 대조에서 걸림)
NOT_SOURCES = {
    "ktriptips.com": "K-TRIP TIPS — 관광공사 자료가 아닌 민간 사이트, 쿠폰 · 등록 문의가 있다",
    "top10berlin.de": "Top10 Berlin — 'Top10 Partner werden', 실리는 방식을 밝히지 않는다",
    "mesprestiges.com": "Mes Prestiges — 'Claim your listing' 이 있는 신생 목록",
    # 2026-12-30 에 걸림 — 가게 · 여행을 알려 돈을 버는 곳
    "secretmuenchen.com": "Secret München — 행사 표를 파는 회사(Fever)의 매체",
    "barcelonasecreta.com": "Barcelona Secreta — 행사 표를 파는 회사(Fever)의 매체",
    "easyjet.com": "easyJet — 항공사 홍보 매체",
    "tasteoflisboa.com": "Taste of Lisboa — 음식 투어를 파는 회사",
    "misstamchiak.com": "Miss Tam Chiak — 업소 광고를 받는 블로그",
    "danielfooddiary.com": "Daniel Food Diary — 업소 광고를 받는 블로그",
    "2foodtrippers.com": "2foodtrippers — 협찬 글 · 홍보 캠페인을 파는 블로그",
}
# 같은 회사 매체는 한 곳으로 센다
SAME_PUBLISHER = {
    "foodrepublic.com": "staticmedia", "tastingtable.com": "staticmedia", "mashed.com": "staticmedia",
    "thedailymeal.com": "staticmedia", "chowhound.com": "staticmedia",
    "berliner-zeitung.de": "berlinerverlag", "berliner-kurier.de": "berlinerverlag",
}


def host(url):
    h = url.split("//", 1)[-1].split("/", 1)[0].lower().split(":")[0]
    return h[4:] if h.startswith("www.") else h


def publisher(url):
    """출처로 셀 때의 매체 이름. 세지 않는 곳이면 None."""
    h = host(url)
    for bad in NOT_SOURCES:
        if h == bad or h.endswith("." + bad):
            return None
    # 타베로그: 백명점(award.tabelog.com)만 평가로 친다. 가게 · 후기 페이지는 이용자 글 모음이다
    if h.endswith("tabelog.com") and h != "award.tabelog.com":
        return None
    parts = h.split(".")
    base = ".".join(parts[-3:]) if len(parts) > 2 and parts[-2] in ("co", "com", "or", "ne", "go", "ac") else ".".join(parts[-2:])
    return SAME_PUBLISHER.get(base, base)


errors = []
warnings = []


def err(where, msg):
    errors.append(f"{where}: {msg}")


def full_text(where, field, value):
    if not isinstance(value, dict):
        return err(where, f"{field} 가 언어별 글이 아님")
    missing = [l for l in LANGS if not str(value.get(l, "")).strip()]
    if missing:
        err(where, f"{field} 언어 빠짐: {', '.join(missing)}")


def scale(where, field, v):
    if not isinstance(v, (int, float)) or math.isnan(v) or not 1 <= v <= 5:
        err(where, f"{field} 가 1~5 사이 숫자가 아님: {v!r}")


ids, keys = {}, {}
files = sorted(f for f in glob.glob(os.path.join(ROOT, "*.json")) if os.path.basename(f) not in ("index.json", "picks.json"))
total = 0
for path in files:
    fname = os.path.basename(path)
    try:
        data = json.load(open(path, encoding="utf-8"))
    except Exception as e:  # noqa: BLE001
        err(fname, f"JSON 을 읽지 못함: {e}")
        continue
    places = data.get("places")
    if not isinstance(places, list) or not places:
        err(fname, "places 가 비었거나 없음")
        continue
    for p in places:
        total += 1
        pid = p.get("id", "?")
        where = f"{fname} {pid}"
        for k in REQUIRED:
            if k not in p:
                err(where, f"{k} 없음")
        if pid in ids:
            err(where, f"id 가 {ids[pid]} 와 겹침")
        ids[pid] = fname
        name = p.get("name") or {}
        if not name.get("en"):
            err(where, "name.en 없음")
        lang = p.get("language")
        if lang and lang in LANGS and lang != "en" and not name.get(lang):
            err(where, f"현지 언어({lang}) 이름 없음")
        key = ((name.get("en") or "").strip().lower(), ((p.get("city") or {}).get("en") or "").strip().lower())
        if key in keys:
            err(where, f"같은 집이 {keys[key]} 에 이미 있음")
        keys[key] = where
        full_text(where, "city", p.get("city"))
        full_text(where, "cuisine", p.get("cuisine"))
        full_text(where, "signature", p.get("signature"))
        notes = p.get("notes") or {}
        for l in LANGS:
            n = notes.get(l)
            if not isinstance(n, list) or not (2 <= len(n) <= 4) or not all(str(x).strip() for x in n):
                err(where, f"notes.{l} 가 2~4 문장이 아님")
        if isinstance(notes.get("ko"), list) and isinstance(notes.get("en"), list) and len(notes["ko"]) != len(notes["en"]):
            err(where, "notes 문장 수가 언어마다 다름")
        fam = p.get("family")
        if fam not in FAMILY_AXES:
            err(where, f"family 가 {sorted(FAMILY_AXES)} 중 하나가 아님: {fam!r}")
        scale(where, "depth", p.get("depth"))
        scale(where, "kick", p.get("kick"))
        for ax, v in (p.get("axes") or {}).items():
            if fam in FAMILY_AXES and ax not in FAMILY_AXES[fam]:
                err(where, f"axes.{ax} 는 {fam} 계열 축이 아님")
            scale(where, f"axes.{ax}", v)
        if p.get("eye") not in (None, "ingredient", "technique", "harmony", "personality"):
            err(where, f"eye 가 ingredient · technique · harmony · personality · null 중 하나가 아님: {p.get('eye')!r}")
        if p.get("confidence") not in ("high", "medium", "low"):
            err(where, f"confidence 가 high · medium · low 가 아님: {p.get('confidence')!r}")
        srcs = p.get("sources") or []
        if not srcs or not all(str(s).startswith(("https://", "http://")) for s in srcs):
            err(where, "sources 가 웹 링크가 아니거나 비었음")
        elif len(srcs) < 2:
            err(where, "출처가 하나뿐 — 2곳 이상 읽은 집만 싣는다")
        else:
            pubs = {publisher(s) for s in srcs} - {None}
            if len(pubs) < 2:
                skipped = [s for s in srcs if publisher(s) is None]
                err(where, f"출처로 치는 매체가 {len(pubs)}곳뿐 — 서로 다른 매체 2곳이 필요 (세지 않은 것: {', '.join(host(s) for s in skipped) or '같은 매체'})")
        lat, lon = p.get("latitude"), p.get("longitude")
        if (lat is None) != (lon is None):
            err(where, "위도 · 경도 중 하나만 있음")
        if lat is not None and not (-90 <= lat <= 90 and -180 <= lon <= 180 and (lat, lon) != (0, 0)):
            err(where, f"좌표가 이상함: {lat}, {lon}")
        if not str(p.get("symbol", "")).strip():
            err(where, "symbol 없음")

# 근거 장부 — 2026-12-04 부터 조사한 집은 근거가 있어야 한다 (scripts/famous-places/research/<슬러그>.json)
RESEARCH = os.path.join(os.path.dirname(__file__), "famous-places", "research")
try:
    LEGACY = set(json.load(open(os.path.join(RESEARCH, "legacy-ids.json"), encoding="utf-8")))
except Exception:  # noqa: BLE001
    LEGACY = set()
for path in files:
    fname = os.path.basename(path)
    try:
        data = json.load(open(path, encoding="utf-8"))
    except Exception:  # noqa: BLE001
        continue
    slug = fname[:-len(".json")]
    if data.get("city") != slug:
        err(fname, f"city 가 파일 이름과 다름: {data.get('city')!r}")
    if not (isinstance(data.get("country"), str) and len(data["country"]) == 2 and data["country"].isupper()):
        err(fname, f"country 가 ISO 두 글자(KR · JP …)가 아님: {data.get('country')!r}")
    c = data.get("center")
    has_center = isinstance(c, dict) and isinstance(c.get("latitude"), (int, float)) and isinstance(c.get("longitude"), (int, float))
    if not has_center and not any(p.get("latitude") is not None for p in data.get("places", [])):
        err(fname, "도시 자리를 알 수 없음 — center {latitude, longitude} 를 넣는다")
    epath = os.path.join(RESEARCH, slug + ".json")
    ev = {}
    if os.path.exists(epath):
        try:
            ev = json.load(open(epath, encoding="utf-8"))
        except Exception as e:  # noqa: BLE001
            err(fname, f"근거 장부를 읽지 못함: {e}")
            continue

    def proof(where, label, item, sources, need_date=False):
        if not isinstance(item, dict) or not str(item.get("quote", "")).strip() or not str(item.get("url", "")).startswith("http"):
            return err(where, f"근거 없음: {label} (url · quote)")
        if len(str(item["quote"]).split()) > 40:
            err(where, f"{label} 인용이 너무 김 — 근거가 되는 한두 구절만")
        if sources is not None and item["url"] not in sources:
            err(where, f"{label} 근거 링크가 sources 에 없음")
        if need_date and not str(item.get("date", "")).strip():
            err(where, f"{label} 근거에 날짜 없음")

    for p in data.get("places", []):
        where = f"{fname} {p.get('id')}"
        if p.get("id") in LEGACY:
            continue
        e = ev.get(p.get("id"))
        if not isinstance(e, dict):
            err(where, "근거 장부에 이 집이 없음")
            continue
        srcs = p.get("sources") or []
        proof(where, "오래 인정받음(longevity)", e.get("longevity"), None)
        proof(where, "지금 영업(open)", e.get("open"), None, need_date=True)
        proof(where, "대표 메뉴(signature)", e.get("signature"), srcs)
        proof(where, "주소(address)", e.get("address"), None)
        # 엄격 기준 (2026-12-08) — busan.json 은 다른 조사원이 고치는 중이라 경고로만
        strict = (lambda m: warnings.append(f"{where}: {m}")) if slug == "busan" else (lambda m: err(where, m))
        note_hosts = {host(i["url"]) for i in (e.get("notes") or []) if isinstance(i, dict) and str(i.get("url", "")).startswith("http")}
        baeknyeon = data.get("country") == "KR" and "백년가게" in json.dumps(e.get("longevity") or {}, ensure_ascii=False)
        if p.get("confidence") == "low" and len(note_hosts) < 2 and not baeknyeon:
            strict(f"신뢰도 low 인데 맛 근거 매체가 {len(note_hosts)}곳뿐 — 서로 다른 매체 2곳 또는 (한국) 백년가게 근거가 필요")
        try:
            opened = datetime.date.fromisoformat(str((e.get("open") or {}).get("date", "")))
            researched = datetime.date.fromisoformat(str(data.get("researchedAt", "")))
            if (researched - opened).days > 365:
                strict(f"영업 근거 날짜 {opened} 가 조사한 날 {researched} 보다 12달 넘게 앞섬")
        except ValueError:
            strict(f"영업 근거 날짜 또는 researchedAt 을 YYYY-MM-DD 로 읽지 못함: {(e.get('open') or {}).get('date')!r} · {data.get('researchedAt')!r}")
        n = len((p.get("notes") or {}).get("en") or [])
        en = e.get("notes") or []
        if len(en) != n:
            err(where, f"notes 문장 {n}개인데 근거는 {len(en)}개 — 문장마다 하나씩")
        for i, item in enumerate(en):
            proof(where, f"notes[{i}]", item, srcs)
            if isinstance(item, dict) and item.get("url") and publisher(item["url"]) is None:
                strict(f"notes[{i}] 맛 근거가 출처로 치지 않는 곳: {host(item['url'])}")
        # 널리 알려진 근거(popularity)를 적은 집 = 2026-12-29 뒤 조사분 — 맛 근거는 서로 다른 매체 2곳
        pubs = {publisher(i["url"]) for i in en if isinstance(i, dict) and i.get("url")} - {None}
        if e.get("popularity") and len(pubs) < 2 and not baeknyeon:
            strict(f"맛 근거 매체가 {len(pubs)}곳뿐 — 서로 다른 매체 2곳이 필요")

for w in warnings:
    print("△", w)
for e in errors:
    print("✗", e)
print(f"{len(files)}개 파일 · {total}곳 · 문제 {len(errors)}개 · 살펴볼 것 {len(warnings)}개")
sys.exit(1 if errors else 0)

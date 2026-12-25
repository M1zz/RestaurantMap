#!/usr/bin/env python3
"""친구가 보낸 맛집을 웹에서 보는 화면 docs/friend/index.html 을 만든다.

앱이 보내는 링크는 https://m1zz.github.io/RestaurantMap/friend/#t=…&k=…&s=… 다 (→ ClipInvite.webURL).
안드로이드 · PC 는 여기서 바로 보고, 아이폰 · 아이패드는 '가볼 곳에 담기' 로 앱 클립(앱이 있으면 앱)을 연다.
맛집은 # 뒤에 있어 웹 서버로 가지 않는다.

문구는 앱 번역(xcstrings)과 소개 페이지(docs/site)에서 가져온다. 번역이 바뀌면 다시 돌린다.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
SITE = ROOT / "docs/site"
site = json.loads((SITE / "site.json").read_text())
strings = {}
for name in ("RestaurantMap", "RestaurantMapClip"):
    strings.update(json.loads((ROOT / name / "Localizable.xcstrings").read_text())["strings"])

KEYS = {"title": "친구의 맛집", "meal": "식당", "cafe": "카페", "dessert": "디저트", "score": "%lld점",
        "map": "지도에서 보기", "save": "가볼 곳에 담기", "empty": "친구가 보낸 링크로 열면 맛집이 여기 보여요"}


def text(key, lang):
    if lang == "ko":
        return key
    found = strings[key]["localizations"][lang]
    unit = found.get("stringUnit") or found["variations"]["plural"]["other"]["stringUnit"]
    return unit["value"]


words = {}
for locale in site["locales"]:
    lang = locale["code"]
    words[lang] = {short: text(key, lang) for short, key in KEYS.items()}
    words[lang]["app"] = site["name"][lang]
    words[lang]["get"] = json.loads((SITE / f"{lang}.json").read_text())["hero"]["cta"]

page = (ROOT / "scripts/friend.template.html").read_text()
data = json.dumps(words, ensure_ascii=False, sort_keys=True).replace("</", "<\\/")
out = ROOT / "docs/friend/index.html"
out.parent.mkdir(exist_ok=True)
out.write_text(page.replace("__WORDS__", data).replace("__APPSTORE__", site["appStoreId"]))
print(f"{out.relative_to(ROOT)} · {len(words)}개 언어")

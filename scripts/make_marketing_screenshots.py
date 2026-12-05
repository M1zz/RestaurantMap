#!/usr/bin/env python3
"""App Store 마케팅 스크린샷: 원본 캡처 + 헤드라인 → HTML → 헤드리스 Chrome (appstore-assets 스킬).

사용법: python3 scripts/make_marketing_screenshots.py [--ipad] [언어 ...]   (없으면 전부)
  --ipad  iPad 13" 판: raw/ipad/<언어>/ → marketing/<로케일>/ipad-NN-….png (2064x2752)
          원본은 scripts/capture_ipad_screenshots.sh 가 찍는다. 장면으로 띄울 수 있는 4장만(방문 기록 추가 화면은 뺀다).

자리
  docs/screenshots/raw/<언어>/NN-….png          원본 캡처 (1320x2868, 스토어에 안 올라감)
  docs/screenshots/marketing/<로케일>/NN-….png   제출본 1242x2688 — DeployBar 가 이 폴더를 그대로 올린다
슬라이드마다 배치(layout)를 달리한다: hero-bleed · left-text · text-bottom · flat-rotate · dark
"""
import subprocess, sys, pathlib, tempfile, time

ROOT = pathlib.Path(__file__).resolve().parent.parent
RAW = ROOT / "docs" / "screenshots" / "raw"
OUT = ROOT / "docs" / "screenshots" / "marketing"
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
W, H = 1242, 2688   # 이 계정의 아이폰 제출 규격

# 앱 언어 → App Store 로케일
STORE = {"ko": "ko", "en": "en-US", "en-GB": "en-GB", "ja": "ja", "zh-Hans": "zh-Hans", "zh-Hant": "zh-Hant", "ru": "ru", "es": "es-ES", "de": "de-DE", "fr": "fr-FR", "it": "it", "pt-BR": "pt-BR", "th": "th", "vi": "vi", "cs": "cs", "da": "da", "el": "el", "fi": "fi", "id": "id", "nb": "nb", "nl": "nl-NL", "pl": "pl", "sv": "sv", "tr": "tr"}

# 파일 · 배치 · 언어별 (헤드라인, 보조 문장)
SHOTS = [
    ("01-map.png",          "hero-bleed",  {"ko": ("내가 찾은 맛집<br>지도에 모아요", "순위 핀으로 최고의 맛집이 한눈에"), "en": ("Pin the restaurants<br>you discover", "Your best spots, ranked on the map"), "en-GB": ("Pin the restaurants<br>you discover", "Your best spots, ranked on the map"), "ja": ("見つけたお店を<br>地図に集めよう", "ランキングピンでベストが一目瞭然"), "zh-Hans": ("把你找到的美食<br>收进地图", "排名图钉，最爱一眼看到"), "zh-Hant": ("把你找到的美食<br>收進地圖", "排名圖釘，最愛一眼看到"), "ru": ("Находите рестораны<br>и отмечайте на карте", "Лучшие места видны сразу"), "es": ("Marca en el mapa<br>los sitios que descubres", "Tus mejores sitios, de un vistazo"), "de": ("Entdeckte Restaurants<br>auf die Karte pinnen", "Deine besten Orte auf einen Blick"), "fr": ("Épinglez les restaurants<br>que vous découvrez", "Vos meilleures adresses d’un coup d’œil"), "it": ("Segna sulla mappa<br>i ristoranti che scopri", "I tuoi posti migliori a colpo d’occhio"), "pt-BR": ("Marque no mapa<br>os restaurantes que descobrir", "Seus melhores lugares de relance"), "th": ("ปักหมุดร้านอาหาร<br>ที่คุณค้นพบ", "ร้านที่ดีที่สุดเห็นได้ในพริบตา"), "vi": ("Ghim các quán<br>bạn khám phá", "Quán ngon nhất, thấy ngay"), "cs": ("Označte restaurace,<br>které objevíte", "Nejlepší místa na první pohled"), "da": ("Sæt nåle på de<br>restauranter, du finder", "Dine bedste steder med et blik"), "el": ("Καρφιτσώστε τα εστιατόρια<br>που ανακαλύπτετε", "Τα καλύτερά σας μέρη με μια ματιά"), "fi": ("Merkitse löytämäsi<br>ravintolat kartalle", "Parhaat paikkasi yhdellä silmäyksellä"), "id": ("Sematkan restoran<br>yang kamu temukan", "Tempat terbaikmu terlihat sekilas"), "nb": ("Sett nåler på<br>restaurantene du finner", "De beste stedene dine med ett blikk"), "nl": ("Prik speldjes bij<br>restaurants die je ontdekt", "Je beste plekken in één oogopslag"), "pl": ("Zaznaczaj pinezkami<br>odkryte restauracje", "Najlepsze miejsca jednym spojrzeniem"), "sv": ("Sätt nålar på<br>restauranger du hittar", "Dina bästa ställen med en blick"), "tr": ("Keşfettiğin restoranları<br>haritaya iğnele", "En iyi yerlerin tek bakışta")}),
    ("02-list.png",         "left-text",   {"ko": ("최고의 여섯 곳은<br>따로 모아요", "가본 곳, 가볼 곳까지 목록으로 정리해요"), "en": ("Your top six,<br>kept together", "Visited and Want to Go, neatly listed"), "en-GB": ("Your top six,<br>kept together", "Visited and Want to Go, neatly listed"), "ja": ("ベスト6は<br>別にまとめて", "行った・行きたいもリストで整理"), "zh-Hans": ("最爱的六家<br>单独收藏", "去过、想去，清清楚楚"), "zh-Hant": ("最愛的六家<br>單獨收藏", "去過、想去，清清楚楚"), "ru": ("Шесть лучших —<br>отдельным списком", "Были и хочу пойти — всё по полочкам"), "es": ("Tus seis mejores,<br>juntos", "Visitados y Quiero ir, bien ordenados"), "de": ("Deine Top 6<br>an einem Ort", "Besucht und Wunschliste, übersichtlich"), "fr": ("Vos six meilleurs,<br>réunis à part", "Déjà allé et À tester, bien rangés"), "it": ("I tuoi sei migliori,<br>tutti insieme", "Visitati e Da provare, ben ordinati"), "pt-BR": ("Seus seis melhores,<br>juntos", "Já fui e Quero ir, bem organizados"), "th": ("6 ร้านที่ดีที่สุด<br>แยกไว้ต่างหาก", "เคยไปและอยากไป จัดเป็นระเบียบ"), "vi": ("Sáu quán xuất sắc<br>gom riêng một chỗ", "Đã đến, muốn đến: gọn gàng rõ ràng"), "cs": ("Vašich šest nejlepších<br>pohromadě", "Navštívené i Chci vyzkoušet přehledně"), "da": ("Dine seks bedste<br>samlet et sted", "Besøgt og Vil derhen, overskueligt"), "el": ("Τα έξι καλύτερά σας<br>μαζί", "Έχω πάει και Θέλω να πάω, τακτοποιημένα"), "fi": ("Kuusi parasta<br>samassa paikassa", "Käyty ja Haluan käydä siististi listoina"), "id": ("Enam terbaikmu<br>dikumpulkan sendiri", "Sudah dikunjungi dan Ingin ke sana, rapi"), "nb": ("De seks beste<br>samlet på ett sted", "Besøkt og Vil dit, oversiktlig"), "nl": ("Je zes beste<br>bij elkaar", "Bezocht en Wil ik proeven, overzichtelijk"), "pl": ("Twoje sześć najlepszych<br>w jednym miejscu", "Odwiedzone i Chcę odwiedzić, w porządku"), "sv": ("Dina sex bästa<br>samlade på ett ställe", "Besökt och Vill besöka, överskådligt"), "tr": ("En iyi altı yer<br>bir arada", "Gidilenler ve Gitmek istediklerim düzenli")}),
    ("03-detail.png",       "text-bottom", {"ko": ("갈 때마다 쌓이는<br>맛 기록", "방문 평균과 점수로 진짜 맛집을 가려요"), "en": ("A taste log that<br>grows each visit", "Average scores help you spot true favorites"), "en-GB": ("A taste log that<br>grows each visit", "Average scores help you spot true favourites"), "ja": ("訪れるたびに増える<br>味の記録", "平均点で本当のお気に入りがわかる"), "zh-Hans": ("每次光顾<br>都有味道记录", "平均分帮你认出真正的好店"), "zh-Hant": ("每次光顧<br>都有味道紀錄", "平均分數幫你認出真正的好店"), "ru": ("С каждым визитом<br>растёт журнал вкуса", "Средние оценки выдают лучшие места"), "es": ("Un diario de sabor<br>que crece con cada visita", "La media te muestra tus favoritos de verdad"), "de": ("Ein Geschmacksprotokoll,<br>das mit jedem Besuch wächst", "Durchschnittswerte zeigen echte Favoriten"), "fr": ("Un journal de goût<br>qui grandit à chaque visite", "Les moyennes révèlent vos vrais favoris"), "it": ("Un diario di gusto<br>che cresce a ogni visita", "Le medie svelano i veri preferiti"), "pt-BR": ("Um diário de sabor<br>que cresce a cada visita", "As médias mostram seus favoritos de verdade"), "th": ("บันทึกรสชาติ<br>ที่เพิ่มพูนทุกครั้งที่ไป", "ค่าเฉลี่ยช่วยให้เห็นร้านโปรดตัวจริง"), "vi": ("Nhật ký hương vị<br>dày lên mỗi lần ghé", "Điểm trung bình cho thấy quán yêu thích thật sự"), "cs": ("Deník chutí,<br>který roste s každou návštěvou", "Průměry odhalí skutečné favority"), "da": ("En smagslog, der vokser<br>for hvert besøg", "Gennemsnit afslører de sande favoritter"), "el": ("Ένα ημερολόγιο γεύσεων<br>που μεγαλώνει", "Οι μέσοι όροι δείχνουν τα αληθινά αγαπημένα"), "fi": ("Makuloki, joka kasvaa<br>joka käynnillä", "Keskiarvot paljastavat todelliset suosikit"), "id": ("Catatan rasa yang<br>bertambah tiap kunjungan", "Nilai rata-rata mengungkap favorit sejati"), "nb": ("En smakslogg som vokser<br>for hvert besøk", "Snittene avslører de sanne favorittene"), "nl": ("Een smaaklogboek dat<br>met elk bezoek groeit", "Gemiddelden onthullen je echte favorieten"), "pl": ("Dziennik smaku,<br>który rośnie z każdą wizytą", "Średnie ujawniają prawdziwe ulubione"), "sv": ("En smaklogg som växer<br>för varje besök", "Snittbetyg avslöjar de verkliga favoriterna"), "tr": ("Her ziyarette büyüyen<br>lezzet günlüğü", "Ortalamalar gerçek favorileri gösterir")}),
    ("04-taste-review.png", "flat-rotate", {"ko": ("스테이크는 굽기,<br>라멘은 국물", "음식마다 다른 기준으로 맛을 평가해요"), "en": ("Doneness for steak,<br>broth for ramen", "Rate each food by its own criteria"), "en-GB": ("Doneness for steak,<br>broth for ramen", "Rate each food by its own criteria"), "ja": ("ステーキは焼き加減<br>ラーメンはスープ", "料理ごとに違う基準で味を評価"), "zh-Hans": ("牛排看火候，<br>拉面看汤头", "每种美食，各有各的评价标准"), "zh-Hant": ("牛排看火候，<br>拉麵看湯頭", "每種美食，各有各的評價標準"), "ru": ("Стейк — прожарка,<br>рамен — бульон", "Каждое блюдо по своим критериям"), "es": ("El punto del chuletón,<br>el caldo del ramen", "Cada plato, con sus propios criterios"), "de": ("Beim Steak der Garpunkt,<br>beim Ramen die Brühe", "Jedes Gericht nach eigenen Kriterien"), "fr": ("La cuisson du steak,<br>le bouillon du ramen", "Chaque plat selon ses propres critères"), "it": ("La cottura per la bistecca,<br>il brodo per il ramen", "Ogni piatto con i suoi criteri"), "pt-BR": ("O ponto do bife,<br>o caldo do ramen", "Cada prato com seus critérios"), "th": ("สเต็กดูความสุก<br>ราเมนดูน้ำซุป", "ให้คะแนนอาหารแต่ละอย่างตามเกณฑ์ของมัน"), "vi": ("Bít tết xét độ chín,<br>ramen xét nước dùng", "Mỗi món một tiêu chí chấm riêng"), "cs": ("U steaku propečení,<br>u ramenu vývar", "Každé jídlo podle svých kritérií"), "da": ("Stegegrad til bøffen,<br>bouillon til ramen", "Hver ret efter sine egne kriterier"), "el": ("Ψήσιμο για τη μπριζόλα,<br>ζωμός για το ράμεν", "Κάθε πιάτο με τα δικά του κριτήρια"), "fi": ("Pihvillä kypsyys,<br>ramenilla liemi", "Jokaisella annoksella omat kriteerit"), "id": ("Kematangan untuk steak,<br>kuah untuk ramen", "Setiap hidangan dengan kriterianya sendiri"), "nb": ("Stekegrad for biffen,<br>buljong for ramen", "Hver rett etter sine egne kriterier"), "nl": ("Gaarheid voor de biefstuk,<br>bouillon voor de ramen", "Elk gerecht met eigen criteria"), "pl": ("Wysmażenie steku,<br>bulion ramenu", "Każde danie według własnych kryteriów"), "sv": ("Stekgrad för biffen,<br>buljong för ramen", "Varje rätt efter egna kriterier"), "tr": ("Biftekte pişme,<br>ramende et suyu", "Her yemek kendi ölçütleriyle")}),
    ("05-profile.png",      "dark",        {"ko": ("평가가 쌓이면<br>내 입맛이 보여요", "맛 지도에 내 자리, 입맛 닮은 유명 식당까지"), "en": ("Rate more,<br>and your palate shows", "See your taste map and famous spots that match"), "en-GB": ("Rate more,<br>and your palate shows", "See your taste map and famous spots that match"), "ja": ("評価がたまると<br>好みが見えてくる", "味マップで好みがわかり、似た名店も見つかる"), "zh-Hans": ("评价越多，<br>口味越清晰", "口味地图看清偏好，还能找到口味相近的名店"), "zh-Hant": ("評價越多，<br>口味越清晰", "口味地圖看清偏好，還能找到口味相近的名店"), "ru": ("Оценок больше —<br>вкус заметнее", "Карта вкуса и известные места в вашем стиле"), "es": ("Cuantas más valoraciones,<br>más se ve tu paladar", "Tu mapa de sabor y sitios famosos a tu gusto"), "de": ("Mehr Bewertungen,<br>klareres Profil", "Deine Geschmackskarte und berühmte Lokale, die passen"), "fr": ("Plus de notes,<br>un palais plus net", "Votre carte des saveurs et des adresses célèbres à votre goût"), "it": ("Più voti,<br>palato più chiaro", "La tua mappa del gusto e locali famosi affini"), "pt-BR": ("Quanto mais notas,<br>mais claro seu paladar", "Seu mapa de sabor e lugares famosos do seu gosto"), "th": ("ให้คะแนนมากขึ้น<br>รสนิยมก็ชัดขึ้น", "แผนที่รสชาติของคุณ พร้อมร้านดังที่รสคล้ายกัน"), "vi": ("Chấm càng nhiều,<br>khẩu vị càng rõ", "Bản đồ khẩu vị và các quán nổi tiếng hợp gu bạn"), "cs": ("Čím víc hodnocení,<br>tím jasnější chuť", "Mapa chutí a slavné podniky podle vašeho gusta"), "da": ("Flere bedømmelser,<br>tydeligere smag", "Dit smagskort og kendte steder, der passer til dig"), "el": ("Περισσότερες βαθμολογίες,<br>πιο καθαρό γούστο", "Ο χάρτης γεύσης σας και διάσημα μαγαζιά στο γούστο σας"), "fi": ("Mitä enemmän arvioita,<br>sitä selvempi maku", "Makukarttasi ja kuuluisat paikat makusi mukaan"), "id": ("Makin banyak nilai,<br>selera makin jelas", "Peta rasamu dan restoran terkenal yang cocok"), "nb": ("Flere vurderinger,<br>tydeligere smak", "Smakskartet ditt og kjente steder som passer deg"), "nl": ("Meer beoordelingen,<br>scherpere smaak", "Je smaakkaart en bekende zaken die bij je passen"), "pl": ("Więcej ocen,<br>wyraźniejszy gust", "Twoja mapa smaku i słynne lokale w twoim guście"), "sv": ("Fler betyg,<br>tydligare smak", "Din smakkarta och kända ställen som passar dig"), "tr": ("Puan arttıkça<br>zevkin belirginleşir", "Lezzet haritan ve damak tadına uygun ünlü mekânlar")}),
]

# 색은 헤더·검색 결과 그림(make_creative_assets.py)과 맞춘다.
THEME = dict(bg="#FAF6EE", ink="#1F1A17", sub="#6E645C", dark_bg="#2D1F1A", dark_ink="#FAF6EE",
             dark_sub="#C9BBAA", frame="#1F1A17", rim="#5a4a3e", glow="rgba(200,50,30,.30)")

BASE_CSS = """
* { margin:0; padding:0; box-sizing:border-box; }
html,body { width:%(W)dpx; height:%(H)dpx; overflow:hidden; }
body { background:%(bg)s; font-family:"SF Pro Display", -apple-system, "Hiragino Sans", "PingFang SC", sans-serif; position:relative; }
.headline { font-size:96px; font-weight:800; color:%(ink)s; letter-spacing:-2px; line-height:1.22; text-wrap:balance; }
.sub { font-size:50px; font-weight:500; color:%(sub)s; letter-spacing:-1px; line-height:1.35; text-wrap:balance; }
:lang(ko) .headline, :lang(ko) .sub { word-break:keep-all; }
:lang(ko) body, body:lang(ko) { font-family:"SF Pro Display", "Apple SD Gothic Neo", sans-serif; }
body:lang(zh-Hant) { font-family:"SF Pro Display", "PingFang TC", sans-serif; }
body:lang(ja) { font-family:"SF Pro Display", "Hiragino Sans", sans-serif; }
.phone { background:%(frame)s; border-radius:112px; border:3px solid %(rim)s; padding:24px;
  box-shadow: 60px 90px 120px rgba(0,0,0,.24), 20px 30px 50px rgba(0,0,0,.14); }
.phone img { width:100%%; display:block; border-radius:89px; }
"""

LAYOUTS = {
    "hero-bleed": """
.headline { text-align:center; margin-top:270px; padding:0 70px; }
.sub { text-align:center; margin-top:46px; padding:0 80px; }
.wrap { display:flex; justify-content:center; margin-top:130px; }
.phone { width:970px; }
""",
    "left-text": """
.headline { text-align:left; margin:280px 90px 0 105px; }
.sub { text-align:left; margin:44px 90px 0 109px; }
.wrap { perspective:2600px; perspective-origin:30% 30%; position:absolute; left:290px; top:960px; }
.phone { width:815px; transform:rotateY(16deg) rotateX(2deg); }
""",
    "text-bottom": """
.wrap { perspective:2800px; perspective-origin:50% 40%; display:flex; justify-content:center; margin-top:160px; }
.phone { width:850px; transform:rotateY(-10deg) rotateX(2deg); }
.headline { text-align:center; margin-top:110px; padding:0 70px; }
.sub { text-align:center; margin-top:44px; padding:0 80px; }
""",
    "flat-rotate": """
.headline { text-align:center; margin-top:250px; padding:0 70px; }
.sub { text-align:center; margin-top:46px; padding:0 80px; }
.wrap { position:absolute; left:115px; top:980px; }
.phone { width:980px; transform:rotate(-6deg); }
""",
    "dark": """
body { background:%(dark_bg)s; }
.headline { color:%(dark_ink)s; text-align:center; margin-top:270px; padding:0 70px; }
.sub { color:%(dark_sub)s; text-align:center; margin-top:46px; padding:0 80px; }
.wrap { display:flex; justify-content:center; margin-top:130px; }
.phone { width:900px; border-color:#48484e; box-shadow: 0 0 160px %(glow)s, 40px 70px 110px rgba(0,0,0,.55); }
""",
}

TEXT_FIRST = '<div class="headline">{h}</div><div class="sub">{s}</div><div class="wrap"><div class="phone"><img src="{img}"></div></div>'
PHONE_FIRST = '<div class="wrap"><div class="phone"><img src="{img}"></div></div><div class="headline">{h}</div><div class="sub">{s}</div>'
HTML = '<!doctype html><html lang="{lang}"><head><meta charset="utf-8"><style>{css}</style></head><body>{body}</body></html>'


PREFIX = ""   # 제출본 파일 이름 앞. iPad 판은 "ipad-" (→ use_ipad)


def raw_for(lang, fname):
    p = RAW / lang / fname
    return p if p.exists() else RAW / fname


def main(langs):
    tmp = pathlib.Path(tempfile.mkdtemp())
    vals = dict(THEME, W=W, H=H)
    for lang in langs:
        out_dir = OUT / STORE[lang]
        out_dir.mkdir(parents=True, exist_ok=True)
        for fname, layout, texts in SHOTS:
            h, s = texts[lang]
            src = raw_for(lang, fname)
            assert src.exists(), f"원본 없음: {src}"
            tpl = PHONE_FIRST if layout == "text-bottom" else TEXT_FIRST
            css = BASE_CSS % vals + (LAYOUTS[layout] % vals if "%(" in LAYOUTS[layout] else LAYOUTS[layout])
            html = tmp / f"{lang}-{fname}.html"
            html.write_text(HTML.format(lang=lang, css=css, body=tpl.format(h=h, s=s, img=src.as_uri())), encoding="utf-8")
            out = out_dir / (PREFIX + fname)
            # Chrome 은 그림을 다 쓰고도 안 끝나거나, 아무것도 안 그리고 끝날 때가 있다.
            # 파일이 생기고 크기가 멈추면 다 된 것으로 보고 닫는다. 세 번까지 한다.
            for _ in range(3):
                out.unlink(missing_ok=True)
                proc = subprocess.Popen([CHROME, "--headless=new", f"--screenshot={out}", f"--window-size={W},{H}",
                                         "--force-device-scale-factor=1", "--hide-scrollbars", "--disable-gpu",
                                         "--no-first-run", "--disable-extensions", "--disable-background-networking",
                                         "--virtual-time-budget=3000", "--allow-file-access-from-files",
                                         f"--user-data-dir={tmp / 'chrome'}", html.as_uri()],
                                        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                size, deadline = -1, time.time() + 90
                while time.time() < deadline:
                    time.sleep(1)
                    now = out.stat().st_size if out.exists() else -1
                    if now > 0 and now == size:
                        break
                    if proc.poll() is not None and now <= 0:
                        break
                    size = now
                proc.kill(); proc.wait()
                if out.exists() and out.stat().st_size > 0:
                    break
            else:
                raise SystemExit(f"Chrome 이 그리지 못했다: {out}")
            print("rendered", out.relative_to(ROOT))


# iPad 13" 판. 문구는 아이폰과 같고, 캔버스 · 기기 테두리 · 배치만 다르다.
IPAD_W, IPAD_H = 2064, 2752
IPAD_SHOTS = ["01-map.png", "02-list.png", "03-detail.png", "05-profile.png"]
IPAD_CSS = """
* { margin:0; padding:0; box-sizing:border-box; }
html,body { width:%(W)dpx; height:%(H)dpx; overflow:hidden; }
body { background:%(bg)s; font-family:"SF Pro Display", -apple-system, "Hiragino Sans", "PingFang SC", sans-serif; position:relative; }
.headline { font-size:128px; font-weight:800; color:%(ink)s; letter-spacing:-3px; line-height:1.18; text-wrap:balance; text-align:center; padding:0 150px; }
.sub { font-size:62px; font-weight:500; color:%(sub)s; letter-spacing:-1px; line-height:1.35; text-wrap:balance; text-align:center; padding:0 180px; margin-top:44px; }
:lang(ko) .headline, :lang(ko) .sub { word-break:keep-all; }
:lang(ko) body, body:lang(ko) { font-family:"SF Pro Display", "Apple SD Gothic Neo", sans-serif; }
body:lang(zh-Hant) { font-family:"SF Pro Display", "PingFang TC", sans-serif; }
body:lang(ja) { font-family:"SF Pro Display", "Hiragino Sans", sans-serif; }
.wrap { display:flex; justify-content:center; }
.phone { background:%(frame)s; border-radius:96px; border:3px solid %(rim)s; padding:36px;
  box-shadow: 60px 90px 140px rgba(0,0,0,.22), 20px 30px 50px rgba(0,0,0,.12); }
.phone img { width:100%%; display:block; border-radius:62px; }
"""
IPAD_LAYOUTS = {
    "hero-bleed":  ".headline { margin-top:230px; } .wrap { margin-top:110px; } .phone { width:1660px; }",
    "left-text":   ".headline { margin-top:230px; } .wrap { margin-top:110px; perspective:3600px; } .phone { width:1560px; transform:rotateY(-12deg) rotateX(3deg); }",
    "text-bottom": ".wrap { margin-top:150px; perspective:3600px; } .phone { width:1440px; transform:rotateY(10deg) rotateX(2deg); } .headline { margin-top:110px; }",
    "flat-rotate": ".headline { margin-top:230px; } .wrap { margin-top:130px; } .phone { width:1580px; transform:rotate(-4deg); }",
    "dark": """body { background:%(dark_bg)s; } .headline { color:%(dark_ink)s; margin-top:230px; } .sub { color:%(dark_sub)s; }
.wrap { margin-top:110px; } .phone { width:1660px; border-color:#48484e; box-shadow: 0 0 200px %(glow)s, 40px 70px 120px rgba(0,0,0,.55); }""",
}


# iPad 상태 막대의 날짜 · 앱 이름은 앱 언어가 아니라 시뮬레이터 시스템 언어(한국어)로 찍힌다.
# 다른 언어 그림에 한글이 섞이지 않게 위 줄을 잘라 내고 쓴다 (원본은 그대로 둔다).
IPAD_STATUS_BAR = 56
_cropped = pathlib.Path(tempfile.mkdtemp())


def raw_for_ipad(lang, fname):
    from PIL import Image
    src = RAW / lang / fname
    assert src.exists(), f"원본 없음: {src}"
    out = _cropped / f"{lang}-{fname}"
    im = Image.open(src).convert("RGB")
    im.crop((0, IPAD_STATUS_BAR, im.width, im.height)).save(out)
    return out


def use_ipad():
    """전역 설정을 iPad 판으로 바꾼다. main() 은 그대로 쓴다."""
    global W, H, RAW, SHOTS, BASE_CSS, LAYOUTS, PREFIX, raw_for
    W, H, RAW = IPAD_W, IPAD_H, RAW / "ipad"
    SHOTS = [s for s in SHOTS if s[0] in IPAD_SHOTS]
    BASE_CSS, LAYOUTS, PREFIX = IPAD_CSS, IPAD_LAYOUTS, "ipad-"
    raw_for = raw_for_ipad


if __name__ == "__main__":
    args = sys.argv[1:]
    if "--ipad" in args:
        args.remove("--ipad")
        use_ipad()
    main(args or list(STORE))

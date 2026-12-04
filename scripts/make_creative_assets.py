#!/usr/bin/env python3
"""App Store 크리에이티브 자산(제품 페이지 헤더 · 검색 결과) 생성: HTML → 헤드리스 Chrome.

사용법: python3 scripts/make_creative_assets.py [언어 ...]     (없으면 전부)

자리
  docs/screenshots/creative/<스토어 로케일>/header.png   3840x1646  제품 페이지 맨 위
  docs/screenshots/creative/<스토어 로케일>/search.png   3840x2560  검색 결과 (없으면 스크린샷이 대신 보인다)

⚠️ 안전 영역 밖은 기기에 따라 잘린다. 글은 **반드시** 안전 영역 안에 둔다(배경 · 기기 그림은 넘쳐도 된다).
   수치는 Apple 공식 PSD 템플릿에서 잰 값이다(https://developer.apple.com/app-store/asset-best-practices/).
   아이폰에서 헤더는 가운데만 남고, 검색 결과는 약 385pt 폭으로 줄어 보인다. 그래서 글이 크다.

⚠️ 가격 · 할인 · 주소(URL) · 수상 · 다른 플랫폼 이름은 넣지 않는다(Apple 가이드).
"""
import shutil, subprocess, sys, pathlib, tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
RAW = ROOT / "docs" / "screenshots" / "raw" / "creative"
OUT = ROOT / "docs" / "screenshots" / "creative"
ICON = ROOT / "RestaurantMap" / "Assets.xcassets" / "AppIcon.appiconset" / "AppIcon.png"
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"

# 앱 언어 코드 → App Store Connect 로케일 (make_marketing_screenshots.py 와 같다)
STORE = {"ko": "ko", "en": "en-US", "en-GB": "en-GB", "ja": "ja", "zh-Hans": "zh-Hans", "zh-Hant": "zh-Hant", "ru": "ru", "es": "es-ES", "de": "de-DE", "fr": "fr-FR", "it": "it", "pt-BR": "pt-BR", "th": "th", "vi": "vi", "cs": "cs", "da": "da", "el": "el", "fi": "fi", "id": "id", "nb": "nb", "nl": "nl-NL", "pl": "pl", "sv": "sv", "tr": "tr"}   # 스토어에는 한국어 한 가지

# (가로, 세로, 안전 영역 left, top, right, bottom)
SPEC = {
    "header": (3840, 1646, (1097, 493, 2743, 1154)),
    "search": (3840, 2560, (836, 765, 3004, 1795)),
}

# 눈썹글 · 헤드라인 · 보조 문장은 검색 결과에 쓴다. 기기 화면(식당 지도에 내 맛집 · 미슐랭 순위 핀)과 같은 이야기다.
# 눈썹글은 검색어(맛집 · 지도)다.
SEARCH = {
    "ko": ("맛집 지도", "내가 찾은 맛집<br>지도에 모아요", "별점과 순위로<br>나만의 미슐랭을 만들어요"),
    "en": ("restaurant map", "Pin the places<br>you love", "Make your own Michelin<br>with ratings and ranks"),
    "en-GB": ("restaurant map", "Pin the places<br>you love", "Make your own Michelin<br>with ratings and ranks"),
    "ja": ("グルメ マップ", "お気に入りのお店を<br>地図に集めよう", "星とランキングで<br>自分だけのミシュランを"),
    "zh-Hans": ("美食地图", "把你找到的美食<br>都收进地图", "用星级和排名<br>打造专属米其林"),
    "zh-Hant": ("美食地圖", "把你找到的美食<br>都收進地圖", "用星等和排名<br>打造專屬米其林"),
    "ru": ("карта ресторанов", "Любимые места<br>на карте", "Звёзды и рейтинг:<br>ваш личный «Мишлен»"),
    "es": ("mapa de restaurantes", "Tus favoritos<br>en un mapa", "Puntúa y ordena:<br>tu propio Michelin"),
    "de": ("Restaurant-Karte", "Lieblingsorte<br>auf einer Karte", "Sterne und Ränge:<br>dein eigener Michelin"),
    "fr": ("carte des restaurants", "Vos adresses<br>sur une carte", "Notes et classement :<br>votre propre Michelin"),
    "it": ("mappa ristoranti", "I tuoi posti preferiti<br>su un’unica mappa", "Voti e classifica:<br>il tuo Michelin personale"),
    "pt-BR": ("mapa de restaurantes", "Seus favoritos<br>em um só mapa", "Notas e ranking:<br>seu próprio Michelin"),
    "th": ("แผนที่ร้านอาหาร", "เก็บร้านโปรด<br>ไว้ในแผนที่เดียว", "ให้ดาวและจัดอันดับ<br>สร้างมิชลินของคุณเอง"),
    "vi": ("bản đồ quán ăn", "Quán yêu thích<br>trên một bản đồ", "Chấm sao và xếp hạng<br>Michelin của riêng bạn"),
    "cs": ("mapa restaurací", "Oblíbená místa<br>na jedné mapě", "Hvězdy a pořadí:<br>váš vlastní Michelin"),
    "da": ("restaurantkort", "Yndlingssteder<br>på ét kort", "Stjerner og rangering:<br>din egen Michelin"),
    "el": ("χάρτης εστιατορίων", "Αγαπημένα μέρη<br>σε έναν χάρτη", "Αστέρια και σειρά:<br>το δικό σας Michelin"),
    "fi": ("ravintolakartta", "Suosikkipaikkasi<br>yhdellä kartalla", "Tähdet ja ranking:<br>oma Michelinisi"),
    "id": ("peta restoran", "Tempat favoritmu<br>dalam satu peta", "Bintang dan peringkat:<br>Michelin buatanmu sendiri"),
    "nb": ("restaurantkart", "Favorittsteder<br>på ett kart", "Stjerner og rangering:<br>din egen Michelin"),
    "nl": ("restaurantkaart", "Favoriete plekken<br>op één kaart", "Sterren en ranking:<br>je eigen Michelin"),
    "pl": ("mapa restauracji", "Ulubione miejsca<br>na jednej mapie", "Gwiazdki i ranking:<br>Twój własny Michelin"),
    "sv": ("restaurangkarta", "Dina favoritställen<br>på en karta", "Stjärnor och rankning:<br>din egen Michelin"),
    "tr": ("restoran haritası", "Sevdiğin mekânlar<br>tek haritada", "Yıldız ve sıralamayla<br>kendi Michelin’in"),
}

# 헤더는 한 가지 약속: 진짜 맛집만 골라 내 지도에 남긴다(부제 '진짜 맛집을 찾아서').
HEADER = {
    "ko": ("인생 맛집", "진짜 맛집만<br>내 지도에 남겨요"),
    "en": ("Insaeng Matjip", "Keep only the real<br>favorites on your map"),
    "en-GB": ("Insaeng Matjip", "Keep only the real<br>favourites on your map"),
    "ja": ("人生グルメ", "本当においしいお店だけを<br>自分の地図に"),
    "zh-Hans": ("人生美食", "只留真正好吃的<br>收进我的地图"),
    "zh-Hant": ("人生美食", "只留真正好吃的<br>收進我的地圖"),
    "ru": ("Insaeng", "Только лучшие места<br>на вашей карте"),
    "es": ("Insaeng", "Solo los mejores sitios<br>en tu mapa"),
    "de": ("Insaeng", "Nur die besten Orte<br>auf deiner Karte"),
    "fr": ("Insaeng", "Seulement les vraies bonnes<br>adresses sur votre carte"),
    "it": ("Insaeng", "Solo i posti migliori<br>sulla tua mappa"),
    "pt-BR": ("Insaeng", "Só os melhores lugares<br>no seu mapa"),
    "th": ("Insaeng", "เก็บเฉพาะร้านเด็ด<br>ไว้ในแผนที่ของคุณ"),
    "vi": ("Insaeng", "Chỉ giữ quán ngon thật<br>trên bản đồ của bạn"),
    "cs": ("Insaeng", "Jen opravdu dobrá místa<br>na vaší mapě"),
    "da": ("Insaeng", "Kun de rigtig gode steder<br>på dit kort"),
    "el": ("Insaeng", "Μόνο τα καλύτερα μέρη<br>στον χάρτη σας"),
    "fi": ("Insaeng", "Vain oikeasti hyvät paikat<br>omalle kartallesi"),
    "id": ("Insaeng", "Hanya tempat terenak<br>di petamu"),
    "nb": ("Insaeng", "Bare de virkelig gode stedene<br>på kartet ditt"),
    "nl": ("Insaeng", "Alleen echt goede plekken<br>op jouw kaart"),
    "pl": ("Insaeng", "Tylko naprawdę dobre miejsca<br>na Twojej mapie"),
    "sv": ("Insaeng", "Bara de riktigt bra ställena<br>på din karta"),
    "tr": ("Insaeng", "Yalnızca gerçekten iyi yerler<br>haritanda"),
}

# ⚠️ 바탕 · 글자색은 앱의 colorset(Paper 한지색 · Ink · SubInk · Stamp 붉은 인주 · Star 노란 별)에서 왔다.
BASE_CSS = """
* { margin:0; padding:0; box-sizing:border-box; }
html,body { width:%(W)dpx; height:%(H)dpx; overflow:hidden; }
body { background:#FAF6EE; position:relative;
  font-family:"SF Pro Display", -apple-system, "Hiragino Sans", "PingFang SC", sans-serif; }
body:lang(ko) { font-family:"SF Pro Display", "Apple SD Gothic Neo", sans-serif; }
body:lang(zh-Hant) { font-family:"SF Pro Display", "PingFang TC", sans-serif; }
body:lang(ja) { font-family:"SF Pro Display", "Hiragino Sans", sans-serif; }
.grid { position:absolute; inset:0; opacity:.55;
  background-image:linear-gradient(115deg, transparent 48%%, #EFE6D4 48%%, #EFE6D4 52%%, transparent 52%%),
                   linear-gradient(25deg, transparent 47%%, #EFE6D4 47%%, #EFE6D4 53%%, transparent 53%%);
  background-size:900px 700px, 1100px 800px; }
.glow { position:absolute; border-radius:50%%; filter:blur(160px); pointer-events:none; }
.text { position:absolute; display:flex; flex-direction:column; justify-content:center; }
.eyebrow { font-weight:800; color:#C8321E; letter-spacing:-0.01em; line-height:1.15; }
.headline { font-weight:900; color:#1F1A17; letter-spacing:-0.03em; line-height:1.12; text-wrap:balance; }
.sub { font-weight:600; color:#6E645C; letter-spacing:-0.01em; line-height:1.35; text-wrap:balance; }
/* 한국어는 낱말 중간에서 끊지 않는다. */
:lang(ko) .headline, :lang(ko) .sub, :lang(ko) .eyebrow { word-break:keep-all; }
.phone { position:absolute; background:#231d19; border:6px solid #4a3d33; padding:40px; border-radius:190px;
  box-shadow: 0 60px 140px rgba(110,60,20,.30); }
.phone img { width:100%%; display:block; border-radius:152px; }
.pin { position:absolute; filter:drop-shadow(0 24px 30px rgba(140,50,20,.25)); }
"""

# 글이 상자를 넘지 않을 때까지 줄인다. 잘리는 글은 없다 - 끝까지 안 맞으면 표시하고 멈춘다.
FIT_JS = """
<script>
// 문구에 적은 줄(<br>)보다 더 쪼개지면 "Rispondi / con un / tocco" 처럼 읽기가 끊긴다.
// 적은 줄 수를 지킬 때까지 줄인다.
function lines(el) {
  return Math.round(el.getBoundingClientRect().height / parseFloat(getComputedStyle(el).lineHeight));
}
function fit(box, el, max, min) {
  const want = el.querySelectorAll('br').length + 1;
  let size = max;
  el.style.fontSize = size + 'px';
  while (size > min && (box.scrollHeight > box.clientHeight + 1 || box.scrollWidth > box.clientWidth + 1 ||
         lines(el) > want)) {
    size -= 4; el.style.fontSize = size + 'px';
  }
  if (box.scrollHeight > box.clientHeight + 1 || box.scrollWidth > box.clientWidth + 1 || lines(el) > want)
    document.body.dataset.overflow = '1';
}
document.fonts.ready.then(() => {
  const box = document.querySelector('.text');
  const h = document.querySelector('.headline');
  fit(box, h, +h.dataset.max, +h.dataset.min);
  document.body.dataset.done = '1';
});
</script>
"""


def phone(img, left, top, width, rotate=0):
    return (f'<div class="phone" style="left:{left}px;top:{top}px;width:{width}px;'
            f'transform:rotate({rotate}deg)"><img src="{img}"></div>')


def pin(x, y, w, color="#C8321E", rot=0):
    """아이콘의 빨간 지도 핀. 안전 영역 바깥 장식이라 잘려도 된다."""
    return (f'<svg class="pin" style="left:{x}px;top:{y}px;width:{w}px;transform:rotate({rot}deg)" viewBox="0 0 100 130">'
            f'<path d="M50 4C25 4 6 23 6 47c0 32 44 76 44 76s44-44 44-76C94 23 75 4 50 4z" fill="{color}" stroke="#1F1A17" stroke-width="5"/>'
            f'<circle cx="50" cy="46" r="16" fill="#FAF6EE" stroke="#1F1A17" stroke-width="5"/></svg>')


def search_html(lang):
    W, H, (l, t, r, b) = SPEC["search"]
    eyebrow, headline, sub = SEARCH[lang]
    sw, sh = r - l, b - t
    col = int(sw * 0.56)
    # 기기는 안전 영역 오른쪽 몫에 서서, 위아래로 넘쳐 화면 밖까지 이어진다(기기 그림은 잘려도 된다).
    ph_w = 1040
    ph_left = l + col + int(sw * 0.04)
    img = (RAW / lang / "01-map.png").as_uri()
    pins = pin(300, 260, 200, rot=-10) + pin(1500, 1980, 170, "#F5B83D", 8) + pin(3420, 1900, 220, rot=12)
    return f"""
<div class="grid"></div>
<div class="glow" style="left:{ph_left - 300}px;top:500px;width:1700px;height:1700px;background:rgba(255,255,255,.55)"></div>
{pins}
{phone(img, ph_left, t - 360, ph_w, 0)}
<div class="text" style="left:{l}px;top:{t}px;width:{col}px;height:{sh}px">
  <div class="eyebrow" style="font-size:96px">{eyebrow}</div>
  <div class="headline" data-max="250" data-min="140" style="margin-top:36px">{headline}</div>
  <div class="sub" style="font-size:84px;margin-top:52px">{sub}</div>
</div>"""


def header_html(lang):
    W, H, (l, t, r, b) = SPEC["header"]
    eyebrow, headline = HEADER[lang]
    sw, sh = r - l, b - t
    icon = ICON.as_uri()
    left_img = (RAW / lang / "02-list.png").as_uri()
    right_img = (RAW / lang / "01-map.png").as_uri()
    pins = pin(1040, 1240, 150, "#F5B83D", -8) + pin(2700, 1250, 170, rot=10) + pin(80, 120, 160, rot=-12) + pin(3620, 90, 170, "#F5B83D", 10)
    return f"""
<div class="grid"></div>
<div class="glow" style="left:{l - 200}px;top:{t - 400}px;width:{sw + 400}px;height:{sh + 800}px;background:rgba(255,255,255,.6)"></div>
{pins}
{phone(left_img, 300, 360, 640, -9)}
{phone(right_img, 2900, 360, 640, 9)}
<img style="position:absolute;left:{(W - 300) // 2}px;top:130px;width:300px;border-radius:22%;box-shadow:0 40px 100px rgba(140,60,20,.25)" src="{icon}">
<div class="text" style="left:{l}px;top:{t}px;width:{sw}px;height:{sh}px;align-items:center;text-align:center">
  <div class="eyebrow" style="font-size:76px">{eyebrow}</div>
  <div class="headline" data-max="210" data-min="110" style="margin-top:22px">{headline}</div>
</div>"""


def html_lang(lang):
    return {"zh-Hans": "zh-Hans", "zh-Hant": "zh-Hant"}.get(lang, lang)


def render(lang, kind):
    W, H, _ = SPEC[kind]
    body = search_html(lang) if kind == "search" else header_html(lang)
    page = (f'<!doctype html><html lang="{html_lang(lang)}"><head><meta charset="utf-8"><style>'
            f'{BASE_CSS % {"W": W, "H": H}}</style></head><body>{body}{FIT_JS}</body></html>')
    html_path = pathlib.Path(tempfile.gettempdir()) / f"restaurantmap-creative-{lang}-{kind}.html"
    html_path.write_text(page, encoding="utf-8")
    # 글이 끝까지 안 맞으면 그림을 만들지 않는다(잘린 글이 스토어에 올라가는 것보다 낫다).
    dom = subprocess.run([CHROME, "--headless=new", "--dump-dom", f"--window-size={W},{H}",
                          "--force-device-scale-factor=1", "--disable-gpu", "--virtual-time-budget=3000",
                          html_path.as_uri()], capture_output=True, text=True, timeout=90).stdout
    if 'data-done="1"' not in dom:
        raise SystemExit(f"글 맞추기가 끝나지 않았다: {lang} {kind}")
    if 'data-overflow="1"' in dom:
        raise SystemExit(f"글이 안전 영역을 넘는다: {lang} {kind} - 문구를 줄일 것")
    out_dir = OUT / STORE.get(lang, lang)
    out_dir.mkdir(parents=True, exist_ok=True)
    out_png = out_dir / f"{kind}.png"
    # ⚠️ Chrome 은 가끔 아무것도 안 그리고 끝나거나 멈춘다. 세 번까지 한다.
    for _ in range(3):
        try:
            r = subprocess.run([CHROME, "--headless=new", f"--screenshot={out_png}",
                                f"--window-size={W},{H}", "--force-device-scale-factor=1",
                                "--hide-scrollbars", "--disable-gpu", "--virtual-time-budget=3000",
                                "--allow-file-access-from-files", html_path.as_uri()],
                               capture_output=True, timeout=90)
        except subprocess.TimeoutExpired:
            continue
        if r.returncode == 0:
            break
    else:
        raise SystemExit(f"Chrome 이 그리지 못했다: {out_png}")
    print(f"rendered {out_png}")


if __name__ == "__main__":
    langs = sys.argv[1:] or list(SEARCH)
    for lang in langs:
        if lang not in SEARCH:
            raise SystemExit(f"모르는 언어: {lang} (아는 것: {', '.join(SEARCH)})")
        for kind in ("header", "search"):
            render(lang, kind)

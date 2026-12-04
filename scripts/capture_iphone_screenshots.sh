#!/bin/sh
# 아이폰 6.9" 스토어 스크린샷 원본을 언어마다 시뮬레이터로 찍는다 → docs/screenshots/raw/<언어>/NN-*.png (1320×2868)
# 한국어는 docs/screenshots/raw/ 바로 아래에 둔다(예전부터 그 자리). 헤더 · 검색 결과용 원본(raw/creative/<언어>/)도 같은 그림으로 채운다.
# 합성은 scripts/make_marketing_screenshots.py → make_creative_assets.py 가 한다.
#
# 사용법:
#   sh scripts/capture_iphone_screenshots.sh <iPhone Pro Max 시뮬레이터 UDID> <앱(.app, Debug, iphonesimulator)> [언어 ...]
#   - 시뮬레이터는 미리 켜 둔다. 앱은 Debug 빌드여야 한다(-screenshotScene 은 DEBUG 에만 있다).
#   - 이미 있는 그림은 건너뛴다. 다시 찍으려면 원본을 지우고 돌린다.
#   - 화면 속 식당은 ScreenshotSeed.swift 의 예시(기기 언어를 따른다).
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEV="$1"; APP="$2"; shift 2
LANGS="$*"
[ -n "$LANGS" ] || LANGS="ko en en-GB zh-Hans zh-Hant ja ru es de fr it pt-BR th vi cs da el fi id nb nl pl sv tr"
BID=com.Ysoup.restaurantmap
WAIT="${WAIT:-9}"
locale_of() {
  case "$1" in
    ko) echo ko_KR ;; en) echo en_US ;; en-GB) echo en_GB ;; zh-Hans) echo zh_CN ;; zh-Hant) echo zh_TW ;;
    ja) echo ja_JP ;; ru) echo ru_RU ;; es) echo es_ES ;; de) echo de_DE ;; fr) echo fr_FR ;; it) echo it_IT ;;
    pt-BR) echo pt_BR ;; th) echo th_TH ;; vi) echo vi_VN ;; cs) echo cs_CZ ;; da) echo da_DK ;; el) echo el_GR ;;
    fi) echo fi_FI ;; id) echo id_ID ;; nb) echo nb_NO ;; nl) echo nl_NL ;; pl) echo pl_PL ;; sv) echo sv_SE ;;
    tr) echo tr_TR ;; *) echo "$1" ;;
  esac
}
t() { perl -e 'alarm shift; exec @ARGV' "$@"; }
launch() { t 60 xcrun simctl launch "$DEV" $BID -screenshotScene "$2" -LeeoSaleOff YES -AppleLanguages "($1)" -AppleLocale "$(locale_of "$1")" >/dev/null; }
# 시뮬레이터가 꺼졌으면(Mac 이 바쁠 때 가끔) 다시 켠다.
ensure_booted() {
  xcrun simctl list devices | grep "$DEV" | grep -q Booted && return
  echo "  (시뮬레이터가 꺼져 다시 켠다)"
  xcrun simctl boot "$DEV" 2>/dev/null || true
  t 300 xcrun simctl bootstatus "$DEV" >/dev/null
  xcrun simctl status_bar "$DEV" override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4 >/dev/null 2>&1 || true
}
shot() { # 언어 출력파일 장면 [더 기다릴 초] — 이미 찍은 장면은 건너뛴다 (중간에 멈췄으면 같은 명령으로 이어 찍는다)
  lang="$1"; out="$2"; scene="$3"
  [ -s "$out" ] && return
  ensure_booted
  t 30 xcrun simctl terminate "$DEV" $BID >/dev/null 2>&1 || true
  launch "$lang" "$scene" || { t 30 xcrun simctl terminate "$DEV" $BID >/dev/null 2>&1 || true; sleep 3; launch "$lang" "$scene"; }
  sleep $((WAIT + ${4:-0}))
  mkdir -p "$(dirname "$out")"
  t 60 xcrun simctl io "$DEV" screenshot "$out" >/dev/null 2>&1
  echo "  $out"
}
ensure_booted
t 120 xcrun simctl install "$DEV" "$APP"
xcrun simctl privacy "$DEV" grant location $BID >/dev/null 2>&1 || true
# 위치가 없으면 지도의 현재 위치 단추가 도는 표시로 찍힌다 — 예시 식당 한가운데(성수)에 둔다.
xcrun simctl location "$DEV" set 37.5440,127.0510 >/dev/null 2>&1 || true
xcrun simctl status_bar "$DEV" override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4 >/dev/null 2>&1 || true
# 화면을 가리는 한 번짜리 창을 본 것으로 둔다: 할인 배너 · 첫 감사 인사 (LeeoKit)
xcrun simctl spawn "$DEV" defaults write $BID leeo.sale.snoozedUntil -date "2099-01-01 00:00:00 +0000"
xcrun simctl spawn "$DEV" defaults write $BID leeo.celebration.done -array welcome
for lang in $LANGS; do
  echo "▸ $lang"
  OUT="$ROOT/docs/screenshots/raw/$lang"
  [ "$lang" = ko ] && OUT="$ROOT/docs/screenshots/raw"
  shot "$lang" "$OUT/01-map.png"         map 3   # 지도 타일 · 유명 식당을 불러올 시간을 더 준다
  shot "$lang" "$OUT/02-list.png"         list
  shot "$lang" "$OUT/03-detail.png"       detail
  shot "$lang" "$OUT/04-taste-review.png" visit
  shot "$lang" "$OUT/05-profile.png"      taste
  mkdir -p "$ROOT/docs/screenshots/raw/creative/$lang"
  cp "$OUT/01-map.png" "$OUT/02-list.png" "$ROOT/docs/screenshots/raw/creative/$lang/"
done

#!/bin/sh
# 앱 미리보기 영상의 원본을 녹화한다. 손으로 몰지 않는다.
#
#   sh scripts/take_demo_video.sh <아이폰 6.9" 시뮬레이터 UDID> <앱(.app, Debug, iphonesimulator)> <언어...>
#   예) sh scripts/take_demo_video.sh 77F10E07-22CF-4CBC-B6DA-819D3D05387A build/Debug-iphonesimulator/RestaurantMap.app ko
#
# 앱은 `-screenshotScene demo` 로 켜지면 스스로 한 바퀴 돈다(ScreenshotSeed.swift 의 ScreenshotDemo):
# 지도 → 1위 집에 도장 찍고 맛 적기 → 목록 → 상세 → 취향. 시뮬레이터는 미리 켜 둔다.
# 원본은 docs/screenshots/raw/video/<언어>.mov(VIDEO_DIR 로 바꿀 수 있다), 앱이 뜬 시각(녹화 시작부터 초)은 <언어>.t0 에 둔다.
# 그다음 `python3 scripts/make_preview_video.py <언어>` 가 자막과 끝 화면을 입혀 제출본을 만든다.
set -e
D="$1"; APP="$2"; shift 2
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BID=com.Ysoup.restaurantmap
OUT="${VIDEO_DIR:-$ROOT/docs/screenshots/raw/video}"   # 커밋하지 않는다(.gitignore)
mkdir -p "$OUT"

locale_of() {
  case "$1" in
    ko) echo ko_KR ;; en) echo en_US ;; en-GB) echo en_GB ;; zh-Hans) echo zh_CN ;; zh-Hant) echo zh_TW ;;
    ja) echo ja_JP ;; ru) echo ru_RU ;; es) echo es_ES ;; de) echo de_DE ;; fr) echo fr_FR ;; it) echo it_IT ;;
    pt-BR) echo pt_BR ;; th) echo th_TH ;; vi) echo vi_VN ;; cs) echo cs_CZ ;; da) echo da_DK ;; el) echo el_GR ;;
    fi) echo fi_FI ;; id) echo id_ID ;; nb) echo nb_NO ;; nl) echo nl_NL ;; pl) echo pl_PL ;; sv) echo sv_SE ;;
    tr) echo tr_TR ;; *) echo "$1" ;;
  esac
}

# 새로 깐다: 지난 실행의 한 번짜리 창(축하 · 할인 · 권한)이 섞이지 않게
xcrun simctl uninstall "$D" $BID 2>/dev/null || true
xcrun simctl install "$D" "$APP"
xcrun simctl privacy "$D" grant location $BID >/dev/null 2>&1 || true
# 지도의 현재 위치를 예시 식당 한가운데(성수)에 둔다
xcrun simctl location "$D" set 37.5440,127.0510 >/dev/null 2>&1 || true
xcrun simctl ui "$D" appearance light
xcrun simctl status_bar "$D" override --time 9:41 --batteryState charged --batteryLevel 100 \
  --wifiBars 3 --cellularBars 4 >/dev/null 2>&1 || true
# 화면을 가리는 한 번짜리 창을 본 것으로 둔다: 할인 배너 · 첫 감사 인사 (LeeoKit)
xcrun simctl spawn "$D" defaults write $BID leeo.sale.snoozedUntil -date "2099-01-01 00:00:00 +0000"
xcrun simctl spawn "$D" defaults write $BID leeo.celebration.done -array welcome tier.pro

launch() { # 언어 장면
  xcrun simctl launch "$D" $BID -screenshotScene "$2" -LeeoSaleOff YES \
    -AppleLanguages "($1)" -AppleLocale "$(locale_of "$1")" >/dev/null
}

for L in "$@"; do
  # 한 번 켰다 끈다. 첫 실행의 준비 동작(지도 타일 · 유명 식당 목록)이 녹화에 섞이지 않게 한다
  xcrun simctl terminate "$D" $BID 2>/dev/null || true
  launch "$L" map
  sleep 10
  xcrun simctl terminate "$D" $BID 2>/dev/null || true
  sleep 1

  rm -f "$OUT/$L.mov" "$OUT/$L.t0"
  TMP="$(xcrun simctl get_app_container "$D" $BID data)/tmp"
  rm -f "$TMP/demo-t0"
  xcrun simctl io "$D" recordVideo --codec h264 --force "$OUT/$L.mov" > "$OUT/$L.log" 2>&1 &
  R=$!
  # 녹화가 실제로 시작된 시각(초 단위 시계)을 잡는다. 앱이 적는 demo-t0 과 빼서 자막 시각을 맞춘다
  REC=$(python3 -c "
import time,sys
while 'Recording started' not in open('$OUT/$L.log').read(): time.sleep(0.02)
print(time.time())")
  sleep 1.5
  launch "$L" demo
  # 앱이 뜨는 데 2~4초, 한 바퀴가 23초쯤이다. 마지막 장면을 조금 더 담는다
  sleep 28
  kill -INT $R
  wait $R 2>/dev/null || true
  rm -f "$OUT/$L.log"
  [ -s "$TMP/demo-t0" ] || { echo "❌ $L: 앱이 시연을 시작하지 않았다(demo-t0 없음)"; exit 1; }
  python3 -c "print(round(float(open('$TMP/demo-t0').read()) - $REC, 3))" > "$OUT/$L.t0"
  echo "  $L 녹화 $OUT/$L.mov (앱이 뜬 시각 $(cat "$OUT/$L.t0")초)"
done
xcrun simctl terminate "$D" $BID 2>/dev/null || true

#!/bin/zsh
# 맥 스토어 스크린샷 — 언어마다 그 언어 화면으로 2560×1600 네 장 → docs/screenshots/marketing/<로케일>/mac-NN-*.png
# 사용: scripts/capture_mac_screenshots.sh [언어 …]   (없으면 deploy.env 의 LOCALES 전부)
# 디버그 빌드를 -screenshotScene 으로 띄운다 — 예시 식당은 메모리에만 있는 저장소에 채워져 내 기록 · iCloud 를 건드리지 않는다.
# 창을 1280×800 에 맞춰 맨 앞에 올린 뒤 mac_window_shot.py 로 이 앱의 창만 찍는다.
# ⚠️ 찍는 동안 화면을 쓴다. 이미 찍은 장은 건너뛴다(멈췄으면 같은 명령으로 이어 찍는다).
set -u
REPO=${0:A:h:h}
cd $REPO
APP=$REPO/build/dd-mac/Build/Products/Debug/RestaurantMap.app
BID=com.Ysoup.restaurantmap
LANGS=(${@:-${(s:,:)$(grep ^LOCALES= deploy.env | cut -d= -f2)}})
SCENES=(map:mac-01-map list:mac-02-list detail:mac-03-detail taste:mac-04-taste)
X=60; Y=60; W=1280; H=800

folder() { case $1 in en) echo en-US ;; de) echo de-DE ;; es) echo es-ES ;; fr) echo fr-FR ;; nl) echo nl-NL ;; *) echo $1 ;; esac }

xcodebuild build -project RestaurantMap.xcodeproj -scheme RestaurantMap -destination 'platform=macOS' \
  -derivedDataPath build/dd-mac -allowProvisioningUpdates -quiet || exit 1

# 화면을 가리는 한 번짜리 창을 본 것으로 둔다: 할인 배너 · 첫 감사 인사 (LeeoKit)
defaults write $BID leeo.sale.snoozedUntil -date "2099-01-01 00:00:00 +0000"
defaults write $BID leeo.celebration.done -array welcome

quit_app() { pkill -f "dd-mac/Build/Products/Debug/RestaurantMap.app/Contents/MacOS" 2>/dev/null; sleep 1.5; }
for lang in $LANGS; do
  OUT=$REPO/docs/screenshots/marketing/$(folder $lang); mkdir -p $OUT
  for pair in $SCENES; do
    scene=${pair%%:*}; name=${pair##*:}
    [ -s $OUT/$name.png ] && continue
    quit_app
    open -n "$APP" --args -ApplePersistenceIgnoreState YES -AppleLanguages "($lang)" -AppleLocale "$lang" -screenshotScene $scene
    sleep 8
    P=$(pgrep -f "dd-mac/Build/Products/Debug/RestaurantMap.app/Contents/MacOS")
    osascript -e "tell application \"System Events\" to tell (first process whose unix id is $P)" \
              -e "set frontmost to true" -e "set position of window 1 to {$X, $Y}" -e "set size of window 1 to {$W, $H}" -e "end tell" >/dev/null
    sleep 3
    python3 scripts/mac_window_shot.py $P $OUT/$name.png | sed "s|^|$lang/|"
  done
done
quit_app

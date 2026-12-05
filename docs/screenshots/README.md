# 스토어 그림

스크린샷은 `scripts/capture_iphone_screenshots.sh` 가 찍고 `scripts/make_marketing_screenshots.py` 가 합성한다.

## 앱 미리보기 영상

손으로 조작하지 않는다. 앱이 `-screenshotScene demo` 로 켜지면 정해진 시각에 스스로 한 바퀴 돈다
(`RestaurantMap/Services/ScreenshotSeed.swift` 의 `ScreenshotDemo`, DEBUG 전용). 그래서 언어마다 같은 동작이 찍힌다.

| 앱 시각 | 장면 | 자막(en) |
| --- | --- | --- |
| 0 | 순위 핀이 꽂힌 맛집 지도 | Pin every great spot you find |
| 3.5 | 1위 집에 도장, 맛을 하나씩 적는다(고기 맛까지) | Rate each dish by its own criteria |
| 9.0 | 목록: 내 이름을 건 맛집 여섯 | Your top six, kept together |
| 13.5 | 1위 집 상세: 다녀온 횟수 · 점수 흐름 | A taste log that grows each visit |
| 18.0 | 취향: 맛 지도 | Rate more, and your palate shows |

```sh
# 1) Debug 빌드를 6.9" 아이폰 시뮬레이터용으로 만들고, 그 시뮬레이터를 켜 둔다
# 2) 녹화 (원본은 docs/screenshots/raw/video/, 커밋하지 않는다)
sh scripts/take_demo_video.sh <UDID> <RestaurantMap.app> en
# 3) 자막 · 끝 화면 (886x1920 · 무음 AAC · bt709) → docs/screenshots/preview/<로케일>/app-preview.mp4
python3 scripts/make_preview_video.py en
```

- 시연 시각을 바꾸면 `make_preview_video.py` 의 `SCENES` 도 같이 바꾼다. 자막은 예정 시각 뒤 화면이 실제로 바뀐 순간에 맞춘다.
- 예시 데이터의 날짜는 `ScreenshotDemo.today`(2026-11-28)에 박혀 있다. 찍는 날과 상관없이 같은 날짜가 보인다.
- 언어를 더하려면 `make_preview_video.py` 의 `COPY` 에 그 언어 줄(자막 다섯 + 끝 화면)을 더한다. 기계번역하지 않는다.
  식당 이름은 `ScreenshotSeed.names(for:)` 가 기기 언어를 따른다.

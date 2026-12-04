# 유명 식당 자료 모으기 — 매일 한 도시

앱의 '입맛이 비슷한 유명 식당'(`RestaurantMap/Models/FamousPlace.swift`)에 쓰이는 자료를 만드는 법.
매일 한 번 돌아가는 작업이 이 글을 읽고 그대로 따른다. 사람이 손으로 더할 때도 같다.

## 하루에 하는 일

1. main 을 최신으로 받는다. `scripts/famous-places/QUEUE.md` 의 차례에서 맨 위의 `- [ ]` 도시 하나를 고른다(파일이 이미 main 에 있으면 건너뛴다).
2. 그 도시의 유명 식당 **15~20곳**을 조사해 `RestaurantMap/Resources/FamousPlaces/famous-<도시 슬러그>.json` 을 새로 만든다.
   - 슬러그: 영어 소문자, 낱말 사이는 `-` (예: `hong-kong`, `ho-chi-minh-city`).
   - 파일만 넣으면 앱이 저절로 싣는다(Xcode 프로젝트를 고치지 않는다 — FamousPlaces 폴더는 파일 시스템 동기화 그룹).
3. `python3 scripts/validate_famous.py` 가 `문제 0개` 로 끝날 때까지 고친다. **출처를 2곳 넘게 읽지 못한 집은 빼고**, 15곳이 안 되면 더 조사한다(최소 10곳).
4. QUEUE.md 의 그 도시를 `- [x] 도시 (슬러그) — 날짜 · N곳` 으로 바꾼다.
5. JSON 과 QUEUE.md 를 한 커밋으로 **main 에 바로 푸시한다**(PR 없음 — 사람 검토 없이 앱에 실리니 아래 기준을 엄하게 지킨다). 푸시가 밀리면 `git pull --rebase` 뒤 다시.

## 어떤 집을 고르나 — 광고 없이 오래 인정받은 집만

**아래 두 가지를 모두 갖춘 집만 싣는다.** 하나라도 확인이 안 되면 뺀다.

1. **오래 인정받았다** — 다음 중 하나 이상
   - 그 자리에서 **10년 넘게** 영업했다(창업 연도를 출처에서 확인)
   - 미쉐린(별 · 빕 구르망)에 **3년 넘게 이어서** 올랐다, 또는 그 나라의 오래된 평가(타베로그 백명점 · 블루리본 · 현지 정부 노포 인증 등)에 여러 해 올랐다
   - 서로 다른 해(최소 3년 차이)에 쓰인 독립 평이 같은 맛을 칭찬한다
2. **광고가 아닌 평이다** — 출처로 치는 것은
   - 미쉐린 · 공신력 있는 가이드, 신문 · 방송 · 전문 음식 매체의 기자 글, 현지 정부 · 관광청 자료, 오래 써 온 개인 음식 평론가
   - **출처로 치지 않는 것:** 협찬 · 체험단 · 'sponsored' · 'in partnership with' · 'invited' · 'hosted' · 'complimentary' 가 적힌 글, 가게가 돈을 내고 오르는 목록, 인플루언서 · SNS 게시물, 가게 자신의 홍보 글, 예약 · 배달 앱 광고 페이지. 출처 2곳은 모두 광고가 아닌 글이어야 한다

**빼는 집:** 문 연 지 몇 년 안 된 화제의 집(평가가 쌓이기 전), 체인의 새 지점(본점만 넣는다), 영업 중인지 최근 1~2년 안에 확인되지 않는 집, 맛보다 줄 · 사진 · 인테리어로 이름난 집.

**고르게:** 고급 코스만 몰지 말고 그 도시 대표 음식, 노포 · 길거리, 면 · 고기 · 해산물, 디저트 · 커피 한두 곳, 술집 한 곳쯤. 조건을 지키느라 15곳이 안 되면 10곳이어도 된다.

이미 실린 집과 겹치면 안 된다(`famous-world.json` 에 같은 도시 두 곳이 있을 수 있다). 검사 스크립트가 영어 이름 + 도시로 잡는다.

## 글을 쓰는 법 — 저작권

- 공개된 평을 **여러 곳(2~4개)** 읽고, 맛의 특징만 **우리 말로 새로 쓴다.** 리뷰 문장을 옮기거나 살짝 바꿔 쓰지 않는다. 평점 숫자 · 리뷰어 이름도 넣지 않는다.
- `sources` 에 읽은 페이지 링크 2~4개(웹 링크). 하나뿐이면 검사에서 '살펴볼 것' 으로 나온다.
- `notes`: 맛의 특징 2~4문장(모든 언어가 같은 문장 수). 무엇이 어떤 맛인지, 질감 · 간 · 향. 홍보 문구("최고의", "꼭 가야 할") 없이 담담하게.
- `signature`: 대표 메뉴 하나.

## 칸

`famous-tokyo.json` 을 본보기로 삼는다. 파일 꼴:

```json
{ "city": "<슬러그>", "researchedAt": "YYYY-MM-DD", "places": [ … ] }
```

식당 하나:

| 칸 | 뜻 |
|---|---|
| `id` | `<슬러그>-<가게 이름 로마자>` — 모든 파일에서 하나뿐 |
| `language` | 그 집 현지 언어, 앱 로케일 코드 (`ko` `ja` `zh-Hans` `zh-Hant` `th` `vi` `id` `es` `fr` `it` `pt-BR` `de` `ru` `cs` `pl` `el` `tr` `nl` `da` `nb` `sv` `fi` `en`). 홍콩 · 마카오 · 대만은 `zh-Hant`, 중국 본토 · 싱가포르 중식당은 `zh-Hans`. 앱 언어가 없는 나라(아랍어 등)는 `en` |
| `name` | `en`(로마자 · 영어 표기, 반드시) · 현지 언어 표기 · `ko`. 다른 언어는 없어도 된다(영어로 보임) |
| `city` · `cuisine` · `signature` | **23개 언어 모두**: ko en ja zh-Hans zh-Hant th vi id es fr it pt-BR de ru cs pl el tr nl da nb sv fi |
| `notes` | 23개 언어 모두, 언어마다 문장 배열 |
| `symbol` | SF Symbol: `fork.knife` `flame.fill`(구이 · 매운 것) `frying.pan.fill` `takeoutbag.and.cup.and.straw.fill`(면 · 간편식) `fish.fill` `snowflake`(냉면 · 빙수) `leaf.fill`(채식 · 차) `mug.fill` `cup.and.saucer.fill` `birthday.cake` `wineglass.fill` 중에서 |
| `address` | 현지 표기 주소 |
| `latitude` · `longitude` | 그 가게 건물 좌표. 길 · 동네 단위로밖에 모르면 **둘 다 빼고**(앱이 담을 때 이름 · 주소로 지도에서 찾는다) 엉뚱한 자리를 넣지 않는다 |
| `family` | `basic` `meat` `seafood` `noodle` `sweet` `drink` |
| `depth` | 진하기 1(담백)~5(진함) — 맛 지도 가로축 |
| `kick` | 자극 1(순함)~5(맵고 짜고 센 맛) — 맛 지도 세로축 |
| `axes` | 계열 축만(1~5): meat `doneness` `fat` `meatiness` · seafood `aging` `wasabi` `riceSeasoning` · noodle `noodleBite` `broth` · sweet `sweetness` `heaviness` `acidity` · drink `body` `dryness` `drinkAcidity`. basic 은 `{}` |
| `confidence` | 평이 맛을 얼마나 일관되게 말하나: `high` `medium` `low` |

진하기 · 자극은 도시 안에서가 아니라 **세계 기준**으로 매긴다(서울 · 도쿄 · 부산 파일의 값과 견주어 보기). 순한 맑은 국 = 1~2, 평범한 한 끼 = 3, 마라 · 불맛 · 짠 젓갈 = 4~5.

## 번역

- 사람이 읽는 자연스러운 말로. 음식 이름은 그 언어에서 흔히 쓰는 표기(없으면 음차 + 짧은 풀이).
- 도시 이름은 그 언어의 관용 표기(예: Tokyo → 도쿄 · Tokio · Токио).

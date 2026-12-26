//
//  RestaurantMapRoadmap.swift
//  RestaurantMap
//
//  **앞으로 만들 것**의 원본. 설정 ▸ 앞으로 만들 기능(`LeeoRoadmapView`)이 이 목록을 그대로 보여 준다.
//
//  ⚠️ 개발하다 "이건 다음에" 가 생기면 **여기에 한 줄을 더한다.** 코드의 TODO 주석으로만 남기지 않는다.
//     - 새 항목: `.planned`. 손대기 시작하면 `.building`. 내보내면 `.shipped("1.2.0")`.
//     - id 는 한 번 정하면 바꾸지 않는다(문구는 바꿔도 된다). 다른 앱과 같은 피처는 같은 id 를 쓴다.
//     - 문구는 사용자 말로 쓴다(내부 이름 · 기술 용어 금지). 번역은 RestaurantMap/Localizable.xcstrings 에
//       앱의 모든 언어(deploy.env 의 LOCALES)로 넣는다 — 빠지면 그 언어 쓰는 사람에게 한국어가 보인다.
//     - 사용자에게 보일 만한 것만 적는다. 리팩터링 · 시험 · 빌드 설정은 `.sprintcommander/tasks.json` 의 몫이다.
//

import SwiftUI
import LeeoKit

extension RestaurantMapSpec {
    static var roadmap: [LeeoRoadmapItem] {[
        // 새 디자인(도장첩) 미리 써 보기 — 켠 사람만 새 화면을 본다. 모두에게 내는 배포에서 이 줄을 지운다.
        .newDesign(),
        // 기능 미리 써 보기 — 켠 사람만 지도 메뉴에서 본다. 정식으로 낼 때 스위치를 걷어 내고 .shipped 로 (Pro).
        // 2026-12-22 중국어 의견: "나 혼자, 그리고 사랑하는 사람과 먹은 식사를 지도에서 보면 추억이 된다".
        .init(id: "companions.map", status: .building,
              title: NSLocalizedString("지도에서 누구와 간 곳 보기", comment: "Roadmap item: filter the map by the person I dined with"),
              detail: NSLocalizedString("이름을 고르면 그 사람과 간 집만 지도에 남아요. 혼자 간 집도 따로 볼 수 있어요.", comment: "Roadmap item detail and paywall note: filter the map by dining companion"),
              preview: true),
        // MARK: 다음 업데이트에 들어가요
        .init(id: "friend.place", status: .shipped("2026.52.3"),
              title: NSLocalizedString("맛집 한 곳만 골라 친구에게 보내기", comment: "Roadmap item: send one restaurant to a friend as a link"),
              detail: NSLocalizedString("식당 화면에서 링크로 보내면 친구가 가볼 곳에 바로 담아요.", comment: "Roadmap item detail: friend saves the shared restaurant to Want to Go")),
        .init(id: "signature.clip", status: .shipped("2026.52.2"),
              title: NSLocalizedString("친구에게 링크로 내 맛집 보내기", comment: "Roadmap item: send my top restaurants to a friend as a link that opens an App Clip"),
              detail: NSLocalizedString("내 이름을 건 맛집을 링크로 보내면 친구는 앱 없이 지도에서 보고 바로 길을 찾아요.", comment: "Roadmap item detail: top restaurants link opens an App Clip")),
        .init(id: "regulars", status: .shipped("1.0.2"),
              title: NSLocalizedString("자주 가면 단골로 인정", comment: "Roadmap item: regulars are recognized by visits"),
              detail: NSLocalizedString("다녀온 날을 세어 단골과 인생 맛집을 앱이 인정하고, 나의 미슐랭 순위를 매겨요.", comment: "Roadmap item detail: regulars")),
        .init(id: "gourmet", status: .shipped("1.0.2"),
              title: NSLocalizedString("미식 기준으로 기록", comment: "Roadmap item: gourmet criteria"),
              detail: NSLocalizedString("재료, 조리, 조화, 개성으로 음식을 적고, 갈 때마다 한결같은지 알려 줘요.", comment: "Roadmap item detail: gourmet criteria")),
        .init(id: "reviews", status: .building,
              title: NSLocalizedString("단골 후기", comment: "Roadmap item: reviews by regulars"),
              detail: NSLocalizedString("네 번 넘게 간 단골만 올리는 후기를 보고, 내 단골집 후기도 올려요.", comment: "Roadmap item detail: reviews by regulars")),
        .init(id: "taste.map", status: .shipped("1.0.2"),
              title: NSLocalizedString("맛 지도와 계열별 맛 기록", comment: "Roadmap item: taste map and per-family taste notes"),
              detail: NSLocalizedString("진하기와 자극으로 다녀온 집을 지도에 놓고, 고기 · 생선 · 면은 어느 쪽으로 먹는지 기록에서 찾아요.", comment: "Roadmap item detail: taste map")),
        .init(id: "import.google", status: .building,
              title: NSLocalizedString("구글 지도에 저장한 곳 가져오기", comment: "Roadmap item: import saved places from Google Maps"),
              detail: NSLocalizedString("구글 지도에 저장해 둔 맛집을 한 번에 옮겨 와요.", comment: "Roadmap item detail: import from Google Maps")),
        .init(id: "list.search", status: .building,
              title: NSLocalizedString("목록에서 찾기와 정렬", comment: "Roadmap item: list search and sort"),
              detail: NSLocalizedString("이름, 동네, 메뉴로 찾고 자주 간 순, 별점 순으로 줄 세워요.", comment: "Roadmap item detail: list search and sort")),
        .init(id: "import.share", status: .building,
              title: NSLocalizedString("공유 버튼으로 맛집 담기", comment: "Roadmap item: save places from the share sheet"),
              detail: NSLocalizedString("인스타, 릴스, 블로그, 지도 앱에서 공유를 누르면 글 속 가게를 찾아 링크와 함께 가볼 곳에 담아요.", comment: "Roadmap item detail: save from share sheet")),
        .init(id: "wish.remind", status: .building,
              title: NSLocalizedString("가볼 곳 위젯과 주말 점심 알림", comment: "Roadmap item: widget and weekend reminder for wishlist places"),
              detail: NSLocalizedString("가장 가까운 가볼 곳을 홈 화면에서 보고, 토요일 점심 전에 한 곳을 알림으로 받아요.", comment: "Roadmap item detail: wishlist widget and reminder")),

        .init(id: "ipad", status: .shipped("2026.48.1"),
              title: NSLocalizedString("아이패드에서 지도와 목록을 함께", comment: "Roadmap item: iPad layout"),
              detail: NSLocalizedString("큰 지도 옆에 다녀온 식당을 두고, 목록에서 고르면 지도가 그 집으로 가요. 여행이나 약속 장소를 고를 때 좋아요.", comment: "Roadmap item detail: iPad layout")),

        .init(id: "route.plan", status: .shipped("2026.50.1"),
              title: NSLocalizedString("가장 짧은 순서로 여러 곳 돌기", comment: "Roadmap item: plan the shortest route through several restaurants"),
              detail: NSLocalizedString("지도에서 들를 식당을 고르면 내 위치에서 가장 짧게 도는 순서를 정해 줘요. 가본 곳도 가볼 곳도 담을 수 있어요.", comment: "Roadmap item detail: shortest route")),

        .init(id: "places.avoid", status: .shipped("2026.50.1"),
              title: NSLocalizedString("안 갈 곳 표시", comment: "Roadmap item: mark places you never want to go again"),
              detail: NSLocalizedString("실망한 집이나 관심 없는 추천을 안 갈 곳으로 두면 추천과 순위에서 빠지고, 지도에는 흐리게 남아요.", comment: "Roadmap item detail: places to avoid")),

        .init(id: "famous.tips", status: .shipped("2026.50.1"),
              title: NSLocalizedString("검증된 식당 제보", comment: "Roadmap item: users can suggest restaurants or report wrong info"),
              detail: NSLocalizedString("아는 노포나 틀린 정보를 알려 주시면 확인한 뒤 실어요.", comment: "Roadmap item detail: restaurant tips")),
        .init(id: "famous.country", status: .building,
              title: NSLocalizedString("나라별로 가볼 만한 곳", comment: "Roadmap item: famous restaurants per country that fit my gourmet profile"),
              detail: NSLocalizedString("맛, 즐겨 먹는 음식, 별을 많이 주는 기준이 나와 맞는 검증된 식당을 나라마다 골라 드려요.", comment: "Roadmap item detail: famous restaurants per country")),

        // MARK: 다음에 만들어요
        // 2026-12-18 보고서 결정(CX팀): 중국어 요청 "맛 기록 · 요리 종류를 내 식으로" — 다음 주기, Pro.
        .init(id: "taste.custom", status: .planned,
              title: NSLocalizedString("맛 기록과 요리 종류를 내 식으로", comment: "Roadmap item: customize taste fields and cuisine types"),
              detail: NSLocalizedString("맛을 적는 칸과 요리 종류를 내가 쓰는 말로 바꾸고 더할 수 있어요.", comment: "Roadmap item detail: customize taste fields and cuisine types")),
        .init(id: "reviews.nearby", status: .planned,
              title: NSLocalizedString("내 주변 단골 후기", comment: "Roadmap item: nearby reviews"),
              detail: NSLocalizedString("지금 있는 곳 가까이의 단골 후기를 먼저 보여 줘요.", comment: "Roadmap item detail: nearby reviews")),
        .init(id: "taste.match", status: .building,
              title: NSLocalizedString("입맛이 비슷한 단골", comment: "Roadmap item: regulars with similar taste"),
              detail: NSLocalizedString("맛 지도가 나와 가까운 사람의 단골 후기를 먼저 보여 줘요.", comment: "Roadmap item detail: regulars with similar taste")),
        .init(id: "a11y.voiceover", status: .building,
              title: NSLocalizedString("VoiceOver로 더 편하게", comment: "Roadmap item: VoiceOver"),
              detail: NSLocalizedString("화면 읽기 기능이 단추와 내용을 빠짐없이, 알맞은 순서로 읽어 줘요.", comment: "Roadmap item detail: VoiceOver")),
        .init(id: "a11y.largetext", status: .building,
              title: NSLocalizedString("큰 글씨에 맞춘 화면", comment: "Roadmap item: larger text layouts"),
              detail: NSLocalizedString("글자 크기를 키워도 잘리지 않고 보기 좋게 다시 배치돼요.", comment: "Roadmap item detail: larger text layouts")),
        .init(id: "display.dark", status: .planned,
              title: NSLocalizedString("다크 모드", comment: "Roadmap item: dark mode"),
              detail: NSLocalizedString("어두운 화면에서도 글자와 단추가 또렷하게 보여요.", comment: "Roadmap item detail: dark mode")),
        .init(id: "a11y.contrast", status: .building,
              title: NSLocalizedString("보기 편한 색과 대비", comment: "Roadmap item: colors and contrast"),
              detail: NSLocalizedString("대비를 높이거나 색을 구별하기 어려워도 지도와 목록을 알아볼 수 있어요.", comment: "Roadmap item detail: colors and contrast")),
        .init(id: "a11y.motion", status: .building,
              title: NSLocalizedString("움직임 줄이기", comment: "Roadmap item: reduce motion"),
              detail: NSLocalizedString("움직임 줄이기를 켜면 화면 효과가 차분해져요.", comment: "Roadmap item detail: reduce motion")),
        .init(id: "a11y.keyboard", status: .planned,
              title: NSLocalizedString("키보드로 조작하기", comment: "Roadmap item: keyboard control"),
              detail: NSLocalizedString("아이패드에서 키보드만으로 주요 기능을 쓸 수 있어요.", comment: "Roadmap item detail: keyboard control")),
        .init(id: "lang.english", status: .shipped("1.0.2"),
              title: NSLocalizedString("영어 지원", comment: "Roadmap item: English"),
              detail: NSLocalizedString("앱을 영어로도 쓸 수 있어요.", comment: "Roadmap item detail: English")),
        .init(id: "lang.more", status: .shipped("1.0.2"),
              title: NSLocalizedString("더 많은 언어", comment: "Roadmap item: more languages"),
              detail: NSLocalizedString("더 많은 나라 말로 앱을 쓸 수 있게 해요.", comment: "Roadmap item detail: more languages")),
        .init(id: "onboarding", status: .building,
              title: NSLocalizedString("처음 쓰는 분을 위한 안내", comment: "Roadmap item: first-run guide"),
              detail: NSLocalizedString("처음 열었을 때 무엇을 할 수 있는지 짧게 보여 줘요.", comment: "Roadmap item detail: first-run guide")),
        .init(id: "whatsnew", status: .planned,
              title: NSLocalizedString("업데이트 소식", comment: "Roadmap item: what's new after an update"),
              detail: NSLocalizedString("업데이트 뒤 처음 열 때 무엇이 새로 생겼는지 알려 줘요.", comment: "Roadmap item detail: what's new after an update")),
        .init(id: "tips", status: .planned,
              title: NSLocalizedString("쓰는 요령 알려 주기", comment: "Roadmap item: tips"),
              detail: NSLocalizedString("알아 두면 편한 기능을 알맞은 때에 살짝 알려 줘요.", comment: "Roadmap item detail: tips")),
        .init(id: "haptics", status: .planned,
              title: NSLocalizedString("손끝으로 느끼는 반응", comment: "Roadmap item: haptics"),
              detail: NSLocalizedString("가게를 저장하거나 방문을 남길 때 가볍게 떨려서 알려 줘요.", comment: "Roadmap item detail: haptics")),
        .init(id: "widgets", status: .planned,
              title: NSLocalizedString("홈 화면 위젯", comment: "Roadmap item: home screen widgets"),
              detail: NSLocalizedString("앱을 열지 않고 홈 화면에서 내 맛집을 바로 확인해요.", comment: "Roadmap item detail: home screen widgets")),
        .init(id: "shortcuts", status: .shipped("1.0.2"),
              title: NSLocalizedString("Siri와 단축어", comment: "Roadmap item: Siri and Shortcuts"),
              detail: NSLocalizedString("Siri에게 말하거나 단축어로 바로 방문을 기록해요.", comment: "Roadmap item detail: Siri and Shortcuts")),
        .init(id: "siri-ai", status: .planned,
              title: NSLocalizedString("앱 이름 없이 Siri에게", comment: "Roadmap item: siri-ai"),
              detail: NSLocalizedString("Siri에게 앱 이름을 말하지 않아도 내 맛집을 찾아 바로 열어요.", comment: "Roadmap item detail: siri-ai")),
        .init(id: "lock.faceid", status: .planned,
              title: NSLocalizedString("Face ID 잠금", comment: "Roadmap item: Face ID lock"),
              detail: NSLocalizedString("Face ID나 Touch ID로 앱을 잠가 내 맛집 기록을 지켜요.", comment: "Roadmap item detail: Face ID lock")),
        .init(id: "fold", status: .shipped("1.0.2"),
              title: NSLocalizedString("펼치는 아이폰 화면", comment: "Roadmap item: foldable iPhone layout"),
              detail: NSLocalizedString("펼치는 아이폰에서 넓은 화면을 두 쪽으로 나눠 써요.", comment: "Roadmap item detail: foldable iPhone layout")),
        .init(id: "autosave", status: .planned,
              title: NSLocalizedString("쓰던 방문 기록 이어서 쓰기", comment: "Roadmap item: keep a half-written visit"),
              detail: NSLocalizedString("방문 기록을 적다가 앱이 꺼져도 쓰던 내용이 남아 있어요.", comment: "Roadmap item detail: keep a half-written visit")),
    ]}
}

// MARK: - 화면

/// 설정 ▸ 앞으로 만들 기능. "이런 기능이 있으면 좋겠어요" 는 기능 제안으로 시작하는 피드백 창을 연다.
struct RoadmapScreen: View {
    @State private var showFeedback = false

    var body: some View {
        LeeoRoadmapView<RestaurantMapSpec>(onSuggest: { showFeedback = true })
            .sheet(isPresented: $showFeedback) {
                // LeeoFeedbackView 는 자기 NavigationStack 과 닫기 단추를 갖고 있다 — 감싸지 않는다.
                LeeoFeedbackView<RestaurantMapSpec>(initialType: .feature)
            }
    }
}

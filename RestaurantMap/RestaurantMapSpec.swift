import Foundation
import LeeoKit

enum RestaurantMapSpec: LeeoAppSpec {
    static let appName = "인생맛집"
    static let developerEmail = "leeo@kakao.com"
    /// 피드백에 사진을 붙여 받는다 — 글로 설명하기 어려운 것은 화면 한 장이 빠르다 (사용자 요청).
    /// 사진 필드(screenshot1~3)가 허브 Production 에 없으면 LeeoKit 이 사진만 빼고 다시 보내므로 글은 늘 간다.
    static let feedback = LeeoFeedbackConfig(containerIdentifier: "iCloud.com.Ysoup.FeedbackHub",
                                             appIdentifier: "com.Ysoup.restaurantmap",
                                             acceptsScreenshots: true)

    /// 정책 링크 — GitHub Pages(main:/docs)의 개인정보 처리방침 · 지원 · 소개 페이지.
    static let legal = LeeoLegalConfig(
        privacyURL: URL(string: "https://m1zz.github.io/RestaurantMap/privacy.html")!,
        supportURL: URL(string: "https://m1zz.github.io/RestaurantMap/support.html")!,
        marketingURL: URL(string: "https://m1zz.github.io/RestaurantMap/")!
    )

    /// 베타 테스터 모집 — 의견을 보냈거나 10번 넘게 연 사람에게만 제안 창(한 번)과 설정의 줄이 보인다.
    /// 링크는 App Store Connect > TestFlight > 외부 그룹 "테스터" 의 공개 링크(최대 20명)다.
    static let beta: LeeoBetaConfig? = LeeoBetaConfig(
        testFlightURL: URL(string: "https://testflight.apple.com/join/zW9HnbVf")!)

    /// 오래 쓴 사람에게 한 번 묻는 설문의 "어떤 일에 쓰세요?" 보기 — 글을 안 적고 눌러서 답한다.
    /// `id` 는 허브가 세는 이름이라 바꾸지 않고, 번역하지 않는다.
    static var interview: LeeoInterviewConfig {
        LeeoInterviewConfig(useChoices: [
            LeeoChoice(id: "wishlist", title: String(localized: "가 보고 싶은 식당 모아 두기")),
            LeeoChoice(id: "diary", title: String(localized: "다녀온 식당 기록하기")),
            LeeoChoice(id: "again", title: String(localized: "맛있던 식당 다시 찾기")),
            LeeoChoice(id: "share", title: String(localized: "친구에게 맛집 알려 주기")),
            LeeoChoice(id: "trip", title: String(localized: "여행 가서 먹을 곳 찾기")),
        ])
    }

    /// 수익모델 — 무료 다운로드 + 무료 · Plus · Pro. 칸마다 주 · 월 · 연 구독과 평생.
    /// (1.0.2 빌드 5 까지는 유료 다운로드였다. 그때 산 사람은 Pro 평생 → RestaurantPlan.boughtTheApp)
    /// 무엇이 어느 칸에서 열리는지는 `RestaurantFeature.tier` 한 곳, 상품은 `RestaurantPlan` 에 있다.
    static let monetization = LeeoMonetization.freemiumSubscription(
        LeeoSubscriptionConfig(
            productIDs: RestaurantPlan.productIDs,
            // 자체 약관이 없으므로 애플 표준 사용권 계약(EULA)을 건다. 구독을 파는 앱의 심사 필수 항목이다.
            termsURL: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!,
            entitlementIDs: RestaurantPlan.entitlementIDs,
            gate: LeeoGatePolicy(
                // 한도는 새 식당을 저장할 때만 본다. 이미 저장한 식당은 보기 · 고치기 · 지우기 모두 그대로다.
                freeLimits: [RestaurantFeature.restaurants.rawValue: RestaurantPlan.freeRestaurants],
                proOnly: [RestaurantFeature.visitReminder.rawValue, RestaurantFeature.backup.rawValue,
                          RestaurantFeature.countryPicks.rawValue]),
            // 선물하기 — 칸(Plus · Pro) × 기간(1개월 · 1년) 구독 선물. 보내는 사람이 소모성 선물 상품을 사면
            // 허브 공개 DB 의 오퍼 코드 묶음에서 한 장을 App Store 사용 링크로 보낸다. 받는 사람은 "사용" 한 번 —
            // 여는 것은 App Store 다(지침 3.1.1). 묶음 열쇠는 저절로 "<번들>#<구독 상품 ID>" 다.
            // ⚠️ 선물 상품은 productIDs · entitlementIDs 에 넣지 않는다. 넣으면 선물을 산 사람이 그 칸이 된다.
            moreGifts: [
                (RestaurantPlan.giftPlusMonthlyID, RestaurantPlan.plusMonthlyID, "Plus", LeeoGiftTerm.month),
                (RestaurantPlan.giftPlusYearlyID, RestaurantPlan.plusYearlyID, "Plus", .year),
                (RestaurantPlan.giftProMonthlyID, RestaurantPlan.proMonthlyID, "Pro", .month),
                (RestaurantPlan.giftProYearlyID, RestaurantPlan.proYearlyID, "Pro", .year),
            ].map { gift, grants, tier, term in
                LeeoGiftConfig(productID: gift, grantsProductID: grants,
                               containerIdentifier: "iCloud.com.Ysoup.FeedbackHub",
                               sellsGifts: true, tierName: tier, term: term)
            },
            // 개발자 응원하기(팁) — 소모성 셋. 기능을 열지 않는다.
            tipJar: LeeoTipJarConfig(productIDs: RestaurantPlan.tipProductIDs)))

    /// App Store 앱 ID — 리뷰 링크 · 친구에게 소개하기에 쓴다.
    static var appStoreID: String? { "6755934548" }

    /// 익명 사용 통계 → FeedbackHub. 없으면 bootstrap 이 스냅샷·app_open 을 건너뛴다.
    static let analytics: any LeeoAnalytics = LeeoUsageAnalytics(spec: RestaurantMapSpec.self)
}

// MARK: - 팁 (개발자 응원하기)

/// 팁 엔진은 LeeoStore 안에 있다 (결제 리스너가 하나여야 팁 거래를 서로 다투지 않는다).
@MainActor
enum RestaurantMapTip {
    static var tipJar: LeeoTipJar { Purchases.shared.tipJar }
}

/// 팁을 부탁할 만한 순간 — 지금까지 남긴 방문 기록 수. 큰 것부터.
enum RestaurantMapTipMoments {
    static let visits = [200, 50, 20]

    static func reached(visitCount n: Int) -> [LeeoTipMoment] {
        visits.filter { n >= $0 }.map { threshold in
            LeeoTipMoment(id: "visits.\(threshold)",
                          message: String(localized: "지금까지 맛집 방문 \(n)번을 기록했어요",
                                          comment: "Tip ask card: how many restaurant visits the person has logged so far"))
        }
    }

    static func reachedNow(in restaurants: [Restaurant]) -> [LeeoTipMoment] {
        reached(visitCount: restaurants.reduce(0) { $0 + ($1.visits?.count ?? 0) })
    }
}

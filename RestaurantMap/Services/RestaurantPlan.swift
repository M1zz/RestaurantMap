//
//  RestaurantPlan.swift
//  인생 맛집
//
//  어느 칸(무료 · Plus · Pro)을 쓰는가, 그 칸이 무엇을 여는가.
//
//   · 무료: 식당 30곳(가본 곳 · 가볼 곳), 지도 검색 · 위치 고르기, 방문 기록(날짜 · 별점 · 메뉴 · 사진 · 메모),
//           단골 인정 · 나의 미슐랭(앱이 매기는 순위) · 미식 기준 · 단골 후기,
//           음식별 맛 평가, 길찾기 · 전화, 식당 · 방문 기록 CSV 내보내기
//   · Plus: 식당 무제한, 음식 종류 직접 추가, 취향 프로필 수정, 미식 총평(식당별 기준 평균 · 한결같음), 단골 카드 공유
//           — 적는 것은 무료, 모아 보는 것과 꾸며 내보내는 것은 Plus 다.
//   · Pro:  Plus 전부 + 다녀온 뒤 기록 알림, iCloud 백업, 나라별로 가볼 만한 곳(나의 미식과 맞는 유명 식당),
//           맛집 카드(식당 한 곳 · 내가 꼽은 맛집 리스트를 그림으로 공유),
//           지도에서 함께한 사람으로 보기(이름을 고르면 그 사람과 간 집만 — 미리 써 보기)
//
//  ⚠️ 절대 잠그지 않는 것: 이미 저장한 식당 · 방문 기록 보기 · 고치기 · 지우기(30곳이 넘어도),
//     방문마다 적은 미식 기준 보기 · 고치기, 단골 인정 · 나의 미슐랭, 단골 후기 보기 · 올리기 · 내리기, 취향 프로필 보기, iCloud 에서 되살리기, CSV 내보내기, 접근성.
//     한도는 **새 식당을 저장할 때만** 본다.
//
//  StoreKit 은 여기 없다. 영수증은 `Purchases` 가 읽는다.
//

import Foundation
import StoreKit

/// 칸. 값이 클수록 더 많이 연다. Pro 는 Plus 를 전부 포함한다.
enum RestaurantTier: Int, Comparable, CaseIterable {
    case free = 0
    case plus = 1
    case pro = 2

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }

    var title: String {
        switch self {
        case .free: String(localized: "무료", comment: "Plan name: free tier")
        case .plus: String(localized: "인생 맛집 Plus", comment: "Plan name: Plus tier")
        case .pro:  String(localized: "인생 맛집 Pro", comment: "Plan name: Pro tier")
        }
    }
}

/// 값을 받고 여는 것. 페이월 · 설정 · 잠금 자리가 모두 이 목록만 읽는다.
enum RestaurantFeature: String, Identifiable, CaseIterable {
    case restaurants
    case customCategory
    case tasteProfile
    case gourmetSummary
    case regularCard
    case visitReminder
    case backup
    case countryPicks
    case avoid
    case placeCard
    case companionMap

    var id: String { rawValue }

    /// 이 기능을 여는 가장 낮은 칸.
    var tier: RestaurantTier {
        switch self {
        case .restaurants, .customCategory, .tasteProfile, .gourmetSummary, .regularCard, .avoid: .plus
        case .visitReminder, .backup, .countryPicks, .placeCard, .companionMap: .pro
        }
    }
}

enum RestaurantPlan {

    // MARK: - 무료 한도

    /// 가본 곳 · 가볼 곳을 합친 식당 수. 처음 쓰는 사람은 10곳, 2026.52 전부터 쓰던 사람은 30곳 그대로다
    /// (쓰던 사람이 쓰던 것을 잃지 않게).
    /// 10 의 근거(2026-12-21, 기기 427대): 5곳쯤 저장한 사람의 71% 가 일주일 넘게 이어 쓴다 — "좋다" 가 생기는 자리다.
    /// 그 두 배까지는 무료로 두어 습관이 붙은 뒤에 요금제를 보인다.
    static var freeRestaurants: Int { isEarlyUser ? earlyFreeRestaurants : newFreeRestaurants }
    static let newFreeRestaurants = 10
    static let earlyFreeRestaurants = 30

    private static let earlyUserKey = "plan.earlyUser"
    /// 한도가 10곳으로 바뀌기 전부터 쓰던 사람인가. 한 번 옛 사용자로 적히면 바뀌지 않는다.
    static func isEarlyUser(in defaults: UserDefaults = .standard) -> Bool { defaults.bool(forKey: earlyUserKey) }
    static var isEarlyUser: Bool { isEarlyUser() }

    /// 앱을 켤 때 LeeoKit 이 실행을 세기 **전에** 한 번 부른다. 이 기기에서 켠 적이 있으면 옛 사용자다.
    static func settleFreeLimit(priorLaunches: Int, defaults: UserDefaults = .standard) {
        guard defaults.object(forKey: earlyUserKey) == nil else { return }
        defaults.set(priorLaunches > 0, forKey: earlyUserKey)
    }

    /// 한도가 바뀌기 전 날짜의 식당이 있으면 옛 사용자다 — 새 기기에서 백업 · iCloud 로 옮겨 온 사람.
    static let limitChangeDate = DateComponents(calendar: Calendar(identifier: .gregorian),
                                                year: 2026, month: 12, day: 22).date ?? .distantPast
    static func noteSavedDates(_ dates: [Date], defaults: UserDefaults = .standard) {
        guard !isEarlyUser(in: defaults), dates.contains(where: { $0 < limitChangeDate }) else { return }
        defaults.set(true, forKey: earlyUserKey)
    }

    // MARK: - 상품 ID
    //
    // ⚠️ App Store Connect · Products.storekit 과 글자 하나까지 같아야 한다.
    //    주 · 월 · 연 구독 여섯은 한 구독 그룹에 넣는다. Pro 가 위 단계라 서로 갈아탈 수 있다.

    private static let base = "com.Ysoup.restaurantmap"

    static let plusWeeklyID   = base + ".plus.weekly"
    static let plusMonthlyID  = base + ".plus.monthly"
    static let plusYearlyID   = base + ".plus.yearly"
    static let plusLifetimeID = base + ".plus.lifetime"
    static let proWeeklyID    = base + ".pro.weekly"
    static let proMonthlyID   = base + ".pro.monthly"
    static let proYearlyID    = base + ".pro.yearly"
    static let proLifetimeID  = base + ".pro.lifetime"
    /// Plus 평생을 산 사람이 Pro 평생으로 올리는 값.
    static let upgradeID      = base + ".pro.upgrade"
    /// 구독 중인 사람의 졸업가 Pro 평생 (→ LeeoGraduation).
    static let graduateID     = base + ".pro.graduate"

    /// 구독 선물(소모성). 사면 받는 사람에게 그 구독의 무료 기간(1개월 · 1년)이 App Store 오퍼 코드로 간다.
    /// 값은 같은 구독보다 20% 싸다(2026-12-15 결정). 산 사람에게는 아무것도 열지 않는다 — `productIDs` · `tierByProduct` 에 넣지 않는다.
    static let giftPlusMonthlyID = base + ".gift.plus.monthly"
    static let giftPlusYearlyID  = base + ".gift.plus.yearly"
    static let giftProMonthlyID  = base + ".gift.pro.monthly"
    static let giftProYearlyID   = base + ".gift.pro.yearly"

    /// 개발자 응원 팁. 아무것도 열지 않는다 — `productIDs` · `tierByProduct` 에 넣지 않는다.
    static let tipProductIDs = [base + ".tip.small", base + ".tip.medium", base + ".tip.large"]

    /// 상품마다 여는 칸. 구독은 같은 칸의 평생과 같은 권한, 올리기 · 졸업은 Pro 평생이다.
    static let tierByProduct: [String: RestaurantTier] = [
        plusWeeklyID: .plus, plusMonthlyID: .plus, plusYearlyID: .plus, plusLifetimeID: .plus,
        proWeeklyID: .pro, proMonthlyID: .pro, proYearlyID: .pro, proLifetimeID: .pro,
        upgradeID: .pro, graduateID: .pro,
    ]

    /// 페이월이 불러올 상품. 스토어에 아직 없는 상품은 불러와지지 않고, 그 단추는 서지 않는다.
    static let productIDs: [String] = [
        plusWeeklyID, plusMonthlyID, plusYearlyID, plusLifetimeID,
        proWeeklyID, proMonthlyID, proYearlyID, proLifetimeID,
        upgradeID, graduateID,
    ]

    static var entitlementIDs: Set<String> { Set(tierByProduct.keys) }

    /// 자동 갱신 구독 (구독 졸업을 제안할 대상).
    static let subscriptionIDs: Set<String> = [
        plusWeeklyID, plusMonthlyID, plusYearlyID, proWeeklyID, proMonthlyID, proYearlyID,
    ]

    static let lifetimeIDs: Set<String> = [plusLifetimeID, proLifetimeID, upgradeID, graduateID]

    /// 칸을 사는 상품 (올리기 · 졸업 제외). 이 중 하나라도 불러와야 '판다'고 본다.
    static let planIDs: Set<String> = subscriptionIDs.union([plusLifetimeID, proLifetimeID])

    /// 가진 상품들이 여는 칸. 가장 높은 것.
    static func tier(owning productIDs: Set<String>) -> RestaurantTier {
        productIDs.compactMap { tierByProduct[$0] }.max() ?? .free
    }

    static func ownsLifetime(_ tier: RestaurantTier, in productIDs: Set<String>) -> Bool {
        productIDs.contains { lifetimeIDs.contains($0) && tierByProduct[$0] == tier }
    }

    // MARK: - 이미 산 사람

    /// 유료 다운로드(₩4,400)였던 마지막 빌드 — 1.0.2 빌드 5. 그때까지 받은 사람은 이미 앱을 산 사람이라 Pro 평생이다.
    /// ⚠️ 페이월이 든 빌드의 번호는 이보다 커야 한다. 이 빌드를 내기 전에 페이월 없는 빌드를 또 내면 이 값을 그 번호로 올린다.
    static let lastPaidBuild = 5

    /// App Store 에서 처음 받은 빌드가 유료 다운로드 때인가.
    /// `originalAppVersion` 은 iOS 에서 빌드 번호다. 샌드박스 · Xcode 는 늘 "1.0" 을 돌려주므로 실제 App Store 만 본다.
    static func boughtTheApp() async -> Bool {
        guard case .verified(let app)? = try? await AppTransaction.shared,
              app.environment == .production,
              let build = Int(app.originalAppVersion.split(separator: ".").first ?? "") else { return false }
        return build <= lastPaidBuild
    }

    // MARK: - 기억해 두는 것

    private static let tierKey = "plan.tier"
    private static let everSoldKey = "plan.everSold"

    /// 마지막으로 확인한 칸. **nil 은 '무료'가 아니라 '아직 App Store 에 묻지 않았다'** 이다.
    static var cachedTier: RestaurantTier? {
        (UserDefaults.standard.object(forKey: tierKey) as? Int).flatMap(RestaurantTier.init(rawValue:))
    }

    static func setTier(_ tier: RestaurantTier) {
        guard cachedTier != tier else { return }
        UserDefaults.standard.set(tier.rawValue, forKey: tierKey)
    }

    /// 이 기기에서 칸 상품을 한 번이라도 불러왔는가.
    /// 상품을 App Store Connect 에 만들기 전에 이 빌드가 나가도, 살 수 없는 것으로 막히는 사람이 없게 한다.
    /// 한 번 불러온 뒤로는 네트워크가 끊겨도 영수증대로 막는다.
    static var everSold: Bool {
        get { UserDefaults.standard.bool(forKey: everSoldKey) }
        set { UserDefaults.standard.set(newValue, forKey: everSoldKey) }
    }
}

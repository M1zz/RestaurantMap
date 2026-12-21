//
//  PlaceKind.swift
//  인생 맛집
//
//  식당 · 카페 · 디저트 — 순위는 이 안에서만 매긴다.
//
//  단골 카페와 단골 고깃집이 한 줄에서 1위를 다투면 둘 다 뜻이 흐려진다(2026-12-22 사용자).
//  그래서 나의 미슐랭 · 내 이름을 건 맛집은 종류마다 따로 1위부터 세우고, 지도 핀에도 카페 · 디저트 표시를 단다.
//  종류는 음식 종류(`FoodCategory`)가 정한다 — 사람이 따로 고르지 않는다.
//

import Foundation

enum PlaceKind: String, CaseIterable, Identifiable, Comparable {
    case meal, cafe, dessert

    var id: String { rawValue }

    /// 화면 이름. 이미 24개 언어로 옮겨 둔 낱말을 쓴다.
    var title: String {
        switch self {
        case .meal: String(localized: "식당")
        case .cafe: String(localized: "카페")
        case .dessert: String(localized: "디저트")
        }
    }

    var emoji: String {
        switch self {
        case .meal: "🍽️"
        case .cafe: "☕️"
        case .dessert: "🍰"
        }
    }

    /// 목록에서 서는 차례 — 식당 먼저.
    static func < (lhs: Self, rhs: Self) -> Bool {
        allCases.firstIndex(of: lhs)! < allCases.firstIndex(of: rhs)!
    }

    // 기본 음식 종류 id (→ FoodCategoryRepository.builtInCategories). 바뀌지 않는다.
    private static let cafeIDs: Set<String> = [
        "00000000-0000-0000-0000-000000000007", // 커피
        "00000000-0000-0000-0000-00000000001B", // 차 · 음료
    ]
    private static let dessertIDs: Set<String> = [
        "00000000-0000-0000-0000-00000000000E", // 디저트
        "00000000-0000-0000-0000-000000000010", // 베이커리
    ]

    init(_ category: FoodCategory) {
        let id = category.id.uuidString.uppercased()
        if Self.cafeIDs.contains(id) {
            self = .cafe
        } else if Self.dessertIDs.contains(id) {
            self = .dessert
        } else if category.isCustom, category.tasteFamily == .sweet {
            // 직접 만든 종류는 '디저트 · 커피' 계열을 골랐으면 디저트로 본다
            self = .dessert
        } else {
            self = .meal
        }
    }
}

extension Restaurant {
    var placeKind: PlaceKind { PlaceKind(foodCategory) }

    /// "나의 미슐랭 2위". 카페 · 디저트는 종류를 앞에 붙인다 — "카페 · 나의 미슐랭 1위".
    func michelinTitle(rank: Int) -> String {
        let title = String(localized: "나의 미슐랭 \(rank)위")
        return placeKind == .meal ? title : "\(placeKind.title) · \(title)"
    }
}

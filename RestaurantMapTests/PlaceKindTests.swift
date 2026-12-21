//
//  PlaceKindTests.swift
//  인생 맛집
//
//  식당 · 카페 · 디저트 — 순위는 종류 안에서만 매긴다. 단골 카페가 고깃집과 1위를 다투지 않는다.
//

import XCTest
import SwiftData
@testable import RestaurantMap

@MainActor
final class PlaceKindTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }

    override func setUp() async throws {
        let schema = Schema([Restaurant.self, TasteProfile.self, Visit.self, VisitPhoto.self, MenuItem.self])
        container = try ModelContainer(
            for: schema,
            configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        )
    }

    override func tearDown() async throws { container = nil }

    private func category(_ name: String) -> FoodCategory {
        FoodCategoryRepository.builtInCategories.first { $0.name == name }!
    }

    /// 서로 다른 날 `days` 번 다녀온 단골, 점수는 `score`.
    private func place(_ name: String, _ categoryName: String, days: Int, score: Int = 90) -> Restaurant {
        let r = Restaurant(name: name, address: "", latitude: 37.5, longitude: 127, foodCategory: category(categoryName))
        context.insert(r)
        for day in 1...days {
            let v = Visit(restaurant: r, visitDate: Date().addingTimeInterval(-Double(day) * 86_400), rating: 4)
            v.score = score
            context.insert(v)
        }
        try? context.save()
        return r
    }

    func testCategoriesFallIntoKinds() {
        XCTAssertEqual(PlaceKind(category("커피")), .cafe)
        XCTAssertEqual(PlaceKind(category("차 · 음료")), .cafe)
        XCTAssertEqual(PlaceKind(category("디저트")), .dessert)
        XCTAssertEqual(PlaceKind(category("베이커리")), .dessert)
        XCTAssertEqual(PlaceKind(category("한식")), .meal)
        XCTAssertEqual(PlaceKind(category("브런치")), .meal, "브런치는 밥이다")
        XCTAssertEqual(PlaceKind(category("술집")), .meal)
    }

    /// 카페를 더 자주 가도 식당 순위를 빼앗지 않는다 — 종류마다 1위가 따로 있다.
    func testEachKindHasItsOwnFirstPlace() {
        let cafe = place("단골 카페", "커피", days: 9)
        let bbq = place("고깃집", "바비큐", days: 4)
        let cake = place("케이크집", "디저트", days: 5)
        let all = [cafe, bbq, cake]

        XCTAssertEqual(all.rankedRegulars(.meal).map(\.name), ["고깃집"])
        XCTAssertEqual(all.rankedRegulars(.cafe).map(\.name), ["단골 카페"])
        XCTAssertEqual(all.rankedRegulars(.dessert).map(\.name), ["케이크집"])

        let ranks = all.regularRanks()
        XCTAssertEqual(ranks[bbq.persistentModelID], 1)
        XCTAssertEqual(ranks[cafe.persistentModelID], 1)
        XCTAssertEqual(ranks[cake.persistentModelID], 1)
        XCTAssertEqual(all.topRegular?.name, "고깃집", "가장 앞의 단골은 식당 1위")
    }

    func testSignaturePicksStayInTheirKind() {
        let cafe = place("점수 높은 카페", "커피", days: 1, score: 99)
        let meal = place("한식집", "한식", days: 1, score: 80)
        let all = [cafe, meal]
        XCTAssertEqual(all.signaturePicks(.meal).map(\.name), ["한식집"])
        XCTAssertEqual(all.signaturePicks(.cafe).map(\.name), ["점수 높은 카페"])
    }

    func testRankTitleNamesTheKind() {
        let cafe = place("카페", "커피", days: 4)
        let meal = place("식당", "한식", days: 4)
        XCTAssertEqual(meal.michelinTitle(rank: 1), String(localized: "나의 미슐랭 \(1)위"))
        XCTAssertTrue(cafe.michelinTitle(rank: 1).hasPrefix(PlaceKind.cafe.title))
    }
}

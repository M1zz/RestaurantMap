import XCTest
import SwiftData
@testable import RestaurantMap

/// 여정 맨 위 카드첩 — 같은 집은 몇 번을 가도 카드 한 장이다.
@MainActor
final class CardShelfTests: XCTestCase {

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

    /// 방문마다 별점을 하나씩 준다. 앞의 것이 가장 최근이고, 모두 사진이 있다.
    private func restaurant(_ name: String, ratings: [Int]) -> Restaurant {
        let r = Restaurant(name: name, address: "", latitude: 37.5, longitude: 127.0)
        context.insert(r)
        for (index, rating) in ratings.enumerated() {
            let v = Visit(restaurant: r, visitDate: Date(timeIntervalSinceNow: -Double(index) * 86_400), rating: rating)
            context.insert(v)
            let photo = VisitPhoto(data: Data([0]))
            context.insert(photo)
            photo.visit = v
        }
        return r
    }

    func testOneCardPerRestaurantShowingItsBestDay() {
        let cards = CardShelf.cards(from: [
            restaurant("단골집", ratings: [3, 5, 4]),
            restaurant("한 번 간 집", ratings: [4]),
        ])
        XCTAssertEqual(cards.map(\.restaurant.name).sorted(), ["단골집", "한 번 간 집"],
                       "여러 번 간 집도 카드는 한 장")
        XCTAssertEqual(cards.first { $0.restaurant.name == "단골집" }?.visit.rating, 5,
                       "그 집에서 가장 좋았던 날이 카드가 된다")
    }
}

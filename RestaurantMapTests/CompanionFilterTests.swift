//
//  CompanionFilterTests.swift
//  인생 맛집
//
//  지도에서 "누구와 간 곳" 보기 — 방문에 적은 함께한 사람으로 식당이 골라지는지.
//

import XCTest
import SwiftData
@testable import RestaurantMap

@MainActor
final class CompanionFilterTests: XCTestCase {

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

    /// 방문마다 함께한 사람 목록을 하나씩 준다. 빈 목록은 혼자 간 날.
    private func restaurant(_ name: String, visits: [[String]]) -> Restaurant {
        let r = Restaurant(name: name, address: "", latitude: 37.5, longitude: 127.0)
        context.insert(r)
        for (index, companions) in visits.enumerated() {
            let v = Visit(restaurant: r, visitDate: Date(timeIntervalSinceNow: -Double(index) * 86_400), rating: 4)
            v.companions = companions
            context.insert(v)
        }
        return r
    }

    func testPicksOnlyPlacesVisitedWithThatPerson() {
        let list = [
            restaurant("둘이", visits: [["지은"]]),
            restaurant("여럿이", visits: [["민수", "지은"], []]),
            restaurant("혼밥", visits: [[]]),
            restaurant("가볼 곳", visits: []),
        ]
        XCTAssertEqual(list.filter { $0.matches(.with("지은")) }.map(\.name), ["둘이", "여럿이"])
        XCTAssertEqual(list.filter { $0.matches(.with("민수")) }.map(\.name), ["여럿이"])
        XCTAssertEqual(list.filter { $0.matches(.solo) }.map(\.name), ["여럿이", "혼밥"],
                       "혼자 간 날이 하루라도 있으면 혼자 간 곳이고, 방문이 없는 집은 아니다")
    }

    func testNamesIgnoreCaseAndSurroundingSpaces() {
        let r = restaurant("bistro", visits: [[" Anna "]])
        XCTAssertTrue(r.matches(.with("anna")))
        XCTAssertFalse(r.matches(.solo), "빈칸만 있는 이름이 아니면 혼자가 아니다")
        XCTAssertTrue(restaurant("빈칸", visits: [["  "]]).matches(.solo), "빈칸뿐인 이름은 안 적은 것과 같다")
    }

    func testNamesAreOrderedByHowManyPlacesWeShared() {
        let list = [
            restaurant("a", visits: [["가람"], ["가람"], ["가람", "민수"]]),
            restaurant("b", visits: [["민수", "지은"]]),
            restaurant("c", visits: [["지은"], ["Jieun"]]),
            restaurant("d", visits: [["지은"]]),
        ]
        let names = list.companionNames
        XCTAssertEqual(Array(names.prefix(2)), ["지은", "민수"], "여러 집을 함께 간 사람부터 — 지은 세 곳, 민수 두 곳")
        XCTAssertEqual(Set(names.dropFirst(2)), ["가람", "Jieun"], "같은 집을 여러 번 가도 한 곳으로 센다 — 가람은 세 번 갔어도 한 곳")
    }

    func testRestaurantListsItsCompanionsNewestFirst() {
        let r = restaurant("집", visits: [["지은"], ["민수", "지은"]])
        XCTAssertEqual(r.companionNames, ["지은", "민수"])
    }
}

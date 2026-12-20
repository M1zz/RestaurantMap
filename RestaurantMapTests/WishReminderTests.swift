import CoreLocation
import XCTest
@testable import RestaurantMap

/// 가볼 곳 다시 떠올리기: 주말 점심 알림을 거는 날과 위젯이 고르는 집.
final class WishReminderTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return c
    }()

    private func place(_ name: String, _ latitude: Double = 37) -> WishPlace {
        WishPlace(name: name, address: "", symbol: "fork.knife", latitude: latitude, longitude: 127)
    }

    private func date(_ day: Int, _ hour: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    func testSaturdaysBeforeLunchWithADifferentPlaceEachWeek() {
        let places = (1...6).map { place("집\($0)") }
        let plan = WishReminder.plan(places, from: date(20, 10), calendar: calendar)   // 일요일
        XCTAssertEqual(plan.count, 4)
        XCTAssertEqual(plan[0].date, date(26, 11))
        XCTAssertTrue(plan.allSatisfy { calendar.component(.weekday, from: $0.date) == 7 })
        XCTAssertEqual(Set(plan.map(\.place.name)).count, 4)
        // 주중에 다시 걸어도 그 주의 집은 그대로다
        XCTAssertEqual(WishReminder.plan(places, from: date(24, 9), calendar: calendar)[0].place, plan[0].place)
    }

    func testFewPlacesMeanFewReminders() {
        XCTAssertTrue(WishReminder.plan([], from: .now).isEmpty)
        XCTAssertEqual(WishReminder.plan([place("하나")], from: .now).count, 1)
    }

    func testWidgetPicksTheNearestOrTheLatest() {
        let places = [place("먼 집", 38), place("가까운 집", 37.01)]
        XCTAssertEqual(WishShelf.pick(from: places, near: CLLocation(latitude: 37, longitude: 127))?.name, "가까운 집")
        XCTAssertEqual(WishShelf.pick(from: places, near: nil)?.name, "먼 집")
        XCTAssertNil(WishShelf.pick(from: [], near: nil))
    }

    func testWidgetLinkOpensTheSamePlace() throws {
        let url = try XCTUnwrap(place("김밥 & 라면 100%").url)
        XCTAssertEqual(WishPlace.name(in: url), "김밥 & 라면 100%")
        XCTAssertNil(WishPlace.name(in: URL(string: "com.ysoup.restaurantmap://handoff/visit?name=a")!))
    }
}

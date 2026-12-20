import XCTest
@testable import RestaurantMap

/// 여정의 숫자 아래 단위는 수에 맞는 꼴이고, 숫자는 따로 그리므로 글에 다시 나오지 않는다.
final class JourneyUnitTests: XCTestCase {
    private func units(_ count: Int, _ language: String) throws -> [String] {
        let path = try XCTUnwrap(Bundle.main.path(forResource: language, ofType: "lproj"))
        let bundle = try XCTUnwrap(Bundle(path: path)), locale = Locale(identifier: language)
        return [JourneyView.unit(of: String(localized: "\(count) 식당", bundle: bundle, locale: locale)),
                JourneyView.unit(of: String(localized: "\(count) 다녀온 날", bundle: bundle, locale: locale)),
                JourneyView.unit(of: String(localized: "\(count) 단골", bundle: bundle, locale: locale))]
    }

    func testUnitsAgreeWithTheCount() throws {
        XCTAssertEqual(try units(1, "en"), ["Restaurant", "Day Visited", "Regular Spot"])
        XCTAssertEqual(try units(2, "en"), ["Restaurants", "Days Visited", "Regular Spots"])
        XCTAssertEqual(try units(0, "en"), ["Restaurants", "Days Visited", "Regular Spots"])
        XCTAssertEqual(try units(3, "ru")[0], "Заведения")
        XCTAssertEqual(try units(5, "ko"), ["식당", "다녀온 날", "단골"])
    }
}

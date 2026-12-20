import XCTest

/// 앱이 켜지는지만 본다. 꼼꼼한 검사는 분리된 QA 세션이 QA/ 아래에 쓴다.
final class LaunchSmokeTests: XCTestCase {
    func testAppLaunches() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
    }

    /// 취향의 검증된 식당은 줄 가운데를 눌러도 열린다 (QA-1). 예시 기록은 이번 실행의 메모리에만 있다.
    func testFamousRowOpensFromItsMiddle() {
        let app = XCUIApplication()
        app.launchArguments = ["-screenshotScene", "taste", "-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launch()
        let header = app.staticTexts["입맛이 비슷한 검증된 식당"].firstMatch
        for _ in 0..<8 where !(header.exists && header.frame.midY < 450) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(header.exists, "검증된 식당 칸이 없다")
        let rows = app.buttons.matching(NSPredicate(format: "label CONTAINS ' · '")).allElementsBoundByIndex
        guard let row = rows.first(where: { $0.frame.minY > header.frame.maxY && $0.isHittable }) else {
            return XCTFail("검증된 식당 줄이 없다")
        }
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        let place = app.navigationBars.buttons["닫기"].firstMatch
        XCTAssertTrue(place.waitForExistence(timeout: 5), "줄 가운데를 눌렀는데 식당이 열리지 않는다")
    }
}

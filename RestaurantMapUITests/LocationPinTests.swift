import XCTest

/// 위치 고치기: 핀은 누른 자리로만 옮겨 가고, 지도를 밀거나 확대해도 그 자리에 꽂혀 있다.
final class LocationPinTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testPinMovesOnlyWhenTapped() {
        let app = XCUIApplication()
        app.launchArguments = ["-screenshotScene", "list", "-welcome.regulars.seen", "YES", "-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launch()
        let add = app.buttons["식당 추가"].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 15))
        add.tap()
        XCTAssertTrue(app.textFields["식당 이름"].waitForExistence(timeout: 10), "식당 추가가 열리지 않는다")
        let fix = app.buttons["위치 고치기"].firstMatch
        for _ in 0..<6 where !(fix.exists && fix.isHittable) { app.swipeUp(velocity: .slow) }
        fix.tap()

        let pin = app.descendants(matching: .any)["locationPin"].firstMatch
        XCTAssertTrue(pin.waitForExistence(timeout: 10), "핀이 없다")
        sleep(2)
        shot("1-open")
        let screen = app.windows.firstMatch
        func at(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate {
            screen.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y))
        }

        // 누르면 핀 끝이 그 자리로 온다
        let target = at(0.35, 0.4)
        target.tap()
        sleep(1)
        shot("2-tapped")
        XCTAssertEqual(pin.frame.midX, target.screenPoint.x, accuracy: 6)
        XCTAssertEqual(pin.frame.maxY, target.screenPoint.y, accuracy: 12)

        // 밀면 핀은 지도를 따라 움직인다 — 화면 가운데로 돌아오지 않는다
        let before = pin.frame
        at(0.5, 0.6).press(forDuration: 0.05, thenDragTo: at(0.7, 0.7), withVelocity: .slow, thenHoldForDuration: 0.5)
        sleep(1)
        shot("3-dragged")
        XCTAssertEqual(pin.frame.midX - before.midX, screen.frame.width * 0.2, accuracy: 25)
        XCTAssertEqual(pin.frame.midY - before.midY, screen.frame.height * 0.1, accuracy: 25)

        // 두 번 눌러 확대해도 핀이 그리로 옮겨 가지 않는다
        let zoom = at(0.6, 0.6)
        zoom.doubleTap()
        sleep(2)
        shot("4-zoomed")
        if pin.exists {
            let gap = hypot(pin.frame.midX - zoom.screenPoint.x, pin.frame.maxY - zoom.screenPoint.y)
            XCTAssertGreaterThan(gap, 40, "두 번 눌러 확대했는데 핀이 옮겨 갔다")
        }
        app.navigationBars["위치 선택"].buttons["선택"].tap()
        XCTAssertTrue(app.navigationBars["위치 선택"].waitForNonExistence(timeout: 5))
    }
}

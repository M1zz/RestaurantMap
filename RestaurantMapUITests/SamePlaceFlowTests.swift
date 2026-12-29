import XCTest

/// 같은 식당은 한 곳, 방문은 여러 번 — 사용자가 겪은 두 길을 화면에서 끝까지 눌러 본다.
/// 예시 기록은 이번 실행의 메모리에만 있다 (→ ScreenshotSeed).
final class SamePlaceFlowTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func start(_ scene: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-screenshotScene", scene, "-welcome.regulars.seen", "YES", "-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launch()
        return app
    }

    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func rows(_ app: XCUIApplication, _ name: String) -> XCUIElementQuery {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", name))
    }

    /// 이미 둘로 저장된 집: 켜면 묻고, 합치면 한 곳에 방문이 모인다.
    func testDuplicatesAreFoundAndMerged() {
        let app = start("duplicates")
        XCTAssertTrue(app.navigationBars["한 곳으로 합치기"].waitForExistence(timeout: 15), "둘로 저장된 집이 있는데 묻지 않는다")
        sleep(1) // 창이 다 올라온 뒤에
        XCTAssertTrue(app.buttons["합치기"].isHittable, "합치기 단추가 화면에 없다")
        shot("1-ask")
        app.buttons["합치기"].tap()
        XCTAssertTrue(app.navigationBars["한 곳으로 합치기"].waitForNonExistence(timeout: 10), "합쳤는데 창이 닫히지 않는다")

        app.tabBars.buttons["목록"].tap()
        let row = rows(app, "불과 참나무").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        XCTAssertTrue(app.buttons["편집"].waitForExistence(timeout: 5))
        shot("2-detail")
        let menu = app.buttons.matching(NSPredicate(format: "label CONTAINS '메뉴 관리'")).firstMatch
        for _ in 0..<8 where !menu.isHittable { app.swipeUp(velocity: .slow) }
        menu.tap()
        // 합쳐 온 방문에 글로만 적힌 메뉴를 메뉴판에 올린다
        let eaten = app.buttons["스시 하루"].firstMatch
        XCTAssertTrue(eaten.waitForExistence(timeout: 5), "합쳐 온 방문의 메뉴가 메뉴판에 보이지 않는다")
        shot("3-menu-before")
        eaten.tap()
        XCTAssertTrue(app.buttons["메뉴 추가"].waitForExistence(timeout: 5), "메뉴판에 올라가지 않는다")
        shot("4-menu-after")
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["편집"].tap()
        XCTAssertTrue(app.textFields["식당 이름"].waitForExistence(timeout: 3) && app.textFields["식당 이름"].isHittable, "편집을 눌렀는데 고칠 칸이 바로 보이지 않는다")
        shot("5-edit")
        let merge = app.buttons["다른 식당과 합치기"]
        for _ in 0..<8 where !merge.isHittable { app.swipeUp(velocity: .slow) }
        merge.tap()
        XCTAssertTrue(app.navigationBars["다른 식당과 합치기"].waitForExistence(timeout: 5))
        shot("6-picker")
    }

    /// 같은 식당을 두 번 추가하면 두 번째는 그 집의 방문이 된다.
    func testAddingSamePlaceTwiceAddsVisit() {
        let app = start("list")
        for round in 1...2 {
            let add = app.buttons["식당 추가"].firstMatch
            XCTAssertTrue(add.waitForExistence(timeout: 15))
            add.tap()
            let name = app.textFields["식당 이름"]
            XCTAssertTrue(name.waitForExistence(timeout: 8))
            name.tap(); name.typeText(round == 1 ? "zebra diner" : "Zebra Diner")
            let address = app.textFields["주소"]
            address.tap(); address.typeText("Test-ro 12")
            let notice = app.switches["다른 식당으로 따로 저장"].firstMatch
            if round == 2 {
                for _ in 0..<5 where !notice.exists { app.swipeDown(velocity: .slow) }
                XCTAssertTrue(notice.exists, "이미 저장한 집인데 알려 주지 않는다")
                shot("7-add-again")
            } else {
                XCTAssertFalse(notice.exists)
            }
            app.navigationBars["식당 추가"].buttons["저장"].tap()
            XCTAssertTrue(app.navigationBars["식당 추가"].waitForNonExistence(timeout: 8), "저장했는데 닫히지 않는다")
            // 저장 뒤에 LeeoKit 설문이 뜰 수 있다 — 이 시험이 볼 것이 아니다
            let later = app.buttons["다음에"].firstMatch
            if later.waitForExistence(timeout: 4) { later.tap() }
            // 다섯 곳째를 저장하면 요금제 화면이 한 번 뜬다. 떠 있으면 다음 추가 단추를 가린다
            let paywall = app.buttons["나중에"].firstMatch
            if paywall.waitForExistence(timeout: 4) { paywall.tap(); sleep(1) }
        }
        let search = app.searchFields.firstMatch
        for _ in 0..<3 where !search.isHittable { app.swipeDown() }
        search.tap(); search.typeText("zebra")
        XCTAssertTrue(rows(app, "zebra diner").firstMatch.waitForExistence(timeout: 5))
        shot("8-list")
        XCTAssertEqual(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] 'zebra diner' AND elementType == %d", XCUIElement.ElementType.button.rawValue)).count, 1, "같은 식당이 둘로 저장됐다")
    }
}

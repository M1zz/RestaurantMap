import XCTest

/// 화면을 배우려고 계층을 떠 두는 탐색용. 단언은 거의 없다.
final class QAExploreTests: XCTestCase {
    override func setUp() { continueAfterFailure = true }

    func testExplore01_firstScreen() {
        let app = qaLaunch()
        sleep(3)
        qaDump(app, "01-launch")
        if qaAllowSystemAlert() { sleep(1); qaDump(app, "01-after-alert") }
        if qaAllowSystemAlert() { sleep(1); qaDump(app, "01-after-alert2") }
    }

    func testExplore02_tabs() {
        let app = qaLaunch()
        qaSkipOnboarding(app)
        sleep(1)
        qaDump(app, "02-after-skip")
        let tabs = app.tabBars.buttons
        for i in 0..<tabs.count {
            tabs.element(boundBy: i).tap()
            sleep(2)
            if qaAllowSystemAlert(wait: 2) { sleep(1) }
            qaDump(app, "02-tab\(i)")
        }
    }

    /// 탭 i 로 가서 이름 붙은 버튼을 누르고 화면을 뜬다. 매번 새로 켠다.
    private func probe(_ tab: Int, _ label: String, _ name: String, then: ((XCUIApplication) -> Void)? = nil) {
        let app = qaLaunch()
        qaSkipOnboarding(app)
        app.tabBars.buttons.element(boundBy: tab).tap()
        sleep(1)
        qaAllowSystemAlert(wait: 1)
        let b = app.buttons[label].firstMatch
        guard b.waitForExistence(timeout: 5) else { XCTFail("\(label) 없음"); return }
        b.tap()
        sleep(2)
        qaAllowSystemAlert(wait: 1)
        qaDump(app, name)
        then?(app)
        app.terminate()
    }

    func testExplore03_entries() {
        probe(2, "식당 추가", "03-add")
        probe(0, "다녀온 곳 기록하기", "03-record")
        probe(1, "식당이나 장소 검색", "03-mapsearch")
        probe(1, "더 보기", "03-mapmore")
        probe(2, "정렬과 거르기", "03-sort")
        probe(3, "더 보기", "03-reviewmore")
        probe(2, "맛집 리스트 카드", "03-listcard")
        probe(2, "이름 붙이기", "03-nameit")
    }

    func testExplore04_forms() {
        probe(2, "식당 추가", "04-add0") { app in
            app.swipeUp(); sleep(1); self.qaDump(app, "04-add1")
            app.swipeUp(); sleep(1); self.qaDump(app, "04-add2")
        }
        probe(1, "더 보기", "04-menu") { app in
            app.buttons["설정"].tap(); sleep(2); self.qaDump(app, "04-settings0")
            app.swipeUp(); sleep(1); self.qaDump(app, "04-settings1")
            app.swipeUp(); sleep(1); self.qaDump(app, "04-settings2")
            app.swipeUp(); sleep(1); self.qaDump(app, "04-settings3")
        }
    }

    func testExplore05_detail() {
        let app = qaStart(tab: 2)
        guard let row = qaFindRow(app, "QA탐색") else { XCTFail("줄 없음"); return }
        row.swipeLeft(); sleep(1); qaDump(app, "05-swipe")
        row.swipeRight(); sleep(1)
        app.navigationBars.firstMatch.tap()
        qaFindRow(app, "QA탐색")?.tap(); sleep(2); qaDump(app, "05-detail0")
        app.swipeUp(); sleep(1); qaDump(app, "05-detail1")
        app.swipeUp(); sleep(1); qaDump(app, "05-detail2")
        app.swipeUp(); sleep(1); qaDump(app, "05-detail3")
    }

    func testExplore06_saveEnable() {
        let app = qaStart(tab: 2)
        app.buttons["식당 추가"].firstMatch.tap()
        let save = app.navigationBars["식당 추가"].buttons["저장"]
        var log = ""
        let name = qaField(app, placeholderContains: "식당 이름")
        _ = name.waitForExistence(timeout: 8)
        name.tap(); name.typeText("QA탐색")
        log += "이름만: \(save.isEnabled)\n"
        let addr = qaField(app, placeholderContains: "주소")
        addr.tap(); addr.typeText("포항시 남구")
        log += "주소까지: \(save.isEnabled)\n"
        let cat = qaField(app, placeholderContains: "카테고리")
        cat.tap(); cat.typeText("한식")
        log += "카테고리까지: \(save.isEnabled)\n"
        save.tap(); sleep(2)
        log += "눌러 본 뒤 양식 남음: \(name.exists)\n"
        qaDump(app, "06-after-tap")
        let a = XCTAttachment(string: log); a.name = "tree-06-log"; a.lifetime = .keepAlways; add(a)
    }

    private func openDetail(_ name: String) -> XCUIApplication {
        let app = qaStart(tab: 2)
        qaFindRow(app, name)?.tap(); sleep(2)
        return app
    }

    func testExplore07_more() {
        var app = openDetail("QA탐색")
        app.buttons["편집"].tap(); sleep(2); qaDump(app, "07-edit0")
        app.swipeUp(); sleep(1); qaDump(app, "07-edit1")
        app.terminate()

        app = openDetail("QA탐색")
        app.buttons["첫 방문 기록 추가하기"].tap(); sleep(2); qaDump(app, "07-visit0")
        app.swipeUp(); sleep(1); qaDump(app, "07-visit1")
        app.swipeUp(); sleep(1); qaDump(app, "07-visit2")
        app.swipeUp(); sleep(1); qaDump(app, "07-visit3")
        app.terminate()

        app = openDetail("QA탐색")
        app.buttons["메뉴 관리"].tap(); sleep(2); qaDump(app, "07-menu")
        app.terminate()

        app = openDetail("QA탐색")
        app.swipeUp(); app.swipeUp()
        app.buttons["식당 삭제"].tap(); sleep(1); qaDump(app, "07-delete-confirm")
        app.terminate()

        app = qaStart(tab: 1)
        app.buttons["식당이나 장소 검색"].tap()
        let f = app.textFields.firstMatch
        _ = f.waitForExistence(timeout: 5)
        f.typeText("스타벅스\n"); sleep(5); qaDump(app, "07-search")
        app.terminate()

        app = qaStart(tab: 4)
        app.swipeUp(); sleep(1); qaDump(app, "07-taste1")
        app.swipeUp(); sleep(1); qaDump(app, "07-taste2")
        app.terminate()
    }

    func testExplore08_swipeDelete() {
        let app = qaStart(tab: 2)
        qaDump(app, "08-list")
        guard let row = qaFindRow(app, "QA") else { XCTFail("QA 줄 없음"); return }
        row.swipeLeft(); sleep(1); qaDump(app, "08-swiped")
        let del = app.buttons["지우기"]
        if del.waitForExistence(timeout: 3) { del.tap() }
        sleep(1); qaDump(app, "08-after-tap")
    }

    func testExplore09_verifiedRow() {
        let app = qaStart(tab: 4)
        app.swipeUp(velocity: .slow); sleep(1)
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '까치구멍집' OR label BEGINSWITH '초당할머니순두부' OR label BEGINSWITH 'Suzukake'")).firstMatch
        qaDump(app, "09-before")
        let a = XCTAttachment(string: "hittable=\(row.isHittable) frame=\(row.frame) label=\(row.label)"); a.name = "tree-09-row"; a.lifetime = .keepAlways; add(a)
        row.tap(); sleep(4); qaDump(app, "09-after-tap")
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.3)).tap(); sleep(4); qaDump(app, "09-after-tap2")
        app.swipeDown(); sleep(1); qaDump(app, "09-top")
    }
}

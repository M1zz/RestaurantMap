import XCTest

/// 같은 식당은 한 곳, 방문은 여러 번 — 실제로 저장되는 자료로(예시 장면 없이) 끝까지, 껐다 켠 뒤까지 본다. (ko 고정)
final class QASamePlaceTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func rowCount(_ app: XCUIApplication, _ name: String) -> Int {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", name)).count
    }

    /// 목록 탭에서 양식을 열어 이름 · 주소 · 메뉴를 적는다(저장은 누르지 않는다).
    private func fill(_ app: XCUIApplication, name: String, address: String, menu: String? = nil) {
        let add = app.buttons["식당 추가"].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 10), "식당 추가 단추가 없음")
        add.tap()
        let nameField = qaField(app, placeholderContains: "식당 이름")
        qaFormReady(app, nameField)
        XCTAssertTrue(nameField.waitForExistence(timeout: 8), "식당 추가 양식이 안 뜸")
        qaAllowSystemAlert(wait: 1)
        qaType(nameField, name)
        qaType(qaField(app, placeholderContains: "주소"), address)
        if let menu {
            let f = qaField(app, placeholderContains: "먹은 메뉴")
            qaScrollTo(f, app, max: 3)
            qaType(f, menu)
        }
    }

    private func save(_ app: XCUIApplication) {
        let nav = app.navigationBars["식당 추가"]
        nav.buttons["저장"].tap()
        XCTAssertTrue(nav.waitForNonExistence(timeout: 8), "저장을 눌렀는데 양식이 닫히지 않음")
        qaDismissSurvey(app)
    }

    private func separateSwitch(_ app: XCUIApplication) -> XCUIElement {
        let sw = app.switches["다른 식당으로 따로 저장"].firstMatch
        for _ in 0..<4 where !sw.exists { app.swipeDown(velocity: .slow) }
        return sw
    }

    // 같은 이름 · 주소로 두 번 추가하면 한 곳이고, 두 번의 메뉴가 모두 그 집에 남고, 껐다 켜도 그대로다
    func testAddTwice_onePlaceTwoVisits_survivesRelaunch() {
        let name = qaName("QA같은집")
        var app = qaStart(tab: 2)
        fill(app, name: name, address: "QA시 같은구 77", menu: "첫날국수")
        save(app)
        XCTAssertNotNil(qaFindRow(app, name), "저장했는데 목록에 없음")
        fill(app, name: name, address: "QA시 같은구 77", menu: "둘째날만두")
        let sw = separateSwitch(app)
        XCTAssertTrue(sw.exists, "이미 저장한 집을 다시 적었는데 알려 주지 않음")
        qaDump(app, "same-add-again")
        save(app)
        _ = qaFindRow(app, name)
        XCTAssertEqual(rowCount(app, name), 1, "같은 식당을 다시 추가했더니 둘로 저장됨")

        app = qaRelaunch(app, tab: 2)
        XCTAssertNotNil(qaFindRow(app, name), "껐다 켜니 식당이 없음")
        XCTAssertEqual(rowCount(app, name), 1, "껐다 켜니 같은 식당이 둘로 보임")
        qaRow(app, containing: name).tap(); sleep(1)
        qaDump(app, "same-detail-a")
        var tree = app.debugDescription
        for i in 0..<5 { app.swipeUp(velocity: .slow); sleep(1); tree += app.debugDescription; if i == 1 { qaDump(app, "same-detail-b") } }
        XCTAssertTrue(tree.contains("첫날국수"), "첫 방문의 메뉴가 그 집에 남아 있지 않음")
        XCTAssertTrue(tree.contains("둘째날만두"), "두 번째 추가가 그 집의 방문으로 남지 않음(메뉴가 안 보임)")
        app.buttons["닫기"].firstMatch.tap()
        qaDeleteFromList(app, name)
    }

    // '다른 식당으로 따로 저장' 을 켜면 둘로 남고, 껐다 켜도 둘이다
    func testSaveSeparately_twoPlaces_survivesRelaunch() {
        let name = qaName("QA따로집")
        var app = qaStart(tab: 2)
        fill(app, name: name, address: "QA시 따로구 55")
        save(app)
        XCTAssertNotNil(qaFindRow(app, name), "저장했는데 목록에 없음")
        fill(app, name: name, address: "QA시 따로구 55")
        let sw = separateSwitch(app)
        XCTAssertTrue(sw.exists, "이미 저장한 집을 다시 적었는데 따로 저장할 길이 없음")
        sw.switches.firstMatch.exists ? sw.switches.firstMatch.tap() : sw.tap()
        XCTAssertEqual(sw.value as? String, "1", "'다른 식당으로 따로 저장' 을 눌렀는데 켜지지 않음")
        save(app)
        _ = qaFindRow(app, name)
        XCTAssertEqual(rowCount(app, name), 2, "따로 저장한다고 했는데 둘이 되지 않음")
        app.terminate()
        app = qaLaunch(); qaSkipOnboarding(app)
        // 사용자가 일부러 따로 둔 두 집이다. 켤 때 다시 합치자고 묻는지 적어 둔다(판단은 보고서에서)
        let asked = qaDismissMergeAsk(app, wait: 8)
        let note = XCTAttachment(string: asked ? "asked" : "not-asked"); note.name = "tree-separate-merge-asked-\(asked)"; note.lifetime = .keepAlways; add(note)
        app.tabBars.buttons.element(boundBy: 2).tap()
        _ = qaFindRow(app, name)
        qaDump(app, "separate-relaunch")
        XCTAssertEqual(rowCount(app, name), 2, "따로 저장한 두 집이 껐다 켜니 둘이 아님")
        qaDeleteFromList(app, name)
        qaDeleteFromList(app, name)
    }

    /// 상세를 위에서 아래까지 훑어 화면 계층을 모은다(메뉴 관리 안까지).
    private func detailText(_ app: XCUIApplication, _ tag: String) -> String {
        sleep(1)
        var tree = app.debugDescription
        qaDump(app, "\(tag)-a")
        let menu = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '메뉴 관리'")).firstMatch
        if menu.exists && menu.isHittable {
            menu.tap(); sleep(1); qaDump(app, "\(tag)-menu"); tree += app.debugDescription
            app.navigationBars.buttons.firstMatch.tap(); sleep(1)
        }
        for i in 0..<4 { app.swipeUp(velocity: .slow); sleep(1); tree += app.debugDescription; if i < 2 { qaDump(app, "\(tag)-b\(i)") } }
        return tree
    }

    // 상세 ▸ 편집 ▸ 다른 식당과 합치기: 한 곳이 되고, 두 집의 방문 · 메뉴가 남고, 껐다 켜도 그대로다
    func testMergeFromDetail_keepsVisitsAndMenus_survivesRelaunch() {
        let a = qaName("QA합가"), b = qaName("QA합나")
        var app = qaStart(tab: 2)
        fill(app, name: a, address: "QA시 합침구 1", menu: "가메뉴탕"); save(app)
        fill(app, name: b, address: "QA시 다른구 99", menu: "나메뉴면"); save(app)
        guard let row = qaFindRow(app, a) else { return XCTFail("저장한 식당이 목록에 없음") }
        row.tap()
        XCTAssertTrue(app.buttons["편집"].waitForExistence(timeout: 5), "상세가 안 열림")
        app.buttons["편집"].tap()
        let merge = app.buttons["다른 식당과 합치기"]
        qaScrollTo(merge, app, max: 10)
        XCTAssertTrue(merge.exists && merge.isHittable, "편집 화면에 '다른 식당과 합치기' 가 없음")
        merge.tap()
        let other = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", b)).firstMatch
        XCTAssertTrue(other.waitForExistence(timeout: 5), "합칠 식당을 고르는 목록에 다른 식당이 없음")
        other.tap()
        let go = app.alerts.buttons["합치기"]
        XCTAssertTrue(go.waitForExistence(timeout: 5), "고른 뒤 확인 창이 안 뜸")
        qaShot("merge-confirm")
        go.tap(); sleep(2)
        qaDump(app, "merge-after")

        app = qaRelaunch(app, tab: 2)
        XCTAssertNotNil(qaFindRow(app, a), "합친 뒤 껐다 켜니 남을 식당이 없음")
        XCTAssertEqual(rowCount(app, b), 0, "합쳤는데 옮겨 온 쪽 식당이 목록에 남아 있음")
        XCTAssertEqual(rowCount(app, a), 1)
        qaRow(app, containing: a).tap()
        let tree = detailText(app, "merge-detail")
        // '다녀온 날' 은 날을 센다 — 두 방문이 같은 날이라 1회다(첫 실행에서 확인). 방문 기록 줄이 둘인지로 본다
        XCTAssertTrue(tree.contains("별점, 가메뉴탕"), "합친 뒤 원래 집의 방문 기록 줄이 없음")
        XCTAssertTrue(tree.contains("별점, 나메뉴면"), "합친 뒤 옮겨 온 집의 방문 기록 줄이 없음")
        XCTAssertTrue(tree.contains("메뉴 관리, 2개"), "합친 뒤 메뉴판에 두 집의 메뉴가 다 있지 않음")
        XCTAssertTrue(tree.contains("가메뉴탕"), "합친 뒤 원래 집의 메뉴가 안 보임")
        XCTAssertTrue(tree.contains("나메뉴면"), "합친 뒤 옮겨 온 집의 메뉴가 안 보임")
        app.terminate()
        app = qaStart(tab: 2)
        qaDeleteFromList(app, a)
    }

    // 이미 둘로 저장된 집(앱이 주는 예시 기록): 켜면 묻고, 합치면 한 곳에 방문이 모인다
    func testDuplicatesOnLaunch_askAndMerge_visitsAddUp() {
        let app = XCUIApplication()
        app.launchArguments = ["-screenshotScene", "duplicates", "-welcome.regulars.seen", "YES", "-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launch()
        let nav = app.navigationBars["한 곳으로 합치기"]
        XCTAssertTrue(nav.waitForExistence(timeout: 15), "둘로 저장된 집이 있는데 켤 때 묻지 않음")
        sleep(1)
        qaDump(app, "dup-ask")
        // 물음에 적힌 두 집의 방문 수를 더한 값이 합친 뒤의 방문 수여야 한다
        let counts = app.staticTexts.matching(NSPredicate(format: "label MATCHES '^[0-9]+회 · .*'")).allElementsBoundByIndex.compactMap { Int($0.label.components(separatedBy: "회")[0]) }
        XCTAssertEqual(counts.count, 2, "물음에 두 집의 방문 수가 안 보임: \(counts)")
        let total = counts.reduce(0, +)
        app.buttons["합치기"].tap()
        XCTAssertTrue(nav.waitForNonExistence(timeout: 10), "합치기를 눌렀는데 창이 닫히지 않음")
        app.tabBars.buttons["목록"].tap()
        let rows = app.buttons.matching(NSPredicate(format: "label CONTAINS '불과 참나무'"))
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 5), "합친 식당이 목록에 없음")
        sleep(1); qaDump(app, "dup-list")
        // 같은 집이 순위 칸과 목록 칸에 한 번씩 나올 수 있다 — 줄의 글을 모두 남기고, 서로 다른 칸의 줄인지 글로 가린다
        let labels = rows.allElementsBoundByIndex.map { $0.label }
        XCTAssertEqual(Set(labels).count, labels.count, "합쳤는데 목록에 똑같은 줄이 둘: \(labels)")
        XCTAssertLessThanOrEqual(labels.count, 2, "합쳤는데 그 이름의 줄이 \(labels.count)개: \(labels)")
        rows.firstMatch.tap()
        let tree = detailText(app, "dup-detail")
        XCTAssertTrue(tree.contains("다녀온 날, \(total)회"), "합치기 전 방문 \(counts) 을 더한 \(total)회가 아님")
    }

    // 물음에서 '나중에' 를 누르면 아무것도 합쳐지지 않는다
    func testDuplicatesOnLaunch_later_keepsBoth() {
        let app = XCUIApplication()
        app.launchArguments = ["-screenshotScene", "duplicates", "-welcome.regulars.seen", "YES", "-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launch()
        let nav = app.navigationBars["한 곳으로 합치기"]
        XCTAssertTrue(nav.waitForExistence(timeout: 15), "둘로 저장된 집이 있는데 켤 때 묻지 않음")
        sleep(1)
        nav.buttons["나중에"].tap()
        XCTAssertTrue(nav.waitForNonExistence(timeout: 5), "나중에를 눌렀는데 창이 닫히지 않음")
        app.tabBars.buttons["목록"].tap()
        let rows = app.buttons.matching(NSPredicate(format: "label CONTAINS '불과 참나무'"))
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 5))
        sleep(1); qaDump(app, "dup-later-list")
        XCTAssertEqual(rows.count, 2, "나중에를 눌렀는데 두 집이 그대로가 아님")
    }
}

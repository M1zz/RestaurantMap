import XCTest

/// QA 공용 도구. 화면 계층과 스크린샷을 결과 묶음에 붙인다.
extension XCTestCase {
    func qaLaunch(lang: String = "ko", locale: String = "ko_KR", extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(\(lang))", "-AppleLocale", locale] + extra
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 30), "앱이 앞에 뜨지 않음")
        return app
    }

    func qaDump(_ app: XCUIApplication, _ name: String) {
        let t = XCTAttachment(string: app.debugDescription)
        t.name = "tree-\(name)"
        t.lifetime = .keepAlways
        add(t)
        qaShot(name)
    }

    func qaShot(_ name: String) {
        let s = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        s.name = "shot-\(name)"
        s.lifetime = .keepAlways
        add(s)
    }

    /// 시스템 권한 창(위치 · 알림 · 추적)이 뜨면 허용 쪽을 누른다.
    @discardableResult
    func qaAllowSystemAlert(wait: TimeInterval = 2) -> Bool {
        let sb = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let alert = sb.alerts.firstMatch
        guard alert.waitForExistence(timeout: wait) else { return false }
        let labels = ["앱을 사용하는 동안 허용", "Allow While Using App", "허용", "Allow", "확인", "OK"]
        for l in labels where alert.buttons[l].exists {
            alert.buttons[l].tap()
            return true
        }
        let n = alert.buttons.count
        if n > 0 { alert.buttons.element(boundBy: n - 1).tap(); return true }
        return false
    }
}

extension XCTestCase {
    /// 온보딩이 떠 있으면 건너뛴다(ko/en). 첫 실행이 아니면 아무 일도 없다.
    func qaSkipOnboarding(_ app: XCUIApplication) {
        for l in ["건너뛰기", "Skip"] {
            let b = app.buttons[l]
            if b.waitForExistence(timeout: 3) { b.tap(); sleep(1); break }
        }
        qaAllowSystemAlert(wait: 1)
    }
}

extension XCTestCase {
    func qaField(_ app: XCUIApplication, placeholderContains s: String) -> XCUIElement {
        app.textFields.matching(NSPredicate(format: "placeholderValue CONTAINS %@", s)).firstMatch
    }

    /// 켜서 온보딩을 넘기고 탭 i(0 여정 · 1 지도 · 2 목록 · 3 후기 · 4 취향)로 간다.
    func qaStart(tab: Int, lang: String = "ko", locale: String = "ko_KR") -> XCUIApplication {
        let app = qaLaunch(lang: lang, locale: locale)
        qaSkipOnboarding(app)
        // Siri 안내 띠가 떠 있으면 닫는다
        let tip = app.buttons["xmark"]
        if tip.waitForExistence(timeout: 1) { tip.tap() }
        app.tabBars.buttons.element(boundBy: tab).tap()
        qaAllowSystemAlert(wait: 1)
        return app
    }

    /// 목록 탭에서 식당을 손으로 적어 추가한다(ko 고정).
    func qaAddRestaurant(_ app: XCUIApplication, name: String, wishlist: Bool = false, stars: Int? = nil, menu: String? = nil) {
        app.buttons["식당 추가"].firstMatch.tap()
        let nameField = qaField(app, placeholderContains: "식당 이름")
        XCTAssertTrue(nameField.waitForExistence(timeout: 8), "식당 추가 양식이 안 뜸")
        nameField.tap()
        nameField.typeText(name)
        // 주소가 비면 저장이 켜지지 않는다(탐색에서 확인)
        let addr = qaField(app, placeholderContains: "주소")
        addr.tap(); addr.typeText("QA시 시험구 1")
        if wishlist { app.buttons["가볼 곳"].tap() }
        if let menu {
            let f = qaField(app, placeholderContains: "먹은 메뉴")
            f.tap(); f.typeText(menu)
        }
        if let stars {
            let b = app.buttons["\(stars)점"]
            if !b.isHittable { app.swipeUp() }
            b.tap()
        }
        let save = app.navigationBars["식당 추가"].buttons["저장"]
        XCTAssertTrue(save.isEnabled, "이름을 적었는데 저장이 꺼져 있음")
        save.tap()
    }

    func qaRow(_ app: XCUIApplication, containing name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
    }

    /// 목록을 내려가며 그 이름의 줄을 찾는다.
    func qaFindRow(_ app: XCUIApplication, _ name: String, swipes: Int = 4) -> XCUIElement? {
        let row = qaRow(app, containing: name)
        if row.waitForExistence(timeout: 5) { return row }
        for _ in 0..<swipes {
            app.swipeUp()
            if row.waitForExistence(timeout: 1) { return row }
        }
        return nil
    }
}

extension XCTestCase {
    func qaName(_ prefix: String) -> String {
        "\(prefix)\(Int(Date().timeIntervalSince1970) % 100000)"
    }

    /// 요소가 눌릴 수 있을 때까지 화면을 올린다.
    func qaScrollTo(_ el: XCUIElement, _ app: XCUIApplication, max: Int = 6) {
        var n = 0
        while !(el.exists && el.isHittable) && n < max { app.swipeUp(velocity: .slow); n += 1 }
    }

    /// 목록 탭에서 그 이름의 식당을 쓸어서 지운다(뒷정리 · 삭제 시험 공용).
    func qaDeleteFromList(_ app: XCUIApplication, _ name: String) {
        guard let row = qaFindRow(app, name, swipes: 3) else { return }
        row.swipeLeft()
        let del = app.buttons["지우기"].firstMatch
        if del.waitForExistence(timeout: 3) { del.tap() }
        // 확인 창의 단추도 '지우기' 다
        let confirm = app.sheets.buttons["지우기"]
        if confirm.waitForExistence(timeout: 3) { confirm.tap() }
        sleep(1)
    }

    /// 지도 탭 ▸ 더 보기 ▸ 설정 (ko)
    func qaOpenSettings(_ app: XCUIApplication) {
        app.tabBars.buttons.element(boundBy: 1).tap()
        qaAllowSystemAlert(wait: 1)
        app.buttons["더 보기"].firstMatch.tap()
        let s = app.buttons["설정"]
        XCTAssertTrue(s.waitForExistence(timeout: 5), "더 보기에 설정이 없음")
        s.tap()
        XCTAssertTrue(app.navigationBars["설정"].waitForExistence(timeout: 5), "설정 화면이 안 뜸")
    }

    func qaRelaunch(_ app: XCUIApplication, tab: Int) -> XCUIApplication {
        app.terminate()
        return qaStart(tab: tab)
    }
}

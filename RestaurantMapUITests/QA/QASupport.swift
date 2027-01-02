import XCTest

/// QA 공용 도구. 화면 계층과 스크린샷을 결과 묶음에 붙인다.
extension XCTestCase {
    func qaLaunch(lang: String = "ko", locale: String = "ko_KR", extra: [String] = []) -> XCUIApplication {
        XCUIDevice.shared.orientation = .portrait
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
    /// 칸을 눌러 글을 넣는다. 화면이 밀려 초점이 안 잡히면 한 번 더 누른다.
    func qaType(_ field: XCUIElement, _ text: String) {
        field.tap()
        if (field.value(forKey: "hasKeyboardFocus") as? Bool) != true { sleep(1); field.tap() }
        field.typeText(text)
    }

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
        qaDismissMergeAsk(app, wait: 0)
        // 여러 번 켜면 '같이 만들기' 초대 창이 한 번 뜬다
        let invite = app.buttons["다음에 할게요"].firstMatch
        if invite.exists { qaShot("beta-invite"); invite.tap(); sleep(1) }
        app.tabBars.buttons.element(boundBy: tab).tap()
        qaAllowSystemAlert(wait: 1)
        return app
    }

    /// 목록 탭에서 식당을 손으로 적어 추가한다(ko 고정).
    func qaAddRestaurant(_ app: XCUIApplication, name: String, address: String? = nil, wishlist: Bool = false, stars: Int? = nil, menu: String? = nil) {
        app.buttons["식당 추가"].firstMatch.tap()
        let nameField = qaField(app, placeholderContains: "식당 이름")
        qaFormReady(app, nameField)
        XCTAssertTrue(nameField.waitForExistence(timeout: 8), "식당 추가 양식이 안 뜸")
        qaAllowSystemAlert(wait: 1) // 처음 열면 위치 권한을 묻는다
        qaType(nameField, name)
        // 주소가 비면 저장이 켜지지 않는다(탐색에서 확인)
        qaType(qaField(app, placeholderContains: "주소"), address ?? "QA시 시험구 \(abs(name.hashValue) % 900 + 1)")
        if wishlist { app.buttons["가볼 곳"].tap() }
        if let menu {
            let f = qaField(app, placeholderContains: "먹은 메뉴")
            qaType(f, menu)
        }
        if let stars {
            let b = app.buttons["\(stars)점"]
            // 쓸어올리면 별이 위 막대 밑으로 지나쳐, 되돌아오는 스크롤 중에 눌러 빗나간다 — 가운데로 옮기고 멈춘 뒤 누른다
            qaCenter(b, app); sleep(1)
            b.tap()
        }
        let save = app.navigationBars["식당 추가"].buttons["저장"]
        XCTAssertTrue(save.isEnabled, "이름을 적었는데 저장이 꺼져 있음")
        save.tap()
        XCTAssertTrue(app.navigationBars["식당 추가"].waitForNonExistence(timeout: 8), "저장을 눌렀는데 양식이 닫히지 않음")
        qaDismissSurvey(app)
    }

    /// 저장 뒤에 뜰 수 있는 설문 창('다음에')을 닫는다. 이 시험들이 볼 것이 아니다.
    func qaDismissSurvey(_ app: XCUIApplication, wait: TimeInterval = 3) {
        let later = app.buttons["다음에"].firstMatch
        if later.waitForExistence(timeout: wait) { later.tap(); sleep(1) }
        // 기록이 5곳이 되면 요금제 화면이 한 번 뜬다('나중에' 로 닫는다)
        let paywall = app.buttons["나중에"].firstMatch
        if paywall.exists && !app.tabBars.firstMatch.isHittable { paywall.tap(); sleep(1) }
    }

    /// 켤 때 뜨는 '한 곳으로 합치기' 물음이 있으면 '나중에' 로 닫는다. 떴는지 돌려준다.
    @discardableResult
    func qaDismissMergeAsk(_ app: XCUIApplication, wait: TimeInterval) -> Bool {
        let nav = app.navigationBars["한 곳으로 합치기"]
        guard wait > 0 ? nav.waitForExistence(timeout: wait) : nav.exists else { return false }
        qaShot("merge-ask")
        nav.buttons["나중에"].tap(); sleep(1)
        return true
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
        // 탭 막대 뒤에 걸린 줄은 쓸리지 않는다 — 위로 올리고 쓴다
        if row.frame.maxY > app.tabBars.firstMatch.frame.minY - 10 { app.swipeUp(velocity: .slow); sleep(1) }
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

extension XCTestCase {
    /// 맨 앞 화면의 위 막대 오른쪽 끝 단추(저장 · 편집). 이름은 언어마다 달라 자리로 찾는다. 뒤에 깔린 막대의 단추는 눌리지 않으므로 거른다.
    func qaTopRight(_ app: XCUIApplication) -> XCUIElement {
        let hit = app.navigationBars.buttons.allElementsBoundByIndex.filter { $0.isHittable }
        return hit.max { $0.frame.midX < $1.frame.midX } ?? app.navigationBars.buttons.firstMatch
    }
}

extension XCTestCase {
    /// 취향 탭의 '내가 생각하는 나' 에 진하기 · 자극을 4로 적는다(ko). 취향 탭에 있어야 한다.
    func qaSetSelfTaste(_ app: XCUIApplication) {
        let rich = app.otherElements["진하기, 담백 – 진함"].firstMatch, kick = app.otherElements["자극, 순함 – 자극적"].firstMatch
        for _ in 0..<5 where !(rich.exists && kick.exists && kick.frame.maxY < app.tabBars.firstMatch.frame.minY) { app.swipeUp(velocity: .slow); sleep(1) }
        for el in [rich, kick] where (el.value as? String) == "적지 않음" {
            el.coordinate(withNormalizedOffset: CGVector(dx: 0.68, dy: 0.77)).tap(); sleep(1)
        }
    }
}

extension XCTestCase {
    /// 요소를 화면 한가운데쯤(위 막대와 자판 사이)으로 옮긴다. 쓸어올리기는 많이 밀려 막대 밑에 들어가기도 한다.
    func qaCenter(_ el: XCUIElement, _ app: XCUIApplication) {
        for _ in 0..<8 {
            guard el.exists else { app.swipeUp(velocity: .slow); continue }
            let y = el.frame.midY
            if y > 190 && y < 540 { return }
            let move = max(-260, min(260, 360 - y))
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.42))
            from.press(forDuration: 0.05, thenDragTo: from.withOffset(CGVector(dx: 0, dy: move)), withVelocity: .slow, thenHoldForDuration: 0.3)
            sleep(1)
        }
    }
}

extension XCTestCase {
    /// 추가 양식이 뜬 뒤 이름 칸이 보이게 한다. 위치가 잡히면 '혹시 여기인가요?' 목록이 길어 이름 칸이 화면 아래에 있다.
    func qaFormReady(_ app: XCUIApplication, _ nameField: XCUIElement) {
        guard app.navigationBars["식당 추가"].waitForExistence(timeout: 8) else { return }
        qaAllowSystemAlert(wait: 1)
        sleep(2)
        for _ in 0..<4 where !(nameField.exists && nameField.isHittable) { app.swipeUp(velocity: .slow); sleep(1) }
    }
}

import XCTest

/// 언어별로 주요 화면을 돌며 번역 안 된 글 · 키가 그대로 보이는 것을 잡는다.
/// 문구가 아니라 자리(탭 순서 · 화면 좌표)로 찾는다. iPhone 16 Plus 기준 좌표.
final class QALocaleTests: XCTestCase {
    private var offenders: [String] = []
    private var lang = "ko"
    /// 사용자가 적은 자료(식당 이름 · 카테고리)는 번역 대상이 아니다
    private let userData = ["이서방고깃간", "광스시", "레스토랑", "스읍", "경북 포항시"] // 뒤 둘은 이 기기에 있던 메모 · 주소

    override func setUp() { continueAfterFailure = true }

    private func pt(_ app: XCUIApplication, _ x: CGFloat, _ y: CGFloat) -> XCUICoordinate {
        app.coordinate(withNormalizedOffset: CGVector(dx: x / 430, dy: y / 932))
    }

    private func check(_ app: XCUIApplication, _ screen: String) {
        qaDump(app, "\(lang)-\(screen)")
        let tree = app.debugDescription
        let rx = try! NSRegularExpression(pattern: "(?:label|value|placeholderValue): '(.*?)'(?:,|$| <)")
        for line in tree.components(separatedBy: "\n") {
            if line.contains("VKPointFeature") || line.contains("Key, ") || line.contains("Map, ") { continue }
            let ns = line as NSString
            for m in rx.matches(in: line, range: NSRange(location: 0, length: ns.length)) {
                let s = ns.substring(with: m.range(at: 1))
                if userData.contains(where: { s.contains($0) }) { continue }
                let hangul = s.unicodeScalars.contains { (0xAC00...0xD7A3).contains($0.value) }
                let keyLike = s.range(of: "^[a-z0-9]+([._][a-zA-Z0-9_]+)+$", options: .regularExpression) != nil
                if (lang != "ko" && hangul) || keyLike {
                    let o = "[\(screen)] \(s)"
                    if !offenders.contains(o) { offenders.append(o) }
                }
            }
        }
    }

    private func tour(lang: String, locale: String) {
        self.lang = lang
        let app = qaLaunch(lang: lang, locale: locale)
        // 온보딩: 첫 실행이면 쪽마다 뜨고 아래 큰 단추로 넘긴다
        // (움직임이 끝나면 '다음' → 맛 지도를 한 번 누름 → 추천 쪽. 오른쪽 위가 건너뛰기)
        if !app.tabBars.firstMatch.isHittable {
            sleep(6); check(app, "onboarding0")
            pt(app, 215, 842).tap(); sleep(2); check(app, "onboarding1")
            pt(app, 215, 466).tap(); sleep(3); check(app, "onboarding2")
            pt(app, 373, 83).tap(); sleep(2)
            qaAllowSystemAlert(wait: 1)
        }
        if !app.tabBars.firstMatch.waitForExistence(timeout: 5) {
            XCTFail("\(lang): 온보딩 뒤 탭 화면이 안 뜸"); return
        }
        sleep(2)
        check(app, "tab0-first")
        let tip = app.buttons["xmark"]
        if tip.exists { tip.tap() }
        let tabs = app.tabBars.buttons
        XCTAssertEqual(tabs.count, 5, "\(lang): 탭이 5개가 아님")
        for i in 0..<tabs.count {
            tabs.element(boundBy: i).tap(); sleep(2)
            qaAllowSystemAlert(wait: 1)
            check(app, "tab\(i)")
            if i == 4 { app.swipeUp(); sleep(1); check(app, "tab4-b"); app.swipeUp(); sleep(1); check(app, "tab4-c") }
        }
        // 식당 추가 양식
        tabs.element(boundBy: 2).tap(); sleep(1)
        pt(app, 324, 81).tap(); sleep(2)
        check(app, "add-a")
        app.swipeUp(); sleep(1); check(app, "add-b")
        pt(app, 42, 101).tap(); sleep(1)
        if app.sheets.buttons.firstMatch.exists { app.sheets.buttons.firstMatch.tap() }
        // 정렬 메뉴
        pt(app, 42, 81).tap(); sleep(1); check(app, "sort")
        pt(app, 215, 600).tap(); sleep(1)
        // 상세(사용자 자료 '이서방고깃간')
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS '이서방고깃간'")).firstMatch
        if row.waitForExistence(timeout: 3) {
            row.tap(); sleep(2); check(app, "detail-a")
            app.swipeUp(); sleep(1); check(app, "detail-b")
            app.swipeUp(); sleep(1); check(app, "detail-c")
            pt(app, 42, 101).tap(); sleep(2) // 상세 왼쪽 위 닫기
            XCTAssertEqual(app.navigationBars.count, 1, "\(lang): 상세를 닫았는데 아직 떠 있음")
        }
        // 지도 ▸ 더 보기 ▸ 설정
        tabs.element(boundBy: 1).tap(); sleep(1)
        pt(app, 383, 81).tap(); sleep(1); check(app, "mapmenu")
        pt(app, 286, 314).tap(); sleep(2)
        check(app, "settings-a")
        app.swipeUp(); sleep(1); check(app, "settings-b")
        app.swipeUp(); sleep(1); check(app, "settings-c")
        app.swipeDown(); app.swipeDown(); sleep(1)
        // 요금제
        app.collectionViews.buttons.firstMatch.tap(); sleep(4)
        check(app, "paywall-a")
        app.swipeUp(); sleep(1); check(app, "paywall-b")
        app.swipeUp(); sleep(1); check(app, "paywall-c")
        app.terminate()
    }

    private func report() {
        let a = XCTAttachment(string: offenders.joined(separator: "\n")); a.name = "tree-\(lang)-offenders"; a.lifetime = .keepAlways; add(a)
        XCTAssertTrue(offenders.isEmpty, "\(lang): 번역 안 된 글 \(offenders.count)개 — \(offenders.prefix(12).joined(separator: " | "))")
    }

    func testLocale_enUS() { tour(lang: "en", locale: "en_US"); report() }
    func testLocale_ko() { tour(lang: "ko", locale: "ko_KR"); report() }
}

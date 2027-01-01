import XCTest

/// 새로 깐 앱의 첫 안내. 건너뛰지 않고 한 장씩 넘겨 탭 화면까지 간다. (ko 고정, 새로 깐 앱에서만)
final class QAFirstRunTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func testOnboarding_pageByPage_thenNotShownAgain() {
        var app = qaLaunch()
        let skip = app.buttons["건너뛰기"]
        XCTAssertTrue(skip.waitForExistence(timeout: 15), "새로 깐 앱인데 첫 안내가 안 뜸")
        var pages = 0
        while skip.exists && pages < 12 /* 끝나면 자판이 열린 지도로 가므로 안내가 사라졌는지로 본다 */ {
            qaDump(app, "first-\(pages)")
            // 앞으로 가는 단추는 화면 맨 아래의 넓은 단추다
            // 맛 지도 장은 지도에서 내 입맛 자리를 한 번 눌러야 앞으로 간다
            let hint = app.staticTexts["눌러 보세요"].firstMatch
            if hint.exists { hint.coordinate(withNormalizedOffset: CGVector(dx: 1.2, dy: -4)).tap(); sleep(2); qaDump(app, "first-\(pages)-tapped") }
            // 장마다 움직임이 끝나야 켜진다 — 30초까지 기다린다
            var next: XCUIElement?
            for _ in 0..<30 where next == nil {
                next = app.buttons.allElementsBoundByIndex
                    .filter { $0.isHittable && $0.isEnabled && $0.label != "건너뛰기" && $0.frame.width > 150 }
                    .max { $0.frame.midY < $1.frame.midY }
                if next == nil { sleep(1) }
            }
            guard let next else { XCTFail("첫 안내 \(pages + 1)번째 장에 앞으로 갈 단추가 30초 동안 켜지지 않음"); return }
            next.tap(); sleep(2)
            qaAllowSystemAlert(wait: 1)
            pages += 1
        }
        qaDump(app, "first-end")
        XCTAssertTrue(app.tabBars.firstMatch.exists, "첫 안내를 끝까지 넘겼는데 탭 화면이 안 뜸")
        app.terminate()
        app = qaLaunch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15))
        XCTAssertFalse(skip.exists, "첫 안내를 끝냈는데 껐다 켜니 또 뜸")
    }
}

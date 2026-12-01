import Foundation
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/// 다른 지도 앱으로 넘기기 — 그 앱이 있으면 앱으로, 없으면 웹으로.
enum ExternalLink {
    static func open(app: URL?, orWeb web: URL?) {
        #if canImport(UIKit)
        if let app, UIApplication.shared.canOpenURL(app) { UIApplication.shared.open(app) }
        else if let web { UIApplication.shared.open(web) }
        #else
        // 맥에는 카카오맵 · 네이버 지도 앱이 없다 — 늘 웹으로 연다.
        if let web { NSWorkspace.shared.open(web) }
        #endif
    }
}

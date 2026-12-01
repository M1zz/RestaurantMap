import SwiftUI

// 사진 한 장 — 아이폰 · 비전은 UIImage, 맥은 NSImage.
// 앱은 이 이름(`PlatformImage`)만 쓰고, 두 쪽의 다른 점(JPEG 로 바꾸기 · 줄이기 · 화면 배율)은 여기 한 곳에서 맞춘다.

#if canImport(UIKit)
import UIKit

typealias PlatformImage = UIImage

extension PlatformImage {
    /// 줄일 때 쓰는 렌더러의 배율 — 저장 화질 계산이 이것을 기준으로 한다.
    static var rendererScale: CGFloat { UIGraphicsImageRendererFormat.default().scale }

    /// 풀린 그림이 메모리에서 차지하는 바이트 — 캐시가 이것으로 센다.
    var memoryCost: Int { cgImage.map { $0.bytesPerRow * $0.height } ?? 0 }

    func resized(to newSize: CGSize) -> PlatformImage {
        UIGraphicsImageRenderer(size: newSize).image { _ in draw(in: CGRect(origin: .zero, size: newSize)) }
    }
}

extension Image {
    init(platformImage: PlatformImage) { self.init(uiImage: platformImage) }
}

extension ImageRenderer {
    @MainActor var platformImage: PlatformImage? { uiImage }
}

#else
import AppKit

typealias PlatformImage = NSImage

extension PlatformImage {
    static var rendererScale: CGFloat { 1 }

    var memoryCost: Int {
        cgImage(forProposedRect: nil, context: nil, hints: nil).map { $0.bytesPerRow * $0.height } ?? 0
    }

    /// 맥의 NSImage 는 크기가 포인트, 배율은 그림 안에 있다 — 아이폰처럼 1 로 본다.
    var scale: CGFloat { 1 }

    convenience init(cgImage: CGImage) {
        self.init(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
    }

    func jpegData(compressionQuality: CGFloat) -> Data? {
        guard let cg = cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        return NSBitmapImageRep(cgImage: cg).representation(using: .jpeg, properties: [.compressionFactor: compressionQuality])
    }

    func resized(to newSize: CGSize) -> PlatformImage {
        NSImage(size: newSize, flipped: false) { rect in
            self.draw(in: rect)
            return true
        }
    }
}

extension Image {
    init(platformImage: PlatformImage) { self.init(nsImage: platformImage) }
}

extension ImageRenderer {
    @MainActor var platformImage: PlatformImage? { nsImage }
}
#endif

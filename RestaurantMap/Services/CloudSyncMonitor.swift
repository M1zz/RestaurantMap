import Foundation
import CoreData
import CloudKit
import OSLog

/// iCloud 자동 맞추기(SwiftData ↔ CloudKit)가 이 기기의 기록을 올리지 못하는지 지켜본다.
///
/// 올리기 실패는 화면에 아무것도 안 뜬다. 대표적인 경우는 앱에 새 칸을 더하고 운영 스키마에 배포하지 않은 것 —
/// 그 칸에 값을 쓴 기기만 조용히 멈춘다(2026.51 '한 대만 백업이 안 돼요' 피드백). 그래서 마지막 결과를
/// 설정의 iCloud 칸에 한 줄로 보인다.
@MainActor @Observable
final class CloudSyncMonitor {
    static let shared = CloudSyncMonitor()

    /// 마지막 올리기가 실패했으면 그 오류. 성공하면 비운다.
    private(set) var exportError: Error?

    @ObservationIgnored private var observer: NSObjectProtocol?

    private init() {}

    func start() {
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(
            forName: NSPersistentCloudKitContainer.eventChangedNotification, object: nil, queue: .main
        ) { note in
            guard let event = note.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
                    as? NSPersistentCloudKitContainer.Event, event.endDate != nil else { return }
            let type = event.type, succeeded = event.succeeded, error = event.error
            MainActor.assumeIsolated { self.record(type: type, succeeded: succeeded, error: error) }
        }
    }

    private func record(type: NSPersistentCloudKitContainer.EventType, succeeded: Bool, error: Error?) {
        guard type == .export else { return }
        exportError = succeeded ? nil : error
        if let error, !succeeded {
            Logger(subsystem: "com.restaurantmap", category: "CloudSync").error("iCloud 올리기 실패: \(Self.describe(error))")
        }
    }

    /// CKError 면 코드와, 부분 실패면 처음 몇 개의 속 오류까지 짧게
    static func describe(_ error: Error) -> String {
        guard let ck = error as? CKError else { return (error as NSError).domain + "#\((error as NSError).code)" }
        var text = "CKError#\(ck.code.rawValue)"
        if let inner = ck.partialErrorsByItemID?.values.prefix(2), !inner.isEmpty {
            text += " [" + inner.map { ($0 as NSError).localizedDescription.prefix(120) }.joined(separator: "; ") + "]"
        }
        return text
    }
}

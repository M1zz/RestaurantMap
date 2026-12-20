import SwiftData
import SwiftUI
import UserNotifications
#if canImport(WidgetKit)
import WidgetKit
#endif

/// 찜만 해 두고 잊는 '가볼 곳' 을 다시 떠올리게 한다 — 홈 화면 위젯과 토요일 점심 전 알림. 둘 다 무료다.
///
/// 알림은 켠 사람에게만 간다. 위치를 보지 않고, 기기 안에서 미리 걸어 둔다.
@MainActor
enum WishReminder {
    nonisolated static let enabledKey = "wishReminder.enabled"
    private nonisolated static let prefix = "wish.weekend."
    private nonisolated static let weeks = 4

    /// 지금의 가볼 곳을 위젯에 건네고 알림을 새로 건다. 앱을 열 때 · 뒤로 보낼 때 부른다.
    static func refresh(_ container: ModelContainer) async {
        // 임시 저장소로 열린 날에는 목록이 비어 보인다 — 원래 목록을 덮지 않는다
        guard !StoreFallback.isActive else { return }
        #if DEBUG
        guard ScreenshotScene.current == nil else { return }
        #endif
        let wished = (try? container.mainContext.fetch(FetchDescriptor<Restaurant>(
            predicate: #Predicate { $0.isWishlist && !$0.isAvoided },
            sortBy: [SortDescriptor(\.visitDate, order: .reverse)]))) ?? []
        let places = wished.filter { !$0.isGone }.map {
            WishPlace(name: $0.name, address: $0.address, symbol: $0.foodCategory.icon,
                      latitude: $0.latitude, longitude: $0.longitude)
        }
        if places != WishShelf.places {
            WishShelf.places = places
            #if os(iOS)
            WidgetCenter.shared.reloadTimelines(ofKind: WishShelf.widgetKind)
            #endif
        }
        await schedule(places)
    }

    /// 켜거나 끈다. 켰는데 알림을 허락받지 못했으면 false.
    static func turn(on: Bool) async -> Bool {
        if on, await !VisitReminderManager.shared.requestNotificationPermission() { return false }
        UserDefaults.standard.set(on, forKey: enabledKey)
        await schedule(WishShelf.places)
        return true
    }

    private static func schedule(_ places: [WishPlace]) async {
        let center = UNUserNotificationCenter.current()
        let old = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(prefix) }
        center.removePendingNotificationRequests(withIdentifiers: old)
        guard UserDefaults.standard.bool(forKey: enabledKey) else { return }
        for (index, item) in plan(places, from: .now).enumerated() {
            let content = UNMutableNotificationContent()
            content.title = String(localized: "이번 주말 점심 어때요?")
            content.body = String(localized: "가볼 곳에 담아 둔 식당: \(item.place.name)")
            content.sound = .default
            content.userInfo = ["restaurantName": item.place.name]   // 누르면 그 식당이 열린다 (→ AppDelegate)
            let when = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: item.date)
            try? await center.add(UNNotificationRequest(
                identifier: "\(prefix)\(index)", content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: false)))
        }
    }

    /// 다가오는 토요일 11시마다 한 곳씩, 길어도 네 번. 곳이 모자라면 그만큼만 알린다 — 같은 집을 되풀이하지 않는다.
    /// 앱을 열 때마다 다시 걸어도 그 주의 집은 그대로다.
    nonisolated static func plan(_ places: [WishPlace], from now: Date,
                                 calendar: Calendar = .current) -> [(date: Date, place: WishPlace)] {
        guard !places.isEmpty else { return [] }
        var dates: [Date] = []
        var day = now
        while dates.count < min(weeks, places.count),
              let next = calendar.nextDate(after: day, matching: DateComponents(hour: 11, minute: 0, weekday: 7),
                                           matchingPolicy: .nextTime) {
            dates.append(next)
            day = next
        }
        return dates.map { date in
            let week = Int((date.timeIntervalSinceReferenceDate / (7 * 86_400)).rounded(.down))
            return (date, places[week % places.count])
        }
    }
}

/// '주말 점심 알림' 스위치 한 줄. 설정과 여정의 '가볼 곳' 이 함께 쓴다.
struct WishReminderToggle: View {
    @AppStorage(WishReminder.enabledKey) private var isOn = false
    @State private var isDenied = false

    var body: some View {
        Toggle(isOn: Binding(get: { isOn }, set: { on in
            Task { isDenied = await !WishReminder.turn(on: on) }
        })) {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    Text("주말 점심 알림")
                    Group {
                        if isDenied {
                            Text("알림이 꺼져 있어요. 설정 앱 ▸ 알림에서 인생 맛집을 허용해 주세요.")
                        } else {
                            Text("토요일 점심 전에 가볼 곳 하나를 알려 드려요.")
                        }
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
            } icon: {
                Image(systemName: "bell")
            }
        }
    }
}

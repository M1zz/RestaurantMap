import CoreLocation
import SwiftUI
import WidgetKit

@main
struct WishWidgetBundle: WidgetBundle {
    var body: some Widget { WishWidget() }
}

/// 지금 자리에서 가장 가까운 '가볼 곳' 하나. 누르면 그 식당이 열린다.
struct WishWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WishShelf.widgetKind, provider: WishProvider()) { WishWidgetView(entry: $0) }
            .configurationDisplayName("가까운 가볼 곳")
            .description("가볼 곳에 담아 둔 식당 가운데 가장 가까운 한 곳을 보여 줘요.")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

struct WishEntry: TimelineEntry {
    let date: Date
    var place: WishPlace?
    var distance: CLLocationDistance?
}

struct WishProvider: TimelineProvider {
    func placeholder(in context: Context) -> WishEntry { .sample }

    func getSnapshot(in context: Context, completion: @escaping (WishEntry) -> Void) {
        let now = WishEntry.now()
        // 위젯 고르는 화면에서는 아직 담은 곳이 없어도 생김새를 보여 준다
        completion(context.isPreview && now.place == nil ? .sample : now)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WishEntry>) -> Void) {
        completion(Timeline(entries: [.now()], policy: .after(.now.addingTimeInterval(30 * 60))))
    }
}

extension WishEntry {
    static func now() -> WishEntry {
        // 앱이 위치를 허락받았을 때만 자리를 안다. 여기서 새로 묻지 않는다.
        let manager = CLLocationManager()
        let here = manager.isAuthorizedForWidgetUpdates ? manager.location : nil
        let place = WishShelf.pick(from: WishShelf.places, near: here)
        return WishEntry(date: .now, place: place, distance: here.flatMap { place?.distance(from: $0) })
    }

    static var sample: WishEntry {
        WishEntry(date: .now, place: WishPlace(name: String(localized: "골목 파스타"), address: "", symbol: "fork.knife",
                                               latitude: 0, longitude: 0), distance: 450)
    }
}

struct WishWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: WishEntry

    var body: some View {
        Group {
            if let place = entry.place {
                switch family {
                case .accessoryInline: Label(place.name, systemImage: place.symbol)
                case .accessoryRectangular: lines(place)
                default: card(place)
                }
            } else if family == .accessoryInline {
                Text("가볼 곳")
            } else {
                Text("가 보고 싶은 식당을 가볼 곳에 담아 보세요.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .widgetURL(entry.place?.url)
        .containerBackground(.background, for: .widget)
    }

    private func card(_ place: WishPlace) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Image(systemName: place.symbol)
                .font(.title2)
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            Spacer(minLength: 8)
            lines(place)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private func lines(_ place: WishPlace) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("가볼 곳").font(.caption).foregroundStyle(.secondary)
            Text(verbatim: place.name).font(.headline).lineLimit(2).minimumScaleFactor(0.8)
            if let distance = entry.distance {
                Text(Measurement(value: distance, unit: UnitLength.meters), format: .measurement(width: .abbreviated, usage: .road))
                    .font(.subheadline).foregroundStyle(.secondary)
            } else if !place.address.isEmpty {
                Text(verbatim: place.address).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

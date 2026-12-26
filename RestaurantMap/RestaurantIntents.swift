//
//  RestaurantIntents.swift
//  RestaurantMap
//
//  내 맛집을 Siri · Spotlight · 단축어가 알아보게 한다.
//
//  - Spotlight: 식당마다 이름 · 주소 · 종류 · 별점과 위치를 싣는다(iOS 18+). 누르면 그 식당이 열린다.
//  - "인생맛집 근처 맛집": 지금 있는 곳에서 가까운 내 맛집을 알려 준다.
//  - "인생맛집 가볼 곳": 가볼 곳으로 담아 둔 식당을 보여 준다.
//  - "인생맛집에 <식당> 방문 기록해줘": 별점 · 먹은 메뉴 · 메모와 함께 방문을 남긴다(앱을 열지 않는다).
//  - "인생맛집에서 <식당> 언제 갔었지": 몇 번 갔는지와 마지막 방문 날을 말하고 그 날짜를 돌려준다.
//
//  SwiftData 모델은 고유 문자열 id 가 없어 PersistentIdentifier 를 문자열로 바꿔 쓴다.
//

import AppIntents
import CoreLocation
import CoreSpotlight
import CoreTransferable
import Foundation
import LeeoKit
import SwiftData

// MARK: - 앱 화면으로 넘기는 요청

@MainActor @Observable
final class RestaurantRouter {
    static let shared = RestaurantRouter()
    /// 열어 달라는 식당. ContentView 가 시트로 열고 비운다.
    var restaurantID: PersistentIdentifier?
    /// 다녀온 뒤 알림을 눌러 들어온 식당 이름. ContentView 가 찾아서 `restaurantID` 로 바꾼다.
    var pendingName: String?
    /// 세끼가 넘긴 끼니. ContentView 가 그날 날짜를 채운 입력 화면을 열고 비운다.
    var visitDraft: VisitDraft?
    /// 여정 화면에서 '기록하기'를 눌렀다. 지도가 검색 칸을 열고 끈다.
    var wantsSearch = false
}

/// 세끼에서 밖에서 먹은 끼니를 넘겨받는다: `com.ysoup.restaurantmap://handoff/visit?date=2026-11-30&lat=37.5&lon=127.0`.
/// 받은 값으로 바로 저장하지 않는다. 먹은 자리에 저장해 둔 식당이 있으면 그 집의 '방문 기록 추가' 를,
/// 없으면 그 자리 근처 식당을 보여 주는 '식당 추가' 를 날짜가 채워진 채로 열 뿐이고, 저장은 사용자가 누른다.
struct VisitDraft: Identifiable {
    let id = UUID()
    let date: Date
    /// 먹은 자리. 세끼가 자리를 남기지 않은 끼니면 nil.
    let coordinate: CLLocationCoordinate2D?

    init?(url: URL) {
        guard url.scheme?.lowercased() == "com.ysoup.restaurantmap", url.host == "handoff", url.path == "/visit",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else { return nil }
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }

        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        // 날짜가 없거나 이상하면(형식 · 1970년 이전 · 내일보다 뒤) 넘겨받지 않는다.
        guard let text = value("date"), text.count == 10, let date = formatter.date(from: text),
              date.timeIntervalSince1970 >= 0, date < Date.now.addingTimeInterval(86_400) else { return nil }
        self.date = date

        // 자리는 있으면 쓰고, 지도에 찍을 수 없는 값이면 버린다.
        if let latitude = value("lat").flatMap({ Double($0) }), let longitude = value("lon").flatMap({ Double($0) }),
           latitude.isFinite, longitude.isFinite, abs(latitude) <= 90, abs(longitude) <= 180 {
            coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        } else {
            coordinate = nil
        }
    }

    /// 먹은 자리에서 100m 안에 저장해 둔 가장 가까운 식당.
    func savedRestaurant(in restaurants: [Restaurant]) -> Restaurant? {
        guard let coordinate else { return nil }
        let here = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        return restaurants
            .filter { $0.latitude.isFinite && $0.longitude.isFinite }
            .map { (restaurant: $0, distance: CLLocation(latitude: $0.latitude, longitude: $0.longitude).distance(from: here)) }
            .filter { $0.distance < 100 }
            .min { $0.distance < $1.distance }?.restaurant
    }
}

extension PersistentIdentifier {
    var intentID: String {
        (try? JSONEncoder().encode(self))?.base64EncodedString() ?? ""
    }

    init?(intentID: String) {
        guard let data = Data(base64Encoded: intentID),
              let id = try? JSONDecoder().decode(PersistentIdentifier.self, from: data) else { return nil }
        self = id
    }
}

// MARK: - 저장소

/// 인텐트가 읽는 저장소. 저장소를 열지 못한 실행에서도 늘 등록해 두고(→ RestaurantMapApp.init),
/// 읽을 때 없으면 알림 문구와 함께 실패한다. 예전에는 등록이 빠져 `@Dependency` 를 읽는 순간 앱이 죽었다.
struct RestaurantStore: Sendable {
    let modelContainer: ModelContainer?

    func container() throws -> ModelContainer {
        guard let modelContainer else { throw RestaurantIntentError.storeUnavailable }
        return modelContainer
    }
}

enum RestaurantIntentError: Error, CustomLocalizedStringResourceConvertible {
    case storeUnavailable
    case restaurantNotFound
    case saveFailed
    case noVisits(String)

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .storeUnavailable:
            LocalizedStringResource("기록을 열지 못했어요")
        case .restaurantNotFound:
            LocalizedStringResource("그 식당을 찾지 못했어요.", comment: "Siri: the chosen restaurant no longer exists")
        case .saveFailed:
            LocalizedStringResource("기록을 저장하지 못했어요. 다시 시도해 주세요.", comment: "Siri: saving a visit failed")
        case .noVisits(let name):
            LocalizedStringResource("\(name)에는 아직 방문 기록이 없어요.", comment: "Siri: restaurant has no visits. Argument is the restaurant name")
        }
    }
}

// MARK: - 식당

struct RestaurantEntity: AppEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(
        name: LocalizedStringResource("맛집", comment: "Siri/Spotlight: one saved restaurant")
    )
    static let defaultQuery = RestaurantQuery()

    let id: String
    let name: String
    let address: String
    let category: String
    let rating: Int
    let latitude: Double
    let longitude: Double

    var displayRepresentation: DisplayRepresentation {
        let stars = rating > 0 ? String(repeating: "★", count: min(rating, 5)) + " · " : ""
        return DisplayRepresentation(title: "\(name)", subtitle: "\(stars)\(category)")
    }

    init(_ restaurant: Restaurant) {
        id = restaurant.persistentModelID.intentID
        name = restaurant.name
        address = restaurant.address
        category = restaurant.foodCategory.displayName
        rating = restaurant.rating
        latitude = restaurant.latitude
        longitude = restaurant.longitude
    }
}

/// 단축어에서 글을 받는 동작으로 넘기면 이름과 주소가 간다(지도 · 메시지 · 메모로 이어진다).
extension RestaurantEntity: Transferable {
    static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation { $0.address.isEmpty ? $0.name : "\($0.name)\n\($0.address)" }
    }
}

@available(iOS 18.0, *)
extension RestaurantEntity: IndexedEntity {
    var attributeSet: CSSearchableItemAttributeSet {
        let set = defaultAttributeSet
        set.namedLocation = address
        set.latitude = NSNumber(value: latitude)
        set.longitude = NSNumber(value: longitude)
        set.keywords = [category]
        return set
    }
}

struct RestaurantQuery: EntityStringQuery {
    @Dependency private var store: RestaurantStore

    func entities(for identifiers: [String]) async throws -> [RestaurantEntity] {
        let wanted = Set(identifiers)
        return try RestaurantLibrary.read(in: store.container()) { $0.map(RestaurantEntity.init).filter { wanted.contains($0.id) } }
    }

    func entities(matching string: String) async throws -> [RestaurantEntity] {
        try RestaurantLibrary.read(in: store.container()) { all in
            all.filter { $0.name.localizedCaseInsensitiveContains(string) || $0.address.localizedCaseInsensitiveContains(string) }
                .map(RestaurantEntity.init)
        }
    }

    func suggestedEntities() async throws -> [RestaurantEntity] {
        try RestaurantLibrary.read(in: store.container()) { $0.sorted { $0.rating > $1.rating }.prefix(20).map(RestaurantEntity.init) }
    }
}

// MARK: - 인텐트

/// 지금 있는 곳에서 가까운 내 맛집(가볼 곳 말고 가 본 곳). 위치를 모르면 별점 높은 순.
struct NearbyRestaurantsIntent: AppIntent {
    static let title = LocalizedStringResource("근처 내 맛집", comment: "Siri: my saved restaurants near me")
    static let description = IntentDescription(
        LocalizedStringResource("지금 있는 곳에서 가까운 내 맛집을 알려 줍니다.", comment: "Siri: nearby restaurants description")
    )

    @Dependency private var store: RestaurantStore

    func perform() async throws -> some IntentResult & ReturnsValue<[RestaurantEntity]> & ProvidesDialog {
        // 모델은 읽는 동안만 쓰고, 밖으로는 값(RestaurantEntity)만 들고 나온다 (→ RestaurantLibrary.read)
        let visited = try RestaurantLibrary.read(in: store.container()) { $0.filter { !$0.isWishlist && !$0.isAvoided }.map(RestaurantEntity.init) }
        guard !visited.isEmpty else {
            return .result(value: [], dialog: IntentDialog(LocalizedStringResource("아직 저장한 맛집이 없어요.", comment: "Siri: no restaurants yet")))
        }
        // 이 앱은 방문 알림 때문에 위치 권한을 받아 둔다. 마지막으로 안 위치를 쓴다(새로 묻지 않는다).
        guard let here = CLLocationManager().location else {
            let best = visited.sorted { $0.rating > $1.rating }.prefix(5)
            return .result(value: Array(best), dialog: IntentDialog(LocalizedStringResource("위치를 몰라서 별점 높은 순으로 보여 드릴게요.", comment: "Siri: location unknown, showing top rated")))
        }
        let near = visited
            .map { ($0, here.distance(from: CLLocation(latitude: $0.latitude, longitude: $0.longitude))) }
            .sorted { $0.1 < $1.1 }
            .prefix(5)
        guard let first = near.first else { return .result(value: [], dialog: "") }
        let distance = Measurement(value: first.1, unit: UnitLength.meters)
            .formatted(.measurement(width: .abbreviated, usage: .road))
        return .result(
            value: near.map(\.0),
            dialog: IntentDialog(LocalizedStringResource("가장 가까운 곳은 \(first.0.name)이에요. \(distance) 떨어져 있어요.", comment: "Siri: nearest restaurant. Arguments: name, distance"))
        )
    }
}

/// 가볼 곳으로 담아 둔 식당.
struct WishlistIntent: AppIntent {
    static let title = LocalizedStringResource("가볼 곳", comment: "Siri: restaurants saved to visit later")
    static let description = IntentDescription(
        LocalizedStringResource("가볼 곳으로 담아 둔 식당을 보여 줍니다.", comment: "Siri: wishlist description")
    )

    @Dependency private var store: RestaurantStore

    func perform() async throws -> some IntentResult & ReturnsValue<[RestaurantEntity]> & ProvidesDialog {
        let wish = try RestaurantLibrary.read(in: store.container()) { $0.filter { $0.isWishlist && !$0.isAvoided }.map(RestaurantEntity.init) }
        let dialog = wish.isEmpty
            ? IntentDialog(LocalizedStringResource("가볼 곳이 비어 있어요.", comment: "Siri: wishlist empty"))
            : IntentDialog(LocalizedStringResource("가볼 곳이 \(wish.count)곳 있어요.", comment: "Siri: wishlist count"))
        return .result(value: wish, dialog: dialog)
    }
}

/// 다녀온 식당에 방문을 남긴다. 방문 기록 화면의 '저장' 과 같은 일을 한다(별점 · 메뉴 · 메모만).
struct LogVisitIntent: AppIntent {
    static let title = LocalizedStringResource("방문 기록 남기기", comment: "Siri: log a visit to a saved restaurant")
    static let description = IntentDescription(
        LocalizedStringResource("저장한 식당에 다녀온 기록을 별점 · 먹은 메뉴 · 메모와 함께 남깁니다.", comment: "Siri: log visit description")
    )

    @Parameter(title: LocalizedStringResource("맛집", comment: "Siri: restaurant parameter"),
               requestValueDialog: IntentDialog(LocalizedStringResource("어느 식당에 다녀왔어요?", comment: "Siri: ask which restaurant")))
    var restaurant: RestaurantEntity

    @Parameter(title: LocalizedStringResource("별점", comment: "Siri: star rating parameter"),
               description: LocalizedStringResource("1에서 5까지", comment: "Siri: rating range"),
               inclusiveRange: (1, 5))
    var rating: Int?

    @Parameter(title: LocalizedStringResource("먹은 메뉴", comment: "Siri: menu eaten parameter"))
    var menu: String?

    @Parameter(title: LocalizedStringResource("메모", comment: "Siri: note parameter"))
    var notes: String?

    @Parameter(title: LocalizedStringResource("방문 날짜", comment: "Siri: visit date parameter"),
               description: LocalizedStringResource("비워 두면 지금", comment: "Siri: date defaults to now"))
    var date: Date?

    static var parameterSummary: some ParameterSummary {
        Summary("\(\.$restaurant)에 방문 기록 남기기") {
            \.$rating
            \.$menu
            \.$notes
            \.$date
        }
    }

    @Dependency private var store: RestaurantStore

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<RestaurantEntity> & ProvidesDialog {
        // 화면과 같은 컨텍스트에 넣는다 — 지도 · 목록이 바로 새 방문을 본다.
        let context = try store.container().mainContext
        guard let place = RestaurantLibrary.restaurant(restaurant.id, in: context) else {
            throw RestaurantIntentError.restaurantNotFound
        }
        let visit = Visit(restaurant: place, visitDate: date ?? .now, notes: notes ?? "", rating: rating ?? 0)
        if let eaten = place.menu(named: menu ?? "", in: context) {
            visit.menu = eaten
            visit.menuItem = eaten.name
        }
        context.insert(visit)
        // 가볼 곳이던 집에 다녀왔으면 가본 곳으로 옮긴다(사진으로 가져올 때와 같다).
        if place.isWishlist { place.isWishlist = false }
        do {
            try context.save()
        } catch {
            context.rollback()
            throw RestaurantIntentError.saveFailed
        }
        LeeoAnalyticsCenter.track(.custom(name: "visit_saved", parameters: [:]))
        Task { await RegularReviews.shared.refreshSnapshot(for: place) }

        let times = String(localized: "visit.count", defaultValue: "\(place.visitCount)번", comment: "How many times (cardinal). Argument is the count")
        return .result(
            value: RestaurantEntity(place),
            dialog: IntentDialog(LocalizedStringResource("\(place.name) 방문을 남겼어요. 지금까지 \(times) 갔어요.", comment: "Siri: visit logged. Arguments: name, times text"))
        )
    }
}

/// 몇 번 갔는지, 마지막으로 언제 갔는지. 마지막 방문 날을 돌려준다(캘린더 · 미리 알림으로 이어진다).
struct LastVisitIntent: AppIntent {
    static let title = LocalizedStringResource("마지막 방문", comment: "Siri: when did I last visit a restaurant")
    static let description = IntentDescription(
        LocalizedStringResource("저장한 식당에 몇 번 갔는지와 마지막으로 간 날을 알려 줍니다.", comment: "Siri: last visit description")
    )

    @Parameter(title: LocalizedStringResource("맛집", comment: "Siri: restaurant parameter"),
               requestValueDialog: IntentDialog(LocalizedStringResource("어느 식당이요?", comment: "Siri: ask which restaurant (short)")))
    var restaurant: RestaurantEntity

    static var parameterSummary: some ParameterSummary {
        Summary("\(\.$restaurant)의 마지막 방문")
    }

    @Dependency private var store: RestaurantStore

    func perform() async throws -> some IntentResult & ReturnsValue<Date> & ProvidesDialog {
        let found = try RestaurantLibrary.read(in: store.container()) { all in
            all.first { $0.persistentModelID.intentID == restaurant.id }.map { ($0.name, $0.visitCount, $0.lastVisitDate) }
        }
        guard let (name, count, last) = found else { throw RestaurantIntentError.restaurantNotFound }
        guard let last else { throw RestaurantIntentError.noVisits(name) }
        let times = String(localized: "visit.count", defaultValue: "\(count)번", comment: "How many times (cardinal). Argument is the count")
        let day = RestaurantLibrary.dayText(last)
        return .result(
            value: last,
            dialog: IntentDialog(LocalizedStringResource("\(name)에는 \(times) 갔어요. 마지막 방문은 \(day)이었어요.", comment: "Siri: visit history. Arguments: name, times text, date"))
        )
    }
}

/// 식당을 연다. Spotlight · Siri 결과를 누르면 여기로 온다.
struct OpenRestaurantIntent: OpenIntent {
    static let title = LocalizedStringResource("맛집 열기", comment: "Siri/Spotlight: open a saved restaurant")
    static let description = IntentDescription(
        LocalizedStringResource("저장한 맛집을 앱에서 엽니다.", comment: "Siri: open restaurant description")
    )

    @Parameter(title: LocalizedStringResource("맛집", comment: "Siri: restaurant parameter"),
               description: LocalizedStringResource("열어 볼 내 맛집", comment: "Siri: restaurant parameter description"))
    var target: RestaurantEntity

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        RestaurantRouter.shared.restaurantID = PersistentIdentifier(intentID: target.id)
        return .result()
    }
}

// MARK: - Siri 문구

struct RestaurantMapShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: NearbyRestaurantsIntent(),
            phrases: [
                "Which of my favorite restaurants are nearby in \(.applicationName)",
                "Find my restaurants nearby in \(.applicationName)",
                "\(.applicationName) near me"
            ],
            shortTitle: "Nearby Favorites",
            systemImageName: "location.circle"
        )
        AppShortcut(
            intent: WishlistIntent(),
            phrases: [
                "Show me places I want to go in \(.applicationName)",
                "Show my \(.applicationName) wishlist",
                "Where should I eat with \(.applicationName)"
            ],
            shortTitle: "Places to Try",
            systemImageName: "bookmark"
        )
        AppShortcut(
            intent: LogVisitIntent(),
            phrases: [
                "Log a restaurant visit in \(.applicationName)",
                "Log a visit to \(\.$restaurant) in \(.applicationName)",
                "Add my visit to \(\.$restaurant) in \(.applicationName)",
                "Log a visit in \(.applicationName)"
            ],
            shortTitle: "Log a Visit",
            systemImageName: "fork.knife"
        )
        AppShortcut(
            intent: LastVisitIntent(),
            phrases: [
                "Show my last restaurant visit in \(.applicationName)",
                "When did I last go to \(\.$restaurant) in \(.applicationName)",
                "How many times have I been to \(\.$restaurant) in \(.applicationName)",
                "When was my last visit in \(.applicationName)"
            ],
            shortTitle: "Last Visit",
            systemImageName: "clock.arrow.circlepath"
        )
    }
}

// MARK: - 읽기 · 색인

enum RestaurantLibrary {
    /// 저장된 식당을 읽어 값으로 바꿔 돌려준다.
    /// 모델은 자기를 읽어 온 컨텍스트가 살아 있는 동안만 믿을 수 있다 — 예전처럼 임시 컨텍스트에서 읽은 모델 배열을
    /// 그대로 돌려주면, 컨텍스트가 먼저 사라진 뒤에 속성을 읽게 된다. 그래서 읽기를 이 안에서 끝낸다.
    static func read<T>(in container: ModelContainer, _ body: ([Restaurant]) -> T) -> T {
        let context = ModelContext(container)
        let all = (try? context.fetch(FetchDescriptor<Restaurant>())) ?? []
        return withExtendedLifetime(context) { body(all) }
    }

    /// 인텐트가 고른 식당을 이 컨텍스트에서 다시 찾는다. 지워졌으면 nil.
    @MainActor
    static func restaurant(_ intentID: String, in context: ModelContext) -> Restaurant? {
        guard let id = PersistentIdentifier(intentID: intentID) else { return nil }
        var descriptor = FetchDescriptor<Restaurant>(predicate: #Predicate { $0.persistentModelID == id })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    /// Siri 가 말할 날짜: "11월 14일", 올해가 아니면 "2025년 11월 14일".
    static func dayText(_ date: Date, now: Date = .now, calendar: Calendar = .current) -> String {
        calendar.isDate(date, equalTo: now, toGranularity: .year)
            ? date.formatted(.dateTime.month(.wide).day())
            : date.formatted(.dateTime.year().month(.wide).day())
    }

    /// Spotlight 에 싣는 식당을 지금 것에 맞춘다. 앱을 열 때와 뒤로 보낼 때 부른다.
    static func reindex(_ container: ModelContainer) async {
        guard #available(iOS 18.0, *) else { return }
        let entities = read(in: container) { $0.filter { !$0.name.isEmpty }.map(RestaurantEntity.init) }
        let index = CSSearchableIndex.default()
        try? await index.deleteAppEntities(ofType: RestaurantEntity.self)
        try? await index.indexAppEntities(entities)
        // Siri 문구의 '<식당>' 자리에 들어갈 이름을 지금 식당들로 바꾼다.
        RestaurantMapShortcuts.updateAppShortcutParameters()
    }
}

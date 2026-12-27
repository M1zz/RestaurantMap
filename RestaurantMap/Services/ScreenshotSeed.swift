#if DEBUG
import Foundation
import SwiftData
import LeeoKit

/// App Store 스크린샷용 (DEBUG 전용). `-screenshotScene <map|list|detail|taste|reviews>` 로 띄우면
/// 저장소를 예시 식당으로 채우고 그 장면을 연다. 식당 이름은 기기 언어를 따른다.
/// → scripts/capture_vision_screenshots.sh
enum ScreenshotScene: String {
    case map, list, detail, taste, reviews
    /// 디자인 확인용: 지도에서 식당을 고른 카드 · 설정 · 요금제
    case mapcard, settings, paywall
    /// 스토어 그림 4번: 방문 기록에 맛을 적는 모습 (→ scripts/capture_iphone_screenshots.sh)
    case visit
    /// 맛집 카드 확인용: 도장첩에서 리스트 카드를 연다
    case listcard
    /// 식당 추가 확인용: 지도에서 고른 식당(분류 레스토랑)으로 추가 화면을 연다
    case addform
    /// 음식 종류 정리 확인용: 추가 화면에서 숨기기 설정을 바로 연다
    case tidy
    /// 미리보기 영상: 앱이 정해진 시각에 스스로 한 바퀴 돈다 (→ ScreenshotDemo, scripts/take_demo_video.sh)
    case demo
    /// 여정 탭의 맛집 카드첩 확인용: 최근 방문 몇 곳에 사진을 붙이고 여정 탭을 연다
    case journey
    /// 함께한 사람으로 보기 확인용: 지도에서 첫 이름을 골라 둔다 (`-leeo.preview.companions.map YES` 와 함께)
    case companions
    /// 같은 식당 합치기 확인용: 첫 집을 한 번 더 저장해 둔다 (첫 실행 안내를 마친 상태에서)
    case duplicates

    static var current: ScreenshotScene? {
        UserDefaults.standard.string(forKey: "screenshotScene").flatMap(Self.init(rawValue:))
    }

    var tab: Int {
        switch self {
        case .map, .mapcard, .settings, .paywall, .visit, .demo, .addform, .tidy, .companions, .duplicates: 0
        // 단골 후기는 도장첩 안으로 들어갔다 — 도장첩을 열고 거기서 후기를 띄운다 (→ RestaurantListView)
        // 새 디자인을 켜지 않았으면 단골 후기는 제 탭에 있다
        case .reviews: LeeoPreview.isOn("design.new") ? 1 : 2
        case .list, .detail, .listcard: 1
        case .taste: 3
        case .journey: 4
        }
    }
}

enum ScreenshotSeed {
    /// 장면을 띄울 때만, 저장소를 비우고 예시로 채운다.
    @MainActor
    static func runIfRequested(_ container: ModelContainer) {
        guard ScreenshotScene.current != nil else { return }
        let context = container.mainContext
        try? context.delete(model: Visit.self)
        try? context.delete(model: MenuItem.self)
        try? context.delete(model: Restaurant.self)
        try? context.delete(model: TasteProfile.self)

        let names = Self.names(for: Locale.preferredLanguages.first ?? "en")
        let cats = FoodCategoryRepository.builtInCategories
        let friends = (Locale.preferredLanguages.first ?? "en").hasPrefix("ko") ? ["지은", "민수"] : ["Anna", "Leo"]
        // 미리보기 영상은 찍는 날과 상관없이 같은 날짜가 보이게 기준을 박아 둔다
        let base = ScreenshotScene.current == .demo ? ScreenshotDemo.today : Date.now
        let day: (Int) -> Date = { Calendar.current.date(byAdding: .day, value: -$0, to: base)! }
        // (이름 순서, 분류, 서울 성수 근처 좌표, 별점, 방문 수, 가볼 곳)
        // 방문은 한 달 간격이다 — 앞의 여섯 곳은 네 번 넘게 다녀와 나의 미슐랭에 오르고, 맨 앞 둘은 반년을 넘겨 인생 맛집이 된다.
        let rows: [(Int, Int, Double, Double, Int, Int, Bool)] = [
            (0, 1, 37.5446, 127.0557, 5, 9, false),
            (1, 2, 37.5471, 127.0442, 5, 8, false),
            (2, 3, 37.5408, 127.0569, 5, 6, false),
            (3, 5, 37.5489, 127.0503, 4, 3, false),
            (4, 4, 37.5431, 127.0478, 4, 4, false),
            (5, 0, 37.5395, 127.0505, 5, 4, false),
            (6, 6, 37.5459, 127.0591, 4, 1, false),
            (7, 0, 37.5502, 127.0461, 0, 0, true),
        ]
        var first: Restaurant?
        for (i, (n, c, lat, lon, rating, count, wish)) in rows.enumerated() {
            let r = Restaurant(name: names[n], address: "", latitude: lat, longitude: lon,
                               rating: rating, visitDate: day(5 + i * 9),
                               category: c == 5 ? "MKPOICategoryBar" : c == 6 ? "MKPOICategoryCafe" : "MKPOICategoryRestaurant",
                               foodCategory: cats[c],
                               listType: wish ? .wishlist : .visited)
            context.insert(r)
            for v in 0..<count {
                let visit = Visit(restaurant: r, visitDate: day(5 + i * 9 + v * 30), rating: rating)
                // 함께한 사람: 지도에서 누구와 간 곳 보기를 확인할 수 있게 — 셋에 하나는 혼자 간 날
                visit.companions = [[friends[0]], friends, []][(i + v) % 3]
                // 100점 점수: 맨 위 카드(내 이름을 건 맛집)에 1위가 보이게
                if i < 6 { visit.score = [96, 93, 91, 84, 88, 90][i] + [0, 1, -1][v % 3] }
                if i < 6 { // 단골집: 상세 화면에 미식 기준이 보이게
                    visit.gourmetIngredient = [5, 5, 4][(v + i) % 3]
                    visit.gourmetTechnique = [5, 4, 5][(v + i) % 3]
                    visit.gourmetHarmony = [4, 5, 5][(v + i) % 3]
                    visit.gourmetPersonality = [4, 4, 5][(v + i) % 3]
                }
                // 맛: 집마다 자리가 달라 맛 지도에 흩어지게 · 계열 맛은 취향 탭 카드가 보이게
                let spot = [(4, 2), (2, 1), (5, 3), (3, 4), (4, 3), (3, 5), (2, 2), (3, 3)][i]
                visit.tastes = [.depth: spot.0 + (v % 2 == 0 ? 0 : -1), .kick: spot.1]
                switch cats[c].tasteFamily {
                case .meat: visit[.doneness] = 2; visit[.fat] = 4; visit[.meatiness] = 4 + v % 2
                case .seafood: visit[.aging] = 4; visit[.wasabi] = 2; visit[.riceSeasoning] = 3
                case .noodle: visit[.noodleBite] = 4; visit[.broth] = 5
                default: break
                }
                // 카드첩 장면: 집마다 최근 방문 하나에 사진 — 단골 · 점수에 따라 테두리가 달리 빛나는지 본다
                if ScreenshotScene.current == .journey, v == 0,
                   let asset = ["InviteSteak", "InviteSushi", "InviteNoodles", nil, nil, "InviteDessert", "InviteDessert"][i],
                   let image = PlatformImage(named: asset) {
                    visit.addPhoto(image)
                    if i == 6 { visit.score = 72; visit.rating = 3 }
                }
                context.insert(visit)
            }
            if first == nil { first = r }
        }
        if ScreenshotScene.current == .duplicates {
            let twin = Restaurant(name: names[0] + " ", address: "", latitude: 37.5447, longitude: 127.0558)
            context.insert(twin)
            let visit = Visit(restaurant: twin, visitDate: day(1), rating: 4)
            visit.menuItem = names[1]
            context.insert(visit)
        }
        let profile = TasteProfile()
        profile.selfDepth = 3
        profile.selfKick = 4
        context.insert(profile)
        try? context.save()
        if ScreenshotScene.current == .detail, let first {
            RestaurantRouter.shared.restaurantID = first.persistentModelID
        }
    }

    /// 단골집 여섯 · 가본 곳 · 가볼 곳 하나씩. 라틴 문자 언어는 영어 상호를 그대로 쓴다 (상호는 번역하지 않는다).
    private static func names(for language: String) -> [String] {
        let code = language.lowercased()
        if code.hasPrefix("ko") { return ["불과 참나무", "스시 하루", "멘야 소라", "코르크 바", "나폴리 화덕", "럭키 식당", "로스터리 모먼트", "블루밍 브런치"] }
        if code.hasPrefix("ja") { return ["炎と樫", "鮨 はる", "麺屋 そら", "コルク バル", "ナポリ窯", "ラッキー食堂", "ロースタリー モーメント", "ブルーミング ブランチ"] }
        if code.hasPrefix("zh-hant") || code.hasPrefix("zh-tw") || code.hasPrefix("zh-hk") { return ["炭火橡木", "壽司春", "麵屋空", "軟木塞酒館", "拿坡里窯烤", "幸運食堂", "烘焙時光", "花開早午餐"] }
        if code.hasPrefix("zh") { return ["炭火橡木", "寿司春", "面屋空", "软木塞酒馆", "那不勒斯窑烤", "幸运食堂", "烘焙时光", "花开早午餐"] }
        if code.hasPrefix("th") { return ["เอ็มเบอร์ แอนด์ โอ๊ค", "ซูชิ ฮารุ", "เมนยะ โซระ", "คอร์กสกรูว์ บาร์", "นาโปลี โอเวน", "ลัคกี้ ไดเนอร์", "โรสเตอรี โมเมนต์", "บลูมมิง บรันช์"] }
        if code.hasPrefix("ru") { return ["Угли и дуб", "Суши Хару", "Мэнъя Сора", "Пробка", "Неаполь", "Лаки Дайнер", "Обжарка", "Бранч в цвету"] }
        if code.hasPrefix("el") { return ["Κάρβουνο & Βελανιδιά", "Sushi Haru", "Menya Sora", "Φελλός", "Napoli Oven", "Lucky Diner", "Roastery Moment", "Blooming Brunch"] }
        return ["Ember & Oak", "Sushi Haru", "Menya Sora", "Corkscrew Bar", "Napoli Oven", "Lucky Diner", "Roastery Moment", "Blooming Brunch"]
    }
}

/// 미리보기 영상 한 바퀴 (DEBUG 전용, `-screenshotScene demo`). 손 대신 정해진 시각에 화면을 바꾼다.
/// 시뮬레이터를 조작할 도구 없이 언어마다 **같은 동작**을 녹화하려는 것이다.
/// 시각을 바꾸면 scripts/make_preview_video.py 의 자막 시각도 같이 바꾼다.
///
///   0     지도: 순위 핀이 꽂힌 맛집 지도
///   3.5   1위 집에 방문 도장 → 맛을 하나씩 적는다 (고기 맛까지)
///   9.0   도장 창을 닫고 목록: 내 이름을 건 맛집 여섯
///   13.5  1위 집 상세: 다녀온 횟수 · 점수 흐름
///   18.0  상세를 닫고 취향: 맛 지도
enum ScreenshotDemo {
    static let step = Notification.Name("ScreenshotDemo.step")
    /// 예시 데이터의 '오늘'. 태국은 기기 달력이 불기라 양력으로 고정한다
    static let today = DateComponents(calendar: Calendar(identifier: .gregorian), year: 2026, month: 11, day: 28, hour: 19).date!

    static let timeline: [(TimeInterval, String)] = [
        (3.5, "stamp"),
        (5.3, "taste.depth"), (5.9, "taste.kick"), (6.5, "taste.doneness"), (7.1, "taste.fat"), (7.7, "taste.meatiness"),
        (9.0, "unstamp"), (9.6, "tab.list"),
        (13.5, "detail"), (18.0, "undetail"), (18.6, "tab.taste"),
    ]

    private static var started = false

    /// 첫 화면이 뜬 순간을 기준(0초)으로 한 바퀴를 건다. 녹화본과 맞추려고 그 시각을 tmp/demo-t0 에 적는다.
    @MainActor
    static func start() {
        guard ScreenshotScene.current == .demo, !started else { return }
        started = true
        let t0 = String(Date().timeIntervalSince1970)
        try? t0.write(to: FileManager.default.temporaryDirectory.appendingPathComponent("demo-t0"), atomically: true, encoding: .utf8)
        for (delay, name) in timeline {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                NotificationCenter.default.post(name: step, object: name)
            }
        }
    }
}
#endif

import SwiftUI
import SwiftData
import LeeoKit

/// 여정 — 앱을 열면 가장 먼저 보이는 화면. 내가 다녀온 발자취와 단골이 되어 가는 집을 한눈에.
/// 식당 검색은 기록하거나 새로 찾아볼 때만 쓰므로 여기에 두지 않고, '기록하기'가 지도의 검색을 연다.
struct JourneyView: View {
    let restaurants: [Restaurant]
    /// '기록하기'를 눌렀다 — 지도 탭으로 옮겨 검색을 연다.
    let record: () -> Void

    @State private var opened: Restaurant?

    private struct Step: Identifiable {
        let restaurant: Restaurant
        let visit: Visit
        var id: PersistentIdentifier { visit.persistentModelID }
    }

    private var visited: [Restaurant] { restaurants.filter { !$0.isWishlist } }

    /// 최근 발자취 다섯.
    private var steps: [Step] {
        visited.flatMap { r in (r.visits ?? []).map { Step(restaurant: r, visit: $0) } }
            .sorted { $0.visit.visitDate > $1.visit.visitDate }
            .prefix(5).map { $0 }
    }

    /// 한두 번 더 가면 단계가 오르는 집 — 많이 간 순서.
    private var rising: [Restaurant] {
        visited.filter { let g = $0.regular; return g.days >= 1 && g.level < .regular }
            .sorted { ($0.regular.days, $0.lastVisitDate ?? .distantPast) > ($1.regular.days, $1.lastVisitDate ?? .distantPast) }
            .prefix(3).map { $0 }
    }

    private var wishlist: [Restaurant] {
        restaurants.filter(\.isWishlist).prefix(3).map { $0 }
    }

    private var visitDays: Int {
        Set(visited.flatMap(\.visitDates).map { Calendar.current.startOfDay(for: $0) }).count
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    CardShelf(restaurants: restaurants, record: record, open: { opened = $0 })
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                } header: {
                    Text(restaurants.contains { !$0.isWishlist } ? "내 맛집 카드" : "당신의 최고의 맛집을 기록하세요")
                } footer: {
                    Text("자주 갈수록, 점수를 높게 줄수록 카드 테두리가 빛나요.")
                }

                Section {
                    summary
                    Button(action: record) {
                        Label("다녀온 곳 기록하기", systemImage: "square.and.pencil")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.stamp)
                    .listRowSeparator(.hidden)
                }
                .listRowBackground(Color.card)

                if restaurants.isEmpty {
                    Section {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("첫 발자취를 남겨 보세요").font(.headline)
                            Text("다녀온 식당을 기록하면 여정이 여기에 쌓여요.")
                                .font(.body)
                                .foregroundStyle(.subInk)
                        }
                        .padding(.vertical, 4)
                    }
                    .listRowBackground(Color.card)
                }

                if !steps.isEmpty {
                    Section("최근 발자취") {
                        ForEach(steps) { step in
                            stepRow(step)
                        }
                    }
                    .listRowBackground(Color.card)
                }

                if !rising.isEmpty {
                    Section("단골이 되어 가는 집") {
                        ForEach(rising, id: \.persistentModelID) { restaurant in
                            row(restaurant, detail: restaurant.regular.nextStep ?? "")
                        }
                    }
                    .listRowBackground(Color.card)
                }

                if !wishlist.isEmpty {
                    Section("가볼 곳") {
                        ForEach(wishlist, id: \.persistentModelID) { restaurant in
                            row(restaurant, detail: restaurant.address)
                        }
                        WishReminderToggle()
                    }
                    .listRowBackground(Color.card)
                }
            }
            .paperBackground()
            .navigationTitle("나의 미식 여정")
            .sheet(item: $opened) { RestaurantDetailView(restaurant: $0) }
        }
    }

    /// 식당 · 다녀온 날 · 단골 — 숫자 셋.
    private var summary: some View {
        HStack {
            let regulars = visited.filter { $0.regular.isRanked }.count
            stat(visited.count, String(localized: "\(visited.count) 식당"))
            stat(visitDays, String(localized: "\(visitDays) 다녀온 날"))
            stat(regulars, String(localized: "\(regulars) 단골"))
        }
        .padding(.vertical, 4)
        .listRowSeparator(.hidden)
    }

    private func stat(_ value: Int, _ text: String) -> some View {
        VStack(spacing: 2) {
            Text(value, format: .number)
                .font(.title.weight(.bold))
                .foregroundStyle(.stampText)
            Text(verbatim: Self.unit(of: text))
                .font(.body)
                .foregroundStyle(.subInk)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    /// "2 Restaurants" 에서 앞의 수를 뗀 단위. 수를 함께 번역해야 언어마다 단수 · 복수가 맞는다.
    static func unit(of text: String) -> String {
        String(text.drop { !$0.isLetter })
    }

    private func menu(_ visit: Visit) -> String {
        visit.menu?.name ?? visit.menuItem
    }

    /// 발자취 한 줄 — 식당이 아니라 그날 한 번. 그날 사진(없으면 음식 종류), 먹은 것, 함께한 사람, 그날 별점.
    @ViewBuilder
    private func stepRow(_ step: Step) -> some View {
        let restaurant = step.restaurant, visit = step.visit
        if !restaurant.isGone && !visit.isGone {
            HStack(spacing: 12) {
                stepThumbnail(visit, category: restaurant.foodCategory)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: restaurant.name)
                        .font(.headline)
                    Text(verbatim: [visit.visitDate.formatted(.dateTime.month().day()), menu(visit)]
                        .filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.body)
                        .foregroundStyle(.subInk)
                    if !visit.companions.isEmpty {
                        Label {
                            Text(verbatim: visit.companions.formatted(.list(type: .and)))
                        } icon: {
                            Image(systemName: "person.2.fill")
                        }
                        .font(.body)
                        .foregroundStyle(.stampText)
                        .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
                if visit.rating > 0 {
                    HStack(spacing: 2) {
                        Image(systemName: "star.fill").foregroundStyle(.starText)
                        Text(verbatim: "\(visit.rating)")
                    }
                    .font(.body.weight(.semibold))
                    .starRatingLabel(Double(visit.rating))
                }
            }
            .contentShape(Rectangle())
            .accessibilityElement(children: .combine)
            .accessibleTap { opened = restaurant }
        }
    }

    /// 그날 첫 사진. 없으면 음식 종류 아이콘.
    @ViewBuilder
    private func stepThumbnail(_ visit: Visit, category: FoodCategory) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        let fallback = ZStack {
            shape.fill(.chip)
            Image(systemName: category.icon)
                .font(.title3)
                .foregroundStyle(.stampText)
        }
        Group {
            if let photo = visit.heroPhoto {
                PhotoDataImage(data: photo.data, maxPixel: 160, cacheKey: photo.id.uuidString) { image in
                    image.resizable().aspectRatio(contentMode: .fill)
                } loading: {
                    shape.fill(.chip)
                } failure: {
                    fallback
                }
            } else {
                fallback
            }
        }
        .frame(width: 48, height: 48)
        .clipShape(shape)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func row(_ restaurant: Restaurant, detail: String) -> some View {
        // 지워진 식당의 줄이 한 박자 남아 다시 그려져도 모델을 읽지 않는다
        if !restaurant.isGone {
            let regular = restaurant.regular
            HStack(spacing: 12) {
                VisitStamp(days: regular.days, level: regular.level, isLapsed: regular.isLapsed, isWishlist: restaurant.isWishlist)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: restaurant.name)
                        .font(.headline)
                    if !detail.isEmpty {
                        Text(verbatim: detail)
                            .font(.body)
                            .foregroundStyle(.subInk)
                    }
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
            .accessibleTap { opened = restaurant }
        }
    }
}

// MARK: - 맛집 카드첩
//
// 여정 맨 위, 옆으로 넘기는 큰 사진 카드. 식당마다 가장 빛난 날의 사진이 카드 한 장이 되고,
// 자주 가는 집일수록 · 점수를 높게 줄수록 테두리가 빛난다. 카드가 적을 때는 기록을 권하는 카드가 뒤에 붙는다.

/// 카드 테두리가 얼마나 빛나는가 (0~1). 반은 얼마나 자주 갔나, 반은 그날 얼마나 좋았나.
struct CardGlow: Equatable {
    let value: Double

    init(level: RegularLevel, days: Int, score: Int?, rating: Int) {
        let often: Double = switch level {
        case .lifetime: 1
        case .regular: 0.75
        case .returned: 0.4
        case .none: min(Double(days), 1) * 0.1
        }
        let good: Double
        if let score {
            good = min(max(Double(score - 60) / 35, 0), 1)   // 60점 아래는 빛나지 않고, 95점이면 가득
        } else {
            good = min(max(Double(rating - 2) / 3, 0), 1)    // 별 셋부터, 다섯이면 가득
        }
        value = (often + good) / 2
    }

    enum Tier { case plain, warm, gold, radiant }

    var tier: Tier {
        switch value {
        case ..<0.3: .plain
        case ..<0.6: .warm
        case ..<0.85: .gold
        default: .radiant
        }
    }
}

/// 식당 한 곳이 카드 한 장 — 그 집에서 가장 빛난 날의 사진.
struct MemoryCard: Identifiable {
    let restaurant: Restaurant
    let visit: Visit
    let photo: VisitPhoto
    var id: PersistentIdentifier { visit.persistentModelID }

    var glow: CardGlow {
        let regular = restaurant.regular
        return CardGlow(level: regular.isLapsed ? .none : regular.level, days: regular.days,
                        score: visit.score, rating: visit.rating)
    }
}

/// 기록을 권하는 카드 — 앱에 담긴 CC0 음식 사진 위에 한 줄.
private struct InviteCard: Identifiable {
    let id: String
    let image: String
    let title: LocalizedStringResource
    let line: LocalizedStringResource

    static let all: [InviteCard] = [
        InviteCard(id: "best", image: "InviteSteak",
                   title: "당신의 최고의 식당을 기록하세요",
                   line: "다시 가고 싶은 그 집, 잊기 전에 남겨 두세요."),
        InviteCard(id: "menu", image: "InviteNoodles",
                   title: "인생 메뉴를 다듬으세요",
                   line: "먹을 때마다 점수를 매기면 나만의 메뉴판이 생겨요."),
        InviteCard(id: "keep", image: "InviteSushi",
                   title: "한 접시를 카드로 간직하세요",
                   line: "찍은 사진이 여기 카드로 모여요."),
        InviteCard(id: "glow", image: "InviteDessert",
                   title: "자주 갈수록 카드가 빛나요",
                   line: "단골이 되고 점수를 높게 줄수록 테두리가 반짝여요."),
    ]
}

struct CardShelf: View {
    let restaurants: [Restaurant]
    let record: () -> Void
    let open: (Restaurant) -> Void

    static let cardSize = CGSize(width: 250, height: 330)

    private var memories: [MemoryCard] { Self.cards(from: restaurants) }

    /// 식당마다 한 장 — 그 집에서 가장 빛난 날(같으면 최근)의 사진. 빛나는 카드부터 스무 장까지.
    /// 방문마다 한 장씩 만들면 자주 가는 집의 카드가 첫 화면에 여러 장 겹친다.
    static func cards(from restaurants: [Restaurant]) -> [MemoryCard] {
        var seen = Set<PersistentIdentifier>()
        return restaurants.filter { !$0.isGone && !$0.isWishlist }
            .flatMap { r in (r.visits ?? []).compactMap { v -> MemoryCard? in
                guard !v.isGone, let photo = v.heroPhoto else { return nil }
                return MemoryCard(restaurant: r, visit: v, photo: photo)
            } }
            .sorted { ($0.glow.value, $0.visit.visitDate) > ($1.glow.value, $1.visit.visitDate) }
            .filter { seen.insert($0.restaurant.persistentModelID).inserted }
            .prefix(20).map { $0 }
    }

    var body: some View {
        let memories = memories
        // 내 카드가 적으면 권하는 카드를 뒤에 — 많아지면 하나만 남긴다
        let invites = memories.count >= 6 ? Array(InviteCard.all.prefix(1)) : InviteCard.all
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 14) {
                ForEach(memories) { card in
                    Button { open(card.restaurant) } label: { MemoryCardView(card: card) }
                        .buttonStyle(.plain)
                        .leeoPeekItem()   // 화면 밖 암시: 옆에 걸친 카드는 살짝 작고 옅게
                }
                ForEach(invites) { invite in
                    Button(action: record) { InviteCardView(invite: invite) }
                        .buttonStyle(.plain)
                        .leeoPeekItem()
                }
            }
            .scrollTargetLayout()
            .padding(.horizontal, 20)
            .padding(.vertical, 18)   // 빛이 잘리지 않게
        }
        .scrollTargetBehavior(.viewAligned)
    }
}

/// 사진을 가득 채우고 아래에 글을 얹는 카드 틀.
private struct PhotoCardFrame<Photo: View, Caption: View>: View {
    @ViewBuilder let photo: Photo
    @ViewBuilder let caption: Caption

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        Color.chip
            .overlay { photo }
            .overlay(alignment: .bottom) {
                // 흰 접시 사진 위에서도 글이 읽히게 아래쪽 절반을 충분히 어둡게
                LinearGradient(stops: [.init(color: .clear, location: 0.3),
                                       .init(color: .black.opacity(0.45), location: 0.6),
                                       .init(color: .black.opacity(0.82), location: 1)],
                               startPoint: .top, endPoint: .bottom)
            }
            .overlay(alignment: .bottomLeading) {
                caption
                    .foregroundStyle(.white)
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(width: CardShelf.cardSize.width, height: CardShelf.cardSize.height)
            .clipShape(shape)
            .contentShape(shape)
    }
}

private struct MemoryCardView: View {
    let card: MemoryCard

    var body: some View {
        let regular = card.restaurant.regular
        let menu = card.visit.displayMenuName
        PhotoCardFrame {
            PhotoDataImage(data: card.photo.data, maxPixel: 800, cacheKey: card.photo.id.uuidString) { image in
                image.resizable().aspectRatio(contentMode: .fill)
            } loading: {
                Color.chip
            } failure: {
                Image(systemName: card.restaurant.foodCategory.icon)
                    .font(.largeTitle)
                    .foregroundStyle(.stampText)
            }
        } caption: {
            VStack(alignment: .leading, spacing: 4) {
                if regular.level > .none && !regular.isLapsed {
                    Label(regular.title, systemImage: regular.level.symbol)
                        .font(.body.weight(.bold))
                        .foregroundStyle(.star)
                }
                Text(verbatim: card.restaurant.name)
                    .font(.title3.weight(.bold))
                    .lineLimit(2)
                if !menu.isEmpty {
                    Text(verbatim: menu)
                        .font(.body)
                        .lineLimit(1)
                }
                HStack(spacing: 10) {
                    if card.visit.rating > 0 {
                        HStack(spacing: 3) {
                            Image(systemName: "star.fill").foregroundStyle(.star)
                            Text(verbatim: "\(card.visit.rating)")
                        }
                    }
                    if let score = card.visit.score {
                        Text("\(score)점")
                    }
                    Spacer(minLength: 0)
                    Text(card.visit.visitDate, format: .dateTime.month(.abbreviated).day())
                        .opacity(0.85)
                }
                .font(.body.weight(.semibold))
                .lineLimit(1)
            }
        }
        .modifier(GlowBorder(glow: card.glow))
        .accessibilityElement(children: .combine)
    }
}

private struct InviteCardView: View {
    let invite: InviteCard

    var body: some View {
        PhotoCardFrame {
            Image(invite.image)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .accessibilityHidden(true)
        } caption: {
            VStack(alignment: .leading, spacing: 6) {
                Text(invite.title)
                    .font(.title3.weight(.bold))
                    .fixedSize(horizontal: false, vertical: true)
                Text(invite.line)
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(0.9)
                Label("기록하기", systemImage: "plus.circle.fill")
                    .font(.body.weight(.bold))
                    .padding(.top, 4)
            }
        }
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(.white.opacity(0.25), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

/// 빛나는 테두리. 단계가 오를수록 굵고 밝아지고, 가장 높은 단계는 빛이 천천히 돈다(동작 줄이기를 켜면 멈춘다).
private struct GlowBorder: ViewModifier {
    let glow: CardGlow
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var turn = false

    private var colors: [Color] {
        switch glow.tier {
        case .plain: [.white.opacity(0.35)]
        case .warm: [.stamp, .starText, .stamp]
        case .gold: [.star, .starText, .white, .star]
        case .radiant: [.star, .white, .stamp, .star, .white, .star]
        }
    }

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        let width = glow.tier == .plain ? 1 : 2 + 3 * glow.value
        let spins = glow.tier == .radiant && !reduceMotion
        content
            .overlay {
                shape.strokeBorder(
                    AngularGradient(colors: colors.count > 1 ? colors : colors + colors,
                                    center: .center, angle: .degrees(turn ? 360 : 0)),
                    lineWidth: width)
            }
            .shadow(color: glow.tier == .plain ? .black.opacity(0.15) : Color.star.opacity(0.25 + 0.55 * glow.value),
                    radius: glow.tier == .plain ? 6 : 6 + 14 * glow.value)
            .onAppear {
                guard spins else { return }
                withAnimation(.linear(duration: 6).repeatForever(autoreverses: false)) { turn = true }
            }
    }
}

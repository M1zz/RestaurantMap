//
//  RegularCardView.swift
//  인생 맛집
//
//  단골 후기 한 장 — 후기 목록, 올리기 전 미리보기, 그림으로 내보내는 카드가 모두 이것을 쓴다.
//

import SwiftUI

struct RegularCardView: View {
    let review: RegularReview
    /// 그림으로 내보낼 때는 앱 이름을 발치에 넣고, 올린 날은 뺀다.
    var forExport = false

    private var tint: Color { .stampText }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                VisitStamp(days: review.days, level: review.level, size: 44)

                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: review.placeName)
                        .font(.headline)
                    if !review.address.isEmpty {
                        Text(verbatim: review.address)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 0)

                if review.rating > 0 {
                    HStack(spacing: 3) {
                        Image(systemName: "star.fill").foregroundStyle(.starText)
                        Text(verbatim: review.rating.formatted(.number.precision(.fractionLength(1))))
                    }
                    .font(.subheadline.weight(.semibold))
                    .starRatingLabel(review.rating)
                }
            }

            HStack(spacing: 8) {
                // 단계 그림은 왼쪽 위 도장이 이미 보여 준다
                Text(verbatim: review.level.title)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(tint.opacity(0.15), in: Capsule())
                    .foregroundStyle(tint)

                Text(verbatim: review.visitLine)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if !review.criteria.isEmpty {
                Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                    let shown = GourmetCriterion.allCases.filter { review.criteria[$0] != nil }
                    ForEach(Array(stride(from: 0, to: shown.count, by: 2)), id: \.self) { index in
                        GridRow {
                            meter(shown[index])
                            if index + 1 < shown.count { meter(shown[index + 1]) }
                        }
                    }
                }
            }

            if let consistency = review.consistency {
                Label {
                    Text(verbatim: consistency.title)
                } icon: {
                    Image(systemName: "equal.circle.fill").foregroundStyle(.stampText)
                }
                .font(.caption)
            }

            if !review.text.isEmpty {
                Text(verbatim: review.text)
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Text(verbatim: review.nickname)
                    .font(.caption.weight(.semibold))
                if forExport {
                    Spacer()
                    Text(verbatim: cardAppName)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.stampText)
                } else {
                    Text(review.postedAt, format: .relative(presentation: .named))
                        .font(.caption)
                    Spacer()
                }
            }
            .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func meter(_ criterion: GourmetCriterion) -> some View {
        let value = review.criteria[criterion] ?? 0
        return HStack(spacing: 6) {
            Text(verbatim: criterion.title)
                .font(.caption)
                .foregroundStyle(.secondary)
            // 도형으로 그린다 — 그림으로 내보낼 때(ImageRenderer) 시스템 진행 막대는 그려지지 않는다
            ZStack(alignment: .leading) {
                Capsule().fill(.gray.opacity(0.25))
                Capsule().fill(.stamp).frame(width: 44 * min(max(value, 0), 5) / 5)
            }
            .frame(width: 44, height: 4)
            Text(verbatim: value.formatted(.number.precision(.fractionLength(1))))
                .font(.caption.monospacedDigit())
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: criterion.title))
        .accessibilityValue(Text("\(value.formatted(.number.precision(.fractionLength(1))))점"))
    }
}

// MARK: - 그림으로 내보내기

/// 단골 카드를 그림으로 만들어 공유 시트에 넘긴다. 서버를 거치지 않는다.
struct RegularCardShareLink: View {
    let review: RegularReview
    @Environment(\.displayScale) private var displayScale
    @State private var image: Image?

    var body: some View {
        Group {
            if let image {
                ShareLink(item: image, preview: SharePreview(Text(verbatim: review.placeName), image: image)) {
                    Label("단골 카드 공유", systemImage: "square.and.arrow.up")
                }
            } else {
                Label("단골 카드 공유", systemImage: "square.and.arrow.up")
                    .foregroundStyle(.secondary)
            }
        }
        .task(id: review) { image = render() }
    }

    @MainActor
    private func render() -> Image? {
        let card = RegularCardView(review: review, forExport: true)
            .padding(24)
            .frame(width: 360)
            .background(Color(red: 1.0, green: 0.97, blue: 0.91))
            .environment(\.colorScheme, .light)
        let renderer = ImageRenderer(content: card)
        renderer.scale = max(displayScale, 2)
        return renderer.platformImage.map(Image.init(platformImage:))
    }
}

// MARK: - 맛집 카드 (Pro)
//
// 식당 한 곳, 또는 내가 꼽은 맛집 리스트를 한 장의 그림으로. 서버를 거치지 않고 공유 시트로 넘긴다.

/// 카드 발치의 앱 이름 — 홈 화면 이름 그대로 (인생맛집 · Insaeng · 人生グルメ …).
/// "인생 맛집" 글을 번역에 맡기면 단골 단계 이름(Lifetime Favorite)으로 나온다.
var cardAppName: String {
    Bundle.main.localizedInfoDictionary?["CFBundleDisplayName"] as? String
        ?? Bundle.main.infoDictionary?["CFBundleDisplayName"] as? String
        ?? "인생맛집"
}

/// 그림으로 내보낼 때 쓰는 종이 바탕 — 단골 카드와 같은 색.
private let cardPaper = Color(red: 1.0, green: 0.97, blue: 0.91)

/// 식당 한 곳의 카드.
struct PlaceCardView: View {
    let restaurant: Restaurant
    var rank: Int?

    private var kicker: String {
        if restaurant.isWishlist { return RestaurantListType.wishlist.displayName }
        var parts = [restaurant.regular.title]
        if let rank { parts.append(String(localized: "나의 미슐랭 \(rank)위")) }
        return parts.joined(separator: " · ")
    }

    /// 대표 메뉴가 있으면 그것, 없으면 내가 높게 매긴 메뉴. 셋까지.
    private var menus: [String] {
        let all = (restaurant.menus ?? []).filter { !$0.name.isEmpty }
        let signature = all.filter(\.isSignature)
        let picked = signature.isEmpty ? all.filter { $0.displayRating >= 4 }.sorted { $0.displayRating > $1.displayRating } : signature
        return Array(picked.prefix(3).map(\.name))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                VisitStamp(restaurant: restaurant, size: 48)
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: kicker)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.stampText)
                    Text(verbatim: restaurant.name)
                        .font(.title2.weight(.bold))
                        .fixedSize(horizontal: false, vertical: true)
                    Label {
                        Text(verbatim: restaurant.foodCategory.localizedName)
                    } icon: {
                        Image(systemName: restaurant.foodCategory.icon)
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }

            if !restaurant.address.isEmpty {
                Label {
                    Text(verbatim: restaurant.address).fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "mappin.and.ellipse")
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }

            HStack(spacing: 16) {
                if restaurant.averageRating > 0 {
                    HStack(spacing: 3) {
                        Image(systemName: "star.fill").foregroundStyle(.starText)
                        Text(verbatim: restaurant.averageRating.formatted(.number.precision(.fractionLength(1))))
                    }
                }
                if let score = restaurant.averageScore {
                    Text("평균 \(Int(score.rounded()))점")
                }
                if restaurant.regular.days > 0 {
                    Text("\(restaurant.regular.days)번 다녀옴")
                }
            }
            .font(.subheadline.weight(.semibold))

            if !menus.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("추천 메뉴")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                    Text(verbatim: menus.joined(separator: " · "))
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if !restaurant.regularWord.isEmpty {
                Text(verbatim: "“\(restaurant.regularWord)”")
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
            }

            CardFooter()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 내가 꼽은 맛집 리스트의 카드.
struct PlaceListCardView: View {
    let title: String
    let restaurants: [Restaurant]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: title)
                    .font(.title2.weight(.bold))
                Text("\(restaurants.count)곳")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.stampText)
            }

            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array(restaurants.enumerated()), id: \.offset) { index, restaurant in
                    HStack(alignment: .center, spacing: 12) {
                        Text(verbatim: "\(index + 1)")
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(.white)
                            .frame(width: 28, height: 28)
                            .background(index < 3 ? Color.stampText : Color.gray.opacity(0.6), in: Circle())
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: restaurant.name)
                                .font(.headline)
                                .lineLimit(1)
                            Text(verbatim: [restaurant.foodCategory.localizedName, restaurant.address]
                                .filter { !$0.isEmpty }.joined(separator: " · "))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                        if restaurant.averageRating > 0 {
                            HStack(spacing: 2) {
                                Image(systemName: "star.fill").foregroundStyle(.starText)
                                Text(verbatim: restaurant.averageRating.formatted(.number.precision(.fractionLength(1))))
                            }
                            .font(.caption.weight(.semibold))
                        }
                    }
                }
            }

            CardFooter()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 방문 한 번의 카드 — 그날의 사진, 먹은 것, 함께한 사람.
struct VisitCardView: View {
    let visit: Visit
    var showsPhoto = true
    var showsCompanions = true
    var showsNotes = false

    /// 카드에 싣는 사진. 그림으로 내보낼 때는 바로 그려져야 해서 미리 풀어 둔다.
    private var photo: PlatformImage? {
        guard showsPhoto, let data = visit.heroPhoto?.data else { return nil }
        return PhotoDownsampler.image(from: data, maxPixel: 1200)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let photo {
                Color.clear
                    .frame(height: 260)
                    .overlay {
                        Image(platformImage: photo)
                            .resizable()
                            .scaledToFill()
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(visit.visitDate, format: .dateTime.year().month().day().weekday())
                    .font(.body.weight(.bold))
                    .foregroundStyle(.stampText)
                Text(verbatim: visit.restaurant?.name ?? "")
                    .font(.title2.weight(.bold))
                    .fixedSize(horizontal: false, vertical: true)
                if let category = visit.restaurant?.foodCategory {
                    Label {
                        Text(verbatim: category.localizedName)
                    } icon: {
                        Image(systemName: category.icon)
                    }
                    .font(.body)
                    .foregroundStyle(.secondary)
                }
            }

            if visit.rating > 0 || visit.score != nil {
                HStack(spacing: 12) {
                    if visit.rating > 0 {
                        HStack(spacing: 2) {
                            ForEach(0..<5, id: \.self) { index in
                                Image(systemName: index < visit.rating ? "star.fill" : "star")
                                    .foregroundStyle(index < visit.rating ? .starText : .stampRing)
                            }
                        }
                    }
                    if let score = visit.score {
                        Text("\(score)점")
                    }
                }
                .font(.body.weight(.semibold))
            }

            if !visit.displayMenuName.isEmpty {
                Label {
                    Text(verbatim: visit.displayMenuName).fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "fork.knife")
                }
                .font(.body.weight(.medium))
            }

            if showsCompanions, !visit.companions.isEmpty {
                Label {
                    Text(verbatim: visit.companions.formatted(.list(type: .and)))
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: visit.companions.count > 1 ? "person.3.fill" : "person.2.fill")
                }
                .font(.body.weight(.medium))
                .foregroundStyle(.stampText)
            }

            if showsNotes, !visit.notes.isEmpty {
                Text(verbatim: visit.notes)
                    .font(.body)
                    .lineLimit(6)
                    .fixedSize(horizontal: false, vertical: true)
            }

            CardFooter()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 카드 발치 — 내 이름(적었으면)과 앱 이름.
private struct CardFooter: View {
    var body: some View {
        HStack {
            let nickname = RegularReviews.shared.nickname
            if !nickname.isEmpty {
                Text(verbatim: nickname).font(.caption.weight(.semibold))
            }
            Spacer()
            Text(verbatim: cardAppName)
                .font(.caption.weight(.bold))
                .foregroundStyle(.stampText)
        }
        .foregroundStyle(.secondary)
        .padding(.top, 4)
    }
}

/// 카드를 그림으로. 화면 크기와 상관없이 늘 같은 폭, 밝은 종이 위에.
@MainActor
func renderCard(_ card: some View, scale: CGFloat) -> Image? {
    let content = card
        .padding(24)
        .frame(width: 360)
        .background(cardPaper)
        .environment(\.colorScheme, .light)
    let renderer = ImageRenderer(content: content)
    renderer.scale = max(scale, 3)
    return renderer.platformImage.map(Image.init(platformImage:))
}

/// 고를 수 있는 리스트. 비어 있는 것은 고르는 자리에 나오지 않는다.
enum PlaceList: String, CaseIterable, Identifiable {
    case signature, michelin, best, wishlist
    var id: String { rawValue }

    @MainActor
    var title: String {
        switch self {
        case .signature: SignatureList.title(UserDefaults.standard.string(forKey: SignatureList.nameKey) ?? "")
        case .michelin: String(localized: "나의 미슐랭")
        case .best: String(localized: "별점 높은 맛집")
        case .wishlist: String(localized: "가볼 곳")
        }
    }

    /// 카드에 싣는 식당. 열 곳까지.
    func restaurants(from all: [Restaurant]) -> [Restaurant] {
        let live = all.filter { !$0.isGone && !$0.isAvoided }
        switch self {
        case .signature: return all.signaturePicks()
        case .michelin: return all.rankedRegulars()
        case .best:
            return Array(live.filter { !$0.isWishlist && $0.averageRating > 0 }
                .sorted { $0.averageRating > $1.averageRating }.prefix(10))
        case .wishlist:
            return Array(live.filter(\.isWishlist).prefix(10))
        }
    }
}

/// 카드 미리보기와 공유 단추. 식당 한 곳이면 그 카드, 아니면 리스트를 골라 카드로.
struct ShareCardSheet: View {
    enum Subject {
        case place(Restaurant, rank: Int?)
        case lists([Restaurant])
        case visit(Visit)
    }

    let subject: Subject
    @Environment(\.dismiss) private var dismiss
    @Environment(\.displayScale) private var displayScale
    @State private var list: PlaceList = .signature
    @State private var image: Image?
    // 방문 카드에 무엇을 실을지
    @State private var showsPhoto = true
    @State private var showsCompanions = true
    @State private var showsNotes = false

    private var lists: [PlaceList] {
        guard case .lists(let all) = subject else { return [] }
        return PlaceList.allCases.filter { !$0.restaurants(from: all).isEmpty }
    }

    private var title: String {
        switch subject {
        case .place(let restaurant, _): restaurant.name
        case .lists: list.title
        case .visit(let visit): visit.restaurant?.name ?? String(localized: "방문 카드")
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    if lists.count > 1 {
                        Picker("리스트", selection: $list) {
                            ForEach(lists) { Text(verbatim: $0.title).tag($0) }
                        }
                        .pickerStyle(.segmented)
                    }
                    if case .visit(let visit) = subject {
                        visitOptions(visit)
                    }
                    if let image {
                        image
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
                            .frame(maxWidth: 400)
                            .accessibilityLabel(Text(verbatim: title))
                    } else if case .lists = subject, lists.isEmpty {
                        ContentUnavailableView("아직 카드에 담을 맛집이 없어요", systemImage: "list.star",
                                               description: Text("다녀온 곳에 별점을 남기면 리스트가 생겨요."))
                    } else {
                        ProgressView().frame(height: 200)
                    }
                }
                .padding()
            }
            .paperBackground()
            .navigationTitle(isVisit ? Text("방문 카드") : Text("맛집 카드"))
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("닫기", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    if let image {
                        ShareLink(item: image, preview: SharePreview(Text(verbatim: title), image: image)) {
                            Label("공유", systemImage: "square.and.arrow.up")
                        }
                    }
                }
            }
            .onAppear { if let first = lists.first, !lists.contains(list) { list = first } }
            .task(id: renderKey) { image = render() }
        }
    }

    @MainActor
    private func render() -> Image? {
        switch subject {
        case .place(let restaurant, let rank):
            return renderCard(PlaceCardView(restaurant: restaurant, rank: rank), scale: displayScale)
        case .lists(let all):
            let picked = list.restaurants(from: all)
            guard !picked.isEmpty else { return nil }
            return renderCard(PlaceListCardView(title: list.title, restaurants: picked), scale: displayScale)
        case .visit(let visit):
            guard !visit.isGone else { return nil }
            return renderCard(VisitCardView(visit: visit, showsPhoto: showsPhoto,
                                            showsCompanions: showsCompanions, showsNotes: showsNotes),
                              scale: displayScale)
        }
    }

    private var isVisit: Bool {
        if case .visit = subject { true } else { false }
    }

    /// 바뀌면 카드를 다시 그린다.
    private var renderKey: String {
        "\(list.rawValue)|\(showsPhoto)|\(showsCompanions)|\(showsNotes)"
    }

    /// 방문 카드에 실을 것 고르기. 그 방문에 있는 것만 보인다.
    @ViewBuilder
    private func visitOptions(_ visit: Visit) -> some View {
        let hasPhoto = visit.heroPhoto != nil
        let hasCompanions = !visit.companions.isEmpty
        let hasNotes = !visit.notes.isEmpty
        if hasPhoto || hasCompanions || hasNotes {
            VStack(spacing: 0) {
                if hasPhoto {
                    Toggle("사진 넣기", isOn: $showsPhoto).padding(.vertical, 8)
                }
                if hasCompanions {
                    Toggle("함께한 사람 넣기", isOn: $showsCompanions).padding(.vertical, 8)
                }
                if hasNotes {
                    Toggle("메모 넣기", isOn: $showsNotes).padding(.vertical, 8)
                }
            }
            .font(.body)
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .frame(maxWidth: 400)
        }
    }
}

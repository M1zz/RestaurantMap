import SwiftUI
import LeeoKit
import SwiftData
import OSLog

// MARK: - Fractional Star Rating View
struct FractionalStarRatingView: View {
    let rating: Double
    let maxRating: Int
    let starSize: CGFloat
    let filledColor: Color
    let emptyColor: Color

    init(rating: Double, maxRating: Int = 5, starSize: CGFloat = 12, filledColor: Color = .starText, emptyColor: Color = .stampRing) {
        self.rating = rating
        self.maxRating = maxRating
        self.starSize = starSize
        self.filledColor = filledColor
        self.emptyColor = emptyColor
    }

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<maxRating, id: \.self) { index in
                StarView(
                    fillAmount: fillAmount(for: index),
                    size: starSize,
                    filledColor: filledColor,
                    emptyColor: emptyColor
                )
            }
        }
        .starRatingLabel(rating)
    }

    private func fillAmount(for index: Int) -> Double {
        let starValue = Double(index + 1)
        if rating >= starValue {
            return 1.0 // 완전히 채워진 별
        } else if rating > Double(index) {
            return rating - Double(index) // 부분적으로 채워진 별 (0.0 ~ 1.0)
        } else {
            return 0.0 // 빈 별
        }
    }
}

struct StarView: View {
    let fillAmount: Double
    let size: CGFloat
    let filledColor: Color
    let emptyColor: Color

    var body: some View {
        ZStack {
            // 빈 별 (배경)
            Image(systemName: "star.fill")
                .font(.system(size: size))
                .foregroundStyle(emptyColor)

            // 채워진 별 (마스크로 부분 표시)
            Image(systemName: "star.fill")
                .font(.system(size: size))
                .foregroundStyle(filledColor)
                .mask(
                    GeometryReader { geometry in
                        Rectangle()
                            .frame(width: geometry.size.width * fillAmount)
                    }
                )
        }
    }
}

/// 목록 정렬. 고른 값은 다음에 열 때도 남는다.
enum RestaurantSort: String, CaseIterable, Identifiable {
    case recent, visits, rating, name

    var id: String { rawValue }

    var title: String {
        switch self {
        case .recent: String(localized: "최근 방문 순", comment: "List sort option")
        case .visits: String(localized: "자주 간 순", comment: "List sort option")
        case .rating: String(localized: "별점 높은 순", comment: "List sort option")
        case .name: String(localized: "이름 순", comment: "List sort option")
        }
    }

    func sorted(_ restaurants: [Restaurant]) -> [Restaurant] {
        switch self {
        case .recent:
            restaurants.sorted { ($0.lastVisitDate ?? $0.visitDate) > ($1.lastVisitDate ?? $1.visitDate) }
        case .visits:
            restaurants.sorted { $0.regular.days > $1.regular.days }
        case .rating:
            // 별 다섯 개끼리는 흔히 겹친다 — 같으면 100점 점수의 평균이 높은 집이 앞
            restaurants.map { (place: $0, stars: $0.averageRating, score: $0.averageScore ?? 0) }
                .sorted { ($0.stars, $0.score) > ($1.stars, $1.score) }
                .map(\.place)
        case .name:
            restaurants.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
    }

    /// 나의 미슐랭에 오른 단골집을 맨 앞에 세우는가. 별점 순을 고른 사람은 별점 1위를 찾는 것이라 앞세우지 않는다.
    var putsRegularsFirst: Bool { self != .rating }

    /// 다녀온 곳: 단골집이 순위대로 먼저, 나머지는 고른 정렬대로. 별점 순이면 모두 별점대로.
    func arranged(_ visited: [Restaurant], ranks: [PersistentIdentifier: Int]) -> [Restaurant] {
        guard putsRegularsFirst else { return sorted(visited) }
        return visited.regularsInOrder(ranks) + sorted(visited.filter { ranks[$0.persistentModelID] == nil })
    }
}

private extension Array where Element == Restaurant {
    /// 나의 미슐랭에 오른 집만, 순위대로.
    func regularsInOrder(_ ranks: [PersistentIdentifier: Int]) -> [Restaurant] {
        filter { ranks[$0.persistentModelID] != nil }
            .sorted { ($0.placeKind, ranks[$0.persistentModelID] ?? 99) < ($1.placeKind, ranks[$1.persistentModelID] ?? 99) }
    }
}

/// 도장첩의 두 칸.
enum BookPage: Hashable { case visited, wishlist }

/// 도장첩 — 맨 위에 내 이름을 건 맛집 한 장, 그 아래 다녀온 곳 / 가볼 곳.
struct RestaurantListView: View {
    @Environment(\.modelContext) private var modelContext
    let restaurants: [Restaurant]
    @State private var showingAddSheet = false
    @State private var showingPhotoImport = false
    @State private var showingListCard = false
    @State private var paywallFeature: RestaurantFeature?
    @State private var purchases = Purchases.shared
    @State private var showingReviews = false
    @State private var selectedRestaurant: Restaurant?
    @Environment(\.foldLayout) private var fold
    @Environment(FoldRestaurantPick.self) private var foldPick: FoldRestaurantPick?
    @State private var showingDetail = false
    @State private var searchText = ""
    @State private var page = BookPage.visited
    @AppStorage("list.sort") private var sort: RestaurantSort = .recent
    /// 고른 음식 종류. nil 이면 전부.
    @State private var categoryFilter: FoodCategory?
    /// 식당 · 카페 · 디저트 중 보는 것 — 순위가 종류 안에서만 매겨지므로 목록도 종류마다 본다 (→ PlaceKind.swift).
    @State private var kindChoice = PlaceKind.meal
    /// 지우기 전에 한 번 묻는다 — 방문 기록과 사진까지 같이 사라진다.
    @State private var pendingDelete: Restaurant?
    @State private var saveFailed = false
    /// 내 이름을 건 맛집에 붙는 이름 (→ ScoreViews.swift)
    @AppStorage(SignatureList.nameKey) private var signatureName = ""
    @State private var editingSignatureName = false
    @State private var signatureDraft = ""
    /// 나만 쓰기를 켜면 남의 후기로 가는 줄을 숨긴다 (→ 설정).
    @AppStorage(RegularReviews.privateKey) private var isPrivate = false
    /// 새 디자인 미리 써 보기 (설정 ▸ 앞으로 만들 기능). 꺼져 있으면 지금 화면: 묶음 넷으로 나눈 식당 목록.
    @AppStorage(LeeoPreview.key("design.new")) private var newDesign = false

    private let logger = Logger(subsystem: "com.restaurantmap", category: "RestaurantList")

    private var isFiltering: Bool { !searchText.isEmpty || categoryFilter != nil }

    /// 저장한 식당에 있는 종류. 하나뿐이면 고르기를 보이지 않는다.
    private var kinds: [PlaceKind] {
        Set(restaurants.filter { !$0.isGone }.map(\.placeKind)).sorted()
    }

    /// 지금 보는 종류. 고른 종류가 없으면(카페만 저장한 사람 등) 있는 것 중 첫째.
    private var kind: PlaceKind {
        let kinds = kinds
        return kinds.contains(kindChoice) ? kindChoice : (kinds.first ?? .meal)
    }

    /// 검색어 · 종류 · 음식 종류로 거른 식당. 검색할 때는 종류를 가리지 않고 모두에서 찾는다.
    private var shown: [Restaurant] {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        let kind = kind
        return restaurants.filter { restaurant in
            if let categoryFilter, restaurant.foodCategory.id != categoryFilter.id { return false }
            guard !query.isEmpty else { return restaurant.placeKind == kind }
            let visits = restaurant.visits ?? []
            let menus = visits.map(\.displayMenuName) + visits.map(\.notes) + (restaurant.menus ?? []).map(\.name)
            return ([restaurant.name, restaurant.address, restaurant.notes, restaurant.foodCategory.localizedName] + menus)
                .contains { $0.localizedCaseInsensitiveContains(query) }
        }
    }

    /// 나의 미슐랭 — 순위는 거르기 전 전체에서 매긴다. 걸러도 순위 숫자는 그대로다.
    private var ranks: [PersistentIdentifier: Int] { restaurants.regularRanks() }

    /// 지금 보는 종류(식당 · 카페 · 디저트)의 식당에 쓰인 음식 종류.
    private var usedCategories: [FoodCategory] {
        var seen = Set<UUID>()
        let kind = kind
        return restaurants.filter { $0.placeKind == kind }.map(\.foodCategory).filter { seen.insert($0.id).inserted }
            .sorted { $0.localizedName.localizedStandardCompare($1.localizedName) == .orderedAscending }
    }

    /// 식당 자세히: 아이폰 듀오를 폈으면 결과 쪽 판에, 아니면 지금처럼 시트로.
    private func openDetail(_ restaurant: Restaurant) {
        if foldPick?.show(restaurant, in: fold) == true { return }
        selectedRestaurant = restaurant
        showingDetail = true
    }

    var body: some View {
        let ranks = ranks
        // 안 갈 곳은 다녀온 곳 · 가볼 곳에 섞지 않고 맨 아래 칸에 따로 둔다
        let all = shown
        let shown = all.filter { !$0.isAvoided }
        let avoided = sort.sorted(all.filter(\.isAvoided))
        let visited = sort.arranged(shown.filter { !$0.isWishlist }, ranks: ranks)
        let wishlist = sort.sorted(shown.filter(\.isWishlist))

        NavigationStack {
            List {
                if kinds.count > 1 && searchText.isEmpty {
                    kindPicker
                }
                // 식당이 하나도 없으면 칸을 그리지 않는다 — 아래 덮개의 빈 화면 안내 하나만 보인다
                if !restaurants.isEmpty, !newDesign {
                    legacySections(shown: shown, ranks: ranks)
                } else if !restaurants.isEmpty {
                    Section {
                        signatureCard
                        if !isPrivate { reviewsRow }
                    }

                    Section {
                        Picker("구분", selection: $page) {
                            Text("다녀온 곳 \(visited.count)", comment: "Stamp book segment: places visited, with count").tag(BookPage.visited)
                            Text("가볼 곳 \(wishlist.count)", comment: "Stamp book segment: places to try, with count").tag(BookPage.wishlist)
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                    }

                    Section {
                        let list = page == .visited ? visited : wishlist
                        if list.isEmpty {
                            emptyRow(isFiltering ? "찾는 식당이 없습니다"
                                     : page == .visited ? "아직 방문한 식당이 없습니다" : "아직 가보고 싶은 식당이 없습니다")
                        } else {
                            rows(list, ranks: ranks)
                        }
                    } footer: {
                        // 다녀온 곳의 순서가 어떻게 정해지는지 — 나의 미슐랭
                        if page == .visited, !isFiltering, sort.putsRegularsFirst {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("나의 미슐랭").fontWeight(.semibold)
                                Text("직접 고르지 않아요. 네 번 넘게 찾은 단골집이 자주 간 순서로 여기에 올라와요.")
                            }
                            .font(.footnote)
                            .foregroundStyle(.subInk)
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .listRowBackground(Color.card)
                }

                if !avoided.isEmpty {
                    avoidedSection(avoided, ranks: ranks)
                }
            }
            // 피사계 심도: 시트가 뜬 동안 목록이 뒤로 물러난다
            .leeoDepth(showingAddSheet || showingPhotoImport || showingListCard || showingReviews || showingDetail)
            .compactSections(newDesign)
            .paperBackground()
            .navigationTitle(newDesign ? Text("도장첩", comment: "Tab and screen title: the user's stamp book of restaurants") : Text("식당 목록"))
            .searchable(text: $searchText, prompt: Text("이름 · 동네 · 메뉴로 찾기"))
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    // 누르면 식당 추가, 길게 누르면 다른 방법
                    Menu {
                        Button { showingAddSheet = true } label: {
                            Label("식당 추가", systemImage: "plus")
                        }
                        Button { showingPhotoImport = true } label: {
                            Label("사진으로 지난 맛집 불러오기", systemImage: "photo.on.rectangle.angled")
                        }
                    } label: {
                        Image(systemName: "plus")
                    } primaryAction: {
                        showingAddSheet = true
                    }
                    .accessibilityLabel(Text("식당 추가"))
                }

                ToolbarItem(placement: .cancellationAction) {
                    Menu {
                        Picker("정렬", selection: $sort) {
                            ForEach(RestaurantSort.allCases) { Text($0.title).tag($0) }
                        }
                        if usedCategories.count > 1 {
                            Picker("음식 종류", selection: $categoryFilter) {
                                Text("모든 종류").tag(nil as FoodCategory?)
                                ForEach(usedCategories) { category in
                                    Label(category.localizedName, systemImage: category.icon).tag(category as FoodCategory?)
                                }
                            }
                        }
                    } label: {
                        Image(systemName: categoryFilter == nil
                              ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
                    }
                    .accessibilityLabel(Text("정렬과 거르기"))
                }

                ToolbarItem(placement: .primaryAction) {
                    Button {
                        if purchases.allows(.placeCard) { showingListCard = true } else { paywallFeature = .placeCard }
                    } label: {
                        Label("맛집 리스트 카드", systemImage: "square.and.arrow.up")
                    }
                }
            }
            .sheet(isPresented: $showingListCard) {
                ShareCardSheet(subject: .lists(restaurants))
            }
            .paywall(for: $paywallFeature)
            .sheet(isPresented: $showingAddSheet) {
                AddRestaurantView(coordinate: nil)
            }
            .sheet(isPresented: $showingPhotoImport) {
                PhotoImportView()
            }
            .sheet(isPresented: $showingReviews) {
                ReviewFeedView(restaurants: restaurants, onClose: { showingReviews = false })
            }
            .sheet(isPresented: $showingDetail) {
                // 시트 안에서 식당을 지우면 내려가는 동안에도 이 자리가 다시 그려진다 — 지워진 식당은 넘기지 않는다
                if let restaurant = selectedRestaurant, !restaurant.isGone {
                    RestaurantDetailViewWrapper(restaurant: restaurant)
                } else if selectedRestaurant?.isGone == true {
                    // 이 시트에서 지운 식당 — 내려가는 동안 불러오는 중 화면이 비치지 않게 비워 둔다
                    Color.clear
                } else {
                    LoadingSheetView()
                }
            }
            .onChange(of: showingDetail) { _, isShowing in
                // Sheet가 닫힐 때 선택된 식당 초기화
                if !isShowing {
                    // 약간의 딜레이를 두고 초기화 (애니메이션 완료 대기)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        selectedRestaurant = nil
                    }
                }
            }
            .confirmationDialog(
                Text("\(pendingDeleteName) 지우기"),
                isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
                titleVisibility: .visible,
                presenting: pendingDelete
            ) { restaurant in
                Button("지우기", role: .destructive) { delete(restaurant) }
                Button("취소", role: .cancel) {}
            } message: { restaurant in
                // 지운 직후 창이 닫히는 동안에도 이 글이 다시 그려질 수 있다 — 지워진 식당은 읽지 않는다
                if !restaurant.isGone, restaurant.visitCount > 0 {
                    Text("방문 기록 \(restaurant.visitCount)개와 사진도 함께 지워져요. 되돌릴 수 없어요.")
                } else {
                    Text("되돌릴 수 없어요.")
                }
            }
            .saveFailureAlert($saveFailed)
            .alert("이 목록에 붙일 이름", isPresented: $editingSignatureName) {
                TextField("이름", text: $signatureDraft)
                Button("저장") { signatureName = signatureDraft.trimmingCharacters(in: .whitespacesAndNewlines) }
                Button("취소", role: .cancel) {}
            } message: {
                Text("적은 이름으로 '○○의 맛집' 이 돼요.")
            }
            .overlay {
                if restaurants.isEmpty {
                    ContentUnavailableView {
                        Label("식당 없음", systemImage: "fork.knife.circle")
                    } actions: {
                        Button("식당 추가") {
                            showingAddSheet = true
                        }
                        .buttonStyle(.stamp)
                        .padding(.horizontal, 40)
                    }
                }
            }
            #if DEBUG
            .onAppear {
                if newDesign, ScreenshotScene.current == .reviews { showingReviews = true }
                if ScreenshotScene.current == .listcard { showingListCard = true }
            }
            #endif
        }
    }

    // MARK: 맨 위 카드 — 내 이름을 건 맛집

    /// 내 이름을 건 맛집. 음식 종류를 골랐으면 그 종류 안에서 1위부터 다시 매긴다.
    private var signaturePicks: [Restaurant] {
        restaurants.signaturePicks(categoryFilter.map(PlaceKind.init) ?? kind, category: categoryFilter)
    }

    /// "○○의 맛집", 음식 종류를 골랐으면 "○○의 맛집 · 초밥".
    private var signatureTitle: String {
        [SignatureList.title(signatureName), categoryFilter?.localizedName].compactMap { $0 }.joined(separator: " · ")
    }

    /// 간장색 카드 한 장: "○○의 맛집", 평균 점수 1위 식당, 별점, 기울어진 붉은 도장.
    /// 누르면 여섯 곳이 다 보인다. 이름을 붙이는 단추도 이 안에 있다.
    private var signatureCard: some View {
        let picks = signaturePicks
        let top = picks.first
        return NavigationLink {
            SignaturePicksView(picks: picks, title: signatureTitle, open: openDetail)
        } label: {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Button {
                        signatureDraft = signatureName
                        editingSignatureName = true
                    } label: {
                        AdaptiveStack(spacing: 6) {
                            Text(verbatim: signatureTitle)
                            if signatureName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                Text("이름 붙이기").underline()
                            } else {
                                Image(systemName: "pencil").accessibilityHidden(true)
                            }
                        }
                        .font(.subheadline)
                        .foregroundStyle(.cream.opacity(0.85))
                        .multilineTextAlignment(.leading)
                        .frame(minHeight: 32, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(Text("이름 붙이기"))
                    .accessibilityValue(Text(verbatim: signatureTitle))

                    if let top, let average = top.averageScore {
                        Text(verbatim: top.name)
                            .font(.title2.weight(.bold))
                            .foregroundStyle(.cream)
                        AdaptiveStack(spacing: 6) {
                            FractionalStarRatingView(rating: top.averageRating, starSize: 13,
                                                     filledColor: .star, emptyColor: .cream.opacity(0.3))
                            (Text("평균") + Text(verbatim: " " + scoreText(average)))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.star)
                        }
                    } else {
                        Text("방문에 100점 점수를 매기면 평균이 가장 높은 여섯 곳이 여기 올라와요.")
                            .font(.subheadline)
                            .foregroundStyle(.cream)
                    }
                }
                Spacer(minLength: 0)
                SealMark().frame(width: 58, height: 58)
            }
            .padding(.vertical, 8)
        }
        .listRowBackground(Color.soy)
        .foregroundStyle(.cream)
    }

    /// 단골 후기로 가는 한 줄 — 탭에 있던 것을 여기로 옮겼다.
    private var reviewsRow: some View {
        Button {
            showingReviews = true
        } label: {
            HStack {
                Label {
                    Text("단골 후기").foregroundStyle(.ink)
                } icon: {
                    Image(systemName: "heart.text.square").foregroundStyle(.stampText)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.subInk)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(Color.card)
    }

    /// 지우려는 식당의 이름. 이미 지워졌으면 읽지 않는다.
    private var pendingDeleteName: String {
        guard let pendingDelete, !pendingDelete.isGone else { return "" }
        return pendingDelete.name
    }

    private func rows(_ list: [Restaurant], ranks: [PersistentIdentifier: Int]) -> some View {
        ForEach(list) { restaurant in
            RestaurantRow(restaurant: restaurant, rank: ranks[restaurant.persistentModelID])
                .contentShape(Rectangle())
                .accessibilityInputLabels([Text(verbatim: restaurant.name)])
                .accessibleTap {
                    openDetail(restaurant)
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    Button {
                        pendingDelete = restaurant
                    } label: {
                        Label("지우기", systemImage: "trash")
                    }
                    .tint(.red)
                }
        }
    }

    /// 안 갈 곳 — 표시한 집이 있을 때만.
    @ViewBuilder
    private func avoidedSection(_ avoided: [Restaurant], ranks: [PersistentIdentifier: Int]) -> some View {
        let section = Section {
            rows(avoided, ranks: ranks)
        } header: {
            legacySectionHeader("안 갈 곳", symbol: "hand.thumbsdown", tint: .subInk, count: avoided.count)
        } footer: {
            Text("추천과 순위에서 빠져요. 지도에는 흐린 ✕ 로 남아 지나칠 때 알아봐요.")
        }
        if newDesign { section.listRowBackground(Color.card) } else { section }
    }

    private func emptyRow(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(.subInk)
            .padding(.vertical, 8)
    }

    /// 식당 · 카페 · 디저트 고르기. 카페 · 디저트를 저장한 사람에게만 선다.
    private var kindPicker: some View {
        Section {
            Picker("구분", selection: Binding(get: { kind }, set: { new in
                kindChoice = new
                // 다른 종류의 음식 종류로 거르고 있었으면 푼다
                if let categoryFilter, PlaceKind(categoryFilter) != new { self.categoryFilter = nil }
            })) {
                ForEach(kinds) { kind in
                    Text(verbatim: "\(kind.emoji) \(kind.title)").tag(kind)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }
    }

    // MARK: 지금 목록 (새 디자인을 켜지 않았을 때)
    // 새 디자인을 모두에게 내는 배포에서 이 묶음과 `newDesign` 갈래를 지운다.

    /// 내 이름을 건 맛집 · 나의 미슐랭 · 가본 곳 · 가볼 곳, 묶음 넷.
    @ViewBuilder
    private func legacySections(shown: [Restaurant], ranks: [PersistentIdentifier: Int]) -> some View {
        // 별점 순이면 단골집도 '가본 곳' 에 섞어 별점대로 세운다 — 나의 미슐랭 묶음은 비켜 둔다
        let michelin = shown.regularsInOrder(ranks)
        let visited = sort.sorted(shown.filter {
            !$0.isWishlist && (!sort.putsRegularsFirst || ranks[$0.persistentModelID] == nil)
        })
        let wishlist = sort.sorted(shown.filter(\.isWishlist))
        // 내 이름을 건 맛집 — 순위는 검색하기 전에 매기고, 보이는 것은 검색에 걸린 것만
        let shownIDs = Set(shown.map(\.persistentModelID))
        let signature = signaturePicks.enumerated()
            .map { (rank: $0.offset + 1, restaurant: $0.element) }
            .filter { shownIDs.contains($0.restaurant.persistentModelID) }

        // 내 이름을 건 맛집 — 방문마다 매긴 100점 점수의 평균이 가장 높은 여섯 곳
        Section {
            if signature.isEmpty {
                Text(!searchText.isEmpty ? "찾는 식당이 없습니다" : "방문에 100점 점수를 매기면 평균이 가장 높은 여섯 곳이 여기 올라와요.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(signature, id: \.restaurant.persistentModelID) { entry in
                    SignatureRow(restaurant: entry.restaurant, rank: entry.rank)
                        .contentShape(Rectangle())
                        .accessibleTap { openDetail(entry.restaurant) }
                }
            }
        } header: {
            HStack {
                Image(systemName: "signature")
                    .foregroundStyle(.stampText)
                    .accessibilityHidden(true)
                Text(verbatim: signatureTitle)
                Spacer()
                Button("이름 붙이기") {
                    signatureDraft = signatureName
                    editingSignatureName = true
                }
                .font(.body)
                .textCase(nil)
            }
            .font(.headline)
        } footer: {
            // 비었을 때는 본문이 같은 규칙을 이미 말한다
            if !signature.isEmpty {
                Text("다녀온 횟수와 상관없이, 내가 매긴 점수의 평균으로만 줄 세워요.")
                    .font(.body)
            }
        }

        // 나의 미슐랭 — 자주 간 집을 앱이 줄 세운다
        if sort.putsRegularsFirst {
            Section {
                if michelin.isEmpty {
                    legacyMichelinEmptyRow
                } else {
                    rows(michelin, ranks: ranks)
                }
            } header: {
                legacySectionHeader("나의 미슐랭", symbol: "crown.fill", tint: .starText, count: michelin.count)
            } footer: {
                // 단골집이 올라오면 줄이 규칙을 보여 준다
                if michelin.isEmpty {
                    Text("직접 고르지 않아요. 네 번 넘게 찾은 단골집이 자주 간 순서로 여기에 올라와요.")
                        .font(.caption2)
                }
            }
        }

        Section {
            if visited.isEmpty {
                emptyRow(isFiltering ? "찾는 식당이 없습니다" : "아직 방문한 식당이 없습니다")
            } else {
                rows(visited, ranks: ranks)
            }
        } header: {
            legacySectionHeader("가본 곳", symbol: "checkmark.circle.fill", tint: .stampText, count: visited.count)
        }

        Section {
            if wishlist.isEmpty {
                emptyRow(isFiltering ? "찾는 식당이 없습니다" : "아직 가보고 싶은 식당이 없습니다")
            } else {
                rows(wishlist, ranks: ranks)
            }
        } header: {
            legacySectionHeader("가볼 곳", symbol: "star.circle.fill", tint: .subInk, count: wishlist.count)
        }
    }

    /// 단골까지 가장 가까운 집 — 나의 미슐랭이 비어 있을 때 길을 보여 준다.
    private var legacyClosestCandidate: Restaurant? {
        restaurants.filter { !$0.isWishlist && !$0.isAvoided && !$0.regular.isRanked }
            .max { $0.regular.days < $1.regular.days }
    }

    private func legacySectionHeader(_ title: LocalizedStringKey, symbol: String, tint: Color, count: Int) -> some View {
        HStack {
            Image(systemName: symbol)
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            Text(title)
            Spacer()
            Text("\(count)")
                .font(.caption)
                .leeoRolling(count)
                .foregroundStyle(.secondary)
        }
        .font(.headline)
    }

    @ViewBuilder
    private var legacyMichelinEmptyRow: some View {
        if isFiltering {
            emptyRow("찾는 식당이 없습니다")
        } else if let candidate = legacyClosestCandidate, let hint = candidate.regular.nextStep {
            VStack(alignment: .leading, spacing: 4) {
                Text("아직 단골집이 없어요")
                    .font(.subheadline)
                Text(verbatim: "\(candidate.name) — \(hint)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 6)
        } else {
            emptyRow("아직 단골집이 없어요")
        }
    }

    private func delete(_ restaurant: Restaurant) {
        // 확인 창 · 결과 쪽 판이 지워질 식당을 쥐고 있지 않게 먼저 놓는다 (지운 뒤에 읽으면 죽는다)
        pendingDelete = nil
        if selectedRestaurant === restaurant { selectedRestaurant = nil }
        if foldPick?.restaurant === restaurant { foldPick?.restaurant = nil }
        guard !restaurant.isGone else { return }
        logger.info("식당 삭제: 방문 \(restaurant.visitCount)개")
        modelContext.delete(restaurant)
        do {
            try modelContext.save()
        } catch {
            logger.error("삭제 저장 실패: \(error.localizedDescription)")
            saveFailed = true
        }
    }
}

/// 맨 위 카드의 기울어진 붉은 도장 — 겹테 안에 노란 별. 꾸밈이라 VoiceOver 는 읽지 않는다.
struct SealMark: View {
    var body: some View {
        GeometryReader { proxy in
            let size = min(proxy.size.width, proxy.size.height)
            ZStack {
                Circle().strokeBorder(.stamp, lineWidth: size * 0.07)
                Circle().strokeBorder(.stamp, lineWidth: max(size * 0.025, 1)).padding(size * 0.12)
                Image(systemName: "star.fill")
                    .font(.system(size: size * 0.4))
                    .foregroundStyle(.star)
            }
            .frame(width: size, height: size)
            .rotationEffect(.degrees(-12))
        }
        .accessibilityHidden(true)
    }
}

/// 내 이름을 건 맛집 여섯 곳 — 방문마다 매긴 100점 점수의 평균이 높은 순서.
struct SignaturePicksView: View {
    let picks: [Restaurant]
    let title: String
    let open: (Restaurant) -> Void

    var body: some View {
        List {
            Section {
                if picks.isEmpty {
                    Text("방문에 100점 점수를 매기면 평균이 가장 높은 여섯 곳이 여기 올라와요.")
                        .foregroundStyle(.subInk)
                } else {
                    ForEach(Array(picks.enumerated()), id: \.element.persistentModelID) { index, restaurant in
                        SignatureRow(restaurant: restaurant, rank: index + 1)
                            .contentShape(Rectangle())
                            .accessibleTap { open(restaurant) }
                    }
                }
            } footer: {
                if !picks.isEmpty {
                    Text("다녀온 횟수와 상관없이, 내가 매긴 점수의 평균으로만 줄 세워요.")
                }
            }
            .listRowBackground(Color.card)
        }
        .paperBackground()
        .navigationTitle(Text(verbatim: title))
        .inlineNavigationTitle()
        .toolbar {
            // 친구에게 보내기 — 앱 없이 웹이나 앱 클립으로 열리는 링크 (→ ClipInvite.swift)
            if let invite = ClipInvite(picks: picks, title: title) {
                ToolbarItem(placement: .sheetAction) {
                    ShareLink(item: invite.webURL, message: Text("내가 아끼는 맛집이에요")) {
                        Label("친구에게 보내기", systemImage: "square.and.arrow.up")
                    }
                }
            }
        }
    }
}

extension ClipInvite {
    /// 내 이름을 건 맛집으로 만든다. 좌표가 있는 곳이 하나도 없으면 nil.
    init?(picks: [Restaurant], title: String) {
        let places = picks.compactMap { restaurant -> Place? in
            guard let average = restaurant.averageScore else { return nil }
            return Place(name: restaurant.name, category: restaurant.foodCategory.localizedName,
                         score: Int(average.rounded()), latitude: restaurant.latitude, longitude: restaurant.longitude)
        }
        self.init(title: title, kind: picks.first?.placeKind.rawValue ?? "meal", places: places)
        if self.places.isEmpty { return nil }
    }

    /// 식당 한 곳. 점수를 매기지 않은 집도 보낼 수 있다(0점은 화면에 적지 않는다). 좌표가 없으면 nil.
    init?(place restaurant: Restaurant) {
        self.init(title: nil, kind: restaurant.placeKind.rawValue, places: [
            Place(name: restaurant.name, category: restaurant.foodCategory.localizedName,
                  score: Int((restaurant.averageScore ?? 0).rounded()),
                  latitude: restaurant.latitude, longitude: restaurant.longitude),
        ])
        if self.places.isEmpty { return nil }
    }
}

// MARK: - 단골 인정 표시

/// 단골 단계 딱지 — "단골 · 5번". 한 번 가 본 곳에는 붙지 않는다.
struct RegularBadge: View {
    let regular: Regular

    private var tint: Color { regular.isLapsed ? .subInk : .stampText }

    var body: some View {
        if regular.level > .none {
            HStack(spacing: 3) {
                Image(systemName: regular.level.symbol)
                    .font(.caption2)
                    .accessibilityHidden(true)
                Text(verbatim: regular.title)
                    .font(.caption.weight(.semibold))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(tint.opacity(0.15))
            .foregroundStyle(tint)
            .clipShape(Capsule())
        }
    }
}

/// 도장첩 한 줄 — 도장 + 이름 + 한 줄 설명 + 단골까지의 도장 네 칸.
/// 별점 · 음식 종류 · 날짜는 식당 자세히에 있다.
struct RestaurantRow: View {
    let restaurant: Restaurant
    /// 나의 미슐랭 순위. 순위에 없으면 nil.
    var rank: Int? = nil
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage(LeeoPreview.key("design.new")) private var newDesign = false

    var body: some View {
        // 지워진 식당의 줄이 한 박자 남아 다시 그려져도 모델을 읽지 않는다
        if !restaurant.isGone {
            if newDesign { row } else { legacyRow }
        }
    }

    // MARK: 지금 줄 (새 디자인을 켜지 않았을 때) — 새 디자인을 모두에게 내는 배포에서 지운다.

    /// 도장(+순위) + 이름 · 별점 + 딱지나 음식 종류 · 마지막 방문일 · 다녀온 날 수.
    private var legacyRow: some View {
        let regular = restaurant.regular
        return HStack(spacing: 12) {
            LegacyRankedStamp(restaurant: restaurant, rank: rank)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: legacyStampLabel(regular)))

            VStack(alignment: .leading, spacing: 6) {
                // 이름 + 별점
                HStack {
                    Text(restaurant.name)
                        .font(.headline)

                    Spacer()

                    // 평균 별점 (소수점 표현)
                    FractionalStarRatingView(rating: restaurant.averageRating)
                }

                // 도장이 말하지 못하는 딱지(다시 간 집 · 한때 단골, 없으면 음식 종류) + 마지막 방문일 + 다녀온 날 수
                // (아주 큰 글씨에서는 위아래로)
                AdaptiveStack(spacing: 8) {
                    if regular.level == .returned || regular.isLapsed {
                        RegularBadge(regular: regular)
                    } else {
                        Text(POICategoryMapper.displayName(restaurant.category.isEmpty ? "MKPOICategoryRestaurant" : restaurant.category))
                            .font(.caption)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(.chip)
                            .foregroundStyle(.subInk)
                            .clipShape(Capsule())
                    }

                    Spacer()

                    // 마지막 방문일
                    if let lastVisit = restaurant.lastVisitDate {
                        HStack(spacing: 2) {
                            Image(systemName: "calendar")
                                .font(.caption2)
                                .accessibilityHidden(true)
                            Text(lastVisit, format: .dateTime.month().day())
                                .font(.caption)
                        }
                        .foregroundStyle(.secondary)
                    }

                    // 다녀온 날 수 — 도장에 숫자가 없는 인생 맛집 줄에서도 보이게 단골부터는 따로 적는다.
                    if !restaurant.isWishlist && regular.level >= .regular {
                        HStack(spacing: 2) {
                            Image(systemName: "figure.walk")
                                .font(.caption2)
                                .accessibilityHidden(true)
                            Text("\(regular.days)회")
                                .font(.caption)
                        }
                        .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }

    /// 도장이 그림으로만 보이는 것(순위 · 단골 단계 · 1~3번의 횟수)을 VoiceOver 에 말로 전한다.
    private func legacyStampLabel(_ regular: Regular) -> String {
        var parts: [String] = []
        if let rank { parts.append(String(localized: "\(rank)위")) }
        if regular.level >= .regular {
            // 한때 단골은 오른쪽 딱지가 말한다
            if !regular.isLapsed { parts.append(regular.title) }
        } else if !restaurant.isWishlist {
            parts.append(regular.days <= 1 ? regular.title : String(localized: "\(regular.days)회"))
        }
        return parts.joined(separator: ", ")
    }

    private var row: some View {
        let regular = restaurant.regular
        let isUnvisited = restaurant.isWishlist && (restaurant.visits ?? []).isEmpty
        return HStack(spacing: 12) {
            VisitStamp(restaurant: restaurant)
                .accessibilityHidden(true)  // 아래 한 줄 설명이 같은 말을 한다

            VStack(alignment: .leading, spacing: 3) {
                Text(restaurant.name)
                    .font(.headline)
                    .foregroundStyle(.ink)
                Text(verbatim: Self.line(restaurant, regular))
                    .font(.subheadline)
                    .foregroundStyle(.subInk)
            }

            Spacer(minLength: 8)

            // 아주 큰 글씨에서는 글에 자리를 내준다 (같은 내용을 한 줄 설명이 말한다)
            if !isUnvisited && !typeSize.isAccessibilitySize {
                StampDots(days: regular.days)
            }
        }
        .padding(.vertical, 4)
        .accessibilityValue(rank.map { Text("나의 미슐랭 \($0)위") } ?? Text(verbatim: ""))
    }

    /// "인생 맛집 · 9회" · "단골 · 8회" · "1번 더 가면 단골이에요" · 한 번 간 집은 "가본 곳" · 가볼 곳은 음식 종류.
    static func line(_ restaurant: Restaurant, _ regular: Regular) -> String {
        if restaurant.isWishlist && (restaurant.visits ?? []).isEmpty {
            return restaurant.foodCategory.localizedName
        }
        if regular.level >= .regular {
            return [regular.title, String(localized: "\(regular.days)회")].joined(separator: " · ")
        }
        if regular.days <= 1 { return regular.title }
        let left = Regular.regularDays - regular.days
        return String(localized: "\(left)번 더 가면 단골이에요", comment: "Hint: N more visits to become a regular")
    }
}

// MARK: - 저장 실패 알림

extension View {
    /// 저장이 실패하면 조용히 넘기지 않고 알린다.
    func saveFailureAlert(_ isPresented: Binding<Bool>) -> some View {
        alert("저장하지 못했어요", isPresented: isPresented) {
            Button("확인", role: .cancel) {}
        } message: {
            Text("저장 공간이 부족하지 않은지 확인한 뒤 다시 해 주세요.")
        }
    }
}


// MARK: - Restaurant Detail Wrapper
struct RestaurantDetailViewWrapper: View {
    let restaurant: Restaurant
    /// 열 때 이미 쓸 수 없는 식당이었나 (지워졌으면 속성을 읽지 않는다)
    @State private var hasError: Bool

    init(restaurant: Restaurant) {
        self.restaurant = restaurant
        _hasError = State(initialValue: restaurant.isGone || restaurant.name.isEmpty)
    }

    var body: some View {
        if hasError {
            ErrorSheetView()
        } else if restaurant.isGone {
            // 이 화면에서 지웠거나 동기화로 지워진 식당 — 닫히는 동안 빈 화면으로 둔다
            Color.clear
        } else {
            RestaurantDetailView(restaurant: restaurant)
        }
    }
}

// MARK: - Loading Sheet View
struct LoadingSheetView: View {
    var body: some View {
        VStack(spacing: 20) {
            ProgressView()
                .scaleEffect(1.5)
            Text("불러오는 중...")
                .font(.headline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.systemBackground)
    }
}

// MARK: - Error Sheet View
struct ErrorSheetView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 60))
                    .foregroundStyle(.stampText)

                Text("데이터를 불러올 수 없습니다")
                    .font(.headline)

                Button("닫기") {
                    dismiss()
                }
                .buttonStyle(.stamp)
            }
            .padding()
            .navigationTitle("오류")
            .inlineNavigationTitle()
        }
    }
}

#Preview {
    RestaurantListView(restaurants: [])
        .modelContainer(for: Restaurant.self, inMemory: true)
}

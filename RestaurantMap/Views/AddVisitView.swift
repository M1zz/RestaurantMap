import SwiftUI
import SwiftData
import OSLog
import LeeoKit

struct AddVisitView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let restaurant: Restaurant
    /// 다른 앱(세끼)이 넘긴 끼니로 열었는가. 그러면 어느 식당에 남기는지 맨 위에 보여 준다.
    private let showsRestaurant: Bool

    @State private var visitDate: Date
    @State private var notes = ""
    @State private var rating = 3
    /// 100점 점수 (→ VisitScore.swift). nil 은 매기지 않음.
    @State private var score: Int?
    /// 미식 기준 (→ Gourmet.swift). 적지 않은 기준은 들어 있지 않다.
    @State private var gourmet: [GourmetCriterion: Int] = [:]
    @State private var saveFailed = false
    @State private var menuItem = "" // 먹은 메뉴 이름 (텍스트)
    @State private var selectedMenu: MenuItem? // 선택한 메뉴 (등록된 메뉴 중)
    @State private var selectedPhotos: [PlatformImage] = [] // 선택한 사진들
    /// 먹은 메뉴를 다음에 또 시킬지 (메뉴에 남긴다). nil 은 안 정함.
    @State private var wouldOrderAgain: Bool?
    /// 같이 먹은 사람 (→ CompanionsField)
    @State private var companions: [String] = []

    /// 맛 (→ Taste.swift). 적지 않은 축은 들어 있지 않다.
    @State private var tastes: [TasteAxis: Int] = [:]
    /// 내가 만든 맛 항목 (항목 id → 1~5).
    @State private var customTastes: [UUID: Int] = [:]

    private let logger = Logger(subsystem: "com.restaurantmap", category: "AddVisit")

    init(restaurant: Restaurant, handoffDate: Date? = nil) {
        self.restaurant = restaurant
        showsRestaurant = handoffDate != nil
        _visitDate = State(initialValue: handoffDate ?? Date())
        #if DEBUG
        // 스크린샷 장면: 맛을 적어 둔 모습으로 연다
        if ScreenshotScene.current == .visit {
            _rating = State(initialValue: 5)
            _tastes = State(initialValue: [.depth: 4, .kick: 2, .doneness: 2, .fat: 4, .meatiness: 5])
        }
        // 미리보기 영상: 별점만 채워 열고, 맛은 ScreenshotDemo 가 하나씩 적는다
        if ScreenshotScene.current == .demo {
            _rating = State(initialValue: 5)
            _visitDate = State(initialValue: ScreenshotDemo.today)
        }
        #endif
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
            Form {
                Section("방문 정보") {
                    if showsRestaurant {
                        LabeledContent("식당", value: restaurant.name)
                    }
                    DatePicker("방문 날짜", selection: $visitDate, displayedComponents: .date)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("별점")
                            .font(.subheadline)

                        HStack(spacing: 8) {
                            ForEach(1...5, id: \.self) { index in
                                Image(systemName: index <= rating ? "star.fill" : "star")
                                    .foregroundStyle(index <= rating ? .starText : .stampRing)
                                    .font(.system(size: 28))
                                    .accessibleStar(index, rating: rating) {
                                        rating = index
                                    }
                            }
                        }
                    }
                }

                Section {
                    CompanionsField(names: $companions)
                } header: {
                    Text("함께한 사람")
                } footer: {
                    Text("적어 둔 이름은 다음 기록에서 눌러서 다시 넣을 수 있어요.")
                }

                VisitScoreSection(score: $score, stars: rating)
                GourmetInputSection(values: $gourmet)
                TasteInputSection(category: restaurant.foodCategory, values: $tastes, customValues: $customTastes)
                    .id("taste")

                // 메뉴 입력 섹션 (필수)
                Section {
                    // 등록된 메뉴가 있으면 선택 옵션 제공
                    if let menus = restaurant.menus, !menus.isEmpty {
                        Picker("메뉴 선택", selection: $selectedMenu) {
                            Text("직접 입력").tag(nil as MenuItem?)
                            ForEach(menus.sorted(by: { $0.name < $1.name })) { menu in
                                HStack {
                                    Text(menu.name)
                                    if menu.isSignature {
                                        Image(systemName: "crown.fill")
                                            .foregroundStyle(.starText)
                                    }
                                }
                                .tag(menu as MenuItem?)
                            }
                        }
                        .onChange(of: selectedMenu) { _, newMenu in
                            // 메뉴 선택 시 텍스트 필드 비우기
                            if newMenu != nil {
                                menuItem = ""
                            }
                            // 지난번에 정해 둔 것을 보여 준다
                            wouldOrderAgain = newMenu?.wouldOrderAgain
                        }
                    }

                    // 메뉴를 직접 입력하는 경우 (메뉴가 없거나 "직접 입력" 선택 시)
                    if selectedMenu == nil {
                        TextField("먹은 메뉴 (예: 불고기정식, 마르게리따 피자)", text: $menuItem)
                    }
                } header: {
                    HStack {
                        Text("메뉴")
                        Text("*")
                            .foregroundStyle(.red)
                    }
                }

                // 먹은 메뉴를 또 시킬지 — 메뉴 목록에 남는다
                if selectedMenu != nil || !menuItem.trimmingCharacters(in: .whitespaces).isEmpty {
                    Section {
                        ReorderPicker(value: $wouldOrderAgain)
                    } header: {
                        Text("이 메뉴, 다음에 또 시킬까요?")
                    }
                }

                // 사진 섹션
                Section("사진") {
                    VisitPhotosField(selectedImages: $selectedPhotos)
                }

                Section("메모") {
                    TextEditor(text: $notes)
                        .frame(minHeight: 100)
                }

            }
            #if DEBUG
            .task {
                guard ScreenshotScene.current == .visit || ScreenshotScene.current == .demo else { return }
                try? await Task.sleep(for: .seconds(1))
                withAnimation { proxy.scrollTo("taste", anchor: .top) }
            }
            .onReceive(NotificationCenter.default.publisher(for: ScreenshotDemo.step)) { note in
                let demo: [String: (TasteAxis, Int)] = [
                    "taste.depth": (.depth, 4), "taste.kick": (.kick, 2), "taste.doneness": (.doneness, 2),
                    "taste.fat": (.fat, 4), "taste.meatiness": (.meatiness, 5)]
                guard let name = note.object as? String, let (axis, value) = demo[name] else { return }
                withAnimation(.snappy) { tastes[axis] = value }
            }
            #endif
            }
            #if !os(visionOS)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .navigationTitle("방문 기록 추가")
            .saveFailureAlert($saveFailed)
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소", systemImage: "xmark") {
                        logger.info("🔵 취소 버튼 클릭")
                        dismiss()
                    }
                }

                ToolbarItem(placement: .primaryAction) {
                    Button("저장", systemImage: "checkmark") {
                        logger.info("🔵 저장 버튼 클릭")
                        saveVisit()
                    }
                    .disabled(selectedMenu == nil && menuItem.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .platformSheet()
    }

    private func saveVisit() {
        logger.info("🟢 saveVisit() 시작")
        logger.info("  - Restaurant: \(restaurant.name)")
        logger.info("  - Visit Date: \(visitDate)")
        logger.info("  - Rating: \(rating)")
        logger.info("  - Selected Menu: \(selectedMenu?.name ?? "None")")
        logger.info("  - Menu Item: \(menuItem)")
        logger.info("  - Notes: \(notes)")

        let visit = Visit(
            restaurant: restaurant,
            visitDate: visitDate,
            notes: notes,
            rating: rating
        )

        // 메뉴 저장 (등록된 메뉴 우선, 없으면 자동 생성)
        if let selectedMenu = selectedMenu {
            visit.menu = selectedMenu
            visit.menuItem = selectedMenu.name // 하위 호환용
        } else if let menu = restaurant.menu(named: menuItem, in: modelContext) {
            // 직접 입력한 메뉴: 같은 이름이 있으면 그 메뉴, 없으면 새로 만든다
            visit.menu = menu
            visit.menuItem = menu.name
        }

        if let wouldOrderAgain, let menu = visit.menu {
            menu.wouldOrderAgain = wouldOrderAgain
        }

        visit.tastes = tastes
        visit.customTastes = customTastes
        visit.score = score
        visit.companions = Visit.cleanedCompanions(companions)

        logger.info("  - Visit 생성됨")
        logger.info("  - Visit.restaurant: \(visit.restaurant?.name ?? "nil")")

        // 사진 저장
        for image in selectedPhotos {
            visit.addPhoto(image)
        }
        logger.info("  - \(selectedPhotos.count)장의 사진 저장됨")

        for (criterion, value) in gourmet { visit[criterion] = value }

        modelContext.insert(visit)
        logger.info("  ✅ modelContext.insert 완료")

        // SwiftData가 자동으로 relationship을 관리하므로 수동 append 제거
        // restaurant.visits?.append(visit)
        logger.info("  ✅ relationship은 SwiftData가 자동 관리")

        // 실패하면 알리고 화면을 닫지 않는다 — 적은 내용이 그대로 남아 있다
        do {
            try modelContext.save()
        } catch {
            logger.error("방문 저장 실패: \(error.localizedDescription)")
            modelContext.delete(visit)
            saveFailed = true
            return
        }
        logger.info("  ✅ modelContext.save 완료")
        // 다녀온 날을 세는 앱의 가치 순간 — 허브 품질 탭의 '핵심 기능' 칸 (docs/usage-spec.json)
        LeeoAnalyticsCenter.track(.custom(name: "visit_saved", parameters: [:]))
        let restaurant = restaurant
        Task { await RegularReviews.shared.refreshSnapshot(for: restaurant) }

        dismiss()
        logger.info("  ✅ dismiss 호출")
    }

}

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: Restaurant.self, Visit.self, configurations: config)

    let restaurant = Restaurant(
        name: "샘플 식당",
        address: "서울시",
        latitude: 37.5,
        longitude: 127.0
    )
    container.mainContext.insert(restaurant)

    return AddVisitView(restaurant: restaurant)
        .modelContainer(container)
}

// MARK: - 미식 기준 입력

/// 접시 위의 음식을 네 가지 기준으로. 모두 선택이고, 고른 점수를 다시 누르면 지워진다.
struct GourmetInputSection: View {
    @Binding var values: [GourmetCriterion: Int]

    var body: some View {
        Section {
            ForEach(GourmetCriterion.allCases) { criterion in
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: criterion.symbol)
                            .foregroundStyle(.stampText)
                            .accessibilityHidden(true)
                        Text(verbatim: criterion.title)
                            .font(.subheadline.weight(.semibold))
                        Text(verbatim: criterion.hint)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    HStack(spacing: 10) {
                        ForEach(1...5, id: \.self) { score in
                            let isOn = score <= (values[criterion] ?? 0)
                            Circle()
                                .fill(isOn ? Color.stamp : Color.gray.opacity(0.2))
                                .frame(width: 30, height: 30)
                                .overlay {
                                    Text(verbatim: "\(score)")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(isOn ? .white : .secondary)
                                }
                                .contentShape(Rectangle())
                                .onTapGesture { set(criterion, score) }
                        }
                    }
                    .accessibilityHidden(true)
                }
                .padding(.vertical, 2)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: criterion.title))
                .accessibilityHint(Text(verbatim: criterion.hint))
                .accessibilityValue(values[criterion].map { Text("\($0)점") } ?? Text("적지 않음"))
                .accessibilityAdjustableAction { direction in
                    let now = values[criterion] ?? 0
                    switch direction {
                    case .increment: values[criterion] = min(now + 1, 5)
                    case .decrement: values[criterion] = now > 1 ? now - 1 : nil
                    @unknown default: break
                    }
                }
            }
        } header: {
            Text("미식 기준")
        } footer: {
            Text("접시 위의 음식만 봐요. 적고 싶은 것만 적어도 돼요.")
        }
    }

    private func set(_ criterion: GourmetCriterion, _ score: Int) {
        values[criterion] = values[criterion] == score ? nil : score
    }
}


// MARK: - 함께한 사람

/// 같이 먹은 사람을 이름표로 적는 칸. 전에 적은 이름은 눌러서 다시 넣는다.
/// Form 의 Section 안에 둔다.
struct CompanionsField: View {
    @Binding var names: [String]
    @Environment(\.modelContext) private var modelContext
    @State private var draft = ""
    /// 다른 방문에 적었던 이름, 최근 것부터.
    @State private var recent: [String] = []
    @FocusState private var focused: Bool

    /// 아직 넣지 않은 최근 이름.
    private var suggestions: [String] {
        let picked = Set(names.map { $0.lowercased() })
        return Array(recent.filter { !picked.contains($0.lowercased()) }.prefix(12))
    }

    var body: some View {
        if !names.isEmpty {
            FlowLayout(spacing: 8) {
                ForEach(names, id: \.self) { name in
                    Button {
                        withAnimation(.snappy) { names.removeAll { $0 == name } }
                    } label: {
                        HStack(spacing: 4) {
                            Text(verbatim: name)
                            Image(systemName: "xmark")
                                .imageScale(.small)
                                .foregroundStyle(.secondary)
                        }
                        .font(.body)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(Color.stampText.opacity(0.12), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("\(name) 빼기"))
                }
            }
            .padding(.vertical, 4)
        }

        HStack {
            TextField("같이 먹은 사람 이름", text: $draft)
                .focused($focused)
                .submitLabel(.done)
                .onSubmit(add)
            if !draft.trimmingCharacters(in: .whitespaces).isEmpty {
                Button("넣기", systemImage: "plus.circle.fill", action: add)
                    .labelStyle(.iconOnly)
                    .font(.title3)
                    .foregroundStyle(.stampText)
                    .buttonStyle(.plain)
            }
        }
        .task { loadRecent() }

        if !suggestions.isEmpty {
            FlowLayout(spacing: 8) {
                ForEach(suggestions, id: \.self) { name in
                    Button {
                        withAnimation(.snappy) { names = Visit.cleanedCompanions(names + [name]) }
                    } label: {
                        Label {
                            Text(verbatim: name)
                        } icon: {
                            Image(systemName: "plus")
                        }
                        .font(.body)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .overlay(Capsule().strokeBorder(Color.secondary.opacity(0.4)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(Text("함께한 사람에 넣어요"))
                }
            }
            .padding(.vertical, 4)
        }
    }

    /// 최근 방문에 적은 이름을 모은다.
    private func loadRecent() {
        var descriptor = FetchDescriptor<Visit>(sortBy: [SortDescriptor(\.visitDate, order: .reverse)])
        descriptor.fetchLimit = 300
        let visits = (try? modelContext.fetch(descriptor)) ?? []
        recent = Visit.cleanedCompanions(visits.filter { !$0.isGone }.flatMap(\.companions))
    }

    private func add() {
        // 쉼표로 여럿을 한꺼번에 적어도 나눈다
        let typed = draft.split(whereSeparator: { $0 == "," || $0 == "，" || $0 == "、" }).map(String.init)
        withAnimation(.snappy) { names = Visit.cleanedCompanions(names + typed) }
        draft = ""
        focused = true
    }
}
